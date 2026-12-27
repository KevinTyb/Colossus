--!strict

local Dungeon = require("../src/shared/Dungeon/Dungeon")
local Enemies = require("../src/shared/Config/Enemies")
local TestHelpers = require("./TestHelpers")
local Twists = require("../src/shared/Dungeon/Twists")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("A boss only gets a twist that has something to change", function()
    for _, boss in Dungeon.bosses do
        local count = 0
        for i = 0, 99 do
            local id: Twists.TwistId? = Twists.draw(boss, {}, i / 100)
            assert(id ~= nil and Twists.fits(id, boss), `{boss.name}: {id}`)
        end
        for _, twist in Twists.list do
            count += if Twists.fits(twist.id, boss) then 1 else 0
        end
        assert(count >= 5, `{boss.name} has only {count}`)
    end
    local calls, quiet = Dungeon.bosses[1], Dungeon.bosses[2]
    assertEqual(Twists.fits("Loud", calls), true, "it calls")
    assertEqual(Twists.fits("Loud", quiet), false, "they don't")
    assertEqual(Twists.fits("Bursting", quiet), false, "nor this")
end)

test("None comes twice in a run until all have been there", function()
    for _, boss in Dungeon.bosses do
        local used: { [string]: boolean } = {}
        local fitting = 0
        for _, twist in Twists.list do
            fitting += if Twists.fits(twist.id, boss) then 1 else 0
        end
        for i = 1, fitting do
            local id: Twists.TwistId? = Twists.draw(boss, used, (i * 0.37) % 1)
            assert(id ~= nil and not used[id], `{boss.name}: {id} again`)
            used[id] = true
        end
        assert(Twists.draw(boss, used, 0.5) ~= nil, "and then they come again")
    end
end)

test("Its name says which", function()
    assertEqual(Twists.called("Burning", Dungeon.bosses[1]), "The Burning Scrap King", "one")
    assertEqual(Twists.called("Quaking", Dungeon.bosses[2]), "The Two Quaking Sentinels", "two")
    assertEqual(Twists.isTwist("Loud"), true, "a twist")
    assertEqual(Twists.isTwist(""), false, "not one")
end)

test("A hasty one is quicker and falls sooner, the others keep their numbers", function()
    for _, boss in Dungeon.bosses do
        local body, moves = Dungeon.bossBody(boss, 2)
        for _, twist in Twists.list do
            local changed, itsMoves = Twists.body(twist.id, body, moves)
            assertEqual(#itsMoves, #moves, twist.name)
            if twist.id == "Hasty" then
                assert(changed.health < body.health and changed.walkSpeed > body.walkSpeed, "quicker, weaker")
                assert(changed.windupSeconds >= 0.5, `{boss.name}: you can still see it coming`)
                for i, move in itsMoves do
                    assert(move.windupSeconds >= 0.6, `{boss.name}: so you can its moves`)
                    assertEqual(move.damage, moves[i].damage, "as hard as ever")
                end
                assertEqual(changed.special, itsMoves[1], "it begins with one of its own")
            else
                assertEqual(changed, body, twist.name)
            end
        end
    end
end)

test("The copy is smaller in everything", function()
    for _, boss in Dungeon.bosses do
        local body, moves = Dungeon.bossBody(boss, 1)
        local copy, itsMoves = Twists.copy(body, moves)
        assert(copy.scale < body.scale and copy.scale > 1, "smaller, but no Scavenger")
        assert(copy.health < body.health * 0.5 and copy.damage < body.damage, "weaker")
        for i, move in itsMoves do
            assert(move.radius < moves[i].radius and move.damage < moves[i].damage, "so are its moves")
        end
        assert(#moves == #boss.moves and body.health == boss.health, "and the boss is as it was")
    end
end)

test("Fire lies along the whole way, and never too much of it", function()
    assertEqual(#Twists.fires(0), 1, "where it stands")
    assertEqual(Twists.fires(0)[1], 1, "where it ended")
    for _, long in { 5, 20, 65, 120 } do
        local spots = Twists.fires(long)
        assert(#spots <= 17, `{long}: {#spots}`)
        for i = 2, #spots do
            local apart = (spots[i] - spots[i - 1]) * long
            assert(apart <= Twists.Fire.radius * 2 + 6, `{long}: a gap of {apart}`)
        end
    end
    -- To stand in it for as long as it burns must not fell somebody by itself.
    local body = Dungeon.bossBody(Dungeon.bosses[1], 1)
    local all = body.damage * Twists.Fire.damage * Twists.Fire.seconds / Twists.Fire.every
    assert(all < 45, `{all} health`)
end)

test("The ring of a quake can be jumped", function()
    -- A jump: 50 studs a second up, 196.2 a second squared down.
    local up, down = 50, 196.2
    local high = Twists.Quake.high
    local above = 2 * math.sqrt(up * up - 2 * down * high) / down
    -- The server looks ten times a second, so the ring is this wide for it.
    local passes = (Twists.Quake.wide + Twists.Quake.speed * 0.1) / Twists.Quake.speed
    assert(above > passes * 1.4, `{above} s in the air, {passes} s to pass`)
    for _, boss in Dungeon.bosses do
        for _, move in boss.moves do
            if move.kind == "Slam" then
                local first = Twists.ringAt(move.radius, 0)
                assert(first ~= nil and first < move.radius, "it begins under the slam")
                assert(Twists.ringAt(move.radius, 0.5) ~= nil, "it runs on")
                assertEqual(Twists.ringAt(move.radius, 3), nil, "it runs out")
            end
        end
    end
    assert(Enemies.get("Sentinel").special ~= nil, "Sentinels slam")
end)

TestHelpers.finish("Twists")
