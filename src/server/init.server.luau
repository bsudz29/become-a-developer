--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Buildings = require(ReplicatedStorage.Shared.Buildings)
local Types = require(ReplicatedStorage.Shared.Types)
local BuildService = require(script.BuildService)
local EconomyService = require(script.EconomyService)
local GoalService = require(script.GoalService)
local HostingService = require(script.HostingService)
local KioskService = require(script.KioskService)
local MocapService = require(script.MocapService)
local OrderService = require(script.OrderService)
local PlaqueService = require(script.PlaqueService)
local PlayerDataService = require(script.PlayerDataService)
local PlotService = require(script.PlotService)
local StoreService = require(script.StoreService)
local WiringService = require(script.WiringService)

Remotes.Get()
PlotService.Init()
WiringService.Init()
HostingService.Init()
StoreService.Init()
BuildService.Init()
OrderService.Init()
KioskService.Init()
PlaqueService.Init()
GoalService.Init()
MocapService.Init()

-- Everything comes along except cables, because the new building's sockets are in different places.
Remotes.Get().MoveUp.OnServerInvoke = function(player: Player): Types.ActionResult
	if not PlayerDataService.IsReady(player) then
		return { ok = false, error = "Wait for your plot to load." }
	end
	local level = Buildings.GetLevel(player)
	local building = Buildings.GetNext(level)
	if not building then
		return { ok = false, error = "You already have the biggest building." }
	end
	local goal = Buildings.GetNextGoal(player)
	if goal then
		return { ok = false, error = `Finish this first: {goal.text}.` }
	end
	if not EconomyService.CanAfford(player, building.cost) then
		return { ok = false, error = "You don't have enough cash yet." }
	end
	local plot = PlotService.MoveTo(player, level + 1)
	if not plot then
		return { ok = false, error = "Your new building isn't ready yet. You weren't charged." }
	end
	EconomyService.TrySpend(player, building.cost)
	StoreService.BoxUp(player)
	WiringService.StartPlot(plot, nil)
	BuildService.StartPlayer(player)
	OrderService.StartPlayer(player)
	return { ok = true }
end

PlayerDataService.Init()

print("[Server] Become a Developer Phase 1 core initialized.")
