--!strict

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local PartsCatalog = require(ReplicatedStorage.Shared.PartsCatalog)
local PartsKits = require(ReplicatedStorage.Shared.PartsKits)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local CarryBoxes = require(script.Parent.CarryBoxes)
local EconomyService = require(script.Parent.EconomyService)
local PlotService = require(script.Parent.PlotService)
local StoreService = require(script.Parent.StoreService)
local WiringService = require(script.Parent.WiringService)

type Machine = {
	chassis: StoreService.OwnedItem,
	parts: { [string]: StoreService.OwnedItem }, -- slot ID -> installed part
	visuals: { [string]: Model },
	isPc: boolean, -- the dev PC: always on, and parts swap in place
}

local BuildService = {}

local machinesByUserId: { [number]: { [string]: Machine } } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}
local initialized = false

-- Parts that others depend on go in first when a save is restored.
local RESTORE_ORDER = { "motherboard", "cpu", "cooler", "ram_1", "ram_2", "ram_3", "ram_4", "storage", "power_supply", "pc_ram", "pc_cpu", "pc_gpu" }

local function isChassis(owned: StoreService.OwnedItem): boolean
	local part = PartsCatalog[owned.itemId]
	return part ~= nil and part.kind == "Chassis"
end

local function findPcModel(player: Player): Model?
	local plot = PlotService.GetPlot(player)
	for _, descendant in if plot then plot.model:GetDescendants() else {} do
		if descendant:IsA("Model") and descendant:GetAttribute(Config.ATTR_DEVICE_TYPE) == "Computer" then
			return descendant
		end
	end
	return nil
end

-- Follows power cables from the device to see whether they reach a wall outlet.
local function isOnWallPower(player: Player, deviceId: string): boolean
	local wiring = WiringService.GetSnapshot(player)
	if not wiring then
		return false
	end
	local visited: { [string]: boolean } = { [deviceId] = true }
	local queue = { deviceId }
	while #queue > 0 do
		local current = table.remove(queue) :: string
		local status = wiring.devices[current]
		if status and status.deviceType == "Outlet" then
			return true
		end
		for _, cable in wiring.connections do
			if cable.portType == "Power" and (cable.a.deviceId == current or cable.b.deviceId == current) then
				local other = if cable.a.deviceId == current then cable.b.deviceId else cable.a.deviceId
				if not visited[other] then
					visited[other] = true
					table.insert(queue, other)
				end
			end
		end
	end
	return false
end

local function showOriginalPart(machine: Machine, slotId: string, visible: boolean)
	local model = machine.chassis.model
	for _, descendant in if model then model:GetDescendants() else {} do
		if descendant:IsA("Model") and descendant:GetAttribute(Config.ATTR_ORIGINAL_SLOT_ID) == slotId then
			for _, part in descendant:GetDescendants() do
				if part:IsA("BasePart") then
					part.Transparency = if visible then 0 else 1
				end
			end
		end
	end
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
	local templates = ReplicatedStorage:FindFirstChild(Config.PART_TEMPLATES_FOLDER_NAME)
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

-- Green: online. Amber: switched on but missing power, network, or a part. Gray: off.
local function updateStatusLight(machine: Machine)
	local model = machine.chassis.model
	local light = if model then model:FindFirstChild("StatusLight") else nil
	if not model or not light or not light:IsA("BasePart") then
		return
	end
	light.Color = if model:GetAttribute(Config.ATTR_IS_ONLINE) == true
		then Color3.fromRGB(125, 212, 174)
		elseif machine.chassis.poweredOff then Color3.fromRGB(90, 96, 104)
		else Color3.fromRGB(242, 182, 96)
end

-- Cables change the online state without going through this service.
local function watchStatusLight(machine: Machine)
	local model = machine.chassis.model
	if model then
		model:GetAttributeChangedSignal(Config.ATTR_IS_ONLINE):Connect(function()
			updateStatusLight(machine)
		end)
	end
end

local function putOnShelf(owned: StoreService.OwnedItem)
	owned.location = "Shelf"
	owned.machineId = nil
	owned.slotId = nil
end

local function hideVisual(machine: Machine, slotId: string)
	local visual = machine.visuals[slotId]
	if visual then
		visual:Destroy()
		machine.visuals[slotId] = nil
	end
end

local function install(machine: Machine, slotId: string, owned: StoreService.OwnedItem)
	owned.location = "Installed"
	owned.machineId = machine.chassis.ownedItemId
	owned.slotId = slotId
	machine.parts[slotId] = owned
	if machine.isPc then
		showOriginalPart(machine, slotId, false)
	end
	showPart(machine, slotId, owned.itemId)
end

local function restoreParts(player: Player, machines: { [string]: Machine })
	for _, slotId in RESTORE_ORDER do
		for _, owned in StoreService.GetOwnedItems(player) or {} do
			if owned.location == "Installed" and owned.slotId == slotId then
				local machine = if owned.machineId then machines[owned.machineId] else nil
				if machine and BuildRules.IsPcSlot(slotId) == machine.isPc
					and BuildRules.CanInstall(getInstalled(machine), slotId, owned.itemId) then
					install(machine, slotId, owned)
				end
			end
		end
	end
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
			pcStats = if machine.isPc then BuildRules.EvaluatePc(getInstalled(machine), isOnWallPower(player, machineId)) else nil,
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
	if machine.isPc then
		return -- The PC has no boot check. HostingService reads its stats when it needs them.
	end
	local status = BuildRules.Evaluate(getInstalled(machine))
	local problem = if machine.chassis.poweredOff then "Powered off" else status.bootProblem
	WiringService.SetServerState(player, machine.chassis.ownedItemId, status.playerSlots, problem)
	updateStatusLight(machine)
end

-- One box on the player's back stands for every part still in the crate, so both hands stay free for hardware.
local function updateCrateVisual(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local hasParts = false
	for _, owned in StoreService.GetOwnedItems(player) or {} do
		if owned.location == "Crate" then
			hasParts = true
			break
		end
	end

	local existing = character:FindFirstChild("PartsCrate")
	if not hasParts then
		if existing then
			existing:Destroy()
		end
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if existing or not (root and root:IsA("BasePart")) then
		return
	end

	CarryBoxes.Attach(character, root, "Parts", "PartsCrate", CFrame.new(0, -0.4, 1.1))
end

function BuildService.Broadcast(player: Player)
	updateCrateVisual(player)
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
		return nil, "That isn't a machine you can build."
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not (root and root:IsA("BasePart")) then
		return nil, "Character not ready."
	end
	local tower = model:FindFirstChild(Config.UPGRADE_TOWER_NAME)
	if (root.Position - (if tower and tower:IsA("Model") then tower else model):GetPivot().Position).Magnitude > Config.BUILD_INTERACT_DISTANCE then
		return nil, "Move closer to the machine."
	end
	return machine, nil
end

-- Every part in the cart must come from a shelf the player is standing at.
local function isNearShelves(player: Player, cart: { [string]: number }): boolean
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not (root and root:IsA("BasePart")) then
		return false
	end
	local nearby: { [string]: boolean } = {}
	for _, shelf in CollectionService:GetTagged(Config.PARTS_SHELF_TAG) do
		if shelf:IsA("BasePart") and (shelf.Position - root.Position).Magnitude <= Config.PARTS_SHELF_DISTANCE then
			local partId = shelf:GetAttribute(Config.ATTR_PART_ID)
			if typeof(partId) == "string" then
				nearby[partId] = true
			end
			local kitId = shelf:GetAttribute(Config.ATTR_KIT_ID)
			local kit = if typeof(kitId) == "string" then PartsKits[kitId] else nil
			if kit then
				for id in kit.parts do
					nearby[id] = true
				end
			end
		end
	end
	for partId in cart do
		if not nearby[partId] then
			return false
		end
	end
	return true
end

-- cart: part ID -> how many. The whole cart is bought, or nothing is.
local function handleBuyParts(player: Player, cart: any): Types.ActionResult
	local ownedItems = StoreService.GetOwnedItems(player)
	if not ownedItems or not machinesByUserId[player.UserId] then
		return { ok = false, error = "Wait for your plot to load." }
	end
	if typeof(cart) ~= "table" then
		return { ok = false, error = "Invalid order." }
	end

	local total = 0
	local partCount = 0
	for partId, count in cart do
		local part = if typeof(partId) == "string" then PartsCatalog[partId] else nil
		if not part or part.kind == "Chassis" or typeof(count) ~= "number"
			or count % 1 ~= 0 or count < 1 or count > Config.MAX_PARTS_PER_LINE
		then
			return { ok = false, error = "Invalid order." }
		end
		total += part.price * count
		partCount += count
	end
	if partCount == 0 then
		return { ok = false, error = "Your crate is empty." }
	end

	local looseCount = 0
	for _, owned in ownedItems do
		if owned.location == "Crate" or owned.location == "Shelf" then
			looseCount += 1
		end
	end
	if looseCount + partCount > Config.MAX_LOOSE_PARTS then
		return { ok = false, error = "Use some of your spare parts first." }
	end
	if not isNearShelves(player, cart) then
		return { ok = false, error = "Move closer to that shelf." }
	end
	if not EconomyService.TrySpend(player, total) then
		return { ok = false, error = `Not enough cash (${total} needed).` }
	end

	for partId, count in cart do
		for _ = 1, count do
			local owned: StoreService.OwnedItem = {
				ownedItemId = `owned_{HttpService:GenerateGUID(false)}`,
				itemId = partId,
				location = "Crate",
			}
			table.insert(ownedItems, owned)
		end
	end
	BuildService.Broadcast(player)
	return { ok = true }
end

local function handleInstall(player: Player, machineId: any, slotId: any, ownedItemId: any): Types.ActionResult
	local machine, problem = findMachine(player, machineId)
	if not machine then
		return { ok = false, error = problem }
	end
	if typeof(slotId) ~= "string" or typeof(ownedItemId) ~= "string" then
		return { ok = false, error = "Invalid part." }
	end
	if BuildRules.IsPcSlot(slotId) ~= machine.isPc then
		return { ok = false, error = "That part doesn't go there." }
	end
	if not machine.isPc and not machine.chassis.poweredOff then
		return { ok = false, error = "Turn the server off first." }
	end
	for _, owned in StoreService.GetOwnedItems(player) or {} do
		if owned.ownedItemId == ownedItemId and (owned.location == "Crate" or owned.location == "Shelf") then
			local fits, reason = BuildRules.CanInstall(getInstalled(machine), slotId, owned.itemId)
			if not fits then
				return { ok = false, error = reason }
			end
			if BuildRules.NeedsWallPower(owned.itemId) and not isOnWallPower(player, machine.chassis.ownedItemId) then
				return { ok = false, error = "Plug the PC into a wall outlet first. The potato can't run this." }
			end
			local replaced = machine.parts[slotId]
			if replaced then
				putOnShelf(replaced)
				hideVisual(machine, slotId)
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
	if not machine.isPc and not machine.chassis.poweredOff then
		return { ok = false, error = "Turn the server off first." }
	end
	local canRemove, reason = BuildRules.CanRemove(getInstalled(machine), slotId)
	if not canRemove then
		return { ok = false, error = reason }
	end
	putOnShelf(machine.parts[slotId])
	machine.parts[slotId] = nil
	hideVisual(machine, slotId)
	syncMachine(player, machine)
	BuildService.Broadcast(player)
	return { ok = true }
end

local function handleSetPower(player: Player, machineId: any, turnOn: any): Types.ActionResult
	local machine, problem = findMachine(player, machineId)
	if not machine then
		return { ok = false, error = problem }
	end
	if machine.isPc or typeof(turnOn) ~= "boolean" then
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
			machines[owned.ownedItemId] = { chassis = owned, parts = {}, visuals = {}, isPc = false }
		end
	end
	local pcModel = findPcModel(player)
	local pcId = if pcModel then pcModel:GetAttribute(Config.ATTR_DEVICE_ID) else nil
	if pcModel and typeof(pcId) == "string" and pcModel:FindFirstChild(Config.UPGRADE_TOWER_NAME) then
		-- The PC belongs to the plot, so it stands in as a chassis without being a saved item.
		machines[pcId] = {
			chassis = { ownedItemId = pcId, itemId = "dev_pc", location = "Placed", model = pcModel },
			parts = {},
			visuals = {},
			isPc = true,
		}
	end

	restoreParts(player, machines)
	-- A server waiting in its box keeps its parts.
	local boxed: { [string]: boolean } = {}
	for _, owned in ownedItems do
		if isChassis(owned) and not owned.model then
			boxed[owned.ownedItemId] = true
		end
	end
	-- Anything that couldn't go back in is kept as a spare.
	for _, owned in ownedItems do
		if owned.location == "Installed" and not (owned.machineId and boxed[owned.machineId]) then
			local machine = if owned.machineId then machines[owned.machineId] else nil
			if not machine or not owned.slotId or machine.parts[owned.slotId] ~= owned then
				putOnShelf(owned)
			end
		end
	end

	for _, machine in machines do
		if not machine.isPc then
			watchStatusLight(machine)
			syncMachine(player, machine)
		end
	end

	local oldConnection = characterConnections[player]
	if oldConnection then
		oldConnection:Disconnect()
	end
	characterConnections[player] = player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10)
		updateCrateVisual(player)
	end)
	BuildService.Broadcast(player)
end

function BuildService.GetPcStats(player: Player): Types.PcStats
	for machineId, machine in machinesByUserId[player.UserId] or {} do
		if machine.isPc then
			return BuildRules.EvaluatePc(getInstalled(machine), isOnWallPower(player, machineId))
		end
	end
	return BuildRules.EvaluatePc({}, false)
end

function BuildService.StopPlayer(player: Player)
	machinesByUserId[player.UserId] = nil
	local connection = characterConnections[player]
	if connection then
		connection:Disconnect()
		characterConnections[player] = nil
	end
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
		local machine: Machine = { chassis = owned, parts = {}, visuals = {}, isPc = false }
		machines[owned.ownedItemId] = machine
		restoreParts(player, { [owned.ownedItemId] = machine })
		if next(machine.parts) == nil then
			owned.poweredOff = true -- a new one; one that was moved stays how it was
		end
		watchStatusLight(machine)
		syncMachine(player, machine)
		BuildService.Broadcast(player)
	end)

	-- Moving the PC between the potato and a wall outlet changes which parts work.
	WiringService.OnStateChanged(function(player)
		if machinesByUserId[player.UserId] then
			Remotes.Get().BuildStateUpdated:FireClient(player, buildSnapshot(player))
		end
	end)

	local remotes = Remotes.Get()
	remotes.BuyParts.OnServerInvoke = handleBuyParts
	remotes.InstallPart.OnServerInvoke = handleInstall
	remotes.RemovePart.OnServerInvoke = handleRemove
	remotes.SetMachinePower.OnServerInvoke = handleSetPower
	remotes.GetBuildState.OnServerInvoke = buildSnapshot
end

return BuildService
