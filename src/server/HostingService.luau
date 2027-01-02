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
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Themes = require(ReplicatedStorage.Shared.Themes)
local Trending = require(ReplicatedStorage.Shared.Trending)
local Types = require(ReplicatedStorage.Shared.Types)
local BuildService = require(script.Parent.BuildService)
local EconomyService = require(script.Parent.EconomyService)
local PlotService = require(script.Parent.PlotService)
local SaveData = require(script.Parent.SaveData)
local WiringService = require(script.Parent.WiringService)

type PlayerHostingState = {
	hasPublishedGame: boolean,
	hasPoweredComputer: boolean,
	gameTitle: string,
	gameType: string,
	theme: string,
	version: number, -- 0 before publish, 1 = v1.0, 2 = v1.1, ...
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
	toggles: GameToggles.Toggles,
	upgradeLevel: number, -- starts at 1
	activePlayers: number,
	queuedPlayers: number,
	totalCapacity: number,
	onlineServers: number,
	isViral: boolean,
	viralEndsAt: number,
	nextViralAllowedAt: number,
	lastCashPerTick: number,
	updateEndsAt: number?, -- os.clock() time; the update is already paid for
	buildingId: string?,
	buildingSpotId: string?,
	sprint: DevSprints.Sprint?, -- for the update being built, until it's done
	playtestStartedAt: number?,
	playtestPicks: GameTypes.Picks, -- the updates in the course being run
	raceStartsAt: number?, -- set if that run is for an Obby Race
	raceBest: number?,
	hypeEndsAt: number,
}

local HostingService = {}

local hostingByUserId: { [number]: PlayerHostingState } = {}
local actionInFlight: { [number]: boolean } = {}
local rng = Random.new()
local initialized = false
local nextSprintId = 0

local function newState(): PlayerHostingState
	return {
		hasPublishedGame = false,
		hasPoweredComputer = false,
		gameTitle = GameTypes.Get(GameTypes.DEFAULT).defaultTitle,
		gameType = GameTypes.DEFAULT,
		theme = Themes.DEFAULT,
		version = 0,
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
		queuedPlayers = 0,
		totalCapacity = 0,
		onlineServers = 0,
		isViral = false,
		viralEndsAt = 0,
		nextViralAllowedAt = 0,
		lastCashPerTick = 0,
		playtestPicks = {},
		hypeEndsAt = 0,
	}
end

-- The live version plus every update held for a launch.
local function getBuiltVersion(state: PlayerHostingState): number
	return state.version + #state.held
end

local function getUpdateCost(state: PlayerHostingState): number
	local idx = math.max(1, getBuiltVersion(state)) -- v1->v2 uses index 1 ($45), v2->v3 uses index 2 ($110), ...
	local costs = Config.UPDATE_COSTS
	local cost = if idx <= #costs then costs[idx] else costs[#costs] + (idx - #costs) * Config.UPDATE_COST_STEP
	return cost * GameTypes.Get(state.gameType).costMultiplier
end

local function getCashPerPlayer(state: PlayerHostingState): number
	local _, updateBonus = GameTypes.GetBonuses(state.picks)
	local _, toggleBonus = GameToggles.GetBonuses(state.picks, state.toggles)
	local upgradeBonus = math.max(0, state.upgradeLevel - 1) * Config.CASH_BONUS_PER_UPGRADE
	return math.max(1, GameTypes.Get(state.gameType).cashPerPlayer + updateBonus + toggleBonus + upgradeBonus)
end

local function isHyped(state: PlayerHostingState): boolean
	return os.clock() < state.hypeEndsAt
end

local function isEventOn(state: PlayerHostingState): boolean
	return state.hasPublishedGame and os.time() < state.eventEndsAt
end

-- What the game earns each tick, for both the PC's numbers and the cash paid out.
local function getPayout(state: PlayerHostingState): number
	return Trending.Apply(state.activePlayers * getCashPerPlayer(state), state.theme)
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

local function buildSnapshot(player: Player, state: PlayerHostingState): Types.HostingSnapshot
	local pc = BuildService.GetPcStats(player)
	local builtPicks, builtLayout = Launches.Combine(state.picks, state.layout, state.held, state.heldLayout)
	local now, today = os.clock(), os.time()
	return {
		cash = EconomyService.GetCash(player),
		hasPublishedGame = state.hasPublishedGame,
		hasPoweredComputer = state.hasPoweredComputer,
		gameTitle = state.gameTitle,
		gameType = state.gameType,
		theme = state.theme,
		version = state.version,
		picks = state.picks,
		layout = state.layout,
		toggles = state.toggles,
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
		updateSeconds = BuildRules.GetUpdateSeconds(getBuiltVersion(state), pc.updateSpeed),
		activePlayers = state.activePlayers,
		queuedPlayers = state.queuedPlayers,
		totalCapacity = state.totalCapacity,
		onlineServers = state.onlineServers,
		isViral = state.isViral,
		cashPerPlayer = getCashPerPlayer(state),
		cashPerTick = state.lastCashPerTick,
		maxVersion = pc.maxVersion,
		pcTiers = pc.tiers,
		updateSecondsLeft = if state.updateEndsAt then math.max(0, state.updateEndsAt - os.clock()) else nil,
		buildingId = state.buildingId,
		sprint = state.sprint,
		hypeSecondsLeft = if isHyped(state) then state.hypeEndsAt - os.clock() else nil,
	}
end

local function broadcast(player: Player)
	local state = hostingByUserId[player.UserId]
	if not state then
		return
	end
	player:SetAttribute(Config.ATTR_PLAYERS_HOSTED, state.activePlayers)
	Remotes.Get().HostingStateUpdated:FireClient(player, buildSnapshot(player, state))
end

local function rebalanceCapacity(player: Player, snapshot: Types.PlotSnapshot)
	local state = hostingByUserId[player.UserId]
	if not state then
		return
	end
	state.totalCapacity = snapshot.totalCapacity
	state.onlineServers = snapshot.onlineServers
	state.hasPoweredComputer = hasPoweredComputer(snapshot)

	if not state.hasPublishedGame then
		state.activePlayers = 0
		state.queuedPlayers = 0
		state.lastCashPerTick = 0
		broadcast(player)
		return
	end

	-- If capacity dropped (e.g. unplugged Ethernet/power), move excess players back to queue
	if state.activePlayers > state.totalCapacity then
		local displaced = state.activePlayers - state.totalCapacity
		state.activePlayers = state.totalCapacity
		state.queuedPlayers = math.min(Config.MAX_QUEUED_PLAYERS, state.queuedPlayers + displaced)
	end

	-- If capacity grew (e.g. server came online), admit waiting NPCs immediately
	local freeSlots = state.totalCapacity - state.activePlayers
	if freeSlots > 0 and state.queuedPlayers > 0 then
		local admitted = math.min(freeSlots, state.queuedPlayers)
		state.activePlayers += admitted
		state.queuedPlayers -= admitted
	end

	state.lastCashPerTick = getPayout(state)
	broadcast(player)
end

local function runComputerAction(player: Player, actionFn: (state: PlayerHostingState) -> Types.ActionResult): Types.ActionResult
	if actionInFlight[player.UserId] then
		return { ok = false, error = "Action already processing." }
	end
	actionInFlight[player.UserId] = true

	local ok, result = pcall(function(): Types.ActionResult
		local near, nearErr = isNearOwnComputer(player)
		if not near then
			return { ok = false, error = nearErr }
		end

		local plotSnapshot = WiringService.GetSnapshot(player)
		local state = hostingByUserId[player.UserId]
		if not state then
			return { ok = false, error = "Wait for your game data to load." }
		end
		state.hasPoweredComputer = hasPoweredComputer(plotSnapshot)
		if not state.hasPoweredComputer then
			broadcast(player)
			return { ok = false, error = "Connect power to your computer first." }
		end

		return actionFn(state)
	end)

	actionInFlight[player.UserId] = nil

	if not ok then
		warn(`[HostingService] Computer action error for {player.Name}: {result}`)
		return { ok = false, error = "Action failed." }
	end
	return result
end

-- `replace` publishes a new game over the current one. Its updates are lost, so the client asks first.
local function handlePublishGame(player: Player, rawTitle: any, gameType: any, replace: any, theme: any): Types.ActionResult
	return runComputerAction(player, function(state: PlayerHostingState): Types.ActionResult
		local rebirthLevel = player:GetAttribute(Config.ATTR_REBIRTH_LEVEL)
		local level = if typeof(rebirthLevel) == "number" then rebirthLevel else 0
		if state.hasPublishedGame and (replace ~= true or level < 1) then
			return { ok = false, error = "Your game is already published." }
		end
		if state.updateEndsAt then
			return { ok = false, error = "Wait for your update to finish first." }
		end
		if state.launchKind then
			return { ok = false, error = "Wait for your launch first." }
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

		state.hasPublishedGame = true
		state.gameTitle = title
		state.gameType = gameType
		state.theme = Themes.Get(theme).id
		state.version = 1
		state.picks = {}
		state.layout = {}
		state.toggles = {}
		state.cover = nil
		state.held = {}
		state.heldLayout = {}
		state.isHolding = false
		state.eventEndsAt = 0 -- the wait for the next event stays
		state.rushEndsAt = 0
		state.upgradeLevel = 1
		state.nextViralAllowedAt = os.clock() + Config.VIRAL_COOLDOWN_SECONDS
		-- Seed initial demand so players immediately see NPCs arriving/queueing
		state.activePlayers = 0
		state.queuedPlayers = Config.BASE_DEMAND_MIN
		state.isViral = false
		state.hypeEndsAt = 0

		local plotSnapshot = WiringService.GetSnapshot(player)
		if plotSnapshot then
			rebalanceCapacity(player, plotSnapshot)
		else
			broadcast(player)
		end

		return { ok = true }
	end)
end

-- Every held update goes live at once.
local function releaseHeld(state: PlayerHostingState)
	state.picks, state.layout = Launches.Combine(state.picks, state.layout, state.held, state.heldLayout)
	state.version += #state.held
	state.held = {}
	state.heldLayout = {}
	state.isHolding = false
end

-- Updates draw a small burst of new players immediately.
local function welcomePlayers(player: Player, state: PlayerHostingState)
	local burst = math.min(Config.MAX_QUEUED_PLAYERS - state.queuedPlayers, 2)
	if burst > 0 then
		state.queuedPlayers += burst
	end
	local plotSnapshot = WiringService.GetSnapshot(player)
	if plotSnapshot then
		rebalanceCapacity(player, plotSnapshot)
	else
		broadcast(player)
	end
end

local function finishUpdate(player: Player, state: PlayerHostingState, endsAt: number)
	-- The player left, rebirthed, or already finished this update by beating their game.
	if hostingByUserId[player.UserId] ~= state or state.updateEndsAt ~= endsAt then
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
local function startCountdown(player: Player, state: PlayerHostingState, seconds: number)
	local endsAt = os.clock() + seconds
	state.updateEndsAt = endsAt
	task.delay(seconds, finishUpdate, player, state, endsAt)
end

-- `spotId` is for updates with a choice of spots; see Placements.
local function handleReleaseUpdate(player: Player, featureId: any, spotId: any): Types.ActionResult
	return runComputerAction(player, function(state: PlayerHostingState): Types.ActionResult
		if not state.hasPublishedGame then
			return { ok = false, error = "Publish your game first." }
		end

		if state.updateEndsAt then
			return { ok = false, error = "Your update is still being built." }
		end
		local block = Launches.GetBlock(#state.held, state.launchKind)
		if block then
			return { ok = false, error = block }
		end
		local picks, layout = Launches.Combine(state.picks, state.layout, state.held, state.heldLayout)
		local nextVersion = getBuiltVersion(state) + 1
		if typeof(featureId) ~= "string" or not GameTypes.IsOffered(state.gameType, picks, featureId) then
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
		startCountdown(player, state, BuildRules.GetUpdateSeconds(nextVersion - 1, pc.updateSpeed))
		broadcast(player)
		return { ok = true }
	end)
end

-- A finished Dev Sprint takes time off the update being built, once.
local function handleFinishSprint(player: Player, sprintId: any, answer: any): Types.ActionResult
	return runComputerAction(player, function(state: PlayerHostingState): Types.ActionResult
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
local function handleSetTheme(player: Player, theme: any): Types.ActionResult
	return runComputerAction(player, function(state: PlayerHostingState): Types.ActionResult
		if not state.hasPublishedGame then
			return { ok = false, error = "Publish your game first." }
		end
		if not Themes.Exists(theme) then
			return { ok = false, error = "That skin doesn't exist." }
		end
		state.theme = theme
		state.lastCashPerTick = getPayout(state)
		broadcast(player)
		return { ok = true }
	end)
end

-- Extras are free to switch. Each one trades players against cash per player.
local function handleSetToggle(player: Player, id: any, isOn: any): Types.ActionResult
	return runComputerAction(player, function(state: PlayerHostingState): Types.ActionResult
		if not state.hasPublishedGame then
			return { ok = false, error = "Publish your game first." }
		end
		if typeof(isOn) ~= "boolean" or not GameToggles.Exists(state.gameType, id) then
			return { ok = false, error = "Your game doesn't have that extra." }
		end
		state.toggles[id] = if isOn then true else nil
		state.lastCashPerTick = getPayout(state)
		broadcast(player)
		return { ok = true }
	end)
end

-- The player chooses the angle and the badge. Everything else in the shot is their live game right now.
local function handleSaveCover(player: Player, rawFraming: any, badgeId: any): Types.ActionResult
	return runComputerAction(player, function(state: PlayerHostingState): Types.ActionResult
		if not state.hasPublishedGame then
			return { ok = false, error = "Publish your game first." }
		end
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
local function handleSetHolding(player: Player, isHolding: any): Types.ActionResult
	return runComputerAction(player, function(state: PlayerHostingState): Types.ActionResult
		if not state.hasPublishedGame then
			return { ok = false, error = "Publish your game first." }
		end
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
local function sendRush(player: Player, state: PlayerHostingState, count: number)
	local arrived = state.queuedPlayers + count
	local admitted = math.clamp(state.totalCapacity - state.activePlayers, 0, arrived)
	state.activePlayers += admitted
	state.queuedPlayers = math.min(Config.MAX_QUEUED_PLAYERS, arrived - admitted)
	state.rushAdmitted = admitted
	state.rushEndsAt = os.clock() + Config.RUSH_SECONDS
	state.lastCashPerTick = getPayout(state)
	broadcast(player)
end

local function finishLaunch(player: Player, state: PlayerHostingState, endsAt: number)
	-- The player left or rebirthed, or this launch already went.
	if hostingByUserId[player.UserId] ~= state or not state.launchKind or state.launchEndsAt ~= endsAt then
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

local function handleStartLaunch(player: Player, kind: any): Types.ActionResult
	return runComputerAction(player, function(state: PlayerHostingState): Types.ActionResult
		if not state.hasPublishedGame then
			return { ok = false, error = "Publish your game first." }
		end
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
local function handleStartPlaytest(player: Player, updateCount: any, isRace: any)
	local state = hostingByUserId[player.UserId]
	if not state then
		return
	end
	state.playtestStartedAt = nil
	state.raceStartsAt = nil
	if state.hasPublishedGame and state.gameType == "obby" and typeof(updateCount) == "number"
		and updateCount >= 0 and updateCount <= #state.picks and updateCount % 1 == 0
	then
		state.playtestStartedAt = os.clock()
		state.playtestPicks = table.move(state.picks, 1, updateCount, 1, {})
		if isRace == true and isEventOn(state) then
			state.raceStartsAt = os.clock() + Config.RACE_HOLD_SECONDS
		end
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
	local state = hostingByUserId[player.UserId]
	local startedAt = if state then state.playtestStartedAt else nil
	if not state or not startedAt then
		return { ok = false, error = "Start your obby first." }
	end
	state.playtestStartedAt = nil
	local now = os.clock()
	local raceStartsAt = state.raceStartsAt
	if now - (raceStartsAt or startedAt) < Config.PLAYTEST_MIN_SECONDS or not isAtFinish(player, state.playtestPicks, state.layout) then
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

local function stepPlayer(player: Player, now: number)
	local state = hostingByUserId[player.UserId]
	if not state or not state.hasPublishedGame then
		return
	end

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
		+ GameTypes.Get(state.gameType).demand + updateBonus + toggleBonus + BuildService.GetPcStats(player).demand
	local targetDemand = math.round(
		math.max(1, baseDemand)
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

	-- Admit queued NPCs into any free slots
	local freeSlots = state.totalCapacity - state.activePlayers
	if freeSlots > 0 and state.queuedPlayers > 0 then
		local admitted = math.min(freeSlots, state.queuedPlayers)
		state.activePlayers += admitted
		state.queuedPlayers -= admitted
	end

	local payout = getPayout(state)
	state.lastCashPerTick = payout
	if payout > 0 then
		EconomyService.AddCash(player, payout)
	else
		broadcast(player)
	end
end

function HostingService.GetSnapshot(player: Player): Types.HostingSnapshot
	local state = hostingByUserId[player.UserId] or newState()
	return buildSnapshot(player, state)
end

-- An update that is still building is already paid for, so it saves as finished.
function HostingService.GetSaveProgress(player: Player): SaveData.GameProgress
	local state = hostingByUserId[player.UserId] or newState()
	local picks, layout = table.clone(state.picks), table.clone(state.layout)
	local held, heldLayout = table.clone(state.held), table.clone(state.heldLayout)
	local version = state.version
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
	}
end

function HostingService.StartPlayer(player: Player, progress: SaveData.GameProgress)
	local state = newState()
	state.gameTitle = progress.title
	state.gameType = progress.gameType
	state.theme = progress.theme
	state.version = progress.version
	state.picks = table.clone(progress.picks)
	state.layout = table.clone(progress.layout)
	state.held = table.clone(progress.held)
	state.heldLayout = table.clone(progress.heldLayout)
	state.isHolding = progress.isHolding
	state.eventEndsAt = progress.eventEndsAt
	state.eventReadyAt = progress.eventReadyAt
	state.toggles = table.clone(progress.toggles)
	state.cover = progress.cover
	state.upgradeLevel = progress.upgradeLevel
	state.hasPublishedGame = progress.version > 0
	if state.hasPublishedGame then
		state.queuedPlayers = Config.BASE_DEMAND_MIN
		state.nextViralAllowedAt = os.clock() + Config.VIRAL_COOLDOWN_SECONDS
	end
	hostingByUserId[player.UserId] = state
	local wiring = WiringService.GetSnapshot(player)
	if wiring then
		rebalanceCapacity(player, wiring)
	else
		broadcast(player)
	end
end

function HostingService.StopPlayer(player: Player)
	hostingByUserId[player.UserId] = nil
	actionInFlight[player.UserId] = nil
end

function HostingService.ResetProgress(player: Player)
	HostingService.StartPlayer(player, SaveData.New().gameProgress)
end

function HostingService.Init()
	if initialized then
		return
	end
	initialized = true

	local remotes = Remotes.Get()
	remotes.PublishGame.OnServerInvoke = handlePublishGame
	remotes.ReleaseUpdate.OnServerInvoke = handleReleaseUpdate
	remotes.FinishSprint.OnServerInvoke = handleFinishSprint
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
			rebalanceCapacity(player, snapshot)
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
