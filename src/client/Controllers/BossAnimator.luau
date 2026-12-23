--!strict

--[[
    Brings the Gate Lion to life on this screen: every frame it works out his pose
    from what the server says he is doing (the model's State, Phase, Weapon, Move,
    MoveStep, MoveStage, MoveAt, Gait and Evade attributes, and the AwakenAt, PhaseAt
    and EndingAt times of his cutscenes) and how fast he is moving, then bends his
    joints (LionRig holds the poses and the maths).

    - Dormant: kneeling like the knight he was, his back to the gate.
    - The intro: he looks over his shoulder, rises, turns to face you, speaks and roars.
    - Phase 1: a beast on all fours, prowling and running like a lion, never still:
      sudden twitches of the head, shudders, snapping jaws. A quick hop when he evades.
    - The phase change: he sinks to one knee, heaving, then rises in flames; the spear
      burns into a mace (the server swaps them), his brows come down over narrowed eyes
      and he screams.
    - Phase 2: upright, the mace in both hands, still smouldering. Sweeps, an overhead
      smash, a whirlwind spin, a leap and a slam. Now and then he freezes and trembles,
      as if fighting what drives him.
    - Beaten, he kneels with his head bowed. Executed, his body sags and turns to grey
      stone; spared, the Warden's chains drag him down and he burns to ash.
    - For a player who has beaten him, he stays as their ending left him: a headless
      statue, nothing at all, or (if they never chose) grey stone on his knees.
    The server decides where he is and what he hits; this is only how he looks.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bosses = require(Shared:WaitForChild("Config"):WaitForChild("Bosses"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local LionRig = require(script.Parent.LionRig)
local SoundPlayer = require(script.Parent.SoundPlayer)
local StateController = require(script.Parent.StateController)

-- Past this far from the camera he keeps his last pose.
local ANIMATE_DISTANCE = 260
local STONE = Color3.fromHex("#6E6A63")
local GLINT = Color3.fromHex("#E8345F")
local EMBER = Color3.fromHex("#FF7A2E")
local MAGENTA = Color3.fromHex("#E8345F")
-- The brows' frown: each turns this far about its own axis (Head's space at rest), so
-- the inner end drops over the eye.
local BROW_ANGLE = math.rad(17)
local BROW_AXES: { [string]: Vector3 } = {
    BrowR = Vector3.new(-0.70, 0, 0.71).Unit,
    BrowL = Vector3.new(-0.70, 0, -0.71).Unit,
}
-- How far the narrowed eyes close (a share of their height).
local SQUINT_CLOSE = 0.45
-- The whirlwind's spin (radians a second), the leap's height and the evade's hop.
local SPIN_RATE = 13
local LEAP_HEIGHT = 9
local HOP_HEIGHT = 2.2
local HOP_SECONDS = 0.4
-- How far the Warden's chains drag him down into the floor.
local SINK_DEPTH = 14
-- Turning on the spot in a cutscene: each step's length (seconds) and lift, how far a
-- planted foot may be left behind before it steps, and how far the chest and head lead
-- the turn (radians at most).
local STEP_SECONDS = 0.45
local STEP_LIFT = 1.1
local STEP_REACH = 0.75
local TURN_LEAD = 0.5
local FEET = { "footL", "footR" }
-- The pieces that burn in his aura.
local AURA_PARTS = { "Torso", "Pelvis", "Head", "UpperArmL", "UpperArmR", "ThighL", "ThighR" }
local REQUIRED = {
    "Pelvis",
    "Torso",
    "Head",
    "UpperArmL",
    "UpperArmR",
    "ForearmL",
    "ForearmR",
    "HandL",
    "HandR",
    "ThighL",
    "ThighR",
    "ShinL",
    "ShinR",
    "FootL",
    "FootR",
}
local LIMB_NAMES = { "handL", "handR", "footL", "footR" }
local POLE_NAMES = { "elbowL", "elbowR", "kneeL", "kneeR" }

type Twitch = {
    at: number,
    length: number,
    head: Vector3,
    chest: Vector3,
    jaw: number,
    shudder: number,
}

type Look = { color: Color3, material: Enum.Material }

-- A foot planted on the floor (world), or stepping from `from` since `stepAt`.
type Plant = { world: Vector3?, from: Vector3?, stepAt: number? }

-- How he looks apart from his pose: as made, grey stone, a headless statue, gone.
type Finish = "Alive" | "Stone" | "Headless" | "Gone"

type Entry = {
    model: Model,
    root: BasePart,
    motors: { [string]: Motor6D },
    skeleton: LionRig.Skeleton,
    pose: LionRig.Pose,
    gaitPhase: number,
    gaitWeight: number,
    speed: number,
    lastStep: { [string]: number },
    -- His turn (radians a second, from his facing frame to frame) and the feet he
    -- turns on in a cutscene.
    lastYaw: number?,
    yawRate: number,
    plants: { [string]: Plant },
    plantWeight: number,
    nextPlantStep: number,
    twitch: Twitch?,
    nextTwitchAt: number,
    freezeAt: number,
    freezeUntil: number,
    resting: boolean,
    looks: { [BasePart]: Look },
    lights: { [Light]: boolean },
    glint: PointLight?,
    -- The frown (0 calm, 1 full), and the eyes it narrows (each body's) with their
    -- sizes as made.
    squint: number,
    eyes: { [BasePart]: Vector3 },
    -- The flames: his aura, the mace's own fire, and the flash as the spear burns.
    fires: { Fire },
    aura: number,
    maceFire: Fire?,
    flash: PointLight?,
    -- The spin and the sink, kept smooth from frame to frame.
    spin: number,
    sink: number,
    -- The Warden's chains (the spare ending), and how far he has burned away.
    chains: { Instance },
    chainsFor: number,
    fade: number,
    finish: Finish,
}

local BossAnimator = {}

local animated: { [Model]: Entry } = {}
local definition = Bosses.get("GateLion")
local attackOf: { [string]: Bosses.Attack } = {}
for _, phase in definition.phases do
    for _, attack in phase.attacks do
        attackOf[attack.id] = attack
    end
end
local rng = Random.new()

local function numberAttribute(model: Model, key: string, default: number): number
    local value = model:GetAttribute(key)
    return if type(value) == "number" then value else default
end

local function stringAttribute(model: Model, key: string): string
    local value = model:GetAttribute(key)
    return if type(value) == "string" then value else ""
end

local function smooth(t: number): number
    local x = math.clamp(t, 0, 1)
    return x * x * (3 - 2 * x)
end

-- The skeleton as it stands at rest: each joint's place from the root, worked out from
-- the joints themselves (so the greybox and the Blender art both work).
local function measure(root: BasePart, motors: { [string]: Motor6D }, humanoid: Humanoid?): LionRig.Skeleton?
    local motorOf: { [BasePart]: string } = {}
    for name, motor in motors do
        local part1 = motor.Part1
        if part1 ~= nil then
            motorOf[part1] = name
        end
    end
    local frames: { [BasePart]: CFrame? } = {}
    local frameOf: (BasePart, number) -> CFrame?
    frameOf = function(part: BasePart, depth: number): CFrame?
        if part == root then
            return CFrame.identity
        end
        local cached = frames[part]
        if cached ~= nil then
            return cached
        end
        local name = motorOf[part]
        local motor = if name ~= nil then motors[name] else nil
        local part0 = if motor ~= nil then motor.Part0 else nil
        if motor == nil or part0 == nil or depth > 16 then
            return nil
        end
        local above = frameOf(part0, depth + 1)
        if above == nil then
            return nil
        end
        local result = above * motor.C0 * motor.C1:Inverse()
        frames[part] = result
        return result
    end

    local rest: { [string]: Vector3? } = {}
    local parentOf: { [string]: string } = {}
    for name, motor in motors do
        local part0 = motor.Part0
        local above = if part0 ~= nil then frameOf(part0, 0) else nil
        if part0 ~= nil and above ~= nil then
            rest[name] = (above * motor.C0).Position
            local parent = motorOf[part0]
            if part0 ~= root and parent ~= nil then
                parentOf[name] = parent
            end
        end
    end
    for _, name in REQUIRED do
        if rest[name] == nil then
            return nil
        end
    end

    -- How far the paw and foot reach below their joints (their lowest corner).
    local function dropBelow(name: string, default: number): number
        local motor: Motor6D? = motors[name]
        local part = if motor ~= nil then motor.Part1 else nil
        local at = if part ~= nil then frameOf(part, 0) else nil
        if part == nil or at == nil then
            return default
        end
        local lowest = math.huge
        local half = part.Size / 2
        for _, sx in { -1, 1 } do
            for _, sy in { -1, 1 } do
                for _, sz in { -1, 1 } do
                    local corner = at * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)
                    lowest = math.min(lowest, corner.Y)
                end
            end
        end
        local joint = rest[name]
        return if joint ~= nil then math.clamp(joint.Y - lowest, 0.2, 3.5) else default
    end

    local hipHeight = if humanoid ~= nil then humanoid.HipHeight else 7
    return {
        rest = rest,
        parentOf = parentOf,
        floor = -(hipHeight + root.Size.Y / 2),
        pawDrop = dropBelow("HandR", 1.6),
        footDrop = dropBelow("FootR", 1.5),
    }
end

local function partOf(model: Model, name: string): BasePart?
    local part = model:FindFirstChild(name, true)
    return if part ~= nil and part:IsA("BasePart") then part else nil
end

-- A light at the spear's point that swells while he holds the charged jab.
local function makeGlint(model: Model): PointLight?
    local tip = partOf(model, "Spear_Tip") or partOf(model, "Spear")
    if tip == nil then
        return nil
    end
    local size = tip.Size
    -- The point is the far end of the spear's longest side, towards his front.
    local offset: Vector3
    if size.Z >= size.X and size.Z >= size.Y then
        offset = Vector3.new(0, 0, -size.Z / 2)
    elseif size.Y >= size.X then
        offset = Vector3.new(0, size.Y / 2, 0)
    else
        offset = Vector3.new(-size.X / 2, 0, 0)
    end
    local attachment = Instance.new("Attachment")
    attachment.Name = "Glint"
    attachment.Position = offset
    attachment.Parent = tip
    local light = Instance.new("PointLight")
    light.Color = GLINT
    light.Range = 12
    light.Brightness = 0
    light.Shadows = false
    light.Parent = attachment
    return light
end

local function makeFire(parent: BasePart, size: number): Fire
    local fire = Instance.new("Fire")
    fire.Name = "LionFlame"
    fire.Color = EMBER
    fire.SecondaryColor = MAGENTA
    fire.Size = size
    fire.Heat = 8
    fire.Enabled = false
    fire.Parent = parent
    return fire
end

local function setUp(instance: Instance)
    if not instance:IsA("Model") or animated[instance] ~= nil or instance:GetAttribute("BossId") ~= "GateLion" then
        return
    end
    local model = instance
    local root = model.PrimaryPart or model:WaitForChild("HumanoidRootPart", 5)
    if root == nil or not root:IsA("BasePart") then
        return
    end
    local motors: { [string]: Motor6D } = {}
    local deadline = os.clock() + 5
    local skeleton: LionRig.Skeleton? = nil
    while skeleton == nil and os.clock() < deadline do
        table.clear(motors)
        for _, descendant in model:GetDescendants() do
            if descendant:IsA("Motor6D") then
                motors[descendant.Name] = descendant
            end
        end
        skeleton = measure(root, motors, model:FindFirstChildOfClass("Humanoid"))
        if skeleton == nil then
            task.wait(0.2)
        end
    end
    if skeleton == nil or model.Parent == nil then
        warn("[BossAnimator] The Gate Lion is missing joints; he won't move.")
        return
    end
    local fires: { Fire } = {}
    for _, name in AURA_PARTS do
        local part = partOf(model, name)
        if part ~= nil then
            table.insert(fires, makeFire(part, 4))
        end
    end
    local maceHead = partOf(model, "Mace_Embers") or partOf(model, "Mace")
    local hand = partOf(model, "HandR")
    local flash: PointLight? = nil
    if hand ~= nil then
        local light = Instance.new("PointLight")
        light.Name = "WeaponFlash"
        light.Color = EMBER
        light.Range = 22
        light.Brightness = 0
        light.Shadows = false
        light.Parent = hand
        flash = light
    end
    local eyes: { [BasePart]: Vector3 } = {}
    for _, name in { "Head_Eyes", "B_Head_Eyes" } do
        local part = partOf(model, name)
        if part ~= nil then
            eyes[part] = part.Size
        end
    end
    local entry: Entry = {
        model = model,
        root = root,
        motors = motors,
        skeleton = skeleton,
        pose = LionRig.kneel,
        gaitPhase = 0,
        gaitWeight = 0,
        speed = 0,
        lastStep = {},
        lastYaw = nil,
        yawRate = 0,
        plants = { footL = {}, footR = {} },
        plantWeight = 0,
        nextPlantStep = 0,
        twitch = nil,
        nextTwitchAt = 0,
        freezeAt = os.clock() + 4,
        freezeUntil = 0,
        resting = false,
        looks = {},
        lights = {},
        glint = makeGlint(model),
        squint = 0,
        eyes = eyes,
        fires = fires,
        aura = 0,
        maceFire = if maceHead ~= nil then makeFire(maceHead, 5) else nil,
        flash = flash,
        spin = 0,
        sink = 0,
        chains = {},
        chainsFor = 0,
        fade = 0,
        finish = "Alive",
    }
    animated[model] = entry
    model.Destroying:Connect(function()
        for _, chain in entry.chains do
            chain:Destroy()
        end
        animated[model] = nil
    end)
end

local function flagHere(flag: string): boolean
    local state = StateController.get()
    return state ~= nil and state.flags[flag :: PlayerFlags.FlagId] == true
end

-- Grey stone with no glow, or back to how the art made him.
local function setResting(entry: Entry, resting: boolean)
    if entry.resting == resting then
        return
    end
    entry.resting = resting
    if resting then
        for _, part in entry.model:GetDescendants() do
            if part:IsA("BasePart") and part.Material == Enum.Material.Neon then
                entry.looks[part] = { color = part.Color, material = part.Material }
                part.Material = Enum.Material.Slate
                part.Color = STONE
            elseif part:IsA("Light") and part.Enabled then
                entry.lights[part] = true
                part.Enabled = false
            end
        end
    else
        for part, look in entry.looks do
            part.Color = look.color
            part.Material = look.material
        end
        for light in entry.lights do
            light.Enabled = true
        end
        table.clear(entry.looks)
        table.clear(entry.lights)
    end
end

local function isHeadPiece(name: string): boolean
    local bare = if string.sub(name, 1, 2) == "B_" then string.sub(name, 3) else name
    return string.sub(bare, 1, 4) == "Head" or string.sub(bare, 1, 3) == "Jaw" or string.sub(bare, 1, 4) == "Brow"
end

-- How he is left: each part's local see-through (everything gone, or only the head for
-- the statue), and on a statue the body he died in (the burned one, if it exists),
-- shown on this screen alone.
local function setFinish(entry: Entry, finish: Finish, statue: boolean)
    if entry.finish == finish then
        return
    end
    entry.finish = finish
    setResting(entry, finish ~= "Alive")
    local model = entry.model
    local burnedHere = false
    if statue then
        for _, part in model:GetDescendants() do
            if part:IsA("BasePart") and part:GetAttribute("Form") == "Burned" then
                burnedHere = true
                break
            end
        end
    end
    local serverBurned = model:GetAttribute("Form") == "Burned"
    for _, part in model:GetDescendants() do
        if not part:IsA("BasePart") or part == entry.root then
            continue
        end
        local form = part:GetAttribute("Form")
        local hidden = finish == "Gone"
            or (finish == "Headless" and isHeadPiece(part.Name))
            or (burnedHere and form == "Beast")
        part.LocalTransparencyModifier = if hidden then 1 else 0
        if form == "Burned" and not serverBurned then
            -- Shown here for the statue, hidden again otherwise (the server's body).
            local shown = part:GetAttribute("Shown")
            part.Transparency = if burnedHere and type(shown) == "number" then shown else 1
        end
        -- The cut stone at the neck shows on the headless statue.
        if finish == "Headless" then
            local cut = if burnedHere then "B_Torso_NeckCut" else "Torso_NeckCut"
            if part.Name == cut then
                part.Transparency = 0
            end
        end
    end
end

-- What he is holding in his right hand.
local function holdsMace(model: Model): boolean
    return stringAttribute(model, "Weapon") == "Mace"
end

local function family(move: string, charged: boolean, step: number): string
    local attack = attackOf[move]
    local kind = if attack ~= nil then attack.kind else "Jab"
    if kind == "Jab" then
        return if charged then "ChargedJab" else "Jab"
    elseif kind == "Sweep" then
        -- The second swing is the backhand, straight back the other way.
        return if step % 2 == 0 then "Backhand" else "Sweep"
    end
    return kind
end

type Target = {
    pose: LionRig.Pose,
    -- How quickly the body follows the pose (higher is snappier).
    rate: number,
    -- 1 lets the legs walk, 0 plants them.
    gait: number,
    -- Extra movement on top: pawing the floor (seconds into the tell), trembling.
    pawing: number?,
    tremble: number,
    -- He speaks (the jaw moves with the words).
    talking: boolean?,
    -- The frown he should wear, and how strongly his aura burns.
    squint: number,
    aura: number,
    -- His feet stay planted and step round as he turns (in the cutscenes).
    plant: boolean?,
    -- How far he spins round (the whirlwind), is lifted (the leap) or sinks.
    spin: number?,
    lift: number?,
    sink: number?,
}

local function make(pose: LionRig.Pose, rate: number, gait: number, tremble: number): Target
    return { pose = pose, rate = rate, gait = gait, tremble = tremble, squint = 0, aura = 0 }
end

-- True while a line of this scene is being spoken, `t` seconds into it.
local function speaking(scene: Bosses.Scene, t: number): boolean
    for _, line in scene.lines do
        if t >= line.at and t <= line.at + line.seconds then
            return true
        end
    end
    return false
end

-- The intro: he looks round, rises, turns to face you, speaks, and roars.
local function introTarget(t: number): Target
    local marks = definition.intro.marks
    local result: Target
    if t < marks.look then
        result = make(LionRig.kneel, 3, 0, 0)
    elseif t < marks.rise then
        result = make(LionRig.kneelLook, 2.2, 0, 0)
    elseif t < marks.faced then
        result = make(LionRig.standing, 1.6, 0, 0.1)
    elseif t < marks.roar then
        result = make(LionRig.standing, 3, 0, 0.15)
    else
        result = make(LionRig.rage, 7, 0, 0.8)
    end
    result.talking = speaking(definition.intro, t)
    result.squint = if t >= marks.faced then 0.35 else 0
    result.plant = t >= marks.turn - 0.3 and t < marks.roar
    return result
end

-- The phase change: on one knee, then rising in flames, the glare, the scream.
local function rageTarget(t: number): Target
    local marks = definition.rage.marks
    local result: Target
    if t < marks.rise then
        result = make(LionRig.exhausted, 3, 0, 0.5)
    elseif t < marks.eyes then
        result = make(LionRig.rising, 1.2, 0, 0.3)
    elseif t < marks.scream then
        result = make(LionRig.glare, 4, 0, 0.2)
    else
        result = make(LionRig.scream, 10, 0, 1)
    end
    result.talking = speaking(definition.rage, t)
    result.squint = smooth((t - marks.eyes) / 0.5)
    result.plant = t >= marks.rise + 1.5
    result.aura = if t < marks.rise then 0 else 0.3 + 0.7 * smooth((t - marks.rise) / (marks.weapon - marks.rise))
    return result
end

-- Beaten: kneeling for the choice, then whichever end was chosen.
local function endingTarget(entry: Entry, now: number): Target
    local model = entry.model
    local ending = stringAttribute(model, "Ending")
    local t = now - numberAttribute(model, "EndingAt", now)
    if ending == "Execute" then
        local scene = definition.execute
        if t < scene.marks.strike then
            local result = make(LionRig.yielded, 2.5, 0, 0.15)
            result.talking = speaking(scene, t)
            return result
        end
        return make(LionRig.beheaded, 3, 0, 0)
    elseif ending == "Spare" then
        local scene = definition.spare
        local marks = scene.marks
        if t < marks.chains then
            return make(LionRig.yielded, 2.5, 0, 0.15)
        end
        local result = make(LionRig.dragged, 3, 0, 0.9)
        result.talking = speaking(scene, t)
        result.sink = SINK_DEPTH * smooth((t - marks.drag) / (marks.ash - marks.drag + 1))
        result.aura = if t >= marks.ash then 1 else 0
        return result
    elseif ending == "Yielded" then
        local result = make(LionRig.yielded, 2, 0, 0.2)
        result.talking = speaking(definition.yielded, t)
        return result
    end
    return make(LionRig.slumped, 2.2, 0, 0.4)
end

-- What he should look like now, from the server's attributes.
local function targetFor(entry: Entry, now: number): Target
    local model = entry.model
    local state = stringAttribute(model, "State")
    local phase = numberAttribute(model, "Phase", 1)
    local mace = phase >= 2 and holdsMace(model)
    local set = if mace then 3 elseif phase >= 2 then 2 else 1
    local base = if mace then LionRig.maceStance elseif phase >= 2 then LionRig.upright else LionRig.prowl
    -- Phase 2 smoulders: the brows stay down and the flames never quite go out.
    local squint = if phase >= 2 then 0.8 else 0.35
    local aura = if mace then 0.22 else 0

    if state == "Dormant" or state == "" then
        if flagHere("GateLionExecuted") then
            return make(LionRig.beheaded, 3, 0, 0)
        elseif flagHere("GateLionDefeated") then
            return make(LionRig.slumped, 3, 0, 0)
        end
        return make(LionRig.kneel, 3, 0, 0)
    elseif state == "Defeated" then
        return endingTarget(entry, now)
    elseif state == "Awaken" then
        return introTarget(now - numberAttribute(model, "AwakenAt", now))
    elseif state == "PhaseChange" then
        return rageTarget(now - numberAttribute(model, "PhaseAt", now))
    elseif state == "Plea" then
        local result = make(LionRig.plea, 2.5, 0, 0.7)
        result.aura = 0.08
        return result
    end

    local stage = stringAttribute(model, "MoveStage")
    local move = stringAttribute(model, "Move")
    local function plain(pose: LionRig.Pose, rate: number, gait: number): Target
        local result = make(pose, rate, gait, 0)
        result.squint = squint
        result.aura = aura
        return result
    end
    if move == "" or (state ~= "Tell" and state ~= "Active" and state ~= "Recover") then
        local result = plain(base, 6, 1)
        -- The evade: a quick hop aside.
        local hop = now - numberAttribute(model, "Evade", 0)
        if hop >= 0 and hop < HOP_SECONDS then
            result.lift = HOP_HEIGHT * math.sin(math.pi * hop / HOP_SECONDS)
        end
        return result
    end
    local charged = model:GetAttribute("Charged") == true
    local name = family(move, charged, numberAttribute(model, "MoveStep", 1))
    local poses = LionRig.moves[set][name]
    if poses == nil then
        return plain(base, 6, 1)
    end
    local since = now - numberAttribute(model, "MoveAt", now)
    local length = math.max(numberAttribute(model, "MoveSeconds", 1), 0.05)
    if stage == "Tell" then
        local result = plain(poses.tell, if charged then 3.5 else 9, 0)
        result.pawing = if name == "Charge" then since else nil
        result.tremble = if charged or name == "Charge" then math.clamp(since / length, 0, 1) else 0
        return result
    elseif stage == "Strike" then
        -- The charge runs on all fours (or two feet); everything else stays planted.
        local result = plain(poses.strike, if name == "Whirlwind" then 12 else 28, if name == "Charge" then 1 else 0)
        if name == "Whirlwind" then
            result.spin = SPIN_RATE * since * smooth(since / 0.3)
        elseif name == "LeapSlam" then
            local u = math.clamp(since / length, 0, 1)
            result.lift = LEAP_HEIGHT * 4 * u * (1 - u)
            result.rate = 14
        end
        return result
    end
    -- Recovering: the end of the blow lingers, then he settles.
    local u = since / length
    local after = poses.recover or poses.strike
    local result = plain(if u < 0.3 then after else base, if u < 0.3 then 10 else 4, 1)
    if name == "Whirlwind" then
        -- The spin winds down to face the front again, never back the way it came.
        local attack = attackOf[move]
        local active = if attack ~= nil then attack.steps[#attack.steps].active else 2.6
        local spun = SPIN_RATE * active
        local whole = math.ceil(spun / (2 * math.pi)) * 2 * math.pi
        result.spin = spun + (whole - spun) * smooth(since / 0.6)
    end
    return result
end

local function envelope(since: number, length: number): number
    if since < 0 or since > length then
        return 0
    end
    local attack = math.min(since / 0.07, 1)
    local release = math.clamp((length - since) / (length * 0.6), 0, 1)
    return attack * release
end

-- Phase 1's sudden twitches: a snap of the head, a shudder, a bite at the air.
local function nextTwitch(now: number): Twitch
    local kind = rng:NextInteger(1, 3)
    if kind == 1 then
        return {
            at = now,
            length = rng:NextNumber(0.35, 0.7),
            head = Vector3.new(rng:NextNumber(-0.3, 0.25), rng:NextNumber(-0.55, 0.55), rng:NextNumber(-0.35, 0.35)),
            chest = Vector3.zero,
            jaw = 0,
            shudder = 0,
        }
    elseif kind == 2 then
        return {
            at = now,
            length = rng:NextNumber(0.3, 0.5),
            head = Vector3.zero,
            chest = Vector3.zero,
            jaw = 0.15,
            shudder = rng:NextNumber(0.06, 0.12),
        }
    end
    return { at = now, length = 0.25, head = Vector3.new(-0.12, 0, 0), chest = Vector3.zero, jaw = 0.7, shudder = 0 }
end

-- Turns the whole body round the hips (the whirlwind): the spine, and every hand, foot,
-- grip, elbow and knee with it.
local function spun(pose: LionRig.Pose, angle: number): LionRig.Pose
    if math.abs(angle) < 1e-3 then
        return pose
    end
    local turn = CFrame.Angles(0, angle, 0)
    local centre = Vector3.new(pose.hips.X, 0, pose.hips.Z)
    local out = LionRig.with(pose, {
        spine = pose.spine + Vector3.new(0, angle, 0),
        gripL = pose.gripL + Vector3.new(0, angle, 0),
        gripR = pose.gripR + Vector3.new(0, angle, 0),
    })
    local spots = out :: any
    for _, limb in LIMB_NAMES do
        local spot: Vector3 = spots[limb]
        spots[limb] = centre + turn:VectorToWorldSpace(spot - centre)
    end
    for _, pole in POLE_NAMES do
        local direction: Vector3 = spots[pole]
        spots[pole] = turn:VectorToWorldSpace(direction)
    end
    return out
end

-- Raises (or lowers) the whole body, hands and feet too.
local function lifted(pose: LionRig.Pose, height: number): LionRig.Pose
    if math.abs(height) < 1e-3 then
        return pose
    end
    local up = Vector3.new(0, height, 0)
    return LionRig.with(pose, {
        hips = pose.hips + up,
        handL = pose.handL + up,
        handR = pose.handR + up,
        footL = pose.footL + up,
        footR = pose.footR + up,
    })
end

-- The brows come down and the eyes narrow.
local function frown(entry: Entry, amount: number)
    for name, axis in BROW_AXES do
        local motor: Motor6D? = entry.motors[name]
        if motor ~= nil and motor.Parent ~= nil then
            motor.Transform = CFrame.fromAxisAngle(axis, BROW_ANGLE * amount)
        end
    end
    for eyes, size in entry.eyes do
        if eyes.Parent ~= nil then
            local want = Vector3.new(size.X, size.Y * (1 - SQUINT_CLOSE * amount), size.Z)
            if (eyes.Size - want).Magnitude > 0.01 then
                eyes.Size = want
            end
        end
    end
end

-- The flames round his body, the mace's own fire, and the flash as the spear burns away.
local function burn(entry: Entry, now: number, dt: number, aura: number)
    entry.aura += (aura - entry.aura) * (1 - math.exp(-4 * dt))
    local strength = entry.aura
    for _, fire in entry.fires do
        fire.Enabled = strength > 0.05 and entry.finish ~= "Gone"
        fire.Size = 2 + 8 * strength
        fire.Heat = 4 + 12 * strength
    end
    local model = entry.model
    local state = stringAttribute(model, "State")
    local t = now - numberAttribute(model, "PhaseAt", -100)
    local weaponAt = definition.rage.marks.weapon
    -- The moment the spear becomes the mace: a burst of light and flame in his hand.
    local burst = if state == "PhaseChange" then math.clamp(1 - math.abs(t - weaponAt) / 0.5, 0, 1) else 0
    local flash = entry.flash
    if flash ~= nil then
        flash.Brightness = 8 * burst
    end
    local maceFire = entry.maceFire
    if maceFire ~= nil then
        maceFire.Enabled = holdsMace(model) and state ~= "Defeated" and entry.finish == "Alive"
        maceFire.Size = 5 + 14 * burst
        maceFire.Heat = 9 + 10 * burst
    end
end

-- The Warden's chains of light, from the floor round him to his arms and body.
local function chain(entry: Entry, now: number)
    local model = entry.model
    local spared = stringAttribute(model, "State") == "Defeated" and stringAttribute(model, "Ending") == "Spare"
    local endingAt = numberAttribute(model, "EndingAt", 0)
    local t = now - endingAt
    local marks = definition.spare.marks
    local want = spared and t >= marks.chains and t < marks.ash + 1.5
    if not want then
        if #entry.chains > 0 then
            for _, made in entry.chains do
                made:Destroy()
            end
            table.clear(entry.chains)
        end
        return
    end
    if entry.chainsFor == endingAt and #entry.chains > 0 then
        return
    end
    entry.chainsFor = endingAt
    local anchor = Instance.new("Part")
    anchor.Name = "WardenChains"
    anchor.Anchored = true
    anchor.CanCollide = false
    anchor.CanQuery = false
    anchor.CanTouch = false
    anchor.Transparency = 1
    anchor.Size = Vector3.one
    anchor.CFrame = entry.root.CFrame * CFrame.new(0, entry.skeleton.floor, 0)
    anchor.Parent = workspace
    table.insert(entry.chains, anchor)
    -- All of them out of the rift behind him, where the Warden reaches up from.
    local rift = numberAttribute(model, "WardenRift", Bosses.WardenRiftBehind)
    local holds = {
        { part = "HandL", from = Vector3.new(-2.5, 0, rift - 1) },
        { part = "HandR", from = Vector3.new(2.5, 0, rift - 1) },
        { part = "Torso", from = Vector3.new(-1, 0, rift + 1) },
        { part = "Pelvis", from = Vector3.new(1.5, 0, rift) },
        { part = "Head", from = Vector3.new(0, 0, rift + 0.5) },
    }
    for _, hold in holds do
        local part = partOf(model, hold.part)
        if part == nil then
            continue
        end
        local floor = Instance.new("Attachment")
        floor.Position = hold.from
        floor.Parent = anchor
        local grip = Instance.new("Attachment")
        grip.Name = "WardenChain"
        grip.Parent = part
        table.insert(entry.chains, grip)
        local beam = Instance.new("Beam")
        beam.Attachment0 = floor
        beam.Attachment1 = grip
        beam.Color = ColorSequence.new(MAGENTA)
        beam.LightEmission = 1
        beam.LightInfluence = 0
        beam.Width0 = 0.6
        beam.Width1 = 0.35
        beam.FaceCamera = true
        beam.Segments = 1
        beam.Transparency = NumberSequence.new(0.05)
        beam.Parent = anchor
    end
end

-- Turning on the spot: each foot stays where it stands until he has turned far enough
-- off it, then lifts and steps round to where the pose wants it (a little further on,
-- as he is still turning). One foot at a time, the one left furthest behind first.
local function plantFeet(entry: Entry, pose: LionRig.Pose, clock: number, active: boolean)
    local look = entry.root.CFrame.LookVector
    local flat = Vector3.new(look.X, 0, look.Z)
    if flat.Magnitude < 0.01 then
        return
    end
    local frame = CFrame.lookAt(entry.root.Position, entry.root.Position + flat.Unit)
    local ahead = frame * CFrame.Angles(0, math.clamp(entry.yawRate, -3, 3) * STEP_SECONDS * 0.5, 0)
    local spots = pose :: any
    local stepping = false
    for _, name in FEET do
        if entry.plants[name].stepAt ~= nil then
            stepping = true
        end
    end
    -- The foot furthest from where it should be steps next.
    local worst: string? = nil
    local worstBy = STEP_REACH
    for _, name in FEET do
        local plant = entry.plants[name]
        local want: Vector3 = spots[name]
        local world: Vector3 = plant.world or frame:PointToWorldSpace(Vector3.new(want.X, 0, want.Z))
        plant.world = world
        local here = frame:PointToObjectSpace(world)
        local off = (Vector3.new(here.X, 0, here.Z) - Vector3.new(want.X, 0, want.Z)).Magnitude
        if plant.stepAt == nil and off > worstBy then
            worst = name
            worstBy = off
        end
    end
    if active and not stepping and worst ~= nil and clock >= entry.nextPlantStep then
        local plant = entry.plants[worst]
        plant.from = plant.world
        plant.stepAt = clock
        entry.nextPlantStep = clock + STEP_SECONDS * 0.85
    end
    for _, name in FEET do
        local plant = entry.plants[name]
        local want: Vector3 = spots[name]
        local land = ahead:PointToWorldSpace(Vector3.new(want.X, 0, want.Z))
        local at = plant.world or land
        local lift = 0
        local stepAt = plant.stepAt
        if stepAt ~= nil then
            local u = (clock - stepAt) / STEP_SECONDS
            if u >= 1 then
                plant.world = land
                plant.stepAt = nil
                at = land
                local foot = frame:PointToWorldSpace(Vector3.new(want.X, entry.skeleton.floor, want.Z))
                SoundPlayer.play(Sfx.gateLion.step, foot, 0.7)
            else
                at = (plant.from or at):Lerp(land, smooth(u))
                lift = STEP_LIFT * math.sin(math.pi * u)
            end
        end
        local here = frame:PointToObjectSpace(at)
        local placed = Vector3.new(here.X, want.Y + lift, here.Z)
        spots[name] = want:Lerp(placed, entry.plantWeight)
    end
end

local function animate(entry: Entry, now: number, dt: number)
    local model = entry.model
    local state = stringAttribute(model, "State")
    local phase = numberAttribute(model, "Phase", 1)
    local ending = stringAttribute(model, "Ending")
    local endingT = now - numberAttribute(model, "EndingAt", now)
    local dormant = state == "Dormant" or state == ""

    -- How he is finished: alive, stone, a headless statue or gone, as this player left him.
    local finish: Finish = "Alive"
    if dormant then
        if flagHere("GateLionSpared") then
            finish = "Gone"
        elseif flagHere("GateLionExecuted") then
            finish = "Headless"
        elseif flagHere("GateLionDefeated") then
            finish = "Stone"
        end
    elseif state == "Defeated" then
        local struck = ending == "Execute" and endingT >= definition.execute.marks.strike + 0.6
        if struck or ending == "" then
            finish = "Stone"
        end
    end
    setFinish(entry, finish, dormant and (finish == "Headless" or finish == "Stone"))
    if finish == "Gone" then
        return
    end

    local target = targetFor(entry, now)
    local clock = os.clock()
    local frozen = clock < entry.freezeUntil
    local rate = if frozen then 0.6 else target.rate
    entry.pose = LionRig.blend(entry.pose, target.pose, 1 - math.exp(-rate * dt))

    -- Walking: the legs step in time with how fast he really moves.
    local velocity = entry.root.CFrame:VectorToObjectSpace(entry.root.AssemblyLinearVelocity)
    local flat = Vector3.new(velocity.X, 0, velocity.Z)
    entry.speed += (flat.Magnitude - entry.speed) * (1 - math.exp(-10 * dt))
    local gait = if phase >= 2 then LionRig.bipedGait else LionRig.quadGait
    local stride = LionRig.stride(gait, entry.speed)
    local cycles = entry.speed / stride
    entry.gaitPhase = (entry.gaitPhase + cycles * dt) % 1
    local travel = if flat.Magnitude > 0.3 then flat.Unit * stride else Vector3.zero
    local wantGait = math.clamp(entry.speed / 4, 0, 1) * target.gait
    entry.gaitWeight += (wantGait - entry.gaitWeight) * (1 - math.exp(-8 * dt))
    local w = entry.gaitWeight

    local pose = LionRig.with(entry.pose, {})
    local offsets = gait.offsets :: { [string]: number }
    for _, limb in LIMB_NAMES do
        local isArm = limb == "handL" or limb == "handR"
        if isArm and not gait.arms then
            continue
        end
        local t = (entry.gaitPhase + offsets[limb]) % 1
        local step = LionRig.step(gait, t, travel) * w
        local spots = pose :: any
        local spot: Vector3 = spots[limb]
        spots[limb] = spot + step
        -- A heavy footfall as each foot lands.
        local last = entry.lastStep[limb]
        if last ~= nil and t < last and w > 0.5 and not isArm then
            local foot = entry.root.CFrame * (spot + Vector3.new(0, entry.skeleton.floor, 0))
            SoundPlayer.play(Sfx.gateLion.step, foot)
        end
        entry.lastStep[limb] = t
    end
    -- How fast he is turning, and (in the cutscenes) the feet he turns on: planted,
    -- stepping round one at a time, the chest and head leading the hips.
    local look = entry.root.CFrame.LookVector
    local yaw = math.atan2(-look.X, -look.Z)
    local lastYaw = entry.lastYaw
    if lastYaw ~= nil and dt > 0 then
        local turned = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
        entry.yawRate += (turned / dt - entry.yawRate) * (1 - math.exp(-8 * dt))
    end
    entry.lastYaw = yaw
    local planting = target.plant == true
    entry.plantWeight += ((if planting then 1 else 0) - entry.plantWeight) * (1 - math.exp(-5 * dt))
    if entry.plantWeight > 0.02 then
        plantFeet(entry, pose, clock, planting)
        local lead = math.clamp(entry.yawRate * 0.35, -TURN_LEAD, TURN_LEAD) * entry.plantWeight
        pose.spine += Vector3.new(0, lead * 0.25, 0)
        pose.chest += Vector3.new(0, lead * 0.35, 0)
        pose.head += Vector3.new(0, lead * 0.5, 0)
    else
        for _, plant in entry.plants do
            plant.world = nil
            plant.from = nil
            plant.stepAt = nil
        end
    end

    local cycle = entry.gaitPhase * math.pi * 2
    local mace = phase >= 2 and holdsMace(model)
    if phase >= 2 then
        -- The hips sway; empty-handed but for the spear, the arms swing against the legs.
        if not mace then
            pose.handR += Vector3.new(0, 0, math.sin(cycle) * 0.9 * w)
            pose.handL += Vector3.new(0, 0, -math.sin(cycle) * 0.6 * w)
        end
        pose.hips += Vector3.new(0, -math.abs(math.sin(cycle)) * 0.3 * w, 0)
        pose.chest += Vector3.new(0, math.sin(cycle) * 0.08 * w, 0)
    else
        -- The back flexes with each bound; the head stays steady on it.
        pose.hips += Vector3.new(0, math.cos(cycle * 2) * 0.35 * w, 0)
        pose.spine += Vector3.new(math.sin(cycle) * 0.07 * w, 0, 0)
        pose.head += Vector3.new(-math.sin(cycle) * 0.07 * w, 0, 0)
    end

    -- Before the charge: the right paw scrapes the floor, again and again.
    if target.pawing ~= nil then
        local paw = LionRig.paw(target.pawing)
        if phase >= 2 then
            pose.footR += paw
        else
            pose.handR += paw
        end
    end

    -- Breathing (heaving on his knee in the phase change), the tail, and his words.
    local heaving = state == "PhaseChange" and now - numberAttribute(model, "PhaseAt", now) < definition.rage.marks.rise
    local breath = if heaving
        then math.sin(now * 3.4) * 0.09
        elseif phase >= 2 then math.sin(now * 1.7) * 0.03
        else math.sin(now * 4.2) * 0.025
    pose.chest += Vector3.new(breath, 0, 0)
    pose.jaw += math.max(0, math.sin(now * 4.2)) * 0.05
    if target.talking then
        pose.jaw += 0.3 * math.abs(math.sin(now * 11)) + 0.1 * math.abs(math.sin(now * 17))
    end
    local lash = if target.pawing ~= nil then 0.5 else 0.18
    pose.tail += Vector3.new(math.sin(now * 1.1) * 0.08, math.sin(now * (if lash > 0.2 then 8 else 1.4)) * lash, 0)

    local fighting = state == "Stalk" or state == "Tell" or state == "Active" or state == "Recover"
    if phase < 2 and fighting then
        if clock >= entry.nextTwitchAt then
            entry.twitch = nextTwitch(clock)
            entry.nextTwitchAt = clock + rng:NextNumber(0.5, 2)
        end
        local twitch = entry.twitch
        if twitch ~= nil then
            local k = envelope(clock - twitch.at, twitch.length)
            pose.head += twitch.head * k
            pose.jaw += twitch.jaw * k
            if twitch.shudder > 0 then
                local s = twitch.shudder * k
                pose.chest += Vector3.new(math.sin(clock * 53) * s, math.sin(clock * 47) * s, math.sin(clock * 61) * s)
            end
        end
    elseif phase >= 2 and fighting then
        -- Now and then he stops dead and shakes, as if he is fighting it.
        if state == "Stalk" and entry.speed < 3 and clock >= entry.freezeAt and not frozen then
            entry.freezeUntil = clock + rng:NextNumber(0.6, 1)
            entry.freezeAt = entry.freezeUntil + rng:NextNumber(3, 6)
        end
        if clock < entry.freezeUntil then
            pose.head += Vector3.new(-0.12, 0.3, 0.12)
        end
    end
    local tremble = target.tremble * 0.035
        + (if phase >= 2 and fighting then 0.012 else 0)
        + (if clock < entry.freezeUntil then 0.05 else 0)
    if tremble > 0 then
        pose.chest += Vector3.new(math.sin(clock * 41) * tremble, math.sin(clock * 37) * tremble, 0)
        pose.head += Vector3.new(math.sin(clock * 45 + 1) * tremble, math.sin(clock * 33 + 2) * tremble, 0)
    end
    pose.jaw = math.clamp(pose.jaw, 0, 1)

    -- The whirlwind's spin, the leap and the hop, and the sink into the floor.
    local spin = target.spin
    if spin ~= nil then
        entry.spin = spin
    else
        entry.spin *= math.exp(-6 * dt)
    end
    entry.sink += ((target.sink or 0) - entry.sink) * (1 - math.exp(-6 * dt))
    pose = lifted(spun(pose, entry.spin), (target.lift or 0) - entry.sink)

    local solved = LionRig.solve(entry.skeleton, pose)
    for name, transform in solved.transforms do
        local motor: Motor6D? = entry.motors[name]
        if motor ~= nil and motor.Parent ~= nil then
            motor.Transform = transform
        end
    end

    entry.squint += (target.squint - entry.squint) * (1 - math.exp(-6 * dt))
    frown(entry, entry.squint)
    burn(entry, now, dt, target.aura)
    chain(entry, now)

    -- Spared: what the chains leave of him burns away to nothing.
    local fade = 0
    if state == "Defeated" and ending == "Spare" then
        fade = smooth((endingT - definition.spare.marks.ash - 0.3) / 2)
    end
    if math.abs(fade - entry.fade) > 0.01 then
        entry.fade = fade
        for _, part in model:GetDescendants() do
            if part:IsA("BasePart") and part ~= entry.root then
                part.LocalTransparencyModifier = fade
            end
        end
    end

    -- The charged jab's spear point swells with the Warden's light, and flares as it strikes.
    local glint = entry.glint
    if glint ~= nil then
        local charged = model:GetAttribute("Charged") == true and stringAttribute(model, "Move") ~= ""
        local stage = stringAttribute(model, "MoveStage")
        local want = 0
        if charged and state == "Tell" and not mace then
            local since = now - numberAttribute(model, "MoveAt", now)
            want = 4 * math.clamp(since / math.max(numberAttribute(model, "MoveSeconds", 1), 0.05), 0, 1)
        elseif charged and stage == "Strike" and not mace then
            want = 6
        end
        glint.Brightness += (want - glint.Brightness) * (1 - math.exp(-12 * dt))
    end
end

local function update(dt: number)
    local camera = workspace.CurrentCamera
    local now = workspace:GetServerTimeNow()
    for model, entry in animated do
        if model.Parent == nil then
            animated[model] = nil
            continue
        end
        if camera ~= nil and (camera.CFrame.Position - entry.root.Position).Magnitude > ANIMATE_DISTANCE then
            continue
        end
        animate(entry, now, math.min(dt, 0.1))
    end
end

function BossAnimator.start()
    for _, model in CollectionService:GetTagged("Boss") do
        task.spawn(setUp, model)
    end
    CollectionService:GetInstanceAddedSignal("Boss"):Connect(function(model: Instance)
        task.spawn(setUp, model)
    end)
    RunService.RenderStepped:Connect(update)
end

return BossAnimator
