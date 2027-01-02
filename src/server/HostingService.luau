--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Covers = require(ReplicatedStorage.Shared.Covers)
local DevSprints = require(ReplicatedStorage.Shared.DevSprints)
local GameToggles = require(ReplicatedStorage.Shared.GameToggles)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Launches = require(ReplicatedStorage.Shared.Launches)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local Placements = require(ReplicatedStorage.Shared.Placements)
local Portfolio = require(ReplicatedStorage.Shared.Portfolio)
local Buildings = require(ReplicatedStorage.Shared.Buildings)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShownGame = require(ReplicatedStorage.Shared.ShownGame)
local Team = require(ReplicatedStorage.Shared.Team)
local Themes = require(ReplicatedStorage.Shared.Themes)
local Trending = require(ReplicatedStorage.Shared.Trending)
local Types = require(ReplicatedStorage.Shared.Types)
local Visits = require(ReplicatedStorage.Shared.Visits)
local BuildService = require(script.Parent.BuildService)
local EconomyService = require(script.Parent.EconomyService)
local PlotService = require(script.Parent.PlotService)
local SaveData = require(script.Parent.SaveData)
local TeamService = require(script.Parent.TeamService)
local WiringService = require(script.Parent.WiringService)

-- One published game.
type GameState = {
	id: number,
	gameTitle: string,
	gameType: string,
	theme: string,
	version: number, -- 1 = v1.0, 2 = v1.1, ...
	picks: GameTypes.Picks,
	layout: Placements.Layout,
	cover: Covers.Cover?,
	held: GameTypes.Picks, -- finished updates waiting for a launch
	heldLayout: Placements.Layout,
	isHolding: boolean,
	launchKind: Launches.Kind?, -- set while a launch counts down
	launchEndsAt: number, -- os.clock() time
	rushEndsAt: number, -- os.clock() time
	rushAdmitted: number,
	eventEndsAt: number, -- os.time(), because events carry on through a rejoin
	eventReadyAt: number,
	move: string?, -- see Moves
	toggles: GameToggles.Toggles,
	upgradeLevel: number, -- starts at 1
	activePlayers: number,
	queuedPlayers: number,
	isViral: boolean,
	viralEndsAt: number,
	nextViralAllowedAt: number,
	lastCashPerTick: number,
	updateEndsAt: number?, -- os.clock() time; the update is already paid for
	buildingId: string?,
	buildingSpotId: string?,
	sprint: DevSprints.Sprint?, -- for the update being built, until it's done
	raceBest: number?,
	hypeEndsAt: number,
	likes: { [number]: boolean }, -- by the user ID of whoever liked it
	likeCount: number,
	visits: number, -- can hold part of a visit
}

-- A run through one of the studio's own obbies.
type PlaytestRun = {
	game: GameState,
	startedAt: number,
	picks: GameTypes.Picks, -- the updates in the course being run
	raceStartsAt: number?, -- set if it's for an Obby Race
}

-- Everything a player has published, and the servers those games share.
type Studio = {
	games: { GameState }, -- in slot order
	selected: GameState?, -- the one open on the PC; nil only when there are no games
	nextId: number,
	totalVisits: number, -- to every game it has ever had
	hasPoweredComputer: boolean,
	totalCapacity: number,
	onlineServers: number,
	playtest: PlaytestRun?,
}

local HostingService = {}

local studioByUserId: { [number]: Studio } = {}
local actionInFlight: { [number]: boolean } = {}
local rng = Random.new()
local initialized = false
local nextSprintId = 0
local changedCallbacks: { (player: Player) -> () } = {}

local function newGame(id: number): GameState
	return {
		id = id,
		gameTitle = GameTypes.Get(GameTypes.DEFAULT).defaultTitle,
		gameType = GameTypes.DEFAULT,
		theme = Themes.DEFAULT,
		version = 1,
		picks = {},
		layout = {},
		held = {},
		heldLayout = {},
		isHolding = false,
		launchEndsAt = 0,
		rushEndsAt = 0,
		rushAdmitted = 0,
		eventEndsAt = 0,
		eventReadyAt = 0,
		toggles = {},
		upgradeLevel = 1,
		activePlayers = 0,
		queuedPlayers = Config.BASE_DEMAND_MIN, -- so players show up right away
		isViral = false,
		viralEndsAt = 0,
		nextViralAllowedAt = os.clock() + Config.VIRAL_COOLDOWN_SECONDS,
		lastCashPerTick = 0,
		hypeEndsAt = 0,
		likes = {},
		likeCount = 0,
		visits = 0,
	}
end

local NO_GAME = newGame(0) -- fills in a snapshot before anything is published; never changed

local function newStudio(): Studio
	return {
		games = {},
		nextId = 1,
		totalVisits = 0,
		hasPoweredComputer = false,
		totalCapacity = 0,
		onlineServers = 0,
	}
end

local function findGame(studio: Studio, id: any): GameState?
	for _, state in studio.games do
		if state.id == id then
			return state
		end
	end
	return nil
end

-- False once the player has left, or the game was replaced. Timers check this before they finish.
local function isStillLive(player: Player, state: GameState): boolean
	local studio = studioByUserId[player.UserId]
	return studio ~= nil and table.find(studio.games, state) ~= nil
end

-- The live version plus every update held for a launch.
local function getBuiltVersion(state: GameState): number
	return state.version + #state.held
end

local function getUpdateCost(state: GameState): number
	local idx = math.max(1, getBuiltVersion(state)) -- v1->v2 uses index 1, v2->v3 uses index 2, ...
	local costs = Config.UPDATE_COSTS
	local cost = if idx <= #costs then costs[idx] else costs[#costs] + (idx - #costs) * Config.UPDATE_COST_STEP
	return cost * GameTypes.Get(state.gameType).costMultiplier
end

local function getCashPerPlayer(state: GameState, team: Team.Roster): number
	local _, updateBonus = GameTypes.GetBonuses(state.picks)
	local _, toggleBonus = GameToggles.GetBonuses(state.picks, state.toggles)
	local upgradeBonus = math.max(0, state.upgradeLevel - 1) * Config.CASH_BONUS_PER_UPGRADE
	return math.max(1, GameTypes.Get(state.gameType).cashPerPlayer + updateBonus + toggleBonus + upgradeBonus + Team.GetCash(team) + (if state.move then Config.MOCAP_CASH else 0))
end

local function isHyped(state: GameState): boolean
	return os.clock() < state.hypeEndsAt
end

local function isEventOn(state: GameState): boolean
	return os.time() < state.eventEndsAt
end

-- What one game earns each tick, for both the PC's numbers and the cash paid out.
local function getPayout(player: Player, state: GameState): number
	local team = TeamService.Get(player)
	return Trending.Apply(state.activePlayers * getCashPerPlayer(state, team), state.theme, Team.GetTrendPercent(team))
end

local function hasPoweredComputer(snapshot: Types.PlotSnapshot?): boolean
	if not snapshot then
		return false
	end
	for _, status in snapshot.devices do
		if status.deviceType == "Computer" and status.hasPower then
			return true
		end
	end
	return false
end

local function findOwnedComputer(plot: PlotService.PlotRecord): Model?
	for _, descendant in plot.model:GetDescendants() do
		if descendant:IsA("Model") then
			local deviceType = descendant:GetAttribute(Config.ATTR_DEVICE_TYPE)
			if deviceType == "Computer" or descendant.Name == "Computer" then
				return descendant
			end
		end
	end
	return nil
end

local function isNearOwnComputer(player: Player): (boolean, string?)
	local plot = PlotService.GetPlot(player)
	if not plot then
		return false, "You do not have an assigned plot."
	end
	local computer = findOwnedComputer(plot)
	if not computer then
		return false, "Computer not found on your plot."
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not (root and root:IsA("BasePart")) then
		return false, "Character not ready."
	end
	local dist = (root.Position - computer:GetPivot().Position).Magnitude
	if dist > Config.COMPUTER_INTERACT_DISTANCE then
		return false, "Move closer to your computer."
	end
	return true, nil
end

local function summarize(state: GameState): Types.GameSummary
	return {
		id = state.id,
		title = state.gameTitle,
		gameType = state.gameType,
		theme = state.theme,
		version = state.version,
		picks = state.picks,
		layout = state.layout,
		toggles = state.toggles,
		cover = state.cover,
		activePlayers = state.activePlayers,
		queuedPlayers = state.queuedPlayers,
		cashPerTick = state.lastCashPerTick,
		visits = math.floor(state.visits),
		move = state.move,
		updateSecondsLeft = if state.updateEndsAt then math.max(0, state.updateEndsAt - os.clock()) else nil,
		isLaunching = state.launchKind ~= nil,
	}
end

-- Says why a player can't use their PC right now, or nil if they can.
function HostingService.CheckComputer(player: Player): string?
	local near, nearErr = isNearOwnComputer(player)
	if not near then
		return nearErr or "Move closer to your computer."
	end
	return if hasPoweredComputer(WiringService.GetSnapshot(player)) then nil else "Connect power to your computer first."
end

local function buildSnapshot(player: Player, studio: Studio): Types.HostingSnapshot
	local state = studio.selected or NO_GAME
	local games: { Types.GameSummary } = {}
	local studioPlayers, studioQueued, studioCashPerTick = 0, 0, 0
	for _, each in studio.games do
		table.insert(games, summarize(each))
		studioPlayers += each.activePlayers
		studioQueued += each.queuedPlayers
		studioCashPerTick += each.lastCashPerTick
	end
	local pc, team = BuildService.GetPcStats(player), TeamService.Get(player)
	local builtPicks, builtLayout = Launches.Combine(state.picks, state.layout, state.held, state.heldLayout)
	local now, today = os.clock(), os.time()
	return {
		cash = EconomyService.GetCash(player),
		hasPublishedGame = studio.selected ~= nil,
		hasPoweredComputer = studio.hasPoweredComputer,
		gameId = state.id,
		games = games,
		gameSlots = Portfolio.GetSlots(Buildings.GetLevel(player)),
		studioPlayers = studioPlayers,
		studioQueued = studioQueued,
		studioCashPerTick = studioCashPerTick,
		gameTitle = state.gameTitle,
		gameType = state.gameType,
		theme = state.theme,
		version = if studio.selected then state.version else 0,
		picks = state.picks,
		layout = state.layout,
		toggles = state.toggles,
		move = state.move,
		cover = state.cover,
		builtPicks = builtPicks,
		builtLayout = builtLayout,
		heldCount = #state.held,
		isHolding = state.isHolding,
		launch = if state.launchKind
			then { kind = state.launchKind, secondsLeft = math.max(0, state.launchEndsAt - now) }
			else nil,
		rushSecondsLeft = if now < state.rushEndsAt then state.rushEndsAt - now else nil,
		rushAdmitted = state.rushAdmitted,
		eventSecondsLeft = if isEventOn(state) then state.eventEndsAt - today else nil,
		eventReadyIn = if today < state.eventReadyAt then state.eventReadyAt - today else nil,
		upgradeLevel = state.upgradeLevel,
		updateCost = getUpdateCost(state),
		updateSeconds = BuildRules.GetUpdateSeconds(getBuiltVersion(state), pc.updateSpeed * Team.GetUpdateSpeed(team)),
		activePlayers = state.activePlayers,
		queuedPlayers = if studio.selected then state.queuedPlayers else 0,
		totalCapacity = studio.totalCapacity,
		onlineServers = studio.onlineServers,
		isViral = state.isViral,
		cashPerPlayer = getCashPerPlayer(state, team),
		cashPerTick = state.lastCashPerTick,
		maxVersion = pc.maxVersion,
		pcTiers = pc.tiers,
		team = team,
		updateSecondsLeft = if state.updateEndsAt then math.max(0, state.updateEndsAt - os.clock()) else nil,
		buildingId = state.buildingId,
		sprint = state.sprint,
		hypeSecondsLeft = if isHyped(state) then state.hypeEndsAt - os.clock() else nil,
	}
end

local function broadcast(player: Player)
	local studio = studioByUserId[player.UserId]
	if not studio then
		return
	end
	local snapshot = buildSnapshot(player, studio)
	player:SetAttribute(Config.ATTR_PLAYERS_HOSTED, snapshot.studioPlayers)
	local plot = PlotService.GetPlot(player)
	if plot then
		-- For the miniature every nearby player sees above the studio.
		local state = studio.selected
		plot.model:SetAttribute(Config.ATTR_SHOWN_GAME, if state then ShownGame.Write(state) else nil)
		plot.model:SetAttribute(Config.ATTR_SHOWN_PLAYERS, if state then state.activePlayers else nil)
		-- For the framed covers on the wall.
		local visits: { string } = {}
		for _, each in studio.games do
			table.insert(visits, Visits.Format(each.visits))
		end
		plot.model:SetAttribute(Config.ATTR_GAME_VISITS, table.concat(visits, ";"))
		-- For the hired developers at their desks. They work on any of the studio's games, this one first.
		local task = if state then state.buildingId else nil
		for _, each in studio.games do
			task = task or each.buildingId
		end
		plot.model:SetAttribute(Config.ATTR_TEAM, table.concat(snapshot.team, ","))
		plot.model:SetAttribute(Config.ATTR_TEAM_TASK, task)
	end
	Remotes.Get().HostingStateUpdated:FireClient(player, snapshot)
	for _, callback in changedCallbacks do
		callback(player)
	end
end

-- Gives each game its part of the studio's player slots. Everyone without a slot waits in that game's line.
local function shareServers(player: Player, studio: Studio)
	local wanted: { number } = {}
	for _, state in studio.games do
		table.insert(wanted, state.activePlayers + state.queuedPlayers)
	end
	local shares = Portfolio.ShareSlots(wanted, studio.totalCapacity)
	for index, state in studio.games do
		state.activePlayers = shares[index]
		state.queuedPlayers = math.min(Config.MAX_QUEUED_PLAYERS, wanted[index] - shares[index])
		state.lastCashPerTick = getPayout(player, state)
	end
end

-- Call after the studio's servers, its games, or their players change.
local function rebalance(player: Player)
	local studio = studioByUserId[player.UserId]
	if not studio then
		return
	end
	local plotSnapshot = WiringService.GetSnapshot(player)
	if plotSnapshot then
		studio.totalCapacity = Team.GetCapacity(TeamService.Get(player), plotSnapshot.totalCapacity)
		studio.onlineServers = plotSnapshot.onlineServers
		studio.hasPoweredComputer = hasPoweredComputer(plotSnapshot)
	end
	shareServers(player, studio)
	broadcast(player)
end

local function runComputerAction(player: Player, actionFn: (studio: Studio) -> Types.ActionResult): Types.ActionResult
	if actionInFlight[player.UserId] then
		return { ok = false, error = "Action already processing." }
	end
	actionInFlight[player.UserId] = true

	local ok, result = pcall(function(): Types.ActionResult
		local near, nearErr = isNearOwnComputer(player)
		if not near then
			return { ok = false, error = nearErr }
		end

		local studio = studioByUserId[player.UserId]
		if not studio then
			return { ok = false, error = "Wait for your game data to load." }
		end
		studio.hasPoweredComputer = hasPoweredComputer(WiringService.GetSnapshot(player))
		if not studio.hasPoweredComputer then
			broadcast(player)
			return { ok = false, error = "Connect power to your computer first." }
		end

		return actionFn(studio)
	end)

	actionInFlight[player.UserId] = nil

	if not ok then
		warn(`[HostingService] Computer action error for {player.Name}: {result}`)
		return { ok = false, error = "Action failed." }
	end
	return result
end

-- For actions on one published game. The client names it, so an action can't land on another game after a switch.
local function runGameAction(player: Player, gameId: any, actionFn: (state: GameState) -> Types.ActionResult): Types.ActionResult
	return runComputerAction(player, function(studio: Studio): Types.ActionResult
		local state = findGame(studio, gameId)
		if not state then
			return { ok = false, error = if #studio.games == 0 then "Publish your game first." else "That game isn't live anymore." }
		end
		return actionFn(state)
	end)
end

-- Publishes into an empty slot and selects the new game. `replaceId` names a live game to put it over instead.
-- That game is lost, so the client asks first.
local function handlePublishGame(player: Player, rawTitle: any, gameType: any, replaceId: any, theme: any): Types.ActionResult
	return runComputerAction(player, function(studio: Studio): Types.ActionResult
		local level = Buildings.GetLevel(player)
		local slots = Portfolio.GetSlots(level)
		local replaced: GameState? = nil
		if typeof(replaceId) == "number" then
			replaced = findGame(studio, replaceId)
			if not replaced then
				return { ok = false, error = "That game isn't live anymore." }
			elseif level < Buildings.GARAGE then
				return { ok = false, error = "Your game is already published." }
			elseif replaced.updateEndsAt then
				return { ok = false, error = "Wait for its update to finish first." }
			elseif replaced.launchKind then
				return { ok = false, error = "Wait for its launch first." }
			end
		elseif #studio.games >= slots then
			return { ok = false, error = if slots == 1 then "Your game is already published." else "Your studio is full. Replace a game instead." }
		end
		if typeof(gameType) ~= "string" or not GameTypes.IsUnlocked(gameType, level) then
			return { ok = false, error = "You haven't unlocked that kind of game yet." }
		end

		local title = GameTypes.Get(gameType).defaultTitle
		if typeof(rawTitle) == "string" then
			local trimmed = string.gsub(rawTitle, "^%s*(.-)%s*$", "%1")
			local length = utf8.len(trimmed)
			if length and length > 0 then
				local cutoff = utf8.offset(trimmed, 29)
				title = if cutoff then string.sub(trimmed, 1, cutoff - 1) else trimmed
			end
		end

		local state = newGame(studio.nextId)
		studio.nextId += 1
		state.gameTitle = title
		state.gameType = gameType
		state.theme = Themes.Get(theme).id
		if replaced then
			state.eventReadyAt = replaced.eventReadyAt -- replacing a game doesn't skip the wait for the next event
			studio.games[table.find(studio.games, replaced) :: number] = state
		else
			table.insert(studio.games, state)
		end
		studio.selected = state
		rebalance(player)
		return { ok = true }
	end)
end

-- Opens another of the studio's games on the PC. Every game keeps running either way.
local function handleSelectGame(player: Player, gameId: any): Types.ActionResult
	return runComputerAction(player, function(studio: Studio): Types.ActionResult
		local state = findGame(studio, gameId)
		if not state then
			return { ok = false, error = "That game isn't live anymore." }
		end
		studio.selected = state
		broadcast(player)
		return { ok = true }
	end)
end

-- Every held update goes live at once.
local function releaseHeld(state: GameState)
	state.picks, state.layout = Launches.Combine(state.picks, state.layout, state.held, state.heldLayout)
	state.version += #state.held
	state.held = {}
	state.heldLayout = {}
	state.isHolding = false
end

-- Updates draw a small burst of new players immediately.
local function welcomePlayers(player: Player, state: GameState)
	local burst = math.min(Config.MAX_QUEUED_PLAYERS - state.queuedPlayers, 2)
	if burst > 0 then
		state.queuedPlayers += burst
	end
	rebalance(player)
end

local function finishUpdate(player: Player, state: GameState, endsAt: number)
	-- The timer is out of date if the update was sped up or finished early.
	if not isStillLive(player, state) or state.updateEndsAt ~= endsAt then
		return
	end
	local id, spotId = state.buildingId, state.buildingSpotId
	state.updateEndsAt = nil
	state.buildingId = nil
	state.buildingSpotId = nil
	state.sprint = nil
	if state.isHolding and id then
		table.insert(state.held, id)
		state.heldLayout[id] = spotId
		broadcast(player)
		return
	end
	if id then
		table.insert(state.picks, id)
		state.layout[id] = spotId
	end
	state.version += 1
	welcomePlayers(player, state)
end

-- Replaces any countdown already running, because finishUpdate ignores timers that don't match the latest end time.
local function startCountdown(player: Player, state: GameState, seconds: number)
	local endsAt = os.clock() + seconds
	state.updateEndsAt = endsAt
	task.delay(seconds, finishUpdate, player, state, endsAt)
end

-- `spotId` is for updates with a choice of spots; see Placements.
local function handleReleaseUpdate(player: Player, gameId: any, featureId: any, spotId: any): Types.ActionResult
	return runGameAction(player, gameId, function(state: GameState): Types.ActionResult

		if state.updateEndsAt then
			return { ok = false, error = "Your update is still being built." }
		end
		local block = Launches.GetBlock(#state.held, state.launchKind)
		if block then
			return { ok = false, error = block }
		end
		local picks, layout = Launches.Combine(state.picks, state.layout, state.held, state.heldLayout)
		local nextVersion = getBuiltVersion(state) + 1
		if typeof(featureId) ~= "string" or not GameTypes.IsOffered(state.gameType, picks, Team.GetOfferCount(TeamService.Get(player)), featureId) then
			return { ok = false, error = "Choose one of the updates on offer." }
		end
		local spotAllowed, chosenSpotId = Placements.Choose(picks, layout, featureId, spotId)
		if not spotAllowed then
			return { ok = false, error = "That spot is taken. Choose another." }
		end
		local pc = BuildService.GetPcStats(player)
		if nextVersion > pc.maxVersion then
			return { ok = false, error = `Your PC needs {BuildRules.GetRamForVersion(nextVersion)} for this update.` }
		end

		local cost = getUpdateCost(state)
		if not EconomyService.TrySpend(player, cost) then
			return { ok = false, error = `Need ${cost} to release an update.` }
		end

		state.buildingId = featureId
		state.buildingSpotId = chosenSpotId
		nextSprintId += 1
		state.sprint = DevSprints.New(nextSprintId, featureId, rng)
		startCountdown(player, state, BuildRules.GetUpdateSeconds(nextVersion - 1, pc.updateSpeed * Team.GetUpdateSpeed(TeamService.Get(player))))
		broadcast(player)
		return { ok = true }
	end)
end

local function handleHire(player: Player, roleId: any): Types.ActionResult
	local problem = HostingService.CheckComputer(player)
	if problem then
		return { ok = false, error = problem }
	end
	local result = TeamService.Hire(player, roleId)
	if result.ok then
		rebalance(player) -- some of them change what the games earn or how many players fit
	end
	return result
end

-- A finished Dev Sprint takes time off the update being built, once.
local function handleFinishSprint(player: Player, gameId: any, sprintId: any, answer: any): Types.ActionResult
	return runGameAction(player, gameId, function(state: GameState): Types.ActionResult
		local sprint, endsAt, buildingId = state.sprint, state.updateEndsAt, state.buildingId
		if not sprint or not endsAt or not buildingId or sprint.id ~= sprintId then
			return { ok = false, error = "That sprint is already over." }
		end
		if not DevSprints.IsCorrect(sprint, buildingId, answer) then
			return { ok = false, error = "That's not the right order." }
		end
		state.sprint = nil
		startCountdown(player, state, math.max(0, endsAt - os.clock()) * (1 - Config.SPRINT_TIME_CUT))
		broadcast(player)
		return { ok = true }
	end)
end

-- Skins are free. They change only looks, apart from the bonus for the hot one.
local function handleSetTheme(player: Player, gameId: any, theme: any): Types.ActionResult
	return runGameAction(player, gameId, function(state: GameState): Types.ActionResult
		if not Themes.Exists(theme) then
			return { ok = false, error = "That skin doesn't exist." }
		end
		state.theme = theme
		state.lastCashPerTick = getPayout(player, state)
		broadcast(player)
		return { ok = true }
	end)
end

-- Extras are free to switch. Each one trades players against cash per player.
local function handleSetToggle(player: Player, gameId: any, id: any, isOn: any): Types.ActionResult
	return runGameAction(player, gameId, function(state: GameState): Types.ActionResult
		if typeof(isOn) ~= "boolean" or not GameToggles.Exists(state.gameType, id) then
			return { ok = false, error = "Your game doesn't have that extra." }
		end
		state.toggles[id] = if isOn then true else nil
		state.lastCashPerTick = getPayout(player, state)
		broadcast(player)
		return { ok = true }
	end)
end

-- The player chooses the angle and the badge. Everything else in the shot is their live game right now.
local function handleSaveCover(player: Player, gameId: any, rawFraming: any, badgeId: any): Types.ActionResult
	return runGameAction(player, gameId, function(state: GameState): Types.ActionResult
		local framing = Covers.ReadFraming(rawFraming)
		if not framing or (badgeId ~= nil and not Covers.GetBadge(state.gameType, badgeId)) then
			return { ok = false, error = "That cover didn't work. Try again." }
		end
		state.cover = {
			version = state.version,
			picks = table.clone(state.picks),
			layout = table.clone(state.layout),
			toggles = table.clone(state.toggles),
			theme = state.theme,
			gpuTier = BuildService.GetPcStats(player).tiers.gpu,
			framing = framing,
			badge = badgeId,
		}
		broadcast(player)
		return { ok = true }
	end)
end

-- While holding, finished updates wait to be launched together. Letting go of a single one releases it as usual.
local function handleSetHolding(player: Player, gameId: any, isHolding: any): Types.ActionResult
	return runGameAction(player, gameId, function(state: GameState): Types.ActionResult
		if typeof(isHolding) ~= "boolean" then
			return { ok = false, error = "Action failed." }
		end
		if state.launchKind == "bundle" then
			return { ok = false, error = "Your big update is launching!" }
		end
		if isHolding then
			state.isHolding = true
			broadcast(player)
		elseif #state.held >= Launches.FEWEST_UPDATES then
			return { ok = false, error = "Ship your updates together." }
		elseif #state.held > 0 then
			releaseHeld(state)
			welcomePlayers(player, state)
		else
			state.isHolding = false
			broadcast(player)
		end
		return { ok = true }
	end)
end

-- Sends everyone at once. Free slots fill first, and the line never goes past its limit.
local function sendRush(player: Player, state: GameState, count: number)
	local before = state.activePlayers
	state.queuedPlayers += count
	state.rushEndsAt = os.clock() + Team.GetRushSeconds(TeamService.Get(player))
	state.rushAdmitted = 0
	rebalance(player)
	state.rushAdmitted = math.max(0, state.activePlayers - before)
	broadcast(player)
end

local function finishLaunch(player: Player, state: GameState, endsAt: number)
	if not isStillLive(player, state) or not state.launchKind or state.launchEndsAt ~= endsAt then
		return
	end
	local kind = state.launchKind
	state.launchKind = nil
	if kind == "bundle" then
		local count = #state.held
		releaseHeld(state)
		sendRush(player, state, count * Config.LAUNCH_PLAYERS_PER_UPDATE)
	else
		state.eventEndsAt = os.time() + Config.EVENT_SECONDS
		state.eventReadyAt = state.eventEndsAt + Config.EVENT_COOLDOWN_SECONDS
		state.raceBest = nil
		sendRush(player, state, Config.EVENT_PLAYERS)
	end
end

local function handleStartLaunch(player: Player, gameId: any, kind: any): Types.ActionResult
	return runGameAction(player, gameId, function(state: GameState): Types.ActionResult
		if state.launchKind then
			return { ok = false, error = "Your launch is already counting down." }
		end
		if kind == "bundle" then
			if state.updateEndsAt then
				return { ok = false, error = "Wait for your update to finish first." }
			elseif #state.held < Launches.FEWEST_UPDATES then
				return { ok = false, error = `Hold at least {Launches.FEWEST_UPDATES} updates first.` }
			end
		elseif kind == "event" then
			if os.time() < state.eventReadyAt then
				return { ok = false, error = "The next event isn't ready yet." }
			end
		else
			return { ok = false, error = "Action failed." }
		end
		local endsAt = os.clock() + Config.LAUNCH_COUNTDOWN_SECONDS
		state.launchKind = kind
		state.launchEndsAt = endsAt
		task.delay(Config.LAUNCH_COUNTDOWN_SECONDS, finishLaunch, player, state, endsAt)
		broadcast(player)
		return { ok = true }
	end)
end

-- `updateCount` is how many updates the course has. It can be behind the live game if an update landed mid-playtest.
local function handleStartPlaytest(player: Player, gameId: any, updateCount: any, isRace: any)
	local studio = studioByUserId[player.UserId]
	if not studio then
		return
	end
	studio.playtest = nil
	local state = findGame(studio, gameId)
	if state and state.gameType == "obby" and typeof(updateCount) == "number"
		and updateCount >= 0 and updateCount <= #state.picks and updateCount % 1 == 0
	then
		studio.playtest = {
			game = state,
			startedAt = os.clock(),
			picks = table.move(state.picks, 1, updateCount, 1, {}),
			raceStartsAt = if isRace == true and isEventOn(state) then os.clock() + Config.RACE_HOLD_SECONDS else nil,
		}
	end
end

local function isAtFinish(player: Player, picks: GameTypes.Picks, layout: Placements.Layout): boolean
	local plot = PlotService.GetPlot(player)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not plot or not (root and root:IsA("BasePart")) then
		return false
	end
	local position = root.Position - plot.model:GetPivot().Position - Config.PLAYTEST_OFFSET
	local finishX, finishY = ObbyCourse.GetFinish(picks, layout)
	-- Loose, because the server sees a moving player slightly late.
	return math.abs(position.X - finishX) < 12 and math.abs(position.Y - finishY) < 12 and math.abs(position.Z) < 12
end

-- The course exists only on the client, so the server checks the time taken and that the player is at the finish.
local function handleFinishPlaytest(player: Player): Types.PlaytestResult
	local studio = studioByUserId[player.UserId]
	local run = if studio then studio.playtest else nil
	if not studio or not run or not isStillLive(player, run.game) then
		return { ok = false, error = "Start your obby first." }
	end
	studio.playtest = nil
	-- The reward goes to the game that was played, whichever one is open on the PC.
	local state = run.game
	local now = os.clock()
	local raceStartsAt = run.raceStartsAt
	if now - (raceStartsAt or run.startedAt) < Config.PLAYTEST_MIN_SECONDS or not isAtFinish(player, run.picks, state.layout) then
		return { ok = false, error = "That run didn't count. Try again." }
	end

	local raceSeconds: number? = nil
	if raceStartsAt and isEventOn(state) then
		raceSeconds = now - raceStartsAt
		state.raceBest = math.min(state.raceBest or math.huge, now - raceStartsAt)
	end
	state.hypeEndsAt = now + Config.HYPE_SECONDS
	local endsAt = state.updateEndsAt
	if endsAt then
		finishUpdate(player, state, endsAt)
	else
		broadcast(player)
	end
	return { ok = true, finishedUpdate = endsAt ~= nil, raceSeconds = raceSeconds, raceBest = state.raceBest }
end

-- Moves the number of players who want one game toward its demand. They still need slots; see shareServers.
local function stepDemand(state: GameState, studioDemand: number, fame: number, now: number)
	local updateBonus = GameTypes.GetBonuses(state.picks)
	local toggleBonus = GameToggles.GetBonuses(state.picks, state.toggles)
	local viralChance = math.min(0.25, Config.VIRAL_CHANCE_PER_TICK + math.max(0, state.version - 1) * 0.015)

	if state.isViral and now >= state.viralEndsAt then
		state.isViral = false
		state.nextViralAllowedAt = now + Config.VIRAL_COOLDOWN_SECONDS
	elseif not state.isViral and now >= state.nextViralAllowedAt then
		if rng:NextNumber() < viralChance then
			state.isViral = true
			state.viralEndsAt = now + Config.VIRAL_DURATION_SECONDS
		end
	end

	local isRush = now < state.rushEndsAt
	local baseDemand = rng:NextInteger(Config.BASE_DEMAND_MIN, Config.BASE_DEMAND_MAX)
		+ GameTypes.Get(state.gameType).demand + updateBonus + toggleBonus + studioDemand
	local targetDemand = math.round(
		math.max(1, baseDemand) * fame
			* (if state.isViral then Config.VIRAL_DEMAND_MULTIPLIER else 1)
			* (if isHyped(state) then Config.HYPE_DEMAND_MULTIPLIER else 1)
			* (if isRush then Config.RUSH_DEMAND_MULTIPLIER else 1)
	)

	-- Drift total interest (active + queued) toward target demand
	local currentTotal = state.activePlayers + state.queuedPlayers
	if currentTotal < targetDemand then
		local arrivals = math.min(if state.isViral or isRush then 3 else 1, targetDemand - currentTotal)
		state.queuedPlayers = math.min(Config.MAX_QUEUED_PLAYERS, state.queuedPlayers + arrivals)
	elseif currentTotal > targetDemand then
		if state.queuedPlayers > 0 then
			state.queuedPlayers = math.max(0, state.queuedPlayers - 1)
		elseif state.activePlayers > 0 then
			state.activePlayers = math.max(0, state.activePlayers - 1)
		end
	end
end

local function addVisits(studio: Studio, state: GameState, count: number)
	state.visits += count
	studio.totalVisits += count
end

local function stepPlayer(player: Player, now: number)
	local studio = studioByUserId[player.UserId]
	if not studio or #studio.games == 0 then
		return
	end
	local studioDemand = BuildService.GetPcStats(player).demand + Team.GetDemand(TeamService.Get(player))
	local fame = Buildings.Get(Buildings.GetLevel(player)).fame * Team.GetDemandMultiplier(TeamService.Get(player))
	for _, state in studio.games do
		stepDemand(state, studioDemand, fame, now)
	end
	shareServers(player, studio)
	local payout = 0
	for _, state in studio.games do
		payout += state.lastCashPerTick
		addVisits(studio, state, state.activePlayers * Config.HOSTING_TICK_SECONDS / Config.VISIT_SECONDS)
	end
	if payout > 0 then
		EconomyService.AddCash(player, payout)
	else
		broadcast(player)
	end
end

function HostingService.GetSnapshot(player: Player): Types.HostingSnapshot
	return buildSnapshot(player, studioByUserId[player.UserId] or newStudio())
end

-- Runs after anything about a player's games may have changed, which is at least once a second. It must not yield.
function HostingService.OnChanged(callback: (player: Player) -> ())
	table.insert(changedCallbacks, callback)
end

local function describeForVisitor(owner: Player, state: GameState, visitorId: number): Types.KioskGame
	return {
		id = state.id,
		title = state.gameTitle,
		gameType = state.gameType,
		theme = state.theme,
		version = state.version,
		picks = state.picks,
		layout = state.layout,
		toggles = state.toggles,
		cover = state.cover,
		gpuTier = BuildService.GetPcStats(owner).tiers.gpu,
		likes = state.likeCount,
		move = state.move,
		isLiked = state.likes[visitorId] == true,
	}
end

-- Puts a recorded move in one game and returns why not if it can't. MocapService checks the stage.
function HostingService.SetMove(player: Player, gameId: any, moveId: string): string?
	local studio = studioByUserId[player.UserId]
	local state = if studio then findGame(studio, gameId) else nil
	if not state then
		return "That game isn't live anymore."
	end
	state.move = moveId
	state.lastCashPerTick = getPayout(player, state)
	broadcast(player)
	return nil
end

function HostingService.HasGame(player: Player, gameId: any): boolean
	local studio = studioByUserId[player.UserId]
	return studio ~= nil and findGame(studio, gameId) ~= nil
end

-- The studio's published games as another player sees them, and the one selected on the PC.
-- Titles are exactly as typed. KioskService filters them before anyone else sees them.
function HostingService.GetPublicGames(owner: Player, visitorId: number): ({ Types.KioskGame }, number)
	local studio = studioByUserId[owner.UserId]
	local games: { Types.KioskGame } = {}
	if studio then
		for _, state in studio.games do
			table.insert(games, describeForVisitor(owner, state, visitorId))
		end
	end
	return games, if studio and studio.selected then studio.selected.id else 0
end

-- What a visitor needs to play one game. Nothing here touches the owner's playtest, so a visit never earns rewards.
function HostingService.GetVisit(owner: Player, gameId: any, visitorId: number): Types.VisitResult
	local studio = studioByUserId[owner.UserId]
	local state = if studio then findGame(studio, gameId) else nil
	if not state then
		return { ok = false, error = "That game isn't live anymore." }
	end
	return {
		ok = true,
		game = describeForVisitor(owner, state, visitorId),
		pcTiers = BuildService.GetPcStats(owner).tiers,
		activePlayers = state.activePlayers,
		eventSecondsLeft = if isEventOn(state) then state.eventEndsAt - os.time() else nil,
	}
end

-- A real player came to play. KioskService calls this once for each visitor and game.
function HostingService.CountVisitor(owner: Player, gameId: number)
	local studio = studioByUserId[owner.UserId]
	local state = if studio then findGame(studio, gameId) else nil
	if studio and state then
		addVisits(studio, state, 1)
	end
end

function HostingService.GetTotalVisits(player: Player): number
	local studio = studioByUserId[player.UserId]
	return if studio then math.floor(studio.totalVisits) else 0
end

-- One thumbs-up for each player. Asking for the same thing twice changes nothing.
function HostingService.SetLike(owner: Player, gameId: any, visitorId: number, isLiked: boolean): Types.LikeResult
	local studio = studioByUserId[owner.UserId]
	local state = if studio then findGame(studio, gameId) else nil
	if not state then
		return { ok = false, error = "That game isn't live anymore." }
	end
	if (state.likes[visitorId] == true) ~= isLiked then
		if isLiked and state.likeCount >= Config.MAX_LIKES then
			return { ok = false, error = "This game can't hold any more likes!" }
		end
		state.likes[visitorId] = if isLiked then true else nil
		state.likeCount += if isLiked then 1 else -1
		broadcast(owner)
	end
	return { ok = true, likes = state.likeCount }
end

-- An update that is still building is already paid for, so it saves as finished.
local function getSavedGame(state: GameState): SaveData.SavedGame
	local picks, layout = table.clone(state.picks), table.clone(state.layout)
	local held, heldLayout = table.clone(state.held), table.clone(state.heldLayout)
	local version = state.version
	local likes: { number } = {}
	for userId in state.likes do
		table.insert(likes, userId)
	end
	local buildingId = state.buildingId
	if buildingId and state.isHolding then
		table.insert(held, buildingId)
		heldLayout[buildingId] = state.buildingSpotId
	elseif buildingId then
		table.insert(picks, buildingId)
		layout[buildingId] = state.buildingSpotId
		version += 1
	end
	return {
		id = state.id,
		title = state.gameTitle,
		gameType = state.gameType,
		theme = state.theme,
		picks = picks,
		layout = layout,
		held = held,
		heldLayout = heldLayout,
		isHolding = state.isHolding,
		eventEndsAt = state.eventEndsAt,
		eventReadyAt = state.eventReadyAt,
		toggles = table.clone(state.toggles),
		cover = state.cover,
		version = version,
		upgradeLevel = state.upgradeLevel,
		visits = math.floor(state.visits),
		move = state.move,
		likes = likes,
	}
end

function HostingService.GetSavePortfolio(player: Player): SaveData.Portfolio
	local studio = studioByUserId[player.UserId] or newStudio()
	local games: { SaveData.SavedGame } = {}
	for _, state in studio.games do
		table.insert(games, getSavedGame(state))
	end
	return {
		games = games,
		selectedId = if studio.selected then studio.selected.id else 0,
		nextId = studio.nextId,
		totalVisits = math.floor(studio.totalVisits),
	}
end

local function restoreGame(saved: SaveData.SavedGame): GameState
	local state = newGame(saved.id)
	state.gameTitle = saved.title
	state.gameType = saved.gameType
	state.theme = saved.theme
	state.version = saved.version
	state.picks = table.clone(saved.picks)
	state.layout = table.clone(saved.layout)
	state.held = table.clone(saved.held)
	state.heldLayout = table.clone(saved.heldLayout)
	state.isHolding = saved.isHolding
	state.eventEndsAt = saved.eventEndsAt
	state.eventReadyAt = saved.eventReadyAt
	state.toggles = table.clone(saved.toggles)
	state.cover = saved.cover
	state.upgradeLevel = saved.upgradeLevel
	for _, userId in saved.likes do
		state.likes[userId] = true
	end
	state.likeCount = #saved.likes
	state.visits = saved.visits
	state.move = saved.move
	return state
end

function HostingService.StartPlayer(player: Player, portfolio: SaveData.Portfolio)
	local studio = newStudio()
	studio.nextId = portfolio.nextId
	studio.totalVisits = portfolio.totalVisits
	for _, saved in portfolio.games do
		table.insert(studio.games, restoreGame(saved))
	end
	studio.selected = findGame(studio, portfolio.selectedId)
	studioByUserId[player.UserId] = studio
	rebalance(player)
end

function HostingService.StopPlayer(player: Player)
	studioByUserId[player.UserId] = nil
	actionInFlight[player.UserId] = nil
end

function HostingService.Init()
	if initialized then
		return
	end
	initialized = true

	local remotes = Remotes.Get()
	remotes.PublishGame.OnServerInvoke = handlePublishGame
	remotes.SelectGame.OnServerInvoke = handleSelectGame
	remotes.ReleaseUpdate.OnServerInvoke = handleReleaseUpdate
	remotes.FinishSprint.OnServerInvoke = handleFinishSprint
	remotes.HireDev.OnServerInvoke = handleHire
	remotes.SetToggle.OnServerInvoke = handleSetToggle
	remotes.SaveCover.OnServerInvoke = handleSaveCover
	remotes.SetHolding.OnServerInvoke = handleSetHolding
	remotes.StartLaunch.OnServerInvoke = handleStartLaunch
	remotes.SetTheme.OnServerInvoke = handleSetTheme
	remotes.StartPlaytest.OnServerEvent:Connect(handleStartPlaytest)
	remotes.FinishPlaytest.OnServerInvoke = handleFinishPlaytest
	remotes.GetHostingState.OnServerInvoke = function(player: Player): Types.HostingSnapshot
		return HostingService.GetSnapshot(player)
	end

	WiringService.OnStateChanged(function(player, snapshot)
		if WiringService.GetSnapshot(player) == snapshot then
			rebalance(player)
		end
	end)

	EconomyService.OnCashChanged(function(player)
		broadcast(player)
	end)

	task.spawn(function()
		while true do
			task.wait(Config.HOSTING_TICK_SECONDS)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				stepPlayer(player, now)
			end
		end
	end)
end

return HostingService
