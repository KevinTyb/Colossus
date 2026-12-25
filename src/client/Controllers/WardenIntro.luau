--!strict

--[[
    The Warden's intro on this screen (M4, docs 15-Warden.md, Kevin's scene): you walk
    in slowly, looking around, while a voice speaks; the camera leaves you for the empty
    field; the clouds light up, and the Warden comes down out of them like a falling star,
    lighting the field, and lands on one knee, his head bowed; he lifts it, slowly, the
    fingers folded over his face open, and his eyes pull you in. Then he stands, they
    close again, and he tells you to kneel. The lines are in Config/WardenScenes.

    It is each player's own scene, played when they arrive. Skipping it, or its end,
    leaves him standing in the field.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local WardenScenes = require(Shared:WaitForChild("Config"):WaitForChild("WardenScenes"))

local BossController = require(script.Parent.BossController)
local BossScenes = require(script.Parent.BossScenes)
local BossVoice = require(script.Parent.BossVoice)
local Cinematic = require(script.Parent.Cinematic)
local EnemyFxController = require(script.Parent.EnemyFxController)
local PlayerControls = require(script.Parent.PlayerControls)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)
local WardenBody = require(script.Parent.WardenBody)

local MAGENTA = Color3.fromHex("#E8345F")
local MOON = Color3.fromHex("#9A93C4")

-- How fast they walk in (studs a second): an unsure stroll.
local WALK_SPEED = 6.6
-- Where he breaks through the clouds, from where he lands (his front is -Z, towards the
-- player): high, and well behind, so he crosses the sky in front of the camera.
local FALL_FROM = Vector3.new(-90, 440, 300)
local WALK_STEP = "WardenIntroWalk"

local scene = WardenScenes.intro
local marks = scene.marks

local WardenIntro = {}

local function smooth(from: number, to: number, t: number): number
    local x = math.clamp((t - from) / math.max(to - from, 0.01), 0, 1)
    return x * x * (3 - 2 * x)
end

type Joint = Motor6D | AnimationConstraint

local function neckOf(character: Model): Joint?
    local head = character:FindFirstChild("Head")
    local neck = if head ~= nil then head:FindFirstChild("Neck") else nil
    if neck == nil then
        neck = character:FindFirstChild("Neck", true)
    end
    if neck == nil then
        return nil
    elseif neck:IsA("Motor6D") then
        return neck
    elseif neck:IsA("AnimationConstraint") then
        return neck
    end
    return nil
end

-- Which way they look as they walk (degrees): left, up at the voice, right, then ahead.
local function lookAt(t: number): (number, number)
    local yaw = 42 * (smooth(1.2, 2.4, t) - smooth(3.3, 4.3, t)) - 44 * (smooth(6, 7.2, t) - smooth(8.4, 9.4, t))
    local pitch = 22 * (smooth(3.8, 4.8, t) - smooth(5.6, 6.6, t)) + 26 * smooth(marks.kindle, marks.fall, t)
    -- Back down as he lands.
    pitch -= 24 * smooth(marks.slam - 0.2, marks.slam, t)
    return yaw, pitch
end

-- Glowing cracks thrown out from where he landed: jagged runs, no ring. `size` is how big
-- they are next to those (1). Returns them.
function WardenIntro.crackGround(ground: CFrame, folder: Instance, size: number): { Part }
    local rng = Random.new(77)
    local made: { Part } = {}
    for i = 1, 9 do
        local angle = (i / 9) * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
        local at = Vector3.zero
        local width = rng:NextNumber(0.5, 0.9) * size
        for _ = 1, rng:NextInteger(3, 4) do
            angle += rng:NextNumber(-0.45, 0.45)
            local length = rng:NextNumber(3.5, 7.5) * size
            local ahead = Vector3.new(math.sin(angle), 0, math.cos(angle))
            local middle = at + ahead * length / 2
            local crack = Instance.new("Part")
            crack.Name = "WardenCrack"
            crack.Anchored = true
            crack.CanCollide = false
            crack.CanQuery = false
            crack.CanTouch = false
            crack.CastShadow = false
            crack.Material = Enum.Material.Neon
            crack.Color = MAGENTA
            crack.Size = Vector3.new(width, 0.08, length + width * 0.6)
            crack.CFrame = ground * CFrame.new(middle.X, 0.05, middle.Z) * CFrame.Angles(0, angle, 0)
            crack.Parent = folder
            table.insert(made, crack)
            -- They cool, and stay as dark scars.
            TweenService:Create(crack, TweenInfo.new(9, Enum.EasingStyle.Quad), {
                Color = Color3.fromHex("#3A1420"),
            }):Play()
            at += ahead * length
            width *= 0.7
        end
    end
    return made
end

function WardenIntro.lightAt(
    position: Vector3,
    color: Color3,
    range: number,
    brightness: number,
    parent: Instance
): PointLight
    local holder = Instance.new("Part")
    holder.Name = "WardenSceneLight"
    holder.Anchored = true
    holder.CanCollide = false
    holder.CanQuery = false
    holder.CanTouch = false
    holder.Transparency = 1
    holder.Size = Vector3.one
    holder.Position = position
    holder.Parent = parent
    local light = Instance.new("PointLight")
    light.Color = color
    light.Range = range
    light.Brightness = brightness
    light.Parent = holder
    return light
end

-- What he burns with as he falls: a white line inside a wide magenta one, embers thrown
-- off behind, and the light he throws on himself and the field.
export type Meteor = { part: Part, light: PointLight, trails: { Trail }, embers: ParticleEmitter }

function WardenIntro.meteorAt(position: Vector3, folder: Instance): Meteor
    local part = SkyParts.quiet("WardenMeteor", Vector3.one, CFrame.new(position), folder)
    local trails = {}
    for _, look in
        {
            { half = 8, color = MAGENTA, tail = Color3.fromHex("#5A1230"), clear = 0.35, seconds = 1.1 },
            { half = 2.6, color = Color3.fromHex("#FFF2F6"), tail = MAGENTA, clear = 0, seconds = 0.7 },
        }
    do
        local a, b = Instance.new("Attachment"), Instance.new("Attachment")
        a.Position, b.Position = Vector3.new(0, look.half, 0), Vector3.new(0, -look.half, 0)
        a.Parent, b.Parent = part, part
        local trail = Instance.new("Trail")
        trail.Attachment0, trail.Attachment1 = a, b
        trail.FaceCamera = true
        trail.Color = ColorSequence.new(look.color, look.tail)
        trail.Transparency = NumberSequence.new(look.clear, 1)
        trail.WidthScale = NumberSequence.new(1, 0.1)
        trail.LightEmission = 1
        trail.LightInfluence = 0
        trail.Lifetime = look.seconds
        trail.MinLength = 1
        trail.Enabled = false
        trail.Parent = part
        table.insert(trails, trail)
    end
    local embers = Instance.new("ParticleEmitter")
    embers.Texture = SkyParts.Smoke
    embers.Color = ColorSequence.new(Color3.fromHex("#FFB3C6"), MAGENTA)
    embers.LightEmission = 1
    embers.LightInfluence = 0
    embers.Size = NumberSequence.new(7, 1.5)
    embers.Transparency = NumberSequence.new(0.25, 1)
    embers.Lifetime = NumberRange.new(0.5, 1)
    embers.Speed = NumberRange.new(6, 22)
    embers.SpreadAngle = Vector2.new(180, 180)
    embers.Rotation = NumberRange.new(0, 360)
    embers.Rate = 90 * SkyParts.share()
    embers.Enabled = false
    embers.Parent = part
    local light = Instance.new("PointLight")
    light.Color = Color3.fromHex("#FF9DB6")
    light.Range = 60
    light.Brightness = 0
    light.Parent = part
    return { part = part, light = light, trails = trails, embers = embers }
end

function WardenIntro.burn(meteor: Meteor, on: boolean)
    for _, trail in meteor.trails do
        trail.Enabled = on
    end
    meteor.embers.Enabled = on
end

-- What the scene asks of the field round it (WardenArenaController): lift the black
-- screen, light the clouds at a point, and light the field (0 dark, 1 at its brightest).
export type Field = {
    reveal: () -> (),
    kindle: (at: Vector3) -> (),
    light: (k: number) -> (),
}

local function shape(from: WardenBody.PoseName, to: WardenBody.PoseName, k: number, face: number): WardenBody.Shape
    return { from = from, to = to, k = k, face = face }
end

--[[
    Plays the scene. `entry` is where they came in (facing the field), `spot` where he
    lands (facing them); `folder` holds what the scene makes. With `from` (seconds in) it
    starts there, everything before it already done. Yields until it ends or is skipped,
    and returns him, for whoever moves him from then on (WardenArenaController).
]]
function WardenIntro.play(
    character: Model,
    entry: CFrame,
    spot: CFrame,
    folder: Instance,
    field: Field,
    from: number
): WardenBody.Body
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    local body = WardenBody.build(folder)
    local shot = Cinematic.begin()
    if shot == nil or humanoid == nil or root == nil or not root:IsA("BasePart") then
        if shot ~= nil then
            shot:finish()
        end
        field.reveal()
        return body
    end

    -- Out of sight until he falls.
    local meteor = WardenIntro.meteorAt((spot * CFrame.new(FALL_FROM)).Position, folder)
    -- Where he is in his fall, and the middle of him there.
    local function falling(t: number): CFrame
        local k = math.clamp((t - marks.fall) / (marks.slam - marks.fall), 0, 1) ^ 1.25
        return spot + spot:VectorToWorldSpace(FALL_FROM) * (1 - k)
    end
    local MIDDLE = Vector3.new(0, 7, 0)
    WardenBody.pose(body, falling(0), shape("Kneel", "Kneel", 0, 0), 0)
    WardenBody.glow(body, { core = 0, eyes = 0, blade = 0 })
    local key = WardenIntro.lightAt((spot * CFrame.new(7, 22, 9)).Position, MOON, 46, 0, folder)
    local blast = WardenIntro.lightAt((spot * CFrame.new(0, 5, -7)).Position, MAGENTA, 60, 0, folder)

    -- The scene holds players still by anchoring them; this one walks them itself.
    root.Anchored = false
    PlayerControls.setEnabled(false)
    BossVoice.duckForScene()
    local forward = entry.LookVector
    local started = os.clock() - from
    local function clock(): number
        return os.clock() - started
    end
    RunService:BindToRenderStep(WALK_STEP, Enum.RenderPriority.Input.Value + 5, function()
        local t = clock()
        local pace = smooth(0.2, 1.4, t) * (1 - smooth(marks.stop - 1.2, marks.stop, t))
        humanoid:Move(forward * pace * math.min(WALK_SPEED / math.max(humanoid.WalkSpeed, 1), 1), false)
    end)
    local neck = neckOf(character)
    local looking = RunService.Stepped:Connect(function()
        if neck ~= nil and neck.Parent ~= nil then
            local yaw, pitch = lookAt(clock())
            neck.Transform *= CFrame.Angles(math.rad(pitch), math.rad(yaw), 0)
        end
    end)

    local done: { [string]: boolean } = {}
    local function once(name: string, t: number, mark: number, fn: () -> ())
        if t >= mark and not done[name] then
            done[name] = true
            -- What was over before the scene starts here stays over.
            if mark >= from then
                fn()
            end
        end
    end
    if from > marks.slam then
        WardenIntro.crackGround(spot, folder, 1)
        key.Brightness = 1.6
    end

    -- He falls, lands, lifts his head and stands, all by the scene's clock.
    local acting = RunService.Heartbeat:Connect(function()
        local t = clock()
        for i, line in scene.lines do
            once(`line{i}`, t, line.at, function()
                SoundPlayer.play(Sfx.warden.voice, root)
                SoundPlayer.play(Sfx.warden.murmur, root)
                BossController.say(line.text, line.speaker, line.seconds, line.style)
            end)
        end
        once("kindle", t, marks.kindle, function()
            field.kindle((spot * CFrame.new(FALL_FROM)).Position + Vector3.new(0, 60, 0))
        end)
        -- The field lights as he comes, brightest as he lands, then the dark closes in.
        local coming = 0.8 * smooth(marks.kindle, marks.fall + 0.5, t) + 0.2 * smooth(marks.slam - 0.3, marks.slam, t)
        field.light(coming * (1 - smooth(marks.slam + 0.2, marks.close + 1, t)))
        if t < marks.fall then
            return
        end
        once("fall", t, marks.fall, function()
            SoundPlayer.play(Sfx.warden.fall, root, 1)
            WardenIntro.burn(meteor, true)
            meteor.light.Brightness = 6
        end)
        if t < marks.slam then
            local at = falling(t)
            WardenBody.pose(body, at, shape("Kneel", "Kneel", 0, 0), t)
            meteor.part.Position = at.Position + MIDDLE
            -- The stone he is about to hit lights up under him.
            blast.Brightness = 4 * smooth(marks.slam - 0.6, marks.slam, t)
            WardenBody.glow(body, { core = 1, eyes = 0, blade = 0 })
            return
        end
        once("slam", t, marks.slam, function()
            meteor.part.Position = spot.Position + MIDDLE
            WardenIntro.burn(meteor, false)
            TweenService:Create(meteor.light, TweenInfo.new(1.2), { Brightness = 0 }):Play()
            SoundPlayer.play(Sfx.warden.slam, spot.Position)
            SoundPlayer.play(Sfx.warden.slamStone, spot.Position)
            SoundPlayer.play(Sfx.warden.slamRocks, spot.Position)
            EnemyFxController.shake(1.6, 1.1)
            for _, burst in { { 46, 70, 7 }, { 40, 40, 10 }, { 26, 22, 12 } } do
                EnemyFxController.dust(spot.Position, burst[1], burst[2], burst[3])
            end
            WardenIntro.crackGround(spot, folder, 1)
            blast.Brightness = 7
            TweenService:Create(blast, TweenInfo.new(1.6, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
            TweenService:Create(key, TweenInfo.new(2.5), { Brightness = 1.6 }):Play()
        end)
        once("lift", t, marks.lift, function()
            SoundPlayer.play(Sfx.warden.grind, spot.Position)
        end)
        once("fingers", t, marks.fingers, function()
            SoundPlayer.play(Sfx.warden.fingers, spot.Position)
        end)
        once("eyes", t, marks.eyes, function()
            SoundPlayer.play(Sfx.warden.eyes, spot.Position)
        end)
        once("rise", t, marks.rise, function()
            SoundPlayer.play(Sfx.warden.rise, spot.Position)
            SoundPlayer.play(Sfx.warden.robe, spot.Position)
            SoundPlayer.play(Sfx.warden.grind, spot.Position, 0.8, 0.8)
        end)
        local lift = smooth(marks.lift, marks.lift + 3.2, t)
        local rise = smooth(marks.rise, scene.seconds - 0.5, t)
        local face = smooth(marks.fingers, marks.eyes + 0.9, t) * (1 - smooth(marks.rise + 0.4, marks.rise + 2.2, t))
        if rise > 0 then
            WardenBody.pose(body, spot, WardenBody.rising(rise, face), t)
        else
            WardenBody.pose(body, spot, shape("Kneel", "Look", lift, face), t)
        end
        -- The core sinks low once he lands, then his eyes open.
        local core = 1 - 0.65 * smooth(marks.slam, marks.slam + 1.5, t) + 0.65 * smooth(marks.eyes, marks.eyes + 0.6, t)
        WardenBody.glow(body, { core = core, eyes = smooth(marks.eyes, marks.eyes + 0.35, t), blade = 0 })
    end)

    -- The camera, shot by shot. Offsets are from the player (facing the field) or from
    -- him (his front is -Z, towards the player).
    local function beside(offset: Vector3): Vector3
        return (CFrame.lookAt(root.Position, root.Position + forward) * CFrame.new(offset)).Position
    end
    local function before(offset: Vector3): Vector3
        return (spot * CFrame.new(offset)).Position
    end
    local stoodAt = root.Position
    shot:follow(function(): CFrame
        local t = clock()
        if t < marks.glide then
            -- Drifting along at their shoulder.
            local k = smooth(0, marks.glide, t)
            local at = beside(Vector3.new(3.4, 3.4, 10.5):Lerp(Vector3.new(5.4, 1.9, 5.6), k))
            local aim = beside(Vector3.new(-1, 1.6, -16):Lerp(Vector3.new(-2.5, 1.5, -12), k))
            stoodAt = root.Position
            return CFrame.lookAt(at, aim)
        end
        local shoulder = CFrame.lookAt(beside(Vector3.new(5.4, 1.9, 5.6)), beside(Vector3.new(-2.5, 1.5, -12)))
        local open = before(Vector3.new(-3, 5.5, -36))
        if t < marks.fall then
            -- Past them, out to the empty field, then up as the clouds light.
            local k = smooth(marks.glide, marks.kindle, t)
            local out = shoulder:Lerp(CFrame.lookAt(open, before(Vector3.new(0, 15, 0))), k)
            local up = 0.62 * smooth(marks.kindle, marks.fall, t)
            return out:Lerp(CFrame.lookAt(open, falling(t).Position + MIDDLE), up)
        elseif t < marks.close then
            -- Up towards him, high but never straight at him, so he falls down through the
            -- frame, and down with him to where he lands.
            local land = marks.slam - marks.fall
            local up = 0.62 * (1 - smooth(marks.fall + land * 0.45, marks.slam, t))
            local ground =
                CFrame.lookAt(open, before(Vector3.new(0, 15 - 9 * smooth(marks.slam - 0.3, marks.slam, t), 0)))
            return ground:Lerp(CFrame.lookAt(open, falling(t).Position + MIDDLE), up)
        elseif t < marks.eyes then
            -- Low, creeping in through the dust towards his bowed head.
            local k = smooth(marks.close, marks.eyes, t)
            local at = before(Vector3.new(-9, 3.4, -30):Lerp(Vector3.new(-2.4, 6.5, -17), k))
            return CFrame.lookAt(
                open:Lerp(at, smooth(marks.close, marks.close + 1.6, t)),
                body.face - Vector3.new(0, 1.5 * (1 - k), 0)
            )
        elseif t < marks.rise then
            -- Pulled into his eyes.
            local k = smooth(marks.eyes, marks.eyes + 1.3, t)
            local near = body.face + spot.LookVector * 3.4 + Vector3.new(0, 0.2, 0)
            return CFrame.lookAt(before(Vector3.new(-2.4, 6.5, -17)):Lerp(near, k), body.face)
        end
        -- Back out to them as he stands over the field.
        local k = smooth(marks.rise, marks.rise + 1.5, t)
        local near = body.face + spot.LookVector * 3.4
        local far = stoodAt - forward * 11 + Vector3.new(0, 4.5, 0)
        return CFrame.lookAt(near:Lerp(far, k), body.face)
    end)
    field.reveal()

    local finished = shot:wait(scene.seconds - from)
    acting:Disconnect()
    looking:Disconnect()
    RunService:UnbindFromRenderStep(WALK_STEP)
    humanoid:Move(Vector3.zero, false)
    PlayerControls.setEnabled(true)
    if not finished then
        local hide = BossScenes.hideLine
        if hide ~= nil then
            hide()
        end
    end
    shot:finish()
    field.light(0)
    WardenIntro.burn(meteor, false)
    meteor.light.Brightness = 0
    blast.Brightness = 0
    key.Brightness = 1.6
    return body
end

return WardenIntro
