--!strict

-- Finds a clear way for a cable to run around furniture, walls, and machines.
-- It searches a coarse grid, treating every solid part near the cable as a box, then pulls the path tight.

local Workspace = game:GetService("Workspace")

type Box = {
	frame: CFrame,
	half: Vector3, -- already grown by the clearance
}

local CELL = 0.4
local CLEARANCE = 0.2 -- from a cable's surface to the things it goes around
local SEARCH_PADDING = 5
local MAX_VISITS = 6000
local GREED = 1.15 -- above 1 searches faster, for a path that may be slightly longer

local CableRoute = {}

local STEPS: { Vector3 } = {}
for x = -1, 1 do
	for y = -1, 1 do
		for z = -1, 1 do
			local axes = math.abs(x) + math.abs(y) + math.abs(z)
			if axes == 1 or axes == 2 then
				table.insert(STEPS, Vector3.new(x, y, z))
			end
		end
	end
end

-- Whether any straight piece of the path passes through something solid.
function CableRoute.IsBlocked(points: { Vector3 }, params: RaycastParams?): boolean
	if not params then
		return false
	end
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		-- A ray can't see a part it starts inside, so look from both ends.
		if Workspace:Raycast(a, b - a, params) or Workspace:Raycast(b, a - b, params) then
			return true
		end
	end
	return false
end

local function getBoxes(a: Vector3, b: Vector3, low: Vector3, high: Vector3, radius: number, params: RaycastParams): { Box }
	local overlap = OverlapParams.new()
	overlap.FilterType = params.FilterType
	overlap.FilterDescendantsInstances = params.FilterDescendantsInstances
	overlap.RespectCanCollide = params.RespectCanCollide

	local boxes: { Box } = {}
	for _, part in Workspace:GetPartBoundsInBox(CFrame.new((low + high) * 0.5), high - low, overlap) do
		-- Plugs sit close to their machine, so give it only as much room as both ends allow.
		local half = part.Size * 0.5
		local room = radius + CLEARANCE
		for _, tip in { a, b } do
			local offset = part.CFrame:PointToObjectSpace(tip):Abs() - half
			room = math.min(room, math.max(offset.X, offset.Y, offset.Z) - 0.01)
		end
		if room > 0 then
			table.insert(boxes, { frame = part.CFrame, half = half + Vector3.one * room })
		end
	end
	return boxes
end

local function isInside(boxes: { Box }, point: Vector3): boolean
	for _, box in boxes do
		local offset, half = box.frame:PointToObjectSpace(point), box.half
		if math.abs(offset.X) < half.X and math.abs(offset.Y) < half.Y and math.abs(offset.Z) < half.Z then
			return true
		end
	end
	return false
end

local function crosses(boxes: { Box }, a: Vector3, b: Vector3): boolean
	for _, box in boxes do
		local from = box.frame:PointToObjectSpace(a)
		local move = box.frame:PointToObjectSpace(b) - from
		local enter, leave = 0, 1
		for _, axis in { { from.X, move.X, box.half.X }, { from.Y, move.Y, box.half.Y }, { from.Z, move.Z, box.half.Z } } do
			local start, delta, half = axis[1], axis[2], axis[3]
			if math.abs(delta) < 1e-6 then
				if math.abs(start) >= half then
					enter = 2
				end
			else
				local t1, t2 = (-half - start) / delta, (half - start) / delta
				enter = math.max(enter, math.min(t1, t2))
				leave = math.min(leave, math.max(t1, t2))
			end
		end
		if enter < leave - 1e-6 then
			return true
		end
	end
	return false
end

-- Skips every corner the cable doesn't need.
local function pullTight(path: { Vector3 }, boxes: { Box }): { Vector3 }
	local result = { path[1] }
	local from = 1
	while from < #path do
		local to = #path
		while to > from + 1 and crosses(boxes, path[from], path[to]) do
			to -= 1
		end
		table.insert(result, path[to])
		from = to
	end
	return result
end

-- Returns the corners of a clear path, including both ends, or nil if there is no way through.
function CableRoute.Find(start: Vector3, finish: Vector3, radius: number, params: RaycastParams): { Vector3 }?
	local padding = Vector3.one * SEARCH_PADDING
	local low, high = start:Min(finish) - padding, start:Max(finish) + padding
	local boxes = getBoxes(start, finish, low, high, radius, params)

	local positions: { [Vector3]: Vector3 } = { [Vector3.zero] = start }
	local costs: { [Vector3]: number } = { [Vector3.zero] = 0 }
	local cameFrom: { [Vector3]: Vector3 } = {}
	local closed: { [Vector3]: boolean } = {} -- visited or solid

	-- A binary heap of cells, cheapest first.
	local heapCells: { Vector3 }, heapScores: { number } = {}, {}
	local function push(cell: Vector3, score: number)
		local index = #heapCells + 1
		while index > 1 do
			local parent = index // 2
			if heapScores[parent] <= score then
				break
			end
			heapCells[index], heapScores[index] = heapCells[parent], heapScores[parent]
			index = parent
		end
		heapCells[index], heapScores[index] = cell, score
	end
	local function pop(): Vector3
		local top = heapCells[1]
		local cell = table.remove(heapCells) :: Vector3
		local score = table.remove(heapScores) :: number
		local count = #heapCells
		if count > 0 then
			local index = 1
			while index * 2 <= count do
				local child = index * 2
				if child < count and heapScores[child + 1] < heapScores[child] then
					child += 1
				end
				if heapScores[child] >= score then
					break
				end
				heapCells[index], heapScores[index] = heapCells[child], heapScores[child]
				index = child
			end
			heapCells[index], heapScores[index] = cell, score
		end
		return top
	end

	push(Vector3.zero, 0)
	local visits = 0
	while #heapCells > 0 and visits < MAX_VISITS do
		local cell = pop()
		if closed[cell] then
			continue
		end
		closed[cell] = true
		visits += 1
		local position = positions[cell]
		if (finish - position).Magnitude <= CELL * 1.5 and not crosses(boxes, position, finish) then
			local path = { finish }
			local current: Vector3? = cell
			while current do
				table.insert(path, 1, positions[current])
				current = cameFrom[current]
			end
			return pullTight(path, boxes)
		end
		for _, step in STEPS do
			local nextCell = cell + step
			if closed[nextCell] then
				continue
			end
			local known = positions[nextCell]
			local nextPosition = known or start + nextCell * CELL
			if not known then
				if nextPosition:Max(high) ~= high or nextPosition:Min(low) ~= low or isInside(boxes, nextPosition) then
					closed[nextCell] = true
					continue
				end
				positions[nextCell] = nextPosition
			end
			local cost = costs[cell] + step.Magnitude * CELL
			if cost < (costs[nextCell] or math.huge) then
				costs[nextCell] = cost
				cameFrom[nextCell] = cell
				push(nextCell, cost + (finish - nextPosition).Magnitude * GREED)
			end
		end
	end
	return nil
end

return CableRoute
