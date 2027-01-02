--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Rebirths = require(ReplicatedStorage.Shared.Rebirths)
local Types = require(ReplicatedStorage.Shared.Types)
local BuildService = require(script.BuildService)
local EconomyService = require(script.EconomyService)
local HostingService = require(script.HostingService)
local KioskService = require(script.KioskService)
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

Remotes.Get().RebirthStudio.OnServerInvoke = function(player: Player, confirmed: any): Types.ActionResult
	if confirmed ~= true then
		return { ok = false, error = "Confirm the reset to rebirth." }
	end
	if not PlayerDataService.IsReady(player) then
		return { ok = false, error = "Wait for your plot to load." }
	end
	local level = Rebirths.GetLevel(player)
	local studio = Rebirths.GetNext(level)
	if not studio then
		return { ok = false, error = "You already have the biggest studio." }
	end
	if not EconomyService.CanAfford(player, studio.cost) then
		return { ok = false, error = "You don't have enough cash yet." }
	end
	local plot = PlotService.MoveTo(player, level + 1)
	if not plot then
		return { ok = false, error = "Your new studio isn't ready yet. No progress was lost." }
	end
	StoreService.ResetProgress(player)
	EconomyService.ResetCash(player)
	WiringService.StartPlot(plot, nil)
	BuildService.StartPlayer(player)
	HostingService.ResetProgress(player)
	OrderService.StartPlayer(player)
	return { ok = true }
end

PlayerDataService.Init()

print("[Server] Become a Developer Phase 1 core initialized.")
