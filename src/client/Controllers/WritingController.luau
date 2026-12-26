--!strict

--[[
    The old writing that only Echo can read (GDD "Lost Knowledge", Shared/Config/Writings):
    draws it in light on the ground, only on the screen of a player who has Echo, and lets
    them read it.

    It writes itself, stroke by stroke, as you come near, and goes out again when you leave.
    What you haven't read is gold, and what you have is pale. Reading it shows her words on a
    card (EchoCard); the server keeps count (WritingService).

    The marks in the world (tag "EchoWriting") say where it is. Each stroke is laid on whatever
    is really there by a ray from above, so it follows the ground; and if something stands on
    the spot, the whole of it is laid beside it instead.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local OldWriting = require(Shared:WaitForChild("World"):WaitForChild("OldWriting"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Writings = require(Shared:WaitForChild("Config"):WaitForChild("Writings"))

local Cinematic = require(script.Parent.Cinematic)
local EchoCard = require(script.Parent.EchoCard)
local EchoFollow = require(script.Parent.EchoFollow)
local StateController = require(script.Parent.StateController)

local TAG = "EchoWriting"
local GOLD, PALE = Color3.fromHex("#FFC75E"), Color3.fromHex("#9FF5E6")
-- Studs: laid out this near, writes itself this near, goes out this far off, read this near,
-- and the card closes this far off.
local LAID, WRITES, GOES, READ, LEAVES = 50, 28, 36, 10, 20
-- Seconds it takes to write itself, and to go out; and strokes being written at once.
local WRITING_SECONDS, GOING_SECONDS, AT_ONCE = 2.2, 0.8, 6
-- How thick a stroke is, and how high it lies (studs); and how big all of it is, unless the mark
-- has a "Scale" of its own, and where there is no room for that.
local THICK, HIGH = 0.09, 0.05
local BIG, SMALL = 1.8, 1.2
-- Rays go down from this high to this deep, seen from the mark. The ground under the writing may
-- rise or fall this much, and slope this much (the up of its normal), at most of the places
-- looked at.
local OVER, UNDER, EVEN, LEVEL, MOST = 6, 6, 0.3, 0.9, 0.75
-- Where to look for room if something stands on the spot: so far off, in so many directions.
local ELSEWHERE, WAYS = { 3, 5.5, 8 }, 8
local READ_CLEAR, NEW_CLEAR = 0.45, 0.08
local BREATHES = 0.1
local CARD_STAYS = 40

local WritingController = {}

type Written = {
    id: Writings.WritingId,
    mark: BasePart,
    middle: CFrame,
    thick: number,
    folder: Folder,
    parts: { BasePart },
    -- Where each stroke begins and how long it is, so that it can grow from there.
    starts: { CFrame },
    longs: { number },
    anchor: BasePart,
    prompt: ProximityPrompt,
    -- How much of it is written, and how much it has gone out (0 to 1).
    share: number,
    out: number,
    drawnAt: number,
    -- Whether its place was looked at once more, just before it began to write itself.
    checked: boolean,
}

local written: { [BasePart]: Written } = {}
local home: Folder? = nil
local readRemote: RemoteEvent? = nil
local reading: Vector3? = nil

local function rootPosition(): Vector3?
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    return if root ~= nil and root:IsA("BasePart") then root.Position else nil
end

local function idOf(mark: Instance): Writings.WritingId?
    local id = mark:GetAttribute("WritingId")
    return if Writings.isWritingId(id) then id :: Writings.WritingId else nil
end

local function shown(id: Writings.WritingId): boolean
    local state = StateController.get()
    return state ~= nil and Writings.isShown(state.flags, id)
end

local function isRead(id: Writings.WritingId): boolean
    local state = StateController.get()
    return state ~= nil and Writings.isRead(state.flags, id)
end

local function rays(): RaycastParams
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local out: { Instance } = {}
    for _, player in Players:GetPlayers() do
        local character = player.Character
        if character ~= nil then
            table.insert(out, character)
        end
    end
    for _, enemy in CollectionService:GetTagged("Enemy") do
        table.insert(out, enemy)
    end
    if home ~= nil then
        table.insert(out, home)
    end
    params.FilterDescendantsInstances = out
    params.IgnoreWater = true
    -- What you can walk through is no ground (plants, signs, light).
    params.RespectCanCollide = true
    return params
end

-- The ground under a point of the writing: `x` to the right and `y` up the page.
local function groundAt(middle: CFrame, x: number, y: number, params: RaycastParams): RaycastResult?
    return workspace:Raycast(middle * Vector3.new(x, OVER, -y), Vector3.new(0, -(OVER + UNDER), 0), params)
end

-- How high the ground lies under all of it, or nil if there is no room for it here: it needs
-- level ground, with nothing standing on it. (A few rays may go down between two planks.)
local function levelAt(middle: CFrame, scale: number, params: RaycastParams): number?
    local heights: { number } = {}
    local looked = 0
    for _, across in { -1, -0.5, 0, 0.5, 1 } do
        for _, up in { -1, -0.4, 0.2, 0.6, 1 } do
            looked += 1
            local x, y = across * OldWriting.HalfWide * scale, up * OldWriting.HalfDeep * scale
            local hit = groundAt(middle, x, y, params)
            if hit ~= nil and hit.Normal.Y >= LEVEL then
                table.insert(heights, hit.Position.Y)
            end
        end
    end
    if #heights == 0 then
        return nil
    end
    table.sort(heights)
    local level = heights[math.ceil(#heights / 2)]
    local even = 0
    for _, height in heights do
        if math.abs(height - level) < EVEN then
            even += 1
        end
    end
    return if even >= looked * MOST then level else nil
end

-- Where it goes and how big it is: on its mark, or as near to it as there is room. Nil while the
-- ground has not reached this screen yet.
local function findRoom(mark: BasePart, params: RaycastParams): (CFrame?, number)
    local middle = mark.CFrame
    local wanted = mark:GetAttribute("Scale")
    local big = if type(wanted) == "number" then wanted else BIG
    local function on(place: CFrame, scale: number): CFrame?
        local level = levelAt(place, scale, params)
        return if level ~= nil then place + Vector3.yAxis * (level - place.Position.Y) else nil
    end
    for _, scale in { big, math.min(big, SMALL) } do
        local here = on(middle, scale)
        if here ~= nil then
            return here, scale
        end
        for _, far in ELSEWHERE do
            for way = 0, WAYS - 1 do
                local angle = way * 2 * math.pi / WAYS
                local there = on(middle * CFrame.new(math.sin(angle) * far, 0, math.cos(angle) * far), scale)
                if there ~= nil then
                    return there, scale
                end
            end
        end
    end
    -- No room anywhere: small on its mark after all, whatever that looks like.
    local below = groundAt(middle, 0, 0, params)
    local floor = if below ~= nil then middle + Vector3.yAxis * (below.Position.Y - middle.Position.Y) else nil
    return floor, math.min(big, SMALL)
end

local function seedOf(id: Writings.WritingId): number
    for i, writing in Writings.all do
        if writing.id == id then
            return i
        end
    end
    return 1
end

local function read(id: Writings.WritingId, at: Vector3)
    local writing = Writings.get(id)
    local state = StateController.get()
    local count = if state ~= nil then Writings.count(state.flags) else 0
    local isNew = not isRead(id)
    if isNew then
        count += 1
        if readRemote ~= nil then
            readRemote:FireServer(id)
        end
    end
    EchoFollow.greet()
    local lines: { EchoCard.Line } = {}
    for _, line in writing.lines do
        table.insert(lines, { text = line })
    end
    local footer = `{count} of {Writings.total}` .. (if isNew then `  ·  +{writing.xp} XP` else "")
    if isNew and count == Writings.total - 1 then
        footer ..= "  ·  Something new has shown itself where Echo slept."
    end
    reading = at
    EchoCard.show({
        heading = `Old writing  ·  {writing.place}`,
        title = writing.title,
        lines = lines,
        footer = footer,
        handwritten = true,
        stays = CARD_STAYS,
        closed = function()
            reading = nil
        end,
    })
end

-- Only looked at: nothing hits it, and it hits nothing.
local function quiet(part: BasePart)
    part.Anchored = true
    part.CanCollide = false
    part.CanTouch = false
    part.CanQuery = false
    part.CastShadow = false
end

local function lay(mark: BasePart, id: Writings.WritingId): Written?
    local params = rays()
    local middle, scale = findRoom(mark, params)
    if middle == nil then
        return nil
    end
    local level, thick = middle.Position.Y, THICK * scale
    local folder = Instance.new("Folder")
    folder.Name = id
    local parts: { BasePart }, starts: { CFrame }, longs: { number } = {}, {}, {}
    for _, stroke in OldWriting.strokes(seedOf(id)) do
        local x, y = (stroke.x1 + stroke.x2) / 2 * scale, (stroke.y1 + stroke.y2) / 2 * scale
        local at, up = middle * Vector3.new(x, 0, -y), Vector3.yAxis
        local hit = groundAt(middle, x, y, params)
        -- (Over a gap between two planks it goes straight across.)
        if hit ~= nil and math.abs(hit.Position.Y - level) < EVEN then
            at, up = hit.Position, hit.Normal
        end
        local dx, dy = (stroke.x2 - stroke.x1) * scale, (stroke.y2 - stroke.y1) * scale
        local long = math.sqrt(dx * dx + dy * dy)
        local along = middle:VectorToWorldSpace(Vector3.new(dx, 0, -dy))
        along = (along - up * along:Dot(up)).Unit
        local frame = CFrame.fromMatrix(at + up * HIGH, along, up)
        local part = Instance.new("Part")
        part.Name = "Stroke"
        quiet(part)
        part.Material = Enum.Material.Neon
        part.Transparency = 1
        part.Size = Vector3.new(thick, thick * 0.5, thick)
        part.CFrame = frame
        part.Parent = folder
        table.insert(parts, part)
        table.insert(starts, frame * CFrame.new(-long / 2, 0, 0))
        table.insert(longs, long)
    end
    local anchor = Instance.new("Part")
    anchor.Name = "Here"
    quiet(anchor)
    anchor.Transparency = 1
    anchor.Size = Vector3.one
    anchor.CFrame = CFrame.new(middle.Position + Vector3.yAxis * 1.2)
    anchor.Parent = folder
    local lamp = Instance.new("PointLight")
    lamp.Range = 13
    lamp.Brightness = 0
    lamp.Shadows = false
    lamp.Parent = anchor
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "ReadPrompt"
    prompt.ActionText = "Read"
    prompt.ObjectText = "Old writing"
    prompt.MaxActivationDistance = READ
    prompt.RequiresLineOfSight = false
    prompt.Enabled = false
    prompt.Triggered:Connect(function()
        read(id, anchor.Position)
    end)
    prompt.Parent = anchor
    folder.Parent = home
    local piece: Written = {
        id = id,
        mark = mark,
        middle = middle,
        thick = thick,
        folder = folder,
        parts = parts,
        starts = starts,
        longs = longs,
        anchor = anchor,
        prompt = prompt,
        share = 0,
        out = 1,
        drawnAt = 0,
        checked = false,
    }
    return piece
end

local function remove(mark: BasePart)
    local now = written[mark]
    if now ~= nil then
        written[mark] = nil
        now.folder:Destroy()
    end
end

local function draw(piece: Written, clock: number)
    local old = isRead(piece.id)
    local color = if old then PALE else GOLD
    local clear = if old then READ_CLEAR else NEW_CLEAR
    local drawn = piece.share * (#piece.parts + AT_ONCE)
    for i, part in piece.parts do
        local k = math.clamp((drawn - i) / AT_ONCE, 0, 1)
        if k <= 0 or piece.out >= 1 then
            part.Transparency = 1
            continue
        end
        local long = piece.longs[i] * k
        part.Size = Vector3.new(long + piece.thick * 0.6, piece.thick * 0.5, piece.thick)
        part.CFrame = piece.starts[i] * CFrame.new(long / 2, 0, 0)
        part.Color = color
        -- Breathing, very slightly, like something kept alight.
        local breath = 0.05 * math.sin(clock * 1.7 + i * 0.05)
        part.Transparency = math.clamp(clear + breath + (1 - clear) * piece.out, 0, 1)
    end
    local lamp = piece.anchor:FindFirstChildOfClass("PointLight")
    if lamp ~= nil then
        lamp.Color = color
        lamp.Brightness = (if old then 0.35 else 0.9) * piece.share * (1 - piece.out)
    end
end

-- Whether it still lies where it should: a floor may have reached this screen after the ground
-- under it did.
local function isInPlace(piece: Written): boolean
    local middle = findRoom(piece.mark, rays())
    return middle ~= nil and (middle.Position - piece.middle.Position).Magnitude < 0.1
end

local function update(piece: Written, away: number, dt: number)
    local wanted = away < (if piece.share > 0 and piece.out < 1 then GOES else WRITES)
    if wanted and not piece.checked then
        piece.checked = true
        if not isInPlace(piece) then
            -- (It is laid again within half a second.)
            remove(piece.mark)
            return
        end
    end
    local before, outBefore = piece.share, piece.out
    if wanted then
        piece.share = math.min(piece.share + dt / WRITING_SECONDS, 1)
        piece.out = math.max(piece.out - dt / (GOING_SECONDS / 2), 0)
    else
        piece.out = math.min(piece.out + dt / GOING_SECONDS, 1)
        if piece.out >= 1 then
            piece.share = 0
        end
    end
    -- Once it is all there it only breathes, and that doesn't need every frame.
    local clock = os.clock()
    local still = piece.share == before and piece.out == outBefore
    if (piece.out < 1 or outBefore < 1) and (not still or clock - piece.drawnAt > BREATHES) then
        piece.drawnAt = clock
        draw(piece, clock)
    end
    local readable = wanted and piece.share > 0.6 and not Cinematic.isPlaying() and not EchoCard.isOpen()
    if piece.prompt.Enabled ~= readable then
        piece.prompt.Enabled = readable
    end
end

-- Where this piece of writing really lies.
function WritingController.placeOf(mark: BasePart): Vector3
    local piece = written[mark]
    return if piece ~= nil then piece.anchor.Position else mark.Position
end

function WritingController.start(remotes: Folder)
    readRemote = remotes:WaitForChild(Remotes.ReadWriting) :: RemoteEvent
    local folder = Instance.new("Folder")
    folder.Name = "OldWriting"
    folder.Parent = workspace
    home = folder

    -- Now and then: what there is to lay out, and what to take away.
    task.spawn(function()
        while true do
            task.wait(0.5)
            local from = rootPosition()
            if from == nil then
                continue
            end
            for _, mark in CollectionService:GetTagged(TAG) do
                local id: Writings.WritingId? = idOf(mark)
                if id == nil or not mark:IsA("BasePart") then
                    continue
                end
                local near = (mark.Position - from).Magnitude < LAID and shown(id)
                if near and written[mark] == nil then
                    local piece = lay(mark, id)
                    if piece ~= nil then
                        written[mark] = piece
                    end
                elseif not near then
                    remove(mark)
                end
            end
        end
    end)
    CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(mark: Instance)
        if mark:IsA("BasePart") then
            remove(mark)
        end
    end)

    RunService.Heartbeat:Connect(function(dt: number)
        local from = rootPosition()
        if from == nil then
            return
        end
        for _, piece in written do
            update(piece, (piece.anchor.Position - from).Magnitude, dt)
        end
        local at = reading
        if at ~= nil and (at - from).Magnitude > LEAVES then
            EchoCard.close()
        end
    end)
end

return WritingController
