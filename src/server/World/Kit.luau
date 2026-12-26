--!strict

--[[
    Props from the final art kits imported from Blender into ServerStorage.Art
    (for example Art.GroveKit, holding MeshParts named VV_Prop_Tree_A and so on).

    Every kit prop's pivot is its bottom centre with no rotation, front along +Z.
    Kit.place clones a prop, stands its pivot on a ground point and can scale it.
    It returns nil when the place has no such prop, so the greybox builder keeps
    its placeholder part.
]]

local ServerStorage = game:GetService("ServerStorage")

local Kit = {}

local function findProp(kitName: string, propName: string): BasePart?
    local art = ServerStorage:FindFirstChild("Art")
    local kit = if art ~= nil then art:FindFirstChild(kitName) else nil
    local prop = if kit ~= nil then kit:FindFirstChild(propName, true) else nil
    if prop ~= nil and prop:IsA("BasePart") then
        return prop
    end
    return nil
end

-- True if the place has this prop.
function Kit.has(kitName: string, propName: string): boolean
    return findProp(kitName, propName) ~= nil
end

-- The names of every prop in the kit that start with `prefix`, sorted (empty if none).
function Kit.findAll(kitName: string, prefix: string): { string }
    local names: { string } = {}
    local art = ServerStorage:FindFirstChild("Art")
    local kit = if art ~= nil then art:FindFirstChild(kitName) else nil
    if kit == nil then
        return names
    end
    for _, descendant in kit:GetDescendants() do
        if descendant:IsA("BasePart") and string.sub(descendant.Name, 1, #prefix) == prefix then
            if not table.find(names, descendant.Name) then
                table.insert(names, descendant.Name)
            end
        end
    end
    table.sort(names)
    return names
end

-- The first prop in the kit whose name starts with `prefix`, or nil.
function Kit.first(kitName: string, prefix: string): string?
    return Kit.findAll(kitName, prefix)[1]
end

-- The prop's size in the art, or nil.
function Kit.size(kitName: string, propName: string): Vector3?
    local prop = findProp(kitName, propName)
    return if prop ~= nil then prop.Size else nil
end

-- Where the middle of the prop is from its pivot, or nil.
function Kit.middle(kitName: string, propName: string): Vector3?
    local prop = findProp(kitName, propName)
    return if prop ~= nil then -prop.PivotOffset.Position else nil
end

--[[
    Places a copy of the prop with its bottom centre at `ground` (a CFrame whose
    position is on the ground; its rotation turns the prop). `scale` stretches the
    prop per axis (1 = art size). Returns the anchored part, or nil.
]]
function Kit.place(
    kitName: string,
    propName: string,
    name: string,
    ground: CFrame,
    scale: Vector3?,
    parent: Instance
): BasePart?
    local prop = findProp(kitName, propName)
    if prop == nil then
        return nil
    end
    local part = prop:Clone()
    local factor = scale or Vector3.one
    -- The importer can bake a tilt into pivots: keep the pivot position, drop its rotation.
    local pivotOffset = part.PivotOffset.Position * factor
    part.Size = part.Size * factor
    part.PivotOffset = CFrame.new(pivotOffset)
    part.Name = name
    part.Anchored = true
    part.CFrame = ground * CFrame.new(-pivotOffset)
    part.Parent = parent
    return part
end

return Kit
