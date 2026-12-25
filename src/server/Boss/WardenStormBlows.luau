--!strict

--[[
    What the Warden's phase 2 attacks do on the server (M4, docs 16-Warden-Fight.md): the
    swords passing over people, the waves that run out along the floor, the blades of wind,
    the bolts and his weight. WardenFightService says when each blow begins and lends the
    hands to hurt with; Config/WardenStorm has the numbers.

    Everything that travels is worked out from when it started, here and on every screen
    (client WardenStormFx), so what you see is where it is.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bosses = require(Shared.Config.Bosses)
local WardenFight = require(Shared.Config.WardenFight)
local WardenStorm = require(Shared.Config.WardenStorm)
local WardenStormMoves = require(Shared.Config.WardenStormMoves)

local WardenStormBlows = {}

-- A fighter near the ground: how far from him, and which way from his front (degrees,
-- right positive).
export type Near = { player: Player, root: BasePart, distance: number, angle: number, offset: Vector3 }

export type Lent = {
    -- The fighters near the ground, seen from him.
    around: () -> { Near },
    -- Hurts someone (unless a dash slips it), throwing them.
    hurt: (player: Player, damage: number, push: Vector3?) -> (),
    -- Tells every screen on the field.
    fx: (kind: string, position: Vector3?, seconds: number?, extra: any) -> (),
    -- Holds someone down.
    press: (player: Player, seconds: number) -> (),
}

type Sweep = { arm: "R" | "L", from: number }
type Swing = { step: number, sweeps: { Sweep }, hit: { [Player]: boolean } }
type Wave = {
    from: Vector3,
    at: number,
    speed: number,
    reach: number,
    damage: number,
    knockback: number,
    gone: number,
    hit: { [Player]: boolean },
}
type Blades = {
    from: Vector3,
    ways: { Vector3 },
    at: number,
    speed: number,
    reach: number,
    width: number,
    damage: number,
    knockback: number,
    gone: number,
    hit: { [Player]: boolean },
}
type Bolt = { at: Vector3, when: number, radius: number, damage: number, knockback: number }

export type Blows = {
    lent: Lent,
    swing: Swing?,
    waves: { Wave },
    blades: { Blades },
    bolts: { Bolt },
    -- Judgement: how many bolts have been called, and on whom the next one falls.
    called: number,
}

-- Hits are measured to a player's middle; this is their own size.
local PLAYER_RADIUS = 1.5
-- How deep a wave or a blade of wind is, to each side of its front.
local FRONT_DEPTH = 1.6
-- How far ahead of a running player a bolt is aimed (seconds of their run).
local LEAD_SECONDS, LEAD_MOST = 0.55, 11

local function flat(v: Vector3): Vector3
    return Vector3.new(v.X, 0, v.Z)
end

function WardenStormBlows.new(lent: Lent): Blows
    return { lent = lent, swing = nil, waves = {}, blades = {}, bolts = {}, called = 0 }
end

function WardenStormBlows.clear(b: Blows)
    b.swing = nil
    b.called = 0
    table.clear(b.waves)
    table.clear(b.blades)
    table.clear(b.bolts)
end

-- The swords --------------------------------------------------------------------------

type Arm = "R" | "L"
local BOTH: { Arm } = { "R", "L" }

-- A sweep begins, with one sword or both.
function WardenStormBlows.sweep(b: Blows, move: string, step: number, arm: ("R" | "L")?)
    local at = WardenStormMoves.at(move, step, "Strike", 0)
    local sweeps: { Sweep } = {}
    for _, one: Arm in BOTH do
        if arm == nil or arm == one then
            local sweep: Sweep = { arm = one, from = (WardenStormMoves.blade(at, one)) }
            table.insert(sweeps, sweep)
        end
    end
    b.swing = { step = step, sweeps = sweeps, hit = {} }
end

-- Whoever the blades have passed over since the last look, up to `k` (0 to 1) through the
-- blow.
function WardenStormBlows.updateSweep(b: Blows, attack: Bosses.Attack, k: number)
    local swing = b.swing
    if swing == nil then
        return
    end
    local step = attack.steps[swing.step]
    local at = WardenStormMoves.at(attack.id, swing.step, "Strike", k)
    for _, sweep in swing.sweeps do
        local to = WardenStormMoves.blade(at, sweep.arm)
        local rightwards = to > sweep.from
        for _, near in b.lent.around() do
            if
                not swing.hit[near.player]
                and near.distance <= step.reach + PLAYER_RADIUS
                and math.abs(near.angle) <= step.width / 2
                and WardenFight.passes(sweep.from, to, near.angle)
            then
                swing.hit[near.player] = true
                -- Thrown out, and along with the blade.
                local out = if near.distance > 0.1 then near.offset.Unit else Vector3.zAxis
                local along = Vector3.new(-out.Z, 0, out.X) * (if rightwards then 1 else -1)
                b.lent.hurt(
                    near.player,
                    step.damage,
                    (out + along * 0.7).Unit * attack.knockback + Vector3.new(0, 26, 0)
                )
            end
        end
        sweep.from = to
    end
end

function WardenStormBlows.endSweep(b: Blows, attack: Bosses.Attack)
    if b.swing ~= nil then
        WardenStormBlows.updateSweep(b, attack, 1)
        b.swing = nil
    end
end

-- Both swords brought down in front of him, facing `look` over `floor`.
function WardenStormBlows.cross(b: Blows, attack: Bosses.Attack, step: Bosses.AttackStep, floor: Vector3, look: Vector3)
    for _, near in b.lent.around() do
        if near.distance <= step.reach + PLAYER_RADIUS and math.abs(near.angle) <= step.width / 2 then
            local out = if near.distance > 0.1 then near.offset.Unit else look
            b.lent.hurt(near.player, step.damage, out * attack.knockback + Vector3.new(0, 30, 0))
        end
    end
    b.lent.fx("Cleave", floor + look * step.reach * 0.62, nil, nil)
end

-- What runs out over the floor ---------------------------------------------------------

function WardenStormBlows.wave(
    b: Blows,
    from: Vector3,
    speed: number,
    reach: number,
    damage: number,
    knockback: number,
    now: number
)
    table.insert(b.waves, {
        from = from,
        at = now,
        speed = speed,
        reach = reach,
        damage = damage,
        knockback = knockback,
        gone = 0,
        hit = {},
    })
    b.lent.fx("Wave", from, nil, { speed = speed, reach = reach })
end

-- The landing of his fall: whoever is under it, then the wave.
function WardenStormBlows.fall(b: Blows, attack: Bosses.Attack, step: Bosses.AttackStep, at: Vector3, now: number)
    local wave = WardenStorm.wave
    local under: { [Player]: boolean } = {}
    for _, near in b.lent.around() do
        local offset = flat(near.root.Position - at)
        if offset.Magnitude <= step.reach + PLAYER_RADIUS then
            under[near.player] = true
            local out = if offset.Magnitude > 0.1 then offset.Unit else Vector3.zAxis
            b.lent.hurt(near.player, step.damage, out * attack.knockback + Vector3.new(0, 44, 0))
        end
    end
    b.lent.fx("Fall", at, nil, nil)
    WardenStormBlows.wave(b, at, wave.speed, wave.reach, wave.damage, attack.knockback * 0.6, now)
    -- Not twice for one mistake.
    for player in under do
        b.waves[#b.waves].hit[player] = true
    end
end

-- The beat of his wings: everyone thrown back, and the blades of wind.
function WardenStormBlows.gale(
    b: Blows,
    attack: Bosses.Attack,
    step: Bosses.AttackStep,
    from: Vector3,
    look: Vector3,
    now: number
)
    local count = attack.count or 5
    local speed = attack.speed or 60
    local ways: { Vector3 } = {}
    for i = 1, count do
        local turn = math.rad((i - (count + 1) / 2) * WardenStorm.GaleSpread)
        table.insert(ways, CFrame.Angles(0, turn, 0):VectorToWorldSpace(look))
    end
    table.insert(b.blades, {
        from = from,
        ways = ways,
        at = now,
        speed = speed,
        reach = step.reach,
        width = step.width,
        damage = step.damage,
        knockback = attack.knockback,
        gone = 0,
        hit = {},
    })
    for _, near in b.lent.around() do
        if near.distance <= WardenStorm.GustReach and math.abs(near.angle) < 100 then
            -- No harm in it, only a shove.
            local out = if near.distance > 0.1 then near.offset.Unit else look
            b.lent.hurt(near.player, 0, out * attack.knockback * 0.8 + Vector3.new(0, 14, 0))
        end
    end
    b.lent.fx("Gale", from, nil, { ways = ways, speed = speed, reach = step.reach, width = step.width })
end

-- What comes down ----------------------------------------------------------------------

-- Calls the next bolt down on `target`, a little ahead of where they are running.
function WardenStormBlows.call(
    b: Blows,
    attack: Bosses.Attack,
    step: Bosses.AttackStep,
    target: BasePart,
    ground: number,
    now: number
)
    local delay = attack.delay or 1
    local run = flat(target.AssemblyLinearVelocity) * LEAD_SECONDS
    if run.Magnitude > LEAD_MOST then
        run = run.Unit * LEAD_MOST
    end
    local at = Vector3.new(target.Position.X + run.X, ground, target.Position.Z + run.Z)
    b.called += 1
    table.insert(b.bolts, {
        at = at,
        when = now + delay,
        radius = step.width,
        damage = step.damage,
        knockback = attack.knockback,
    })
    b.lent.fx("Bolt", at, delay, step.width)
end

-- His weight on everyone in reach. A dash as his hand closes slips it.
function WardenStormBlows.press(b: Blows, step: Bosses.AttackStep, isGuarded: (Player) -> boolean)
    for _, near in b.lent.around() do
        if near.distance <= step.reach and not isGuarded(near.player) then
            b.lent.press(near.player, WardenStorm.PressSeconds)
        end
    end
end

-- Every frame --------------------------------------------------------------------------

function WardenStormBlows.update(b: Blows, now: number)
    if #b.waves == 0 and #b.blades == 0 and #b.bolts == 0 then
        return
    end
    local around = b.lent.around()
    for index = #b.waves, 1, -1 do
        local wave = b.waves[index]
        local front = WardenStorm.front(wave.speed, now - wave.at)
        for _, near in around do
            local offset = flat(near.root.Position - wave.from)
            local distance = offset.Magnitude
            -- `ground` is where the wave began: it runs along the floor.
            local low = near.root.Position.Y - wave.from.Y < WardenStorm.WaveClears
            if
                low
                and not wave.hit[near.player]
                and distance <= wave.reach
                and distance >= wave.gone - FRONT_DEPTH
                and distance <= front + FRONT_DEPTH
            then
                wave.hit[near.player] = true
                local out = if distance > 0.1 then offset.Unit else Vector3.zAxis
                b.lent.hurt(near.player, wave.damage, out * wave.knockback + Vector3.new(0, 34, 0))
            end
        end
        wave.gone = front
        if front > wave.reach then
            table.remove(b.waves, index)
        end
    end
    for index = #b.blades, 1, -1 do
        local wind = b.blades[index]
        local front = WardenStorm.front(wind.speed, now - wind.at)
        for _, near in around do
            local offset = flat(near.root.Position - wind.from)
            for _, way in wind.ways do
                local along = offset:Dot(way)
                if
                    not wind.hit[near.player]
                    and along >= wind.gone - FRONT_DEPTH
                    and along <= front + FRONT_DEPTH
                    and (offset - way * along).Magnitude <= wind.width
                then
                    wind.hit[near.player] = true
                    b.lent.hurt(near.player, wind.damage, way * wind.knockback + Vector3.new(0, 24, 0))
                end
            end
        end
        wind.gone = front
        if front > wind.reach then
            table.remove(b.blades, index)
        end
    end
    for index = #b.bolts, 1, -1 do
        local bolt = b.bolts[index]
        if now >= bolt.when then
            table.remove(b.bolts, index)
            for _, near in around do
                local offset = flat(near.root.Position - bolt.at)
                if offset.Magnitude <= bolt.radius + PLAYER_RADIUS * 0.5 then
                    local out = if offset.Magnitude > 0.1 then offset.Unit else Vector3.zAxis
                    b.lent.hurt(near.player, bolt.damage, out * bolt.knockback + Vector3.new(0, 34, 0))
                end
            end
        end
    end
end

return WardenStormBlows
