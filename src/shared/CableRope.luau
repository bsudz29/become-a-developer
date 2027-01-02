--!strict

-- A small rope simulation, so cables hang from their plugs, drop to the floor, and lie in loose curves.
-- The server settles one when a cable is plugged in. The client steps one live while a cable is held.

local Workspace = game:GetService("Workspace")

local CableGeometry = require(script.Parent.CableGeometry)
local CableRoute = require(script.Parent.CableRoute)

local CableRope = {}

export type Rope = {
	positions: { Vector3 },
	previous: { Vector3 },
	spacing: number,
	radius: number,
	detour: number, -- extra length needed to go around things
	surfaceParams: RaycastParams?,
}

local NODE_SPACING = 0.28
local STRAIGHT_LENGTH = 0.12 -- how far the cable keeps the plug's direction
local MIN_NODES = 14
local MAX_NODES = 80
local GRAVITY = Vector3.new(0, -0.014, 0)
local AIR_DAMPING = 0.92
local FLOOR_FRICTION = 0.35
local CONSTRAINT_PASSES = 9
-- Nodes this many apart are pushed to at least this share of their straight distance.
local BEND_LIMITS = { { reach = 2, ratio = 0.965, stiffness = 0.3 }, { reach = 5, ratio = 0.94, stiffness = 0.2 } }
local FLOOR_SEARCH = 12
local WALL_CLEARANCE = 0.3
local WALL_CHECK_INTERVAL = 5 -- steps between wall checks, to save raycasts
local EDGE_CHECK_INTERVAL = 2 -- steps between checks that no piece cuts a corner
local EDGE_CLEARANCE = 0.03 -- leaves room for the smooth curve drawn through the points
local FINISH_PASSES = 12
local PANEL_EDGE_REACH = 0.7 -- a cable this close to a thin panel's edge slipped through while wrapped around it
local WALL_DIRECTIONS = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
local MAX_BEND = math.rad(5)
local MAX_SEGMENT_LENGTH = 1.5
local CURVE_STEPS = 4

local function getDropToFloor(position: Vector3, params: RaycastParams?): number
	if not params then
		return 0
	end
	local hit = Workspace:Raycast(position, -Vector3.yAxis * FLOOR_SEARCH, params)
	return if hit then hit.Distance else 0
end

-- Long enough to reach the floor and lie there, but never a tangle.
local function getCableLength(tipA: Vector3, tipB: Vector3, detour: number, params: RaycastParams?): number
	local distance = (tipB - tipA).Magnitude + detour
	local horizontal = Vector3.new(tipB.X - tipA.X, 0, tipB.Z - tipA.Z).Magnitude + detour
	local drops = getDropToFloor(tipA, params) + getDropToFloor(tipB, params)
	return math.max(distance * 1.08 + 0.2, math.min(horizontal * 1.03 + drops * 0.75, distance * 1.6 + 0.6))
end

local function getLength(points: { Vector3 }): number
	local length = 0
	for i = 2, #points do
		length += (points[i] - points[i - 1]).Magnitude
	end
	return length
end

local function resample(points: { Vector3 }, count: number): { Vector3 }
	local step = getLength(points) / (count - 1)
	local result = { points[1] }
	local travelled = 0
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local length = (b - a).Magnitude
		while #result < count - 1 and travelled + length >= step * #result do
			table.insert(result, a:Lerp(b, (step * #result - travelled) / length))
		end
		travelled += length
	end
	while #result < count do
		table.insert(result, points[#points])
	end
	return result
end

local function pinEnds(rope: Rope, startFrame: CFrame, endFrame: CFrame)
	local positions = rope.positions
	local count = #positions
	local tipA = startFrame.Position + startFrame.LookVector * CableGeometry.PLUG_LENGTH
	local tipB = endFrame.Position + endFrame.LookVector * CableGeometry.PLUG_LENGTH
	positions[1] = tipA
	positions[2] = tipA + startFrame.LookVector * math.min(rope.spacing, STRAIGHT_LENGTH)
	positions[count] = tipB
	positions[count - 1] = tipB + endFrame.LookVector * math.min(rope.spacing, STRAIGHT_LENGTH)
end

function CableRope.New(
	startFrame: CFrame,
	endFrame: CFrame,
	diameter: number,
	surfaceParams: RaycastParams?,
	startAttachment: Attachment?,
	endAttachment: Attachment?
): Rope
	local path, isRerouted = CableGeometry.GetPoints(
		startFrame, endFrame.Position, endFrame, diameter, surfaceParams, startAttachment, endAttachment
	)
	local pathLength = getLength(path)
	local detour = if isRerouted then pathLength - (path[#path] - path[1]).Magnitude else 0
	local length = math.max(pathLength * 1.03, getCableLength(path[1], path[#path], detour, surfaceParams))
	local count = math.clamp(math.ceil(length / NODE_SPACING), MIN_NODES, MAX_NODES)
	local positions = resample(path, count)

	-- A slight side-to-side start makes spare cable settle in a loose S instead of a straight line.
	local across = path[#path] - path[1]
	local side = Vector3.new(-across.Z, 0, across.X)
	if side.Magnitude > 0.01 and not isRerouted then
		side = side.Unit * math.min(0.12 + across.Magnitude * 0.03, 0.5)
		for i = 3, count - 2 do
			local t = (i - 1) / (count - 1)
			local offset = side * math.sin(t * math.pi * 3) * math.sin(t * math.pi)
			-- Bending through a wall here would leave the cable stuck behind it.
			local reach = offset * (1 + diameter / math.max(offset.Magnitude, 0.01))
			if not surfaceParams or not Workspace:Raycast(positions[i], reach, surfaceParams) then
				positions[i] += offset
			end
		end
	end

	local rope: Rope = {
		positions = positions,
		previous = table.clone(positions),
		spacing = length / (count - 1),
		radius = diameter * 0.5,
		detour = detour,
		surfaceParams = surfaceParams,
	}
	pinEnds(rope, startFrame, endFrame)
	return rope
end

local function keepClear(position: Vector3, hit: RaycastResult, clearance: number): Vector3
	local depth = (position - hit.Position):Dot(hit.Normal)
	return if depth < clearance then position + hit.Normal * (clearance - depth) else position
end

local function collide(rope: Rope, index: number, from: Vector3, checkWalls: boolean)
	local params = rope.surfaceParams
	if not params then
		return
	end
	local clearance = rope.radius + 0.01
	local position = rope.positions[index]
	local move = position - from
	local distance = move.Magnitude
	if distance > 0.001 then
		local direction = move / distance
		local hit = Workspace:Raycast(from, direction * (distance + clearance), params)
		if hit then
			position = keepClear(position, hit, clearance)
		end
	end
	-- Decorative skirting has no collision, so stay in front of it.
	for _, direction in if checkWalls then WALL_DIRECTIONS else {} do
		local wall = Workspace:Raycast(position, direction * (rope.radius + WALL_CLEARANCE), params)
		if wall and math.abs(wall.Normal.Y) < 0.35 then
			position = keepClear(position, wall, rope.radius + WALL_CLEARANCE)
		end
	end
	local floor = Workspace:Raycast(position + Vector3.yAxis * 0.15, -Vector3.yAxis * (0.15 + clearance), params)
	if floor and floor.Normal.Y > 0.35 then
		position = Vector3.new(position.X, floor.Position.Y + clearance, position.Z)
		rope.previous[index] = position:Lerp(rope.previous[index], FLOOR_FRICTION)
	end
	rope.positions[index] = position
end

-- Moves the piece so the point a share `t` of the way along it travels by `move`. False if its ends are plugged in.
local function shiftPiece(rope: Rope, index: number, t: number, move: Vector3): boolean
	local shareA = if index > 2 then 1 - t else 0
	local shareB = if index + 1 < #rope.positions - 1 then t else 0
	local total = shareA * (1 - t) + shareB * t
	if total < 0.05 then
		return false
	end
	rope.positions[index] += move * (shareA / total)
	rope.positions[index + 1] += move * (shareB / total)
	return true
end

-- The way out past the nearest edge of a panel, from a point inside it.
local function getPanelExit(part: BasePart, point: Vector3, normal: Vector3): (Vector3, number)
	local offset, half = part.CFrame:PointToObjectSpace(point), part.Size * 0.5
	local best, distance = Vector3.zero, math.huge
	for _, side in { { part.CFrame.RightVector, offset.X, half.X }, { part.CFrame.UpVector, offset.Y, half.Y }, { -part.CFrame.LookVector, offset.Z, half.Z } } :: { { any } } do
		local axis: Vector3, at: number, reach: number = side[1], side[2], side[3]
		if math.abs(axis:Dot(normal)) < 0.5 and reach - math.abs(at) < distance then
			best, distance = axis * (if at >= 0 then 1 else -1), reach - math.abs(at)
		end
	end
	return best, distance
end

-- Two points can be clear of a corner while the piece between them cuts through it. Lifts the piece off.
-- Returns whether it had to move.
local function collidePiece(rope: Rope, index: number): boolean
	local params = rope.surfaceParams
	local positions = rope.positions
	local a, b = positions[index], positions[index + 1]
	local line = b - a
	local enter = if params then Workspace:Raycast(a, line, params) else nil
	local leave = if params then Workspace:Raycast(b, -line, params) else nil
	if not enter and not leave then
		return false
	end
	local clearance = rope.radius + EDGE_CLEARANCE
	if enter and leave then
		if math.abs(enter.Normal:Dot(leave.Normal)) < 0.9 then
			-- The corner is where the two faces meet. Move the nearest point of the piece just outside it.
			local alongFace = leave.Normal - enter.Normal * leave.Normal:Dot(enter.Normal)
			local depth = (leave.Position - enter.Position):Dot(leave.Normal) / alongFace:Dot(leave.Normal)
			local corner = enter.Position + alongFace * depth
			local t = math.clamp((corner - a):Dot(line) / line:Dot(line), 0, 1)
			local target = corner + (enter.Normal + leave.Normal).Unit * clearance
			if shiftPiece(rope, index, t, target - (a + line * t)) then
				return true
			end
		elseif enter.Instance:IsA("BasePart") then
			local middle = (enter.Position + leave.Position) * 0.5
			local direction, distance = getPanelExit(enter.Instance, middle, enter.Normal)
			local t = math.clamp((middle - a):Dot(line) / line:Dot(line), 0, 1)
			if distance < PANEL_EDGE_REACH and shiftPiece(rope, index, t, direction * (distance + clearance)) then
				return true
			end
		end
	end

	-- Otherwise back out the shorter way.
	local newA = if leave and index > 2 then keepClear(a, leave, clearance) else nil
	local newB = if enter and index + 1 < #positions - 1 then keepClear(b, enter, clearance) else nil
	if newA and (not newB or (newA - a).Magnitude < (newB - b).Magnitude) then
		positions[index] = newA
	elseif newB then
		positions[index + 1] = newB
	end
	return true
end

-- Clears any corner the last step left cut. Call it once a cable has finished falling.
function CableRope.Finish(rope: Rope)
	for _ = 1, FINISH_PASSES do
		local moved = false
		for i = 2, #rope.positions - 2 do
			moved = collidePiece(rope, i) or moved
		end
		if not moved then
			return
		end
	end
end

function CableRope.Step(rope: Rope, startFrame: CFrame, endFrame: CFrame, steps: number)
	local positions, previous = rope.positions, rope.previous
	local count = #positions
	for step = 1, steps do
		local before = table.clone(positions)
		for i = 3, count - 2 do
			local current = positions[i]
			positions[i] = current + (current - previous[i]) * AIR_DAMPING + GRAVITY
			previous[i] = current
		end
		pinEnds(rope, startFrame, endFrame)

		for _ = 1, CONSTRAINT_PASSES do
			for i = 2, count - 2 do
				local delta = positions[i + 1] - positions[i]
				local distance = delta.Magnitude
				if distance > 1e-4 then
					local canMoveA, canMoveB = i > 2, i + 1 < count - 1
					local shift = delta * ((distance - rope.spacing) / distance)
					if canMoveA and canMoveB then
						positions[i] += shift * 0.5
						positions[i + 1] -= shift * 0.5
					elseif canMoveA then
						positions[i] += shift
					elseif canMoveB then
						positions[i + 1] -= shift
					end
				end
			end
			-- Resist sharp folds, like a real cable jacket.
			for _, bend in BEND_LIMITS do
				local target = rope.spacing * bend.reach * bend.ratio
				for i = 1, count - bend.reach do
					local j = i + bend.reach
					local delta = positions[j] - positions[i]
					local distance = delta.Magnitude
					if distance > 1e-4 and distance < target then
						local shift = delta * ((target - distance) / distance * bend.stiffness * 0.5)
						if i > 2 then
							positions[i] -= shift
						end
						if j < count - 1 then
							positions[j] += shift
						end
					end
				end
			end
		end

		for i = 3, count - 2 do
			collide(rope, i, before[i], (steps - step) % WALL_CHECK_INTERVAL == 0)
		end
		if (steps - step) % EDGE_CHECK_INTERVAL == 0 then
			for i = 2, count - 2 do
				collidePiece(rope, i)
			end
		end
	end
end

-- Stretches or shortens a held cable to suit where its loose end is.
function CableRope.Refit(rope: Rope, startFrame: CFrame, endFrame: CFrame)
	local length = getCableLength(startFrame.Position, endFrame.Position, rope.detour, rope.surfaceParams)
	local target = length / (#rope.positions - 1)
	rope.spacing += (target - rope.spacing) * 0.25
end

-- Whether the cable is stuck through something, such as after it is dragged past a desk.
function CableRope.IsBlocked(rope: Rope): boolean
	return CableRoute.IsBlocked(rope.positions, rope.surfaceParams)
end

-- A smooth line through the rope, using extra points only where it bends.
function CableRope.GetPoints(rope: Rope): { Vector3 }
	local nodes = rope.positions
	local curve = {}
	for i = 1, #nodes - 1 do
		local a, b = nodes[i], nodes[i + 1]
		local before = nodes[i - 1] or a * 2 - b
		local after = nodes[i + 2] or b * 2 - a
		for step = 0, CURVE_STEPS - 1 do
			local t = step / CURVE_STEPS
			table.insert(curve, 0.5 * (2 * a + (b - before) * t + (2 * before - 5 * a + 4 * b - after) * t ^ 2
				+ (3 * a - before - 3 * b + after) * t ^ 3))
		end
	end
	table.insert(curve, nodes[#nodes])

	local points = { curve[1] }
	local direction: Vector3? = nil
	for i = 2, #curve - 1 do
		local nextStep = curve[i + 1] - curve[i]
		local fromLast = curve[i] - points[#points]
		if nextStep.Magnitude > 1e-4 and fromLast.Magnitude > 1e-4 then
			local heading: Vector3 = direction or fromLast.Unit
			if heading:Angle(nextStep) > MAX_BEND or fromLast.Magnitude > MAX_SEGMENT_LENGTH then
				table.insert(points, curve[i])
				direction = nextStep.Unit
			end
		end
	end
	table.insert(points, curve[#curve])
	return points
end

return CableRope
