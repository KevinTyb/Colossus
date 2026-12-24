--!strict

--[[
    Moment 3, the Guardian wakes (docs: 14-Guardian-Awakening.md). About a minute,
    personal, played on a non-colliding copy that only this player sees while the real
    Guardian is hidden for them (like the Groundskeeper's awakening):

    1. Close on his chest: the Core sparks twice and fails, then catches.
    2. Up the torso: beads of light run out along his conduits, which glow behind them.
    3. Wide, from the Basin: the ground shakes, the last moss and stone fall into the water.
    4. Low, looking up: his head lifts from its bow, then his eyes ignite.
    5. Over his shoulder: he raises his right arm and points to the World Gate (only
       with the split-arm art, GD_ArmR_Upper and GD_ArmR_Fore).
    6. High over the valley: the trail lanterns light in a wave rolling out from him.
    7. The World Gate: its ring turns teal and a hologram of the Shattered Desert
       unfolds above it, with its message line by line.
    8. Back to the player, with the rewards.

    No voice: only the gate's lines on screen. Skip ends it at once. The rewards were
    granted by the server before it started, so a replay (the Restorer's Lodge) or a
    skip changes nothing. Afterwards `applyWorld` keeps the World Gate lit for this player.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Colossi = require(Shared:WaitForChild("Config"):WaitForChild("Colossi"))
local Items = require(Shared:WaitForChild("Config"):WaitForChild("Items"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local AwakeningCinematic = require(script.Parent.AwakeningCinematic)
local Cinematic = require(script.Parent.Cinematic)
local MusicController = require(script.Parent.MusicController)
local SoundPlayer = require(script.Parent.SoundPlayer)
local WeatherController = require(script.Parent.WeatherController)

local TEAL = Color3.fromHex("#3EF2D0")
local TEAL_DEEP = Color3.fromHex("#12A89A")
local DARK = Color3.fromHex("#2E3A3F")
local PARCHMENT = Color3.fromHex("#F4EBD8")
local INK = Color3.fromHex("#2B2A33")
local BRASS = Color3.fromHex("#C8963E")
local MOSS = Color3.fromHex("#5E7F3A")
local STONE = Color3.fromHex("#8C8478")
local WATER = Color3.fromHex("#CFE8F0")
local LEAF = Color3.fromHex("#9AB84A")

-- Places on him, in his own space (feet centre, front +Z).
local CORE = Vector3.new(0, 76, 14)
local NECK = Vector3.new(0, 90, 1.5)
local SHOULDER = Vector3.new(-25.5, 84.5, 0.5)
local ELBOW = Vector3.new(-29, 62, 3)
-- The Basin's water, above his feet.
local WATER_UP = 2

-- How far his arm swings when he points: forward, the forearm a little more, and
-- turned towards the gate by at most this much.
local ARM_LIFT = math.rad(75)
local FORE_LIFT = math.rad(40)
local ARM_TURN_MAX = math.rad(60)

-- The beads of light: paths out from the Core, in his space.
local CONDUIT_PATHS: { { Vector3 } } = {
    { CORE, Vector3.new(0, 88, 8), NECK + Vector3.new(0, 4, 6), Vector3.new(0, 98, 8) },
    { CORE, Vector3.new(14, 84, 10), Vector3.new(24, 86, 5), Vector3.new(29, 64, 6) },
    { CORE, Vector3.new(-14, 84, 10), SHOULDER + Vector3.new(0, 1, 5), ELBOW + Vector3.new(0, 0, 4) },
    { CORE, Vector3.new(0, 54, 12), Vector3.new(11, 40, 9), Vector3.new(11, 8, 9) },
    { CORE, Vector3.new(0, 54, 12), Vector3.new(-11, 40, 9), Vector3.new(-11, 8, 9) },
}
local BEAD_SPEED = 26

-- Where the last moss and stone break away (his space), falling outwards.
local FALL_SPOTS: { Vector3 } = {
    Vector3.new(-22, 90, 4),
    Vector3.new(21, 91, 2),
    Vector3.new(-7, 97, 9),
    Vector3.new(9, 72, 13),
    Vector3.new(-14, 62, 12),
    Vector3.new(24, 66, 7),
    Vector3.new(-27, 72, 7),
    Vector3.new(3, 101, 5),
    Vector3.new(14, 42, 9),
    Vector3.new(-12, 32, 9),
    Vector3.new(7, 84, 12),
    Vector3.new(-5, 50, 12),
    Vector3.new(18, 88, -6),
    Vector3.new(-18, 86, -6),
}
local GRAVITY = 70

-- What the scene tells, under each shot (seconds from the shot's start). No voice:
-- subtitles only, in the valley's Dark Souls tone (lore: Config/Dialogue).
type LoreLine = { at: number, text: string }
local LORE: { [number]: { LoreLine } } = {
    [1] = {
        { at = 0.3, text = "When the hand closed over the valley, he was the last to fall still." },
    },
    [2] = {
        { at = 0.2, text = "The Restorers called him the First. He kept the valley's light, and asked for nothing." },
        { at = 7, text = "They meant to wake him. They ran out of years." },
    },
    [3] = {
        { at = 0.5, text = "Root and stone took him, as they take all things that wait." },
        { at = 5.6, text = "They do not hold him now." },
    },
    [4] = {
        { at = 0.3, text = "He lifts his head, and remembers." },
        { at = 5.6, text = "And he knows the blade you carry." },
    },
    [5] = {
        { at = 0.4, text = "He does not speak. He has no need to." },
        { at = 4, text = "North. Past the gate the Restorers built, and never dared to open." },
    },
    [6] = {
        { at = 0.3, text = "Across the valley, the old lamps answer him." },
    },
}

local GATE_LINES = {
    "Guardian connection established",
    "Destination discovered: the Shattered Desert",
    "Not yet reachable",
}

export type Options = {
    -- True when replayed from the Restorer's Lodge: no reward card.
    replay: boolean?,
}

local GuardianAwakening = {}

-- Everything the scene starts, so a skip (or the end) can stop it all.
type Scene = {
    connections: { RBXScriptConnection },
    debris: { Instance },
    shake: number,
    -- His pose, applied every frame: each moving part's own turn (`extra`, the head and
    -- the arm) inside the turn of his whole upper body (`body`, about the waist).
    starts: { [BasePart]: CFrame },
    extra: { [BasePart]: CFrame },
    upper: { [BasePart]: boolean },
    body: CFrame,
}

-- Where he bends when he straightens (his space), and by how much at most.
local WAIST = Vector3.new(0, 56, 0.5)
local HEAVE = math.rad(3.5)
local HEAVE_RISE = 0.7
-- Pieces that never move with his body: legs, hips, the water and the stones round him.
local STAYS: { [string]: boolean } = {
    GD_LegL = true,
    GD_LegR = true,
    GD_Pelvis = true,
    GD_Overgrowth = true,
    GD_Rubble = true,
    GD_PauldronChunk = true,
    GD_Waterfall = true,
    GD_WaterfallSplash = true,
    VV_Guardian_LegL_Broken = true,
    VV_Guardian_LegR_Broken = true,
    VV_Guardian_Pelvis = true,
    VV_Water_GuardianFalls = true,
}

-- Gives `part` a turn of its own (inside the body's), from where it stood at the start.
local function setExtra(scene: Scene, part: BasePart, move: CFrame)
    if (scene.starts :: { [BasePart]: CFrame? })[part] == nil then
        scene.starts[part] = part.CFrame
    end
    scene.extra[part] = move
end

local function track(scene: Scene, connection: RBXScriptConnection)
    table.insert(scene.connections, connection)
end

local function keep(scene: Scene, instance: Instance): Instance
    table.insert(scene.debris, instance)
    return instance
end

local function ease(t: number): number
    local c = math.clamp(t, 0, 1)
    return c * c * (3 - 2 * c)
end

-- Runs `step(t)` every frame for `seconds` (t from 0 to 1), then once more at 1.
local function animate(scene: Scene, seconds: number, step: (t: number) -> ())
    local started = os.clock()
    local connection: RBXScriptConnection
    connection = RunService.Heartbeat:Connect(function()
        local t = math.min((os.clock() - started) / seconds, 1)
        step(t)
        if t >= 1 then
            connection:Disconnect()
        end
    end)
    track(scene, connection)
end

local function partsNamed(model: Model, names: { string }): { BasePart }
    local wanted: { [string]: boolean } = {}
    for _, name in names do
        wanted[name] = true
    end
    local found: { BasePart } = {}
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") and wanted[descendant.Name] then
            table.insert(found, descendant)
        end
    end
    return found
end

local function partsWith(model: Model, attribute: string): { BasePart }
    local found: { BasePart } = {}
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") and descendant:GetAttribute(attribute) ~= nil then
            table.insert(found, descendant)
        end
    end
    return found
end

local function light(part: BasePart, range: number): PointLight
    local existing = part:FindFirstChild("AwakenGlow")
    if existing ~= nil and existing:IsA("PointLight") then
        return existing
    end
    local created = Instance.new("PointLight")
    created.Name = "AwakenGlow"
    created.Color = TEAL
    created.Range = range
    created.Brightness = 0
    created.Shadows = false
    created.Parent = part
    return created
end

local function burst(scene: Scene, at: Vector3, colours: { Color3 }, count: number, speed: number, size: number)
    local holder = keep(scene, Instance.new("Attachment")) :: Attachment
    holder.WorldPosition = at
    holder.Parent = workspace.Terrain
    local emitter = Instance.new("ParticleEmitter")
    emitter.Color = ColorSequence.new(colours[1], colours[#colours])
    emitter.Size =
        NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 0.3) })
    emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
    emitter.Lifetime = NumberRange.new(0.8, 1.6)
    emitter.Speed = NumberRange.new(speed * 0.5, speed)
    emitter.SpreadAngle = Vector2.new(35, 35)
    emitter.Acceleration = Vector3.new(0, -40, 0)
    emitter.Drag = 1
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.LightInfluence = 1
    emitter.EmissionDirection = Enum.NormalId.Top
    emitter.Enabled = false
    emitter.Parent = holder
    emitter:Emit(count)
end

-- 1. The Core sparks twice, then catches.
local function sparkCore(scene: Scene, hearts: { BasePart }, at: Vector3)
    local originals: { [BasePart]: { color: Color3, material: Enum.Material } } = {}
    for _, heart in hearts do
        originals[heart] = { color = heart.Color, material = heart.Material }
    end
    local function flash(on: boolean)
        for _, heart in hearts do
            local original = originals[heart]
            heart.Color = if on then TEAL else original.color
            heart.Material = if on then Enum.Material.Neon else original.material
            light(heart, 40).Brightness = if on then 6 else 0
        end
    end
    for i, delay in { 0.9, 2.1 } do
        task.delay(delay, function()
            if scene.shake < 0 then
                return
            end
            SoundPlayer.play(Sfx.guardian.spark, at, 1, 1 + i * 0.1)
            flash(true)
            task.wait(0.09)
            flash(false)
            task.wait(0.07)
            flash(true)
            task.wait(0.06)
            flash(false)
        end)
    end
    task.delay(3.4, function()
        if scene.shake < 0 then
            return
        end
        SoundPlayer.play(Sfx.guardian.ignite, at)
        for _, heart in hearts do
            heart.Material = Enum.Material.Neon
            heart.Color = DARK
            TweenService:Create(heart, TweenInfo.new(1.2), { Color = TEAL }):Play()
            local glow = light(heart, 44)
            TweenService:Create(glow, TweenInfo.new(0.6), { Brightness = 9 }):Play()
            task.delay(0.8, function()
                TweenService:Create(glow, TweenInfo.new(1.5), { Brightness = 4 }):Play()
            end)
        end
        scene.shake = 0.25
    end)
end

-- 2. Beads of light along the conduits, and the conduits lighting behind them.
local function runConduits(scene: Scene, feet: Vector3, conduits: { BasePart })
    for _, conduit in conduits do
        conduit.Material = Enum.Material.Neon
        conduit.Color = DARK
        TweenService:Create(conduit, TweenInfo.new(4.5, Enum.EasingStyle.Sine), { Color = TEAL }):Play()
    end
    for index, path in CONDUIT_PATHS do
        local bead = keep(scene, Instance.new("Part")) :: Part
        bead.Shape = Enum.PartType.Ball
        bead.Size = Vector3.new(1.8, 1.8, 1.8)
        bead.Material = Enum.Material.Neon
        bead.Color = TEAL
        bead.Anchored = true
        bead.CanCollide = false
        bead.CanQuery = false
        bead.CanTouch = false
        bead.CastShadow = false
        bead.Position = feet + path[1]
        bead.Parent = workspace
        local glow = light(bead, 14)
        glow.Brightness = 3
        -- Lengths along the path, so each bead keeps the same speed.
        local total = 0
        local lengths: { number } = {}
        for i = 2, #path do
            local length = (path[i] - path[i - 1]).Magnitude
            table.insert(lengths, length)
            total += length
        end
        task.delay((index - 1) * 0.25, function()
            animate(scene, total / BEAD_SPEED, function(t: number)
                local along = t * total
                for i, length in lengths do
                    if along <= length or i == #lengths then
                        local f = if length > 0 then math.min(along / length, 1) else 1
                        bead.Position = feet + path[i]:Lerp(path[i + 1], f)
                        break
                    end
                    along -= length
                end
                if t >= 1 then
                    burst(scene, bead.Position, { TEAL, TEAL_DEEP }, 10, 10, 0.6)
                    bead.Transparency = 1
                    glow.Enabled = false
                end
            end)
        end)
    end
end

-- A falling piece: the art's (ReplicatedStorage.Art.GuardianFall) or a plain stand-in.
local function fallPiece(isMoss: boolean, index: number): BasePart
    local art = ReplicatedStorage:FindFirstChild("Art")
    local kit = if art ~= nil then art:FindFirstChild("GuardianFall") else nil
    local name = if isMoss
        then `VV_Guardian_FallMoss_{(index - 1) % 4 + 1}`
        else `VV_Guardian_FallStone_{(index - 1) % 3 + 1}`
    local source = if kit ~= nil then kit:FindFirstChild(name, true) else nil
    local piece: BasePart
    if source ~= nil and source:IsA("BasePart") then
        piece = source:Clone()
    else
        local part = Instance.new("Part")
        part.Size = if isMoss then Vector3.new(3.4, 1.6, 3) else Vector3.new(2.6, 1.4, 2)
        part.Color = if isMoss then MOSS else STONE
        part.Material = if isMoss then Enum.Material.Grass else Enum.Material.Slate
        piece = part
    end
    piece.Anchored = true
    piece.CanCollide = false
    piece.CanQuery = false
    piece.CanTouch = false
    return piece
end

-- 3. The ground shakes: the last moss and stone break away and fall into the Basin.
local function shed(scene: Scene, feet: Vector3, hidden: { BasePart }, patches: { BasePart })
    scene.shake = 1
    SoundPlayer.play(Sfx.guardian.quake, feet + Vector3.new(0, 40, 60))
    task.delay(0.8, function()
        if scene.shake >= 0 then
            SoundPlayer.play(Sfx.guardian.rocks, feet + Vector3.new(0, 60, 30))
        end
    end)
    task.delay(2.6, function()
        if scene.shake >= 0 then
            SoundPlayer.play(Sfx.guardian.crack, feet + Vector3.new(0, 80, 20))
        end
    end)
    for _, part in hidden do
        TweenService:Create(part, TweenInfo.new(3.5, Enum.EasingStyle.Sine), { Transparency = 1 }):Play()
    end
    for _, patch in patches do
        if patch.Transparency < 1 then
            TweenService:Create(patch, TweenInfo.new(1.2), { Transparency = 1 }):Play()
            burst(scene, patch.Position, { LEAF, MOSS }, 14, 12, 0.7)
        end
    end
    local rng = Random.new(1103)
    local water = feet.Y + WATER_UP
    for i, spot in FALL_SPOTS do
        task.delay(rng:NextNumber(0, 3.6), function()
            if scene.shake < 0 then
                return
            end
            local isMoss = i % 3 ~= 0
            local piece = keep(scene, fallPiece(isMoss, i)) :: BasePart
            local start = feet + spot
            local outward = Vector3.new(spot.X, 0, spot.Z)
            outward = if outward.Magnitude > 0.1 then outward.Unit else Vector3.new(0, 0, 1)
            local velocity = outward * rng:NextNumber(6, 12) + Vector3.new(0, rng:NextNumber(0, 6), 0)
            local spin = Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), rng:NextNumber(-3, 3))
            local position = start
            local turn = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
            piece.CFrame = CFrame.new(position) * turn
            piece.Parent = workspace
            if isMoss then
                burst(scene, start, { LEAF, MOSS }, 8, 8, 0.6)
            end
            local connection: RBXScriptConnection
            connection = RunService.Heartbeat:Connect(function(dt: number)
                velocity -= Vector3.new(0, GRAVITY * dt, 0)
                position += velocity * dt
                turn = turn * CFrame.Angles(spin.X * dt, spin.Y * dt, spin.Z * dt)
                piece.CFrame = CFrame.new(position) * turn
                if position.Y <= water then
                    connection:Disconnect()
                    burst(
                        scene,
                        Vector3.new(position.X, water, position.Z),
                        { WATER, Color3.new(1, 1, 1) },
                        18,
                        22,
                        1.2
                    )
                    piece:Destroy()
                end
            end)
            track(scene, connection)
        end)
    end
end

-- His upper body: everything above the waist that isn't fixed to the ground.
local function findUpper(scene: Scene, clone: Model, feet: Vector3)
    local waistY = feet.Y + WAIST.Y
    for _, descendant in clone:GetDescendants() do
        if not descendant:IsA("BasePart") or STAYS[descendant.Name] then
            continue
        end
        local name = descendant.Name
        local onBody = string.sub(name, 1, 3) == "GD_" or string.sub(name, 1, 12) == "VV_Guardian_"
        -- His arms hang below the waist, but they move with his shoulders.
        local arm = string.find(name, "Arm") ~= nil
        if onBody and (arm or descendant.Position.Y > waistY - 6) then
            scene.upper[descendant] = true
            scene.starts[descendant] = descendant.CFrame
        end
    end
end

-- His first breath: the chest straightens a few degrees and rises, then settles.
local function heave(scene: Scene, feet: Vector3, seconds: number)
    local hinge = CFrame.new(feet + WAIST)
    animate(scene, seconds, function(t: number)
        local f = math.sin(math.pi * ease(t))
        scene.body = CFrame.new(0, HEAVE_RISE * f, 0) * hinge * CFrame.Angles(-HEAVE * f, 0, 0) * hinge:Inverse()
    end)
end

-- 4. The head lifts from its bow, then the eyes ignite.
local function liftHead(scene: Scene, feet: Vector3, heads: { BasePart }, eyes: { BasePart })
    SoundPlayer.play(Sfx.guardian.grind, feet + NECK)
    -- Each part keeps the turn and pivot the world builder gave it (GuardianMesh).
    for _, part in heads do
        local degrees = part:GetAttribute("AwakenedTurnX")
        local pivot = part:GetAttribute("AwakenedPivot")
        if type(degrees) == "number" and typeof(pivot) == "Vector3" then
            local hinge = CFrame.new(pivot)
            animate(scene, 5, function(t: number)
                setExtra(scene, part, hinge * CFrame.Angles(math.rad(degrees) * ease(t), 0, 0) * hinge:Inverse())
            end)
        end
    end
    task.delay(5.3, function()
        if scene.shake < 0 then
            return
        end
        SoundPlayer.play(Sfx.guardian.eyes, feet + NECK)
        for _, eye in eyes do
            eye.Material = Enum.Material.Neon
            eye.Color = DARK
            TweenService:Create(eye, TweenInfo.new(0.5), { Color = TEAL }):Play()
            local glow = light(eye, 34)
            TweenService:Create(glow, TweenInfo.new(0.4), { Brightness = 8 }):Play()
            task.delay(0.6, function()
                TweenService:Create(glow, TweenInfo.new(1.2), { Brightness = 3 }):Play()
            end)
        end
    end)
end

-- 5. He raises his right arm and points at `target`. Returns false without the split art.
local function pointArm(scene: Scene, clone: Model, feet: Vector3, target: Vector3): boolean
    local upper = partsNamed(clone, { "GD_ArmR_Upper" })
    local open = partsNamed(clone, { "GD_ArmR_Fore", "GD_ArmR_ForeConduit", "GD_ArmR_ForeMoss" })
    -- The pointing hand (a fist, one finger out), swapped in for the open hand as he lifts.
    local pointing = partsNamed(clone, { "GD_ArmR_ForePoint", "GD_ArmR_ForePointMoss", "GD_ArmR_ForePointConduit" })
    if #upper == 0 or #open == 0 then
        return false
    end
    local fore: { BasePart } = table.clone(open)
    for _, part in pointing do
        table.insert(fore, part)
    end
    local function swapHands()
        if #pointing == 0 then
            return
        end
        local names: { [string]: boolean } = {}
        for _, part in pointing do
            names[part.Name] = true
            if part.Name == "GD_ArmR_ForePointMoss" then
                -- His moss has already fallen by now.
                continue
            end
            local shown = part:GetAttribute("PointShownTransparency")
            part.Transparency = if type(shown) == "number" then shown else 0
            if part.Name == "GD_ArmR_ForePointConduit" then
                part.Material = Enum.Material.Neon
                part.Color = TEAL
            end
        end
        for _, part in open do
            -- The open hand's moss and conduit go only if the pointing hand has its own.
            local partner = string.gsub(part.Name, "^GD_ArmR_Fore", "GD_ArmR_ForePoint")
            if part.Name == "GD_ArmR_Fore" or names[partner] then
                part.Transparency = 1
            end
        end
    end
    local shoulder = feet + SHOULDER
    local elbow = feet + ELBOW
    local toward = target - shoulder
    local yaw = math.clamp(math.atan2(toward.X, toward.Z), -ARM_TURN_MAX, ARM_TURN_MAX)
    local function upperMoveAt(t: number): CFrame
        local e = ease(t)
        local swing = CFrame.Angles(0, yaw * e, 0) * CFrame.Angles(-ARM_LIFT * e, 0, 0)
        return CFrame.new(shoulder) * swing * CFrame.new(-shoulder)
    end
    SoundPlayer.play(Sfx.guardian.arm, shoulder)
    animate(scene, 3.6, function(t: number)
        local e = ease(t)
        local swing = CFrame.Angles(0, yaw * e, 0) * CFrame.Angles(-ARM_LIFT * e, 0, 0)
        local upperMove = CFrame.new(shoulder) * swing * CFrame.new(-shoulder)
        for _, part in upper do
            setExtra(scene, part, upperMove)
        end
        local movedElbow = upperMove * elbow
        local foreMove = CFrame.new(movedElbow) * swing * CFrame.Angles(-FORE_LIFT * e, 0, 0) * CFrame.new(-elbow)
        for _, part in fore do
            setExtra(scene, part, foreMove)
        end
    end)
    -- Stone dust shakes off the arm as it rises, and hides the moment the open hand
    -- becomes the pointing fist.
    task.delay(1.3, function()
        if scene.shake >= 0 then
            burst(scene, (upperMoveAt(1.3 / 3.6) * elbow), { STONE, Color3.fromHex("#B8AE9C") }, 36, 14, 1.4)
            swapHands()
        end
    end)
    return true
end

-- 6. The trail lanterns light in a wave from him outwards, over `seconds`.
local function lanternWave(scene: Scene, feet: Vector3, seconds: number): { BasePart }
    local lamps: { BasePart } = {}
    local farthest = 1
    for _, lamp in CollectionService:GetTagged("NightLamp") do
        if lamp:IsA("BasePart") then
            table.insert(lamps, lamp)
            farthest = math.max(farthest, (lamp.Position - feet).Magnitude)
        end
    end
    animate(scene, seconds + 0.6, function(t: number)
        local reach = t * (seconds + 0.6) / seconds * farthest
        for _, lamp in lamps do
            local distance = (lamp.Position - feet).Magnitude
            local lit = math.clamp((reach - distance) / (farthest * 0.12), 0, 1)
            local current = lamp:GetAttribute("ForceLit")
            if type(current) ~= "number" or lit > current then
                lamp:SetAttribute("ForceLit", lit)
            end
        end
        WeatherController.refreshLights()
    end)
    return lamps
end

local function settleLanterns(lamps: { BasePart })
    for _, lamp in lamps do
        lamp:SetAttribute("ForceLit", nil)
    end
    WeatherController.refreshLights()
end

-- The hologram of the Shattered Desert: the art (ReplicatedStorage.Art.GatewayDiorama,
-- origin at the dune slab's underside, front -Z) or a simple stand-in of the same size.
local function buildDiorama(): Model
    local art = ReplicatedStorage:FindFirstChild("Art")
    local source = if art ~= nil then art:FindFirstChild("GatewayDiorama") else nil
    local model: Model
    if source ~= nil and source:IsA("Model") then
        model = source:Clone()
        local dunes = model:FindFirstChild("VV_Gateway_Diorama_Dunes", true)
        if dunes ~= nil and dunes:IsA("BasePart") then
            model.WorldPivot = dunes:GetPivot()
        end
    else
        model = Instance.new("Model")
        local function block(name: string, size: Vector3, cframe: CFrame, shape: Enum.PartType?)
            local part = Instance.new("Part")
            part.Name = name
            part.Size = size
            part.CFrame = cframe
            if shape ~= nil then
                part.Shape = shape
            end
            part.Parent = model
        end
        block("Dunes", Vector3.new(30, 1.5, 12), CFrame.new(0, 0.75, 0))
        block("Ridge1", Vector3.new(12, 3, 4), CFrame.new(-8, 2, -2) * CFrame.Angles(0, 0.4, 0.25))
        block("Ridge2", Vector3.new(10, 2.5, 4), CFrame.new(9, 1.8, 3) * CFrame.Angles(0, -0.3, -0.2))
        block(
            "Hull",
            Vector3.new(14, 5, 5),
            CFrame.new(1, 3, -1) * CFrame.Angles(0, 0.2, math.rad(18)),
            Enum.PartType.Cylinder
        )
        block("Drill", Vector3.new(4, 3, 3), CFrame.new(8.5, 5.4, 0.5) * CFrame.Angles(0, 0.2, math.rad(18)))
        block(
            "Ring",
            Vector3.new(0.8, 7, 7),
            CFrame.new(-1, 6.5, -1.4) * CFrame.Angles(0, 0.2, 0),
            Enum.PartType.Cylinder
        )
        block("Pillar1", Vector3.new(1.2, 5, 1.2), CFrame.new(-12, 3, 3))
        block("Pillar2", Vector3.new(1.2, 3.5, 1.2), CFrame.new(-10, 2.3, -4) * CFrame.Angles(0, 0, 0.3))
        block("Pillar3", Vector3.new(1.2, 4.2, 1.2), CFrame.new(12.5, 2.6, -3.5))
        model.WorldPivot = CFrame.new()
    end
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.Anchored = true
            descendant.CanCollide = false
            descendant.CanQuery = false
            descendant.CanTouch = false
            descendant.CastShadow = false
            descendant.Color = TEAL
            -- Neon, not ForceField: the art has no UVs for a ForceField pattern to follow.
            descendant.Material = Enum.Material.Neon
        elseif descendant:IsA("SurfaceAppearance") or descendant:IsA("Decal") or descendant:IsA("Texture") then
            descendant:Destroy()
        end
    end
    model.Name = "ShatteredDesertHologram"
    return model
end

local function setDioramaTransparency(model: Model, transparency: number)
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.Transparency = transparency
        end
    end
end

-- The spot over the World Gate, facing the Camp square, or nil without the gate art.
local function gateSpot(): CFrame?
    local spot = CollectionService:GetTagged("WorldGateProjection")[1]
    if spot ~= nil and spot:IsA("BasePart") then
        -- The hologram's front is its -Z; the spot's +Z faces the square.
        return spot.CFrame * CFrame.Angles(0, math.pi, 0)
    end
    return nil
end

-- Keeps a hologram hovering and slowly turning over `spot` until `alive()` is false.
local function hover(model: Model, spot: CFrame, alive: () -> boolean): RBXScriptConnection
    local started = os.clock()
    local connection: RBXScriptConnection
    connection = RunService.Heartbeat:Connect(function()
        if not alive() or model.Parent == nil then
            connection:Disconnect()
            return
        end
        local t = os.clock() - started
        model:PivotTo(spot * CFrame.new(0, math.sin(t * 0.8) * 0.4, 0) * CFrame.Angles(0, math.sin(t * 0.15) * 0.35, 0))
    end)
    return connection
end

-- A line of the gate's message, typed onto the screen in hologram teal.
local function gateLine(scene: Scene, gui: ScreenGui, text: string, row: number)
    local label = keep(scene, Instance.new("TextLabel")) :: TextLabel
    label.BackgroundTransparency = 1
    label.AnchorPoint = Vector2.new(0.5, 0)
    label.Position = UDim2.fromScale(0.5, 0.14 + row * 0.07)
    label.Size = UDim2.fromScale(0.8, 0.055)
    label.Font = Enum.Font.GothamBold
    label.TextScaled = true
    label.TextColor3 = if row == 3 then PARCHMENT else TEAL
    label.TextStrokeColor3 = INK
    label.TextStrokeTransparency = 0.35
    label.Text = text
    label.MaxVisibleGraphemes = 0
    label.Parent = gui
    local count = utf8.len(text) or #text
    animate(scene, math.max(count / 28, 0.5), function(t: number)
        label.MaxVisibleGraphemes = math.floor(t * count + 0.5)
    end)
end

-- The reward card at the end (not on a replay).
local function rewardCard(gui: ScreenGui)
    local definition = Colossi.get("Guardian")
    local parts: { string } = { `{definition.awakeningXp} XP` }
    for _, itemId: Items.ItemId in Items.order do
        local amount = definition.awakeningReward[itemId]
        if amount ~= nil then
            table.insert(parts, `{amount} {Items.get(itemId).displayName}`)
        end
    end
    local card = Instance.new("Frame")
    card.AnchorPoint = Vector2.new(0.5, 0.5)
    card.Position = UDim2.fromScale(0.5, 0.45)
    card.Size = UDim2.fromOffset(0, 0)
    card.BackgroundColor3 = PARCHMENT
    card.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 14)
    corner.Parent = card
    local stroke = Instance.new("UIStroke")
    stroke.Color = BRASS
    stroke.Thickness = 4
    stroke.Parent = card
    local function line(text: string, y: number, height: number, font: Enum.Font, color: Color3)
        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.Position = UDim2.fromScale(0.06, y)
        label.Size = UDim2.fromScale(0.88, height)
        label.Font = font
        label.TextScaled = true
        label.TextColor3 = color
        label.Text = text
        label.Parent = card
    end
    line("The Guardian has awakened", 0.1, 0.3, Enum.Font.FredokaOne, INK)
    line(table.concat(parts, "  ·  "), 0.5, 0.2, Enum.Font.GothamMedium, INK)
    line("The way north is found. It is not yet open.", 0.74, 0.16, Enum.Font.GothamMedium, BRASS)
    TweenService:Create(card, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Size = UDim2.fromOffset(460, 150),
    }):Play()
end

-- The World Gate's own pieces, found by tag (only with the CampExtras art).
local function gatePieces(): (BasePart?, BasePart?, BasePart?)
    local function first(tag: string): BasePart?
        local found = CollectionService:GetTagged(tag)[1]
        return if found ~= nil and found:IsA("BasePart") then found else nil
    end
    return first("WorldGateGlow"), first("WorldGatePortal"), first("WorldGateLabel")
end

-- Plays the awakening on `root` (the real Guardian) and returns once it ends or is skipped.
function GuardianAwakening.play(root: Model, options: Options)
    local shot = Cinematic.begin()
    if shot == nil then
        return
    end
    local scene: Scene = {
        connections = {},
        debris = {},
        shake = 0,
        starts = {},
        extra = {},
        upper = {},
        body = CFrame.identity,
    }
    local home = shot.camera.CFrame
    local clone = AwakeningCinematic.cloneFor(root)
    clone.Parent = workspace
    AwakeningCinematic.setHidden(root, true)
    GuardianAwakening.applyWorld(false)
    MusicController.override("GuardianAwakening")

    local feetValue = root:GetAttribute("FeetAt")
    local feet: Vector3 = if typeof(feetValue) == "Vector3" then feetValue else root:GetPivot().Position
    local function at(offset: Vector3): Vector3
        return feet + offset
    end
    local spot = gateSpot()
    local gateTarget = if spot ~= nil then spot.Position else at(Vector3.new(0, 40, 320))

    -- A camera that eases between two framings over `seconds`, with the scene's shake.
    local function move(fromEye: Vector3, fromLook: Vector3, toEye: Vector3, toLook: Vector3, seconds: number)
        shot:follow(function(elapsed: number): CFrame
            local e = ease(elapsed / seconds)
            local eye = fromEye:Lerp(toEye, e)
            local look = fromLook:Lerp(toLook, e)
            local shake = math.max(scene.shake, 0)
            local wobble = Vector3.new(
                math.noise(elapsed * 6, 1.3),
                math.noise(elapsed * 6, 7.1),
                math.noise(elapsed * 6, 4.7)
            ) * shake * 1.6
            return CFrame.lookAt(eye + wobble, look + wobble * 0.5)
        end)
    end

    local hearts = partsNamed(clone, { "GD_Core_Heart", "VV_Guardian_Core_Dormant" })
    local conduits = partsNamed(clone, { "GD_Conduits", "GD_ArmR_ForeConduit" })
    local eyes = partsNamed(clone, { "GD_Eyes" })
    local hidden = partsWith(clone, "AwakenedHidden")
    local heads = partsWith(clone, "AwakenedTurnX")
    local patches = partsNamed(clone, { "VV_Guardian_Moss", "VV_Guardian_Vine" })
    local lamps: { BasePart } = {}
    findUpper(scene, clone, feet)
    -- His pose, every frame (after the animations above have set it).
    track(
        scene,
        RunService.Heartbeat:Connect(function()
            for part, start in scene.starts do
                local extra = scene.extra[part] or CFrame.identity
                part.CFrame = if scene.upper[part] then scene.body * extra * start else extra * start
            end
        end)
    )

    -- The lore, line by line under each shot (LORE), unless skipped by then.
    local function tell(shotIndex: number)
        local lines: { LoreLine }? = (LORE :: { [number]: { LoreLine }? })[shotIndex]
        if lines == nil then
            return
        end
        for _, entry in lines do
            task.delay(entry.at, function()
                if scene.shake >= 0 then
                    shot:caption(entry.text)
                end
            end)
        end
    end

    local ok = true
    -- 1. The Core.
    move(at(Vector3.new(14, 82, 52)), at(CORE), at(Vector3.new(9, 79, 38)), at(CORE), 7)
    SoundPlayer.play(Sfx.guardian.hum, at(CORE), 0.6)
    sparkCore(scene, hearts, at(CORE))
    tell(1)
    ok = shot:wait(7)
    -- 2. Up the conduits, and the light spreading over him from the Core.
    if ok then
        runConduits(scene, feet, conduits)
        SoundPlayer.play(Sfx.guardian.hum, at(CORE))
        for _, heart in hearts do
            local glow = light(heart, 44)
            TweenService:Create(glow, TweenInfo.new(5, Enum.EasingStyle.Sine), { Range = 90, Brightness = 5 }):Play()
        end
        tell(2)
        move(
            at(Vector3.new(0, 62, 82)),
            at(Vector3.new(0, 70, 8)),
            at(Vector3.new(-6, 100, 86)),
            at(Vector3.new(0, 92, 4)),
            11
        )
        ok = shot:wait(11)
    end
    -- 3. The shaking and the falling moss.
    if ok then
        shed(scene, feet, hidden, patches)
        tell(3)
        move(
            at(Vector3.new(80, 30, 160)),
            at(Vector3.new(0, 60, 0)),
            at(Vector3.new(60, 36, 150)),
            at(Vector3.new(0, 64, 0)),
            9.5
        )
        animate(scene, 9.5, function(t: number)
            scene.shake = if scene.shake < 0 then scene.shake else 1 - 0.7 * t
        end)
        ok = shot:wait(9.5)
    end
    -- 4. The head lifts, the eyes light.
    if ok then
        scene.shake = 0.15
        liftHead(scene, feet, heads, eyes)
        heave(scene, feet, 6.8)
        tell(4)
        move(
            at(Vector3.new(8, 14, 58)),
            at(Vector3.new(0, 92, 2)),
            at(Vector3.new(5, 18, 50)),
            at(Vector3.new(0, 98, 6)),
            9.5
        )
        ok = shot:wait(9.5)
    end
    -- 5. He points to the World Gate.
    if ok then
        scene.shake = 0
        local eye = at(Vector3.new(-62, 118, -46))
        local look = at(SHOULDER) + (gateTarget - at(SHOULDER)).Unit * 120
        if pointArm(scene, clone, feet, gateTarget) then
            tell(5)
            move(eye, look, eye + Vector3.new(4, 2, 8), look, 9.5)
            ok = shot:wait(9.5)
        end
    end
    -- 6. The valley lights up.
    if ok then
        lamps = lanternWave(scene, feet, 4.5)
        tell(6)
        move(at(Vector3.new(-40, 200, -120)), gateTarget, at(Vector3.new(-30, 185, -96)), gateTarget, 6.5)
        ok = shot:wait(6.5)
    end
    -- 7. The World Gate and the Shattered Desert.
    if ok and spot ~= nil then
        shot:caption(nil)
        local glow, portal = gatePieces()
        if glow ~= nil then
            glow.Material = Enum.Material.Neon
            TweenService:Create(glow, TweenInfo.new(1.5), { Color = TEAL }):Play()
        end
        if portal ~= nil then
            TweenService:Create(portal, TweenInfo.new(2), { Color = TEAL, Transparency = 0.2 }):Play()
        end
        SoundPlayer.play(Sfx.guardian.gate, spot.Position)
        local hologram = buildDiorama()
        keep(scene, hologram)
        hologram:PivotTo(spot)
        hologram:ScaleTo(0.05)
        setDioramaTransparency(hologram, 0.1)
        hologram.Parent = workspace
        task.delay(0.8, function()
            if scene.shake < 0 then
                return
            end
            animate(scene, 2.2, function(t: number)
                hologram:ScaleTo(0.05 + 0.95 * ease(t))
            end)
            local playing = true
            track(
                scene,
                hover(hologram, spot, function()
                    return playing and scene.shake >= 0
                end)
            )
        end)
        local front = spot * CFrame.Angles(0, math.pi, 0)
        local eye = (front * CFrame.new(0, -12, 46)).Position
        local nearer = (front * CFrame.new(0, -10, 34)).Position
        move(eye, spot.Position + Vector3.new(0, 2, 0), nearer, spot.Position + Vector3.new(0, 3, 0), 9)
        for row, text in GATE_LINES do
            task.delay(2.4 + (row - 1) * 2.1, function()
                if scene.shake >= 0 then
                    SoundPlayer.play(Sfx.guardian.line, spot.Position, 1, 0.9 + row * 0.1)
                    gateLine(scene, shot.gui, text, row)
                end
            end)
        end
        ok = shot:wait(9.5)
    end
    -- 8. Back to the player.
    if ok then
        shot:caption(nil)
        for _, item in scene.debris do
            if item:IsA("TextLabel") then
                TweenService:Create(item, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 })
                    :Play()
            end
        end
        if options.replay ~= true then
            rewardCard(shot.gui)
        end
        shot:tween(home, 1.4)
        ok = shot:wait(if options.replay == true then 1.4 else 3.4)
    end

    -- The end, or a skip: stop everything and hand back to the real Guardian.
    scene.shake = -1
    for _, connection in scene.connections do
        connection:Disconnect()
    end
    for _, item in scene.debris do
        item:Destroy()
    end
    settleLanterns(lamps)
    shot:finish()
    clone:Destroy()
    AwakeningCinematic.setHidden(root, false)
    MusicController.override(nil)
end

--[[
    The World Gate after the awakening, for this player only: its ring lit teal, the
    sealed sheet brighter, "Connected · not yet reachable", and a faint hologram of
    the Shattered Desert hovering over it. False puts the sealed gate back.
]]
local worldAwake = false
local standing: Model? = nil
local remembered: { [Instance]: { color: Color3, material: Enum.Material, transparency: number, text: string? } } = {}

local function rememberGate(instance: Instance, part: BasePart?)
    if remembered[instance] ~= nil then
        return
    end
    local subtitle = instance:FindFirstChild("Subtitle", true)
    remembered[instance] = {
        color = if part ~= nil then part.Color else Color3.new(),
        material = if part ~= nil then part.Material else Enum.Material.SmoothPlastic,
        transparency = if part ~= nil then part.Transparency else 0,
        text = if subtitle ~= nil and subtitle:IsA("TextLabel") then subtitle.Text else nil,
    }
end

local function drawWorld()
    local awake = worldAwake
    local glow, portal, label = gatePieces()
    if glow ~= nil then
        rememberGate(glow, glow)
        local unlocked = glow:GetAttribute("UnlockedColor")
        local original = remembered[glow]
        glow.Color = if awake then (if typeof(unlocked) == "Color3" then unlocked else TEAL) else original.color
        glow.Material = if awake then Enum.Material.Neon else original.material
    end
    if portal ~= nil then
        rememberGate(portal, portal)
        local original = remembered[portal]
        portal.Color = if awake then TEAL else original.color
        portal.Transparency = if awake then 0.25 else original.transparency
    end
    if label ~= nil then
        rememberGate(label, nil)
        local subtitle = label:FindFirstChild("Subtitle", true)
        local text = label:GetAttribute("AwakenedSubtitle")
        if subtitle ~= nil and subtitle:IsA("TextLabel") then
            local original = remembered[label].text
            subtitle.Text = if awake and type(text) == "string" then text else (original or subtitle.Text)
        end
    end
    local spot = gateSpot()
    local existing = standing
    if awake and spot ~= nil then
        if not existing then
            local hologram = buildDiorama()
            setDioramaTransparency(hologram, 0.55)
            hologram:PivotTo(spot)
            hologram.Parent = workspace
            standing = hologram
            hover(hologram, spot, function()
                return standing == hologram
            end)
        end
    elseif existing then
        standing = nil
        existing:Destroy()
    end
end

function GuardianAwakening.applyWorld(awake: boolean)
    if awake == worldAwake and (standing or not awake) then
        return
    end
    worldAwake = awake
    drawWorld()
end

-- The gate's pieces can stream in after the state: draw them as they arrive.
for _, tag in { "WorldGateGlow", "WorldGatePortal", "WorldGateLabel", "WorldGateProjection" } do
    CollectionService:GetInstanceAddedSignal(tag):Connect(function()
        task.defer(drawWorld)
    end)
end

return GuardianAwakening
