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
local Look = require(script.Parent.Look)
local PlayerControls = require(script.Parent.PlayerControls)
local SanctuaryCrystal = require(script.Parent.SanctuaryCrystal)
local UiScale = require(script.Parent.UiScale)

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

-- `glow`: a light in the note's colour, over the stone while it sounds.
type Key = { button: ImageButton, strokes: { Frame }, color: Color3, glow: Frame }
type Panel = {
    gui: ScreenGui,
    keys: { Key },
    status: TextLabel,
    again: ImageButton,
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
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    UiScale.attach(gui)

    local count = #SanctuarySongs.blades
    local wide = count * BUTTON + (count - 1) * BUTTON_GAP
    local frame = Look.holder("Song", gui)
    frame.AnchorPoint = Vector2.new(0.5, 1)
    frame.Position = UDim2.new(0.5, 0, 0.89, -10)
    frame.Size = UDim2.fromOffset(wide, BUTTON + 70)
    Look.smoke(frame, "Smoke", 44, 26)

    local status = Look.text(frame, "", "Title", { size = 26, color = Look.Ink, edged = true })
    status.Name = "Status"
    status.AutomaticSize = Enum.AutomaticSize.None
    status.TextWrapped = false
    status.Size = UDim2.new(1, -160, 0, 34)

    local again = Look.key("Again", "Hear it again", "Stone", 18, 0.8)
    again.AnchorPoint = Vector2.new(1, 0)
    again.Position = UDim2.fromOffset(wide, -4)
    again.Size = UDim2.fromOffset(150, 42)
    again.Parent = frame
    again.Activated:Connect(onAgain)

    -- How many notes of the song you have right.
    local dots = Look.holder("Notes", frame)
    dots.Position = UDim2.fromOffset(0, 40)
    dots.Size = UDim2.new(1, -160, 0, 18)
    Look.list(dots, 6, true)

    local keys: { Key } = {}
    for i, blade in SanctuarySongs.blades do
        local color = Color3.fromHex(blade.color)
        local button = Look.key(`Blade{i}`, "", "Stone", 16)
        button.Position = UDim2.fromOffset((i - 1) * (BUTTON + BUTTON_GAP), 70)
        button.Size = UDim2.fromOffset(BUTTON, BUTTON)
        button.Parent = frame
        local glow = Instance.new("Frame")
        glow.Name = "Glow"
        glow.BorderSizePixel = 0
        glow.BackgroundColor3 = color
        glow.BackgroundTransparency = 1
        glow.Position = UDim2.fromOffset(9, 8)
        glow.Size = UDim2.new(1, -18, 1, -18)
        glow.Parent = button
        local signs = Look.holder("Sign", button)
        signs.Size = UDim2.fromScale(1, 1)
        signs.ZIndex = 2
        local strokes = drawSign(signs, blade.sign, 44, color)
        local number = Look.text(button, tostring(i), "Quiet", { size = 16, align = Enum.TextXAlignment.Center })
        number.AnchorPoint = Vector2.new(0, 1)
        number.Position = UDim2.new(0, 0, 1, -8)
        number.ZIndex = 2
        number.Visible = UserInputService.KeyboardEnabled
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
        local key: Key = { button = button, strokes = strokes, color = color, glow = glow }
        table.insert(keys, key)
    end
    return { gui = gui, keys = keys, status = status, again = again, dots = dots }
end

local function showNotes(panel: Panel, right: number, all: number)
    for _, child in panel.dots:GetChildren() do
        if child:IsA("ImageLabel") then
            child:Destroy()
        end
    end
    for i = 1, all do
        Look.icon(panel.dots, if i <= right then "IconMark" else "IconMarkOpen", 18, i)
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
    shot:nameSkip("Step away")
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
        key.glow.BackgroundTransparency = 0.25
        for _, stroke in key.strokes do
            stroke.BackgroundColor3 = Look.Smoke
        end
        task.delay(0.3, function()
            key.glow.BackgroundTransparency = 1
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
