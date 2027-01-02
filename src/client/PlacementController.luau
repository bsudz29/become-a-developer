--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Racks = require(ReplicatedStorage.Shared.Racks)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)

local PlacementController = {}

local localPlayer = Players.LocalPlayer
local initialized = false

local carriedItem: Types.CarriedItemSnapshot? = nil
local inspectedItem: Catalog.CatalogItem? = nil
local purchaseBusy = false
local rotationSteps = 0

-- Plot Layout Edit Mode state
local isEditMode = false
local selectedMoveDeviceId: string? = nil
local selectedMoveDeviceType: Types.DeviceType? = nil
local selectedMoveDeviceName: string? = nil
local editToggleButton: TextButton? = nil
local cancelEditButton: TextButton? = nil
local editHighlights: { [Model]: Highlight } = {}

local inspectModal: Frame? = nil
local itemNameLabel: TextLabel? = nil
local itemPriceLabel: TextLabel? = nil
local itemBenefitLabel: TextLabel? = nil
local itemCompatLabel: TextLabel? = nil
local itemUnlockLabel: TextLabel? = nil
local buyButton: TextButton? = nil
local feedbackLabel: TextLabel? = nil

local carryBar: Frame? = nil
local carryText: TextLabel? = nil
local rotateButton: TextButton? = nil
local confirmPlaceButton: TextButton? = nil
local ghostModel: Model? = nil
local ghostPrimary: Part? = nil
local ghostFrontStripe: Part? = nil
local renderConn: RBXScriptConnection? = nil
local lastPreviewPos: Vector3? = nil
local lastPreviewValid = false
local lastPreviewSlot: Attachment? = nil -- the rack slot being pointed at, or nil for the floor

local deliveryPrompt: ProximityPrompt? = nil
local displayPrompts: { [Instance]: ProximityPrompt } = {}
local toastToken = 0

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function showFeedback(text: string, isError: boolean)
	if not feedbackLabel then
		return
	end
	toastToken += 1
	local currentToken = toastToken
	feedbackLabel.Text = text
	feedbackLabel.TextColor3 = if isError then Paper.RED else Paper.GREEN
	feedbackLabel.Visible = true
	task.delay(3.5, function()
		if toastToken == currentToken and feedbackLabel then
			feedbackLabel.Visible = false
		end
	end)
end

local function getOwnPlotModel(): Model?
	local activePlots = Workspace:FindFirstChild(Config.ACTIVE_PLOTS_FOLDER_NAME)
	if not activePlots then
		return nil
	end
	for _, child in activePlots:GetChildren() do
		if child:IsA("Model") and child:GetAttribute(Config.ATTR_OWNER_USER_ID) == localPlayer.UserId then
			return child
		end
	end
	return nil
end

local function isPositionInsideOwnPlot(plotModel: Model, worldPos: Vector3): boolean
	local bounds = plotModel:FindFirstChild(Config.PLACEMENT_BOUNDS_NAME, true)
	if bounds and bounds:IsA("BasePart") then
		local localPos = bounds.CFrame:PointToObjectSpace(worldPos)
		local half = bounds.Size * 0.5
		return math.abs(localPos.X) <= half.X and math.abs(localPos.Z) <= half.Z
	end

	local plotPivot = plotModel:GetPivot()
	local localPos = plotPivot:PointToObjectSpace(worldPos)
	return math.abs(localPos.X) <= Config.PLOT_PLACE_HALF_EXTENT_X
		and math.abs(localPos.Z) <= Config.PLOT_PLACE_HALF_EXTENT_Z
end

local function closeInspectModal()
	inspectedItem = nil
	if inspectModal then
		inspectModal.Visible = false
	end
end

local function openInspectModal(item: Catalog.CatalogItem)
	inspectedItem = item
	if itemNameLabel then
		itemNameLabel.Text = item.name
	end
	if itemPriceLabel then
		itemPriceLabel.Text = `Price: ${item.price}`
	end
	if itemBenefitLabel then
		itemBenefitLabel.Text = `Benefit: {item.benefit}`
	end
	if itemCompatLabel then
		itemCompatLabel.Text = `Compatibility: {item.compatibility}`
	end
	if itemUnlockLabel then
		if item.unlockRequirement then
			itemUnlockLabel.Text = `Unlock: {item.unlockRequirement}`
			itemUnlockLabel.Visible = true
		else
			itemUnlockLabel.Visible = false
		end
	end
	if buyButton then
		buyButton.Active = not purchaseBusy and item.unlockRequirement == nil
		buyButton.Text = if item.unlockRequirement then "Locked" else `Buy (${item.price})`
		buyButton.BackgroundColor3 = if item.unlockRequirement
			then Paper.OFF_TAG
			else Paper.GREEN_TAG
	end
	if inspectModal then
		inspectModal.Visible = true
	end
end

local function getGhostSize(itemId: string, deviceType: Types.DeviceType): Vector3
	if deviceType == "Shelf" then
		return Vector3.new(3.3, 3.6, 3)
	elseif deviceType == "Rack" then
		return Vector3.new(3.5, 7.9, 3.5)
	elseif itemId == "server_chassis_basic" or itemId == "rack_server" then
		return Vector3.new(2.64, 0.96, 2.9) -- 4U
	elseif deviceType == "Server" then
		return Vector3.new(2.64, 0.48, 2.9) -- 2U
	elseif deviceType == "Switch" then
		return Vector3.new(2.2, 0.5, 1.33)
	end
	return Vector3.new(2, 0.37, 0.62)
end

local function destroyGhost()
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	if ghostModel then
		ghostModel:Destroy()
		ghostModel = nil
	end
	ghostPrimary = nil
	ghostFrontStripe = nil
	lastPreviewPos = nil
	lastPreviewValid = false
	lastPreviewSlot = nil
end

local function clearEditHighlights()
	for _, hl in editHighlights do
		hl:Destroy()
	end
	table.clear(editHighlights)
end

local function isWallMountedDevice(model: Model, plotModel: Model): boolean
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

local function refreshEditHighlights()
	clearEditHighlights()
	if not isEditMode then
		return
	end
	local plotModel = getOwnPlotModel()
	if not plotModel then
		return
	end
	for _, descendant in plotModel:GetDescendants() do
		if not descendant:IsA("Model") or isWallMountedDevice(descendant, plotModel) then
			continue
		end
		local devId = descendant:GetAttribute(Config.ATTR_DEVICE_ID)
		local devType = descendant:GetAttribute(Config.ATTR_DEVICE_TYPE)
		if
			typeof(devId) == "string"
			and (devType == "Server" or devType == "Switch" or devType == "Outlet" or devType == "Rack" or devType == "Shelf")
		then
			local hl = Instance.new("Highlight")
			hl.Name = "EditModeHighlight"
			hl.FillTransparency = 0.72
			hl.OutlineTransparency = 0
			if selectedMoveDeviceId == devId then
				hl.FillColor = Config.HIGHLIGHT_COMPATIBLE_COLOR
				hl.OutlineColor = Config.HIGHLIGHT_COMPATIBLE_COLOR
			else
				hl.FillColor = Color3.fromRGB(90, 190, 255)
				hl.OutlineColor = Color3.fromRGB(200, 238, 255)
			end
			hl.Parent = descendant
			editHighlights[descendant] = hl
		end
	end
end

local function updateCarryUI()
	if not carryBar then
		return
	end
	if editToggleButton then
		editToggleButton.Visible = carriedItem == nil
		editToggleButton.Text = if isEditMode then "Done Editing" else "Edit Layout"
		editToggleButton.BackgroundColor3 = if isEditMode
			then Paper.RED_TAG
			else Paper.TAPE
		editToggleButton.TextColor3 = if isEditMode
			then Color3.new(1, 1, 1)
			else Paper.INK
	end

	local degrees = (rotationSteps % 4) * 90
	if carriedItem then
		carryBar.Visible = true
		if carryText then
			carryText.Text = `Click to place {carriedItem.name}`
		end
		if rotateButton then
			rotateButton.Visible = true
			rotateButton.Text = `Rotate {degrees}°`
		end
		if confirmPlaceButton then
			confirmPlaceButton.Visible = true
			confirmPlaceButton.Text = "Place"
		end
		if cancelEditButton then
			cancelEditButton.Visible = false
		end
	elseif isEditMode and selectedMoveDeviceId then
		carryBar.Visible = true
		if carryText then
			carryText.Text = `Click to move {selectedMoveDeviceName or selectedMoveDeviceId} • {degrees}° (R)`
		end
		if rotateButton then
			rotateButton.Visible = true
			rotateButton.Text = `Rotate {degrees}°`
		end
		if confirmPlaceButton then
			confirmPlaceButton.Visible = true
			confirmPlaceButton.Text = "Move"
		end
		if cancelEditButton then
			cancelEditButton.Visible = true
		end
	elseif isEditMode then
		carryBar.Visible = true
		if carryText then
			carryText.Text = "Tap the equipment you want to move"
		end
		if rotateButton then
			rotateButton.Visible = false
		end
		if confirmPlaceButton then
			confirmPlaceButton.Visible = false
		end
		if cancelEditButton then
			cancelEditButton.Visible = true
		end
	else
		carryBar.Visible = false
	end
end

-- The rack of this player's being pointed at: the rack itself, or one of the servers in it.
local function findRackFrom(instance: Instance?, plotModel: Model): Model?
	local current = instance
	while current and current.Parent ~= plotModel do
		current = current.Parent
	end
	if not current or not current:IsA("Model") then
		return nil
	end
	return if Racks.IsRack(current) then current else Racks.Find(plotModel, current:GetAttribute(Config.ATTR_RACK_ID))
end

local function findRackNear(position: Vector3, plotModel: Model, deviceType: string, rackOnly: boolean?): Model?
	local best: Model? = nil
	local bestDistance = Config.RACK_SNAP_DISTANCE
	for _, child in plotModel:GetChildren() do
		if Racks.IsRack(child) and Racks.Accepts(child :: Model, deviceType, rackOnly) then
			local offset = (child :: Model):GetPivot().Position - position
			local distance = Vector2.new(offset.X, offset.Z).Magnitude
			if distance < bestDistance then
				best, bestDistance = child :: Model, distance
			end
		end
	end
	return best
end

local function startGhostPreview(item: Types.CarriedItemSnapshot)
	destroyGhost()

	local size = getGhostSize(item.itemId, item.deviceType)
	local model = Instance.new("Model")
	model.Name = "PlacementGhost"

	local part = Instance.new("Part")
	part.Name = "Body"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 0.52
	part.Material = Enum.Material.Neon
	part.Size = size
	part.Parent = model
	model.PrimaryPart = part

	-- Bright directional bar on the local -Z front face (matches HardwareTemplates)
	local stripe = Instance.new("Part")
	stripe.Name = "FrontStripe"
	stripe.Anchored = true
	stripe.CanCollide = false
	stripe.CanQuery = false
	stripe.CanTouch = false
	stripe.Transparency = 0.15
	stripe.Material = Enum.Material.Neon
	stripe.Color = Color3.fromRGB(255, 255, 255)
	stripe.Size = Vector3.new(size.X * 0.82, math.max(0.18, size.Y * 0.16), 0.16)
	stripe.CFrame = part.CFrame * CFrame.new(0, size.Y * 0.22, -size.Z * 0.5 - 0.08)
	stripe.Parent = model

	local stripeWeld = Instance.new("WeldConstraint")
	stripeWeld.Part0 = part
	stripeWeld.Part1 = stripe
	stripeWeld.Parent = stripe
	stripe.Anchored = false

	-- Port preview dots (gold Power + blue Ethernet) on the face that holds the ports:
	-- the back of servers, the front of switches, and the top of power strips.
	local function getPortDotCFrame(side: number): CFrame
		if item.deviceType == "Server" then
			return part.CFrame * CFrame.new(-size.X * 0.26 * side, 0, size.Z * 0.5 + 0.09)
		elseif item.deviceType == "Outlet" then
			return part.CFrame * CFrame.new(size.X * 0.26 * side, size.Y * 0.5 + 0.09, 0) * CFrame.Angles(math.pi / 2, 0, 0)
		end
		return part.CFrame * CFrame.new(size.X * 0.26 * side, -size.Y * 0.12, -size.Z * 0.5 - 0.09)
	end
	local pwrDot = Instance.new("Part")
	pwrDot.Name = "PowerPreviewDot"
	pwrDot.Anchored = false
	pwrDot.CanCollide = false
	pwrDot.CanQuery = false
	pwrDot.CanTouch = false
	pwrDot.Material = Enum.Material.Neon
	pwrDot.Color = Config.CABLE_COLORS.Power
	pwrDot.Size = Vector3.new(0.28, 0.28, 0.18)
	pwrDot.CFrame = getPortDotCFrame(1)
	pwrDot.Parent = model
	local pwrWeld = Instance.new("WeldConstraint")
	pwrWeld.Part0 = part
	pwrWeld.Part1 = pwrDot
	pwrWeld.Parent = pwrDot

	local ethDot = Instance.new("Part")
	ethDot.Name = "EthPreviewDot"
	ethDot.Anchored = false
	ethDot.CanCollide = false
	ethDot.CanQuery = false
	ethDot.CanTouch = false
	ethDot.Material = Enum.Material.Neon
	ethDot.Color = Config.CABLE_COLORS.Ethernet
	ethDot.Size = Vector3.new(0.28, 0.28, 0.18)
	ethDot.CFrame = getPortDotCFrame(-1)
	ethDot.Parent = model
	local ethWeld = Instance.new("WeldConstraint")
	ethWeld.Part0 = part
	ethWeld.Part1 = ethDot
	ethWeld.Parent = ethDot

	local frontGui = Instance.new("SurfaceGui")
	frontGui.Face = Enum.NormalId.Front
	frontGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	frontGui.CanvasSize = Vector2.new(200, 60)
	frontGui.AlwaysOnTop = false
	frontGui.Parent = stripe

	local frontLabel = Instance.new("TextLabel")
	frontLabel.Size = UDim2.fromScale(1, 1)
	frontLabel.BackgroundTransparency = 1
	frontLabel.Font = Enum.Font.GothamBlack
	frontLabel.Text = if item.deviceType == "Switch" then "FRONT / PORTS" else "FRONT"
	frontLabel.TextColor3 = Color3.fromRGB(20, 22, 28)
	frontLabel.TextScaled = true
	frontLabel.Parent = frontGui

	model.Parent = Workspace
	ghostModel = model
	ghostPrimary = part
	ghostFrontStripe = stripe

	renderConn = RunService.RenderStepped:Connect(function()
		local currentModel = ghostModel
		local currentGhost = ghostPrimary
		local character = localPlayer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if not currentModel or not currentGhost or not root or not root:IsA("BasePart") then
			return
		end

		local plotModel = getOwnPlotModel()
		local targetPos: Vector3
		local hitInstance: Instance? = nil
		local isTouch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
		local camera = Workspace.CurrentCamera

		if isTouch then
			targetPos = root.Position + root.CFrame.LookVector * 5
		elseif camera then
			local mousePos = UserInputService:GetMouseLocation()
			local ray = camera:ViewportPointToRay(mousePos.X, mousePos.Y)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			if character then
				params.FilterDescendantsInstances = { character, currentModel }
			end
			local hit = Workspace:Raycast(ray.Origin, ray.Direction * 40, params)
			if hit then
				targetPos = hit.Position
				hitInstance = hit.Instance
			else
				targetPos = root.Position + root.CFrame.LookVector * 5
			end
		else
			targetPos = root.Position + root.CFrame.LookVector * 5
		end

		local floorY = if plotModel then plotModel:GetPivot().Position.Y else targetPos.Y
		local valid = plotModel ~= nil
			and isPositionInsideOwnPlot(plotModel, targetPos)
			and (root.Position - targetPos).Magnitude <= Config.PLACEMENT_MAX_DISTANCE

		local yaw = math.rad((rotationSteps % 4) * 90)
		local targetCFrame = CFrame.new(targetPos.X, floorY + currentGhost.Size.Y * 0.5, targetPos.Z)
			* CFrame.Angles(0, yaw, 0)
		lastPreviewPos = Vector3.new(targetPos.X, floorY, targetPos.Z)

		-- Equipment snaps into a rack or onto a shelf.
		local catalogItem = Catalog[item.itemId]
		local rackOnly = catalogItem ~= nil and catalogItem.rackOnly
		local slot: Attachment? = nil
		local rack = if not plotModel then nil
			elseif isTouch then findRackNear(targetPos, plotModel, item.deviceType, rackOnly)
			else findRackFrom(hitInstance, plotModel)
		if rack and plotModel and Racks.Accepts(rack, item.deviceType, rackOnly) then
			local moving: Model? = nil
			for _, child in plotModel:GetChildren() do
				if selectedMoveDeviceId and child:IsA("Model") and child:GetAttribute(Config.ATTR_DEVICE_ID) == selectedMoveDeviceId then
					moving = child
				end
			end
			slot = Racks.GetFreeSlot(plotModel, rack, if isTouch then nil else targetPos.Y, moving)
			if slot then
				lastPreviewPos = slot.WorldPosition
				valid = (root.Position - slot.WorldPosition).Magnitude <= Config.PLACEMENT_MAX_DISTANCE
				targetCFrame = slot.WorldCFrame * CFrame.new(0, currentGhost.Size.Y * 0.5, 0)
			else
				valid = false
			end
		elseif rackOnly then
			valid = false
		end
		lastPreviewSlot = slot
		lastPreviewValid = valid
		currentModel:PivotTo(targetCFrame)
		currentGhost.Color = if valid then Config.HIGHLIGHT_COMPATIBLE_COLOR else Config.HIGHLIGHT_OCCUPIED_COLOR
		if ghostFrontStripe then
			ghostFrontStripe.Color = if valid then Color3.fromRGB(235, 255, 240) else Color3.fromRGB(255, 215, 210)
		end
	end)
end

local function submitPlace()
	if not lastPreviewPos or not lastPreviewValid then
		local item = if carriedItem then Catalog[carriedItem.itemId] else nil
		showFeedback(if item and item.rackOnly then "Point at a free slot in a server rack." else "Move the preview inside your plot (green) first.", true)
		return
	end
	local slot = lastPreviewSlot
	local rack = if slot then slot:FindFirstAncestorWhichIsA("Model") else nil
	local isShelf = rack ~= nil and Racks.IsShelf(rack)
	local rackId = if rack then rack:GetAttribute(Config.ATTR_DEVICE_ID) else nil
	local slotNumber = if slot then slot:GetAttribute(Config.ATTR_RACK_SLOT) else nil

	if carriedItem then
		local result = Remotes.Get().RequestPlaceItem:InvokeServer(lastPreviewPos, rotationSteps, rackId, slotNumber) :: Types.ActionResult
		if result.ok then
			showFeedback(if isShelf then "On the shelf! Wire Power & Ethernet to bring it online." elseif rackId then "In the rack! It shares the rack's power and network." else "Placed! Wire Power & Ethernet to bring it online.", false)
		else
			showFeedback(result.error or "Could not place item.", true)
		end
		return
	end

	if isEditMode and selectedMoveDeviceId then
		local movingId = selectedMoveDeviceId
		local result =
			Remotes.Get().RequestMoveDevice:InvokeServer(movingId, lastPreviewPos, rotationSteps, rackId, slotNumber) :: Types.ActionResult
		if result.ok then
			selectedMoveDeviceId = nil
			selectedMoveDeviceType = nil
			selectedMoveDeviceName = nil
			destroyGhost()
			refreshEditHighlights()
			updateCarryUI()
			showFeedback(result.error or "Moved equipment!", false)
		else
			showFeedback(result.error or "Could not move equipment.", true)
		end
	end
end

local function setEditMode(enabled: boolean)
	if isEditMode == enabled then
		return
	end
	if enabled and carriedItem then
		showFeedback("Place the item you're carrying before editing layout.", true)
		return
	end
	isEditMode = enabled
	localPlayer:SetAttribute("InLayoutEditMode", enabled)
	selectedMoveDeviceId = nil
	selectedMoveDeviceType = nil
	selectedMoveDeviceName = nil
	rotationSteps = 0
	if not enabled then
		destroyGhost()
	end
	refreshEditHighlights()
	updateCarryUI()
end

local function trySelectMovableDevice(screenPos: Vector2)
	if not isEditMode or carriedItem then
		return
	end
	local camera = Workspace.CurrentCamera
	local plotModel = getOwnPlotModel()
	if not camera or not plotModel then
		return
	end

	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { plotModel }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 40, params)
	if not hit or not hit.Instance then
		return
	end

	local current: Instance? = hit.Instance
	while current and current ~= plotModel do
		if current:IsA("Model") then
			if isWallMountedDevice(current, plotModel) then
				return
			end
			local devId = current:GetAttribute(Config.ATTR_DEVICE_ID)
			local devType = current:GetAttribute(Config.ATTR_DEVICE_TYPE)
			if
				typeof(devId) == "string"
				and (devType == "Server" or devType == "Switch" or devType == "Outlet" or devType == "Rack" or devType == "Shelf")
			then
				selectedMoveDeviceId = devId
				selectedMoveDeviceType = devType :: Types.DeviceType
				selectedMoveDeviceName = current.Name
				local itemId = current:GetAttribute(Config.ATTR_ITEM_ID)
				local _, yaw = current:GetPivot():ToEulerAnglesYXZ()
				rotationSteps = math.floor(math.deg(yaw) / 90 + 0.5) % 4
				startGhostPreview({
					ownedItemId = "",
					itemId = if typeof(itemId) == "string" then itemId else "",
					name = current.Name,
					deviceType = devType :: Types.DeviceType,
				})
				refreshEditHighlights()
				updateCarryUI()
				return
			end
		end
		current = current.Parent
	end
end

local function submitBuy()
	local item = inspectedItem
	if not item or purchaseBusy then
		return
	end

	purchaseBusy = true
	if buyButton then
		buyButton.Active = false
		buyButton.Text = "Buying..."
	end

	local ok, result = pcall(function(): Types.ActionResult
		return Remotes.Get().RequestPurchase:InvokeServer(item.id) :: Types.ActionResult
	end)

	purchaseBusy = false
	if buyButton and inspectedItem then
		buyButton.Active = inspectedItem.unlockRequirement == nil
		buyButton.Text = if inspectedItem.unlockRequirement then "Locked" else `Buy (${inspectedItem.price})`
	end

	if not ok then
		showFeedback("Purchase failed. Try again.", true)
		return
	end

	if result.ok then
		closeInspectModal()
		showFeedback(`Bought {item.name}! Carry it back to your shack.`, false)
	else
		showFeedback(result.error or "Purchase failed.", true)
	end
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("StoreAndPlacementUI")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "StoreAndPlacementUI"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	-- Toast feedback label (top-center)
	local toast = Instance.new("TextLabel")
	toast.Name = "FeedbackToast"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 18)
	toast.Size = UDim2.fromOffset(380, 34)
	toast.BackgroundColor3 = Paper.TAPE
	toast.BackgroundTransparency = 0
	toast.Font = Paper.HAND
	toast.TextSize = 19
	toast.TextWrapped = true
	toast.Visible = false
	toast.Parent = screenGui
	Paper.Border(toast, Color3.fromRGB(150, 138, 108), 1)
	feedbackLabel = toast

	-- Store display inspection modal (center)
	local modal = Instance.new("Frame")
	modal.Name = "InspectModal"
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.fromOffset(320, 228)
	modal.BackgroundColor3 = Paper.CARD
	modal.BorderSizePixel = 0
	modal.Visible = false
	modal.Parent = screenGui

	Paper.Border(modal, Color3.fromRGB(150, 138, 108), 1)

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 14)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 16)
	pad.PaddingRight = UDim.new(0, 16)
	pad.Parent = modal

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = modal

	local nameLbl = Instance.new("TextLabel")
	nameLbl.BackgroundTransparency = 1
	nameLbl.Size = UDim2.new(1, 0, 0, 24)
	nameLbl.Font = Paper.MARKER
	nameLbl.TextColor3 = Paper.INK
	nameLbl.TextSize = 20
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.LayoutOrder = 1
	nameLbl.Parent = modal
	itemNameLabel = nameLbl

	local priceLbl = Instance.new("TextLabel")
	priceLbl.BackgroundTransparency = 1
	priceLbl.Size = UDim2.new(1, 0, 0, 20)
	priceLbl.Font = Paper.MARKER
	priceLbl.TextColor3 = Paper.GREEN
	priceLbl.TextSize = 17
	priceLbl.TextXAlignment = Enum.TextXAlignment.Left
	priceLbl.LayoutOrder = 2
	priceLbl.Parent = modal
	itemPriceLabel = priceLbl

	local benefitLbl = Instance.new("TextLabel")
	benefitLbl.BackgroundTransparency = 1
	benefitLbl.Size = UDim2.new(1, 0, 0, 40)
	benefitLbl.Font = Paper.HAND
	benefitLbl.TextColor3 = Paper.INK
	benefitLbl.TextSize = 18
	benefitLbl.TextWrapped = true
	benefitLbl.TextXAlignment = Enum.TextXAlignment.Left
	benefitLbl.TextYAlignment = Enum.TextYAlignment.Top
	benefitLbl.LayoutOrder = 3
	benefitLbl.Parent = modal
	itemBenefitLabel = benefitLbl

	local compatLbl = Instance.new("TextLabel")
	compatLbl.BackgroundTransparency = 1
	compatLbl.Size = UDim2.new(1, 0, 0, 36)
	compatLbl.Font = Paper.HAND
	compatLbl.TextColor3 = Paper.MUTED
	compatLbl.TextSize = 17
	compatLbl.TextWrapped = true
	compatLbl.TextXAlignment = Enum.TextXAlignment.Left
	compatLbl.TextYAlignment = Enum.TextYAlignment.Top
	compatLbl.LayoutOrder = 4
	compatLbl.Parent = modal
	itemCompatLabel = compatLbl

	local unlockLbl = Instance.new("TextLabel")
	unlockLbl.BackgroundTransparency = 1
	unlockLbl.Size = UDim2.new(1, 0, 0, 18)
	unlockLbl.Font = Paper.MARKER
	unlockLbl.TextColor3 = Paper.RED
	unlockLbl.TextSize = 14
	unlockLbl.TextXAlignment = Enum.TextXAlignment.Left
	unlockLbl.Visible = false
	unlockLbl.LayoutOrder = 5
	unlockLbl.Parent = modal
	itemUnlockLabel = unlockLbl

	local btnRow = Instance.new("Frame")
	btnRow.BackgroundTransparency = 1
	btnRow.Size = UDim2.new(1, 0, 0, 34)
	btnRow.LayoutOrder = 6
	btnRow.Parent = modal

	local buyBtn = Instance.new("TextButton")
	buyBtn.Size = UDim2.new(0.62, -4, 1, 0)
	buyBtn.BackgroundColor3 = Paper.GREEN_TAG
	buyBtn.Font = Paper.MARKER
	buyBtn.Text = "Buy"
	buyBtn.TextColor3 = Color3.new(1, 1, 1)
	buyBtn.TextSize = 17
	buyBtn.Parent = btnRow
	Paper.Border(buyBtn, Color3.fromRGB(150, 138, 108), 1)
	buyBtn.Activated:Connect(submitBuy)
	buyButton = buyBtn

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, 0, 0, 0)
	closeBtn.Size = UDim2.new(0.38, -4, 1, 0)
	closeBtn.BackgroundColor3 = Paper.TAPE
	closeBtn.Font = Paper.MARKER
	closeBtn.Text = "Close"
	closeBtn.TextColor3 = Paper.INK
	closeBtn.TextSize = 16
	closeBtn.Parent = btnRow
	Paper.Border(closeBtn, Color3.fromRGB(150, 138, 108), 1)
	closeBtn.Activated:Connect(closeInspectModal)

	modal.Rotation = -0.6
	inspectModal = modal

	-- Carry & Placement bar (bottom-center)
	local bar = Instance.new("Frame")
	bar.Name = "CarryBar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -20)
	bar.Size = UDim2.fromOffset(500, 50)
	bar.BackgroundColor3 = Paper.TAPE
	bar.BackgroundTransparency = 0
	bar.BorderSizePixel = 0
	bar.Visible = false
	bar.Parent = screenGui
	Paper.Border(bar, Color3.fromRGB(150, 138, 108), 1)

	local barText = Instance.new("TextLabel")
	barText.BackgroundTransparency = 1
	barText.Position = UDim2.fromOffset(12, 0)
	barText.Size = UDim2.new(0.45, -12, 1, 0)
	barText.Font = Paper.HAND
	barText.TextColor3 = Paper.INK
	barText.TextSize = 18
	barText.TextWrapped = true
	barText.TextXAlignment = Enum.TextXAlignment.Left
	barText.Parent = bar
	carryText = barText

	local rotateBtn = Instance.new("TextButton")
	rotateBtn.AnchorPoint = Vector2.new(1, 0.5)
	rotateBtn.Position = UDim2.new(0.77, -4, 0.5, 0)
	rotateBtn.Size = UDim2.fromOffset(104, 34)
	rotateBtn.BackgroundColor3 = Paper.TAPE
	rotateBtn.Font = Paper.MARKER
	rotateBtn.Text = "Rotate 0°"
	rotateBtn.TextColor3 = Paper.INK
	rotateBtn.TextSize = 14
	rotateBtn.Parent = bar
	Paper.Border(rotateBtn, Color3.fromRGB(150, 138, 108), 1)
	rotateBtn.Activated:Connect(function()
		rotationSteps = (rotationSteps + 1) % 4
		updateCarryUI()
	end)
	rotateButton = rotateBtn

	local placeBtn = Instance.new("TextButton")
	placeBtn.AnchorPoint = Vector2.new(1, 0.5)
	placeBtn.Position = UDim2.new(1, -10, 0.5, 0)
	placeBtn.Size = UDim2.fromOffset(72, 32)
	placeBtn.BackgroundColor3 = Paper.GREEN_TAG
	placeBtn.Font = Paper.MARKER
	placeBtn.Text = "Place"
	placeBtn.TextColor3 = Color3.new(1, 1, 1)
	placeBtn.TextSize = 15
	placeBtn.Parent = bar
	Paper.Border(placeBtn, Color3.fromRGB(150, 138, 108), 1)
	placeBtn.Activated:Connect(submitPlace)
	confirmPlaceButton = placeBtn

	local cancelBtn = Instance.new("TextButton")
	cancelBtn.AnchorPoint = Vector2.new(1, 0.5)
	cancelBtn.Position = UDim2.new(0.58, -4, 0.5, 0)
	cancelBtn.Size = UDim2.fromOffset(58, 32)
	cancelBtn.BackgroundColor3 = Paper.RED_TAG
	cancelBtn.Font = Paper.MARKER
	cancelBtn.Text = "Exit"
	cancelBtn.TextColor3 = Color3.new(1, 1, 1)
	cancelBtn.TextSize = 14
	cancelBtn.Visible = false
	cancelBtn.Parent = bar
	cancelBtn.Activated:Connect(function()
		setEditMode(false)
	end)
	cancelEditButton = cancelBtn

	carryBar = bar

	-- Compact bottom-right Layout Edit Mode toggle
	local editToggle = Instance.new("TextButton")
	editToggle.Name = "EditLayoutButton"
	editToggle.AnchorPoint = Vector2.new(1, 1)
	-- Touch screens have the jump button in this corner.
	editToggle.Position = UDim2.new(1, -16, 1, if UserInputService.TouchEnabled then -150 else -16)
	editToggle.Rotation = -1
	editToggle.Size = UDim2.fromOffset(130, 36)
	editToggle.BackgroundColor3 = Paper.TAPE
	editToggle.Font = Paper.MARKER
	editToggle.Text = "Edit Layout"
	editToggle.TextColor3 = Paper.INK
	editToggle.TextSize = 15
	editToggle.Parent = screenGui
	Paper.Border(editToggle, Color3.fromRGB(150, 138, 108), 1)
	editToggle.Activated:Connect(function()
		setEditMode(not isEditMode)
	end)
	editToggleButton = editToggle
end

local function attachDisplayPrompt(display: Instance)
	if displayPrompts[display] then
		return
	end
	local itemIdAttr = display:GetAttribute(Config.ATTR_ITEM_ID)
	if typeof(itemIdAttr) ~= "string" then
		return
	end
	local item = Catalog[itemIdAttr]
	if not item then
		warn(`[PlacementController] Display '{display:GetFullName()}' has unknown ItemId '{itemIdAttr}'.`)
		return
	end

	local parentPart: BasePart? = if display:IsA("BasePart")
		then display
		elseif display:IsA("Model") then (display.PrimaryPart or display:FindFirstChildWhichIsA("BasePart", true))
		else nil
	if not parentPart then
		return
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Inspect"
	prompt.ObjectText = `{item.name} (${item.price})`
	prompt.MaxActivationDistance = Config.STORE_INTERACT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = parentPart

	prompt.Triggered:Connect(function()
		openInspectModal(item)
	end)

	displayPrompts[display] = prompt
end

-- Boxes from an order wait in the studio. Only their owner gets a prompt, and only with empty hands.
local function attachDeliveryPrompt(pile: Instance)
	local plotModel = pile.Parent
	local pallet = pile:WaitForChild("Pallet", 10)
	if not plotModel or plotModel:GetAttribute(Config.ATTR_OWNER_USER_ID) ~= localPlayer.UserId or not pallet then
		return
	end
	local count = pile:GetAttribute(Config.ATTR_DELIVERY_COUNT)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DeliveryPrompt"
	prompt.ActionText = `Pick up {pile:GetAttribute(Config.ATTR_DELIVERY_NEXT)}`
	prompt.Enabled = carriedItem == nil
	prompt.MaxActivationDistance = 9
	prompt.ObjectText = if count == 1 then "1 box delivered" else `{count} boxes delivered`
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 60)
	prompt.Triggered:Connect(function()
		local ok, result = pcall(function(): Types.ActionResult
			return Remotes.Get().PickUpDelivery:InvokeServer()
		end)
		if not ok or not result.ok then
			showFeedback(if ok then result.error or "Couldn't pick that up." else "Couldn't pick that up. Try again.", true)
		end
	end)
	prompt.Parent = pallet
	deliveryPrompt = prompt
end

local function applyCarriedState(snapshot: Types.CarriedItemSnapshot?)
	carriedItem = snapshot
	if deliveryPrompt then
		deliveryPrompt.Enabled = snapshot == nil
	end
	localPlayer:SetAttribute("IsCarryingHardware", snapshot ~= nil)
	rotationSteps = 0
	updateCarryUI()
	if snapshot then
		startGhostPreview(snapshot)
	else
		destroyGhost()
	end
end

local function handleWorldActivate(screenPos: Vector2)
	if carriedItem then
		submitPlace()
		return
	end
	if isEditMode then
		if selectedMoveDeviceId then
			submitPlace()
		else
			trySelectMovableDevice(screenPos)
		end
	end
end

function PlacementController.Init()
	if initialized then
		return
	end
	initialized = true

	buildUI()

	local remotes = Remotes.Get()
	remotes.CarriedItemUpdated.OnClientEvent:Connect(applyCarriedState)
	localPlayer:GetAttributeChangedSignal(Config.ATTR_BUILDING_LEVEL):Connect(function()
		closeInspectModal()
		setEditMode(false)
	end)

	task.spawn(function()
		local initial = remotes.GetCarriedItem:InvokeServer()
		applyCarriedState(initial :: Types.CarriedItemSnapshot?)
	end)

	for _, display in CollectionService:GetTagged(Config.STORE_DISPLAY_TAG) do
		attachDisplayPrompt(display)
	end
	CollectionService:GetInstanceAddedSignal(Config.STORE_DISPLAY_TAG):Connect(attachDisplayPrompt)
	CollectionService:GetInstanceRemovedSignal(Config.STORE_DISPLAY_TAG):Connect(function(display)
		local prompt = displayPrompts[display]
		if prompt then
			prompt:Destroy()
			displayPrompts[display] = nil
		end
	end)

	for _, pile in CollectionService:GetTagged(Config.DELIVERY_PILE_TAG) do
		task.spawn(attachDeliveryPrompt, pile)
	end
	CollectionService:GetInstanceAddedSignal(Config.DELIVERY_PILE_TAG):Connect(attachDeliveryPrompt)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.R and (carriedItem or (isEditMode and selectedMoveDeviceId)) then
			rotationSteps = (rotationSteps + 1) % 4
			updateCarryUI()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not gameProcessed then
			handleWorldActivate(UserInputService:GetMouseLocation())
		elseif not gameProcessed and input.KeyCode == Enum.KeyCode.Escape then
			if inspectModal and inspectModal.Visible then
				closeInspectModal()
			elseif isEditMode then
				if selectedMoveDeviceId then
					selectedMoveDeviceId = nil
					selectedMoveDeviceType = nil
					selectedMoveDeviceName = nil
					destroyGhost()
					refreshEditHighlights()
					updateCarryUI()
				else
					setEditMode(false)
				end
			end
		end
	end)

	UserInputService.TouchTapInWorld:Connect(function(touchPosition: Vector2, processedByUI: boolean)
		if not processedByUI then
			handleWorldActivate(touchPosition)
		end
	end)
end

return PlacementController
