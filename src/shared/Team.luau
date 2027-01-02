--!strict

-- The people a player can hire for the office. Each one is hired once, for good, and gives one bonus.

local Config = require(script.Parent.Config)

export type Role = {
	id: string, -- matches the RoleId of a desk in the office template
	name: string,
	price: number,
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
		summary = `Updates take {Config.TEAM_UPDATE_TIME_CUT * 100}% less time.`,
		verb = "Scripting",
	},
	{
		id = "builder",
		name = "Builder",
		price = 12000,
		summary = `Choose from {Config.TEAM_OFFERS} updates instead of {Config.OFFERS}.`,
		verb = "Building",
	},
	{
		id = "artist",
		name = "Artist",
		price = 18000,
		summary = `The hot skin earns +{Config.TEAM_TREND_BONUS_PERCENT}% cash instead of +{Config.TREND_BONUS_PERCENT}%.`,
		verb = "Painting",
	},
	{
		id = "sound_designer",
		name = "Sound Designer",
		price = 25000,
		summary = `{Config.TEAM_DEMAND} more players want to join each game.`,
		verb = "Adding sounds to",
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

return Team
