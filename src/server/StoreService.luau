--!strict

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local CarryBoxes = require(script.Parent.CarryBoxes)
local EconomyService = require(script.Parent.EconomyService)
local Racks = require(ReplicatedStorage.Shared.Racks)
local PlotService = require(script.Parent.PlotService)
local SaveData = require(script.Parent.SaveData)
local WiringService = require(script.Parent.WiringService)

export type OwnedItem = {
	ownedItemId: string,
	itemId: string,
	location: SaveData.ItemLocation,
	machineId: string?,
	slotId: string?,
	poweredOff: boolean?,
	model: Model?,
	unavailablePlacement: SaveData.Placement?,
}

local StoreService = {}

local ownedItemsByUserId: { [number]: { OwnedItem } } = {}
local carriedItemByUserId: { [number]: OwnedItem } = {}
local carriedVisualByUserId: { [number]: Model } = {}
local purchaseInFlight: { [number]: boolean } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}
local devicePlacedCallbacks: { (player: Player, owned: OwnedItem) -> () } = {}
local initialized = false

local function getDisplayPosition(instance: Instance): Vector3?
	if instance:IsA("BasePart") then
		return instance.Position
	elseif instance:IsA("Model") then
		return instance:GetPivot().Position
	end
	return nil
end

local function isNearDisplay(player: Player, itemId: string): boolean
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not (root and root:IsA("BasePart")) then
		return false
	end

	for _, display in CollectionService:GetTagged(Config.STORE_DISPLAY_TAG) do
		if display:GetAttribute(Config.ATTR_ITEM_ID) == itemId then
			local pos = getDisplayPosition(display)
			if pos and (root.Position - pos).Magnitude <= Config.STORE_INTERACT_DISTANCE then
				return true
			end
		end
	end
	return false
end

local function getCarriedSnapshot(userId: number): Types.CarriedItemSnapshot?
	local item = carriedItemByUserId[userId]
	if not item then
		return nil
	end
	local catalogItem = Catalog[item.itemId]
	if not catalogItem then
		return nil
	end
	return {
		ownedItemId = item.ownedItemId,
		itemId = item.itemId,
		name = catalogItem.name,
		deviceType = catalogItem.deviceType,
	}
end

local function broadcastCarried(player: Player)
	Remotes.Get().CarriedItemUpdated:FireClient(player, getCarriedSnapshot(player.UserId))
end

local function clearCarryVisual(userId: number)
	local visual = carriedVisualByUserId[userId]
	if visual then
		visual:Destroy()
		carriedVisualByUserId[userId] = nil
	end
end

local function attachCarryVisual(player: Player, catalogItem: Catalog.CatalogItem)
	clearCarryVisual(player.UserId)

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not (character and root and root:IsA("BasePart")) then
		return
	end

	local kind = CarryBoxes.GetKind(catalogItem.deviceType)
	local offset = CFrame.new(0, -0.15, -CarryBoxes.GetDepth(kind) * 0.5 - 1.1)
	carriedVisualByUserId[player.UserId] = CarryBoxes.Attach(character, root, kind, "CarriedHardware", offset)
end

local function addPortAttachment(parent: BasePart, portId: string, portType: Types.PortType, offset: Vector3)
	local att = Instance.new("Attachment")
	att.Name = portId
	att.Position = offset
	att:SetAttribute(Config.ATTR_PORT_ID, portId)
	att:SetAttribute(Config.ATTR_PORT_TYPE, portType)
	CollectionService:AddTag(att, Config.PORT_TAG)
	att.Parent = parent
end

local function buildFallbackDeviceModel(catalogItem: Catalog.CatalogItem): Model
	warn(
		`[StoreService] Missing ServerStorage.{Config.HARDWARE_TEMPLATES_FOLDER_NAME}.{catalogItem.templateName}. `
			.. "Using a placeholder model until Studio art is added."
	)

	local model = Instance.new("Model")
	model.Name = catalogItem.templateName

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Anchored = true
	body.Material = Enum.Material.Metal
	if catalogItem.deviceType == "Server" then
		body.Size = Vector3.new(2.64, 0.95, 2.7)
		body.Color = Color3.fromRGB(92, 102, 120)
		addPortAttachment(body, "pwr_in", "Power", Vector3.new(-0.6, 0, 1.36))
		addPortAttachment(body, "eth_1", "Ethernet", Vector3.new(0.6, 0, 1.36))
	elseif catalogItem.deviceType == "Switch" then
		body.Size = Vector3.new(2.2, 0.8, 1.6)
		body.Color = Color3.fromRGB(58, 118, 196)
		addPortAttachment(body, "pwr_in", "Power", Vector3.new(-0.7, 0, 0.85))
		addPortAttachment(body, "eth_1", "Ethernet", Vector3.new(-0.1, 0, 0.85))
		addPortAttachment(body, "eth_2", "Ethernet", Vector3.new(0.3, 0, 0.85))
		addPortAttachment(body, "eth_3", "Ethernet", Vector3.new(0.7, 0, 0.85))
	else
		body.Size = Vector3.new(1.8, 0.5, 0.8)
		body.Color = Color3.fromRGB(215, 178, 72)
		addPortAttachment(body, "pwr_1", "Power", Vector3.new(-0.5, 0.28, 0))
		addPortAttachment(body, "pwr_2", "Power", Vector3.new(0, 0.28, 0))
		addPortAttachment(body, "pwr_3", "Power", Vector3.new(0.5, 0.28, 0))
	end
	body.Parent = model
	model.PrimaryPart = body
	return model
end

local function cloneDeviceTemplate(catalogItem: Catalog.CatalogItem): Model
	local templates = ServerStorage:FindFirstChild(Config.HARDWARE_TEMPLATES_FOLDER_NAME)
	local template = if templates then templates:FindFirstChild(catalogItem.templateName) else nil
	if template and template:IsA("Model") then
		return template:Clone()
	end
	return buildFallbackDeviceModel(catalogItem)
end

local function isPositionInsidePlot(plot: PlotService.PlotRecord, worldPos: Vector3): boolean
	local bounds = plot.model:FindFirstChild(Config.PLACEMENT_BOUNDS_NAME, true)
	if bounds and bounds:IsA("BasePart") then
		local localPos = bounds.CFrame:PointToObjectSpace(worldPos)
		local half = bounds.Size * 0.5
		return math.abs(localPos.X) <= half.X and math.abs(localPos.Z) <= half.Z
	end

	local localPos = plot.marker.CFrame:PointToObjectSpace(worldPos)
	return math.abs(localPos.X) <= Config.PLOT_PLACE_HALF_EXTENT_X
		and math.abs(localPos.Z) <= Config.PLOT_PLACE_HALF_EXTENT_Z
end

local function placeOnFloor(plot: PlotService.PlotRecord, model: Model, worldPosition: Vector3, yaw: number)
	local boxCFrame, boxSize = model:GetBoundingBox()
	local pivotToBottom = model:GetPivot().Position.Y - (boxCFrame.Position.Y - boxSize.Y * 0.5)
	model:PivotTo(CFrame.new(worldPosition.X, plot.marker.Position.Y + pivotToBottom, worldPosition.Z) * CFrame.Angles(0, yaw, 0))
end

-- Stands a server in a slot. Its front faces the way the rack's does.
local function placeInRack(rack: Model, slot: Attachment, model: Model)
	local boxCFrame, boxSize = model:GetBoundingBox()
	local pivotToBottom = model:GetPivot().Position.Y - (boxCFrame.Position.Y - boxSize.Y * 0.5)
	model:PivotTo(slot.WorldCFrame * CFrame.new(0, pivotToBottom, 0))
	model:SetAttribute(Config.ATTR_RACK_ID, rack:GetAttribute(Config.ATTR_DEVICE_ID))
	model:SetAttribute(Config.ATTR_RACK_SLOT, slot:GetAttribute(Config.ATTR_RACK_SLOT))
end

-- The slot with that number, or nil if it isn't there or something else is in it.
local function findSlot(plot: PlotService.PlotRecord, rack: Model, number: any, moving: Model?): Attachment?
	for _, model in Racks.GetContents(plot.model, rack:GetAttribute(Config.ATTR_DEVICE_ID) :: string) do
		if model ~= moving and model:GetAttribute(Config.ATTR_RACK_SLOT) == number then
			return nil
		end
	end
	for _, slot in Racks.GetSlots(rack) do
		if slot:GetAttribute(Config.ATTR_RACK_SLOT) == number then
			return slot
		end
	end
	return nil
end

local function getYaw(rotationSteps: any): number
	local steps = if typeof(rotationSteps) == "number" and math.abs(rotationSteps) < math.huge
		then math.floor(rotationSteps) % 4
		else 0
	return math.rad(steps * 90)
end

local function makePlacedModel(
	plot: PlotService.PlotRecord,
	owned: OwnedItem,
	catalogItem: Catalog.CatalogItem,
	position: Vector3,
	yaw: number
): Model
	local model = cloneDeviceTemplate(catalogItem)
	placeOnFloor(plot, model, position, yaw)
	model:SetAttribute(Config.ATTR_ITEM_ID, catalogItem.id)
	model:SetAttribute(Config.ATTR_DEVICE_ID, owned.ownedItemId)
	model:SetAttribute(Config.ATTR_DEVICE_TYPE, catalogItem.deviceType)
	model:SetAttribute(Config.ATTR_OWNER_USER_ID, plot.ownerUserId)
	if catalogItem.slotCapacity ~= nil then
		model:SetAttribute(Config.ATTR_SLOT_CAPACITY, catalogItem.slotCapacity)
	end
	CollectionService:AddTag(model, Config.DEVICE_TAG)
	model.Parent = plot.model
	owned.model = model
	return model
end

-- Puts an owned server into a rack that is already standing. The caller registers it for wiring.
local function makeRackedModel(plot: PlotService.PlotRecord, player: Player, owned: OwnedItem, rack: Model, slot: Attachment): Model
	local model = makePlacedModel(plot, owned, Catalog[owned.itemId], slot.WorldPosition, 0)
	placeInRack(rack, slot, model)
	WiringService.RefreshRacked(player, model)
	owned.location = "Placed"
	owned.unavailablePlacement = nil
	return model
end

-- Servers stay in a rack while it's boxed up, so they come back with it.
local function fillRack(player: Player, plot: PlotService.PlotRecord, rack: Model)
	local rackId = rack:GetAttribute(Config.ATTR_DEVICE_ID)
	for _, owned in ownedItemsByUserId[player.UserId] or {} do
		local placement = owned.unavailablePlacement
		if not owned.model and placement and placement.rackId == rackId and Catalog[owned.itemId] then
			local slot = findSlot(plot, rack, placement.rackSlot)
			if slot then
				WiringService.RegisterDevice(player, makeRackedModel(plot, player, owned, rack, slot))
				for _, callback in devicePlacedCallbacks do
					callback(player, owned)
				end
			else
				owned.unavailablePlacement = nil
				owned.location = "Delivery"
			end
		end
	end
end

local function carryNextItem(player: Player)
	local userId = player.UserId
	carriedItemByUserId[userId] = nil
	clearCarryVisual(userId)
	for _, owned in ownedItemsByUserId[userId] or {} do
		local catalogItem = Catalog[owned.itemId]
		if owned.location == "Carried" and not owned.model and catalogItem then
			carriedItemByUserId[userId] = owned
			attachCarryVisual(player, catalogItem)
			break
		end
	end
	broadcastCarried(player)
end

local function handlePurchaseRequest(player: Player, itemId: any): Types.ActionResult
	local ownedList = ownedItemsByUserId[player.UserId]
	if not ownedList or not PlotService.GetPlot(player) then
		return { ok = false, error = "Wait for your plot to load." }
	end
	if typeof(itemId) ~= "string" then
		return { ok = false, error = "Invalid item." }
	end

	local catalogItem = Catalog[itemId]
	if not catalogItem then
		return { ok = false, error = "Unknown hardware item." }
	end

	-- Guard against duplicate/rapid confirmation calls
	if purchaseInFlight[player.UserId] then
		return { ok = false, error = "Purchase already processing." }
	end
	purchaseInFlight[player.UserId] = true

	local ok, result = pcall(function(): Types.ActionResult
		if carriedItemByUserId[player.UserId] ~= nil then
			return { ok = false, error = "Place the item you're carrying first." }
		end

		if not isNearDisplay(player, itemId) then
			return { ok = false, error = "Move closer to the store display." }
		end

		if catalogItem.unlockRequirement ~= nil then
			return { ok = false, error = `Locked: {catalogItem.unlockRequirement}` }
		end

		if not EconomyService.TrySpend(player, catalogItem.price) then
			return { ok = false, error = `Not enough cash (${catalogItem.price} needed).` }
		end

		local owned: OwnedItem = {
			ownedItemId = `owned_{HttpService:GenerateGUID(false)}`,
			itemId = catalogItem.id,
			location = "Carried",
		}
		table.insert(ownedList, owned)
		carryNextItem(player)

		return { ok = true }
	end)

	purchaseInFlight[player.UserId] = nil

	if not ok then
		warn(`[StoreService] Purchase error for {player.Name}: {result}`)
		return { ok = false, error = "Purchase failed." }
	end
	return result
end

-- Reads the rack and slot a request names. All nil means the floor.
local function readRackTarget(
	plot: PlotService.PlotRecord,
	rackId: any,
	slotNumber: any,
	deviceType: any,
	item: Catalog.CatalogItem?,
	moving: Model?
): (Model?, Attachment?, string?)
	local rackOnly = item ~= nil and item.rackOnly == true
	if rackId == nil then
		return nil, nil, if rackOnly then "This server goes in a server rack." else nil
	end
	local rack = Racks.Find(plot.model, rackId)
	if not rack or not Racks.Accepts(rack, deviceType, rackOnly) then
		return nil, nil, if rackOnly then "This server goes in a server rack." else "That doesn't go there."
	end
	local slot = findSlot(plot, rack, slotNumber, moving)
	return rack, slot, if slot then nil else "That slot is taken."
end

local function handlePlaceRequest(player: Player, targetPosition: any, rotationSteps: any, rackId: any, slotNumber: any): Types.ActionResult
	local carried = carriedItemByUserId[player.UserId]
	if not carried or carried.model then
		return { ok = false, error = "You aren't carrying any hardware." }
	end

	local catalogItem = Catalog[carried.itemId]
	if not catalogItem then
		return { ok = false, error = "Unknown carried item." }
	end

	local plot = PlotService.GetPlot(player)
	if not plot then
		return { ok = false, error = "You do not have an assigned plot." }
	end

	if typeof(targetPosition) ~= "Vector3" then
		return { ok = false, error = "Invalid placement position." }
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not (root and root:IsA("BasePart")) then
		return { ok = false, error = "Character not ready." }
	end
	if (root.Position - targetPosition).Magnitude > Config.PLACEMENT_MAX_DISTANCE then
		return { ok = false, error = "Move closer to your plot to place that." }
	end

	local rack, slot, problem = readRackTarget(plot, rackId, slotNumber, catalogItem.deviceType, catalogItem)
	if problem then
		return { ok = false, error = problem }
	elseif not rack and not isPositionInsidePlot(plot, targetPosition) then
		return { ok = false, error = "Place hardware inside your own plot." }
	end

	local placedModel = if rack and slot
		then makeRackedModel(plot, player, carried, rack, slot)
		else makePlacedModel(plot, carried, catalogItem, targetPosition, getYaw(rotationSteps))
	carried.location = "Placed"
	WiringService.RegisterDevice(player, placedModel)
	if Racks.IsRack(placedModel) then
		fillRack(player, plot, placedModel)
	end
	WiringService.RefreshCables(player)
	for _, callback in devicePlacedCallbacks do
		callback(player, carried)
	end
	carryNextItem(player)
	return { ok = true }
end

local MOVABLE_DEVICE_TYPES: { [string]: boolean } = {
	Server = true,
	Switch = true,
	Outlet = true,
	Rack = true,
	Shelf = true,
}

local function isWallMounted(model: Model, plotModel: Model): boolean
	if model:GetAttribute("IsWallMounted") == true then
		return true
	end
	local current: Instance? = model.Parent
	while current and current ~= plotModel do
		if current.Name == "WallSources" then
			return true
		end
		current = current.Parent
	end
	local devId = model:GetAttribute(Config.ATTR_DEVICE_ID)
	return devId == "wall_power_1" or devId == "wall_network_1"
end

local function findOwnedMovableDevice(plot: PlotService.PlotRecord, deviceId: string): Model?
	for _, descendant in plot.model:GetDescendants() do
		if descendant:IsA("Model") and descendant:GetAttribute(Config.ATTR_DEVICE_ID) == deviceId then
			if isWallMounted(descendant, plot.model) then
				return nil
			end
			local deviceType = descendant:GetAttribute(Config.ATTR_DEVICE_TYPE)
			if typeof(deviceType) == "string" and MOVABLE_DEVICE_TYPES[deviceType] then
				return descendant
			end
			return nil
		end
	end
	return nil
end

local function handleMoveDeviceRequest(
	player: Player,
	deviceId: any,
	targetPosition: any,
	rotationSteps: any,
	rackId: any,
	slotNumber: any
): Types.ActionResult
	if typeof(deviceId) ~= "string" or deviceId == "" then
		return { ok = false, error = "Invalid device." }
	end
	if typeof(targetPosition) ~= "Vector3" then
		return { ok = false, error = "Invalid placement position." }
	end

	local plot = PlotService.GetPlot(player)
	if not plot then
		return { ok = false, error = "You do not have an assigned plot." }
	end

	local deviceModel = findOwnedMovableDevice(plot, deviceId)
	if not deviceModel then
		return { ok = false, error = "That equipment cannot be moved." }
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not (root and root:IsA("BasePart")) then
		return { ok = false, error = "Character not ready." }
	end
	if (root.Position - targetPosition).Magnitude > Config.PLACEMENT_MAX_DISTANCE then
		return { ok = false, error = "Move closer to your plot to reposition that." }
	end

	local item = Catalog[deviceModel:GetAttribute(Config.ATTR_ITEM_ID) :: any]
	local rack, slot, problem =
		readRackTarget(plot, rackId, slotNumber, deviceModel:GetAttribute(Config.ATTR_DEVICE_TYPE), item, deviceModel)
	if problem then
		return { ok = false, error = problem }
	elseif not rack and not isPositionInsidePlot(plot, targetPosition) then
		return { ok = false, error = "Move hardware inside your own plot bounds." }
	end

	-- The player reconnects cables after moving the device.
	local disconnected = WiringService.DisconnectDeviceCables(player, deviceId)
	local contents = if Racks.IsRack(deviceModel) then Racks.GetContents(plot.model, deviceId) else {}
	for _, model in contents do
		disconnected += WiringService.DisconnectDeviceCables(player, model:GetAttribute(Config.ATTR_DEVICE_ID) :: string)
	end
	local oldFrame, oldSize = deviceModel:GetBoundingBox()
	local wasRacked = deviceModel:GetAttribute(Config.ATTR_RACK_ID) ~= nil
	if rack and slot then
		placeInRack(rack, slot, deviceModel)
	else
		deviceModel:SetAttribute(Config.ATTR_RACK_ID, nil)
		deviceModel:SetAttribute(Config.ATTR_RACK_SLOT, nil)
		placeOnFloor(plot, deviceModel, targetPosition, getYaw(rotationSteps))
	end
	if rack or wasRacked then
		WiringService.RefreshRacked(player, deviceModel)
	end
	for _, model in contents do
		for _, each in Racks.GetSlots(deviceModel) do
			if each:GetAttribute(Config.ATTR_RACK_SLOT) == model:GetAttribute(Config.ATTR_RACK_SLOT) then
				placeInRack(deviceModel, each, model)
			end
		end
	end
	WiringService.RefreshCables(player, oldFrame, oldSize)

	if disconnected > 0 and not (rack and not Racks.IsShelf(rack)) then
		return { ok = true, error = `Disconnected {disconnected} cable(s). Reconnect to bring it online.` }
	end
	return { ok = true }
end

local function resolvePlacement(plot: PlotService.PlotRecord, placement: SaveData.Placement): (Vector3?, number)
	local marker = plot.marker.CFrame
	local position = marker:PointToWorldSpace(Vector3.new(placement.x, 0, placement.z))
	local _, yaw = (marker * CFrame.Angles(0, placement.yaw, 0)):ToOrientation()
	return if isPositionInsidePlot(plot, position) then position else nil, yaw
end

local function savePlacement(plot: PlotService.PlotRecord, model: Model): SaveData.Placement
	local relative = plot.marker.CFrame:ToObjectSpace(model:GetPivot())
	local _, yaw = relative:ToOrientation()
	return {
		x = relative.X,
		z = relative.Z,
		yaw = yaw,
		rackId = model:GetAttribute(Config.ATTR_RACK_ID) :: any,
		rackSlot = model:GetAttribute(Config.ATTR_RACK_SLOT) :: any,
	}
end

function StoreService.StartPlayer(player: Player, plot: PlotService.PlotRecord, profile: SaveData.Profile)
	for deviceId, placement in profile.layout do
		local model = findOwnedMovableDevice(plot, deviceId)
		local position, yaw = resolvePlacement(plot, placement)
		-- Studio templates start with a server on a shelf. Free its slot if this player has moved it.
		if model and (position or placement.rackId) then
			model:SetAttribute(Config.ATTR_RACK_ID, nil)
			model:SetAttribute(Config.ATTR_RACK_SLOT, nil)
		end
		if model and position and not placement.rackId then
			placeOnFloor(plot, model, position, yaw)
		end
	end

	local ownedList: { OwnedItem } = {}
	ownedItemsByUserId[player.UserId] = ownedList
	for _, savedItem in profile.items do
		local owned: OwnedItem = {
			ownedItemId = savedItem.id,
			itemId = savedItem.itemId,
			location = savedItem.location,
			machineId = savedItem.machineId,
			slotId = savedItem.slotId,
			poweredOff = savedItem.poweredOff,
		}
		table.insert(ownedList, owned)
		local catalogItem = Catalog[savedItem.itemId]
		local placement = savedItem.placement
		if placement then
			if catalogItem and placement.rackId then
				owned.unavailablePlacement = placement -- goes in below, once every rack is standing
			elseif catalogItem then
				local position, yaw = resolvePlacement(plot, placement)
				if position then
					makePlacedModel(plot, owned, catalogItem, position, yaw)
				else
					-- The saved spot is no longer inside the plot, so hand the item back.
					owned.location = "Carried"
				end
			else
				owned.unavailablePlacement = placement
			end
		end
	end

	local rackIds: { [string]: boolean } = {}
	for _, owned in ownedList do
		local catalogItem = Catalog[owned.itemId]
		if catalogItem and catalogItem.category == "Rack" then
			rackIds[owned.ownedItemId] = true
		end
	end
	for _, owned in ownedList do
		local placement = owned.unavailablePlacement
		if placement and placement.rackId and Catalog[owned.itemId] then
			local rack = Racks.Find(plot.model, placement.rackId)
			local slot = if rack then findSlot(plot, rack, placement.rackSlot) else nil
			if rack and slot then
				makeRackedModel(plot, player, owned, rack, slot)
			elseif rack or not rackIds[placement.rackId] then
				owned.unavailablePlacement = nil
				owned.location = "Delivery"
			end
		end
	end
	for deviceId, placement in profile.layout do
		local model = if placement.rackId then findOwnedMovableDevice(plot, deviceId) else nil
		local rack = if model then Racks.Find(plot.model, placement.rackId) else nil
		local slot = if rack then findSlot(plot, rack, placement.rackSlot) else nil
		if model and rack and slot then
			placeInRack(rack, slot, model)
			WiringService.RefreshRacked(player, model)
		end
	end

	characterConnections[player] = player.CharacterAdded:Connect(function()
		local carried = carriedItemByUserId[player.UserId]
		if carried then
			local catalogItem = Catalog[carried.itemId]
			if catalogItem then
				task.defer(function()
					if carriedItemByUserId[player.UserId] == carried then
						attachCarryVisual(player, catalogItem)
					end
				end)
			end
		end
	end)
	carryNextItem(player)
end

-- Live list: BuildService changes part locations in place so they are saved with everything else.
function StoreService.GetOwnedItems(player: Player): { OwnedItem }?
	return ownedItemsByUserId[player.UserId]
end

-- Puts an item the player owns in their hands. False if their hands are full.
function StoreService.StartCarrying(player: Player, owned: OwnedItem): boolean
	if carriedItemByUserId[player.UserId] then
		return false
	end
	owned.location = "Carried"
	carryNextItem(player)
	return true
end

function StoreService.OnDevicePlaced(callback: (player: Player, owned: OwnedItem) -> ())
	table.insert(devicePlacedCallbacks, callback)
end

function StoreService.GetSaveLayout(player: Player, plot: PlotService.PlotRecord): ({ SaveData.Item }, { [string]: SaveData.Placement })
	local items: { SaveData.Item } = {}
	local layout: { [string]: SaveData.Placement } = {}
	local ownedIds: { [string]: boolean } = {}
	for _, owned in ownedItemsByUserId[player.UserId] or {} do
		ownedIds[owned.ownedItemId] = true
		table.insert(items, {
			id = owned.ownedItemId,
			itemId = owned.itemId,
			location = owned.location,
			machineId = owned.machineId,
			slotId = owned.slotId,
			poweredOff = owned.poweredOff,
			placement = if owned.model then savePlacement(plot, owned.model) else owned.unavailablePlacement,
		})
	end
	for _, child in plot.model:GetDescendants() do
		if child:IsA("Model") then
			local deviceId = child:GetAttribute(Config.ATTR_DEVICE_ID)
			local deviceType = child:GetAttribute(Config.ATTR_DEVICE_TYPE)
			if typeof(deviceId) == "string" and not ownedIds[deviceId]
				and typeof(deviceType) == "string" and MOVABLE_DEVICE_TYPES[deviceType]
				and not isWallMounted(child, plot.model) and (child:GetAttribute(Config.ATTR_RACK_ID) or isPositionInsidePlot(plot, child:GetPivot().Position))
			then
				layout[deviceId] = savePlacement(plot, child)
			end
		end
	end
	return items, layout
end

function StoreService.StopPlayer(player: Player)
	local connection = characterConnections[player]
	if connection then
		connection:Disconnect()
		characterConnections[player] = nil
	end
	clearCarryVisual(player.UserId)
	ownedItemsByUserId[player.UserId] = nil
	carriedItemByUserId[player.UserId] = nil
	purchaseInFlight[player.UserId] = nil
end

-- Packs the placed hardware for a move. It waits in the new building as boxes, with any parts still inside.
-- Call after the old building, and every model in it, is gone.
function StoreService.BoxUp(player: Player)
	local ownedRacks: { [any]: boolean } = {}
	for _, owned in ownedItemsByUserId[player.UserId] or {} do
		local catalogItem = Catalog[owned.itemId]
		ownedRacks[owned.ownedItemId] = catalogItem ~= nil and catalogItem.category == "Rack"
	end
	for _, owned in ownedItemsByUserId[player.UserId] or {} do
		local model = owned.model
		if model then
			local rackId = model:GetAttribute(Config.ATTR_RACK_ID) :: any
			owned.model = nil
			-- A shelf that comes with the building stays behind.
			if ownedRacks[rackId] then
				owned.unavailablePlacement = { x = 0, z = 0, yaw = 0, rackId = rackId, rackSlot = model:GetAttribute(Config.ATTR_RACK_SLOT) :: any }
			else
				owned.location = "Delivery"
			end
		end
	end
end

function StoreService.Init()
	if initialized then
		return
	end
	initialized = true

	local remotes = Remotes.Get()
	remotes.RequestPurchase.OnServerInvoke = handlePurchaseRequest
	remotes.RequestPlaceItem.OnServerInvoke = handlePlaceRequest
	remotes.RequestMoveDevice.OnServerInvoke = handleMoveDeviceRequest
	remotes.GetCarriedItem.OnServerInvoke = function(player: Player): Types.CarriedItemSnapshot?
		return getCarriedSnapshot(player.UserId)
	end
end

return StoreService
