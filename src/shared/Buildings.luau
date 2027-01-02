--!strict

-- The buildings a player moves up through, and the goals that unlock each move.
-- Nothing resets on a move: games, team, and hardware all come along.

local Config = require(script.Parent.Config)

export type Goal = {
	id: string, -- saved, so never rename one
	text: string,
	hint: string, -- shown while this is the next thing to do
	need: number,
	metric: string, -- what GoalService measures
	gameType: string?, -- "updates" only
}
export type Building = {
	template: string, -- its model in ServerStorage
	name: string,
	cost: number, -- to move in
	title: string, -- "Move into ___?"
	reward: string,
	fame: number, -- multiplies how many players want to join
	goals: { Goal }, -- to finish before moving on
}

-- By level, from 0.
local BUILDINGS: { [number]: Building } = {
	[0] = {
		template = Config.STARTER_PLOT_TEMPLATE_NAME,
		name = "Shack",
		cost = 0,
		title = "a shack",
		reward = "",
		fame = 1,
		goals = {
			{ id = "online", text = "Plug in your server", hint = "Connect it to the wall outlet, then to your PC with a network cable.", need = 1, metric = "servers" },
			{ id = "publish", text = "Publish a game", hint = "Use your PC and pick a name.", need = 1, metric = "games" },
			{ id = "upgrade_pc", text = "Upgrade your PC", hint = "Buy RAM at the store, then fit it in your PC.", need = 1, metric = "pcParts" },
			{ id = "obby_updates", text = "Obby updates", hint = "Use your PC and choose what to add.", need = 5, metric = "updates", gameType = "obby" },
		},
	},
	[1] = {
		template = Config.GARAGE_PLOT_TEMPLATE_NAME,
		name = "Garage",
		cost = 10000,
		title = "a garage",
		reward = "You can run a second game, and there's more room for servers.",
		fame = 1,
		goals = {
			{ id = "two_games", text = "Run two games", hint = "Open My games on your PC.", need = 2, metric = "games" },
			{ id = "players", text = "Players at once", hint = "More servers hold more players.", need = 25, metric = "players" },
			{ id = "visits", text = "Total visits", hint = "These add up while people play.", need = 2500, metric = "visits" },
		},
	},
	[2] = {
		template = Config.OFFICE_PLOT_TEMPLATE_NAME,
		name = "Office",
		cost = 75000,
		title = "an office",
		reward = "You can make Simulators, hire a team, order hardware, and run a third game.",
		fame = 1,
		goals = {
			{ id = "simulator_updates", text = "Simulator updates", hint = "Start one from My games, then add to it.", need = 6, metric = "updates", gameType = "simulator" },
			{ id = "team", text = "Hire your team", hint = "Press Team on your PC.", need = 4, metric = "team" },
			{ id = "office_visits", text = "Total visits", hint = "These add up while people play.", need = 10000, metric = "visits" },
		},
	},
	[3] = {
		template = Config.STUDIO_PLOT_TEMPLATE_NAME,
		name = "Loft",
		cost = 400000,
		title = "a loft",
		reward = "You can make Tycoons, run a fourth game, and use twice the floor space.",
		fame = 1,
		goals = {
			{ id = "tycoon_updates", text = "Tycoon updates", hint = "Start one from My games, then add to it.", need = 6, metric = "updates", gameType = "tycoon" },
			{ id = "loft_players", text = "Players at once", hint = "Updates bring players. Servers make room.", need = 150, metric = "players" },
			{ id = "loft_visits", text = "Total visits", hint = "These add up while people play.", need = 20000, metric = "visits" },
		},
	},
	[4] = {
		template = Config.WAREHOUSE_PLOT_TEMPLATE_NAME,
		name = "Warehouse",
		cost = 1500000,
		title = "a warehouse",
		reward = "You can order server racks, which hold 6 servers on one pair of cables, and 50% more players want to join your games.",
		fame = 1.5,
		goals = {
			{ id = "racked", text = "Servers in racks", hint = "Order racks on your PC, then place servers in them.", need = 6, metric = "racked" },
			{ id = "warehouse_players", text = "Players at once", hint = "Updates bring players. Servers make room.", need = 225, metric = "players" },
			{ id = "warehouse_visits", text = "Total visits", hint = "These add up while people play.", need = 60000, metric = "visits" },
		},
	},
	[5] = {
		template = Config.GLASS_PLOT_TEMPLATE_NAME,
		name = "Glass Office",
		cost = 5000000,
		title = "a glass office",
		reward = "You can make Horror games and hire four more people.",
		fame = 1.5,
		goals = {
			{ id = "horror_updates", text = "Horror updates", hint = "Start one from My games, then add to it.", need = 6, metric = "updates", gameType = "horror" },
			{ id = "whole_team", text = "Hire all eight people", hint = "Press Team on your PC.", need = 8, metric = "team" },
			{ id = "glass_visits", text = "Total visits", hint = "These add up while people play.", need = 125000, metric = "visits" },
		},
	},
	[6] = {
		template = Config.PRODUCTION_PLOT_TEMPLATE_NAME,
		name = "Production Studio",
		cost = 10000000,
		title = "a production studio",
		reward = "You can run a fifth game, and record moves for the people in your games.",
		fame = 1.5,
		goals = {},
	},
}

local Buildings = {
	HIGHEST = #BUILDINGS,
	GARAGE = 1, -- the PC gets real software here
	OFFICE = 2, -- hiring and hardware orders start here
	WAREHOUSE = 4, -- server racks start here
	GLASS_OFFICE = 5, -- the bigger team starts here
	PRODUCTION_STUDIO = 6, -- the motion capture stage starts here
}

function Buildings.Get(level: number): Building
	return BUILDINGS[level] or BUILDINGS[0]
end

-- Nil once there is nowhere left to move.
function Buildings.GetNext(level: number): Building?
	return BUILDINGS[level + 1]
end

function Buildings.GetLevel(player: Player): number
	local level = player:GetAttribute(Config.ATTR_BUILDING_LEVEL)
	return if typeof(level) == "number" then level else 0
end

-- The player's best so far toward a goal since moving in. Works on the server and the client.
function Buildings.GetProgress(player: Player, goal: Goal): number
	local value = player:GetAttribute(Config.ATTR_GOAL_PREFIX .. goal.id)
	return if typeof(value) == "number" then math.min(value, goal.need) else 0
end

-- The first goal still to finish, or nil when the player is ready to move.
function Buildings.GetNextGoal(player: Player): Goal?
	for _, goal in Buildings.Get(Buildings.GetLevel(player)).goals do
		if Buildings.GetProgress(player, goal) < goal.need then
			return goal
		end
	end
	return nil
end

return Buildings
