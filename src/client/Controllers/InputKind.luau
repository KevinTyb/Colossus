--!strict

--[[
    What the player is playing with right now: a keyboard (and mouse), a gamepad or a touch
    screen. It follows them when they switch.
]]

local UserInputService = game:GetService("UserInputService")

export type Kind = "Keyboard" | "Gamepad" | "Touch"

local InputKind = {}

local listeners: { (Kind) -> () } = {}

local function kindOf(input: Enum.UserInputType): Kind?
    if input == Enum.UserInputType.Touch then
        return "Touch"
    elseif input == Enum.UserInputType.Keyboard then
        return "Keyboard"
    elseif string.sub(input.Name, 1, 5) == "Mouse" then
        -- A touch can also move the mouse, so the mouse only counts where there is one.
        return if UserInputService.MouseEnabled then "Keyboard" else nil
    elseif string.sub(input.Name, 1, 7) == "Gamepad" then
        return "Gamepad"
    end
    return nil
end

local function first(): Kind
    if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
        return "Touch"
    elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
        return "Gamepad"
    end
    return "Keyboard"
end

local current: Kind = first()

function InputKind.get(): Kind
    return current
end

function InputKind.onChanged(callback: (Kind) -> ())
    table.insert(listeners, callback)
end

function InputKind.start()
    UserInputService.LastInputTypeChanged:Connect(function(input: Enum.UserInputType)
        local kind: Kind? = kindOf(input)
        if kind ~= nil and kind ~= current then
            current = kind
            for _, callback in listeners do
                task.spawn(callback, kind)
            end
        end
    end)
end

return InputKind
