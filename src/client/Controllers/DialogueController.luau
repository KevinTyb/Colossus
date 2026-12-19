--!strict

--[[
    Talking to the valley's people (Config/Dialogue). Anything tagged "DialogueNpc" with
    a DialogueId attribute gets a Talk prompt. Talking turns the camera over your
    shoulder onto them, shows their greeting, and lists the questions you can ask, with
    Farewell last. Asked questions grey out but can be asked again. Each question asked
    is saved (Remotes.DialogueAsked), so a moment's reaction leads the list only once.

    The speaker's face is the part an ObjectValue child named "Face" points at, else the
    top of the tagged part.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dialogue = require(Shared:WaitForChild("Config"):WaitForChild("Dialogue"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Restoration = require(Shared:WaitForChild("Restoration"):WaitForChild("Restoration"))

local Cinematic = require(script.Parent.Cinematic)
local StateController = require(script.Parent.StateController)
local UiScale = require(script.Parent.UiScale)

local INK = Color3.fromHex("#1E1A16")
local PARCHMENT = Color3.fromHex("#F4EBD8")
local BRASS = Color3.fromHex("#D9A441")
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

local function setControlsEnabled(enabled: boolean)
    local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
    local module = if scripts ~= nil then scripts:FindFirstChild("PlayerModule") else nil
    if module == nil or not module:IsA("ModuleScript") then
        return
    end
    local ok, playerModule = pcall(require :: any, module)
    if ok and playerModule ~= nil then
        local controls = playerModule:GetControls()
        if enabled then
            controls:Enable()
        else
            controls:Disable()
        end
    end
end

type Panel = {
    frame: Frame,
    line: TextLabel,
    options: Frame,
    hint: TextLabel,
}

local function buildPanel(parent: ScreenGui, speakerName: string, optionCount: number): Panel
    -- Tall enough for every question plus Farewell.
    local optionsHeight = math.max(124, (optionCount + 1) * 31)
    local height = 118 + optionsHeight + 8
    local frame = Instance.new("Frame")
    frame.Name = "Dialogue"
    frame.AnchorPoint = Vector2.new(0.5, 1)
    frame.Position = UDim2.new(0.5, 0, 0.89, -8)
    frame.Size = UDim2.fromOffset(640, height)
    frame.BackgroundColor3 = INK
    frame.BackgroundTransparency = 0.12
    frame.Parent = parent
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 14)
    corner.Parent = frame
    local stroke = Instance.new("UIStroke")
    stroke.Color = BRASS
    stroke.Thickness = 1.5
    stroke.Parent = frame
    local size = Instance.new("UISizeConstraint")
    size.MaxSize = Vector2.new(640, height)
    size.Parent = frame

    local name = Instance.new("TextLabel")
    name.BackgroundTransparency = 1
    name.Position = UDim2.fromOffset(20, 10)
    name.Size = UDim2.new(1, -40, 0, 24)
    name.Font = Enum.Font.FredokaOne
    name.TextSize = 22
    name.TextColor3 = BRASS
    name.TextXAlignment = Enum.TextXAlignment.Left
    name.Text = speakerName
    name.Parent = frame

    local line = Instance.new("TextLabel")
    line.Name = "Line"
    line.BackgroundTransparency = 1
    line.Position = UDim2.fromOffset(20, 38)
    line.Size = UDim2.new(1, -40, 0, 78)
    line.Font = Enum.Font.Gotham
    line.TextSize = 18
    line.TextWrapped = true
    line.TextColor3 = PARCHMENT
    line.TextXAlignment = Enum.TextXAlignment.Left
    line.TextYAlignment = Enum.TextYAlignment.Top
    line.Text = ""
    line.Parent = frame

    local hint = Instance.new("TextLabel")
    hint.Name = "Hint"
    hint.BackgroundTransparency = 1
    hint.AnchorPoint = Vector2.new(1, 1)
    hint.Position = UDim2.new(1, -18, 1, -10)
    hint.Size = UDim2.fromOffset(200, 18)
    hint.Font = Enum.Font.GothamMedium
    hint.TextSize = 14
    hint.TextColor3 = PARCHMENT
    hint.TextTransparency = 0.4
    hint.TextXAlignment = Enum.TextXAlignment.Right
    hint.Text = if UserInputService.TouchEnabled then "Tap to continue" else "Click to continue"
    hint.Visible = false
    hint.Parent = frame

    local options = Instance.new("Frame")
    options.Name = "Options"
    options.BackgroundTransparency = 1
    options.Position = UDim2.fromOffset(20, 118)
    options.Size = UDim2.new(1, -40, 0, optionsHeight)
    options.Parent = frame
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 5)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = options

    return { frame = frame, line = line, options = options, hint = hint }
end

local function optionButton(parent: Frame, text: string, order: number, greyed: boolean): TextButton
    local button = Instance.new("TextButton")
    button.LayoutOrder = order
    button.Size = UDim2.new(1, 0, 0, 26)
    button.BackgroundColor3 = PARCHMENT
    button.BackgroundTransparency = 0.88
    button.AutoButtonColor = true
    button.Font = Enum.Font.GothamMedium
    button.TextSize = 17
    button.TextColor3 = if greyed then Color3.fromHex("#9A9286") else PARCHMENT
    button.TextXAlignment = Enum.TextXAlignment.Left
    button.Text = `  {text}`
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = button
    button.Parent = parent
    return button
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
    local speaker = Dialogue.get(id)
    local home = shot.camera.CFrame
    setControlsEnabled(false)
    local prompt = prompts[part]
    if prompt ~= nil then
        prompt.Enabled = false
    end

    local screen = Instance.new("ScreenGui")
    screen.Name = "DialoguePanel"
    screen.ResetOnSpawn = false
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
        local buttons: { TextButton } = {}
        -- A new moment's questions come first, on their own (Dialogue.offered).
        local offered = Dialogue.offered(speaker, tier, flags, memory)
        for i, topic in offered do
            local button = optionButton(panel.options, topic.question, i, memory[topic.id] == true)
            button.Activated:Connect(function()
                chosen = topic
            end)
            table.insert(buttons, button)
        end
        local farewell = optionButton(panel.options, "Farewell.", #offered + 1, false)
        farewell.Activated:Connect(function()
            leaving = true
        end)
        table.insert(buttons, farewell)
        while chosen == nil and not leaving and not shot.skipped do
            task.wait()
        end
        for _, button in buttons do
            button:Destroy()
        end
        local topic = chosen
        if leaving or topic == nil then
            break
        end
        if memory[topic.id] ~= true then
            memory[topic.id] = true
            askedRemote:FireServer(id, topic.id)
        end
        sayLines(shot, panel, topic.answer)
    end

    screen:Destroy()
    if not shot.skipped then
        shot:tween(home, 0.7)
        shot:wait(0.7)
    end
    shot:finish()
    setControlsEnabled(true)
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
