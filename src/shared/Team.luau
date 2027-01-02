--!strict

-- The people a player can hire, from the office on. Each one is hired once, for good, and gives one bonus.

local Buildings = require(script.Parent.Buildings)
local Config = require(script.Parent.Config)

export type Role = {
	id: string, -- saved; matches the RoleId of a desk in the studio templates
	name: string,
	price: number,
	unlockLevel: number, -- the building that has a desk for them
	summary: string,
	verb: string, -- goes before the update's name while they work on it
}
export type Roster = { string } -- role IDs, in the order they were hired

local Team = {}

Team.List = {
	{
		id = "scripter",
		name = "Scripter",
		price = 8000,
		unlockLevel = Buildings.OFFICE,
		summary = `Updates take {Config.TEAM_UPDATE_TIME_CUT * 100}% less time.`,
		verb = "Scripting",
	},
	{
		id = "builder",
		name = "Builder",
		price = 12000,
		unlockLevel = Buildings.OFFICE,
		summary = `Choose from {Config.TEAM_OFFERS} updates instead of {Config.OFFERS}.`,
		verb = "Building",
	},
	{
		id = "artist",
		name = "Artist",
		price = 18000,
		unlockLevel = Buildings.OFFICE,
		summary = `The hot skin earns +{Config.TEAM_TREND_BONUS_PERCENT}% cash instead of +{Config.TREND_BONUS_PERCENT}%.`,
		verb = "Painting",
	},
	{
		id = "sound_designer",
		name = "Sound Designer",
		price = 25000,
		unlockLevel = Buildings.OFFICE,
		summary = `{Config.TEAM_DEMAND} more players want to join each game.`,
		verb = "Adding sounds to",
	},
	{
		id = "game_designer",
		name = "Game Designer",
		price = 500000,
		unlockLevel = Buildings.GLASS_OFFICE,
		summary = `Every game earns ${Config.TEAM_CASH} more per player.`,
		verb = "Planning",
	},
	{
		id = "marketer",
		name = "Marketer",
		price = 800000,
		unlockLevel = Buildings.GLASS_OFFICE,
		summary = `{math.round((Config.TEAM_DEMAND_MULTIPLIER - 1) * 100)}% more players want to join every game.`,
		verb = "Making ads for",
	},
	{
		id = "community_manager",
		name = "Community Manager",
		price = 1200000,
		unlockLevel = Buildings.GLASS_OFFICE,
		summary = `The rush after a launch lasts {math.round((Config.TEAM_RUSH_MULTIPLIER - 1) * 100)}% longer.`,
		verb = "Telling fans about",
	},
	{
		id = "server_engineer",
		name = "Server Engineer",
		price = 1500000,
		unlockLevel = Buildings.GLASS_OFFICE,
		summary = `Your servers hold {math.round((Config.TEAM_CAPACITY_MULTIPLIER - 1) * 100)}% more players.`,
		verb = "Testing",
	},
} :: { Role }

function Team.Get(id: any): Role?
	for _, role in Team.List do
		if role.id == id then
			return role
		end
	end
	return nil
end

function Team.Has(roster: Roster, id: string): boolean
	return table.find(roster, id) ~= nil
end

-- Keeps only real roles, each once. Saves from before hiring have none.
function Team.Read(raw: any): Roster
	local roster: Roster = {}
	if typeof(raw) == "table" then
		for _, id in raw do
			if Team.Get(id) and not Team.Has(roster, id) then
				table.insert(roster, id)
			end
		end
	end
	return roster
end

-- Divides the update time, like the CPU's updateSpeed.
function Team.GetUpdateSpeed(roster: Roster): number
	return if Team.Has(roster, "scripter") then 1 / (1 - Config.TEAM_UPDATE_TIME_CUT) else 1
end

function Team.GetOfferCount(roster: Roster): number
	return if Team.Has(roster, "builder") then Config.TEAM_OFFERS else Config.OFFERS
end

function Team.GetTrendPercent(roster: Roster): number
	return if Team.Has(roster, "artist") then Config.TEAM_TREND_BONUS_PERCENT else Config.TREND_BONUS_PERCENT
end

function Team.GetDemand(roster: Roster): number
	return if Team.Has(roster, "sound_designer") then Config.TEAM_DEMAND else 0
end

function Team.GetCash(roster: Roster): number
	return if Team.Has(roster, "game_designer") then Config.TEAM_CASH else 0
end

function Team.GetDemandMultiplier(roster: Roster): number
	return if Team.Has(roster, "marketer") then Config.TEAM_DEMAND_MULTIPLIER else 1
end

function Team.GetRushSeconds(roster: Roster): number
	return Config.RUSH_SECONDS * (if Team.Has(roster, "community_manager") then Config.TEAM_RUSH_MULTIPLIER else 1)
end

function Team.GetCapacity(roster: Roster, capacity: number): number
	return if Team.Has(roster, "server_engineer") then math.floor(capacity * Config.TEAM_CAPACITY_MULTIPLIER + 0.01) else capacity
end

return Team
