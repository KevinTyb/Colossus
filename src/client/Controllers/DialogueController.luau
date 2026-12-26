--!strict

--[[
    Talking to the valley's people (Config/Dialogue). Anything tagged "DialogueNpc" with
    a DialogueId attribute gets a Talk prompt. Talking turns the camera over your
    shoulder onto them, shows their greeting, and lists the questions you can ask, with
    Farewell last (a click, the number of the line, or A on a gamepad picks one). Asked
    questions grey out but can be asked again. Each question asked
    is saved (Remotes.DialogueAsked), so a moment's reaction leads the list only once.
    A question can be about something you carry: you hold it up while they answer.

    The speaker's face is the part an ObjectValue child named "Face" points at, else the
    top of the tagged part.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dialogue = require(Shared:WaitForChild("Config"):WaitForChild("Dialogue"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Restoration = require(Shared:WaitForChild("Restoration"):WaitForChild("Restoration"))
local TalkLayout = require(Shared:WaitForChild("Ui"):WaitForChild("TalkLayout"))

local Cinematic = require(script.Parent.Cinematic)
local HeldHead = require(script.Parent.HeldHead)
local InputKind = require(script.Parent.InputKind)
local Look = require(script.Parent.Look)
local PlayerControls = require(script.Parent.PlayerControls)
local StateController = require(script.Parent.StateController)
local UiScale = require(script.Parent.UiScale)

local TALK_DISTANCE = 14
-- Letters per second for the typed-out lines.
local TYPE_SPEED = 55

local DialogueController = {}

local speakersById: { [string]: BasePart? } = {}
local prompts: { [BasePart]: ProximityPrompt? } = {}
-- Questions asked, per speaker: the saved ones plus any asked since the last state.
local asked: { [string]: { [string]: boolean } } = {}
local talking = false
local askedRemote: RemoteEvent

local function faceOf(part: BasePart): Vector3
    local face = part:FindFirstChild("Face")
    if face ~= nil and face:IsA("ObjectValue") and face.Value ~= nil and face.Value:IsA("BasePart") then
        return face.Value.Position
    end
    return part.Position + Vector3.new(0, part.Size.Y * 0.3, 0)
end

-- Over the player's right shoulder, looking at the speaker; further back for a giant.
-- For a giant the camera stays low and aims below the face (at the chest), so the face
-- sits in the top of the frame above the panel instead of the shot tilting up at the sky.
local function framing(root: BasePart, face: Vector3): CFrame
    local flat = Vector3.new(face.X - root.Position.X, 0, face.Z - root.Position.Z)
    local toward = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
    local right = Vector3.new(-toward.Z, 0, toward.X)
    local rise = math.max(0, face.Y - root.Position.Y)
    local back = 7 + rise * 0.45
    local eye = root.Position + Vector3.new(0, 3 + rise * 0.18, 0) - toward * back + right * 3
    local aim = face - Vector3.new(0, rise * 0.3, 0)
    return CFrame.lookAt(eye, aim)
end

type Panel = {
    line: TextLabel,
    options: Frame,
    hint: TextLabel,
    fit: TalkLayout.TalkLayout,
}

-- A choice, and the key that picks it.
type Option = { button: ImageButton, pick: () -> () }

local KEYS: { [Enum.KeyCode]: number } = {
    [Enum.KeyCode.One] = 1,
    [Enum.KeyCode.Two] = 2,
    [Enum.KeyCode.Three] = 3,
    [Enum.KeyCode.Four] = 4,
    [Enum.KeyCode.Five] = 5,
    [Enum.KeyCode.Six] = 6,
    [Enum.KeyCode.Seven] = 7,
    [Enum.KeyCode.Eight] = 8,
    [Enum.KeyCode.Nine] = 9,
    [Enum.KeyCode.Zero] = 10,
}

-- Their name on a stone plate, what they say, and the questions, over smoke that rises from
-- the bottom of the screen.
local function buildPanel(parent: ScreenGui, speakerName: string, optionCount: number): Panel
    local camera = workspace.CurrentCamera
    local view = if camera ~= nil then camera.ViewportSize else Vector2.new(1280, 720)
    local fit = TalkLayout.compute(view.X, view.Y, optionCount + 1)
    local k = fit.letters

    local smoke = Instance.new("Frame")
    smoke.Name = "Smoke"
    smoke.BorderSizePixel = 0
    smoke.BackgroundColor3 = Look.Smoke
    smoke.AnchorPoint = Vector2.new(0, 1)
    smoke.Position = UDim2.fromScale(0, 1)
    smoke.Size = UDim2.new(1, 0, 0, fit.foot + fit.height + 130)
    local rises = Instance.new("UIGradient")
    rises.Rotation = 90
    rises.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.3, 0.42),
        NumberSequenceKeypoint.new(1, 0.12),
    })
    rises.Parent = smoke
    smoke.Parent = parent

    local frame = Look.holder("Dialogue", parent)
    frame.AnchorPoint = Vector2.new(0.5, 1)
    frame.Position = UDim2.new(0.5, 0, 1, -fit.foot)
    frame.Size = UDim2.fromOffset(fit.width, fit.height)
    frame.ZIndex = 2

    local plateHeight = TalkLayout.PlateHeight * k
    local plate = Instance.new("ImageLabel")
    plate.Name = "Name"
    Look.paint(plate, "NamePlate", 0.7 * k)
    plate.Size = UDim2.fromOffset(120, plateHeight)
    plate.Parent = frame
    local name = Look.text(plate, speakerName, "Title", { size = 21 * k, fits = true })
    name.AnchorPoint = Vector2.new(0.5, 0.5)
    name.Position = UDim2.fromScale(0.5, 0.46)
    name:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        plate.Size = UDim2.fromOffset(name.AbsoluteSize.X / fit.scale + 44 * k, plateHeight)
    end)
    local rule = Look.rule(frame, 0)
    rule.Position = UDim2.fromOffset(0, plateHeight + 2)

    local top = plateHeight + TalkLayout.RuleHeight
    local line = Look.text(frame, "", "Body", { size = 21 * k, edged = true })
    line.Name = "Line"
    line.AutomaticSize = Enum.AutomaticSize.None
    line.Position = UDim2.fromOffset(4, top)
    line.Size = UDim2.new(1, -8, 0, fit.saidHeight)
    line.TextYAlignment = Enum.TextYAlignment.Top

    local hint = Look.text(frame, "", "Quiet", { size = 17 * k, edged = true })
    hint.Name = "Hint"
    hint.Position = UDim2.fromOffset(4, top + fit.saidHeight + 4)
    local kind: InputKind.Kind = InputKind.get()
    hint.Text = if kind == "Touch"
        then "Tap to go on"
        elseif kind == "Gamepad" then "Press A to go on"
        else "Click to go on"
    hint.Visible = false

    local options = Look.holder("Options", frame)
    options.Position = UDim2.fromOffset(0, top + fit.saidHeight)
    options.Size = UDim2.new(1, 0, 0, fit.askHeight)
    return { line = line, options = options, hint = hint, fit = fit }
end

-- One question under what they said. `place` is which one it is, from 1.
local function optionButton(panel: Panel, text: string, place: number, isAsked: boolean, pick: () -> ()): Option
    local fit = panel.fit
    local k = fit.letters
    local rows = math.floor(fit.askHeight / fit.rowHeight + 0.5)
    local column, row = (place - 1) // rows, (place - 1) % rows
    local button = Instance.new("ImageButton")
    button.Name = "Option"
    button.BackgroundTransparency = 1
    button.AutoButtonColor = false
    button.Position = UDim2.new(column / fit.columns, column * 12, 0, row * fit.rowHeight)
    button.Size = UDim2.new(1 / fit.columns, if fit.columns > 1 then -12 else 0, 0, fit.rowHeight)
    local glow = Look.glow(button)
    Look.hairline(button, Look.Ink, 0.72)
    local start = 30 * k
    local kind: InputKind.Kind = InputKind.get()
    if kind == "Keyboard" and place <= 10 then
        local number = Look.text(button, tostring(place % 10), "Body", { size = 18 * k, color = Look.Brass })
        number.AutomaticSize = Enum.AutomaticSize.None
        number.Position = UDim2.fromOffset(10, 0)
        number.Size = UDim2.new(0, start - 10, 1, 0)
        number.ZIndex = 2
    else
        local mark = Look.icon(button, if isAsked then "IconMarkOpen" else "IconMark", 13 * k)
        mark.AnchorPoint = Vector2.new(0, 0.5)
        mark.Position = UDim2.new(0, 8, 0.5, 0)
        mark.ZIndex = 2
    end
    local label = Look.text(button, text, "Body", {
        size = 19 * k,
        color = if isAsked then Look.Quiet else nil,
        edged = true,
    })
    label.AutomaticSize = Enum.AutomaticSize.None
    label.TextWrapped = false
    label.Position = UDim2.fromOffset(start, 0)
    label.Size = UDim2.new(1, -start, 1, 0)
    label.ZIndex = 2
    for _, begins in { button.MouseEnter, button.SelectionGained } :: { RBXScriptSignal } do
        begins:Connect(function()
            glow.Visible = true
        end)
    end
    for _, ends in { button.MouseLeave, button.SelectionLost } :: { RBXScriptSignal } do
        ends:Connect(function()
            glow.Visible = false
        end)
    end
    button.Activated:Connect(pick)
    button.Parent = panel.options
    return { button = button, pick = pick }
end

-- Types a line out; a tap during typing shows it all at once. Then waits for a tap.
local function sayLines(shot: Cinematic.Shot, panel: Panel, lines: { string })
    for _, text in lines do
        if shot.skipped then
            return
        end
        panel.hint.Visible = false
        local shownAll = false
        local tapped = false
        local connection = UserInputService.InputBegan:Connect(function(input: InputObject)
            local kind = input.UserInputType
            if
                kind == Enum.UserInputType.MouseButton1
                or kind == Enum.UserInputType.Touch
                or input.KeyCode == Enum.KeyCode.Space
                or input.KeyCode == Enum.KeyCode.Return
                or input.KeyCode == Enum.KeyCode.ButtonA
            then
                if shownAll then
                    tapped = true
                else
                    shownAll = true
                end
            end
        end)
        panel.line.Text = text
        panel.line.MaxVisibleGraphemes = 0
        local started = os.clock()
        while not shownAll and not shot.skipped do
            local count = math.floor((os.clock() - started) * TYPE_SPEED)
            if count >= #text then
                break
            end
            panel.line.MaxVisibleGraphemes = count
            task.wait()
        end
        shownAll = true
        panel.line.MaxVisibleGraphemes = -1
        panel.hint.Visible = true
        while not tapped and not shot.skipped do
            task.wait()
        end
        connection:Disconnect()
    end
    panel.hint.Visible = false
end

--[[
    Opens a conversation with a speaker and returns when it ends. With `waking`, their
    firstGreeting (if any) is said in place of the greeting.
]]
function DialogueController.talk(id: Dialogue.DialogueId, waking: boolean?)
    local part = speakersById[id]
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if talking or part == nil or root == nil or not root:IsA("BasePart") then
        return
    end
    local shot = Cinematic.begin()
    if shot == nil then
        return
    end
    talking = true
    shot:nameSkip("Leave")
    local speaker = Dialogue.get(id)
    local home = shot.camera.CFrame
    PlayerControls.setEnabled(false)
    local prompt = prompts[part]
    if prompt ~= nil then
        prompt.Enabled = false
    end

    local screen = Instance.new("ScreenGui")
    screen.Name = "DialoguePanel"
    screen.ResetOnSpawn = false
    screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screen.IgnoreGuiInset = true
    screen.DisplayOrder = 21
    screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    UiScale.attach(screen)
    local state = StateController.get()
    local tier = if state ~= nil then state.gauntletTier else 1
    local flags = if state ~= nil then state.flags else {}
    local topics = Dialogue.topicsFor(speaker, tier, flags)
    local panel = buildPanel(screen, speaker.name, #topics)

    shot:tween(framing(root, faceOf(part)), 0.9)
    shot:wait(0.5)

    local opening = if waking and speaker.firstGreeting ~= nil
        then speaker.firstGreeting
        else { Dialogue.greetingFor(speaker, tier, flags) }
    sayLines(shot, panel, opening)
    local memory = asked[id] or {}
    asked[id] = memory
    if state ~= nil and state.asked ~= nil then
        for topicId in Dialogue.askedOf(state.asked, id) do
            memory[topicId] = true
        end
    end

    while not shot.skipped do
        -- The questions, asked ones greyed, then Farewell.
        local chosen: Dialogue.Topic? = nil
        local leaving = false
        local list: { Option } = {}
        -- A new moment's questions come first, on their own (Dialogue.offered).
        local offered = Dialogue.offered(speaker, tier, flags, memory)
        for i, topic in offered do
            local option = optionButton(panel, topic.question, i, memory[topic.id] == true, function()
                chosen = topic
            end)
            table.insert(list, option)
        end
        local farewell = optionButton(panel, "Farewell.", #offered + 1, false, function()
            leaving = true
        end)
        table.insert(list, farewell)
        if InputKind.get() == "Gamepad" then
            GuiService.SelectedObject = list[1].button
        end
        local keys = UserInputService.InputBegan:Connect(function(input: InputObject)
            local option: Option? = list[KEYS[input.KeyCode] or 0]
            if option ~= nil and UserInputService:GetFocusedTextBox() == nil then
                option.pick()
            end
        end)
        while chosen == nil and not leaving and not shot.skipped do
            task.wait()
        end
        keys:Disconnect()
        GuiService.SelectedObject = nil
        for _, option in list do
            option.button:Destroy()
        end
        local topic = chosen
        if leaving or topic == nil then
            break
        end
        if memory[topic.id] ~= true then
            memory[topic.id] = true
            askedRemote:FireServer(id, topic.id)
        end
        if topic.shows == "WardensHead" then
            HeldHead.raise()
        end
        sayLines(shot, panel, topic.answer)
        HeldHead.lower()
    end

    screen:Destroy()
    if not shot.skipped then
        shot:tween(home, 0.7)
        shot:wait(0.7)
    end
    shot:finish()
    PlayerControls.setEnabled(true)
    if prompt ~= nil then
        prompt.Enabled = true
    end
    talking = false
end

local function available(id: Dialogue.DialogueId): boolean
    local needs = Dialogue.get(id).requiresAwakened
    if needs == nil then
        return true
    end
    local state = StateController.get()
    return state ~= nil and Restoration.isAwakened(state.restoration, needs :: any)
end

local function refresh()
    for part, prompt in prompts do
        local id = part:GetAttribute("DialogueId")
        if prompt ~= nil then
            prompt.Enabled = not talking and Dialogue.isDialogueId(id) and available(id :: any)
        end
    end
end

local function setUp(instance: Instance)
    if not instance:IsA("BasePart") or prompts[instance] ~= nil then
        return
    end
    local id = instance:GetAttribute("DialogueId")
    if not Dialogue.isDialogueId(id) then
        return
    end
    local dialogueId: Dialogue.DialogueId = id :: any
    speakersById[dialogueId] = instance
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "TalkPrompt"
    prompt.ActionText = "Talk"
    prompt.ObjectText = Dialogue.get(dialogueId).name
    prompt.HoldDuration = 0
    prompt.MaxActivationDistance = TALK_DISTANCE
    prompt.RequiresLineOfSight = false
    prompt.KeyboardKeyCode = Enum.KeyCode.T
    -- (X belongs to what they have for you: the Salvager's jobs.)
    prompt.GamepadKeyCode = Enum.KeyCode.DPadLeft
    prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
    prompt.Parent = instance
    prompt.Triggered:Connect(function()
        task.spawn(DialogueController.talk, dialogueId, false)
    end)
    prompts[instance] = prompt
    refresh()
end

function DialogueController.start(remotes: Folder)
    askedRemote = remotes:WaitForChild(Remotes.DialogueAsked) :: RemoteEvent
    for _, instance in CollectionService:GetTagged("DialogueNpc") do
        setUp(instance)
    end
    CollectionService:GetInstanceAddedSignal("DialogueNpc"):Connect(setUp)
    StateController.subscribe(function()
        refresh()
    end)
    return nil
end

return DialogueController
