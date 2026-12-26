--!strict

local Dialogue = require("../src/shared/Config/Dialogue")
local ItemNotes = require("../src/shared/Config/ItemNotes")
local Items = require("../src/shared/Config/Items")
local MenuLayout = require("../src/shared/Ui/MenuLayout")
local QuestItems = require("../src/shared/Config/QuestItems")
local TalkLayout = require("../src/shared/Ui/TalkLayout")
local TestHelpers = require("./TestHelpers")
local TouchPlaces = require("../src/shared/Ui/TouchPlaces")
local UiArt = require("../src/shared/Config/UiArt")

local test = TestHelpers.test

-- Screens the menus have to fit: name, width, height, where Roblox's buttons end, their height.
local screens = {
    { name = "a small phone", width = 568, height = 320, barStart = 164, bar = 58 },
    { name = "a phone", width = 740, height = 340, barStart = 164, bar = 58 },
    { name = "a long phone", width = 932, height = 430, barStart = 164, bar = 58 },
    { name = "a phone held upright", width = 390, height = 844, barStart = 164, bar = 58 },
    { name = "a tablet", width = 1024, height = 768, barStart = 164, bar = 58 },
    { name = "a tablet held upright", width = 768, height = 1024, barStart = 164, bar = 58 },
    { name = "a laptop", width = 1280, height = 720, barStart = 164, bar = 58 },
    { name = "a big screen", width = 1920, height = 1080, barStart = 164, bar = 58 },
    { name = "a very big screen", width = 2560, height = 1440, barStart = 164, bar = 58 },
}

test("Every picture fits on the sheet, and none lies over another", function()
    local seen: { { name: string, sprite: UiArt.Sprite } } = {}
    for name: UiArt.SpriteName, sprite in UiArt.sprites do
        assert(sprite.x >= 0 and sprite.x + sprite.width <= UiArt.SheetSize, `{name} is on the sheet`)
        assert(sprite.y >= 0 and sprite.y + sprite.height <= UiArt.SheetSize, `{name} is on the sheet`)
        local corner = sprite.corner
        if corner ~= nil then
            assert(corner * 2 < sprite.width, `{name} has a middle that can stretch`)
            assert((sprite.cornerDown or corner) * 2 < sprite.height, `{name} has a middle that can stretch`)
        end
        for _, other in seen do
            local apart = sprite.x + sprite.width <= other.sprite.x
                or other.sprite.x + other.sprite.width <= sprite.x
                or sprite.y + sprite.height <= other.sprite.y
                or other.sprite.y + other.sprite.height <= sprite.y
            assert(apart, `{name} lies over {other.name}`)
        end
        table.insert(seen, { name = name :: string, sprite = sprite })
    end
end)

test("The sheet's id is empty or a real one", function()
    assert(UiArt.Sheet == "" or UiArt.isValidImage(UiArt.Sheet), "a wrong id in UiArt.Sheet")
    assert(UiArt.isValidImage("rbxassetid://123456"), "a real one")
    assert(not UiArt.isValidImage("123456"), "the number alone")
    assert(not UiArt.isValidImage("rbxassetid://"), "no number")
end)

test("Everything you can hold has an icon and a note", function()
    for id: Items.ItemId in Items.definitions do
        assert(UiArt.iconOf(id) ~= nil, `{id} has an icon`)
        assert(#ItemNotes.of(id) > 20, `{id} has a note`)
    end
    for id: QuestItems.QuestItemId in QuestItems.definitions do
        assert(UiArt.iconOf(id) ~= nil, `{id} has an icon`)
    end
end)

local function inside(box: MenuLayout.Box, outer: MenuLayout.Box, what: string)
    assert(box.x >= outer.x - 0.01 and box.x + box.width <= outer.x + outer.width + 0.01, `{what}: sideways`)
    assert(box.y >= outer.y - 0.01 and box.y + box.height <= outer.y + outer.height + 0.01, `{what}: up and down`)
end

test("A menu fits every screen", function()
    for _, screen in screens do
        local fit = MenuLayout.compute(screen.width, screen.height, 4, screen.barStart, screen.bar)
        local whole = { x = 0, y = 0, width = screen.width / fit.scale, height = screen.height / fit.scale }
        inside(fit.line, whole, `{screen.name}, the line of light`)
        inside(fit.list, fit.line, `{screen.name}, the list`)
        inside(fit.page, fit.line, `{screen.name}, the page`)
        inside(fit.tab, whole, `{screen.name}, the first tab`)
        assert(fit.closeX + fit.closeSize / 2 <= whole.width, `{screen.name}: the cross is on the screen`)
        assert(fit.closeY - fit.closeSize / 2 >= 0, `{screen.name}: the cross is on the screen`)
        local tabsEnd = fit.tab.x + fit.tab.width * 4 + fit.tabGap * 3
        assert(tabsEnd <= fit.closeX - fit.closeSize / 2, `{screen.name}: the tabs end before the cross`)
        assert(fit.tab.width >= 90, `{screen.name}: a tab wide enough for a thumb`)
        assert(fit.list.height >= 150 and fit.page.height >= 150, `{screen.name}: room to read`)
        local beside = fit.list.x + fit.list.width < fit.page.x
        local under = fit.list.y + fit.list.height < fit.page.y
        assert(beside or under, `{screen.name}: the page is clear of the list`)
    end
end)

test("On a phone the tabs keep clear of Roblox's own buttons", function()
    for _, screen in screens do
        local fit = MenuLayout.compute(screen.width, screen.height, 4, screen.barStart, screen.bar)
        if fit.small then
            local clear = fit.tab.x * fit.scale >= screen.barStart or fit.tab.y * fit.scale >= screen.bar - 6
            assert(clear, `{screen.name}: beside or under them`)
        end
    end
end)

-- Stones are diamonds: they are clear of each other when their middles are far enough apart,
-- counted along the street and not as the crow flies.
local function clearOf(a: TouchPlaces.Place, b: TouchPlaces.Place): boolean
    return math.abs(a.x - b.x) + math.abs(a.y - b.y) >= (a.size + b.size) / 2
end

-- How far a diamond is from the middle of the jump button.
local function fromJump(place: TouchPlaces.Place): number
    local h = place.size / 2
    local corners = {
        { place.x + h, place.y },
        { place.x, place.y + h },
        { place.x - h, place.y },
        { place.x, place.y - h },
    }
    local nearest = math.huge
    for i, a in corners do
        local b = corners[i % 4 + 1]
        local alongX, alongY = b[1] - a[1], b[2] - a[2]
        local t = math.clamp(-(a[1] * alongX + a[2] * alongY) / (alongX * alongX + alongY * alongY), 0, 1)
        nearest = math.min(nearest, math.sqrt((a[1] + alongX * t) ^ 2 + (a[2] + alongY * t) ^ 2))
    end
    return nearest
end

test("The touch buttons are on the screen and clear of each other", function()
    for _, screen in screens do
        local jump, fromRight, fromBottom = TouchPlaces.jumpOn(screen.width, screen.height)
        local before: { { id: string, place: TouchPlaces.Place } } = {}
        for _, id: TouchPlaces.ButtonId in TouchPlaces.order do
            local place = TouchPlaces.of(id, jump)
            local x, y = screen.width - fromRight + place.x, screen.height - fromBottom + place.y
            local half = place.size / 2
            assert(x - half >= 0 and x + half <= screen.width, `{id} is on {screen.name}`)
            assert(y - half >= screen.bar and y + half <= screen.height, `{id} is on {screen.name}`)
            assert(place.size >= 44, `{id} is big enough for a thumb`)
            assert(fromJump(place) >= jump / 2 + 2, `{id} is clear of the jump button on {screen.name}`)
            for _, other in before do
                assert(clearOf(place, other.place), `{id} is clear of {other.id} on {screen.name}`)
            end
            table.insert(before, { id = id :: string, place = place })
        end
    end
end)

test("The button for the thing you stand by covers no other", function()
    for _, screen in screens do
        local layout = MenuLayout.compute(screen.width, screen.height, 4, screen.barStart, screen.bar)
        local half = 215 * layout.scale
        local x, up = TouchPlaces.promptOn(screen.width, screen.height, half)
        assert(x - half >= 0 and x + half <= screen.width, `it is on {screen.name}`)
        local jump, fromRight, fromBottom = TouchPlaces.jumpOn(screen.width, screen.height)
        for _, id: TouchPlaces.ButtonId in TouchPlaces.order do
            local place = TouchPlaces.of(id, jump)
            local left = screen.width - fromRight + place.x - place.size / 2
            local top = fromBottom - place.y + place.size / 2
            assert(x + half <= left + 0.01 or up >= top, `clear of {id} on {screen.name}`)
        end
    end
end)

test("A talk leaves the speaker in sight, with every question they have", function()
    for _, id: Dialogue.DialogueId in Dialogue.order do
        local count = #Dialogue.get(id).topics + 1
        for _, screen in screens do
            local fit = TalkLayout.compute(screen.width, screen.height, count)
            local tall = (fit.height + fit.foot) * fit.scale
            -- On phones someone with every question open takes most of the screen.
            local most = if screen.height <= 320 then 0.93 else 0.82
            assert(tall <= screen.height * most, `{id} on {screen.name}: {math.round(tall)} of {screen.height}`)
            assert(fit.width * fit.scale <= screen.width, `{id} fits {screen.name} sideways`)
            assert(fit.rowHeight * fit.scale >= 27, `{screen.name}: a line big enough to press`)
        end
    end
end)

test("What people say fits the room for it", function()
    for _, id: Dialogue.DialogueId in Dialogue.order do
        for _, screen in screens do
            local fit = TalkLayout.compute(screen.width, screen.height, 4)
            -- A letter is about 0.34 of its size wide in Garamond, which Look draws 1.2 times as big.
            local room = fit.width / (21 * fit.letters * 1.2 * 0.34) * fit.saidLines * 0.93
            for _, topic in Dialogue.get(id).topics do
                for _, said in topic.answer do
                    assert(#said <= room, `on {screen.name} {id} says too much at once: {said}`)
                end
            end
        end
    end
end)

TestHelpers.finish("MenuArt")
