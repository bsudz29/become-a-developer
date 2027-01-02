--!strict

-- The motion capture stage. The player performs a move, and the people in one of their games do it from then on.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Moves = require(ReplicatedStorage.Shared.Moves)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local HostingService = require(script.Parent.HostingService)
local PlotService = require(script.Parent.PlotService)

local MocapService = {}

local recording: { [Player]: boolean } = {}
local initialized = false

local function handleRecord(player: Player, gameId: any, moveId: any): Types.ActionResult
	local move = Moves.Get(moveId)
	if not move then
		return { ok = false, error = "Nobody knows that move." }
	elseif recording[player] then
		return { ok = false, error = "You're already recording." }
	end
	local plot = PlotService.GetPlot(player)
	local stage = if plot then plot.model:FindFirstChild("MocapStage") else nil
	local spot = if stage then stage:FindFirstChild("Spot") else nil
	if not plot or not spot or not spot:IsA("BasePart") then
		return { ok = false, error = "You need a motion capture stage." }
	end
	local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") or (root.Position - spot.Position).Magnitude > Config.MOCAP_DISTANCE then
		return { ok = false, error = "Move closer to the stage." }
	elseif not HostingService.HasGame(player, gameId) then
		return { ok = false, error = "That game isn't live anymore." }
	end

	recording[player] = true
	plot.model:SetAttribute(Config.ATTR_MOCAP_MOVE, move.id)
	task.delay(Config.MOCAP_SECONDS, function()
		recording[player] = nil
		if plot.model.Parent then
			plot.model:SetAttribute(Config.ATTR_MOCAP_MOVE, nil)
		end
		HostingService.SetMove(player, gameId, move.id) -- does nothing if the player left or replaced the game
	end)
	return { ok = true }
end

function MocapService.Init()
	if initialized then
		return
	end
	initialized = true
	Remotes.Get().RecordMove.OnServerInvoke = handleRecord
	Players.PlayerRemoving:Connect(function(player)
		recording[player] = nil
	end)
end

return MocapService
