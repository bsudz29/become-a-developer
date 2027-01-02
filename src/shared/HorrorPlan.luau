--!strict

-- The horror house's rooms and doorways, and how to walk between them. Nothing here is drawn; see HorrorWorld.
-- A hall runs along +X from the front door to the exit, with a row of rooms on each side. Every room has a door to
-- the hall and a doorway to the next room, so players can always run in a circle.

local GameTypes = require(script.Parent.GameTypes)

-- A room, or a part of the hall. `section` counts from the front door, and `row` is -1, 0 for the hall, or 1.
export type Cell = { section: number, row: number }

local HOUSE_X = 8
local SECTION_LENGTH = 14
local HALL_Z = 3
local SIDE_Z = 15
local ROOM_Z = 6 -- the doorways between rooms, and where figures walk
local DOOR_HALF = 2
local DOOR_MARGIN = 0.4 -- figures stay this far from the sides of a doorway
local BASE_SECTIONS = 3

local HorrorPlan = {
	HOUSE_X = HOUSE_X,
	SECTION_LENGTH = SECTION_LENGTH,
	HALL_Z = HALL_Z,
	SIDE_Z = SIDE_Z,
	ROOM_Z = ROOM_Z,
	DOOR_HALF = DOOR_HALF,
	HALF_DEPTH = 17,
	GARDEN = 12, -- from the exit to the end of the world
	SPAWN_SPOT = Vector3.new(2.5, 0, 0),
}

function HorrorPlan.GetSections(picks: GameTypes.Picks): number
	return if GameTypes.HasFeature(picks, "east_wing") then BASE_SECTIONS + 1 else BASE_SECTIONS
end

function HorrorPlan.GetEnd(sections: number): number
	return HOUSE_X + sections * SECTION_LENGTH
end

function HorrorPlan.GetMiddle(section: number): number
	return HOUSE_X + (section - 0.5) * SECTION_LENGTH
end

-- Where figures stand in a room or a part of the hall.
function HorrorPlan.GetSpot(cell: Cell): Vector3
	return Vector3.new(HorrorPlan.GetMiddle(cell.section), 0, cell.row * ROOM_Z)
end

-- Nil outside the house.
function HorrorPlan.GetCell(position: Vector3, sections: number): Cell?
	local section = math.ceil((position.X - HOUSE_X) / SECTION_LENGTH)
	if section < 1 or section > sections or math.abs(position.Z) > SIDE_Z then
		return nil
	end
	return { section = section, row = if math.abs(position.Z) <= HALL_Z then 0 else math.sign(position.Z) }
end

-- Whether someone could walk straight from one point to another inside the house. It's also what they can see.
function HorrorPlan.IsClear(from: Vector3, to: Vector3, sections: number): boolean
	local open = DOOR_HALF - DOOR_MARGIN
	local move = to - from
	for _, z in { -HALL_Z, HALL_Z } do
		if (from.Z - z) * (to.Z - z) < 0 then
			local x = from.X + move.X * (z - from.Z) / move.Z
			local section = math.clamp(math.ceil((x - HOUSE_X) / SECTION_LENGTH), 1, sections)
			if math.abs(x - HorrorPlan.GetMiddle(section)) > open then
				return false
			end
		end
	end
	for index = 0, sections do
		local x = HOUSE_X + index * SECTION_LENGTH
		if (from.X - x) * (to.X - x) < 0 then
			local z = math.abs(from.Z + move.Z * (x - from.X) / move.X)
			local isOuter = index == 0 or index == sections
			if (isOuter or z > HALL_Z) and (isOuter or math.abs(z - ROOM_Z) > open) then
				return false
			end
		end
	end
	return true
end

-- The points to walk through to get from one place in the house to another. Nil if either is outside.
function HorrorPlan.GetRoute(from: Vector3, to: Vector3, sections: number): { Vector3 }?
	local first, last = HorrorPlan.GetCell(from, sections), HorrorPlan.GetCell(to, sections)
	if not first or not last then
		return nil
	elseif HorrorPlan.IsClear(from, to, sections) then
		return { to }
	end

	-- The shortest way from cell to cell, found backward from the end.
	local function key(cell: Cell): number
		return cell.section * 3 + cell.row
	end
	local nextCell: { [number]: Cell } = { [key(last)] = last }
	local waiting: { Cell } = { last }
	local index = 1
	while index <= #waiting and not nextCell[key(first)] do
		local cell = waiting[index]
		index += 1
		for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local near: Cell = { section = cell.section + step[1], row = cell.row + step[2] }
			if near.section >= 1 and near.section <= sections and math.abs(near.row) <= 1 and not nextCell[key(near)] then
				nextCell[key(near)] = cell
				table.insert(waiting, near)
			end
		end
	end

	local route: { Vector3 } = {}
	local cell = first
	while true do
		table.insert(route, HorrorPlan.GetSpot(cell))
		if key(cell) == key(last) then
			break
		end
		cell = nextCell[key(cell)]
	end
	table.insert(route, to)
	-- Skip ahead to the farthest point that can be walked to directly.
	while #route > 1 and HorrorPlan.IsClear(from, route[2], sections) do
		table.remove(route, 1)
	end
	return route
end

-- Every place a key can be: two in each room, in the same order as the rooms.
function HorrorPlan.GetKeySpots(section: number, row: number): { Vector3 }
	local middle = HorrorPlan.GetMiddle(section)
	return { Vector3.new(middle - 4.5, 0, row * 9.6), Vector3.new(middle + 4.2, 0, row * 8.6) }
end

function HorrorPlan.GetKeyCount(picks: GameTypes.Picks): number
	return if GameTypes.HasFeature(picks, "east_wing") then 4 else 3
end

-- Where closets to hide in stand: the middle of the floor inside each.
function HorrorPlan.GetClosets(sections: number): { Vector3 }
	local closets: { Vector3 } = {}
	for _, place in { { 1, 1, 4.9 }, { 2, -1, 4.9 }, { 3, 1, 4.9 }, { 4, -1, -4.9 } } do
		if place[1] <= sections then
			table.insert(closets, Vector3.new(HorrorPlan.GetMiddle(place[1]) + place[3], 0, place[2] * 13))
		end
	end
	return closets
end

return HorrorPlan
