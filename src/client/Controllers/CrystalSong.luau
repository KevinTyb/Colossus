--!strict

--[[
    Playing a song back on the crystal (M4, docs 18-Echo.md). The camera stands in front of it,
    with the wall behind; the crystal plays its song, a blade at a time, and then it is your
    turn. Play a blade by clicking or tapping it, with the five buttons under it (they carry the
    blades' signs and colours), with keys 1 to 5, or on a gamepad.

    A wrong note costs nothing: the crystal dims and plays the song again. When a song is right
    the camera turns to the wall, to see what it did; and after the last, to the doorway.
    Once every song has been played the crystal can be played freely.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SanctuarySongs = require(Shared:WaitForChild("Config"):WaitForChild("SanctuarySongs"))

local Cinematic = require(script.Parent.Cinematic)
local PlayerControls = require(script.Parent.PlayerControls)
local SanctuaryCrystal = require(script.Parent.SanctuaryCrystal)
local UiScale = require(script.Parent.UiScale)

local INK = Color3.fromHex("#2A2430")
local PARCHMENT = Color3.fromHex("#F9F1E2")
local GOLD = Color3.fromHex("#E3B75E")
local KEYS = {
    Enum.KeyCode.One,
    Enum.KeyCode.Two,
    Enum.KeyCode.Three,
    Enum.KeyCode.Four,
    Enum.KeyCode.Five,
}
local BUTTON, BUTTON_GAP = 92, 10
local FIELD_OF_VIEW = 70
-- A breath before the crystal plays, and before it plays again after a wrong note.
local BREATH, BREATH_WRONG = 0.7, 1.5

local CrystalSong = {}

-- What it needs to know of the place (SanctuaryController).
export type Place = {
    crystal: SanctuaryCrystal.Crystal,
    -- The crystal's place on the floor.
    floor: CFrame,
    -- Which song is next, or nil once all have been played.
    next: () -> number?,
    -- Tells the server that a song has been played; true once it says so too.
    send: (index: number, notes: { number }) -> boolean,
    -- Whether the wall has finished moving.
    settled: () -> boolean,
}

-- `struck`: the colour of its sign while it sounds.
type Key = { button: TextButton, strokes: { Frame }, color: Color3, struck: Color3 }
type Panel = {
    gui: ScreenGui,
    keys: { Key },
    status: TextLabel,
    again: TextButton,
    dots: Frame,
}

local function rounded(parent: Instance, radius: number)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = parent
end

-- A sign, drawn as thin bars in a square.
local function drawSign(parent: Instance, sign: { SanctuarySongs.Stroke }, size: number, color: Color3): { Frame }
    local made: { Frame } = {}
    for _, stroke in sign do
        local x1, y1, x2, y2 = stroke[1], -stroke[2], stroke[3], -stroke[4]
        local dx, dy = (x2 - x1) * size / 2, (y2 - y1) * size / 2
        local bar = Instance.new("Frame")
        bar.AnchorPoint = Vector2.new(0.5, 0.5)
        bar.BorderSizePixel = 0
        bar.BackgroundColor3 = color
        bar.Position = UDim2.new(0.5, (x1 + x2) * size / 4, 0.42, (y1 + y2) * size / 4)
        bar.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 4, 5)
        bar.Rotation = math.deg(math.atan2(dy, dx))
        bar.Parent = parent
        rounded(bar, 2)
        table.insert(made, bar)
    end
    return made
end

local function build(onNote: (number) -> (), onAgain: () -> ()): Panel
    local gui = Instance.new("ScreenGui")
    gui.Name = "CrystalSong"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 21
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    UiScale.attach(gui)

    local count = #SanctuarySongs.blades
    local wide = count * BUTTON + (count - 1) * BUTTON_GAP
    local frame = Instance.new("Frame")
    frame.AnchorPoint = Vector2.new(0.5, 1)
    frame.Position = UDim2.new(0.5, 0, 0.89, -10)
    frame.Size = UDim2.fromOffset(wide, BUTTON + 66)
    frame.BackgroundTransparency = 1
    frame.Parent = gui

    local status = Instance.new("TextLabel")
    status.Name = "Status"
    status.BackgroundTransparency = 1
    status.Size = UDim2.new(1, -150, 0, 32)
    status.Font = Enum.Font.FredokaOne
    status.TextSize = 24
    status.TextColor3 = PARCHMENT
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.Text = ""
    local stroke = Instance.new("UIStroke")
    stroke.Color = INK
    stroke.Thickness = 2
    stroke.Transparency = 0.25
    stroke.Parent = status
    status.Parent = frame

    local again = Instance.new("TextButton")
    again.Name = "Again"
    again.AnchorPoint = Vector2.new(1, 0)
    again.Position = UDim2.fromScale(1, 0)
    again.Size = UDim2.fromOffset(140, 32)
    again.BackgroundColor3 = PARCHMENT
    again.TextColor3 = INK
    again.Font = Enum.Font.GothamBold
    again.TextSize = 16
    again.Text = "Hear it again"
    again.Parent = frame
    rounded(again, 8)
    again.Activated:Connect(onAgain)

    -- How many notes of the song you have right.
    local dots = Instance.new("Frame")
    dots.Name = "Notes"
    dots.BackgroundTransparency = 1
    dots.Position = UDim2.fromOffset(2, 40)
    dots.Size = UDim2.new(1, 0, 0, 14)
    dots.Parent = frame
    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = dots

    local keys: { Key } = {}
    for i, blade in SanctuarySongs.blades do
        local color = Color3.fromHex(blade.color)
        local button = Instance.new("TextButton")
        button.Name = `Blade{i}`
        button.Position = UDim2.fromOffset((i - 1) * (BUTTON + BUTTON_GAP), 62)
        button.Size = UDim2.fromOffset(BUTTON, BUTTON)
        button.BackgroundColor3 = INK
        button.BackgroundTransparency = 0.15
        button.AutoButtonColor = false
        button.Text = ""
        button.Parent = frame
        rounded(button, 12)
        local edge = Instance.new("UIStroke")
        edge.Color = color
        edge.Thickness = 2.5
        edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        edge.Parent = button
        local strokes = drawSign(button, blade.sign, 44, color)
        local number = Instance.new("TextLabel")
        number.BackgroundTransparency = 1
        number.AnchorPoint = Vector2.new(0.5, 1)
        number.Position = UDim2.new(0.5, 0, 1, -4)
        number.Size = UDim2.fromOffset(BUTTON, 18)
        number.Font = Enum.Font.GothamBold
        number.TextSize = 14
        number.TextColor3 = PARCHMENT
        number.TextTransparency = 0.25
        number.Text = tostring(i)
        number.Visible = UserInputService.KeyboardEnabled
        number.Parent = button
        -- On the press, not the release: a note has to come when you play it.
        button.InputBegan:Connect(function(input: InputObject)
            local kind = input.UserInputType
            if
                kind == Enum.UserInputType.MouseButton1
                or kind == Enum.UserInputType.Touch
                or input.KeyCode == Enum.KeyCode.ButtonA
            then
                onNote(i)
            end
        end)
        local pale = math.min(color.R, color.G, color.B) > 0.7
        local key: Key = { button = button, strokes = strokes, color = color, struck = if pale then INK else PARCHMENT }
        table.insert(keys, key)
    end
    return { gui = gui, keys = keys, status = status, again = again, dots = dots }
end

local function showNotes(panel: Panel, right: number, all: number)
    for _, child in panel.dots:GetChildren() do
        if child:IsA("Frame") then
            child:Destroy()
        end
    end
    for i = 1, all do
        local dot = Instance.new("Frame")
        dot.LayoutOrder = i
        dot.Size = UDim2.fromOffset(26, 8)
        dot.BorderSizePixel = 0
        dot.BackgroundColor3 = if i <= right then GOLD else INK
        dot.BackgroundTransparency = if i <= right then 0 else 0.45
        dot.Parent = panel.dots
        rounded(dot, 3)
    end
end

local function hideCharacters(hidden: boolean)
    for _, player in Players:GetPlayers() do
        local character = player.Character
        if character ~= nil then
            for _, part in character:GetDescendants() do
                if part:IsA("BasePart") then
                    part.LocalTransparencyModifier = if hidden then 1 else 0
                end
            end
        end
    end
end

-- Opens it, and returns when the player steps away or the doorway has opened.
function CrystalSong.play(place: Place)
    local shot = Cinematic.begin()
    if shot == nil then
        return
    end
    PlayerControls.setEnabled(false)
    hideCharacters(true)
    local leave = shot.gui:FindFirstChild("Skip")
    if leave ~= nil and leave:IsA("TextButton") then
        leave.Text = "Step away"
        leave.Size = UDim2.fromOffset(120, 34)
    end
    local crystal, floor = place.crystal, place.floor
    local function from(eye: Vector3, at: Vector3): CFrame
        return CFrame.lookAt(floor * eye, floor * at)
    end
    local front = from(Vector3.new(0, 9, 22), Vector3.new(0, 4.6, 0))
    local toWall = from(Vector3.new(25, 13, -4), Vector3.new(-1, 12, -40))
    -- (For the last song, where you can see through the doorway: round the crystal, not through.)
    local toOpening = from(Vector3.new(17, 9, -9), Vector3.new(0, 9.5, -41))
    local toDoor = from(Vector3.new(2.4, 6.6, -44), Vector3.new(0, 5.2, -53))
    local before = shot.camera.FieldOfView
    shot.camera.FieldOfView = FIELD_OF_VIEW

    -- The notes the player has just played, waiting to be heard; and whether they want the
    -- song again.
    local queue: { number } = {}
    local listening, again = false, false
    local panel: Panel = build(function(note: number)
        if listening then
            table.insert(queue, note)
        end
    end, function()
        again = true
    end)
    local connections: { RBXScriptConnection } = {}
    table.insert(
        connections,
        UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
            if not listening or UserInputService:GetFocusedTextBox() ~= nil then
                return
            end
            local key = table.find(KEYS, input.KeyCode)
            if key ~= nil then
                table.insert(queue, key)
                return
            end
            local kind = input.UserInputType
            if not processed and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
                local inset = GuiService:GetGuiInset()
                local note = SanctuaryCrystal.under(crystal, shot.camera, input.Position.X, input.Position.Y + inset.Y)
                if note ~= nil then
                    table.insert(queue, note)
                end
            end
        end)
    )
    if UserInputService.GamepadEnabled and not UserInputService.MouseEnabled then
        GuiService.SelectedObject = panel.keys[3].button
    end

    local function sound(note: number)
        SanctuaryCrystal.strike(crystal, note)
        local key = panel.keys[note]
        key.button.BackgroundColor3 = key.color
        for _, stroke in key.strokes do
            stroke.BackgroundColor3 = key.struck
        end
        task.delay(0.3, function()
            key.button.BackgroundColor3 = INK
            for _, stroke in key.strokes do
                stroke.BackgroundColor3 = key.color
            end
        end)
    end
    local function say(text: string)
        panel.status.Text = text
    end

    -- The crystal plays it. False once the player has stepped away.
    local function hear(song: SanctuarySongs.Song): boolean
        listening, again = false, false
        table.clear(queue)
        panel.again.Visible = false
        showNotes(panel, 0, #song.notes)
        say("Listen...")
        if not shot:wait(BREATH) then
            return false
        end
        -- (Against one clock, so that it keeps its time.)
        local began = os.clock()
        for i, note in song.notes do
            sound(note)
            while os.clock() < began + i * song.beat do
                if shot.skipped then
                    return false
                end
                task.wait()
            end
        end
        return shot:wait(0.2)
    end

    -- The player's turn: true once they have the whole of it, false for a wrong note, nil if
    -- they stepped away or want it again.
    local function answer(index: number, song: SanctuarySongs.Song): boolean?
        listening = true
        panel.again.Visible = true
        say("Your turn. Play it back.")
        local right = 0
        while not shot.skipped and not again do
            local note = table.remove(queue, 1)
            if note == nil then
                task.wait()
                continue
            end
            local result = SanctuarySongs.answer(index, right, note)
            if result == "Wrong" then
                SanctuaryCrystal.choke(crystal, note)
                return false
            end
            sound(note)
            right += 1
            showNotes(panel, right, #song.notes)
            if result == "Done" then
                return true
            end
        end
        return nil
    end

    -- What the song did to the wall. False once the player has stepped away.
    local function watchWall(last: boolean): boolean
        panel.gui.Enabled = false
        shot:tween(if last then toOpening else toWall, 1.4)
        if not shot:wait(1.6) then
            return false
        end
        -- (The feathers take a moment to begin.)
        while not place.settled() do
            if not shot:wait(0.1) then
                return false
            end
        end
        if last then
            shot:tween(toDoor, 4)
            shot:wait(7)
            return false
        end
        if not shot:wait(0.5) then
            return false
        end
        shot:tween(front, 1.2)
        panel.gui.Enabled = true
        return shot:wait(1.2)
    end

    shot:tween(front, 1.1)
    shot:wait(0.8)
    while not shot.skipped do
        local index = place.next()
        if index == nil then
            -- It has no more to ask: play what you like.
            listening = true
            panel.again.Visible = false
            say("Play whatever you like.")
            local note = table.remove(queue, 1)
            if note ~= nil then
                sound(note)
            end
            task.wait()
            continue
        end
        local song = SanctuarySongs.songs[index]
        if not hear(song) then
            break
        end
        local right = answer(index, song)
        listening = false
        if right == true then
            panel.again.Visible = false
            say("It remembers.")
            shot:wait(0.7)
            if place.send(index, song.notes) and not watchWall(index == #SanctuarySongs.songs) then
                break
            end
        elseif right == false then
            say("Not quite. Listen once more.")
            shot:wait(BREATH_WRONG)
        end
    end

    for _, connection in connections do
        connection:Disconnect()
    end
    panel.gui:Destroy()
    hideCharacters(false)
    shot.camera.FieldOfView = before
    shot:finish()
    PlayerControls.setEnabled(true)
end

return CrystalSong
