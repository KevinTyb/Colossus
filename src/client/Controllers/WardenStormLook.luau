--!strict

--[[
    How the Warden looks from moment to moment in phase 2 (M4, docs 16-Warden-Fight.md):
    his swords, wings, free hands and light, in the shape of each move
    (Config/WardenStormMoves). WardenActor says where he is and what he is doing.

    - He hangs just off the stone, and his wings never stop: they beat slowly at rest,
      harder as he climbs.
    - His swords burn up as he draws them back: that is the warning.
    - The two pairs of hands he doesn't fight with are free to strike the floor, or to
      press you down.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local WardenStorm = require(Config:WaitForChild("WardenStorm"))
local WardenStormMoves = require(Config:WaitForChild("WardenStormMoves"))

local WardenBody = require(script.Parent.WardenBody)
local WardenFightPose = require(script.Parent.WardenFightPose)

local WardenStormLook = {}

export type Moment = {
    move: string,
    step: number,
    stage: string,
    -- How far through the stage he is, 0 to 1.
    through: number,
    -- Beaten, and for how long (seconds).
    fallen: number?,
}

export type Look = {
    key: WardenStormMoves.Key,
    heat: number,
    -- Where his wings are in their beat (radians), and how hard they beat (0 to 1).
    beat: number,
    effort: number,
    -- For each pair of free hands: how far they have left their rest, and how far down
    -- they are. And the same for all four when they press you down.
    lifted: { number },
    struck: { number },
    press: number,
    closed: number,
}

local KEY_RATE = 24
local BEAT_REST, BEAT_HARD = 2.1, 7.5
-- How far off the stone he hangs between attacks.
local HANG = 1.7
-- Falling out of the clouds he points down, further than his diving pose does: turned by
-- this much more about his middle (radians).
local PLUNGE, MIDDLE = -0.95, 13
-- Beaten: his light goes out over this long, then he does.
local DIM_SECONDS, GOES_AT, GOES_SECONDS = 2.6, 4, 1.8

local WORN: WardenBody.Wear = { wings = true, hood = true, weapon = "Swords", pinch = false }

function WardenStormLook.new(): Look
    return {
        key = WardenStormMoves.Ready,
        heat = 0,
        beat = 0,
        effort = 0,
        lifted = { 0, 0, 0 },
        struck = { 0, 0, 0 },
        press = 0,
        closed = 0,
    }
end

local function towards(value: number, goal: number, step: number): number
    return value + math.clamp(goal - value, -step, step)
end

local function smooth(k: number): number
    local x = math.clamp(k, 0, 1)
    return x * x * (3 - 2 * x)
end

-- A hand whose fingers point along `way`, its palm towards `palm`.
local function handTo(at: Vector3, way: Vector3, palm: Vector3): CFrame
    local y = -way.Unit
    local z = -(palm - way.Unit * palm:Dot(way.Unit)).Unit
    return CFrame.fromMatrix(at, y:Cross(z), y, z)
end

local function kindOf(moment: Moment): WardenStorm.Step?
    local steps: { WardenStorm.Step }? = WardenStorm.steps[moment.move]
    return if steps ~= nil then steps[moment.step] else nil
end

-- His free hands, in his own frame: a pair up over his head and down on the stone, or all
-- of them open over you.
local function freeHands(look: Look, moment: Moment, dt: number, ground: CFrame): WardenBody.Extra
    local what = kindOf(moment)
    local slams = if what ~= nil and what.kind == "Slam" and moment.stage ~= "Recover" then what.pair else nil
    local presses = what ~= nil and what.kind == "Press"
    local extra: WardenBody.Extra = { reach = {}, turn = {} }
    for pair = 2, 3 do
        local on = slams == pair
        look.lifted[pair] = towards(look.lifted[pair], if on then 1 else 0, dt / (if on then 0.28 else 0.5))
        local down = if on and moment.stage == "Strike" then 1 else 0
        look.struck[pair] = if on then towards(look.struck[pair], down, dt / 0.17) else look.struck[pair]
        if look.lifted[pair] <= 0 then
            look.struck[pair] = 0
            continue
        end
        local drop = look.struck[pair] ^ 1.6
        for name, out in { R = 1, L = -1 } :: { [string]: number } do
            local wide = if pair == 2 then 4.6 else 3.2
            local up = Vector3.new(out * wide, 25, -1.5)
            local floor = Vector3.new(out * (wide - 0.6), 2.4, -8.4)
            local at = up:Lerp(floor, drop) + Vector3.new(0, 0, -4) * math.sin(drop * math.pi)
            local way = Vector3.new(0, 0.9, -0.4):Lerp(Vector3.new(0, -0.35, -1), drop)
            local palm = Vector3.new(0, 0, -1):Lerp(Vector3.new(0, -1, 0), drop)
            extra.reach[`Arm{pair}{name}`] = {
                to = ground * handTo(at, way, palm),
                pole = ground:VectorToWorldSpace(Vector3.new(out, 0.2, 0.4)),
                much = smooth(look.lifted[pair]),
            }
        end
    end
    look.press = towards(look.press, if presses then 1 else 0, dt / 0.4)
    look.closed = towards(look.closed, if presses and moment.stage == "Strike" then 1 else 0, dt / 0.16)
    if look.press > 0 then
        -- All four of them, open, palms down: up over his head, then pressed down on you.
        local down = smooth(look.closed)
        for pair = 2, 3 do
            for name, out in { R = 1, L = -1 } :: { [string]: number } do
                local wide = if pair == 2 then 8 else 4.5
                local at = Vector3.new(out * wide, 24.5 - 9.5 * down, -4 - 4 * down)
                extra.reach[`Arm{pair}{name}`] = {
                    to = ground * handTo(at, Vector3.new(out * 0.25, 0.5 - 0.7 * down, -1), -Vector3.yAxis),
                    pole = ground:VectorToWorldSpace(Vector3.new(out, 0.5, 0.3)),
                    much = smooth(look.press),
                }
            end
        end
    end
    return extra
end

-- Which sword is cutting, if any.
local function cutting(moment: Moment): string?
    local what = kindOf(moment)
    if moment.stage ~= "Strike" or what == nil then
        return nil
    elseif what.kind == "Reap" then
        return what.arm
    end
    return if what.kind == "Scissor" or what.kind == "Cross" or what.kind == "Fall" then "Both" else nil
end

-- One frame of him at `ground`, going at `velocity` (world). `gone` is how far he has
-- faded, `fingers` how open each finger over his face is.
function WardenStormLook.draw(
    look: Look,
    body: WardenBody.Body,
    ground: CFrame,
    velocity: Vector3,
    moment: Moment,
    gone: number,
    fingers: { number },
    dt: number
)
    local clock = os.clock()
    local fallen = moment.fallen
    local goal = if fallen ~= nil
        then WardenStormMoves.Fallen
        else WardenStormMoves.at(moment.move, moment.step, moment.stage :: WardenStormMoves.Stage, moment.through)
    local rate = if fallen ~= nil then 3 else KEY_RATE
    -- Unseen, he may as well already be in it.
    look.key = if gone >= 1 then goal else WardenStormMoves.mix(look.key, goal, 1 - math.exp(-dt * rate))
    local key = look.key

    -- His wings beat harder as he climbs, and hold still for a blow.
    local climbing = math.clamp(velocity.Y / 30, 0, 1)
    look.effort = towards(look.effort, climbing, dt * 3)
    look.beat += dt * (BEAT_REST + (BEAT_HARD - BEAT_REST) * look.effort)
    local free = if fallen ~= nil or moment.stage == "Strike" then 0 else 1
    local beat = (0.12 + 0.6 * look.effort) * (0.5 + 0.5 * math.sin(look.beat)) * free
    local shares: { WardenBody.WingShare } = {}
    for i, wing in WardenStormMoves.Wings do
        local much = (key :: any)[wing.weight] :: number
        if wing.weight == "wGust" then
            much += beat
        end
        shares[i] = { pose = wing.pose, much = much }
    end

    local float = if fallen ~= nil then 0 else HANG * key.fly + 0.25 * math.sin(clock * 1.2) * key.fly
    local drift = { velocity = ground:VectorToObjectSpace(velocity), float = float }
    local torn = WardenBody.hasStorm(body)
    WardenBody.wear(body, WORN)
    local middle = CFrame.new(0, MIDDLE, 0)
    WardenBody.pose(
        body,
        ground * middle * CFrame.Angles(PLUNGE * key.dive, 0, 0) * middle:Inverse(),
        {
            from = if key.dive > 0.01 then "Hover" else "Open",
            to = if key.dive > 0.01 then "Dive" else "Hover",
            k = if key.dive > 0.01 then key.dive else key.fly,
            face = 1,
            wingMix = shares,
            hood = if torn then 1 else nil,
        },
        clock,
        { frames = WardenFightPose.storm(key, drift), drift = drift, much = 1 - key.dive, fingers = fingers },
        freeHands(look, moment, dt, ground)
    )

    local sword = cutting(moment)
    WardenBody.slash(body, sword ~= nil and gone < 0.5, sword or "Both")
    local drawn = moment.stage == "Tell" and kindOf(moment) ~= nil
    local heat = if sword ~= nil then 1 elseif drawn then moment.through else 0
    look.heat = towards(look.heat, heat, dt * (if heat > look.heat then 5 else 2.5))
    local dim = if fallen ~= nil then 1 - smooth(fallen / DIM_SECONDS) else 1
    local leaving = if fallen ~= nil then smooth((fallen - GOES_AT) / GOES_SECONDS) else 0
    WardenBody.fade(body, math.max(gone, leaving))
    local lit = (1 - gone) * dim
    WardenBody.glow(body, {
        core = lit,
        eyes = lit,
        blade = (0.6 + 0.4 * look.heat) * lit,
        heat = look.heat * lit,
        storm = lit * (0.9 + 0.1 * math.sin(clock * 2.7)),
    })
end

return WardenStormLook
