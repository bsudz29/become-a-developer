--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Buildings = require(ReplicatedStorage.Shared.Buildings)
local BuildService = require(script.Parent.BuildService)
local EconomyService = require(script.Parent.EconomyService)
local GoalService = require(script.Parent.GoalService)
local HostingService = require(script.Parent.HostingService)
local KioskService = require(script.Parent.KioskService)
local OrderService = require(script.Parent.OrderService)
local PlaqueService = require(script.Parent.PlaqueService)
local PlotService = require(script.Parent.PlotService)
local ProfileStore = require(script.Parent.ProfileStore)
local SaveData = require(script.Parent.SaveData)
local StoreService = require(script.Parent.StoreService)
local TeamService = require(script.Parent.TeamService)
local WiringService = require(script.Parent.WiringService)

type Session = {
	id: string,
	ready: boolean,
	closing: boolean,
	saving: boolean,
	leaseUntil: number,
	nextSave: number,
	profile: SaveData.Profile?,
}

local PlayerDataService = {}
local AUTOSAVE_SECONDS = 45
local LOAD_ATTEMPTS = 6
local SAVE_ATTEMPTS = 3

local sessions: { [Player]: Session } = {}
local store = ProfileStore.Open()
local shuttingDown = false
local initialized = false

local function capture(player: Player): SaveData.Profile?
	local plot = PlotService.GetPlot(player)
	if not plot or not plot.model.Parent then
		return nil
	end

	local items, layout = StoreService.GetSaveLayout(player, plot)
	local profile = SaveData.New()
	profile.cash = EconomyService.GetCash(player)
	profile.buildingLevel = Buildings.GetLevel(player)
	profile.portfolio = HostingService.GetSavePortfolio(player)
	profile.team = table.clone(TeamService.Get(player))
	profile.goals = GoalService.GetSave(player)
	profile.items = items
	profile.layout = layout
	profile.cables = WiringService.GetSaveCables(player)
	return profile
end

local function teardown(player: Player)
	KioskService.StopPlayer(player)
	PlaqueService.StopPlayer(player)
	OrderService.StopPlayer(player)
	GoalService.StopPlayer(player)
	HostingService.StopPlayer(player)
	TeamService.StopPlayer(player)
	BuildService.StopPlayer(player)
	StoreService.StopPlayer(player)
	WiringService.StopPlayer(player)
	PlotService.StopPlayer(player)
	EconomyService.StopPlayer(player)
end

local function write(
	player: Player,
	session: Session,
	profile: SaveData.Profile,
	release: boolean
): ProfileStore.WriteStatus
	for attempt = 1, SAVE_ATTEMPTS do
		local status, leaseUntil = store.Write(player.UserId, session.id, profile, release)
		if status == "Saved" then
			session.profile = profile
			session.leaseUntil = leaseUntil or 0
			return status
		end
		if status == "Lost" then
			return status
		end
		if attempt < SAVE_ATTEMPTS and (release or not session.closing) then
			task.wait(attempt)
		else
			break
		end
	end
	return "Error"
end

local function finishSession(player: Player, session: Session, profile: SaveData.Profile?)
	-- The last save must run after any autosave already in DataStoreService.
	while session.saving do
		task.wait()
	end
	local finalProfile = profile or session.profile
	if finalProfile then
		local status = write(player, session, finalProfile, true)
		if status ~= "Saved" then
			warn(`[PlayerDataService] Final save for User_{player.UserId}: {status}`)
		end
	end
	sessions[player] = nil
end

function PlayerDataService.StopPlayer(player: Player)
	local session = sessions[player]
	if not session or session.closing then
		return
	end
	session.closing = true
	if not session.ready then
		-- The loader releases its claim if the player leaves while acquisition is yielding.
		return
	end
	session.ready = false
	local ok, profile = pcall(capture, player)
	if not ok or not profile then
		warn(`[PlayerDataService] Could not capture User_{player.UserId} on exit: {profile}`)
	end
	teardown(player)
	task.spawn(finishSession, player, session, if ok then profile else nil)
end

local function restore(player: Player, profile: SaveData.Profile): boolean
	local plot = PlotService.StartPlayer(player, profile.buildingLevel)
	if not plot then
		return false
	end

	EconomyService.StartPlayer(player, profile.cash)
	StoreService.StartPlayer(player, plot, profile)
	WiringService.StartPlot(plot, profile.cables)
	BuildService.StartPlayer(player)
	KioskService.StartPlayer(player)
	TeamService.StartPlayer(player, profile.team)
	GoalService.StartPlayer(player, profile.goals)
	HostingService.StartPlayer(player, profile.portfolio)
	OrderService.StartPlayer(player)
	return true
end

function PlayerDataService.StartPlayer(player: Player)
	if sessions[player] or shuttingDown or player.Parent ~= Players then
		return
	end
	local session: Session = {
		id = HttpService:GenerateGUID(false),
		ready = false,
		closing = false,
		saving = false,
		leaseUntil = 0,
		nextSave = os.time() + AUTOSAVE_SECONDS + player.UserId % 10,
	}
	sessions[player] = session

	local status: ProfileStore.LoadStatus = "Error"
	local profile: SaveData.Profile? = nil
	for attempt = 1, LOAD_ATTEMPTS do
		if session.closing or shuttingDown then
			break
		end
		local loadedStatus, loadedProfile, leaseUntil = store.Acquire(player.UserId, session.id)
		status = loadedStatus
		profile = loadedProfile
		session.leaseUntil = leaseUntil or 0
		if status == "Loaded" or status == "Invalid" then
			break
		end
		if not session.closing and not shuttingDown and attempt < LOAD_ATTEMPTS then
			task.wait(2)
		end
	end

	if session.closing or shuttingDown or player.Parent ~= Players then
		finishSession(player, session, profile)
		return
	end
	if not profile then
		sessions[player] = nil
		local message = if status == "Locked"
			then "Your progress is still saving in another server. Wait a moment and rejoin."
			else "Your saved progress couldn't be loaded. Please rejoin."
		player:Kick(message)
		return
	end

	local ok, restored = pcall(restore, player, profile)
	if not ok or not restored then
		warn(`[PlayerDataService] Could not restore User_{player.UserId}: {restored}`)
		session.closing = true
		teardown(player)
		finishSession(player, session, profile)
		if player.Parent == Players then
			player:Kick("Your plot couldn't be prepared. Try another server.")
		end
		return
	end
	session.profile = profile
	session.ready = true
	player:SetAttribute(Config.ATTR_TEMPORARY_SAVE, store.IsTemporary(player.UserId))
end

local function autosave(player: Player, session: Session)
	local ok, profile = pcall(capture, player)
	local status: ProfileStore.WriteStatus = "Error"
	if ok and profile then
		status = write(player, session, profile, false)
	else
		warn(`[PlayerDataService] Could not capture User_{player.UserId} for autosave: {profile}`)
	end
	session.saving = false
	session.nextSave = os.time() + (if status == "Saved" then AUTOSAVE_SECONDS else 5)
	if not session.closing and (status == "Lost" or os.time() >= session.leaseUntil) then
		PlayerDataService.StopPlayer(player)
		if player.Parent == Players then
			player:Kick("This server lost access to your save. Please rejoin to continue.")
		end
	end
end

function PlayerDataService.IsReady(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.ready
end

function PlayerDataService.Init()
	if initialized then
		return
	end
	initialized = true
	Players.PlayerAdded:Connect(PlayerDataService.StartPlayer)
	Players.PlayerRemoving:Connect(PlayerDataService.StopPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(PlayerDataService.StartPlayer, player)
	end

	task.spawn(function()
		while not shuttingDown do
			task.wait(5)
			for player, session in sessions do
				if not shuttingDown and session.ready and not session.saving and os.time() >= session.nextSave then
					session.saving = true
					task.spawn(autosave, player, session)
				end
			end
		end
	end)

	game:BindToClose(function()
		shuttingDown = true
		for player in sessions do
			PlayerDataService.StopPlayer(player)
		end
		while next(sessions) do
			task.wait()
		end
	end)
end

return PlayerDataService
