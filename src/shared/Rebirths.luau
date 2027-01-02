--!strict

-- The studios a player moves through. Each rebirth costs cash and starts progress over in a better building.

local Config = require(script.Parent.Config)

export type Studio = {
	template: string, -- the building's model in ServerStorage
	cost: number, -- to move in
	name: string, -- "Rebirth into ___?"
	reward: string,
	resets: string,
	button: string,
}

-- By rebirth level, from 1. Level 0 is the shack.
local STUDIOS: { Studio } = {
	{
		template = Config.OFFICE_PLOT_TEMPLATE_NAME,
		cost = 10000,
		name = "an office",
		reward = "You get three game slots, Simulator games, and a team to hire.",
		resets = "Your studio name carries over.",
		button = "Office",
	},
	{
		template = Config.STUDIO_PLOT_TEMPLATE_NAME,
		cost = 100000,
		name = "a bigger studio",
		reward = "You get a fourth game slot, Tycoon games, and more floor space.",
		resets = "Your team and plaques come with you.",
		button = "Bigger studio",
	},
}

local Rebirths = { HIGHEST = #STUDIOS }

-- Nil once there is nowhere left to move.
function Rebirths.GetNext(level: number): Studio?
	return STUDIOS[level + 1]
end

function Rebirths.GetTemplate(level: number): string
	local studio = STUDIOS[level]
	return if studio then studio.template else Config.STARTER_PLOT_TEMPLATE_NAME
end

function Rebirths.GetLevel(player: Player): number
	local level = player:GetAttribute(Config.ATTR_REBIRTH_LEVEL)
	return if typeof(level) == "number" then level else 0
end

return Rebirths
