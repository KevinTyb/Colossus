--!strict

--[[
    The boss fight on this screen (M4, the Gate Lion; and the Warden's bar and knocks,
    the rest of him being WardenArenaController).

    - The boss bar along the bottom of the screen, as for a true boss: the name and
      title, a deep red bar with a pale trail that shows each hit's damage, and notches:
      the Lion's at 50% and 25% (the phase change and the plea), the Warden's at each
      eighth (a finger of his opens).
    - The portcullis behind you slams down when the fight starts and grinds back up when
      it's over (on this screen only: others can still walk in and join).
    - Knockback from his hits, the notice when you try to slip out, and his lines as
      subtitles: the Lion's own voice in bone white, the Warden's in magenta, and the
      knight he was, faint and pale, like a second voice coming through.
    - The cutscenes (BossScenes): the intro, the phase change and the ending.
    - The Execute and Spare prompts, shown only to those who fought him.
    - The banner when it's over, and each move's sounds, warnings and shakes (BossFx,
      all clients).
    - The fight's music over the area's (Config/Music GateLion, GateLionRage, and the
      eerie GateLionIntro under the cutscenes).

    The server decides everything that matters (BossService); this is only how it looks.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bosses = require(Shared:WaitForChild("Config"):WaitForChild("Bosses"))
local HudLayout = require(Shared:WaitForChild("Ui"):WaitForChild("HudLayout"))
local Voices = require(Shared:WaitForChild("Config"):WaitForChild("Voices"))
local WardenFight = require(Shared:WaitForChild("Config"):WaitForChild("WardenFight"))
local SwordPoses = require(Shared:WaitForChild("Combat"):WaitForChild("SwordPoses"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local UiArt = require(Shared:WaitForChild("Config"):WaitForChild("UiArt"))

local BossScenes = require(script.Parent.BossScenes)
local BossVoice = require(script.Parent.BossVoice)
local EnemyFxController = require(script.Parent.EnemyFxController)
local HudFeed = require(script.Parent.HudFeed)
local Look = require(script.Parent.Look)
local MusicController = require(script.Parent.MusicController)
local PlayerControls = require(script.Parent.PlayerControls)
local SoundPlayer = require(script.Parent.SoundPlayer)
local SwordAnimation = require(script.Parent.SwordAnimation)
local UiScale = require(script.Parent.UiScale)

local PARCHMENT = Color3.fromHex("#F4EBD8")
local INK = Color3.fromHex("#2B2A33")
local BLOOD = Color3.fromHex("#9E2436")
local TRAIL = Color3.fromHex("#D9B46A")
-- The Warden's words: a pale corrupted pink with a solid dark edge, readable over his
-- smoke.
local WARDEN = Color3.fromHex("#F4A3B8")
local GATEKEEPER = Color3.fromHex("#A8EEE2")
local LION = Color3.fromHex("#E9DCC0")
-- Whoever speaks in the dungeon.
local DAUGHTER = Color3.fromHex("#F6E7BE")
-- How long a spoken line stays up once it has been said.
local HOLD = 0.8

-- The bar's pale trail waits this long after the last hit, then catches up.
local TRAIL_HOLD = 0.7
local TRAIL_CATCH = 0.45
local NOTCHES = { 0.5, 0.25 }
local WARDEN_NOTCHES = { 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875 }
local GATE_DROP = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local GATE_LIFT = TweenInfo.new(2.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
-- Shakes and rumbles only reach players this close.
local SHAKE_RANGE = 90

local BossController = {}

type Bar = {
    gui: ScreenGui,
    group: Frame,
    track: Frame,
    name: TextLabel,
    title: TextLabel,
    fill: Frame,
    trail: Frame,
    subtitle: TextLabel,
    echo: TextLabel,
    notice: TextLabel,
    banner: TextLabel,
    bannerBand: Frame,
}

local bar: Bar? = nil
local current: Model? = nil
local connections: { RBXScriptConnection } = {}
local shown = 0
local trailGeneration = 0
local subtitleGeneration = 0
local noticeGeneration = 0

local gateUp: { [BasePart]: CFrame? } = {}
local gateDown = false

local function garamond(italic: boolean): Font
    local base = Font.fromEnum(Enum.Font.Garamond)
    return Font.new(
        base.Family,
        Enum.FontWeight.Regular,
        if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal
    )
end

local function stroke(parent: GuiObject, thickness: number, transparency: number)
    local line = Instance.new("UIStroke")
    line.Color = INK
    line.Thickness = thickness
    line.Transparency = transparency
    line.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
    line.Parent = parent
end

local function textLabel(name: string, parent: Instance, size: number, color: Color3, italic: boolean): TextLabel
    local label = Instance.new("TextLabel")
    label.Name = name
    label.BackgroundTransparency = 1
    label.FontFace = garamond(italic)
    label.TextSize = size
    label.TextColor3 = color
    label.Text = ""
    label.Parent = parent
    return label
end

local function setNotches(track: Frame, places: { number })
    for _, child in track:GetChildren() do
        if child.Name == "Notch" then
            child:Destroy()
        end
    end
    for _, at in places do
        local notch = Instance.new("Frame")
        notch.Name = "Notch"
        notch.AnchorPoint = Vector2.new(0.5, 0.5)
        notch.Position = UDim2.fromScale(at, 0.5)
        notch.Size = UDim2.new(0, 2, 1, 6)
        notch.BackgroundColor3 = Look.Brass
        notch.BorderSizePixel = 0
        notch.ZIndex = 4
        notch.Parent = track
    end
end

local function isWarden(model: Model): boolean
    return model:GetAttribute("BossId") == WardenFight.Id
end

local function viewport(): Vector2
    local camera = workspace.CurrentCamera
    return if camera ~= nil then camera.ViewportSize else Vector2.new(1280, 720)
end

local function build(): Bar
    local gui = Instance.new("ScreenGui")
    gui.Name = "BossBar"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 6
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

    -- The bar: name and title over a long, plain, square-ended bar, all on a breath of smoke.
    local group = Look.holder("Boss", gui)
    group.AnchorPoint = Vector2.new(0.5, 0)
    group.Visible = false
    Look.smoke(group, "Smoke", 46, 26)
    UiScale.attach(gui, function()
        local view = viewport()
        local place = HudLayout.bossBar(view.X, view.Y)
        group.Position = UDim2.fromOffset(place.x, place.y)
        group.Size = UDim2.fromOffset(place.width, HudLayout.BossBarHeight)
    end)
    local name = Look.text(group, "", "Name", { size = 26, edged = true })
    name.Size = UDim2.fromScale(0.6, 0)
    local title = Look.text(group, "", "Quiet", { size = 18, align = Enum.TextXAlignment.Right, edged = true })
    title.FontFace = garamond(true)
    title.AnchorPoint = Vector2.new(1, 0)
    title.Position = UDim2.new(1, 0, 0, 5)
    title.Size = UDim2.fromScale(0.5, 0)

    local track, fill = Look.bar(group, "Track", 11, BLOOD)
    track.Position = UDim2.fromOffset(0, 35)
    fill.Size = UDim2.fromScale(1, 1)
    fill.ZIndex = 3
    local sheen = Instance.new("UIGradient")
    sheen.Rotation = 90
    sheen.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150))
    sheen.Parent = fill
    local trail = Instance.new("Frame")
    trail.Name = "Trail"
    trail.Size = UDim2.fromScale(1, 1)
    trail.BackgroundColor3 = TRAIL
    trail.BorderSizePixel = 0
    trail.ZIndex = 2
    trail.Parent = track

    -- Spoken lines, low in the middle of the screen. The echo sits just behind the
    -- knight's lines, so his voice looks doubled, as if it comes from far inside.
    local echo = textLabel("Echo", gui, 26, GATEKEEPER, true)
    echo.AnchorPoint = Vector2.new(0.5, 0.5)
    echo.Position = UDim2.new(0.5, 3, 0.72, 2)
    echo.Size = UDim2.new(0.86, 0, 0, 120)
    echo.TextWrapped = true
    echo.TextTransparency = 1
    local subtitle = textLabel("Subtitle", gui, 28, PARCHMENT, false)
    subtitle.AnchorPoint = Vector2.new(0.5, 0.5)
    subtitle.Position = UDim2.fromScale(0.5, 0.72)
    subtitle.Size = UDim2.new(0.86, 0, 0, 120)
    subtitle.TextWrapped = true
    subtitle.TextTransparency = 1
    stroke(subtitle, 1.5, 1)

    local notice = textLabel("Notice", gui, 24, PARCHMENT, true)
    notice.AnchorPoint = Vector2.new(0.5, 0.5)
    notice.Position = UDim2.fromScale(0.5, 0.64)
    notice.Size = UDim2.new(0.86, 0, 0, 90)
    notice.TextWrapped = true
    notice.TextTransparency = 1
    stroke(notice, 1.5, 1)

    -- The banner when he falls: a dark band across the middle with gold letters.
    local band = Instance.new("Frame")
    band.Name = "BannerBand"
    band.AnchorPoint = Vector2.new(0.5, 0.5)
    band.Position = UDim2.fromScale(0.5, 0.45)
    band.Size = UDim2.new(1, 0, 0, 110)
    band.BackgroundColor3 = Color3.new(0, 0, 0)
    band.BackgroundTransparency = 1
    band.BorderSizePixel = 0
    band.Parent = gui
    local bandFade = Instance.new("UIGradient")
    bandFade.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.2, 0.35),
        NumberSequenceKeypoint.new(0.8, 0.35),
        NumberSequenceKeypoint.new(1, 1),
    })
    bandFade.Parent = band
    local banner = textLabel("Banner", gui, 52, Look.Brass, false)
    banner.FontFace = Font.new(UiArt.TitleFont)
    banner.AnchorPoint = Vector2.new(0.5, 0.5)
    banner.Position = UDim2.fromScale(0.5, 0.45)
    banner.Size = UDim2.new(1, 0, 0, 70)
    banner.TextTransparency = 1
    stroke(banner, 2, 1)

    return {
        gui = gui,
        group = group,
        track = track,
        name = name,
        title = title,
        fill = fill,
        trail = trail,
        subtitle = subtitle,
        echo = echo,
        notice = notice,
        banner = banner,
        bannerBand = band,
    }
end

-- Each label's fade in progress, so a new line can stop an old fade from hiding it.
local fading: { [TextLabel]: { Tween } } = {}

local function stopFade(label: TextLabel)
    local tweens = fading[label]
    if tweens ~= nil then
        for _, tween in tweens do
            tween:Cancel()
        end
        fading[label] = nil
    end
end

local function fadeText(label: TextLabel, transparency: number, seconds: number)
    stopFade(label)
    local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local tweens = { TweenService:Create(label, info, { TextTransparency = transparency }) }
    local line = label:FindFirstChildOfClass("UIStroke")
    if line ~= nil then
        table.insert(tweens, TweenService:Create(line, info, { Transparency = math.max(transparency, 0.2) }))
    end
    for _, tween in tweens do
        tween:Play()
    end
    fading[label] = tweens
end

local function numberAttribute(model: Model, key: string, default: number): number
    local value = model:GetAttribute(key)
    return if type(value) == "number" then value else default
end

local function fraction(model: Model): number
    local max = math.max(numberAttribute(model, "MaxHealth", 1), 1)
    return math.clamp(numberAttribute(model, "Health", max) / max, 0, 1)
end

local function setFill(ui: Bar, value: number, instant: boolean)
    local size = UDim2.fromScale(value, 1)
    if instant then
        ui.fill.Size = size
        ui.trail.Size = size
        return
    end
    TweenService:Create(ui.fill, TweenInfo.new(0.12), { Size = size }):Play()
    if value >= ui.trail.Size.X.Scale then
        -- Healed: the trail has nothing to show.
        ui.trail.Size = size
        return
    end
    trailGeneration += 1
    local mine = trailGeneration
    task.delay(TRAIL_HOLD, function()
        if mine == trailGeneration then
            TweenService:Create(ui.trail, TweenInfo.new(TRAIL_CATCH, Enum.EasingStyle.Quad), { Size = size }):Play()
        end
    end)
end

local function disconnectAll()
    for _, connection in connections do
        connection:Disconnect()
    end
    table.clear(connections)
end

-- `notches`: a dungeon boss brings its own.
local function showBar(model: Model, notches: { number }?)
    local ui = bar
    if ui == nil then
        return
    end
    shown += 1
    disconnectAll()
    local display = model:GetAttribute("DisplayName")
    local title = model:GetAttribute("Title")
    setNotches(ui.track, notches or (if isWarden(model) then WARDEN_NOTCHES else NOTCHES))
    ui.name.Text = if type(display) == "string" then display else model.Name
    ui.title.Text = if type(title) == "string" then title else ""
    setFill(ui, fraction(model), true)
    local function onHealth()
        setFill(ui, fraction(model), false)
    end
    table.insert(connections, model:GetAttributeChangedSignal("Health"):Connect(onHealth))
    table.insert(connections, model:GetAttributeChangedSignal("MaxHealth"):Connect(onHealth))
    if not ui.group.Visible then
        Look.fade(ui.group, 0, 0)
        ui.group.Visible = true
    end
    HudFeed.setBossBar(true)
    Look.fade(ui.group, 1, 1.2)
end

local function hideBar(delay: number)
    local ui = bar
    if ui == nil then
        return
    end
    local mine = shown
    disconnectAll()
    task.delay(delay, function()
        if mine ~= shown then
            return
        end
        Look.fade(ui.group, 0, 1.5)
        task.delay(1.5, function()
            if mine == shown then
                ui.group.Visible = false
                HudFeed.setBossBar(false)
            end
        end)
    end)
end

-- The dungeon's bosses use the same bar (DungeonController).
BossController.showBar = showBar
BossController.hideBar = hideBar

-- The portcullis -------------------------------------------------------------------

local function liftOf(part: BasePart): number
    local lift = part:GetAttribute("Lift")
    return if type(lift) == "number" then lift else 0
end

local function gateParts(): { BasePart }
    local parts = {}
    for _, instance in CollectionService:GetTagged("UndercroftGate") do
        if instance:IsA("BasePart") then
            table.insert(parts, instance)
        end
    end
    return parts
end

local function dropPart(part: BasePart, animate: boolean)
    local up: CFrame = gateUp[part] or part.CFrame
    gateUp[part] = up
    local goal = up - Vector3.new(0, liftOf(part), 0)
    if animate then
        TweenService:Create(part, GATE_DROP, { CFrame = goal }):Play()
    else
        part.CFrame = goal
    end
end

local function localRoot(): BasePart?
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    return if root ~= nil and root:IsA("BasePart") then root else nil
end

local function near(position: Vector3, range: number): number
    local root = localRoot()
    if root == nil then
        return 0
    end
    local distance = (root.Position - position).Magnitude
    return math.clamp(1 - distance / range, 0, 1)
end

-- The biggest piece of the gate: where its sounds and dust come from.
local function gateMain(parts: { BasePart }): BasePart?
    local best: BasePart? = nil
    local bestVolume = 0
    for _, part in parts do
        local volume = part.Size.X * part.Size.Y * part.Size.Z
        if volume > bestVolume then
            best = part
            bestVolume = volume
        end
    end
    return best
end

local function dropGate()
    if gateDown then
        return
    end
    gateDown = true
    local parts = gateParts()
    for _, part in parts do
        dropPart(part, true)
    end
    local main = gateMain(parts)
    if main ~= nil then
        local up = gateUp[main] or main.CFrame
        local base = up.Position - Vector3.new(0, liftOf(main) + main.Size.Y / 2, 0)
        task.delay(GATE_DROP.Time, function()
            SoundPlayer.play(Sfx.gateLion.gate, base)
            SoundPlayer.play(Sfx.gateLion.gateRumble, base)
            EnemyFxController.dust(base, 24, 12, 3)
            EnemyFxController.shake(0.55 * near(base, 60), 0.5)
        end)
    end
end

local function liftGate()
    if not gateDown then
        return
    end
    gateDown = false
    local parts = gateParts()
    for _, part in parts do
        local up = gateUp[part]
        if up ~= nil then
            TweenService:Create(part, GATE_LIFT, { CFrame = up }):Play()
        end
    end
    local main = gateMain(parts)
    if main ~= nil then
        SoundPlayer.play(Sfx.gateLion.gateRumble, main.Position)
    end
end

-- Lines and notices ----------------------------------------------------------------

-- How long the reveal takes, letter by letter: the knight's voice comes slowly, with
-- long pauses where it breaks off ("Please... take me..."); the Lion's is measured.
-- The words appear as they are spoken.
-- With the lines unspoken (Config/Voices.Spoken), each part is carried by a sound of
-- whoever says it: a low growl from the Lion (a roar for a bellow, which BossScenes
-- already plays), a deep rumble for the Warden. The knight he was only sighs in words.
local function utter(speaker: string, style: string?, index: number)
    local model = current
    local root = if model ~= nil then model.PrimaryPart else nil
    if root == nil or Voices.Spoken or style == "Bellow" or workspace:GetAttribute("SpeakBossLines") == true then
        return
    end
    if speaker == "Lion" then
        SoundPlayer.play(Sfx.gateLion.growl, root, if index == 1 then 0.6 else 0.45, 0.9)
    elseif speaker == "Warden" and index == 1 then
        SoundPlayer.play(Sfx.gateLion.gateRumble, root, 0.5, 0.7)
    end
end

local function showLine(text: string, speaker: string, seconds: number, style: string?)
    local ui = bar
    if ui == nil then
        BossVoice.say(text, speaker, style)
        return
    end
    subtitleGeneration += 1
    local mine = subtitleGeneration
    local knight = speaker == "Gatekeeper"
    local lion = speaker == "Lion"
    local bellow = style == "Bellow"
    local shownText = Voices.plain(text)
    -- Where each part of the line ends in the words shown (they are joined by spaces).
    local ends: { number } = {}
    local count = 0
    for index, part in Voices.parts(text) do
        count += (if index > 1 then 1 else 0) + #part.text
        ends[index] = count
    end
    -- The words appear part by part as each is said, holding through the pauses.
    local revealFrom, revealTo, revealStart, revealLength = 0, 0, os.clock(), 0
    BossVoice.say(text, speaker, style, function(index: number, partSeconds: number)
        if mine ~= subtitleGeneration then
            return
        end
        utter(speaker, style, index)
        revealFrom = if index > 1 then (ends[index - 1] or 0) + 1 else 0
        revealTo = ends[index] or #shownText
        revealStart = os.clock()
        revealLength = partSeconds * 0.9
    end)
    -- The last line may still be fading out: stop it hiding this one.
    stopFade(ui.subtitle)
    stopFade(ui.echo)
    ui.subtitle.Text = shownText
    ui.subtitle.FontFace = garamond(knight)
    ui.subtitle.TextSize = if bellow then 40 elseif knight then 26 elseif lion then 30 else 32
    ui.subtitle.TextColor3 = if knight
        then GATEKEEPER
        elseif lion then LION
        elseif speaker == "Daughter" then DAUGHTER
        else WARDEN
    ui.subtitle.MaxVisibleGraphemes = 0
    ui.subtitle.TextTransparency = if knight then 0.15 else 0
    local line = ui.subtitle:FindFirstChildOfClass("UIStroke")
    if line ~= nil then
        line.Transparency = if knight then 0.6 elseif speaker == "Warden" then 0 else 0.2
        line.Thickness = if speaker == "Warden" then 2.5 else 1.5
    end
    ui.echo.Text = shownText
    ui.echo.MaxVisibleGraphemes = 0
    ui.echo.TextTransparency = if knight then 0.8 else 1
    local length = #shownText
    local expected = Voices.spokenSeconds(text, speaker, style)
    task.spawn(function()
        local started = os.clock()
        while mine == subtitleGeneration do
            local clock = os.clock()
            local t = clock - started
            local k = if revealLength <= 0 then 1 else math.min((clock - revealStart) / revealLength, 1)
            local shownLetters = math.floor(revealFrom + (revealTo - revealFrom) * k)
            ui.subtitle.MaxVisibleGraphemes = shownLetters
            ui.echo.MaxVisibleGraphemes = shownLetters
            if knight then
                -- The second voice drifts a little behind the first.
                ui.echo.Position = UDim2.new(0.5, 3 + math.sin(t * 2.1) * 2, 0.72, 2 + math.sin(t * 1.3) * 1.5)
            end
            local said = revealTo >= length and k >= 1
            if said and (not knight or t >= seconds) then
                break
            end
            -- However the voice went, the words are all shown in the end.
            if t >= math.max(expected, seconds) + 4 then
                break
            end
            task.wait()
        end
        if mine ~= subtitleGeneration then
            return
        end
        ui.subtitle.MaxVisibleGraphemes = -1
        ui.echo.MaxVisibleGraphemes = -1
        task.wait(HOLD)
        if mine == subtitleGeneration then
            fadeText(ui.subtitle, 1, 1.2)
            fadeText(ui.echo, 1, 1.6)
        end
    end)
end

-- Shows a line as a subtitle (the Warden's intro says his through here).
BossController.say = showLine

-- A skipped scene takes its subtitle with it.
BossScenes.hideLine = function()
    local ui = bar
    subtitleGeneration += 1
    if ui ~= nil then
        fadeText(ui.subtitle, 1, 0.3)
        fadeText(ui.echo, 1, 0.3)
    end
end

local function showNotice(text: string, seconds: number)
    local ui = bar
    if ui == nil then
        return
    end
    noticeGeneration += 1
    local mine = noticeGeneration
    ui.notice.Text = text
    fadeText(ui.notice, 0, 0.3)
    task.delay(seconds, function()
        if mine == noticeGeneration then
            fadeText(ui.notice, 1, 1)
        end
    end)
end

local function showBanner(model: Model)
    local ui = bar
    if ui == nil then
        return
    end
    local display = model:GetAttribute("DisplayName")
    local name = if type(display) == "string" then display else "The foe"
    ui.banner.Text = `{string.upper(name)} IS {if isWarden(model) then "NO MORE" else "AT REST"}`
    local view = viewport()
    local letters = HudLayout.bannerLetters(view.X, view.Y, #ui.banner.Text)
    ui.banner.TextSize = letters
    fadeText(ui.banner, 0, 1.2)
    TweenService:Create(ui.bannerBand, TweenInfo.new(1.2), { BackgroundTransparency = 0 }):Play()
    TweenService:Create(ui.banner, TweenInfo.new(5, Enum.EasingStyle.Linear), { TextSize = letters * 1.07 }):Play()
    task.delay(4.5, function()
        fadeText(ui.banner, 1, 1.5)
        TweenService:Create(ui.bannerBand, TweenInfo.new(1.5), { BackgroundTransparency = 1 }):Play()
    end)
end

-- Events from the server -----------------------------------------------------------

local function knock(velocity: Vector3)
    local character = Players.LocalPlayer.Character
    local root = localRoot()
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if root == nil or humanoid == nil or humanoid.Health <= 0 then
        return
    end
    -- Off the ground first, so the run controller doesn't eat the push at once.
    humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
    root.AssemblyLinearVelocity = velocity
    EnemyFxController.shake(0.5, 0.3)
end

-- His state's moments that only this screen's fighter sees: the phase change's
-- cutscene, and kneeling beaten for the choice.
local lion = Bosses.get("GateLion")

local function watchFight(model: Model)
    -- Each scene's lines are made a little ahead of it (Roblox makes only so many a
    -- minute): the intro's and the phase change's now, the rest as the fight goes on.
    local scenes = { lion.intro.lines, lion.rage.lines }
    for _, toSay in scenes do
        BossVoice.prepare(toSay)
    end
    table.insert(
        connections,
        model:GetAttributeChangedSignal("PhaseAt"):Connect(function()
            BossVoice.prepare({ lion.plea })
            BossVoice.prepare(lion.yielded.lines)
        end)
    )
    table.insert(
        connections,
        model:GetAttributeChangedSignal("PleaAt"):Connect(function()
            BossVoice.prepare(lion.execute.lines)
            BossVoice.prepare(lion.spare.lines)
        end)
    )
    table.insert(
        connections,
        model:GetAttributeChangedSignal("PhaseAt"):Connect(function()
            if current == model and model:GetAttribute("State") == "PhaseChange" then
                BossScenes.rage(model, showLine)
            end
        end)
    )
    table.insert(
        connections,
        model:GetAttributeChangedSignal("Ending"):Connect(function()
            if current == model and model:GetAttribute("Ending") == "Yielded" then
                hideBar(1.5)
                BossScenes.yielded(model, showLine)
            end
        end)
    )
end

-- The Warden's weight on you: down on one knee for as long as it lasts.
local function pressDown(seconds: number)
    local character = Players.LocalPlayer.Character
    if character == nil then
        return
    end
    PlayerControls.hold(seconds)
    SwordAnimation.perform(character, SwordPoses.Forced)
    EnemyFxController.shake(0.8, 0.4)
    task.delay(seconds, function()
        SwordAnimation.stop(character)
    end)
end

local function onBossEvent(kind: unknown, a: unknown, b: unknown, c: unknown, d: unknown)
    if kind == "Start" and typeof(a) == "Instance" and a:IsA("Model") then
        current = a
        showBar(a)
        if isWarden(a) then
            -- No gate and no scenes of the Lion's; the field plays his music.
            return
        end
        watchFight(a)
        dropGate()
        if a:GetAttribute("State") == "Awaken" then
            BossScenes.intro(a, showLine)
        else
            MusicController.override(if a:GetAttribute("Phase") == 2 then "GateLionRage" else "GateLion")
        end
    elseif kind == "End" and typeof(a) == "Instance" and a:IsA("Model") then
        local won = b == true
        current = nil
        if isWarden(a) then
            -- (The field has its own music, and its own way out.)
            hideBar(0)
            if won then
                showBanner(a)
            end
        elseif won then
            -- Sent once his story has ended (the choice and its scene): the banner now.
            hideBar(0)
            showBanner(a)
            task.delay(4, liftGate)
            task.delay(6, function()
                if current == nil then
                    MusicController.override(nil)
                end
            end)
        else
            hideBar(0)
            liftGate()
            MusicController.override(nil)
        end
    elseif kind == "Ending" and typeof(a) == "Instance" and a:IsA("Model") and type(b) == "string" then
        local chooser = if typeof(c) == "Instance" and c:IsA("Player") then c else nil
        local startedAt = if type(d) == "number" then d else workspace:GetServerTimeNow()
        BossScenes.ending(a, b, chooser, startedAt, showLine)
    elseif kind == "Knock" and typeof(a) == "Vector3" then
        knock(a)
    elseif kind == "Press" and type(a) == "number" then
        pressDown(a)
    elseif kind == "Pulled" then
        showNotice("The gate is sealed. The only way out is through him.", 3)
    elseif kind == "Voice" and type(a) == "string" then
        local speaker = if type(b) == "string" then b else "Warden"
        local seconds = if type(c) == "number" then c else 3
        showLine(a, speaker, seconds)
    end
end

local function partOf(model: Model, name: string): BasePart?
    local part = model:FindFirstChild(name, true)
    return if part ~= nil and part:IsA("BasePart") then part else nil
end

-- A short burst of fire on the floor (an ember bursting).
local function flameBurst(at: Vector3, radius: number)
    local holder = Instance.new("Part")
    holder.Name = "EmberBurst"
    holder.Anchored = true
    holder.CanCollide = false
    holder.CanQuery = false
    holder.CanTouch = false
    holder.Transparency = 1
    holder.Size = Vector3.new(radius, 0.2, radius)
    holder.Position = at
    holder.Parent = workspace
    local fire = Instance.new("Fire")
    fire.Color = Color3.fromHex("#FF7A2E")
    fire.SecondaryColor = Color3.fromHex("#E8345F")
    fire.Size = math.clamp(radius * 1.6, 4, 16)
    fire.Heat = 18
    fire.Parent = holder
    local light = Instance.new("PointLight")
    light.Color = Color3.fromHex("#FF7A2E")
    light.Range = radius * 3
    light.Brightness = 6
    light.Parent = holder
    TweenService:Create(light, TweenInfo.new(0.8), { Brightness = 0 }):Play()
    task.delay(0.5, function()
        fire.Enabled = false
    end)
    task.delay(2, function()
        holder:Destroy()
    end)
end

local function onBossFx(model: unknown, kind: unknown, position: unknown, seconds: unknown, radius: unknown)
    if typeof(model) ~= "Instance" or not (model :: Instance):IsA("Model") then
        return
    end
    local boss = model :: Model
    local root = boss.PrimaryPart
    if root == nil or isWarden(boss) then
        return
    end
    local at: Vector3 = if typeof(position) == "Vector3" then position else root.Position
    local length: number = if type(seconds) == "number" then seconds else 1
    local reach: number = if type(radius) == "number" then radius else 8
    local head: BasePart = partOf(boss, "Head") or root
    local sounds = Sfx.gateLion
    local feet = root.Position - Vector3.new(0, root.Size.Y / 2 + 6.5, 0)
    if kind == "Roar" then
        -- The phase change's scream is the great one, thunder and all.
        local scream = boss:GetAttribute("State") == "PhaseChange"
        SoundPlayer.play(if scream then sounds.roarBlast else sounds.roar, head)
        EnemyFxController.shake(0.45 * near(root.Position, SHAKE_RANGE), math.min(length, 2.5))
        EnemyFxController.dust(feet, 18, 10, 3)
    elseif kind == "Growl" then
        -- He paws the floor before the charge: a growl and claws on stone.
        SoundPlayer.play(sounds.growl, head)
        local paws = math.max(1, math.floor(length / 0.4))
        for i = 0, paws - 1 do
            task.delay(0.15 + i * 0.4, function()
                local hand = partOf(boss, "HandR")
                local spot = if hand ~= nil then hand.Position else feet
                SoundPlayer.play(sounds.paw, spot)
                EnemyFxController.dust(Vector3.new(spot.X, feet.Y, spot.Z), 6, 6, 1.6)
            end)
        end
    elseif kind == "Tell" then
        if boss:GetAttribute("Charged") == true then
            -- The hard one: a low snarl as he draws back.
            SoundPlayer.play(sounds.growl, head, 0.7, 1.25)
        end
    elseif kind == "Strike" then
        local move = boss:GetAttribute("Move")
        if move == "SpearThrow" or move == "EmberRain" then
            return
        elseif move == "MaceSweep" or move == "MaceSmash" or move == "LeapSlam" then
            SoundPlayer.play(sounds.swing, root)
        elseif move == "ShieldCharge" then
            SoundPlayer.play(sounds.snarl, head)
            SoundPlayer.play(sounds.heavy, root)
        elseif boss:GetAttribute("Charged") == true then
            SoundPlayer.play(sounds.heavy, root)
        else
            SoundPlayer.play(sounds.jab, root)
        end
    elseif kind == "ChargeHit" then
        SoundPlayer.play(sounds.impact, at)
        EnemyFxController.shake(0.8 * near(at, 40), 0.4)
    elseif kind == "Skid" then
        SoundPlayer.play(sounds.skid, feet)
        EnemyFxController.dust(feet, 20, 9, 2.5)
    elseif kind == "Throw" then
        local hand = partOf(boss, "HandR")
        SoundPlayer.play(sounds.throw, hand or root)
    elseif kind == "Return" then
        SoundPlayer.play(sounds.throw, at, 0.8, 1.3)
    elseif kind == "Felled" then
        SoundPlayer.play(sounds.tired, head)
        SoundPlayer.play(sounds.felled, root)
        SoundPlayer.play(sounds.impact, feet, 0.8, 0.8)
        EnemyFxController.shake(0.6 * near(root.Position, SHAKE_RANGE), 1.2)
        EnemyFxController.dust(feet, 30, 12, 3.5)
    elseif kind == "Evade" then
        SoundPlayer.play(sounds.evade, root)
        EnemyFxController.dust(feet, 8, 7, 1.6)
    elseif kind == "Block" then
        -- The shield turns the blow aside.
        SoundPlayer.play(sounds.block, at)
        EnemyFxController.dust(at, 5, 9, 0.7)
    elseif kind == "Whirlwind" then
        -- The mace whistles round and round.
        local swings = math.max(1, math.floor(length / 0.35))
        for i = 0, swings - 1 do
            task.delay(i * 0.35, function()
                if boss.Parent ~= nil then
                    SoundPlayer.play(sounds.swing, root, 0.7, 1 + 0.05 * (i % 3))
                    EnemyFxController.dust(feet, 4, 10, 1.2)
                end
            end)
        end
    elseif kind == "Leap" then
        -- Where he will land, warned before he gets there.
        SoundPlayer.play(sounds.snarl, head)
        EnemyFxController.slamWarning(at, length, reach)
    elseif kind == "Slam" then
        SoundPlayer.play(sounds.smash, at)
        SoundPlayer.play(sounds.smashStone, at)
        EnemyFxController.shockwave(at, reach)
    elseif kind == "Smash" then
        SoundPlayer.play(sounds.smash, at)
        SoundPlayer.play(sounds.smashStone, at)
        EnemyFxController.shockwave(at, reach)
        flameBurst(at, reach * 0.6)
    elseif kind == "Embers" then
        -- Each ember glows on the floor before it bursts.
        EnemyFxController.slamWarning(at, length, reach)
    elseif kind == "EmberBurst" then
        SoundPlayer.play(sounds.burst, at)
        flameBurst(at, reach)
        EnemyFxController.dust(at, 10, 8, 1.5)
        EnemyFxController.shake(0.3 * near(at, 30), 0.25)
    elseif kind == "Plea" then
        SoundPlayer.play(sounds.pained, head)
    elseif kind == "Behead" then
        -- Stone parts at the neck.
        SoundPlayer.play(sounds.behead, at)
        SoundPlayer.play(sounds.felled, at, 0.6, 1.2)
        EnemyFxController.dust(at, 24, 9, 1.8)
        EnemyFxController.shake(0.5 * near(at, 40), 0.5)
    end
end

function BossController.start(remotes: Folder)
    bar = build()
    local event = remotes:WaitForChild(Remotes.BossEvent) :: RemoteEvent
    event.OnClientEvent:Connect(onBossEvent)
    local fx = remotes:WaitForChild(Remotes.BossFx) :: RemoteEvent
    fx.OnClientEvent:Connect(onBossFx)
    -- The ending's prompts are only for those who fought him.
    local function watchPrompts(instance: Instance)
        if not instance:IsA("Model") then
            return
        end
        instance.DescendantAdded:Connect(function(descendant: Instance)
            if descendant:IsA("ProximityPrompt") and current ~= instance then
                descendant.Enabled = false
            end
        end)
    end
    for _, model in CollectionService:GetTagged("Boss") do
        watchPrompts(model)
    end
    CollectionService:GetInstanceAddedSignal("Boss"):Connect(watchPrompts)
    -- With streaming on, a gate piece can arrive while the gate is down.
    CollectionService:GetInstanceAddedSignal("UndercroftGate"):Connect(function(instance: Instance)
        if gateDown and instance:IsA("BasePart") then
            dropPart(instance, false)
        end
    end)
    CollectionService:GetInstanceRemovedSignal("UndercroftGate"):Connect(function(instance: Instance)
        if instance:IsA("BasePart") then
            gateUp[instance] = nil
        end
    end)
    -- Falling in the fight ends it for you (the server sends End), but a respawn
    -- elsewhere must never leave the gate down on this screen.
    Players.LocalPlayer.CharacterAdded:Connect(function()
        if current == nil then
            liftGate()
        end
    end)
end

return BossController
