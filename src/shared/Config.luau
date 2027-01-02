--!strict

local Types = require(script.Parent.Types)

local Config = {
	-- Studio instance paths expected from Team Create
	STARTER_PLOT_TEMPLATE_NAME = "StarterPlot",
	GARAGE_PLOT_TEMPLATE_NAME = "GaragePlot",
	OFFICE_PLOT_TEMPLATE_NAME = "OfficePlot",
	STUDIO_PLOT_TEMPLATE_NAME = "StudioPlot",
	WAREHOUSE_PLOT_TEMPLATE_NAME = "WarehousePlot",
	GLASS_PLOT_TEMPLATE_NAME = "GlassPlot",
	PRODUCTION_PLOT_TEMPLATE_NAME = "ProductionPlot",
	PLOT_SPAWNS_FOLDER_NAME = "PlotSpawns",
	FRONT_FENCE_NAME = "FrontFence", -- in each Workspace.Town.Lots model
	ATTR_OPEN_FRONT = "OpenFront", -- optional on a studio template; hides that fence
	ATTR_MINIATURE_OFFSET = "MiniatureOffset", -- optional Vector3 on a studio template; moves the floating game
	ACTIVE_PLOTS_FOLDER_NAME = "ActivePlots",
	ENTRANCE_SPAWN_NAME = "EntranceSpawn",
	STUDIO_NAME_SIGN = "StudioNameSign",
	CABLES_FOLDER_NAME = "Cables",

	-- CollectionService tags
	PORT_TAG = "WiringPort",
	DEVICE_TAG = "PlotDevice",

	-- Instance attribute names
	ATTR_PLOT_ID = "PlotId",
	ATTR_OWNER_USER_ID = "OwnerUserId",
	ATTR_STUDIO_NAME = "StudioName",
	ATTR_BUILDING_LEVEL = "BuildingLevel",
	ATTR_GOAL_PREFIX = "Goal_", -- then a goal's ID: the best the player has reached; see Buildings
	ATTR_PLAYERS_HOSTED = "PlayersHosted", -- on Player, for the leaderboard
	ATTR_TEMPORARY_SAVE = "TemporarySave",
	ATTR_STUDIO_TEST_CASH = "StudioTestCash", -- number on Workspace; Studio only
	ATTR_DEVICE_ID = "DeviceId",
	ATTR_DEVICE_TYPE = "DeviceType",
	ATTR_IS_POWER_SOURCE = "IsPowerSource",
	ATTR_SLOT_CAPACITY = "SlotCapacity",
	ATTR_RACK_ID = "RackId", -- on a server: the DeviceId of the rack it is in
	ATTR_RACK_SLOT = "RackSlot", -- on a server, and on each slot Attachment in a rack; see Racks
	RACK_SNAP_DISTANCE = 4.5, -- how near a rack a touch player stands to use it
	ATTR_PORT_ID = "PortId",
	ATTR_PORT_TYPE = "PortType",
	ATTR_PREWIRED_TO = "PrewiredTo", -- optional "deviceId:portId"
	ATTR_PREWIRED_LOCKED = "PrewiredLocked", -- optional boolean

	-- Computed status attributes replicated onto device Models
	ATTR_HAS_POWER = "HasPower",
	ATTR_HAS_NETWORK = "HasNetwork",
	ATTR_IS_ONLINE = "IsOnline",
	ATTR_STATUS_REASON = "StatusReason",

	-- Gameplay tuning (Phase 1 vertical slice)
	DEFAULT_SERVER_SLOTS = 4,
	DEFAULT_STUDIO_NAME = "Your Studio",
	MAX_STUDIO_NAME_LENGTH = 24,

	-- Visual settings (match game-plan: gold power, blue Ethernet)
	CABLE_COLORS = {
		Power = Color3.fromRGB(245, 196, 66),
		Ethernet = Color3.fromRGB(64, 156, 255),
	} :: { [Types.PortType]: Color3 },

	PORT_INTERACT_DISTANCE = 48,

	HIGHLIGHT_COMPATIBLE_COLOR = Color3.fromRGB(90, 255, 140),
	HIGHLIGHT_OCCUPIED_COLOR = Color3.fromRGB(255, 120, 80),

	-- Hosting & economy tuning (Phase 1 vertical slice)
	STARTING_CASH = 0,
	HOSTING_TICK_SECONDS = 1.0,
	BASE_DEMAND_MIN = 2,
	BASE_DEMAND_MAX = 4,
	VIRAL_CHANCE_PER_TICK = 0.08,
	VIRAL_DURATION_SECONDS = 12,
	VIRAL_COOLDOWN_SECONDS = 25,
	VIRAL_DEMAND_MULTIPLIER = 2.5,
	MAX_QUEUED_PLAYERS = 24,

	-- What's hot: one skin at a time earns extra cash (placeholder numbers)
	TREND_SECONDS = 86400, -- a new skin each day at midnight UTC
	TREND_BONUS_PERCENT = 20,

	-- Visits, framed covers, and plaques
	VISIT_SECONDS = 10, -- each player in a game adds one visit this often (placeholder number)
	COVER_DISPLAY_TAG = "CoverDisplay", -- a part in a studio template; its Front shows one game's cover
	ATTR_SLOT = "Slot", -- on that part: which game, by its place in My games
	VISIT_PLAQUE_TAG = "VisitPlaque", -- a model in a studio template; see PlaqueService
	ATTR_VISITS = "Visits", -- on that model: how many visits earn it
	ATTR_GAME_VISITS = "GameVisits", -- on the plot's Model: each game's visits as written, separated by semicolons

	-- Hired developers (placeholder numbers; prices are in Team)
	MOCAP_STAGE_TAG = "MocapStage", -- the stage's Model, with parts named Spot and Screen, and any CameraRing and Beacon
	ATTR_MOCAP_MOVE = "MocapMove", -- on the plot's Model while a move is being recorded
	MOCAP_SECONDS = 6,
	MOCAP_CASH = 5, -- extra cash per player in a game with a recorded move
	MOCAP_DISTANCE = 20, -- from the middle of the stage
	TEAM_DESK_TAG = "TeamDesk", -- on each desk's Model in the office template
	ATTR_ROLE_ID = "RoleId", -- whose desk it is
	ATTR_TEAM = "Team", -- on the plot's Model: who is hired, separated by commas
	ATTR_TEAM_TASK = "TeamTask", -- on the plot's Model: the update being built
	OFFERS = 3, -- updates to choose from
	TEAM_OFFERS = 4, -- with the Builder
	TEAM_UPDATE_TIME_CUT = 0.25, -- with the Scripter
	TEAM_TREND_BONUS_PERCENT = 35, -- with the Artist
	TEAM_DEMAND = 3, -- extra players for each game, with the Sound Designer
	TEAM_CASH = 3, -- extra cash per player, with the Game Designer
	TEAM_DEMAND_MULTIPLIER = 1.15, -- with the Marketer
	TEAM_RUSH_MULTIPLIER = 1.5, -- how much longer a rush lasts, with the Community Manager
	TEAM_CAPACITY_MULTIPLIER = 1.1, -- with the Server Engineer

	-- Launch Hype: the reward for finishing your own obby
	HYPE_SECONDS = 300, -- finishing again restarts this; it never stacks
	HYPE_DEMAND_MULTIPLIER = 1.3,
	PLAYTEST_MIN_SECONDS = 1.5, -- the shortest obby takes about 2 seconds at a sprint

	STATUS_INDICATOR_MAX_DISTANCE = 32,

	-- Interactive computer monitor: publish, updates, and slower-paced update curve
	COMPUTER_INTERACT_DISTANCE = 14,
	PLAYTEST_OFFSET = Vector3.new(-45, 1000, 10000), -- from the plot; far enough that the map is out of sight
	UPDATE_COST_STEP = 2500,
	UPDATE_COSTS = { 60, 180, 400, 750, 1300, 2000, 3000, 4500, 6500 },
	CASH_BONUS_PER_UPGRADE = 1,

	-- The live miniature above each studio; on the plot's Model
	ATTR_SHOWN_GAME = "ShownGame", -- see ShownGame
	ATTR_SHOWN_PLAYERS = "ShownPlayers", -- how many people are playing it

	-- Play Now kiosks outside each studio
	KIOSK_TAG = "PlayKiosk",
	KIOSK_SPOT_TAG = "KioskSpot", -- optional part in a studio template; the sign stands on the ground below it, facing its front
	KIOSK_OFFSET = Vector3.new(-10, -1.1, -26.5), -- from the plot, when there is no such part; just outside the fence
	ATTR_KIOSK_REVISION = "KioskRevision", -- goes up whenever the sign would look different
	TIP_AMOUNTS = { 25, 100, 500 },
	TIP_WAIT_SECONDS = 5, -- between one player's tips
	MAX_LIKES = 5000, -- for each game, because each one is saved

	-- Dev Sprint: one quick challenge per update
	SPRINT_TIME_CUT = 0.3, -- the share of the time left that it takes off

	-- Launches: a big update or a timed event, then a rush of players
	LAUNCH_COUNTDOWN_SECONDS = 10,
	LAUNCH_PLAYERS_PER_UPDATE = 4, -- sent at once by a big update
	EVENT_PLAYERS = 6, -- sent at once when an event starts
	RUSH_SECONDS = 60, -- how long extra players keep coming
	RUSH_DEMAND_MULTIPLIER = 1.5,
	EVENT_SECONDS = 120,
	EVENT_COOLDOWN_SECONDS = 180, -- from the end of one event until the next can start
	RACE_HOLD_SECONDS = 3, -- the "three, two, one" before a race

	-- Dev PC upgrades
	UPDATE_SECONDS = { 10, 15, 20, 30, 40, 50, 60 }, -- by update, with the original CPU; later ones use the last
	PC_STARTING_MAX_VERSION = 2, -- with the original RAM
	UPGRADE_TOWER_NAME = "UpgradeTower", -- Model inside the Computer that holds the part slots
	ATTR_ORIGINAL_SLOT_ID = "OriginalSlotId", -- old parts that hide once their slot is upgraded

	-- Hand-built servers
	PART_TEMPLATES_FOLDER_NAME = "PartTemplates",
	CABLE_PLUGS_FOLDER_NAME = "CablePlugs",
	PART_SLOT_TAG = "PartSlot",
	ATTR_SLOT_ID = "SlotId",
	BUILD_INTERACT_DISTANCE = 14,
	PARTS_SHELF_TAG = "PartsShelf", -- one product on a store shelf; needs PartId or KitId
	PRICE_TAG_TAG = "PriceTag", -- shelf label filled in from the catalog; needs PartId, KitId, or ItemId
	ATTR_PART_ID = "PartId",
	ATTR_KIT_ID = "KitId",
	PARTS_SHELF_DISTANCE = 14,
	PARTS_SHELF_PROMPT_DISTANCE = 5.5,
	SPINNER_TAG = "Spinner", -- decorative models each client turns around their own up axis
	ATTR_SPIN_SPEED = "SpinSpeed", -- degrees per second
	ATTR_SPIN_PIVOT = "SpinPivot", -- CFrame on the model
	ATTR_SPIN_OFFSET = "SpinOffset", -- CFrame on each part, relative to SpinPivot
	MAX_PARTS_PER_LINE = 20,
	MAX_LOOSE_PARTS = 80,

	-- Hardware orders from the office PC
	DELIVERY_SPOT_TAG = "DeliverySpot", -- optional flat part in a studio template; boxes stand on the floor below it
	DELIVERY_OFFSET = Vector3.new(-10.6, 0, 11), -- from the plot, when there is no such part
	DELIVERY_PILE_TAG = "DeliveryPile", -- on the model of waiting boxes
	ATTR_DELIVERY_COUNT = "DeliveryCount", -- on that model and on its owner's Player
	ATTR_DELIVERY_NEXT = "DeliveryNext", -- the name of the next box to pick up
	MAX_WAITING_BOXES = 20,

	-- Walk-in hardware store & placement (Phase 1 vertical slice)
	HARDWARE_TEMPLATES_FOLDER_NAME = "HardwareTemplates",
	CARRY_BOXES_FOLDER_NAME = "CarryBoxes", -- in ServerStorage
	PLACEMENT_BOUNDS_NAME = "PlacementBounds",
	STORE_DISPLAY_TAG = "StoreDisplay",
	ATTR_ITEM_ID = "ItemId",
	STORE_INTERACT_DISTANCE = 14,
	PLOT_PLACE_HALF_EXTENT_X = 11.5,
	PLOT_PLACE_HALF_EXTENT_Z = 9.5,
	PLACEMENT_MAX_DISTANCE = 22,
}

Config.DEFAULT_POWER_SOURCES = {
	Potato = true,
	Battery = true,
	Outlet = true,
} :: { [string]: boolean }

return table.freeze(Config)
