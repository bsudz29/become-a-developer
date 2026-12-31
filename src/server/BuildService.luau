--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local PartsCatalog = require(ReplicatedStorage.Shared.PartsCatalog)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local StoreService = require(script.Parent.StoreService)
local WiringService = require(script.Parent.WiringService)

type Machine = {
	chassis: StoreService.OwnedItem,
	parts: { [string]: StoreService.OwnedItem }, -- slot ID -> installed part
	visuals: { [string]: Model },
}

local BuildService = {}

local machinesByUserId: { [number]: { [string]: Machine } } = {}
local initialized = false

-- Parts that others depend on go in first when a save is restored.
local RESTORE_ORDER = { "motherboard", "cpu", "cooler", "ram_1", "ram_2", "ram_3", "ram_4", "storage", "power_supply" }

local function isChassis(owned: StoreService.OwnedItem): boolean
	local part = PartsCatalog[owned.itemId]
	return part ~= nil and part.kind == "Chassis"
end

local function getInstalled(machine: Machine): BuildRules.InstalledParts
	local installed: BuildRules.InstalledParts = {}
	for slotId, owned in machine.parts do
		installed[slotId] = owned.itemId
	end
	return installed
end

local function showPart(machine: Machine, slotId: string, partId: string)
	local chassisModel = machine.chassis.model
	local templates = ServerStorage:FindFirstChild(Config.PART_TEMPLATES_FOLDER_NAME)
	local template = if templates then templates:FindFirstChild(partId) else nil
	if not chassisModel or not template or not template:IsA("Model") then
		return -- Building still works before Studio art exists.
	end
	for _, descendant in chassisModel:GetDescendants() do
		if descendant:IsA("Attachment") and CollectionService:HasTag(descendant, Config.PART_SLOT_TAG)
			and descendant:GetAttribute(Config.ATTR_SLOT_ID) == slotId
		then
			local visual = template:Clone()
			for _, child in visual:GetDescendants() do
				if child:IsA("BasePart") then
					child.Anchored = true
					child.CanCollide = false
				end
			end
			visual:PivotTo(descendant.WorldCFrame)
			visual:SetAttribute(Config.ATTR_SLOT_ID, slotId)
			visual.Parent = chassisModel
			machine.visuals[slotId] = visual
			return
		end
	end
end

local function putOnShelf(owned: StoreService.OwnedItem)
	owned.location = "Shelf"
	owned.machineId = nil
	owned.slotId = nil
end

local function install(machine: Machine, slotId: string, owned: StoreService.OwnedItem)
	owned.location = "Installed"
	owned.machineId = machine.chassis.ownedItemId
	owned.slotId = slotId
	machine.parts[slotId] = owned
	showPart(machine, slotId, owned.itemId)
end

local function buildSnapshot(player: Player): Types.BuildSnapshot
	local machines: { [string]: Types.MachineBuild } = {}
	for machineId, machine in machinesByUserId[player.UserId] or {} do
		local parts: { [string]: Types.LoosePart } = {}
		for slotId, owned in machine.parts do
			parts[slotId] = { ownedItemId = owned.ownedItemId, partId = owned.itemId, location = "Installed" }
		end
		local status = BuildRules.Evaluate(getInstalled(machine))
		machines[machineId] = {
			machineId = machineId,
			parts = parts,
			poweredOn = machine.chassis.poweredOff ~= true,
			playerSlots = status.playerSlots,
			watts = status.watts,
			supplyWatts = status.supplyWatts,
			bootProblem = status.bootProblem,
			limitNote = status.limitNote,
		}
	end

	local looseParts: { Types.LoosePart } = {}
	for _, owned in StoreService.GetOwnedItems(player) or {} do
		if PartsCatalog[owned.itemId] and (owned.location == "Crate" or owned.location == "Shelf") then
			table.insert(looseParts, { ownedItemId = owned.ownedItemId, partId = owned.itemId, location = owned.location })
		end
	end
	return { machines = machines, looseParts = looseParts }
end

local function syncMachine(player: Player, machine: Machine)
	local status = BuildRules.Evaluate(getInstalled(machine))
	local problem = if machine.chassis.poweredOff then "Powered off" else status.bootProblem
	WiringService.SetServerState(player, machine.chassis.ownedItemId, status.playerSlots, problem)
end

function BuildService.Broadcast(player: Player)
	Remotes.Get().BuildStateUpdated:FireClient(player, buildSnapshot(player))
end

-- Ownership comes from looking only in this player's own machines.
local function findMachine(player: Player, machineId: any): (Machine?, string?)
	local machines = machinesByUserId[player.UserId]
	if not machines then
		return nil, "Wait for your plot to load."
	end
	local machine = if typeof(machineId) == "string" then machines[machineId] else nil
	local model = if machine then machine.chassis.model else nil
	if not machine or not model then
		return nil, "That isn't a server you can build."
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not (root and root:IsA("BasePart")) then
		return nil, "Character not ready."
	end
	if (root.Position - model:GetPivot().Position).Magnitude > Config.BUILD_INTERACT_DISTANCE then
		return nil, "Move closer to the server."
	end
	return machine, nil
end

local function handleInstall(player: Player, machineId: any, slotId: any, ownedItemId: any): Types.ActionResult
	local machine, problem = findMachine(player, machineId)
	if not machine then
		return { ok = false, error = problem }
	end
	if typeof(slotId) ~= "string" or typeof(ownedItemId) ~= "string" then
		return { ok = false, error = "Invalid part." }
	end
	if not machine.chassis.poweredOff then
		return { ok = false, error = "Turn the server off first." }
	end
	for _, owned in StoreService.GetOwnedItems(player) or {} do
		if owned.ownedItemId == ownedItemId and (owned.location == "Crate" or owned.location == "Shelf") then
			local fits, reason = BuildRules.CanInstall(getInstalled(machine), slotId, owned.itemId)
			if not fits then
				return { ok = false, error = reason }
			end
			install(machine, slotId, owned)
			syncMachine(player, machine)
			BuildService.Broadcast(player)
			return { ok = true }
		end
	end
	return { ok = false, error = "You don't have that part." }
end

local function handleRemove(player: Player, machineId: any, slotId: any): Types.ActionResult
	local machine, problem = findMachine(player, machineId)
	if not machine then
		return { ok = false, error = problem }
	end
	if typeof(slotId) ~= "string" then
		return { ok = false, error = "Invalid slot." }
	end
	if not machine.chassis.poweredOff then
		return { ok = false, error = "Turn the server off first." }
	end
	local canRemove, reason = BuildRules.CanRemove(getInstalled(machine), slotId)
	if not canRemove then
		return { ok = false, error = reason }
	end
	putOnShelf(machine.parts[slotId])
	machine.parts[slotId] = nil
	local visual = machine.visuals[slotId]
	if visual then
		visual:Destroy()
		machine.visuals[slotId] = nil
	end
	syncMachine(player, machine)
	BuildService.Broadcast(player)
	return { ok = true }
end

local function handleSetPower(player: Player, machineId: any, turnOn: any): Types.ActionResult
	local machine, problem = findMachine(player, machineId)
	if not machine then
		return { ok = false, error = problem }
	end
	if typeof(turnOn) ~= "boolean" then
		return { ok = false, error = "Invalid power setting." }
	end
	if turnOn then
		local status = BuildRules.Evaluate(getInstalled(machine))
		if status.bootProblem then
			return { ok = false, error = status.bootProblem }
		end
	end
	machine.chassis.poweredOff = if turnOn then nil else true
	syncMachine(player, machine)
	BuildService.Broadcast(player)
	return { ok = true }
end

-- Call after StoreService has placed the hardware and WiringService has registered it.
function BuildService.StartPlayer(player: Player)
	local machines: { [string]: Machine } = {}
	machinesByUserId[player.UserId] = machines
	local ownedItems = StoreService.GetOwnedItems(player) or {}
	for _, owned in ownedItems do
		if isChassis(owned) and owned.model then
			machines[owned.ownedItemId] = { chassis = owned, parts = {}, visuals = {} }
		end
	end

	for _, slotId in RESTORE_ORDER do
		for _, owned in ownedItems do
			if owned.location == "Installed" and owned.slotId == slotId then
				local machine = if owned.machineId then machines[owned.machineId] else nil
				if machine and BuildRules.CanInstall(getInstalled(machine), slotId, owned.itemId) then
					install(machine, slotId, owned)
				end
			end
		end
	end
	-- Anything that couldn't go back in is kept as a spare.
	for _, owned in ownedItems do
		if owned.location == "Installed" then
			local machine = if owned.machineId then machines[owned.machineId] else nil
			if not machine or not owned.slotId or machine.parts[owned.slotId] ~= owned then
				putOnShelf(owned)
			end
		end
	end

	for _, machine in machines do
		syncMachine(player, machine)
	end
	BuildService.Broadcast(player)
end

function BuildService.StopPlayer(player: Player)
	machinesByUserId[player.UserId] = nil
end

function BuildService.Init()
	if initialized then
		return
	end
	initialized = true

	StoreService.OnDevicePlaced(function(player, owned)
		local machines = machinesByUserId[player.UserId]
		if not machines or not isChassis(owned) then
			return
		end
		owned.poweredOff = true
		local machine: Machine = { chassis = owned, parts = {}, visuals = {} }
		machines[owned.ownedItemId] = machine
		syncMachine(player, machine)
		BuildService.Broadcast(player)
	end)

	local remotes = Remotes.Get()
	remotes.InstallPart.OnServerInvoke = handleInstall
	remotes.RemovePart.OnServerInvoke = handleRemove
	remotes.SetMachinePower.OnServerInvoke = handleSetPower
	remotes.GetBuildState.OnServerInvoke = buildSnapshot
end

return BuildService
