--!strict

-- Measures each player's progress toward their building's goals. Progress keeps the best it has reached,
-- so a goal stays finished if players leave or a server goes offline.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Buildings = require(ReplicatedStorage.Shared.Buildings)
local Config = require(ReplicatedStorage.Shared.Config)
local Racks = require(ReplicatedStorage.Shared.Racks)
local Types = require(ReplicatedStorage.Shared.Types)
local HostingService = require(script.Parent.HostingService)
local PlotService = require(script.Parent.PlotService)

local GoalService = {}

local active: { [Player]: boolean } = {}
local initialized = false

local METRICS: { [string]: (Player, Types.HostingSnapshot, Buildings.Goal) -> number } = {
	servers = function(_, snapshot)
		return snapshot.onlineServers
	end,
	games = function(_, snapshot)
		return #snapshot.games
	end,
	pcParts = function(_, snapshot)
		local count = 0
		for _, tier in { snapshot.pcTiers.gpu, snapshot.pcTiers.cpu, snapshot.pcTiers.ram } do
			count += if tier > 0 then 1 else 0
		end
		return count
	end,
	updates = function(_, snapshot, goal)
		local most = 0
		for _, each in snapshot.games do
			if each.gameType == goal.gameType then
				most = math.max(most, #each.picks)
			end
		end
		return most
	end,
	players = function(_, snapshot)
		return snapshot.studioPlayers
	end,
	visits = function(player)
		return HostingService.GetTotalVisits(player)
	end,
	racked = function(player)
		local plot = PlotService.GetPlot(player)
		local count = 0
		for _, device in if plot then plot.model:GetChildren() else {} do
			if device:IsA("Model") and device:GetAttribute(Config.ATTR_DEVICE_TYPE) == "Server" and Racks.SharesCables(device) then
				count += 1
			end
		end
		return count
	end,
	team = function(_, snapshot)
		return #snapshot.team
	end,
}

local function refresh(player: Player)
	if not active[player] then
		return
	end
	local goals = Buildings.Get(Buildings.GetLevel(player)).goals
	if #goals == 0 then
		return
	end
	local snapshot = HostingService.GetSnapshot(player)
	for _, goal in goals do
		local best = Buildings.GetProgress(player, goal)
		local value = math.min(METRICS[goal.metric](player, snapshot, goal), goal.need)
		if value > best then
			player:SetAttribute(Config.ATTR_GOAL_PREFIX .. goal.id, value)
		end
	end
end

-- Call once the player's building level is set, and before their games load.
function GoalService.StartPlayer(player: Player, saved: { [string]: number })
	for id, value in saved do
		player:SetAttribute(Config.ATTR_GOAL_PREFIX .. id, value)
	end
	active[player] = true
end

function GoalService.StopPlayer(player: Player)
	active[player] = nil
end

function GoalService.GetSave(player: Player): { [string]: number }
	local progress: { [string]: number } = {}
	for _, goal in Buildings.Get(Buildings.GetLevel(player)).goals do
		local value = Buildings.GetProgress(player, goal)
		if value > 0 then
			progress[goal.id] = value
		end
	end
	return progress
end

function GoalService.Init()
	if initialized then
		return
	end
	initialized = true
	HostingService.OnChanged(refresh)
	Players.PlayerRemoving:Connect(GoalService.StopPlayer)
end

return GoalService
