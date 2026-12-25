--!strict

--[[
    The boss brain (M4): what a boss does from moment to moment. Pure logic, like the
    enemy brain: the server measures the distance to its target and its health, calls
    `step` several times a second, then moves the boss and lands the hits itself.

      Dormant      kneeling, waiting for a challenger
      Awaken       rising to fight
      Stalk        prowling between attacks
      Tell         telegraphing the next hit of an attack (dodge now)
      Active       the hit itself (a jab, a dash, a throw)
      Recover      the opening after an attack
      PhaseChange  turning into its next phase (it can't be hurt meanwhile)
      Plea         the moment it begs for release
      Defeated     beaten

    Phase changes and the plea only happen between attacks, so an attack always plays
    out in full first.
]]

local Bosses = require("../Config/Bosses")

export type Mode = "Dormant" | "Awaken" | "Stalk" | "Tell" | "Active" | "Recover" | "PhaseChange" | "Plea" | "Defeated"

-- Something that just happened, for the server to act on:
--   Tell         a step's telegraph begins (attack, step)
--   Strike       a step hits (attack, step)
--   AttackEnd    the last step is done; the opening begins (attack)
--   Ready        the opening or the rising is over; it prowls again
--   PhaseChange  the phase change begins (phase = the new phase)
--   PhaseResume  the new phase starts fighting
--   Plea, PleaEnd  the plea begins, and ends
export type Event =
    "None"
    | "Tell"
    | "Strike"
    | "AttackEnd"
    | "Ready"
    | "PhaseChange"
    | "PhaseResume"
    | "Plea"
    | "PleaEnd"

export type Brain = {
    mode: Mode,
    modeSince: number,
    phase: number,
    attack: Bosses.Attack?,
    -- Which step of the attack is under way.
    stepIndex: number,
    -- When each attack was last used, by id.
    lastUsed: { [string]: number },
    nextAttackAt: number,
    pleaded: boolean,
}

export type Input = {
    now: number,
    -- Distance to its target, or nil if it has none.
    targetDistance: number?,
    -- Its health as a fraction of its maximum.
    healthFraction: number,
    -- 0 to 1, for picking attacks and gaps.
    roll: () -> number,
}

export type Output = { event: Event, attack: Bosses.Attack?, stepIndex: number }

local BossBrain = {}

function BossBrain.new(now: number): Brain
    return {
        mode = "Dormant",
        modeSince = now,
        phase = 1,
        attack = nil,
        stepIndex = 0,
        lastUsed = {},
        nextAttackAt = now,
        pleaded = false,
    }
end

local function enter(brain: Brain, mode: Mode, now: number)
    brain.mode = mode
    brain.modeSince = now
end

local NONE: Output = table.freeze({ event = "None" :: Event, attack = nil, stepIndex = 0 })

local function out(event: Event, brain: Brain): Output
    return { event = event, attack = brain.attack, stepIndex = brain.stepIndex }
end

-- A challenger arrived: it rises.
function BossBrain.awaken(brain: Brain, now: number)
    if brain.mode == "Dormant" then
        enter(brain, "Awaken", now)
    end
end

-- Ends the intro or the phase change now (everyone skipped it): the next step goes on
-- with the fight. True if there was a scene to end.
function BossBrain.skipScene(brain: Brain, definition: Bosses.BrainDefinition, now: number): boolean
    if brain.mode == "Awaken" then
        brain.modeSince = now - definition.awakenSeconds
        return true
    elseif brain.mode == "PhaseChange" then
        brain.modeSince = now - definition.phaseChangeSeconds
        return true
    end
    return false
end

-- Back to kneeling, as new (nobody is fighting any more).
function BossBrain.reset(brain: Brain, now: number)
    brain.phase = 1
    brain.attack = nil
    brain.stepIndex = 0
    brain.pleaded = false
    table.clear(brain.lastUsed)
    enter(brain, "Dormant", now)
end

function BossBrain.defeat(brain: Brain, now: number)
    brain.attack = nil
    brain.stepIndex = 0
    enter(brain, "Defeated", now)
end

-- Breaks off whatever it is doing for its phase change (its bar has run out).
function BossBrain.changePhase(brain: Brain, now: number)
    brain.attack = nil
    brain.stepIndex = 0
    enter(brain, "PhaseChange", now)
end

-- Starts `attack` now, whatever it was doing (the first blow of a new phase).
function BossBrain.begin(brain: Brain, attack: Bosses.Attack, now: number)
    brain.attack = attack
    brain.stepIndex = 1
    brain.lastUsed[attack.id] = now
    enter(brain, "Tell", now)
end

-- True while hits on it count.
function BossBrain.canBeHurt(brain: Brain): boolean
    return brain.mode ~= "Dormant"
        and brain.mode ~= "Awaken"
        and brain.mode ~= "PhaseChange"
        and brain.mode ~= "Defeated"
end

-- The attacks it could start now, at this distance, with their cooldowns done.
function BossBrain.choices(
    brain: Brain,
    definition: Bosses.BrainDefinition,
    distance: number,
    now: number,
    healthFraction: number?
): { Bosses.Attack }
    local phase = definition.phases[brain.phase]
    local found: { Bosses.Attack } = {}
    for _, attack in phase.attacks do
        local last = brain.lastUsed[attack.id]
        local ready = last == nil or now - last >= attack.cooldown
        local below = attack.below
        local unlocked = below == nil or (healthFraction or 1) <= below
        if ready and unlocked and distance >= attack.minRange and distance <= attack.maxRange then
            table.insert(found, attack)
        end
    end
    return found
end

-- Picks one by weight; `roll` is 0 to 1.
function BossBrain.pick(choices: { Bosses.Attack }, roll: number): Bosses.Attack?
    local total = 0
    for _, attack in choices do
        total += attack.weight
    end
    if total <= 0 then
        return nil
    end
    local mark = roll * total
    for _, attack in choices do
        mark -= attack.weight
        if mark < 0 then
            return attack
        end
    end
    return choices[#choices]
end

local function gap(phase: Bosses.Phase, input: Input): number
    local seconds = phase.gapMin + (phase.gapMax - phase.gapMin) * input.roll()
    local hurry = phase.hurry
    return if hurry ~= nil and input.healthFraction <= hurry.below then seconds * hurry.share else seconds
end

-- Between attacks: a phase change or the plea comes first, then the next attack.
local function between(brain: Brain, definition: Bosses.BrainDefinition, input: Input): Output?
    local now = input.now
    local wanted = Bosses.phaseFor(definition, input.healthFraction)
    if wanted > brain.phase then
        brain.phase = wanted
        brain.attack = nil
        enter(brain, "PhaseChange", now)
        return out("PhaseChange", brain)
    end
    local pleaAt = definition.pleaAt
    if pleaAt ~= nil and not brain.pleaded and input.healthFraction <= pleaAt then
        brain.pleaded = true
        brain.attack = nil
        enter(brain, "Plea", now)
        return out("Plea", brain)
    end
    return nil
end

function BossBrain.step(brain: Brain, definition: Bosses.BrainDefinition, input: Input): Output
    local now = input.now
    local elapsed = now - brain.modeSince
    local mode = brain.mode

    if mode == "Dormant" or mode == "Defeated" then
        return NONE
    elseif mode == "Awaken" then
        if elapsed < definition.awakenSeconds then
            return NONE
        end
        enter(brain, "Stalk", now)
        brain.nextAttackAt = now + gap(definition.phases[brain.phase], input)
        return out("Ready", brain)
    elseif mode == "Stalk" then
        local changed = between(brain, definition, input)
        if changed ~= nil then
            return changed
        end
        local distance = input.targetDistance
        if distance == nil or now < brain.nextAttackAt then
            return NONE
        end
        local choices = BossBrain.choices(brain, definition, distance, now, input.healthFraction)
        local chosen = BossBrain.pick(choices, input.roll())
        if chosen == nil then
            return NONE
        end
        brain.attack = chosen
        brain.stepIndex = 1
        brain.lastUsed[chosen.id] = now
        enter(brain, "Tell", now)
        return out("Tell", brain)
    elseif mode == "Tell" then
        local attack = brain.attack
        if attack == nil then
            enter(brain, "Stalk", now)
            return NONE
        end
        if elapsed < attack.steps[brain.stepIndex].tell then
            return NONE
        end
        enter(brain, "Active", now)
        return out("Strike", brain)
    elseif mode == "Active" then
        local attack = brain.attack
        if attack == nil then
            enter(brain, "Stalk", now)
            return NONE
        end
        if elapsed < attack.steps[brain.stepIndex].active then
            return NONE
        end
        if brain.stepIndex < #attack.steps then
            brain.stepIndex += 1
            enter(brain, "Tell", now)
            return out("Tell", brain)
        end
        enter(brain, "Recover", now)
        return out("AttackEnd", brain)
    elseif mode == "Recover" then
        local attack = brain.attack
        if attack ~= nil and elapsed < attack.recover then
            return NONE
        end
        brain.attack = nil
        brain.stepIndex = 0
        local changed = between(brain, definition, input)
        if changed ~= nil then
            return changed
        end
        enter(brain, "Stalk", now)
        brain.nextAttackAt = now + gap(definition.phases[brain.phase], input)
        return out("Ready", brain)
    elseif mode == "PhaseChange" then
        if elapsed < definition.phaseChangeSeconds then
            return NONE
        end
        enter(brain, "Stalk", now)
        brain.nextAttackAt = now + gap(definition.phases[brain.phase], input)
        return out("PhaseResume", brain)
    else
        -- Plea
        if elapsed < definition.pleaSeconds then
            return NONE
        end
        enter(brain, "Stalk", now)
        brain.nextAttackAt = now + gap(definition.phases[brain.phase], input)
        return out("PleaEnd", brain)
    end
end

return table.freeze(BossBrain)
