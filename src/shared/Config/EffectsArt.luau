--!strict

--[[
    Art for the combat effects (the Sentinel's slam, the Scavenger's dash).

    Meshes come from the FX kit, imported from Blender into ReplicatedStorage.Art.FXKit
    (the clients draw the effects, so the kit can't live in ServerStorage):
    VV_FX_SlamRing (a ring of stone shards, 1 stud radius, scaled out to the slam's
    reach) and VV_FX_Rock_1..3 (chunks thrown up by the slam).

    The two textures are uploaded images. Paste each one's id here as
    "rbxassetid://123"; while one is empty, that part of the effect is left out (the
    crack) or uses Roblox's default particle (the dust).
]]

local EffectsArt = {}

EffectsArt.KitName = "FXKit"
EffectsArt.SlamRing = "VV_FX_SlamRing"
EffectsArt.RockPrefix = "VV_FX_Rock_"

-- SlamCrack.png: cracks spreading from where a slam lands.
EffectsArt.SlamCrackTexture = "rbxassetid://71983950470142"
-- DustPuff.png: a soft dust cloud, white so the code can tint it.
EffectsArt.DustPuffTexture = "rbxassetid://140529567584023"

-- RainStreak.png: one thin falling raindrop streak, white so the code can tint it.
-- Empty: rain uses Roblox's default particle, squashed thin.
EffectsArt.RainStreakTexture = "rbxassetid://113186854648389"

-- NightSky_A.png and NightSky_B.png: the two halves of the night sky's purple and
-- pink star cloud (1024 x 512 each, A first), laid across the sky at night.
-- Empty: no star cloud, only the stars and the northern lights.
EffectsArt.NightSkyTextureA = "rbxassetid://115415330575231"
EffectsArt.NightSkyTextureB = "rbxassetid://91059340825586"

-- True for an empty id (not uploaded yet) or a proper asset id.
function EffectsArt.isValidTexture(id: string): boolean
    return id == "" or string.match(id, "^rbxassetid://%d+$") ~= nil
end

return EffectsArt
