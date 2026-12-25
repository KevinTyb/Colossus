--!strict

--[[
    The Warden in phase 2 on the server (M4, docs 16-Warden-Fight.md): where he goes and
    when, as the boss brain walks through his attacks (Config/WardenStorm). His blows are
    in WardenStormBlows; WardenFightService owns his brain and his health.

    He flies along paths that every screen is told about once (the attributes PathFrom,
    PathTo, PathAt, PathSeconds and PathEase), so a dive out of the clouds is as smooth
    there as it is fast.

    - Falling star: up into the clouds; its mark follows you over the stone, stops, and he
      comes down on it.
    - Through the lightning: he is gone, a bolt marks where he comes back, and only then
      does he cut.
    - Judgement: he hangs in the air and calls bolts down after each of you in turn.
    - After every attack he is back on the stone.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BossBrain = require(Shared.Combat.BossBrain)
local Bosses = require(Shared.Config.Bosses)
local WardenStorm = require(Shared.Config.WardenStorm)

local BossArena = require(script.Parent.BossArena)
local BossGlide = require(script.Parent.BossGlide)
local WardenStormBlows = require(script.Parent.WardenStormBlows)

local WardenStormFight = {}

export type Lent = {
    set: (values: { [string]: any }) -> (),
    fx: (kind: string, position: Vector3?, seconds: number?, extra: any) -> (),
    -- The time every screen goes by.
    serverNow: () -> number,
    -- Everyone in the fight who is on their feet.
    targets: () -> { BasePart },
    isGuarded: (Player) -> boolean,
    say: (text: string, seconds: number) -> (),
}

export type Fight = {
    glide: BossGlide.Glide,
    arena: BossArena.Arena,
    blows: WardenStormBlows.Blows,
    lent: Lent,
    random: Random,
    -- Out of sight, and out of reach.
    gone: boolean,
    -- What of this step has already been done.
    done: { [string]: boolean },
    -- Where the falling star will land, or the lightning put him.
    mark: Vector3,
}

local STOP_ACCEL = 70
-- How far he may rush in the blow itself, and between two of them (studs).
local BLOW_RUSH, STEP_RUSH = 14, 18
local DOWN_SECONDS = 0.55

local function flat(v: Vector3): Vector3
    return Vector3.new(v.X, 0, v.Z)
end

function WardenStormFight.new(
    glide: BossGlide.Glide,
    arena: BossArena.Arena,
    blows: WardenStormBlows.Blows,
    lent: Lent
): Fight
    return {
        glide = glide,
        arena = arena,
        blows = blows,
        lent = lent,
        random = Random.new(),
        gone = false,
        done = {},
        mark = Vector3.zero,
    }
end

function WardenStormFight.clear(f: Fight)
    f.gone = false
    table.clear(f.done)
    WardenStormBlows.clear(f.blows)
    f.lent.set({ PathSeconds = 0 })
end

local function once(f: Fight, name: string, due: boolean, fn: () -> ())
    if due and not f.done[name] then
        f.done[name] = true
        fn()
    end
end

local function setGone(f: Fight, gone: boolean)
    f.gone = gone
    f.lent.set({ Gone = gone })
end

local function floorAt(f: Fight, at: Vector3): Vector3
    return BossArena.clamp(f.arena, at, f.glide.ground)
end

local function fly(f: Fight, to: Vector3, seconds: number, ease: WardenStorm.Ease)
    local over = BossArena.clamp(f.arena, to, to.Y)
    local path = BossGlide.fly(f.glide, over, seconds, function(k: number): number
        return WardenStorm.along(ease, k)
    end)
    f.lent.set({
        PathFrom = path.from,
        PathTo = path.to,
        PathAt = f.lent.serverNow(),
        PathSeconds = path.seconds,
        PathEase = ease,
    })
end

-- Down onto the stone, if he is off it.
function WardenStormFight.comeDown(f: Fight, seconds: number?)
    if f.glide.lift > 0.05 then
        fly(f, floorAt(f, f.glide.root.Position), seconds or DOWN_SECONDS, "Smooth")
    end
end

local function distanceTo(f: Fight, target: BasePart?): number
    return if target ~= nil then flat(target.Position - f.glide.root.Position).Magnitude else 0
end

-- At you, to within his reach.
local function close(f: Fight, target: BasePart?, most: number, seconds: number)
    if target ~= nil then
        local way = target.Position - f.glide.root.Position
        BossGlide.rush(f.glide, way, math.clamp(distanceTo(f, target) - WardenStorm.Close, 0, most), seconds)
    end
end

-- Where the lightning puts him: beside you or behind you, never where he was.
local function besideThem(f: Fight, target: BasePart): Vector3
    local from = flat(f.glide.root.Position - target.Position)
    local before = if from.Magnitude > 0.1 then math.atan2(from.X, from.Z) else 0
    local turn = f.random:NextNumber(math.rad(75), math.rad(180)) * (if f.random:NextNumber() < 0.5 then 1 else -1)
    local angle = before + turn
    return floorAt(f, target.Position + Vector3.new(math.sin(angle), 0, math.cos(angle)) * WardenStorm.blink.away)
end

-- A step of an attack begins with its tell.
local function onTell(f: Fight, step: Bosses.AttackStep, what: WardenStorm.Step, index: number, target: BasePart?)
    local g, lent = f.glide, f.lent
    local kind = what.kind
    if kind == "Fall" then
        -- Up there, out of sight, over whoever he has picked.
        setGone(f, true)
        f.mark = floorAt(f, if target ~= nil then target.Position else g.root.Position)
        lent.fx("FallMark", f.mark, step.tell + step.active, {
            follows = if target ~= nil then target else nil,
            stops = step.tell - WardenStorm.MarkStops,
            radius = step.reach,
        })
    elseif kind == "Gale" then
        local back = g.root.Position - g.look * WardenStorm.GaleBack
        fly(f, Vector3.new(back.X, g.ground + WardenStorm.GaleHeight, back.Z), step.tell * 0.7, "Settle")
    elseif kind == "Judge" then
        local at = g.root.Position
        fly(f, Vector3.new(at.X, g.ground + WardenStorm.JudgeHeight, at.Z), step.tell * 0.9, "Settle")
    elseif kind == "Press" then
        lent.say("Kneel.", 1.8)
    elseif index > 1 and what.blink ~= true and kind ~= "Slam" then
        close(f, target, if kind == "Cross" then STEP_RUSH * 1.7 else STEP_RUSH, step.tell * 0.7)
    end
end

local function onStrike(
    f: Fight,
    attack: Bosses.Attack,
    step: Bosses.AttackStep,
    what: WardenStorm.Step,
    index: number,
    target: BasePart?
)
    local g = f.glide
    local kind = what.kind
    if kind == "Reap" or kind == "Scissor" then
        close(f, target, BLOW_RUSH, step.active + 0.12)
        WardenStormBlows.sweep(f.blows, attack.id, index, what.arm)
    elseif kind == "Cross" then
        close(f, target, BLOW_RUSH, step.active * 0.7)
    elseif kind == "Rise" then
        fly(f, BossGlide.place(g) + Vector3.new(0, WardenStorm.CloudHeight, 0), step.active, "Launch")
    elseif kind == "Fall" then
        BossGlide.snap(g, f.mark, g.look, WardenStorm.CloudHeight)
        setGone(f, false)
        fly(f, f.mark, step.active, "Fall")
    end
end

-- A step is over: whatever lands at its very end does so.
local function finish(f: Fight, attack: Bosses.Attack, index: number, now: number)
    WardenStormBlows.endSweep(f.blows, attack)
    local steps = WardenStorm.steps[attack.id]
    local what: WardenStorm.Step? = steps[index]
    if what ~= nil and what.kind == "Fall" then
        BossGlide.snap(f.glide, f.mark, f.glide.look)
        WardenStormBlows.fall(f.blows, attack, attack.steps[index], f.mark, now)
    end
end

-- Something happened in his mind: another step of the attack, or its end.
function WardenStormFight.onEvent(f: Fight, out: BossBrain.Output, target: BasePart?, now: number)
    local attack = out.attack
    if attack == nil then
        return
    end
    local g, lent = f.glide, f.lent
    if out.event == "AttackEnd" then
        finish(f, attack, out.stepIndex, now)
        table.clear(f.done)
        BossGlide.stop(g, STOP_ACCEL)
        lent.set({ MoveStage = "Recover", MoveAt = lent.serverNow(), MoveSeconds = attack.recover })
        WardenStormFight.comeDown(f)
        return
    end
    local step = attack.steps[out.stepIndex]
    local what = WardenStorm.steps[attack.id][out.stepIndex]
    if out.event == "Tell" then
        if out.stepIndex > 1 then
            finish(f, attack, out.stepIndex - 1, now)
        end
        table.clear(f.done)
        f.blows.called = 0
        BossGlide.stop(g, STOP_ACCEL)
        lent.set({
            Move = attack.id,
            MoveStep = out.stepIndex,
            MoveStage = "Tell",
            MoveAt = lent.serverNow(),
            MoveSeconds = step.tell,
        })
        lent.fx("Draw", nil, step.tell, what.kind)
        onTell(f, step, what, out.stepIndex, target)
    elseif out.event == "Strike" then
        table.clear(f.done)
        lent.set({ MoveStage = "Strike", MoveAt = lent.serverNow(), MoveSeconds = step.active })
        lent.fx("Blow", nil, step.active, what.kind)
        onStrike(f, attack, step, what, out.stepIndex, target)
    end
end

local function telling(f: Fight, step: Bosses.AttackStep, what: WardenStorm.Step, since: number, target: BasePart?)
    local g, lent = f.glide, f.lent
    if what.kind == "Fall" then
        local stops = step.tell - WardenStorm.MarkStops
        if since < stops then
            if target ~= nil then
                f.mark = floorAt(f, target.Position)
            end
            BossGlide.snap(g, f.mark, g.look, WardenStorm.CloudHeight)
        else
            once(f, "locked", true, function()
                lent.fx("FallLock", f.mark, nil, nil)
            end)
        end
    end
    local blink = WardenStorm.blink
    if what.blink == true and target ~= nil then
        once(f, "gone", since >= blink.gone, function()
            f.mark = besideThem(f, target)
            lent.fx("Blink", BossGlide.place(g), nil, nil)
            setGone(f, true)
            lent.fx("Bolt", f.mark, blink.back - blink.gone, 0)
        end)
        once(f, "back", since >= blink.back, function()
            BossGlide.snap(g, f.mark, target.Position - f.mark)
            setGone(f, false)
            lent.fx("Return", f.mark, nil, nil)
        end)
    end
    if target ~= nil and not f.gone then
        -- He turns with you while he draws back, then commits.
        BossGlide.face(g, target.Position, if since < step.tell * 0.75 then 5.5 else 0.6)
    end
end

local function striking(
    f: Fight,
    attack: Bosses.Attack,
    step: Bosses.AttackStep,
    what: WardenStorm.Step,
    since: number,
    target: BasePart?,
    now: number
)
    local g, blows, kind = f.glide, f.blows, what.kind
    BossGlide.hold(g)
    WardenStormBlows.updateSweep(blows, attack, math.clamp(since / step.active, 0, 1))
    if kind == "Judge" then
        local targets = f.lent.targets()
        local every, count = attack.tick or 0.5, attack.count or 10
        if #targets > 0 and blows.called < count and since >= blows.called * every then
            WardenStormBlows.call(blows, attack, step, targets[blows.called % #targets + 1], g.ground, now)
        end
        if target ~= nil then
            BossGlide.face(g, target.Position, 1.2)
        end
        return
    end
    local lands: number? = WardenStorm.lands[kind :: WardenStorm.Kind]
    once(f, "landed", lands ~= nil and since >= step.active * (lands or 0), function()
        local floor = floorAt(f, g.root.Position)
        if kind == "Cross" then
            WardenStormBlows.cross(blows, attack, step, floor, g.look)
        elseif kind == "Gale" then
            WardenStormBlows.gale(blows, attack, step, floor, g.look, now)
        elseif kind == "Slam" then
            local at = floorAt(f, floor + g.look * 7)
            f.lent.fx("Slam", at, nil, what.pair)
            WardenStormBlows.wave(blows, at, attack.speed or 44, step.reach, step.damage, attack.knockback, now)
        elseif kind == "Press" then
            f.lent.fx("Press", floor, WardenStorm.PressSeconds, nil)
            WardenStormBlows.press(blows, step, f.lent.isGuarded)
        end
    end)
end

-- Every frame of an attack, and of what it has left running over the floor.
function WardenStormFight.update(f: Fight, brain: BossBrain.Brain, target: BasePart?, now: number)
    local attack = brain.attack
    local since = now - brain.modeSince
    if attack ~= nil and brain.stepIndex > 0 then
        local step = attack.steps[brain.stepIndex]
        local what = WardenStorm.steps[attack.id][brain.stepIndex]
        if brain.mode == "Tell" then
            telling(f, step, what, since, target)
        elseif brain.mode == "Active" then
            striking(f, attack, step, what, since, target, now)
        elseif brain.mode == "Recover" and target ~= nil then
            -- Slow to turn while he is open: get behind him.
            BossGlide.face(f.glide, target.Position, 0.7)
        end
    end
    WardenStormBlows.update(f.blows, now)
end

return WardenStormFight
