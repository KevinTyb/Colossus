--!strict

--[[
    The Gate Lion's cutscenes on this screen: the camera, the spoken lines and the sounds
    (BossAnimator moves the Lion himself, from the same times, so they stay in step).

    - The intro: close behind him as he kneels with his back to you and looks over his
      shoulder ("Who... are you?"), pulling out as he rises and turns, in front of him
      as he speaks, then pushing in on his roar.
    - The phase change: on one knee, then low as he rises in flames, on his hand as the
      spear burns into a mace, right in on his narrowing eyes, and a fast pull-out on
      the scream.
    - The ending: the player's blade raised over his bowed neck and the stroke; or the
      Warden come for him: a rift of magenta light opens in the floor behind him, the
      Warden's eyes open high in the smoke pouring out of it, he whispers, and his
      chains lash out of the rift and drag the Lion down to burn.

    Each starts from the time the server gave (AwakenAt, PhaseAt, EndingAt), so a screen
    that was a moment late joins it part way through. Skipping only gives the camera
    back; the lines still play.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bosses = require(Shared:WaitForChild("Config"):WaitForChild("Bosses"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local SwordPoses = require(Shared:WaitForChild("Combat"):WaitForChild("SwordPoses"))

local Cinematic = require(script.Parent.Cinematic)
local EnemyFxController = require(script.Parent.EnemyFxController)
local MusicController = require(script.Parent.MusicController)
local SoundPlayer = require(script.Parent.SoundPlayer)
local SwordAnimation = require(script.Parent.SwordAnimation)

export type Say = (text: string, speaker: string, seconds: number) -> ()

-- A scene this far gone when it reaches this screen isn't worth starting.
local LATE_LIMIT = 2.5
local MAGENTA = Color3.fromHex("#E8345F")
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
-- The Warden's eyes: how high over the floor (at most), and how far behind the rift.
local EYES_HEIGHT = 17
local EYES_BEHIND = 4

local BossScenes = {}

local definition = Bosses.get("GateLion")

local function serverNow(): number
    return workspace:GetServerTimeNow()
end

local function numberAttribute(model: Model, key: string, default: number): number
    local value = model:GetAttribute(key)
    return if type(value) == "number" then value else default
end

local function partOf(model: Model, name: string): BasePart?
    local part = model:FindFirstChild(name, true)
    return if part ~= nil and part:IsA("BasePart") then part else nil
end

local function smooth(t: number): number
    local x = math.clamp(t, 0, 1)
    return x * x * (3 - 2 * x)
end

-- The root's frame on the floor plane (no tilt), front -Z.
local function flatFrame(root: BasePart): CFrame
    local look = root.CFrame.LookVector
    local flat = Vector3.new(look.X, 0, look.Z)
    if flat.Magnitude < 0.01 then
        flat = Vector3.new(0, 0, -1)
    end
    return CFrame.lookAt(root.Position, root.Position + flat.Unit)
end

-- Where a part is now, or the root if the art has no such piece.
local function pointOf(model: Model, root: BasePart, name: string): Vector3
    local part = partOf(model, name)
    return if part ~= nil then part.Position else root.Position
end

-- Plays each line of the scene at its time (those already past are skipped).
local function speak(scene: Bosses.Scene, startedAt: number, say: Say)
    local elapsed = serverNow() - startedAt
    for _, line in scene.lines do
        local wait = line.at - elapsed
        if wait >= -0.3 then
            task.delay(math.max(wait, 0), say, line.text, line.speaker, line.seconds)
        end
    end
end

-- Runs `fn` at `at` seconds into a scene that started at `startedAt` (server time).
local function at(startedAt: number, mark: number, fn: () -> ())
    local wait = mark - (serverNow() - startedAt)
    if wait >= -0.2 then
        task.delay(math.max(wait, 0), fn)
    end
end

type Shot = { from: number, to: number, camera: (t: number, u: number) -> CFrame }

-- Takes the camera for the scene and drives it shot by shot (each a function of the
-- scene's time and how far through the shot it is), until the scene ends or is skipped.
local function film(startedAt: number, length: number, shots: { Shot }, onEnd: (() -> ())?)
    local shot = Cinematic.begin()
    if shot == nil then
        return
    end
    shot:follow(function(): CFrame
        local t = serverNow() - startedAt
        local chosen = shots[#shots]
        for _, candidate in shots do
            if t < candidate.to then
                chosen = candidate
                break
            end
        end
        local u = math.clamp((t - chosen.from) / math.max(chosen.to - chosen.from, 0.01), 0, 1)
        return chosen.camera(t, u)
    end)
    task.spawn(function()
        shot:wait(math.max(length - (serverNow() - startedAt), 0))
        shot:finish()
        if onEnd ~= nil then
            onEnd()
        end
    end)
end

-- The intro, as he wakes for this fight.
function BossScenes.intro(model: Model, say: Say)
    local root = model.PrimaryPart
    local startedAt = numberAttribute(model, "AwakenAt", serverNow())
    local scene = definition.intro
    local marks = scene.marks
    if root == nil or serverNow() - startedAt > LATE_LIMIT then
        MusicController.override("GateLion")
        return
    end
    speak(scene, startedAt, say)
    MusicController.override("GateLionIntro")
    at(startedAt, marks.roar, function()
        MusicController.override("GateLion")
    end)
    -- Everything is placed from where he knelt: his back to you, so +Z is your side.
    local base = flatFrame(root)
    local function head(): Vector3
        return pointOf(model, root, "Head")
    end
    local function chest(): Vector3
        return pointOf(model, root, "Torso")
    end
    local function place(offset: Vector3): Vector3
        return base:PointToWorldSpace(offset)
    end
    film(startedAt, scene.seconds, {
        {
            -- Close behind his right shoulder as he turns his head.
            from = 0,
            to = marks.rise,
            camera = function(_t: number, u: number): CFrame
                return CFrame.lookAt(place(Vector3.new(4.5, 3.2, 10):Lerp(Vector3.new(4, 3, 8), u)), head())
            end,
        },
        {
            -- Pulling out wide as he rises and turns round.
            from = marks.rise,
            to = marks.faced,
            camera = function(_t: number, u: number): CFrame
                local k = smooth(u)
                local from = place(Vector3.new(4, 3, 8))
                local to = place(Vector3.new(-12, 5, 27))
                return CFrame.lookAt(from:Lerp(to, k), head():Lerp(chest(), k))
            end,
        },
        {
            -- In front of him while he speaks.
            from = marks.faced,
            to = marks.roar,
            camera = function(_t: number, u: number): CFrame
                return CFrame.lookAt(place(Vector3.new(-6, 2, 20):Lerp(Vector3.new(-4.5, 1.8, 16), u)), head())
            end,
        },
        {
            -- Rushing in on the roar.
            from = marks.roar,
            to = scene.seconds,
            camera = function(_t: number, u: number): CFrame
                local k = smooth(u / 0.3)
                local position = place(Vector3.new(-4.5, 1.8, 16):Lerp(Vector3.new(-2, 1.2, 9), k))
                return CFrame.lookAt(position, head())
            end,
        },
    })
end

-- The phase change, when he falls to half health.
function BossScenes.rage(model: Model, say: Say)
    local root = model.PrimaryPart
    local startedAt = numberAttribute(model, "PhaseAt", serverNow())
    local scene = definition.rage
    local marks = scene.marks
    if root == nil or serverNow() - startedAt > LATE_LIMIT then
        MusicController.override("GateLionRage")
        return
    end
    speak(scene, startedAt, say)
    MusicController.override("GateLionIntro")
    at(startedAt, marks.rise, function()
        SoundPlayer.play(Sfx.gateLion.flare, root)
    end)
    at(startedAt, marks.weapon, function()
        local hand = partOf(model, "HandR")
        SoundPlayer.play(Sfx.gateLion.flare, hand or root, 1, 1.3)
        SoundPlayer.play(Sfx.gateLion.burst, hand or root)
    end)
    at(startedAt, marks.scream, function()
        MusicController.override("GateLionRage")
    end)
    -- He turns to face you while it plays, so the shots follow him round.
    local function frame(): CFrame
        return flatFrame(root)
    end
    local function place(offset: Vector3): Vector3
        return frame():PointToWorldSpace(offset)
    end
    local function eyesFrame(distance: number, rise: number): CFrame
        local eyes = pointOf(model, root, "Head_Eyes")
        return CFrame.lookAt(eyes + frame().LookVector * distance + Vector3.new(0, rise, 0), eyes)
    end
    film(startedAt, scene.seconds, {
        {
            -- From the side, on one knee, heaving.
            from = 0,
            to = marks.rise,
            camera = function(_t: number, u: number): CFrame
                local offset = Vector3.new(13, 1, -7):Lerp(Vector3.new(10, 0.5, -10), u)
                return CFrame.lookAt(place(offset), pointOf(model, root, "Torso"))
            end,
        },
        {
            -- Low in front as he rises in flames.
            from = marks.rise,
            to = marks.weapon,
            camera = function(_t: number, u: number): CFrame
                local offset = Vector3.new(4, -4, -17):Lerp(Vector3.new(3, -3, -13), smooth(u))
                return CFrame.lookAt(place(offset), pointOf(model, root, "Torso"))
            end,
        },
        {
            -- On his hand as the spear burns into a mace.
            from = marks.weapon,
            to = marks.eyes,
            camera = function(_t: number, u: number): CFrame
                local hand = pointOf(model, root, "HandR")
                local offset = Vector3.new(9, 1, -11):Lerp(Vector3.new(8, 2, -9), u)
                return CFrame.lookAt(place(offset), hand)
            end,
        },
        {
            -- Right in on the eyes as they narrow.
            from = marks.eyes,
            to = marks.scream,
            camera = function(_t: number, u: number): CFrame
                return eyesFrame(7 - 3.8 * smooth(u), 0.4)
            end,
        },
        {
            -- The scream: a fast pull-out.
            from = marks.scream,
            to = scene.seconds,
            camera = function(_t: number, u: number): CFrame
                local k = 1 - (1 - math.min(u / 0.3, 1)) ^ 3
                local near = eyesFrame(3.2, 0.4)
                local far = CFrame.lookAt(place(Vector3.new(-6, 7, -28)), pointOf(model, root, "Torso"))
                return near:Lerp(far, k)
            end,
        },
    })
end

-- Beaten, he kneels and asks for it: only his words.
function BossScenes.yielded(model: Model, say: Say)
    local startedAt = numberAttribute(model, "EndingAt", serverNow())
    speak(definition.yielded, startedAt, say)
    MusicController.override("GateLionIntro")
end

local function anchoredPart(name: string, size: Vector3, placed: CFrame, parent: Instance): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Size = size
    part.CFrame = placed
    part.Parent = parent
    return part
end

local function glowing(part: BasePart)
    part.Material = Enum.Material.Neon
    part.Color = MAGENTA
end

-- How far (up to `want`) the way from `from` along `direction` is clear of walls,
-- the Lion and players aside.
local function clearance(from: Vector3, direction: Vector3, want: number, model: Model): number
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore: { Instance } = { model }
    for _, player in Players:GetPlayers() do
        if player.Character ~= nil then
            table.insert(ignore, player.Character)
        end
    end
    params.FilterDescendantsInstances = ignore
    local hit = workspace:Raycast(from, direction.Unit * want, params)
    return if hit ~= nil then hit.Distance else want
end

--[[
    The Warden, come for the Lion (built on this screen only, for the Spare scene): a
    jagged rift of magenta light in the floor behind him, dark smoke pouring up out of
    it, the whole room dimming, and high in the smoke the Warden's narrow eyes and the
    slow glow of his core. Kept clear of the walls and ceiling. Tells the animator where
    the rift is (the WardenRift attribute, on this screen) so the chains come out of it.
]]
local function wardenPresence(model: Model, root: BasePart, base: CFrame, startedAt: number)
    local marks = definition.spare.marks
    local floorY = root.Position.Y - root.Size.Y / 2 - 7
    local torso = pointOf(model, root, "Torso")
    local back = base.LookVector * -1
    local rift = math.min(Bosses.WardenRiftBehind, clearance(torso, back, Bosses.WardenRiftBehind + 3, model) - 3)
    rift = math.max(rift, 4)
    model:SetAttribute("WardenRift", rift)
    local riftAt = Vector3.new(torso.X, floorY, torso.Z) + back * rift
    local behind = math.min(EYES_BEHIND, clearance(riftAt + Vector3.new(0, 3, 0), back, EYES_BEHIND + 2, model) - 2)
    local up = clearance(riftAt + Vector3.new(0, 1, 0), Vector3.yAxis, EYES_HEIGHT + 3, model) - 2.5
    local eyesAt = riftAt + back * math.max(behind, 0) + Vector3.new(0, math.min(EYES_HEIGHT, up), 0)
    local facing = CFrame.lookAt(eyesAt, eyesAt + base.LookVector)

    local folder = Instance.new("Folder")
    folder.Name = "WardenPresence"
    folder.Parent = workspace

    -- The rift: slivers of light radiating out of a dark centre, a breath above the floor.
    local random = Random.new(7)
    local slivers: { BasePart } = {}
    local riftFrame = CFrame.lookAt(riftAt, riftAt + base.LookVector)
    for i = 1, 9 do
        local angle = (i / 9) * math.pi * 2 + random:NextNumber(-0.25, 0.25)
        local length = random:NextNumber(3, 7.5)
        local spot = riftFrame
            * CFrame.Angles(0, angle, 0)
            * CFrame.new(0, 0.08 + i * 0.004, -length / 2)
            * CFrame.Angles(0, random:NextNumber(-0.2, 0.2), 0)
        local sliver = anchoredPart("Rift", Vector3.new(random:NextNumber(0.25, 0.55), 0.12, length), spot, folder)
        glowing(sliver)
        sliver.Transparency = 1
        table.insert(slivers, sliver)
    end
    local source = anchoredPart("RiftSmoke", Vector3.new(4, 0.2, 4), riftFrame * CFrame.new(0, 0.3, 0), folder)
    source.Transparency = 1
    local light = Instance.new("PointLight")
    light.Color = MAGENTA
    light.Range = 26
    light.Brightness = 0
    light.Shadows = false
    light.Parent = source
    local smoke = Instance.new("ParticleEmitter")
    smoke.Texture = SMOKE
    smoke.Color = ColorSequence.new(Color3.fromHex("#22121C"), Color3.fromHex("#07040A"))
    smoke.LightEmission = 0
    smoke.LightInfluence = 0.4
    smoke.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 3),
        NumberSequenceKeypoint.new(1, 11),
    })
    smoke.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.2, 0.35),
        NumberSequenceKeypoint.new(0.75, 0.45),
        NumberSequenceKeypoint.new(1, 1),
    })
    smoke.Lifetime = NumberRange.new(4, 6)
    smoke.Speed = NumberRange.new(2.5, 4.5)
    smoke.SpreadAngle = Vector2.new(18, 18)
    smoke.Acceleration = Vector3.new(0, 0.5, 0)
    smoke.Rotation = NumberRange.new(0, 360)
    smoke.RotSpeed = NumberRange.new(-12, 12)
    smoke.Rate = 0
    smoke.EmissionDirection = Enum.NormalId.Top
    smoke.Parent = source

    -- His eyes, narrow and angled down at the inner ends, and his core below them.
    local eyes: { BasePart } = {}
    for _, side in { -1, 1 } do
        local spot = facing * CFrame.new(1.25 * side, 0, 0) * CFrame.Angles(0, 0, math.rad(13 * side))
        local eye = anchoredPart("WardenEye", Vector3.new(1.2, 0.05, 0.25), spot, folder)
        glowing(eye)
        local glow = Instance.new("PointLight")
        glow.Color = MAGENTA
        glow.Range = 7
        glow.Brightness = 0
        glow.Parent = eye
        table.insert(eyes, eye)
    end
    local core = anchoredPart(
        "WardenCore",
        Vector3.new(1.1, 1.1, 1.1),
        facing * CFrame.new(0, -5.5, 0.6) * CFrame.Angles(0, 0, math.rad(45)),
        folder
    )
    glowing(core)
    core.Transparency = 1
    local coreLight = Instance.new("PointLight")
    coreLight.Color = MAGENTA
    coreLight.Range = 14
    coreLight.Brightness = 0
    coreLight.Parent = core

    local dim = Instance.new("ColorCorrectionEffect")
    dim.Name = "WardenDim"
    dim.Parent = workspace.CurrentCamera

    local function tween(instance: Instance, seconds: number, goal: { [string]: any })
        TweenService:Create(instance, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), goal)
            :Play()
    end
    at(startedAt, marks.presence, function()
        smoke.Rate = 28
        tween(light, 1.6, { Brightness = 3 })
        tween(
            dim,
            1.8,
            { Brightness = -0.1, Contrast = 0.12, Saturation = -0.4, TintColor = Color3.fromHex("#F2DDE6") }
        )
        for i, sliver in slivers do
            local size = sliver.Size
            sliver.Size = Vector3.new(size.X, size.Y, 0.2)
            sliver.Transparency = 0
            task.delay(i * 0.05, function()
                tween(sliver, 0.7, { Size = size })
            end)
        end
    end)
    -- The eyes open in the dark just before he speaks.
    at(startedAt, marks.presence + 0.5, function()
        for _, eye in eyes do
            tween(eye, 0.6, { Size = Vector3.new(1.2, 0.34, 0.25) })
            local glow = eye:FindFirstChildOfClass("PointLight")
            if glow ~= nil then
                tween(glow, 0.6, { Brightness = 2 })
            end
        end
        tween(core, 1.5, { Transparency = 0.25 })
        tween(coreLight, 1.5, { Brightness = 2 })
    end)
    -- He has what he came for: the eyes close, the rift seals, the room comes back.
    at(startedAt, marks.banner - 0.4, function()
        smoke.Rate = 0
        for _, eye in eyes do
            tween(eye, 0.5, { Size = Vector3.new(1.2, 0.03, 0.25) })
        end
        tween(core, 1.2, { Transparency = 1 })
        tween(coreLight, 1.2, { Brightness = 0 })
        tween(light, 2, { Brightness = 0 })
        tween(dim, 2.2, { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
        for _, sliver in slivers do
            tween(sliver, 1.6, { Transparency = 1 })
        end
    end)
    task.delay(math.max(definition.spare.seconds - (serverNow() - startedAt), 0) + 6, function()
        folder:Destroy()
        dim:Destroy()
    end)
    return eyesAt
end

-- Executed by `chooser`, or spared (and taken by the Warden).
function BossScenes.ending(model: Model, kind: string, chooser: Player?, startedAt: number, say: Say)
    local root = model.PrimaryPart
    if root == nil then
        return
    end
    local base = flatFrame(root)
    local function place(offset: Vector3): Vector3
        return base:PointToWorldSpace(offset)
    end
    local neck = pointOf(model, root, "Head")
    local torso = pointOf(model, root, "Torso")
    if kind == "Execute" then
        local scene = definition.execute
        local marks = scene.marks
        speak(scene, startedAt, say)
        local character = if chooser ~= nil then chooser.Character else nil
        at(startedAt, marks.raise, function()
            if character ~= nil and character.Parent ~= nil then
                SwordAnimation.perform(character, SwordPoses.Execution)
            end
        end)
        local function hero(): Vector3
            local head = if character ~= nil then character:FindFirstChild("Head") else nil
            return if head ~= nil and head:IsA("BasePart") then head.Position else neck
        end
        film(startedAt, scene.seconds, {
            {
                -- Wide, from his front right: the Lion kneeling, the player beside him.
                from = 0,
                to = marks.raise,
                camera = function(_t: number, u: number): CFrame
                    local offset = Vector3.new(17, 1.5, -11):Lerp(Vector3.new(15, 1.2, -9), u)
                    return CFrame.lookAt(place(offset), neck:Lerp(hero(), 0.4))
                end,
            },
            {
                -- Low, looking up at the blade raised high.
                from = marks.raise,
                to = marks.strike,
                camera = function(_t: number, u: number): CFrame
                    local offset = Vector3.new(10, -4.5, -7):Lerp(Vector3.new(9, -4.8, -6), u)
                    return CFrame.lookAt(place(offset), hero() + Vector3.new(0, 2.5, 0))
                end,
            },
            {
                -- Then wide from the front, slowly closing in.
                from = marks.strike,
                to = scene.seconds,
                camera = function(_t: number, u: number): CFrame
                    local offset = Vector3.new(2, 3, -23):Lerp(Vector3.new(1.5, 2.5, -18), smooth(u))
                    return CFrame.lookAt(place(offset), torso)
                end,
            },
        })
    elseif kind == "Spare" then
        local scene = definition.spare
        local marks = scene.marks
        speak(scene, startedAt, say)
        local eyes = wardenPresence(model, root, base, startedAt)
        at(startedAt, marks.presence, function()
            SoundPlayer.play(Sfx.gateLion.gateRumble, root)
            SoundPlayer.play(Sfx.gateLion.flare, root, 0.6, 0.7)
            EnemyFxController.shake(0.2, 1.5)
        end)
        at(startedAt, marks.chains, function()
            for i = 0, 4 do
                task.delay(i * 0.18, function()
                    SoundPlayer.play(Sfx.gateLion.chains, root)
                end)
            end
            SoundPlayer.play(Sfx.gateLion.gateRumble, root)
        end)
        at(startedAt, marks.drag, function()
            SoundPlayer.play(Sfx.gateLion.drag, root)
            SoundPlayer.play(Sfx.gateLion.crumble, root)
            EnemyFxController.shake(0.35, 2)
        end)
        at(startedAt, marks.ash, function()
            SoundPlayer.play(Sfx.gateLion.flare, root)
            SoundPlayer.play(Sfx.gateLion.crumble, root, 0.8, 0.8)
            local floorY = root.Position.Y - root.Size.Y / 2 - 7
            EnemyFxController.dust(Vector3.new(root.Position.X, floorY, root.Position.Z), 40, 10, 3)
        end)
        local burned = marks.ash + 3.2
        film(startedAt, scene.seconds, {
            {
                -- In front of him, kneeling.
                from = 0,
                to = marks.presence,
                camera = function(_t: number, u: number): CFrame
                    local offset = Vector3.new(0, 2, -19):Lerp(Vector3.new(0, 2, -17), u)
                    return CFrame.lookAt(place(offset), neck)
                end,
            },
            {
                -- Low in front, looking up past his head at what opens in the dark behind him.
                from = marks.presence,
                to = marks.chains,
                camera = function(_t: number, u: number): CFrame
                    local offset = Vector3.new(3, -3, -16):Lerp(Vector3.new(2.5, -3.2, -13.5), smooth(u))
                    return CFrame.lookAt(place(offset), neck:Lerp(eyes, smooth(u / 0.4)))
                end,
            },
            {
                -- Higher and wider as the chains lash out of the rift and take hold.
                from = marks.chains,
                to = marks.drag,
                camera = function(_t: number, u: number): CFrame
                    local offset = Vector3.new(14, 8, -16):Lerp(Vector3.new(12, 9, -15), u)
                    return CFrame.lookAt(place(offset), torso + base.LookVector * -3)
                end,
            },
            {
                -- Looking down as he is dragged into the floor.
                from = marks.drag,
                to = marks.ash,
                camera = function(_t: number, u: number): CFrame
                    local offset = Vector3.new(2, 15, -15):Lerp(Vector3.new(1, 13, -12), smooth(u))
                    return CFrame.lookAt(place(offset), torso - Vector3.new(0, 4, 0))
                end,
            },
            {
                -- Close on what burns.
                from = marks.ash,
                to = burned,
                camera = function(_t: number, u: number): CFrame
                    local offset = Vector3.new(5, 2, -13):Lerp(Vector3.new(4, 1.5, -11), u)
                    return CFrame.lookAt(place(offset), torso - Vector3.new(0, 7, 0))
                end,
            },
            {
                -- Low and wide on the empty floor, the Warden's eyes above, until they close.
                from = burned,
                to = scene.seconds,
                camera = function(_t: number, u: number): CFrame
                    local offset = Vector3.new(-4, -3, -21):Lerp(Vector3.new(-3, -2.5, -17), smooth(u))
                    return CFrame.lookAt(place(offset), (torso - Vector3.new(0, 4, 0)):Lerp(eyes, 0.7))
                end,
            },
        })
    end
end

return BossScenes
