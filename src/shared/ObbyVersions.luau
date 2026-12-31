--!strict

-- Every update a player can choose for their obby. Each adds players who want to join, or cash per player.
export type ObbyFeature = {
	id: string,
	players: number,
	cash: number,
	requires: string?, -- another feature this one is built on
	name: string,
	expansion: string,
	summary: string,
}

-- The feature IDs a player has chosen, oldest first. The game's version is always #picks + 1.
export type Picks = { string }

local OFFER_COUNT = 3
local BASE_ID = "base_course"

-- The order also decides which updates are offered first.
local FEATURES: { ObbyFeature } = {
	{
		id = "base_course",
		players = 0,
		cash = 0,
		name = "Base Obby",
		expansion = "Starter Course",
		summary = "Three classic platforms from spawn to the finish pad.",
	},
	{
		id = "moving_platform",
		players = 2,
		cash = 0,
		name = "Moving Platform",
		expansion = "Starter Course",
		summary = "Adds a sliding yellow bridge across the first gap.",
	},
	{
		id = "laser_bar",
		players = 0,
		cash = 1,
		name = "Laser Sweeper",
		expansion = "Obstacle Wing",
		summary = "Adds a glowing hazard bar players jump over mid-course.",
	},
	{
		id = "checkpoint_flag",
		players = 2,
		cash = 0,
		name = "Checkpoint Flag",
		expansion = "Obstacle Wing",
		summary = "Adds a checkpoint pad that flips green when crossed.",
	},
	{
		id = "mini_menu",
		players = 1,
		cash = 0,
		name = "Stage Counter HUD",
		expansion = "Obstacle Wing",
		summary = "Adds a live stage counter overlay inside the preview.",
	},
	{
		id = "speed_pad",
		players = 0,
		cash = 1,
		name = "Speed Boost Pad",
		expansion = "Obstacle Wing",
		summary = "Adds a boost strip that speeds up the runner.",
	},
	{
		id = "elevated_stairs",
		players = 2,
		cash = 0,
		name = "Sky Stairs",
		expansion = "Sky Wing",
		summary = "Expands upward with floating steps above the finish pad.",
	},
	{
		id = "spinner_hazard",
		players = 0,
		cash = 1,
		requires = "elevated_stairs",
		name = "Spinning Bumper",
		expansion = "Sky Wing",
		summary = "Adds a rotating bumper obstacle on the upper deck.",
	},
	{
		id = "finish_arch",
		players = 0,
		cash = 1,
		requires = "elevated_stairs",
		name = "Victory Arch",
		expansion = "Sky Wing",
		summary = "Adds a truss archway framing the upper course.",
	},
	{
		id = "crown_island",
		players = 2,
		cash = 0,
		requires = "elevated_stairs",
		name = "Crown Island",
		expansion = "Grand Finale",
		summary = "Adds a high floating island with a spinning gold crown.",
	},
}

-- Offered once everything above is built. These can be chosen again and again.
local EXTRAS: { ObbyFeature } = {
	{
		id = "bonus_levels",
		players = 2,
		cash = 0,
		name = "Bonus Levels",
		expansion = "Post-Launch",
		summary = "Adds more for players to do, so more of them join.",
	},
	{
		id = "polish_pass",
		players = 0,
		cash = 1,
		name = "Polish Pass",
		expansion = "Post-Launch",
		summary = "Adds extra polish, so each player is worth more.",
	},
}

local byId: { [string]: ObbyFeature } = {}
local isExtra: { [string]: boolean } = {}
for _, feature in FEATURES do
	byId[feature.id] = feature
end
for _, feature in EXTRAS do
	byId[feature.id] = feature
	isExtra[feature.id] = true
end

local function formatVersion(version: number): string
	local minor = math.max(0, version - 1)
	return `v1.{minor}`
end

local function getFeature(id: string): ObbyFeature?
	return byId[id]
end

local function hasFeature(picks: Picks, id: string): boolean
	return id == BASE_ID or table.find(picks, id) ~= nil
end

local function getLatestFeature(picks: Picks): ObbyFeature
	return byId[picks[#picks] or BASE_ID] or FEATURES[1]
end

local function getOffers(picks: Picks): { ObbyFeature }
	local offers: { ObbyFeature } = {}
	for _, feature in FEATURES do
		if #offers < OFFER_COUNT and not hasFeature(picks, feature.id)
			and (not feature.requires or hasFeature(picks, feature.requires))
		then
			table.insert(offers, feature)
		end
	end
	return if #offers > 0 then offers else EXTRAS
end

local function isOffered(picks: Picks, id: string): boolean
	for _, feature in getOffers(picks) do
		if feature.id == id then
			return true
		end
	end
	return false
end

local function getBonuses(picks: Picks): (number, number)
	local players, cash = 0, 0
	for _, id in picks do
		local feature = byId[id]
		if feature then
			players += feature.players
			cash += feature.cash
		end
	end
	return players, cash
end

local function formatBonus(feature: ObbyFeature): string
	if feature.cash > 0 then
		return `+${feature.cash} per player`
	end
	return if feature.players == 1 then "+1 player" else `+{feature.players} players`
end

-- Saves from before players could choose had every update in list order.
local function getDefaultPicks(version: number): Picks
	local picks: Picks = {}
	for index = 1, version - 1 do
		local feature = FEATURES[index + 1] or EXTRAS[(index - #FEATURES) % #EXTRAS + 1]
		table.insert(picks, feature.id)
	end
	return picks
end

-- Returns saved picks if they make sense for the version, or the old fixed order if they don't.
local function readPicks(raw: any, version: number): Picks
	if typeof(raw) ~= "table" or #raw ~= math.max(0, version - 1) then
		return getDefaultPicks(version)
	end
	local picks: Picks = {}
	for _, id in raw do
		local feature = if typeof(id) == "string" then byId[id] else nil
		if not feature or (hasFeature(picks, id) and not isExtra[id])
			or (feature.requires and not hasFeature(picks, feature.requires))
		then
			return getDefaultPicks(version)
		end
		table.insert(picks, id)
	end
	return picks
end

return {
	Features = FEATURES,
	FormatBonus = formatBonus,
	FormatVersion = formatVersion,
	GetBonuses = getBonuses,
	GetDefaultPicks = getDefaultPicks,
	GetFeature = getFeature,
	GetLatestFeature = getLatestFeature,
	GetOffers = getOffers,
	HasFeature = hasFeature,
	IsOffered = isOffered,
	ReadPicks = readPicks,
}
