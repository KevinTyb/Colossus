--!strict

--[[
    The Salvager's bit of life, on this player's own screen (server World/SalvagerBoat): his
    head follows you, he waves his brass arm and calls something out as you walk up, and he has
    a word when you take a job. When he pays you or you buy something he rings the bell. What he
    says and how he moves is in Config/Salvager.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Expeditions = require(Config:WaitForChild("Expeditions"))
local Salvager = require(Config:WaitForChild("Salvager"))
local Sfx = require(Config:WaitForChild("Sfx"))
local WeeklyGoods = require(Shared:WaitForChild("Expeditions"):WaitForChild("WeeklyGoods"))

local ExpeditionDay = require(script.Parent.ExpeditionDay)
local Look = require(script.Parent.Look)
local Screens = require(script.Parent.Screens)
local SoundPlayer = require(script.Parent.SoundPlayer)
local StateController = require(script.Parent.StateController)
local UiScale = require(script.Parent.UiScale)

type TemplateId = Expeditions.TemplateId
type Status = Salvager.JobStatus

-- Further from the camera than this he stands still.
local MOVES_WITHIN = 120
-- How quickly his head follows: higher is quicker.
local FOLLOWS = 3.2
-- A word waits until the menu has closed, and then this long.
local AFTER_MENU = 0.35
local FADE = 0.25
-- How often he looks whether a new day has brought new papers.
local PAPERS_EVERY = 5

-- A piece that turns round a joint. `rest` is where it is when it isn't turned.
type Piece = { part: BasePart, joint: CFrame, rest: CFrame }
type Him = { body: BasePart, head: Piece, arm: Piece, bell: Piece }
-- The paper of each job (in the order of the jobs) on the board behind him.
type Papers = { [TemplateId]: BasePart }

local SalvagerController = {}

local him: Him? = nil
local papers: Papers = {}
local yaw, nod = 0, 0
local wavedAt, rangAt = -math.huge, -math.huge
local calledAt = -math.huge
local wasNear = false
-- The newest thing he says: an older one steps aside for it.
local saying = 0
local seen: { [TemplateId]: Status } = {}
-- How many colours they owned when the state last changed.
local ownedBefore: number? = nil
local seenDay = -1

local function turn(piece: Piece, by: CFrame)
    piece.part.CFrame = piece.joint * by * piece.joint:Inverse() * piece.rest
end

local function bubble(head: BasePart, line: string): (BillboardGui, TextLabel)
    local k = UiScale.now()
    local board = Instance.new("BillboardGui")
    board.Name = "SalvagerSays"
    board.ResetOnSpawn = false
    board.Adornee = head
    board.Size = UDim2.fromOffset(330 * k, 84 * k)
    board.StudsOffsetWorldSpace = Vector3.new(0, 1.6, 0)
    board.SizeOffset = Vector2.new(0, 0.5)
    board.AlwaysOnTop = true
    board.LightInfluence = 0
    board.MaxDistance = 60
    local label = Look.floating(board, line, 20 * k, Look.Ink)
    label.TextWrapped = true
    label.TextYAlignment = Enum.TextYAlignment.Bottom
    board.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    return board, label
end

-- Says it over his head, once no menu or scene covers the screen.
local function say(line: string)
    saying += 1
    local mine = saying
    task.spawn(function()
        while Screens.isCovered() do
            task.wait(0.1)
        end
        task.wait(AFTER_MENU)
        local he = him
        if he == nil or mine ~= saying then
            return
        end
        local board, label = bubble(he.head.part, line)
        local began = os.clock()
        local lasts = Salvager.secondsFor(line)
        while os.clock() - began < lasts and mine == saying and not Screens.isCovered() do
            local at = os.clock() - began
            local shown = math.clamp(math.min(at, lasts - at) / FADE, 0, 1)
            label.TextTransparency = 1 - shown
            label.TextStrokeTransparency = 1 - shown * 0.75
            task.wait()
        end
        board:Destroy()
    end)
end

local function statuses(): { Status }
    local list: { Status } = {}
    for _, id: TemplateId in Expeditions.order do
        local view = ExpeditionDay.view(id)
        if view ~= nil then
            table.insert(list, view.status)
        end
    end
    return list
end

local function callOut()
    wavedAt = os.clock()
    calledAt = os.clock()
    say(Salvager.pick(Salvager.met[Salvager.moodOf(ExpeditionDay.isUnlocked(), statuses())], ExpeditionDay.today()))
end

-- A paper hangs there until its job is paid.
local function hangPapers()
    for _, id: TemplateId in Expeditions.order do
        local paper: BasePart? = papers[id]
        if paper ~= nil then
            local view = ExpeditionDay.view(id)
            paper.Transparency = if view ~= nil and view.status ~= "Paid" then 0 else 1
        end
    end
end

local function ring()
    rangAt = os.clock()
    local he = him
    if he ~= nil then
        SoundPlayer.play(Sfx.salvagerBell, he.bell.part)
    end
end

-- A job just taken, or one just paid, or something bought: he has a word about it.
local function watchJobs()
    local state = StateController.get()
    if state == nil then
        return
    end
    hangPapers()
    local day = ExpeditionDay.today()
    local owned = #WeeklyGoods.ownedColours(state.goods)
    if ownedBefore ~= nil and owned > ownedBefore then
        say(Salvager.pick(Salvager.sold, owned))
        ring()
    end
    ownedBefore = owned
    for _, id: TemplateId in Expeditions.order do
        local view = ExpeditionDay.view(id)
        if view == nil then
            continue
        end
        local before: Status? = seen[id]
        local now: Status = view.status
        seen[id] = now
        if before == nil or seenDay ~= day then
            continue
        elseif before == "New" and now == "Taken" then
            say(Salvager.pick(Salvager.taken[id], day))
        elseif before == "Ready" and now ~= "Ready" then
            say(Salvager.pick(Salvager.paid, day))
            ring()
        end
        -- (No greeting on top of that when you come back in a moment.)
        calledAt = os.clock()
    end
    seenDay = day
end

local function rootPosition(): Vector3?
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    return if root ~= nil and root:IsA("BasePart") then root.Position else nil
end

local function step(seconds: number)
    local he, camera = him, workspace.CurrentCamera
    if he == nil or camera == nil or he.body.Parent == nil then
        return
    end
    if (camera.CFrame.Position - he.body.Position).Magnitude > MOVES_WITHIN then
        return
    end
    local now = os.clock()
    local wantYaw, wantNod = 0, 0
    local position = rootPosition()
    if position ~= nil then
        -- To you, as he sees it: ahead is -Z.
        local there = he.head.joint:PointToObjectSpace(position + Vector3.yAxis * 1.5)
        local away = there.Magnitude
        if away <= Salvager.SeesAt and there.Z < 0 then
            wantYaw = math.clamp(math.deg(math.atan2(-there.X, -there.Z)), -Salvager.HeadTurn, Salvager.HeadTurn)
            wantNod = math.clamp(math.deg(math.asin(there.Y / away)), -Salvager.HeadNod, Salvager.HeadNod)
        end
        local isNear = away <= Salvager.CallsAt
        if isNear and not wasNear and now - calledAt > Salvager.CallsAgain and not Screens.isCovered() then
            callOut()
        end
        wasNear = isNear
    end
    local share = 1 - math.exp(-FOLLOWS * seconds)
    yaw += (wantYaw - yaw) * share
    nod += (wantNod - nod) * share
    -- He is never quite still: a slow breath in the head and the arm.
    local breath = math.sin(now * 1.3)
    turn(he.head, CFrame.Angles(math.rad(nod + breath * 0.8), math.rad(yaw), math.rad(math.sin(now * 0.6) * 1.2)))
    turn(
        he.arm,
        CFrame.Angles(math.rad(breath * 1.6), 0, math.rad(Salvager.wave(now - wavedAt) + math.sin(now * 0.8) * 2))
    )
    turn(he.bell, CFrame.Angles(0, 0, math.rad(Salvager.bell(now - rangAt))))
end

local function piece(body: BasePart, name: string, attribute: string, facing: Vector3): Piece?
    local parent = body.Parent
    local part = if parent ~= nil then parent:WaitForChild(name, 15) else nil
    local at = body:GetAttribute(attribute)
    if part == nil or not part:IsA("BasePart") or typeof(at) ~= "Vector3" then
        return nil
    end
    return { part = part, joint = CFrame.lookAt(at, at + facing), rest = part.CFrame }
end

local function setUp(body: Instance)
    if not body:IsA("BasePart") then
        return
    end
    local facing = body:GetAttribute("Facing")
    if typeof(facing) ~= "Vector3" then
        return
    end
    local head = piece(body, "Head", "Neck", facing)
    local arm = piece(body, "Arm", "Elbow", facing)
    local bell = piece(body, "Bell", "Hook", facing)
    if head ~= nil and arm ~= nil and bell ~= nil then
        him = { body = body, head = head, arm = arm, bell = bell }
    end
    local parent = body.Parent
    for index, id: TemplateId in Expeditions.order do
        local paper = if parent ~= nil then parent:WaitForChild(`Paper{index}`, 5) else nil
        if paper ~= nil and paper:IsA("BasePart") then
            papers[id] = paper
        end
    end
    hangPapers()
end

function SalvagerController.start()
    for _, body in CollectionService:GetTagged("Salvager") do
        task.spawn(setUp, body)
    end
    CollectionService:GetInstanceAddedSignal("Salvager"):Connect(setUp)
    StateController.subscribe(watchJobs)
    RunService.RenderStepped:Connect(step)
    task.spawn(function()
        while true do
            task.wait(PAPERS_EVERY)
            hangPapers()
        end
    end)
end

return SalvagerController
