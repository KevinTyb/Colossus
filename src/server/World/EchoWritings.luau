--!strict

--[[
    Where the old writing lies that only Echo can read (Shared/Config/Writings): an unseen mark
    on the ground for each piece, tagged "EchoWriting", with a "WritingId" attribute. The
    writing itself is drawn by each player's own client, and only for whoever has Echo (client
    WritingController), which also moves it a little if something stands on the spot.

    A mark's -Z is the top of the writing: whoever reads it looks that way.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Writings = require(ReplicatedStorage.Shared.Config.Writings)

local Build = require(script.Parent.Build)
local Palette = require(script.Parent.Palette)

local EchoWritings = {}

-- `ground` is the middle of the writing, on the ground. `scale` for where there is little room
-- (WritingController has the usual one).
function EchoWritings.place(id: Writings.WritingId, ground: CFrame, parent: Instance, scale: number?)
    local mark = Build.part(`VV_EchoWriting_{id}`, Vector3.one, ground, Palette.TealPale, parent, {
        canCollide = false,
        castShadow = false,
        transparency = 1,
    })
    mark.CanQuery = false
    mark.CanTouch = false
    mark:SetAttribute("WritingId", id)
    if scale ~= nil then
        mark:SetAttribute("Scale", scale)
    end
    CollectionService:AddTag(mark, "EchoWriting")
end

return EchoWritings
