--!strict

--[[
    The Warden's field on this screen (M4, docs 15-Warden.md): its own night instead of
    the valley's sky, and what happens in it. The weather itself (fog, clouds, ash) and
    the bolts are drawn by WardenSky, and the tornado round the field by WardenWind.

    Phase 1 is close to black, with only faint sheet lightning in the clouds as his
    health falls. In phase 2 (the WardenArena part's Phase) the dark lifts to a deep
    violet, and each strike shows a side of what stands round the field. The server
    says when each flash comes (Remotes.WardenFlash), the same for everyone. A flash
    climbs once and dies away, never a strobe, and it is far softer for a player whose
    device asks for reduced motion.

    Once he is beaten (WardenFall) the storm dies away: the clouds open on an early
    morning, and what stands round the field shows in it, but the hand has gone with him.
    It stays so for whoever has beaten him, until somebody who hasn't comes in and wakes
    him. His stone head lies there until they take it (server WardenHeadService), and the
    stairs of light that came out of his end lead up into the sky (StairsOfLight).

    Being on the field at all is what turns this on, so dying or leaving always brings
    the valley's sky back. The server (WardenService) moves the player behind a black
    screen.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local WardenFight = require(Shared:WaitForChild("Config"):WaitForChild("WardenFight"))
local WardenScenes = require(Shared:WaitForChild("Config"):WaitForChild("WardenScenes"))
local HeavenStairs = require(Shared:WaitForChild("World"):WaitForChild("HeavenStairs"))
local Temple = require(Shared:WaitForChild("World"):WaitForChild("Temple"))
local WardenArena = require(Shared:WaitForChild("World"):WaitForChild("WardenArena"))

local AreaController = require(script.Parent.AreaController)
local BlackScreen = require(script.Parent.BlackScreen)
local HeldHead = require(script.Parent.HeldHead)
local MusicController = require(script.Parent.MusicController)
local PlayerControls = require(script.Parent.PlayerControls)
local SoundPlayer = require(script.Parent.SoundPlayer)
local StairsOfLight = require(script.Parent.StairsOfLight)
local StateController = require(script.Parent.StateController)
local WardenActor = require(script.Parent.WardenActor)
local WardenBody = require(script.Parent.WardenBody)
local WardenChange = require(script.Parent.WardenChange)
local WardenChangeFilm = require(script.Parent.WardenChangeFilm)
local WardenFall = require(script.Parent.WardenFall)
local WardenFallFilm = require(script.Parent.WardenFallFilm)
local WardenFx = require(script.Parent.WardenFx)
local WardenHand = require(script.Parent.WardenHand)
local WardenIntro = require(script.Parent.WardenIntro)
local WardenSky = require(script.Parent.WardenSky)
local WardenSoundscape = require(script.Parent.WardenSoundscape)
local WardenStone = require(script.Parent.WardenStone)
local WardenWind = require(script.Parent.WardenWind)
local WeatherController = require(script.Parent.WeatherController)

local hex = Color3.fromHex
local BEATEN_FLAG: PlayerFlags.FlagId = "WardenDefeated"
local TAKEN_FLAG: PlayerFlags.FlagId = "WardenHeadTaken"
local VISITED_FLAG: PlayerFlags.FlagId = "SanctuaryVisited"
-- How long you hold his head up as you take it.
local HELD_UP_SECONDS = 4

-- Phase 1: only what is near you, and him.
local DARK: WeatherController.Look = {
    brightness = 0.35,
    exposure = 0,
    ambient = hex("#15121C"),
    outdoor = hex("#1D1927"),
    atmosphereColor = hex("#0B0910"),
    decay = hex("#050407"),
    density = 0.62,
    haze = 2.4,
}
-- Phase 2 between flashes: a deep violet you can fight in.
local STORM: WeatherController.Look = {
    brightness = 0.9,
    exposure = 0.05,
    ambient = hex("#2A2440"),
    outdoor = hex("#3A3358"),
    atmosphereColor = hex("#231C3C"),
    decay = hex("#120E22"),
    density = 0.5,
    haze = 2.2,
}
-- The top of a strike.
local STRIKE: WeatherController.Look = {
    brightness = 3.4,
    exposure = 0.3,
    ambient = hex("#6E749E"),
    outdoor = hex("#A4AEDC"),
    atmosphereColor = hex("#A9B4EA"),
    decay = hex("#5B5F92"),
    density = 0.27,
    haze = 1.6,
}
-- The top of a flash inside the clouds: the sky lights, the ground hardly does.
local SKY: WeatherController.Look = {
    brightness = 1.6,
    exposure = 0.12,
    ambient = hex("#3A3C58"),
    outdoor = hex("#5C6288"),
    atmosphereColor = hex("#7E88C4"),
    decay = hex("#3E4270"),
    density = 0.4,
    haze = 2,
}
-- As he falls: the air clears and a cold light comes down with him, so you see him
-- all the way from the clouds to the ground.
local FALLING: WeatherController.Look = {
    brightness = 1.5,
    exposure = 0.25,
    ambient = hex("#3A3650"),
    outdoor = hex("#5A5478"),
    atmosphereColor = hex("#4A4470"),
    decay = hex("#231E38"),
    density = 0.24,
    haze = 1.1,
}
-- Once he is gone: the first morning there has been in here, low, pale and warm.
local MORNING: WeatherController.Look = {
    brightness = 2.1,
    exposure = 0.1,
    ambient = hex("#6E6876"),
    outdoor = hex("#A89EA6"),
    atmosphereColor = hex("#F0CDB0"),
    decay = hex("#8E82A2"),
    density = 0.3,
    haze = 1.7,
}
-- The hour (Lighting.ClockTime): the sun comes up as the clouds open.
local HOUR_FROM, HOUR_TO = 5.6, 6.9
-- How long the clouds take to open once the hand has closed on him (and to gather again).
local CALM_SECONDS = 7
-- How long the wind takes to drop when the storm in him runs out, before that.
local LULL_SECONDS = 1.6
-- Seconds the dark takes to lift as the storm begins (and to close in again after).
local STORM_BLEND_SECONDS = 1.6
-- How much of a flash is left for a player who asks for reduced motion.
local SOFT_FLASH = 0.35
-- Thunder follows its strike by this long, and a flash in the clouds by longer.
local THUNDER_DELAY = 0.7
local FAR_THUNDER_DELAY = 1.7
-- How long he takes to open as phase 2 begins.
local OPEN_SECONDS = 1.8
-- How fast the wind's strength follows the fight (its whole range in this long).
local FURY_SECONDS = 4
-- How hard it draws the ash along (studs a second, per second), at its least and most.
local GUST_LEAST, GUST_MOST = 0.3, 1.6
-- How fast the wind comes back if his phase change is skipped (all of it in this long).
local HUSH_SECONDS = 1.5
-- As its fingers show one after another: how solid each is (before the light has its say),
-- and how much light there is once they all do.
local WAKE_SHOWN, WAKE_LIGHT = 0.36, 0.34
-- How loud his second song starts, under the scene, just before the strike, and with it (it
-- sinks back to 1 for the fight); and how long it holds its breath before that.
local SONG_QUIET, SONG_RISING, SONG_FULL = 0.3, 0.5, 1.5
local SONG_HOLDS = 0.7
-- The strings before it get far louder by themselves, so they are held back to this share of
-- themselves over their last so many seconds.
local STRINGS_HELD, STRINGS_HOLD_SECONDS = 0.4, 9
-- How loud the voice at his end is while he still begs.
local VOICE_QUIET = 0.35
-- The strike that shows the whole arena.
local REVEAL: WardenArena.Flash = {
    index = 100,
    kind = "Strike",
    side = WardenArena.Sides.All,
    power = 1,
    heading = 0,
    gap = 0,
}
-- The stairs of light: how long they take to grow for somebody who beat him another day (from
-- this long after they arrive), and how high up them you are out of reach of the field.
local STAIRS_SECONDS, STAIRS_WAIT = 8, 1.5
local STAIRS_CLEAR = 8
-- How long to wait for the field to be there before the intro.
local ARRIVE_SECONDS = 6

local WardenArenaController = {}

-- How long the wind takes to be heard in full after you arrive.
local WIND_FADE_SECONDS = 3

type Piece = { side: number, from: number, shown: number, hand: boolean, hangs: boolean, rank: number? }
type Coming = { flash: WardenArena.Flash, at: number }

local pieces: { [BasePart]: Piece } = {}
local fade = BlackScreen.fade
local inside = false
local stormBlend = 0
-- How far the field is lit by his fall, in the intro.
local falling = 0
-- How bright the flash is now, which one it is, and when (server time) it began.
local bright = 0
local current: WardenArena.Flash? = nil
local currentAt = 0
-- Flashes told of but not yet come.
local coming: { Coming } = {}
local sky: WardenSky.Sky? = nil
local wind: WardenWind.Wind? = nil
local fury = 0
-- What it sounds like, and how far that has faded in.
local scape: WardenSoundscape.Scape? = nil
local heard = 0
-- Him, once the intro has left him standing there, and how far he has opened (0 closed, in
-- phase 1; 1 for phase 2).
local warden: WardenBody.Body? = nil
local opened = 0
-- Once the fight begins, what moves him (WardenActor), and how dark he has made the field.
local actor: WardenActor.Actor? = nil
local dark = 0
local lamp: PointLight? = nil
-- His phase change, while it plays; whether its black screen has come down; and how much of
-- the arena it shows, all at once.
local change: WardenChange.Act? = nil
local cut = false
-- His end, while it plays, and whether it has begun on this screen.
local fallen: WardenFall.Act? = nil
local ending = false
-- How far the wind has dropped for it.
local lull = 0
-- What is playing over the field's own music: one for each phase of the fight, nothing at
-- all as he begins to change, or a voice alone once he is gone.
type Song = "WardenDuel" | "WardenHush" | "WardenRising" | "WardenNightmare" | "WardenGone"
local singing: Song? = nil
-- How far the storm has died away (0 to 1), for good.
local calm = 0
local beatenHere: () -> boolean
-- Whether his end has played since you came in (he doesn't get up again until you have left).
local endedHere = false
-- The stairs of light, how far they have grown (or his end says they have), and since when he
-- has been gone.
local stairs: StairsOfLight.Stairs? = nil
local risen, rising = 0, 0
local goneSince: number? = nil
local shownAll = 0
-- And how many of the hand's fingers it has shown so far, one after another.
local woken = 0
local hush = 1
local skip: RemoteEvent? = nil

local function lerp(a: number, b: number, k: number): number
    return a + (b - a) * k
end

local function blend(a: WeatherController.Look, b: WeatherController.Look, k: number): WeatherController.Look
    return {
        brightness = lerp(a.brightness, b.brightness, k),
        exposure = lerp(a.exposure, b.exposure, k),
        ambient = a.ambient:Lerp(b.ambient, k),
        outdoor = a.outdoor:Lerp(b.outdoor, k),
        atmosphereColor = a.atmosphereColor:Lerp(b.atmosphereColor, k),
        decay = a.decay:Lerp(b.decay, k),
        density = lerp(a.density, b.density, k),
        haze = lerp(a.haze, b.haze, k),
    }
end

local function softness(): number
    return if GuiService.ReducedMotionEnabled then SOFT_FLASH else 1
end

local function look(): WeatherController.Look
    local top = if current ~= nil and current.kind == "Sky" then SKY else STRIKE
    local waking = WAKE_LIGHT * math.clamp(woken / WardenHand.Fingers, 0, 1)
    local lit = math.max(bright, shownAll * 0.75 * softness(), waking)
    local night = blend(blend(blend(DARK, STORM, stormBlend), FALLING, falling), top, lit)
    if calm <= 0 then
        return night
    end
    local k = calm * calm * (3 - 2 * calm)
    local morning = blend(night, MORNING, k)
    morning.clock = lerp(HOUR_FROM, HOUR_TO, k)
    return morning
end

local function tagged(tag: string): BasePart?
    for _, instance in CollectionService:GetTagged(tag) do
        if instance:IsA("BasePart") then
            return instance
        end
    end
    return nil
end

-- What stands round the field is hidden on this screen until a strike shows it.
local function trackPiece(instance: Instance)
    if not instance:IsA("BasePart") then
        return
    end
    local side, from = instance:GetAttribute("Side"), instance:GetAttribute("FromStrike")
    pieces[instance] = {
        side = if type(side) == "number" then side else 0,
        from = if type(from) == "number" then from else 1,
        shown = 0,
        hand = WardenHand.owns(instance),
        hangs = WardenHand.hangs(instance),
        rank = WardenHand.rank(instance),
    }
    instance.LocalTransparencyModifier = 1
end

local function showPieces()
    local now = current
    -- Solid while the flash is bright, then gone with the last of it.
    for part, piece in pieces do
        local struck = now ~= nil and WardenArena.shows(now, piece.side, piece.from)
        -- The hand isn't there in the morning, and its chains leave it for him.
        local always = if piece.hangs and fallen ~= nil
            then 0
            elseif piece.rank ~= nil then math.max(shownAll, WAKE_SHOWN * math.clamp(woken - piece.rank + 1, 0, 1))
            elseif piece.hand then shownAll
            else math.max(shownAll, calm)
        local light = math.max(if struck then bright else 0, always) * (if piece.hand then 1 - calm else 1)
        local shown = math.clamp(light * 2.6, 0, 1)
        if math.abs(shown - piece.shown) > 0.004 or (shown == 0 and piece.shown ~= 0) then
            piece.shown = shown
            part.LocalTransparencyModifier = 1 - shown
        end
    end
end

-- The middle of the field, on the ground.
local function fieldCentre(box: BasePart): CFrame
    return box.CFrame * CFrame.new(0, -box.Size.Y / 2, 0)
end

local function forgetFlashes()
    bright, current = 0, nil
    table.clear(coming)
end

-- All that is heard here, loaded before it is needed: some of it takes several seconds.
local function loadSounds()
    MusicController.prepare("WardenVault")
    MusicController.prepare("WardenDuel")
    MusicController.prepare("WardenRising")
    MusicController.prepare("WardenNightmare")
    MusicController.prepare("WardenGone")
    SoundPlayer.prepare(Sfx.wardenRecordings())
end

local function enterField(box: BasePart)
    inside = true
    stormBlend, falling = 0, 0
    forgetFlashes()
    fury = 0
    local made = WardenSky.build(fieldCentre(box))
    sky = made
    wind = WardenWind.build(made.centre, made.folder)
    heard, hush = 0, 1
    loadSounds()
    -- In the sky's folder, so it stops with it.
    scape = WardenSoundscape.build(made.folder)
    -- Quiet from the first moment, for whoever has beaten him.
    if beatenHere() then
        calm = 1
        WardenSky.still(made, true, true)
    end
    WeatherController.setRealm(look)
end

local function sing(song: Song?, share: number?)
    if song ~= singing then
        singing = song
        MusicController.override(song, share)
        if song ~= nil then
            MusicController.level(share or 1, 1)
        end
    end
end

local function leaveField()
    inside = false
    WeatherController.setRealm(nil)
    forgetFlashes()
    showPieces()
    if sky ~= nil then
        WardenSky.destroy(sky)
        -- He was in the sky's folder.
        sky, wind, warden, actor = nil, nil, nil, nil
        dark, shownAll, woken = 0, 0, 0
        change, cut = nil, false
        fallen, ending, lull = nil, false, 0
        WardenHand.close(0)
        sing(nil)
        calm = 0
        scape = nil
        -- (The stairs were in the sky's folder too.)
        stairs, risen, rising, goneSince = nil, 0, 0, nil
        endedHere = false
    end
    if lamp ~= nil then
        lamp:Destroy()
        lamp = nil
    end
end

-- A faint light on you, so the ground near you always shows.
local function carryLamp(root: BasePart)
    local held = lamp
    if held ~= nil and held.Parent ~= root then
        held:Destroy()
        held = nil
    end
    if held == nil then
        local made = Instance.new("PointLight")
        made.Name = "WardenLamp"
        made.Color = hex("#C9BCD8")
        made.Range = 34
        made.Shadows = false
        made.Parent = root
        lamp = made
        held = made
    end
    if held ~= nil then
        held.Brightness = lerp(1.1, 0.5, stormBlend) * (1 - 0.75 * dark) * (1 - calm)
    end
end

local function thunder(flash: WardenArena.Flash)
    local far = flash.kind == "Sky"
    task.delay(if far then FAR_THUNDER_DELAY else THUNDER_DELAY, function()
        local camera = workspace.CurrentCamera
        if not inside or camera == nil then
            return
        end
        local at = camera.CFrame.Position
        if not far then
            SoundPlayer.play(Sfx.warden.thunder, at, flash.power)
        end
        SoundPlayer.play(Sfx.warden.thunderRoll, at, flash.power * (if far then 0.7 else 1))
    end)
end

local function updateStorm(box: BasePart, dt: number)
    local step = dt / STORM_BLEND_SECONDS
    local storm = box:GetAttribute("Phase") == 2
    stormBlend = math.clamp(stormBlend + (if storm then step else -step), 0, 1)
    local clock = workspace:GetServerTimeNow()
    while coming[1] ~= nil and clock >= coming[1].at do
        local due = table.remove(coming, 1) :: Coming
        current, currentAt = due.flash, due.at
        if sky ~= nil and clock - due.at < 0.5 then
            WardenSky.throw(sky, due.flash, softness())
            thunder(due.flash)
        end
    end
    local now = current
    bright = if now ~= nil then WardenArena.brightness(clock - currentAt) * now.power * softness() else 0
    if sky ~= nil then
        WardenSky.fadeBolt(sky, bright)
    end
end

-- The block the server moves for him, once it has been sent.
local function wardenModel(): Model?
    for _, instance in CollectionService:GetTagged("Boss") do
        if instance:IsA("Model") and instance:GetAttribute("BossId") == WardenFight.Id then
            return instance
        end
    end
    return nil
end

local function isFighting(model: Model?): boolean
    return model ~= nil and model.PrimaryPart ~= nil and model:GetAttribute("State") ~= "Dormant"
end

-- How far into the scene he is in the fight is, by the server.
local function sceneTime(model: Model): number
    local at = model:GetAttribute("PhaseAt")
    return workspace:GetServerTimeNow() - (if type(at) == "number" then at else 0)
end

-- He is gone for this player (nobody has woken him since).
beatenHere = function(): boolean
    if RunService:IsStudio() and workspace:GetAttribute("ReplayWardenIntro") == true and not endedHere then
        return false
    end
    local state = StateController.get()
    return state ~= nil and state.flags[BEATEN_FLAG] == true and not isFighting(wardenModel())
end

-- The storm dies away once the hand has him, and stays away.
local function updateCalm(dt: number)
    local model = wardenModel()
    local down = model ~= nil
        and model:GetAttribute("State") == "Defeated"
        and sceneTime(model) > WardenScenes.fall.marks.black
    local before = calm
    local quiet = down or beatenHere()
    calm = math.clamp(calm + (if quiet then dt else -dt) / CALM_SECONDS, 0, 1)
    local place = sky
    if place ~= nil and (before > 0) ~= (calm > 0) then
        WardenSky.still(place, calm > 0)
    end
end

local function lightField(k: number)
    falling = k * (if GuiService.ReducedMotionEnabled then 0.7 else 1)
end

local function showField(k: number)
    shownAll = k
end

-- What his scenes do to the field.
local FALL_FIELD: WardenFall.Field = {
    light = lightField,
    show = showField,
    stairs = function(k: number)
        rising = k
    end,
}
local CHANGE_FIELD: WardenChange.Field = {
    kindle = function(at: Vector3)
        local place = sky
        if place ~= nil then
            WardenSky.kindle(place, place.centre:PointToObjectSpace(at), softness())
        end
    end,
    light = lightField,
    show = showField,
    wake = function(fingers: number)
        woken = fingers
    end,
    strike = function()
        table.insert(coming, { flash = REVEAL, at = workspace:GetServerTimeNow() })
    end,
}

-- This player's own film of it, from behind a black screen.
local function film(model: Model, character: Model)
    local quick = WardenScenes.cut
    fade(true, quick.out)
    -- By then the server has put everyone in their places.
    task.wait(math.max(WardenScenes.change.marks.seen - 0.2 - sceneTime(model), 0))
    local act = change
    if act == nil then
        fade(false, quick.back)
        return
    end
    WardenChangeFilm.play(act, character, function()
        return sceneTime(model)
    end, function()
        fade(false, quick.back)
    end, function()
        if skip ~= nil then
            skip:FireServer()
        end
    end)
end

-- His phase change, from the server's time for it. Whoever is here when it begins has
-- their own film of it.
local function updateChange(body: WardenBody.Body, model: Model, spot: CFrame, folder: Instance, dt: number)
    local marks = WardenScenes.change.marks
    local t = sceneTime(model)
    if not cut then
        cut = true
        local character = Players.LocalPlayer.Character
        if t < marks.seen and character ~= nil then
            task.spawn(film, model, character)
        end
    end
    -- Nothing at first; strings, until his wings are out; nothing; then his song, so quiet
    -- that you may not be sure of it, climbing, cut off, and there with the hand.
    if t >= marks.dive then
        sing("WardenNightmare")
        MusicController.level(1, 6)
    elseif t >= marks.reveal then
        sing("WardenNightmare", SONG_FULL)
        MusicController.level(SONG_FULL, 0.15)
    elseif t >= marks.reveal - SONG_HOLDS then
        MusicController.level(0, 0.2)
    elseif t >= marks.eyes then
        sing("WardenNightmare", SONG_QUIET)
        MusicController.level(SONG_RISING, marks.reveal - SONG_HOLDS - marks.eyes)
    elseif t >= marks.reveal - WardenScenes.song.lifts then
        sing("WardenNightmare", SONG_QUIET)
    elseif t < marks.seen then
        -- The fight's own music dies with your blow.
        MusicController.level(0, 0.5)
    elseif t >= marks.press and t < marks.spread then
        sing("WardenRising")
        if t >= marks.spread - STRINGS_HOLD_SECONDS then
            MusicController.level(STRINGS_HELD, STRINGS_HOLD_SECONDS)
        end
    else
        sing("WardenHush")
    end
    dark = 0
    local acting = actor
    if change == nil and t < WardenScenes.cut.out and acting ~= nil then
        -- Until the screen is black he is where the blow found him.
        WardenActor.update(acting, dt)
        return
    end
    local act = change or WardenChange.new(body, spot, folder, CHANGE_FIELD)
    change = act
    local ground = WardenChange.update(act, math.max(t, 0))
    if acting ~= nil then
        WardenActor.put(acting, ground)
    end
end

-- The fight goes on from where the scene leaves him, or is over: it lets go of him.
local function endChange(body: WardenBody.Body, on: boolean)
    local act = change
    if act ~= nil then
        WardenChange.destroy(act)
    end
    change, cut = nil, false
    if not on then
        WardenBody.wear(body, WardenBody.FirstForm)
        sing(nil)
        fade(true, 0)
        fade(false, 0.7)
    end
end

-- This player's own film of his end, from behind a black screen.
local function filmFall(model: Model, character: Model)
    fade(true, WardenScenes.cut.out)
    task.wait(math.max(WardenScenes.fall.marks.seen - 0.2 - sceneTime(model), 0))
    local act = fallen
    if act == nil then
        fade(false, WardenScenes.cut.back)
        return
    end
    WardenFallFilm.play(
        act,
        character,
        function()
            return sceneTime(model)
        end,
        fade,
        function()
            if skip ~= nil then
                skip:FireServer()
            end
        end
    )
end

-- His end, from the server's time for it. "Mephisto" stops dead at the last blow; the voice
-- alone comes with the silence.
local function updateFall(body: WardenBody.Body, model: Model, spot: CFrame, folder: Instance, dt: number)
    local marks = WardenScenes.fall.marks
    local t = sceneTime(model)
    if not ending then
        ending = true
        local character = Players.LocalPlayer.Character
        if t < marks.seen and character ~= nil then
            task.spawn(filmFall, model, character)
        end
    end
    if t >= marks.dawn then
        sing("WardenGone")
        MusicController.level(1, 4)
    elseif t >= marks.still then
        sing("WardenGone", VOICE_QUIET)
    else
        MusicController.level(0, 0.3)
    end
    if t >= marks.still then
        lull = math.min(lull + dt / LULL_SECONDS, 1)
    end
    dark = 0
    local acting = actor
    if fallen == nil and t < WardenScenes.cut.out and acting ~= nil then
        WardenActor.update(acting, dt)
        return
    end
    local act = fallen or WardenFall.new(body, spot, folder, FALL_FIELD)
    fallen = act
    local ground = WardenFall.update(act, math.max(t, 0))
    if acting ~= nil then
        WardenActor.put(acting, ground)
    end
end

-- It has played, or everyone has skipped it: then the morning is simply there.
local function endFall()
    local act = fallen
    if act ~= nil then
        WardenFall.destroy(act)
    end
    fallen, ending, lull = nil, false, 0
    endedHere = true
    local place = sky
    if calm < 1 and place ~= nil and beatenHere() then
        fade(true, 0)
        fade(false, 1.2)
        calm = 1
        WardenSky.still(place, true, true)
    end
end

-- Whether this player is asked by the prompt on the mark with this tag.
local function offer(tag: string, there: boolean)
    local mark = tagged(tag)
    local prompt = if mark ~= nil then mark:FindFirstChildOfClass("ProximityPrompt") else nil
    if prompt ~= nil and prompt.Enabled ~= there then
        prompt.Enabled = there
    end
end

-- His head on the stone, for whoever has beaten him and hasn't taken it: only they see it, and
-- only they are asked.
local headLies = false
local function showHead(spot: CFrame, beaten: boolean)
    local place, state = sky, StateController.get()
    local there = beaten and state ~= nil and state.flags[TAKEN_FLAG] ~= true
    if headLies and beaten and not there then
        -- They have just taken it.
        HeldHead.raise()
        task.delay(HELD_UP_SECONDS, HeldHead.lower)
        SoundPlayer.play(Sfx.warden.grind, spot.Position, 0.6)
    end
    headLies = there
    if place ~= nil then
        if there then
            WardenStone.lay(place.folder, spot)
        else
            WardenStone.clear(place.folder)
        end
    end
    offer("WardenHead", there)
end

-- The stairs of light: they grow out of his end; for whoever beat him another day and hasn't
-- been up them, once they are back; and after that they are simply there.
local function updateStairs(spot: CFrame, root: BasePart, dt: number)
    local place = sky
    local origin = StairsOfLight.originOf(spot)
    local quietly = false
    if fallen ~= nil then
        risen, goneSince = rising, nil
    elseif beatenHere() then
        local since = goneSince or os.clock()
        goneSince = since
        local state = StateController.get()
        local been = state ~= nil and state.flags[VISITED_FLAG] == true
        if been or endedHere then
            -- (His end may have been skipped.)
            quietly = risen < 1
            risen = 1
        elseif os.clock() - since > STAIRS_WAIT then
            risen = math.min(risen + dt / STAIRS_SECONDS, 1)
        end
    elseif risen < 1 or origin:PointToObjectSpace(root.Position).Y < STAIRS_CLEAR then
        -- Somebody has woken him: they go, unless you are on them.
        risen, goneSince = 0, nil
    end
    local there = stairs
    if risen <= 0 or place == nil then
        if there ~= nil then
            StairsOfLight.destroy(there)
            stairs = nil
        end
        offer("SanctuaryDoor", false)
        return
    end
    if there == nil then
        there = StairsOfLight.build(origin, place.folder)
        stairs = there
    end
    if there ~= nil then
        StairsOfLight.grow(there, if fallen ~= nil then risen else HeavenStairs.growth(risen), quietly)
    end
    offer("SanctuaryDoor", risen >= 1 and fallen == nil)
end

-- In his fight, or before it: standing in the field, breathing, closed in phase 1 and
-- open in phase 2.
local function updateWarden(box: BasePart, dt: number)
    local body, spot = warden, tagged("WardenSpot")
    if body == nil or spot == nil then
        offer("WardenHead", false)
        return
    end
    local model = wardenModel()
    if model ~= nil and isFighting(model) then
        local acting = actor
        if acting == nil then
            acting = WardenActor.new(body, model, spot.CFrame)
            actor = acting
        end
        local place = sky
        if model:GetAttribute("State") == "PhaseChange" and place ~= nil then
            updateChange(body, model, spot.CFrame, place.folder, dt)
            return
        elseif cut then
            endChange(body, model:GetAttribute("Phase") == 2)
        end
        if model:GetAttribute("State") == "Defeated" and place ~= nil then
            updateFall(body, model, spot.CFrame, place.folder, dt)
            return
        elseif ending then
            endFall()
        end
        showHead(spot.CFrame, false)
        sing(if model:GetAttribute("Phase") == 2 then "WardenNightmare" else "WardenDuel")
        -- As loud as it should be, wherever the scene was skipped.
        MusicController.level(1, 2)
        if acting ~= nil then
            WardenActor.update(acting, dt)
            dark = acting.dark
        end
        return
    end
    if cut then
        endChange(body, false)
    end
    if ending then
        endFall()
    end
    sing(if calm > 0 then "WardenGone" else nil)
    if actor ~= nil then
        WardenBody.wear(body, WardenBody.FirstForm)
    end
    actor, dark = nil, 0
    -- Beaten, there is only his head, until it is taken.
    local beaten = beatenHere()
    WardenBody.fade(body, if beaten then 1 else 0)
    showHead(spot.CFrame, beaten)
    if beaten then
        return
    end
    local step = dt / OPEN_SECONDS
    opened = math.clamp(opened + (if box:GetAttribute("Phase") == 2 then step else -step), 0, 1)
    local k = opened * opened * (3 - 2 * opened)
    local clock = os.clock()
    WardenBody.pose(body, spot.CFrame, { from = "Stand", to = "Open", k = k, face = k }, clock)
    -- The lightning in his blade swells and sinks, slowly.
    WardenBody.glow(body, { core = 1, eyes = 1, blade = k * (0.8 + 0.2 * math.sin(clock * 2.1)) })
end

local function update(dt: number)
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    local box = tagged("WardenArena")
    local on = false
    if box ~= nil and root ~= nil and root:IsA("BasePart") then
        local at = root.Position
        on = WardenArena.contains(at.X, at.Y, at.Z)
    end
    if not on or box == nil or root == nil or not root:IsA("BasePart") then
        if inside then
            leaveField()
        end
        return
    end
    if not inside then
        enterField(box)
    end
    updateStorm(box, dt)
    updateCalm(dt)
    updateWarden(box, dt)
    local spot = tagged("WardenSpot")
    if warden ~= nil and spot ~= nil then
        updateStairs(spot.CFrame, root, dt)
    end
    showPieces()
    carryLamp(root)
    local camera = workspace.CurrentCamera
    if sky ~= nil and wind ~= nil and camera ~= nil then
        local target = box:GetAttribute("Fury")
        local step = dt / FURY_SECONDS
        fury += math.clamp((if type(target) == "number" then target else 0) - fury, -step, step)
        WardenWind.update(wind, dt, fury, GuiService.ReducedMotionEnabled, math.max(calm, lull))
        heard = math.min(heard + dt / WIND_FADE_SECONDS, 1)
        -- His scene says how much of the wind is heard: it dies as he stops your blade.
        hush = if cut
            then WardenChange.wind(if change ~= nil then change.last else 0)
            else math.min(hush + dt / HUSH_SECONDS, 1)
        local eye = camera.CFrame.Position
        local blows = 1
        local sounding = scape
        if sounding ~= nil then
            local loud = heard * hush * (1 - math.max(calm, lull))
            blows = WardenSoundscape.update(sounding, dt, fury, stormBlend > 0.5, loud, eye, sky.centre.LookVector)
        end
        local gust = lerp(GUST_LEAST, GUST_MOST, fury) * blows
        WardenSky.follow(sky, eye, WardenWind.directionAt(wind, eye) * gust)
    end
end

-- The full scene plays the first time you go in each time you play; coming back after a
-- fall, only the end of it. In Studio, tick the Workspace attribute ReplayWardenIntro to see
-- it all again (and to fight him again).
local introSeen = false
local function introFrom(): number
    local replay = RunService:IsStudio() and workspace:GetAttribute("ReplayWardenIntro") == true
    return if introSeen and not replay then WardenScenes.intro.marks.again else 0
end

local function arrive(ready: RemoteEvent)
    local deadline = os.clock() + ARRIVE_SECONDS
    local entry, spot
    -- The field has to be here, and this screen has to have noticed it's on it.
    while os.clock() < deadline do
        entry, spot = tagged("WardenEntry"), tagged("WardenSpot")
        if entry ~= nil and spot ~= nil and inside then
            break
        end
        task.wait(0.05)
    end
    local character = Players.LocalPlayer.Character
    local place = sky
    if entry == nil or spot == nil or character == nil or place == nil then
        fade(false)
        return
    end
    -- The door shuts behind you in full dark, before anything can be seen.
    SoundPlayer.play(Sfx.warden.door, entry.Position)
    task.wait(WardenScenes.fade.hold)
    local body: WardenBody.Body
    if isFighting(wardenModel()) or beatenHere() then
        -- Into the middle of somebody else's fight, or where he used to be.
        body = WardenBody.build(place.folder)
        fade(false)
    else
        local from = introFrom()
        introSeen = true
        body = WardenIntro.play(character, entry.CFrame, spot.CFrame, place.folder, {
            reveal = function()
                fade(false)
            end,
            kindle = function(at: Vector3)
                WardenSky.kindle(place, place.centre:PointToObjectSpace(at), softness())
            end,
            light = lightField,
        }, from)
    end
    -- Unless they left, or fell, in the middle of it.
    if sky == place then
        opened = 0
        warden = body
        ready:FireServer()
    end
end

function WardenArenaController.start(remotes: Folder)
    AreaController.onChanged(function(area)
        local state = StateController.get()
        if area == "Complex" and state ~= nil and Temple.vaultDoorOpens(state.flags) then
            loadSounds()
        end
    end)
    for _, instance in CollectionService:GetTagged("WardenScenery") do
        trackPiece(instance)
    end
    CollectionService:GetInstanceAddedSignal("WardenScenery"):Connect(trackPiece)
    CollectionService:GetInstanceRemovedSignal("WardenScenery"):Connect(function(instance: Instance)
        if instance:IsA("BasePart") then
            pieces[instance] = nil
        end
    end)
    local ready = remotes:WaitForChild(Remotes.WardenReady) :: RemoteEvent
    skip = remotes:WaitForChild(Remotes.SkipBossScene) :: RemoteEvent
    local event = remotes:WaitForChild(Remotes.WardenVault) :: RemoteEvent
    event.OnClientEvent:Connect(function(kind: unknown)
        if kind == "Enter" or kind == "Leave" then
            -- You stop at the door as the dark comes down.
            PlayerControls.setEnabled(false)
            fade(true)
        elseif kind == "Arrived" then
            arrive(ready)
            PlayerControls.setEnabled(true)
        elseif kind == "Left" then
            -- A moment for the valley's sky to be back.
            task.wait(0.4)
            fade(false)
            PlayerControls.setEnabled(true)
        end
    end)
    local storm = remotes:WaitForChild(Remotes.WardenFlash) :: RemoteEvent
    storm.OnClientEvent:Connect(function(flash: WardenArena.Flash, at: number)
        if inside then
            table.insert(coming, { flash = flash, at = at })
        end
    end)
    local fx = remotes:WaitForChild(Remotes.BossFx) :: RemoteEvent
    fx.OnClientEvent:Connect(function(model: unknown, kind: unknown, ...: unknown)
        local place, spot = sky, tagged("WardenSpot")
        if place == nil or spot == nil or model ~= wardenModel() then
            return
        end
        local root = (model :: Model).PrimaryPart
        if root ~= nil then
            WardenFx.play({ folder = place.folder, root = root, ground = spot.Position.Y }, kind, ...)
        end
    end)
    if RunService:IsStudio() and workspace:GetAttribute("ReplayWardenIntro") == nil then
        workspace:SetAttribute("ReplayWardenIntro", false)
    end
    RunService.Heartbeat:Connect(update)
end

return WardenArenaController
