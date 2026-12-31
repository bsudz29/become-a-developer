--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

type CashCallback = (player: Player, newBalance: number) -> ()

local EconomyService = {}

local balancesByUserId: { [number]: number } = {}
local cashValuesByUserId: { [number]: IntValue } = {}
local changedCallbacks: { CashCallback } = {}

local function setupLeaderstats(player: Player)
	local existing = player:FindFirstChild("leaderstats")
	local leaderstats: Folder
	if existing and existing:IsA("Folder") then
		leaderstats = existing
	else
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end

	local cashValue = leaderstats:FindFirstChild("Cash")
	if not (cashValue and cashValue:IsA("IntValue")) then
		local value = Instance.new("IntValue")
		value.Name = "Cash"
		value.Value = balancesByUserId[player.UserId] or Config.STARTING_CASH
		value.Parent = leaderstats
		cashValue = value
	end

	cashValuesByUserId[player.UserId] = cashValue :: IntValue
end

local function setBalance(player: Player, amount: number)
	local clamped = math.max(0, math.floor(amount))
	balancesByUserId[player.UserId] = clamped

	local valueObj = cashValuesByUserId[player.UserId]
	if valueObj and valueObj.Parent then
		valueObj.Value = clamped
	end

	for _, callback in changedCallbacks do
		task.spawn(callback, player, clamped)
	end
end

function EconomyService.StartPlayer(player: Player, cash: number)
	balancesByUserId[player.UserId] = cash
	setupLeaderstats(player)
	cashValuesByUserId[player.UserId].Value = cash
end

function EconomyService.StopPlayer(player: Player)
	balancesByUserId[player.UserId] = nil
	cashValuesByUserId[player.UserId] = nil
end

function EconomyService.GetCash(player: Player): number
	return balancesByUserId[player.UserId] or 0
end

function EconomyService.CanAfford(player: Player, amount: number): boolean
	if amount < 0 then
		return false
	end
	return EconomyService.GetCash(player) >= amount
end

function EconomyService.ResetCash(player: Player)
	setBalance(player, 0)
end

function EconomyService.AddCash(player: Player, amount: number)
	if amount <= 0 then
		return
	end
	setBalance(player, EconomyService.GetCash(player) + amount)
end

function EconomyService.TrySpend(player: Player, amount: number): boolean
	if amount < 0 then
		return false
	end
	local current = EconomyService.GetCash(player)
	if current < amount then
		return false
	end
	setBalance(player, current - amount)
	return true
end

function EconomyService.OnCashChanged(callback: CashCallback)
	table.insert(changedCallbacks, callback)
end

return EconomyService
