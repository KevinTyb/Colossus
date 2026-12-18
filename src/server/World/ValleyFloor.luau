--!strict

--[[
    The valley floor: one layer of Terrain voxels, painted in materials column by column
    and then written in one go.

    Roblox draws a voxel's surface 4 x (occupancy - 0.5) studs above the voxel's top
    (measured in a playtest, 18 Dec 2026): a full layer from y -4 to 0 shows its top at
    y +2, which buried every path, floor and prop placed at y 0. So the floor is one layer
    written half full: its surface sits at y 0 and its underside at y -4.

    Painting only changes which material each 4 x 4 stud column gets, never how full it
    is, so paints can overlap in any order and the ground stays level. Terrain Fill calls
    round a part-full voxel up to full, so nothing may paint the floor with them later. The painting is
    plain data (cells hold any value, a material in the game and a string in the tests);
    `ValleyFloor.write` is the only part that touches Terrain.
]]

local ValleyFloor = {}

ValleyFloor.Voxel = 4
-- How full the floor's voxel layer (y -4 to 0) is, so its visible surface sits at y 0.
ValleyFloor.TopOccupancy = 0.5
-- The floor's top voxel layer runs from this height up to 0.
ValleyFloor.Bottom = -4

export type Floor<M> = {
    -- The world X and Z of the first column's corner.
    minX: number,
    minZ: number,
    -- Columns along X and Z.
    nx: number,
    nz: number,
    -- One value per column, row by row along X: index = (iz - 1) * nx + ix.
    cells: { M },
}

-- A floor covering `size` (X and Z) around `centre`, out to whole voxels, all `base`.
function ValleyFloor.new<M>(centreX: number, centreZ: number, sizeX: number, sizeZ: number, base: M): Floor<M>
    local voxel = ValleyFloor.Voxel
    local minX = math.floor((centreX - sizeX / 2) / voxel) * voxel
    local minZ = math.floor((centreZ - sizeZ / 2) / voxel) * voxel
    local maxX = math.ceil((centreX + sizeX / 2) / voxel) * voxel
    local maxZ = math.ceil((centreZ + sizeZ / 2) / voxel) * voxel
    local nx, nz = (maxX - minX) // voxel, (maxZ - minZ) // voxel
    local cells = table.create(nx * nz, base)
    return { minX = minX, minZ = minZ, nx = nx, nz = nz, cells = cells }
end

-- The column (ix, iz) holding world point (x, z), or nil off the floor.
local function columnAt<M>(floor: Floor<M>, x: number, z: number): (number?, number?)
    local ix = math.floor((x - floor.minX) / ValleyFloor.Voxel) + 1
    local iz = math.floor((z - floor.minZ) / ValleyFloor.Voxel) + 1
    if ix < 1 or iz < 1 or ix > floor.nx or iz > floor.nz then
        return nil, nil
    end
    return ix, iz
end

-- The world X and Z of a column's centre.
local function centreOf<M>(floor: Floor<M>, ix: number, iz: number): (number, number)
    local voxel = ValleyFloor.Voxel
    return floor.minX + (ix - 0.5) * voxel, floor.minZ + (iz - 0.5) * voxel
end

-- The value of the column under world point (x, z), or nil off the floor.
function ValleyFloor.at<M>(floor: Floor<M>, x: number, z: number): M?
    local ix, iz = columnAt(floor, x, z)
    if ix == nil or iz == nil then
        return nil
    end
    return floor.cells[(iz - 1) * floor.nx + ix]
end

--[[
    Paints every column whose centre lies inside the box from (x0, z0) to (x1, z1) and
    passes `inside(x, z)` (column centre in world studs).
]]
local function paintWhere<M>(
    floor: Floor<M>,
    x0: number,
    z0: number,
    x1: number,
    z1: number,
    value: M,
    inside: (x: number, z: number) -> boolean
)
    local voxel = ValleyFloor.Voxel
    local ix0 = math.max(1, math.floor((x0 - floor.minX) / voxel) + 1)
    local iz0 = math.max(1, math.floor((z0 - floor.minZ) / voxel) + 1)
    local ix1 = math.min(floor.nx, math.floor((x1 - floor.minX) / voxel) + 1)
    local iz1 = math.min(floor.nz, math.floor((z1 - floor.minZ) / voxel) + 1)
    for iz = iz0, iz1 do
        for ix = ix0, ix1 do
            local x, z = centreOf(floor, ix, iz)
            if inside(x, z) then
                floor.cells[(iz - 1) * floor.nx + ix] = value
            end
        end
    end
end

-- Paints a disc of `radius` studs round (x, z).
function ValleyFloor.disc<M>(floor: Floor<M>, x: number, z: number, radius: number, value: M)
    local r2 = radius * radius
    paintWhere(floor, x - radius, z - radius, x + radius, z + radius, value, function(cx, cz)
        local dx, dz = cx - x, cz - z
        return dx * dx + dz * dz <= r2
    end)
end

-- Paints a band `radius` studs either side of the straight line from (x0, z0) to (x1, z1), round at the ends.
function ValleyFloor.lane<M>(floor: Floor<M>, x0: number, z0: number, x1: number, z1: number, radius: number, value: M)
    local dx, dz = x1 - x0, z1 - z0
    local length2 = dx * dx + dz * dz
    local r2 = radius * radius
    paintWhere(
        floor,
        math.min(x0, x1) - radius,
        math.min(z0, z1) - radius,
        math.max(x0, x1) + radius,
        math.max(z0, z1) + radius,
        value,
        function(cx, cz)
            local t = if length2 > 0 then math.clamp(((cx - x0) * dx + (cz - z0) * dz) / length2, 0, 1) else 0
            local px, pz = x0 + dx * t - cx, z0 + dz * t - cz
            return px * px + pz * pz <= r2
        end
    )
end

--[[
    Paints a rectangle `sizeX` by `sizeZ` centred on (x, z), turned `angle` radians about
    the vertical (positive turns +X towards -Z, as CFrame.Angles(0, angle, 0) does).
]]
function ValleyFloor.rect<M>(floor: Floor<M>, x: number, z: number, sizeX: number, sizeZ: number, angle: number, value: M)
    local c, s = math.cos(angle), math.sin(angle)
    local halfX, halfZ = sizeX / 2, sizeZ / 2
    local reach = math.sqrt(halfX * halfX + halfZ * halfZ)
    paintWhere(floor, x - reach, z - reach, x + reach, z + reach, value, function(cx, cz)
        local dx, dz = cx - x, cz - z
        -- Into the rectangle's own axes (undo the turn).
        local localX = dx * c - dz * s
        local localZ = dx * s + dz * c
        return math.abs(localX) <= halfX and math.abs(localZ) <= halfZ
    end)
end

--[[
    Writes the floor into the Terrain as one voxel layer from `Bottom` to 0. Columns
    painted Air are left empty (holes such as the Caverns shaft).
]]
function ValleyFloor.write(floor: Floor<Enum.Material>)
    local voxel = ValleyFloor.Voxel
    local materials: { { { Enum.Material } } } = table.create(floor.nx)
    local occupancies: { { { number } } } = table.create(floor.nx)
    for ix = 1, floor.nx do
        local materialColumn: { { Enum.Material } } = { table.create(floor.nz) }
        local occupancyColumn: { { number } } = { table.create(floor.nz) }
        for iz = 1, floor.nz do
            local material = floor.cells[(iz - 1) * floor.nx + ix]
            materialColumn[1][iz] = material
            occupancyColumn[1][iz] = if material == Enum.Material.Air then 0 else ValleyFloor.TopOccupancy
        end
        materials[ix] = materialColumn
        occupancies[ix] = occupancyColumn
    end
    local region = Region3.new(
        Vector3.new(floor.minX, ValleyFloor.Bottom, floor.minZ),
        Vector3.new(floor.minX + floor.nx * voxel, ValleyFloor.Bottom + voxel, floor.minZ + floor.nz * voxel)
    )
    workspace.Terrain:WriteVoxels(region, voxel, materials, occupancies)
end

return ValleyFloor
