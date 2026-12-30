--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local EconomyService = require(script.Parent.EconomyService)
local WiringService = require(script.Parent.WiringService)

type PlayerHostingState = {
	hasPublishedGame: boolean,
	gameTitle: string,
	activePlayers: number,
	queuedPlayers: number,
	totalCapacity: number,
	onlineServers: number,
	isViral: boolean,
	viralEndsAt: number,
	nextViralAllowedAt: number,
	lastCashPerTick: number,
}

local HostingService = {}

local hostingByUserId: { [number]: PlayerHostingState } = {}
local rng = Random.new()
local initialized = false

local function getOrCreateState(userId: number): PlayerHostingState
	local existing = hostingByUserId[userId]
	if existing then
		return existing
	end
	local created: PlayerHostingState = {
		hasPublishedGame = false,
		gameTitle = Config.DEFAULT_GAME_TITLE,
		activePlayers = 0,
		queuedPlayers = 0,
		totalCapacity = 0,
		onlineServers = 0,
		isViral = false,
		viralEndsAt = 0,
		nextViralAllowedAt = 0,
		lastCashPerTick = 0,
	}
	hostingByUserId[userId] = created
	return created
end

local function buildSnapshot(player: Player, state: PlayerHostingState): Types.HostingSnapshot
	return {
		cash = EconomyService.GetCash(player),
		hasPublishedGame = state.hasPublishedGame,
		gameTitle = state.gameTitle,
		activePlayers = state.activePlayers,
		queuedPlayers = state.queuedPlayers,
		totalCapacity = state.totalCapacity,
		onlineServers = state.onlineServers,
		isViral = state.isViral,
		cashPerTick = state.lastCashPerTick,
	}
end

local function broadcast(player: Player)
	local state = hostingByUserId[player.UserId]
	if not state then
		return
	end
	Remotes.Get().HostingStateUpdated:FireClient(player, buildSnapshot(player, state))
end

local function rebalanceCapacity(player: Player, snapshot: Types.PlotSnapshot)
	local state = getOrCreateState(player.UserId)
	state.totalCapacity = snapshot.totalCapacity
	state.onlineServers = snapshot.onlineServers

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

	state.lastCashPerTick = state.activePlayers * Config.CASH_PER_PLAYER_PER_TICK
	broadcast(player)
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

local function handlePublishGame(player: Player, rawTitle: any)
	local state = getOrCreateState(player.UserId)
	if state.hasPublishedGame then
		return
	end

	local plotSnapshot = WiringService.GetSnapshot(player)
	if not hasPoweredComputer(plotSnapshot) then
		warn(`[HostingService] {player.Name} cannot publish without a powered Computer.`)
		return
	end

	local title = Config.DEFAULT_GAME_TITLE
	if typeof(rawTitle) == "string" then
		local trimmed = string.gsub(rawTitle, "^%s*(.-)%s*$", "%1")
		if #trimmed > 0 then
			title = string.sub(trimmed, 1, 28)
		end
	end

	state.hasPublishedGame = true
	state.gameTitle = title
	state.nextViralAllowedAt = os.clock() + Config.VIRAL_COOLDOWN_SECONDS
	-- Seed initial arrivals so the player immediately sees demand (and why wiring matters!)
	state.queuedPlayers = Config.BASE_DEMAND_MIN

	if plotSnapshot then
		rebalanceCapacity(player, plotSnapshot)
	else
		broadcast(player)
	end
end

local function stepPlayer(player: Player, now: number)
	local state = hostingByUserId[player.UserId]
	if not state or not state.hasPublishedGame then
		return
	end

	if state.isViral and now >= state.viralEndsAt then
		state.isViral = false
		state.nextViralAllowedAt = now + Config.VIRAL_COOLDOWN_SECONDS
	elseif not state.isViral and now >= state.nextViralAllowedAt then
		if rng:NextNumber() < Config.VIRAL_CHANCE_PER_TICK then
			state.isViral = true
			state.viralEndsAt = now + Config.VIRAL_DURATION_SECONDS
		end
	end

	local baseDemand = rng:NextInteger(Config.BASE_DEMAND_MIN, Config.BASE_DEMAND_MAX)
	local targetDemand = if state.isViral
		then math.ceil(baseDemand * Config.VIRAL_DEMAND_MULTIPLIER)
		else baseDemand

	-- Drift current total interest (active + queued) toward target demand
	local currentTotal = state.activePlayers + state.queuedPlayers
	if currentTotal < targetDemand then
		local arrivals = math.min(if state.isViral then 3 else 1, targetDemand - currentTotal)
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

	local payout = state.activePlayers * Config.CASH_PER_PLAYER_PER_TICK
	state.lastCashPerTick = payout
	if payout > 0 then
		EconomyService.AddCash(player, payout)
	else
		broadcast(player)
	end
end

function HostingService.GetSnapshot(player: Player): Types.HostingSnapshot
	local state = getOrCreateState(player.UserId)
	return buildSnapshot(player, state)
end

function HostingService.Init()
	if initialized then
		return
	end
	initialized = true

	local remotes = Remotes.Get()
	remotes.PublishGame.OnServerEvent:Connect(handlePublishGame)
	remotes.GetHostingState.OnServerInvoke = function(player: Player): Types.HostingSnapshot
		return HostingService.GetSnapshot(player)
	end

	Players.PlayerAdded:Connect(function(player)
		getOrCreateState(player.UserId)
	end)
	Players.PlayerRemoving:Connect(function(player)
		hostingByUserId[player.UserId] = nil
	end)

	for _, player in Players:GetPlayers() do
		getOrCreateState(player.UserId)
	end

	WiringService.OnStateChanged(function(player, snapshot)
		rebalanceCapacity(player, snapshot)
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
