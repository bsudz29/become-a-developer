--!strict

-- The kinds of games a player can make. Each has its own earnings and its own updates to choose from.
-- To add one: list it here, then give it a world, a PC preview, and a playable run on the client.

export type Feature = {
	id: string, -- unique across every game type, because saves store only these
	players: number, -- how many more players want to join
	cash: number, -- extra cash per player
	requires: string?, -- another feature this one is built on
	name: string,
	summary: string,
}

export type GameType = {
	id: string,
	name: string,
	summary: string,
	defaultTitle: string,
	baseName: string, -- what the game has before any updates
	unlockLevel: number, -- building level needed to make one
	cashPerPlayer: number,
	demand: number, -- players who want to join before any updates, on top of Config.BASE_DEMAND
	costMultiplier: number, -- applied to Config.UPDATE_COSTS
	features: { Feature }, -- the order also decides which are offered first
	extras: { Feature }, -- offered once every feature is built, again and again
}

-- The feature IDs a player has chosen, oldest first. The game's version is always #picks + 1.
export type Picks = { string }

local DEFAULT_TYPE = "obby"

local GAME_TYPES: { GameType } = {
	{
		id = "obby",
		name = "Obby",
		summary = "Jump to the finish.",
		defaultTitle = "Untitled Obby",
		baseName = "Platforms",
		unlockLevel = 0,
		cashPerPlayer = 2,
		demand = 0,
		costMultiplier = 1,
		features = {
			{
				id = "moving_platform",
				players = 2,
				cash = 0,
				name = "Moving Platform",
				summary = "Adds a sliding yellow bridge across the first gap.",
			},
			{
				id = "laser_bar",
				players = 0,
				cash = 1,
				name = "Laser Sweeper",
				summary = "Adds a glowing hazard bar players have to jump over.",
			},
			{
				id = "checkpoint_flag",
				players = 2,
				cash = 0,
				name = "Checkpoint Flag",
				summary = "Adds a checkpoint pad that flips green when crossed.",
			},
			{
				id = "mini_menu",
				players = 1,
				cash = 0,
				name = "Stage Counter",
				summary = "Shows players which stage they are on.",
			},
			{
				id = "speed_pad",
				players = 0,
				cash = 1,
				name = "Speed Boost Pad",
				summary = "Adds a boost strip that speeds up the runner.",
			},
			{
				id = "elevated_stairs",
				players = 2,
				cash = 0,
				name = "Sky Stairs",
				summary = "Expands upward with floating steps above the finish pad.",
			},
			{
				id = "spinner_hazard",
				players = 0,
				cash = 1,
				requires = "elevated_stairs",
				name = "Spinning Bumper",
				summary = "Adds a rotating bumper that knocks players around.",
			},
			{
				id = "finish_arch",
				players = 0,
				cash = 1,
				requires = "elevated_stairs",
				name = "Victory Arch",
				summary = "Adds a truss archway framing the upper course.",
			},
			{
				id = "crown_island",
				players = 2,
				cash = 0,
				requires = "elevated_stairs",
				name = "Crown Island",
				summary = "Adds a high floating island with a spinning gold crown.",
			},
		},
		extras = {
			{
				id = "bonus_levels",
				players = 2,
				cash = 0,
				name = "Bonus Levels",
				summary = "Adds more for players to do, so more of them join.",
			},
			{
				id = "polish_pass",
				players = 0,
				cash = 1,
				name = "Polish Pass",
				summary = "Adds extra polish, so each player is worth more.",
			},
		},
	},
	{
		id = "simulator",
		name = "Simulator",
		summary = "Collect coins and sell them.",
		defaultTitle = "Untitled Simulator",
		baseName = "Meadow",
		unlockLevel = 2,
		cashPerPlayer = 4,
		demand = 4,
		costMultiplier = 8,
		features = {
			{
				id = "big_backpack",
				players = 3,
				cash = 0,
				name = "Bigger Backpack",
				summary = "Players carry 25 coins at a time instead of 10.",
			},
			{
				id = "golden_sell_pad",
				players = 0,
				cash = 1,
				name = "Golden Sell Pad",
				summary = "Coins sell for double on a shiny new pad.",
			},
			{
				id = "pet_pup",
				players = 3,
				cash = 0,
				name = "Pet Pup",
				summary = "A puppy follows players and helps collect.",
			},
			{
				id = "beach_zone",
				players = 4,
				cash = 0,
				name = "Beach Zone",
				summary = "Opens a second area where coins are worth 3.",
			},
			{
				id = "lucky_gems",
				players = 0,
				cash = 2,
				name = "Lucky Gems",
				summary = "Adds a rare gem pile worth 5 times more.",
			},
			{
				id = "speed_shoes",
				players = 3,
				cash = 0,
				name = "Speed Shoes",
				summary = "Players run faster between piles.",
			},
			{
				id = "pet_dragon",
				players = 0,
				cash = 2,
				requires = "pet_pup",
				name = "Pet Dragon",
				summary = "A baby dragon that collects even faster than the pup.",
			},
			{
				id = "lava_zone",
				players = 5,
				cash = 0,
				requires = "beach_zone",
				name = "Lava Zone",
				summary = "Opens a third area where coins are worth 8.",
			},
			{
				id = "coin_golem",
				players = 0,
				cash = 3,
				requires = "lava_zone",
				name = "Coin Golem",
				summary = "A giant boss made of gold waits in the Lava Zone.",
			},
		},
		extras = {
			{
				id = "new_season",
				players = 4,
				cash = 0,
				name = "New Season",
				summary = "Fresh goals bring more players back.",
			},
			{
				id = "juicy_effects",
				players = 0,
				cash = 2,
				name = "Juicy Effects",
				summary = "Bigger pops and sparkles make each player worth more.",
			},
		},
	},
	{
		id = "tycoon",
		name = "Tycoon",
		summary = "Buy machines, earn cash, buy more.",
		defaultTitle = "Untitled Tycoon",
		baseName = "Starter Factory",
		unlockLevel = 3,
		cashPerPlayer = 7,
		demand = 8,
		costMultiplier = 25,
		features = {
			{
				id = "second_dropper",
				players = 4,
				cash = 0,
				name = "Second Dropper",
				summary = "A second machine drops twice as many bricks.",
			},
			{
				id = "brick_upgrader",
				players = 0,
				cash = 2,
				name = "Brick Upgrader",
				summary = "Bricks that pass through it are worth double.",
			},
			{
				id = "fast_belt",
				players = 4,
				cash = 0,
				name = "Faster Belt",
				summary = "The belt and droppers speed up.",
			},
			{
				id = "factory_walls",
				players = 5,
				cash = 0,
				name = "Factory Walls",
				summary = "Puts up walls, windows, and a wide doorway.",
			},
			{
				id = "gem_dropper",
				players = 0,
				cash = 3,
				name = "Gem Dropper",
				summary = "Drops gems worth five bricks each.",
			},
			{
				id = "auto_collector",
				players = 5,
				cash = 0,
				name = "Auto Collector",
				summary = "Cash goes straight to players, with no pad to stand on.",
			},
			{
				id = "laser_door",
				players = 0,
				cash = 3,
				requires = "factory_walls",
				name = "Laser Door",
				summary = "Red lasers that let only the owner in.",
			},
			{
				id = "second_floor",
				players = 6,
				cash = 0,
				requires = "factory_walls",
				name = "Second Floor",
				summary = "Adds stairs up to a deck with a sofa and a view.",
			},
			{
				id = "golden_statue",
				players = 0,
				cash = 4,
				requires = "second_floor",
				name = "Golden Statue",
				summary = "A gold statue of the player, the last thing to buy.",
			},
		},
		extras = {
			{
				id = "new_wing",
				players = 5,
				cash = 0,
				name = "New Wing",
				summary = "More to build, so more players join.",
			},
			{
				id = "shiny_bricks",
				players = 0,
				cash = 3,
				name = "Shiny Bricks",
				summary = "Shinier bricks make each player worth more.",
			},
		},
	},
	{
		id = "horror",
		name = "Horror",
		summary = "Find the keys and get out.",
		defaultTitle = "Untitled Horror",
		baseName = "Old House",
		unlockLevel = 5,
		cashPerPlayer = 12,
		demand = 14,
		costMultiplier = 150,
		features = {
			{
				id = "the_lurker",
				players = 6,
				cash = 0,
				name = "The Lurker",
				summary = "A tall shadow walks the halls and chases anyone it sees.",
			},
			{
				id = "flickering_lights",
				players = 0,
				cash = 3,
				name = "Flickering Lights",
				summary = "Hall lamps that buzz and go dark as players walk under.",
			},
			{
				id = "thunderstorm",
				players = 7,
				cash = 0,
				name = "Thunderstorm",
				summary = "Rain outside, and lightning that lights up every window.",
			},
			{
				id = "haunted_portrait",
				players = 0,
				cash = 4,
				name = "Haunted Portrait",
				summary = "A painting that jumps out at anyone who walks by.",
			},
			{
				id = "hiding_closets",
				players = 6,
				cash = 0,
				requires = "the_lurker",
				name = "Hiding Closets",
				summary = "Players step inside, and the Lurker walks right past.",
			},
			{
				id = "east_wing",
				players = 7,
				cash = 0,
				name = "East Wing",
				summary = "Two more rooms, and a fourth key to find.",
			},
			{
				id = "creepy_doll",
				players = 0,
				cash = 5,
				requires = "the_lurker",
				name = "Creepy Doll",
				summary = "It only moves when nobody is looking at it.",
			},
			{
				id = "fuse_box",
				players = 8,
				cash = 0,
				requires = "east_wing",
				name = "Fuse Box",
				summary = "The power is out, and players have to bring it back to leave.",
			},
			{
				id = "secret_room",
				players = 0,
				cash = 6,
				requires = "east_wing",
				name = "Secret Room",
				summary = "A bookcase that slides open, with treasure behind it.",
			},
		},
		extras = {
			{
				id = "new_chapter",
				players = 7,
				cash = 0,
				name = "New Chapter",
				summary = "More story, so more players come back.",
			},
			{
				id = "better_scares",
				players = 0,
				cash = 5,
				name = "Better Scares",
				summary = "Bigger scares make each player worth more.",
			},
		},
	},
}

local typesById: { [string]: GameType } = {}
local featuresById: { [string]: Feature } = {}
local typeByFeature: { [string]: string } = {}
local isExtra: { [string]: boolean } = {}
for _, gameType in GAME_TYPES do
	typesById[gameType.id] = gameType
	for _, feature in gameType.features do
		featuresById[feature.id] = feature
		typeByFeature[feature.id] = gameType.id
	end
	for _, feature in gameType.extras do
		featuresById[feature.id] = feature
		typeByFeature[feature.id] = gameType.id
		isExtra[feature.id] = true
	end
end

local GameTypes = { DEFAULT = DEFAULT_TYPE }

-- Unknown or missing types are obbies, which is what every game was before there was a choice.
function GameTypes.Get(id: any): GameType
	return typesById[id] or typesById[DEFAULT_TYPE]
end

function GameTypes.IsUnlocked(id: any, buildingLevel: number): boolean
	local gameType = typesById[id]
	return gameType ~= nil and buildingLevel >= gameType.unlockLevel
end

function GameTypes.GetUnlocked(buildingLevel: number): { GameType }
	local unlocked: { GameType } = {}
	for _, gameType in GAME_TYPES do
		if buildingLevel >= gameType.unlockLevel then
			table.insert(unlocked, gameType)
		end
	end
	return unlocked
end

function GameTypes.GetFeature(id: string): Feature?
	return featuresById[id]
end

function GameTypes.GetTypeOfFeature(id: string): string
	return typeByFeature[id] or DEFAULT_TYPE
end

function GameTypes.HasFeature(picks: Picks, id: string): boolean
	return table.find(picks, id) ~= nil
end

-- `count` is how many updates to choose from; see Team.GetOfferCount.
function GameTypes.GetOffers(typeId: string, picks: Picks, count: number): { Feature }
	local gameType = GameTypes.Get(typeId)
	local offers: { Feature } = {}
	for _, feature in gameType.features do
		if #offers < count and not GameTypes.HasFeature(picks, feature.id)
			and (not feature.requires or GameTypes.HasFeature(picks, feature.requires))
		then
			table.insert(offers, feature)
		end
	end
	return if #offers > 0 then offers else gameType.extras
end

function GameTypes.IsOffered(typeId: string, picks: Picks, count: number, id: string): boolean
	for _, feature in GameTypes.GetOffers(typeId, picks, count) do
		if feature.id == id then
			return true
		end
	end
	return false
end

-- Returns extra players and extra cash per player.
function GameTypes.GetBonuses(picks: Picks): (number, number)
	local players, cash = 0, 0
	for _, id in picks do
		local feature = featuresById[id]
		if feature then
			players += feature.players
			cash += feature.cash
		end
	end
	return players, cash
end

function GameTypes.FormatVersion(version: number): string
	return `v1.{math.max(0, version - 1)}`
end

function GameTypes.FormatBonus(feature: Feature): string
	if feature.cash > 0 then
		return `+${feature.cash} per player`
	end
	return if feature.players == 1 then "+1 player" else `+{feature.players} players`
end

-- Saves from before players could choose had every update in list order.
function GameTypes.GetDefaultPicks(typeId: string, version: number): Picks
	local gameType = GameTypes.Get(typeId)
	local picks: Picks = {}
	for index = 1, version - 1 do
		local feature = gameType.features[index]
			or gameType.extras[(index - #gameType.features - 1) % #gameType.extras + 1]
		table.insert(picks, feature.id)
	end
	return picks
end

-- Returns saved picks if they make sense for the game, or the default order if they don't.
function GameTypes.ReadPicks(typeId: string, raw: any, version: number): Picks
	if typeof(raw) ~= "table" or #raw ~= math.max(0, version - 1) then
		return GameTypes.GetDefaultPicks(typeId, version)
	end
	local picks: Picks = {}
	for _, id in raw do
		local feature = if typeof(id) == "string" then featuresById[id] else nil
		if not feature or typeByFeature[id] ~= typeId
			or (GameTypes.HasFeature(picks, id) and not isExtra[id])
			or (feature.requires and not GameTypes.HasFeature(picks, feature.requires))
		then
			return GameTypes.GetDefaultPicks(typeId, version)
		end
		table.insert(picks, id)
	end
	return picks
end

return GameTypes
