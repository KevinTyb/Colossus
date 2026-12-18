--!strict

--[[
    Brings the enemies to life on each screen, in code (no animation uploads).

    Scavengers scuttle on a tripod gait, bob their shell, look around while idle, rear
    up during the wind-up and lunge when they strike. Sentinels stride, swing their
    arms, raise both fists over their head to wind up, and slam them down.
    Both flinch when hit, and their core light pulses (and flares in the wind-up).

    Second attacks: a Scavenger crouches low and trembles before its charge, then
    dashes head down. A Sentinel crouches with its fists raised before its slam, tucks
    its legs in the leap, and brings both fists down as it lands.

    Only the joints' Transform is changed, which never replicates, so the server's
    model stays exactly where the game logic put it.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local ANIMATE_DISTANCE = 220
local WINDUP_FLARE = Color3.fromHex("#F4EBD8")

type Animated = {
    model: Model,
    root: BasePart,
    kind: string,
    scale: number,
    motors: { [string]: Motor6D },
    light: PointLight?,
    lightColor: Color3,
    seed: number,
    phase: number,
    state: string,
    windupAt: number?,
    -- The wind-up under way is for the second attack (charge or slam).
    specialWindup: boolean,
    -- When the charge or leap started, while it lasts.
    specialAt: number?,
    lungeAt: number?,
    flinchAt: number?,
}

local EnemyAnimator = {}

local animated: { [Model]: Animated } = {}

local function setUp(instance: Instance)
    if not instance:IsA("Model") or animated[instance] ~= nil then
        return
    end
    local model = instance
    local root = model.PrimaryPart or model:WaitForChild("HumanoidRootPart", 5)
    if root == nil or not root:IsA("BasePart") then
        return
    end
    -- Wait for the joints to stream in.
    local deadline = os.clock() + 5
    while #model:GetDescendants() < 8 and os.clock() < deadline do
        task.wait(0.1)
    end
    local motors: { [string]: Motor6D } = {}
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("Motor6D") then
            motors[descendant.Name] = descendant
        end
    end
    local light = model:FindFirstChild("CoreLight", true)
    local scale = model:GetAttribute("Scale")
    local entry: Animated = {
        model = model,
        root = root,
        kind = tostring(model:GetAttribute("EnemyType")),
        scale = if type(scale) == "number" then scale else 1,
        motors = motors,
        light = if light ~= nil and light:IsA("PointLight") then light else nil,
        lightColor = if light ~= nil and light:IsA("PointLight") then light.Color else Color3.new(1, 1, 1),
        seed = math.random() * 100,
        phase = 0,
        state = "Idle",
        windupAt = nil,
        specialWindup = false,
        specialAt = nil,
        lungeAt = nil,
        flinchAt = nil,
    }
    animated[model] = entry

    model:GetAttributeChangedSignal("State"):Connect(function()
        local state = tostring(model:GetAttribute("State"))
        local now = os.clock()
        if state == "Windup" or state == "SpecialWindup" then
            entry.windupAt = now
            entry.specialWindup = state == "SpecialWindup"
        elseif state == "Special" then
            entry.windupAt = nil
            entry.specialAt = now
        elseif entry.state == "Windup" or entry.state == "Special" then
            -- The blow lands (or the slam hits the ground).
            entry.windupAt = nil
            entry.specialAt = nil
            entry.lungeAt = now
        else
            entry.windupAt = nil
            entry.specialAt = nil
        end
        entry.state = state
    end)
    local lastHealth = model:GetAttribute("Health")
    model:GetAttributeChangedSignal("Health"):Connect(function()
        local health = model:GetAttribute("Health")
        if type(health) == "number" and type(lastHealth) == "number" and health < lastHealth then
            entry.flinchAt = os.clock()
        end
        lastHealth = health
    end)
    model.Destroying:Connect(function()
        animated[model] = nil
    end)
end

local function setTransform(entry: Animated, name: string, cframe: CFrame)
    local motor: Motor6D? = entry.motors[name]
    if motor ~= nil and motor.Parent ~= nil then
        motor.Transform = cframe
    end
end

-- 1 at the moment of `since`, easing to 0 over `length` seconds.
local function decay(since: number?, now: number, length: number): number
    if since == nil then
        return 0
    end
    local t = (now - since) / length
    if t >= 1 or t < 0 then
        return 0
    end
    return 1 - t * t
end

local function windupAmount(entry: Animated, now: number): number
    if entry.windupAt == nil then
        return 0
    end
    return math.clamp((now - entry.windupAt) / 0.35, 0, 1)
end

local function animateScavenger(entry: Animated, now: number, speed: number)
    local s = entry.scale
    local moving = math.clamp(speed / 6, 0, 1)
    local t = now + entry.seed
    local amount = windupAmount(entry, now)
    -- A normal wind-up rears up; the charge wind-up crouches low and trembles.
    local windup = if entry.specialWindup then 0 else amount
    local crouch = if entry.specialWindup then amount else 0
    local dashing = if entry.specialAt ~= nil then 1 else 0
    local tremble = math.sin(t * 45) * 0.06 * crouch
    local lunge = decay(entry.lungeAt, now, 0.3)
    local flinch = decay(entry.flinchAt, now, 0.25)

    -- Tripod gait: legs 1, 4 and 5 move together, then 2, 3 and 6.
    for i = 1, 6 do
        -- Which side the leg is on, from where its hip actually sits.
        local motor: Motor6D? = entry.motors[`Leg{i}`]
        local side = if motor and motor.C0.Position.X > 0 then 1 else -1
        local group = if i == 1 or i == 4 or i == 5 then 0 else math.pi
        local swing = math.sin(entry.phase + group) * 0.45 * moving
        local lift = math.max(0, math.cos(entry.phase + group)) * 0.35 * moving
        local twitch = math.sin(t * 2.3 + i) * 0.05 * (1 - moving)
        -- Legs splay out as it rears up.
        setTransform(
            entry,
            `Leg{i}`,
            CFrame.Angles(0, swing + twitch + tremble, side * (lift + windup * 0.25 + crouch * 0.35))
        )
    end

    local bob = (math.sin(t * 2.2) * 0.06 * (1 - moving) + math.sin(entry.phase * 2) * 0.1 * moving) * s
    local idle = if entry.state == "Idle" then 1 - moving else 0
    local yaw = math.sin(t * 0.6) * 0.35 * idle
    local pitch = windup * 0.45 - crouch * 0.25 - dashing * 0.3 - lunge * 0.35 + flinch * 0.2
    local roll = math.sin(t * 9) * 0.08 * flinch + tremble
    local height = bob + windup * 0.3 * s - crouch * 0.35 * s
    setTransform(entry, "Shell", CFrame.new(0, height, -lunge * 0.4 * s) * CFrame.Angles(pitch, yaw, roll))
end

local function animateSentinel(entry: Animated, now: number, speed: number)
    local moving = math.clamp(speed / 5, 0, 1)
    local t = now + entry.seed
    local windup = windupAmount(entry, now)
    -- In the leap the fists stay up and the legs tuck in.
    local leaping = if entry.specialAt ~= nil then 1 else 0
    local crouch = if entry.specialWindup then windup else 0
    local slam = decay(entry.lungeAt, now, 0.45)
    local flinch = decay(entry.flinchAt, now, 0.3)

    local stride = math.sin(entry.phase) * 0.5 * moving * (1 - leaping)
    local tuck = leaping * 0.55 + crouch * 0.25
    setTransform(entry, "LegL", CFrame.Angles(stride + tuck, 0, 0))
    setTransform(entry, "LegR", CFrame.Angles(-stride + tuck, 0, 0))

    -- Both fists go up over the head in the wind-up, then come down hard.
    local raise = math.max(windup, leaping) * 2.6 + slam * 0.9
    local sway = math.sin(t * 1.4) * 0.05 * (1 - moving)
    setTransform(entry, "ArmL", CFrame.Angles(-stride * 0.8 + raise + sway, 0, 0))
    setTransform(entry, "ArmR", CFrame.Angles(stride * 0.8 + raise - sway, 0, 0))

    local idle = if entry.state == "Idle" then 1 - moving else 0
    local look = math.sin(t * 0.5) * 0.5 * idle
    setTransform(
        entry,
        "Head",
        CFrame.Angles(windup * 0.2 + crouch * 0.2 - flinch * 0.25, look, math.sin(t * 8) * 0.1 * flinch)
    )
end

local function update(dt: number)
    local camera = workspace.CurrentCamera
    local now = os.clock()
    for model, entry in animated do
        if model.Parent == nil then
            animated[model] = nil
            continue
        end
        if model:GetAttribute("State") == "Defeated" then
            continue
        end
        local position = entry.root.Position
        if camera ~= nil and (camera.CFrame.Position - position).Magnitude > ANIMATE_DISTANCE then
            continue
        end
        local velocity = entry.root.AssemblyLinearVelocity
        local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
        -- Steps per second follow the walking speed, slower for bigger bodies.
        entry.phase += dt * speed * 0.9 / entry.scale

        if entry.kind == "Sentinel" then
            animateSentinel(entry, now, speed)
        else
            animateScavenger(entry, now, speed)
        end

        local light = entry.light
        if light ~= nil then
            local windup = windupAmount(entry, now)
            light.Brightness = 1.4 + math.sin((now + entry.seed) * 3) * 0.5 + windup * 4
            light.Color = entry.lightColor:Lerp(WINDUP_FLARE, windup)
        end
    end
end

function EnemyAnimator.start()
    for _, model in CollectionService:GetTagged("Enemy") do
        task.spawn(setUp, model)
    end
    CollectionService:GetInstanceAddedSignal("Enemy"):Connect(function(model: Instance)
        task.spawn(setUp, model)
    end)
    RunService.RenderStepped:Connect(update)
end

return EnemyAnimator
