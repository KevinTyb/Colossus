--!strict

--[[
    Brings the Gate Lion to life on this screen: every frame it works out his pose
    from what the server says he is doing (the model's State, Phase, Move, MoveStage,
    MoveAt and Gait attributes) and how fast he is moving, then bends his joints
    (LionRig holds the poses and the maths).

    - Dormant: kneeling like the knight he was, head bowed, the spear planted.
    - Phase 1: a beast on all fours, prowling and running like a lion, never still:
      sudden twitches of the head, shudders, snapping jaws.
    - Phase 2: upright and almost a man again, hunched and hurting. Now and then he
      freezes and trembles, as if fighting what drives him.
    - Each attack has a wind-up you can read (the charged jab coils slowly and the
      spear tip glows) and a fast strike. Before the shield charge he paws the floor.
    - Felled, he slumps on his knees, and the Warden's glow leaves him: grey stone. For a
      player who has beaten him, he stays like that.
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

type Twitch = {
    at: number,
    length: number,
    head: Vector3,
    chest: Vector3,
    jaw: number,
    shudder: number,
}

type Look = { color: Color3, material: Enum.Material }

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
    twitch: Twitch?,
    nextTwitchAt: number,
    freezeAt: number,
    freezeUntil: number,
    resting: boolean,
    looks: { [BasePart]: Look },
    lights: { [Light]: boolean },
    glint: PointLight?,
}

local BossAnimator = {}

local animated: { [Model]: Entry } = {}
local definition = Bosses.get("GateLion")
local kindOf: { [string]: Bosses.AttackKind } = {}
for _, phase in definition.phases do
    for _, attack in phase.attacks do
        kindOf[attack.id] = attack.kind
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

-- A light at the spear's point that swells while he holds the charged jab.
local function makeGlint(model: Model): PointLight?
    local tip = model:FindFirstChild("Spear_Tip", true) or model:FindFirstChild("Spear", true)
    if tip == nil or not tip:IsA("BasePart") then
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
    animated[model] = {
        model = model,
        root = root,
        motors = motors,
        skeleton = skeleton,
        pose = LionRig.kneel,
        gaitPhase = 0,
        gaitWeight = 0,
        speed = 0,
        lastStep = {},
        twitch = nil,
        nextTwitchAt = 0,
        freezeAt = os.clock() + 4,
        freezeUntil = 0,
        resting = false,
        looks = {},
        lights = {},
        glint = makeGlint(model),
    }
    model.Destroying:Connect(function()
        animated[model] = nil
    end)
end

local function beatenHere(): boolean
    local state = StateController.get()
    return state ~= nil and state.flags["GateLionDefeated" :: PlayerFlags.FlagId] == true
end

-- Grey stone with no glow (felled), or back to how the art made him.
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

local function family(move: string, charged: boolean): string
    local kind = kindOf[move]
    if kind == "Jab" then
        return if charged then "ChargedJab" else "Jab"
    elseif kind == "Bash" or kind == "Charge" or kind == "Throw" then
        return kind
    end
    return "Jab"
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
}

-- What he should look like now, from the server's attributes.
local function targetFor(entry: Entry, now: number): Target
    local model = entry.model
    local state = stringAttribute(model, "State")
    local phase = numberAttribute(model, "Phase", 1)
    local base = if phase >= 2 then LionRig.upright else LionRig.prowl
    if state == "Dormant" or state == "" then
        return { pose = if beatenHere() then LionRig.slumped else LionRig.kneel, rate = 3, gait = 0, tremble = 0 }
    elseif state == "Defeated" then
        return { pose = LionRig.slumped, rate = 2.2, gait = 0, tremble = 0.4 }
    elseif state == "Awaken" then
        local u = (now - numberAttribute(model, "AwakenAt", now)) / definition.awakenSeconds
        if u < 0.5 then
            return { pose = LionRig.roarKneeling, rate = 6, gait = 0, tremble = 0.6 }
        end
        return { pose = LionRig.prowl, rate = 5, gait = 0, tremble = 0.2 }
    elseif state == "PhaseChange" then
        local u = (now - numberAttribute(model, "PhaseAt", now)) / definition.phaseChangeSeconds
        return { pose = if u < 0.8 then LionRig.rage else LionRig.upright, rate = 3.5, gait = 0, tremble = 1 }
    elseif state == "Plea" then
        return { pose = LionRig.plea, rate = 2.5, gait = 0, tremble = 0.7 }
    end

    local stage = stringAttribute(model, "MoveStage")
    local move = stringAttribute(model, "Move")
    if move == "" or (state ~= "Tell" and state ~= "Active" and state ~= "Recover") then
        return { pose = base, rate = 6, gait = 1, tremble = 0 }
    end
    local charged = model:GetAttribute("Charged") == true
    local name = family(move, charged)
    local poses = LionRig.moves[if phase >= 2 then 2 else 1][name]
    if poses == nil then
        return { pose = base, rate = 6, gait = 1, tremble = 0 }
    end
    local since = now - numberAttribute(model, "MoveAt", now)
    local length = math.max(numberAttribute(model, "MoveSeconds", 1), 0.05)
    if stage == "Tell" then
        return {
            pose = poses.tell,
            rate = if charged then 3.5 else 9,
            gait = 0,
            pawing = if name == "Charge" then since else nil,
            tremble = if charged or name == "Charge" then math.clamp(since / length, 0, 1) else 0,
        }
    elseif stage == "Strike" then
        -- The charge runs on all fours (or two feet); everything else stays planted.
        return { pose = poses.strike, rate = 28, gait = if name == "Charge" then 1 else 0, tremble = 0 }
    end
    -- Recovering: the end of the blow lingers, then he settles.
    local u = since / length
    local after = poses.recover or poses.strike
    return { pose = if u < 0.3 then after else base, rate = if u < 0.3 then 10 else 4, gait = 1, tremble = 0 }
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

local function animate(entry: Entry, now: number, dt: number)
    local model = entry.model
    local state = stringAttribute(model, "State")
    local phase = numberAttribute(model, "Phase", 1)
    setResting(entry, state == "Defeated" or ((state == "Dormant" or state == "") and beatenHere()))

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
    local cycle = entry.gaitPhase * math.pi * 2
    if phase >= 2 then
        -- Arms swing against the legs, and the hips sway.
        pose.handR += Vector3.new(0, 0, math.sin(cycle) * 0.9 * w)
        pose.handL += Vector3.new(0, 0, -math.sin(cycle) * 0.6 * w)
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

    -- Breathing, the tail, and the twitches that never let him be still.
    local breath = if phase >= 2 then math.sin(now * 1.7) * 0.03 else math.sin(now * 4.2) * 0.025
    pose.chest += Vector3.new(breath, 0, 0)
    pose.jaw += math.max(0, math.sin(now * 4.2)) * 0.05
    local lash = if target.pawing ~= nil then 0.5 else 0.18
    pose.tail += Vector3.new(math.sin(now * 1.1) * 0.08, math.sin(now * (if lash > 0.2 then 8 else 1.4)) * lash, 0)

    local calm = state == "Dormant" or state == "Defeated" or state == ""
    if phase < 2 and not calm then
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
    elseif phase >= 2 and not calm then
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
        + (if phase >= 2 and not calm then 0.012 else 0)
        + (if clock < entry.freezeUntil then 0.05 else 0)
    if tremble > 0 then
        pose.chest += Vector3.new(math.sin(clock * 41) * tremble, math.sin(clock * 37) * tremble, 0)
        pose.head += Vector3.new(math.sin(clock * 45 + 1) * tremble, math.sin(clock * 33 + 2) * tremble, 0)
    end
    pose.jaw = math.clamp(pose.jaw, 0, 1)

    local solved = LionRig.solve(entry.skeleton, pose)
    for name, transform in solved.transforms do
        local motor: Motor6D? = entry.motors[name]
        if motor ~= nil and motor.Parent ~= nil then
            motor.Transform = transform
        end
    end

    -- The charged jab's spear point swells with the Warden's light, and flares as it strikes.
    local glint = entry.glint
    if glint ~= nil then
        local charged = model:GetAttribute("Charged") == true and stringAttribute(model, "Move") ~= ""
        local stage = stringAttribute(model, "MoveStage")
        local want = 0
        if charged and state == "Tell" then
            local since = now - numberAttribute(model, "MoveAt", now)
            want = 4 * math.clamp(since / math.max(numberAttribute(model, "MoveSeconds", 1), 0.05), 0, 1)
        elseif charged and stage == "Strike" then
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
