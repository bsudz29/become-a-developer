--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Config = require(ReplicatedStorage.Shared.Config)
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
	if player:GetAttribute(Config.ATTR_REBIRTH_LEVEL) == 1 then
		return { ok = false, error = "You've already unlocked the office." }
	end
	if not EconomyService.CanAfford(player, Config.FIRST_REBIRTH_COST) then
		return { ok = false, error = `You need {Config.FIRST_REBIRTH_COST_LABEL} to rebirth.` }
	end
	local office = PlotService.ReplaceWithOffice(player)
	if not office then
		return { ok = false, error = "Your office isn't ready yet. No progress was lost." }
	end
	StoreService.ResetProgress(player)
	EconomyService.ResetCash(player)
	WiringService.StartPlot(office, nil)
	BuildService.StartPlayer(player)
	HostingService.ResetProgress(player)
	OrderService.StartPlayer(player)
	return { ok = true }
end

PlayerDataService.Init()

print("[Server] Become a Developer Phase 1 core initialized.")
