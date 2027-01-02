--!strict

-- Where players can put the updates that have a choice of spots. The server checks every choice against this list,
-- and the worlds are built from it. An update's first spot is where it always was before there was a choice.

local GameTypes = require(script.Parent.GameTypes)

export type Spot = {
	id: string, -- saved, so never rename one
	name: string,
	space: string, -- two updates can't share a space
	needs: string?, -- an update that has to be built first
	position: Vector3, -- in the game's own space, at ground level; unused for zones
	sweep: number?, -- how far a laser slides each way
}
-- Update ID -> spot ID, for updates that have been placed. Anything missing is in its first spot.
export type Layout = { [string]: string }

local SPOTS: { [string]: { Spot } } = {
	laser_bar = {
		{ id = "middle", name = "Middle platform", space = "middle", position = Vector3.new(22.5, 0, 0), sweep = 2 },
		{ id = "finish", name = "Third platform", space = "finish", position = Vector3.new(40.5, 0, 0), sweep = 1 },
		{ id = "sky", name = "Sky deck", space = "sky", needs = "elevated_stairs", position = Vector3.new(69, 7.5, 0), sweep = 1.5 },
	},
	spinner_hazard = {
		{ id = "sky", name = "Sky deck", space = "sky", position = Vector3.new(69, 7.5, 0) },
		{ id = "finish", name = "Third platform", space = "finish", position = Vector3.new(40, 0, 0) },
		{ id = "middle", name = "Middle platform", space = "middle", position = Vector3.new(22.5, 0, 0) },
	},
	speed_pad = {
		{ id = "middle", name = "Second jump", space = "pad_middle", position = Vector3.new(27.8, 0, 0) },
		{ id = "start", name = "First jump", space = "pad_start", position = Vector3.new(6, 0, 0) },
		{ id = "finish", name = "Third platform", space = "pad_finish", position = Vector3.new(42.3, 0, 0) },
	},
	golden_sell_pad = {
		{ id = "corner", name = "Back corner", space = "sell_corner", position = Vector3.new(6, 0, -7) },
		{ id = "front", name = "Front corner", space = "sell_front", position = Vector3.new(6, 0, 8.5) },
		{ id = "center", name = "Center", space = "sell_center", position = Vector3.new(23.5, 0, 0) },
	},
	brick_upgrader = {
		{ id = "collector", name = "By the collector", space = "belt_end", position = Vector3.new(14, 0, -8) },
		{ id = "middle", name = "Middle of the belt", space = "belt_middle", position = Vector3.new(25.2, 0, -8) },
		{ id = "start", name = "Start of the belt", space = "belt_start", position = Vector3.new(31.8, 0, -8) },
	},
	golden_statue = {
		{ id = "lawn", name = "Front lawn", space = "statue_lawn", position = Vector3.new(36, 0, 12.6) },
		{ id = "gate", name = "By the entrance", space = "statue_gate", position = Vector3.new(14.5, 0, 13) },
		{ id = "deck", name = "Second floor", space = "statue_deck", needs = "second_floor", position = Vector3.new(48.5, 8, -12.5) },
	},
	haunted_portrait = {
		{ id = "front", name = "Front hall", space = "portrait_front", position = Vector3.new(22, 0, -2.6) },
		{ id = "back", name = "Back hall", space = "portrait_back", position = Vector3.new(36, 0, 2.6) },
		{ id = "exit", name = "By the exit", space = "portrait_exit", position = Vector3.new(47.2, 0, -2.6) },
	},
	creepy_doll = {
		{ id = "nursery", name = "Nursery", space = "doll_nursery", position = Vector3.new(45, 0, -11.6) },
		{ id = "library", name = "Library", space = "doll_library", position = Vector3.new(9.8, 0, 11.8) },
		{ id = "bedroom", name = "Bedroom", space = "doll_bedroom", position = Vector3.new(44.9, 0, 11.4) },
	},
	-- SimulatorWorld turns these into bridges and islands.
	beach_zone = {
		{ id = "ahead", name = "Straight ahead", space = "ahead", position = Vector3.zero },
		{ id = "left", name = "Left side", space = "left", position = Vector3.zero },
		{ id = "right", name = "Right side", space = "right", position = Vector3.zero },
	},
	lava_zone = {
		{ id = "past", name = "Past the beach", space = "past", position = Vector3.zero },
		{ id = "ahead", name = "Straight ahead", space = "ahead", position = Vector3.zero },
		{ id = "left", name = "Left side", space = "left", position = Vector3.zero },
		{ id = "right", name = "Right side", space = "right", position = Vector3.zero },
	},
}

local Placements = {}

local function find(featureId: string, spotId: any): Spot?
	for _, spot in SPOTS[featureId] or {} do
		if spot.id == spotId then
			return spot
		end
	end
	return nil
end

function Placements.Get(layout: Layout, featureId: string): Spot
	return find(featureId, layout[featureId]) or SPOTS[featureId][1]
end

-- The spots an update could go in next, given what the game already has. Empty if it has no choice.
function Placements.GetFree(picks: GameTypes.Picks, layout: Layout, featureId: string): { Spot }
	local taken: { [string]: boolean } = {}
	for _, id in picks do
		if SPOTS[id] and id ~= featureId then
			taken[Placements.Get(layout, id).space] = true
		end
	end
	local free: { Spot } = {}
	for _, spot in SPOTS[featureId] or {} do
		if not taken[spot.space] and (not spot.needs or GameTypes.HasFeature(picks, spot.needs)) then
			table.insert(free, spot)
		end
	end
	return free
end

-- The spot to use for a requested one. No request means the first free spot. Returns false if it isn't allowed.
function Placements.Choose(picks: GameTypes.Picks, layout: Layout, featureId: string, spotId: any): (boolean, string?)
	local free = Placements.GetFree(picks, layout, featureId)
	if #free == 0 then
		return spotId == nil, nil
	elseif spotId == nil then
		return true, free[1].id
	end
	for _, spot in free do
		if spot.id == spotId then
			return true, spot.id
		end
	end
	return false, nil
end

-- Rebuilds a saved layout update by update, moving anything that doesn't fit to a free spot.
function Placements.Read(picks: GameTypes.Picks, raw: any): Layout
	local layout: Layout = {}
	local built: GameTypes.Picks = {}
	for _, id in picks do
		if SPOTS[id] then
			local ok, spotId = Placements.Choose(built, layout, id, if typeof(raw) == "table" then raw[id] else nil)
			if not ok then
				ok, spotId = Placements.Choose(built, layout, id, nil)
			end
			if spotId then
				layout[id] = spotId
			end
		end
		table.insert(built, id)
	end
	return layout
end

-- Changes whenever the game is built differently.
function Placements.GetKey(picks: GameTypes.Picks, layout: Layout): string
	local parts: { string } = {}
	for _, id in picks do
		table.insert(parts, if SPOTS[id] then `{id}@{Placements.Get(layout, id).id}` else id)
	end
	return table.concat(parts, ",")
end

return Placements
