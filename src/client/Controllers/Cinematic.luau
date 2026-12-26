--!strict

--[[
    Shared helpers for short personal cinematics: the first-sight camera hint and
    awakenings. Takes the camera, adds letterbox bars and a Skip button, and gives it
    back afterwards. Only one cinematic plays at a time.

    Usage:
        local shot = Cinematic.begin()
        if shot == nil then return end -- another one is playing
        shot:tween(cframe, 2)
        if shot:wait(3) then ... end   -- false once the player skips
        shot:finish()
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local InputKind = require(script.Parent.InputKind)
local Look = require(script.Parent.Look)
local PlaceLabels = require(script.Parent.PlaceLabels)
local Screens = require(script.Parent.Screens)
local UiScale = require(script.Parent.UiScale)

local BAR_SCALE = 0.11

export type Shot = {
    camera: Camera,
    skipped: boolean,
    tween: (self: Shot, target: CFrame, seconds: number, style: Enum.EasingStyle?) -> (),
    follow: (self: Shot, update: (elapsed: number) -> CFrame) -> (),
    wait: (self: Shot, seconds: number) -> boolean,
    caption: (self: Shot, text: string?) -> (),
    -- Puts other words on the Skip button.
    nameSkip: (self: Shot, words: string) -> (),
    gui: ScreenGui,
    finish: (self: Shot) -> (),
}

local Cinematic = {}

local playing = false

local function bar(parent: Instance, top: boolean): Frame
    local frame = Instance.new("Frame")
    frame.BackgroundColor3 = Color3.new(0, 0, 0)
    frame.BorderSizePixel = 0
    frame.AnchorPoint = Vector2.new(0, if top then 1 else 0)
    frame.Position = UDim2.fromScale(0, if top then 0 else 1)
    frame.Size = UDim2.fromScale(1, BAR_SCALE)
    frame.Parent = parent
    TweenService:Create(frame, TweenInfo.new(0.4), {
        Position = UDim2.fromScale(0, if top then BAR_SCALE else 1 - BAR_SCALE),
    }):Play()
    return frame
end

function Cinematic.isPlaying(): boolean
    return playing
end

-- Starts a cinematic, or returns nil if one is already playing or there is no camera.
-- With skipOnAnyInput, any key, click or touch skips (used for the short camera hint).
function Cinematic.begin(skipOnAnyInput: boolean?): Shot?
    local camera = workspace.CurrentCamera
    if playing or camera == nil then
        return nil
    end
    playing = true
    PlaceLabels.setHidden(true)
    Screens.cover("Cinematic", true)

    local gui = Instance.new("ScreenGui")
    gui.Name = "Cinematic"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 20
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    bar(gui, true)
    bar(gui, false)

    local scale = UiScale.now()
    local captionLabel = Look.text(gui, "", "Name", {
        size = 26 * scale,
        align = Enum.TextXAlignment.Center,
    })
    captionLabel.Name = "Caption"
    captionLabel.AutomaticSize = Enum.AutomaticSize.None
    captionLabel.AnchorPoint = Vector2.new(0.5, 0.5)
    captionLabel.Position = UDim2.fromScale(0.5, 1 - BAR_SCALE / 2)
    captionLabel.Size = UDim2.fromScale(0.8, BAR_SCALE)
    captionLabel.TextTransparency = 1

    local isTouch = InputKind.get() == "Touch"
    local skip = Look.key("Skip", "Skip", "Stone", (if isTouch then 26 else 18) * scale, 0.8 * scale)
    skip.AnchorPoint = Vector2.new(1, 0.5)
    skip.Position = UDim2.new(1, -20, BAR_SCALE / 2, 0)
    skip.Size = UDim2.fromOffset((if isTouch then 130 else 92) * scale, (if isTouch then 60 else 40) * scale)
    skip.Selectable = false
    skip.Parent = gui

    local previousType = camera.CameraType
    camera.CameraType = Enum.CameraType.Scriptable

    -- The player stays put while it plays: their character is held in place on this
    -- screen (they own its physics, so it simply stops), and let go at the end.
    local heldCharacter = Players.LocalPlayer.Character
    local heldRoot = if heldCharacter ~= nil then heldCharacter:FindFirstChild("HumanoidRootPart") else nil
    local wasAnchored = false
    if heldRoot ~= nil and heldRoot:IsA("BasePart") then
        wasAnchored = heldRoot.Anchored
        heldRoot.AssemblyLinearVelocity = Vector3.zero
        heldRoot.Anchored = true
    end

    local connections: { RBXScriptConnection } = {}
    local current: Tween? = nil
    local follower: RBXScriptConnection? = nil

    local shot = {} :: Shot
    shot.camera = camera
    shot.skipped = false
    shot.gui = gui

    local function stopMotion()
        if current ~= nil then
            current:Cancel()
            current = nil
        end
        if follower ~= nil then
            follower:Disconnect()
            follower = nil
        end
    end

    local function onSkip()
        shot.skipped = true
        stopMotion()
    end
    table.insert(connections, skip.Activated:Connect(onSkip))
    table.insert(
        connections,
        UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
            if input.KeyCode == Enum.KeyCode.ButtonB then
                onSkip()
            elseif skipOnAnyInput and not processed then
                local kind = input.UserInputType
                if
                    kind == Enum.UserInputType.Keyboard
                    or kind == Enum.UserInputType.MouseButton1
                    or kind == Enum.UserInputType.Touch
                    or kind == Enum.UserInputType.Gamepad1
                then
                    onSkip()
                end
            end
        end)
    )

    function shot.tween(self: Shot, target: CFrame, seconds: number, style: Enum.EasingStyle?)
        if self.skipped then
            return
        end
        stopMotion()
        local tween = TweenService:Create(
            camera,
            TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
            { CFrame = target }
        )
        current = tween
        tween:Play()
    end

    -- Drives the camera every frame from a function of elapsed time, until the next tween or follow.
    function shot.follow(self: Shot, update: (elapsed: number) -> CFrame)
        if self.skipped then
            return
        end
        stopMotion()
        local started = os.clock()
        follower = RunService.RenderStepped:Connect(function()
            camera.CFrame = update(os.clock() - started)
        end)
    end

    -- Waits, returning false straight away once the player skips.
    function shot.wait(self: Shot, seconds: number): boolean
        local deadline = os.clock() + seconds
        while os.clock() < deadline do
            if self.skipped then
                return false
            end
            task.wait(0.05)
        end
        return not self.skipped
    end

    function shot.caption(_self: Shot, text: string?)
        if text == nil or text == "" then
            TweenService:Create(captionLabel, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
        else
            captionLabel.Text = text
            captionLabel.TextTransparency = 1
            TweenService:Create(captionLabel, TweenInfo.new(0.5), { TextTransparency = 0 }):Play()
        end
    end

    function shot.nameSkip(_self: Shot, words: string)
        local label = skip:FindFirstChild("Label")
        if label ~= nil and label:IsA("TextLabel") then
            label.Text = words
        end
        skip.Size += UDim2.fromOffset(math.max(#words - 5, 0) * 9 * scale, 0)
    end

    function shot.finish(_self: Shot)
        stopMotion()
        for _, connection in connections do
            connection:Disconnect()
        end
        camera.CameraType = if previousType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else previousType
        local character = Players.LocalPlayer.Character
        local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
        if humanoid ~= nil then
            camera.CameraSubject = humanoid
        end
        if heldRoot ~= nil and heldRoot:IsA("BasePart") and heldRoot.Parent ~= nil then
            heldRoot.Anchored = wasAnchored
        end
        gui:Destroy()
        PlaceLabels.setHidden(false)
        playing = false
        Screens.cover("Cinematic", false)
    end

    return shot
end

return Cinematic
