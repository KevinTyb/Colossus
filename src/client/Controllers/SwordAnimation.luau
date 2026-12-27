--!strict

--[[
    How the Restorer's Blade moves, on every screen, done in code so no animation upload
    is needed (poses in Shared/Combat/SwordPoses).

    While a character holds the sword it is carried low and forward. A swing plays one
    move of the combo (left swipe, right swipe, overhead slash) with a trail behind the
    blade; holding the strike button sinks into the charging stance (head bowed, right
    foot back, low), with a ring of light growing under the feet, and the release is a
    wide lunging sweep with a shockwave.

    Like the punch, the pose is added to each joint's Transform after the Animator has
    written it (in Stepped), so it layers on the walk and idle animations, and works
    with Motor6D and AnimationConstraint joints alike. R15 only; other rigs keep still.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("Config"):WaitForChild("CombatConfig"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local SwordConfig = require(Shared:WaitForChild("Config"):WaitForChild("SwordConfig"))
local SwordPoses = require(Shared:WaitForChild("Combat"):WaitForChild("SwordPoses"))

local SoundPlayer = require(script.Parent.SoundPlayer)

local SWORD_NAME = "EngineeringGauntlet"
-- Seconds to sink into the charging stance.
local STANCE_BLEND = 0.22

local SwordAnimation = {}

type Joint = any
type Joints = { [string]: Joint }

type State = {
    character: Model,
    sword: Instance,
    joints: Joints,
    upperLeg: number,
    lowerLeg: number,
    current: SwordPoses.Pose,
    move: SwordPoses.Track?,
    moveStart: number,
    moveFrom: SwordPoses.Pose,
    moveCharge: number,
    hitDone: boolean,
    charging: boolean,
    chargeStart: number,
    chargeFrom: SwordPoses.Pose,
    readyDone: boolean,
    trail: Trail?,
    light: PointLight?,
    ring: BasePart?,
}

local states: { [Model]: State } = {}

-- What this module last added to each joint, so it comes off again when the Animator
-- didn't rewrite that joint this frame (otherwise the pose would pile up).
local applied: { [Joint]: { set: CFrame, extra: CFrame } } = setmetatable({}, { __mode = "k" }) :: any

local function base(joint: Joint): CFrame
    local current: CFrame = joint.Transform
    local last = applied[joint]
    if last ~= nil and current:FuzzyEq(last.set, 1e-4) then
        return current * last.extra:Inverse()
    end
    return current
end

local function add(joint: Joint?, extra: CFrame)
    if joint == nil then
        return
    end
    local set = base(joint) * extra
    joint.Transform = set
    applied[joint] = { set = set, extra = extra }
end

local function isJoint(instance: Instance?): boolean
    return instance ~= nil and (instance:IsA("Motor6D") or instance:IsA("AnimationConstraint"))
end

-- The joint called `name` inside the body part `partName` (or anywhere, failing that).
local function joint(character: Model, partName: string, name: string): Joint?
    local part = character:FindFirstChild(partName)
    local found = if part ~= nil then part:FindFirstChild(name) else nil
    if not isJoint(found) then
        found = character:FindFirstChild(name, true)
    end
    return if isJoint(found) then found else nil
end

local function findJoints(character: Model): Joints
    local joints: Joints = {}
    local specs: { [string]: { string } } = {
        shoulder = { "RightUpperArm", "RightShoulder" },
        elbow = { "RightLowerArm", "RightElbow" },
        wrist = { "RightHand", "RightWrist" },
        leftShoulder = { "LeftUpperArm", "LeftShoulder" },
        waist = { "UpperTorso", "Waist" },
        root = { "LowerTorso", "Root" },
        neck = { "Head", "Neck" },
        rightHip = { "RightUpperLeg", "RightHip" },
        rightKnee = { "RightLowerLeg", "RightKnee" },
        leftHip = { "LeftUpperLeg", "LeftHip" },
        leftKnee = { "LeftLowerLeg", "LeftKnee" },
    }
    for key, spec in specs do
        joints[key] = joint(character, spec[1], spec[2])
    end
    return joints
end

local function sizeY(character: Model, name: string, fallback: number): number
    local part = character:FindFirstChild(name)
    return if part ~= nil and part:IsA("BasePart") then part.Size.Y else fallback
end

local function auraColor(state: State): Color3
    local color = state.sword:GetAttribute("AuraColor")
    return if typeof(color) == "Color3" then color else Color3.fromHex(SwordConfig.AuraColorHex)
end

local function swordPart(sword: Instance, name: string): BasePart?
    local part = sword:FindFirstChild(name)
    return if part ~= nil and part:IsA("BasePart") then part else nil
end

-- The second strand of its aura, once the blade has awakened.
local function secondColor(sword: Instance): Color3
    local color = sword:GetAttribute("SecondColor")
    return if typeof(color) == "Color3" then color else Color3.fromHex(SwordConfig.DarkColorHex)
end

-- A trail between the blade's two ends, shown while it swings.
local function makeTrail(sword: Instance, color: Color3): Trail?
    local blade = swordPart(sword, "Blade")
    if blade == nil then
        return nil
    end
    local baseMarker = swordPart(sword, "AuraBase")
    local tipMarker = swordPart(sword, "AuraTip")
    local from, to
    if baseMarker ~= nil and tipMarker ~= nil then
        from = blade.CFrame:PointToObjectSpace(baseMarker.Position)
        to = blade.CFrame:PointToObjectSpace(tipMarker.Position)
    else
        -- Along the blade's longest side.
        local size = blade.Size
        local axis = if size.X >= size.Y and size.X >= size.Z
            then Vector3.xAxis * size.X
            elseif size.Y >= size.Z then Vector3.yAxis * size.Y
            else Vector3.zAxis * size.Z
        from, to = -axis * 0.35, axis * 0.5
    end
    local a0 = Instance.new("Attachment")
    a0.Name = "TrailBase"
    a0.Position = from
    a0.Parent = blade
    local a1 = Instance.new("Attachment")
    a1.Name = "TrailTip"
    a1.Position = to
    a1.Parent = blade
    local trail = Instance.new("Trail")
    trail.Attachment0 = a0
    trail.Attachment1 = a1
    -- The awakened blade leaves a trail that burns from red into darkness.
    trail.Color = if sword:GetAttribute("AuraFused") == true
        then ColorSequence.new(color, secondColor(sword))
        else ColorSequence.new(color)
    trail.LightEmission = 0.8
    trail.Lifetime = 0.16
    trail.MinLength = 0.05
    trail.FaceCamera = false
    trail.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.35),
        NumberSequenceKeypoint.new(1, 1),
    })
    trail.WidthScale = NumberSequence.new(1, 0.4)
    trail.Enabled = false
    trail.Parent = blade
    return trail
end

local function rootOf(character: Model): BasePart?
    local root = character:FindFirstChild("HumanoidRootPart")
    return if root ~= nil and root:IsA("BasePart") then root else nil
end

-- Where the character's feet are, under the root.
local function feet(character: Model, root: BasePart): Vector3
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local hip = if humanoid ~= nil then humanoid.HipHeight else 2
    return root.Position - Vector3.new(0, hip + root.Size.Y / 2 - 0.1, 0)
end

local function flatDisc(name: string, color: Color3, diameter: number, transparency: number): Part
    local disc = Instance.new("Part")
    disc.Name = name
    disc.Shape = Enum.PartType.Cylinder
    disc.Material = Enum.Material.Neon
    disc.Color = color
    disc.Size = Vector3.new(0.12, diameter, diameter)
    disc.Transparency = transparency
    disc.Anchored = true
    disc.CanCollide = false
    disc.CanQuery = false
    disc.CanTouch = false
    disc.CastShadow = false
    return disc
end

local LYING = CFrame.Angles(0, 0, math.pi / 2)

local function clearCharge(state: State)
    state.charging = false
    local ring = state.ring
    if ring ~= nil then
        ring:Destroy()
        state.ring = nil
    end
    local light = state.light
    if light ~= nil then
        light.Brightness = 0
    end
end

local function stateFor(character: Model?): State?
    if character == nil then
        return nil
    end
    local sword = character:FindFirstChild(SWORD_NAME)
    -- A sword on the back (the pick is out) isn't held.
    if sword == nil or sword:GetAttribute("Style") ~= "Sword" or sword:GetAttribute("Holstered") == true then
        return nil
    end
    local existing = states[character]
    if existing ~= nil and existing.sword == sword then
        return existing
    end
    if character:FindFirstChild("RightUpperArm") == nil then
        return nil
    end
    local state: State = {
        character = character,
        sword = sword,
        joints = findJoints(character),
        upperLeg = sizeY(character, "RightUpperLeg", 1.2),
        lowerLeg = sizeY(character, "RightLowerLeg", 1.2) + sizeY(character, "RightFoot", 0.3) * 0.6,
        current = if existing ~= nil then existing.current else {},
        move = nil,
        moveStart = 0,
        moveFrom = {},
        moveCharge = 0,
        hitDone = true,
        charging = false,
        chargeStart = 0,
        chargeFrom = {},
        readyDone = false,
        trail = nil,
        light = nil,
        ring = nil,
    }
    if existing ~= nil then
        clearCharge(existing)
        -- A sword swapped mid-move (the blade awakening) carries on with that move.
        state.move = existing.move
        state.moveStart = existing.moveStart
        state.moveFrom = existing.moveFrom
        state.moveCharge = existing.moveCharge
        state.hitDone = existing.hitDone
    end
    state.trail = makeTrail(sword, auraColor(state))
    local blade = swordPart(sword, "Blade")
    if blade ~= nil then
        local light = Instance.new("PointLight")
        light.Name = "ChargeGlow"
        light.Color = auraColor(state)
        light.Range = 10
        light.Brightness = 0
        light.Shadows = false
        light.Parent = blade
        state.light = light
    end
    states[character] = state
    return state
end

local function applyPose(state: State, pose: SwordPoses.Pose)
    local function g(name: string): number
        return math.rad(pose[name] or 0)
    end
    local j = state.joints
    add(
        j.shoulder,
        CFrame.Angles(0, g("armYaw"), 0)
            * CFrame.Angles(0, 0, g("armOut"))
            * CFrame.Angles(g("armPitch"), 0, 0)
            * CFrame.Angles(0, g("armRoll"), 0)
    )
    add(j.elbow, CFrame.Angles(g("elbow"), 0, 0))
    add(j.wrist, CFrame.Angles(g("wrist"), 0, 0))
    add(j.leftShoulder, CFrame.Angles(0, 0, -g("lArmOut")) * CFrame.Angles(g("lArmPitch"), 0, 0))
    add(j.waist, CFrame.Angles(0, g("waistYaw"), 0) * CFrame.Angles(-g("waistBend"), 0, 0))
    add(j.neck, CFrame.Angles(-g("neckBow"), 0, 0))
    add(j.rightHip, CFrame.Angles(g("rHip"), 0, 0))
    add(j.rightKnee, CFrame.Angles(-g("rKnee"), 0, 0))
    add(j.leftHip, CFrame.Angles(g("lHip"), 0, 0))
    add(j.leftKnee, CFrame.Angles(-g("lKnee"), 0, 0))
    local drop = SwordPoses.legDrop(pose, state.upperLeg, state.lowerLeg)
    add(j.root, CFrame.new(0, -drop, 0) * CFrame.Angles(-g("rootLean"), 0, 0))
end

local function shockwave(state: State, ahead: number, reach: number)
    local root = rootOf(state.character)
    if root == nil then
        return
    end
    local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
    look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
    local centre = feet(state.character, root) + look * ahead
    local wave = flatDisc("SwordShockwave", auraColor(state), 3, 0.2)
    wave.CFrame = CFrame.new(centre) * LYING
    wave.Parent = workspace
    TweenService:Create(wave, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = Vector3.new(0.12, reach, reach),
        Transparency = 1,
    }):Play()
    task.delay(0.4, function()
        wave:Destroy()
    end)
end

local function onHit(state: State)
    local root = rootOf(state.character)
    if root == nil then
        return
    end
    if state.move == SwordPoses.Dive then
        -- The plunge lands: a ring all round, a heavy thud and the deep whoosh.
        SoundPlayer.play(Sfx.swordCharged, root)
        SoundPlayer.play(Sfx.swordDiveImpact, root)
        shockwave(state, 1, CombatConfig.DiveRadius * 2)
    elseif state.moveCharge > 0 then
        SoundPlayer.play(Sfx.swordCharged, root)
        shockwave(state, 3, (CombatConfig.StrikeRange + CombatConfig.ChargeRangeBonus) * 2)
    else
        SoundPlayer.play(Sfx.swordSwing, root)
    end
end

local function chargeOfState(state: State, now: number): number
    if not state.charging then
        return 0
    end
    return math.clamp((now - state.chargeStart) / CombatConfig.ChargeFullSeconds, 0, 1)
end

local function updateCharge(state: State, now: number): SwordPoses.Pose
    local charge = chargeOfState(state, now)
    local alpha = math.clamp((now - state.chargeStart) / STANCE_BLEND, 0, 1)
    local pose = SwordPoses.blend(state.chargeFrom, SwordPoses.ChargeStance, 0.5 - math.cos(alpha * math.pi) * 0.5)
    -- A tremble of held power, building as the charge fills.
    if charge > 0.3 then
        local shake = (charge - 0.3) * 2.2
        pose.armPitch = (pose.armPitch or 0) + math.sin(now * 47) * shake
        pose.waistYaw = (pose.waistYaw or 0) + math.sin(now * 39 + 1) * shake * 0.6
    end
    local root = rootOf(state.character)
    if root ~= nil then
        local ring = state.ring
        if ring == nil then
            local made = flatDisc("ChargeRing", auraColor(state), 2, 0.75)
            made.Parent = workspace
            state.ring = made
            ring = made
        end
        if ring ~= nil then
            local pulse = 1 + math.sin(now * 10) * 0.04
            local diameter = (2.5 + charge * 6.5) * pulse
            ring.Size = Vector3.new(0.12, diameter, diameter)
            ring.Transparency = 0.8 - charge * 0.35
            ring.CFrame = CFrame.new(feet(state.character, root)) * LYING
        end
    end
    local light = state.light
    if light ~= nil then
        light.Brightness = charge * 2.5
    end
    -- Full: one bright flash and a chime, so you know it's ready.
    if charge >= 1 and not state.readyDone then
        state.readyDone = true
        local ring = state.ring
        if ring ~= nil then
            local flash = flatDisc("ChargeReady", auraColor(state), ring.Size.Y, 0.2)
            flash.CFrame = ring.CFrame
            flash.Parent = workspace
            TweenService:Create(flash, TweenInfo.new(0.3), {
                Size = Vector3.new(0.12, ring.Size.Y * 1.6, ring.Size.Y * 1.6),
                Transparency = 1,
            }):Play()
            task.delay(0.35, function()
                flash:Destroy()
            end)
        end
        if root ~= nil then
            SoundPlayer.play(Sfx.swordChargeReady, root)
        end
    end
    return pose
end

local function step()
    local now = os.clock()
    for character, state in states do
        if character.Parent == nil or state.sword.Parent ~= character then
            clearCharge(state)
            applyPose(state, {})
            states[character] = nil
            continue
        end
        local pose: SwordPoses.Pose = SwordPoses.Carry
        local move = state.move
        local trailOn = false
        if move ~= nil then
            local t = now - state.moveStart
            if t >= move.duration then
                state.move = nil
            else
                pose = SwordPoses.sample(move, t, state.moveFrom)
                trailOn = t >= move.trailFrom and t <= move.trailTo
                if not state.hitDone and t >= move.hitAt then
                    state.hitDone = true
                    onHit(state)
                end
            end
        elseif state.charging then
            pose = updateCharge(state, now)
        end
        local trail = state.trail
        if trail ~= nil and trail.Enabled ~= trailOn then
            trail.Enabled = trailOn
        end
        applyPose(state, pose)
        state.current = pose
    end
end

-- Watches for swords appearing, so the carry pose starts without waiting for a swing.
local function scan()
    for _, player in Players:GetPlayers() do
        stateFor(player.Character)
    end
end

-- True if this character holds the sword (rather than the gauntlet).
function SwordAnimation.holdsSword(character: Model?): boolean
    return stateFor(character) ~= nil
end

-- One swing of the combo (step 1 to 3). Takes over from whatever was playing.
function SwordAnimation.swing(character: Model?, comboStep: number): boolean
    local state = stateFor(character)
    if state == nil then
        return false
    end
    clearCharge(state)
    state.move = SwordPoses.Combo[comboStep] or SwordPoses.Combo[1]
    state.moveStart = os.clock()
    state.moveFrom = state.current
    state.moveCharge = 0
    state.hitDone = false
    return true
end

-- Sinks into the charging stance and starts filling the charge.
function SwordAnimation.beginCharge(character: Model?)
    local state = stateFor(character)
    if state == nil or state.charging then
        return
    end
    state.move = nil
    state.charging = true
    state.chargeStart = os.clock()
    state.chargeFrom = state.current
    state.readyDone = false
end

-- Stands back up without striking.
function SwordAnimation.cancelCharge(character: Model?)
    local state = stateFor(character)
    if state ~= nil then
        clearCharge(state)
        state.move = nil
    end
end

-- The charged sweep. `charge` (0 to 1) makes the shockwave and sound.
function SwordAnimation.release(character: Model?, charge: number)
    local state = stateFor(character)
    if state == nil then
        return
    end
    clearCharge(state)
    state.move = SwordPoses.ChargedRelease
    state.moveStart = os.clock()
    state.moveFrom = state.current
    state.moveCharge = math.max(charge, 0.01)
    state.hitDone = false
end

-- Plays a held pose, such as the blade awakening (SwordPoses.Behold).
function SwordAnimation.perform(character: Model?, move: SwordPoses.Track)
    local state = stateFor(character)
    if state == nil then
        return
    end
    clearCharge(state)
    state.move = move
    state.moveStart = os.clock()
    state.moveFrom = state.current
    state.moveCharge = 0
    state.hitDone = false
end

-- Lowers the sword early (the cutscene was skipped).
function SwordAnimation.stop(character: Model?)
    local state = stateFor(character)
    if state ~= nil then
        state.move = nil
    end
end

-- The awakened blade's leap and plunging dive (the character's flight is CombatController's).
function SwordAnimation.dive(character: Model?, charge: number)
    local state = stateFor(character)
    if state == nil then
        return
    end
    clearCharge(state)
    state.move = SwordPoses.Dive
    state.moveStart = os.clock()
    state.moveFrom = state.current
    state.moveCharge = math.max(charge, 0.01)
    state.hitDone = false
end

-- How full this character's charge is (0 when not charging), for the aura.
function SwordAnimation.chargeOf(character: Model): number
    local state = states[character]
    return if state ~= nil then chargeOfState(state, os.clock()) else 0
end

function SwordAnimation.start()
    -- Stepped runs after the Animator, so the pose adds to this frame's animation.
    RunService.Stepped:Connect(step)
    task.spawn(function()
        while true do
            scan()
            task.wait(0.5)
        end
    end)
end

return SwordAnimation
