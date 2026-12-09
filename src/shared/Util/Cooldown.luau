--!strict

local Cooldown = {}

function Cooldown.isReady(lastAction: number?, currentTime: number, duration: number): boolean
    if lastAction == nil then
        return true
    end

    return currentTime - lastAction >= duration
end

return table.freeze(Cooldown)
