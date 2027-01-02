--!strict

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local PartsCatalog = require(ReplicatedStorage.Shared.PartsCatalog)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Racks = require(ReplicatedStorage.Shared.Racks)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)

local BuildController = {}

local INK = Paper.INK
local MUTED = Paper.MUTED
local GREEN = Paper.GREEN_TAG
local RED = Paper.RED_TAG
local BORDER = Paper.MUTED
local BUTTON = Paper.TAPE
local SELECTED = Paper.STICKY

local MISSING_CONNECTIONS: { [string]: string } = {
	["No Power & No Network"] = "power and network",
	["No Power"] = "power",
	["No Network"] = "a network cable",
}

local PROMPT_NAME = "BuildPrompt"
local CAMERA_BINDING = "BuildLeanIn"
local PROMPT_REFRESH_SECONDS = 0.5
-- Parts are offered in the order a server goes together.
local KIND_ORDER = { "PcRam", "PcCpu", "PcGpu", "Motherboard", "Cpu", "Cooler", "Ram", "Storage", "PowerSupply" }

local localPlayer = Players.LocalPlayer
local initialized = false
local busy = false
local snapshot: Types.BuildSnapshot = { machines = {}, looseParts = {} }

local openMachineId: string? = nil
local openModel: Model? = nil
local openConnections: { RBXScriptConnection } = {}
local selectedPartId: string? = nil
local selectedSlotId: string? = nil -- an installed part the player tapped
local ghostFolder: Folder? = nil
local workLight: Part? = nil -- lights the case while building, for this player only
local hiddenParts: { [BasePart]: number } = {} -- original LocalTransparencyModifier
local savedCameraType = Enum.CameraType.Custom
local savedCameraCFrame: CFrame? = nil
local promptsWereEnabled = true

local gui: ScreenGui
local titleLabel: TextLabel
local statsLabel: TextLabel
local messageLabel: TextLabel
local partList: ScrollingFrame
local takeOutButton: TextButton
local powerButton: TextButton
local refresh: () -> ()

local function getOwnPlotModel(): Model?
	local activePlots = Workspace:FindFirstChild(Config.ACTIVE_PLOTS_FOLDER_NAME)
	for _, child in if activePlots then activePlots:GetChildren() else {} do
		if child:IsA("Model") and child:GetAttribute(Config.ATTR_OWNER_USER_ID) == localPlayer.UserId then
			return child
		end
	end
	return nil
end

-- The dev PC keeps its parts in a tower beside the monitor.
local function getCase(model: Model): Model
	local tower = model:FindFirstChild(Config.UPGRADE_TOWER_NAME)
	return if tower and tower:IsA("Model") then tower else model
end

-- The dev PC is always open for parts. Servers must be switched off.
local function isLocked(machine: Types.MachineBuild): boolean
	return machine.pcStats == nil and machine.poweredOn
end

local function getInstalled(machine: Types.MachineBuild): BuildRules.InstalledParts
	local installed: BuildRules.InstalledParts = {}
	for slotId, part in machine.parts do
		installed[slotId] = part.partId
	end
	return installed
end

local function getSlotAttachments(model: Model): { [string]: Attachment }
	local slots: { [string]: Attachment } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Attachment") and CollectionService:HasTag(descendant, Config.PART_SLOT_TAG) then
			local slotId = descendant:GetAttribute(Config.ATTR_SLOT_ID)
			if typeof(slotId) == "string" then
				slots[slotId] = descendant
			end
		end
	end
	return slots
end

local function getFittingSlots(machine: Types.MachineBuild, partId: string): { string }
	local fitting: { string } = {}
	if not openModel then
		return fitting
	end
	local installed = getInstalled(machine)
	for slotId in getSlotAttachments(openModel) do
		if BuildRules.CanInstall(installed, slotId, partId) then
			table.insert(fitting, slotId)
		end
	end
	return fitting
end

local function countLooseParts(): { [string]: number }
	local counts: { [string]: number } = {}
	for _, part in snapshot.looseParts do
		counts[part.partId] = (counts[part.partId] or 0) + 1
	end
	return counts
end

local function getLoosePartIds(): { string }
	local ids: { string } = {}
	for partId in countLooseParts() do
		table.insert(ids, partId)
	end
	table.sort(ids, function(a, b)
		local orderA = table.find(KIND_ORDER, PartsCatalog[a].kind) or 99
		local orderB = table.find(KIND_ORDER, PartsCatalog[b].kind) or 99
		return if orderA == orderB then a < b else orderA < orderB
	end)
	return ids
end

-- Picks the next part that can go in, so a full kit can be built one tap at a time.
local function selectNextPart(machine: Types.MachineBuild)
	selectedPartId = nil
	if isLocked(machine) then
		return
	end
	for _, partId in getLoosePartIds() do
		if #getFittingSlots(machine, partId) > 0 then
			selectedPartId = partId
			return
		end
	end
end

local function clearGhosts()
	if ghostFolder then
		ghostFolder:Destroy()
		ghostFolder = nil
	end
end

local function showGhosts(machine: Types.MachineBuild)
	clearGhosts()
	local partId = selectedPartId
	local model = openModel
	local templates = ReplicatedStorage:FindFirstChild(Config.PART_TEMPLATES_FOLDER_NAME)
	local template = if templates and partId then templates:FindFirstChild(partId) else nil
	if not model or not partId or isLocked(machine) or not template or not template:IsA("Model") then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "BuildGhosts"
	local slots = getSlotAttachments(model)
	for _, slotId in getFittingSlots(machine, partId) do
		local ghost = template:Clone()
		ghost:SetAttribute(Config.ATTR_SLOT_ID, slotId)
		for _, descendant in ghost:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.Anchored = true
				descendant.CanCollide = false
				descendant.CanTouch = false
				descendant.CanQuery = true
				descendant.CastShadow = false
				if descendant:IsA("PartOperation") then
					descendant.UsePartColor = true -- merged models ignore Color without this
				end
				local surface = descendant:FindFirstChildOfClass("SurfaceAppearance")
				if surface then
					surface:Destroy() -- textured models ignore Color too
				end
				descendant.Color = Config.HIGHLIGHT_COMPATIBLE_COLOR
				descendant.Transparency = 0.55
			end
		end
		ghost:PivotTo(slots[slotId].WorldCFrame)
		ghost.Parent = folder
	end
	folder.Parent = Workspace
	ghostFolder = folder
end

local function showMessage(text: string, color: Color3)
	messageLabel.Text = text
	messageLabel.TextColor3 = color
end

local function showHint(machine: Types.MachineBuild)
	local pcStats = machine.pcStats
	if pcStats then
		if selectedPartId and #getFittingSlots(machine, selectedPartId) > 0 then
			showMessage(`Tap the green spot to fit the {PartsCatalog[selectedPartId].name}.`, INK)
		elseif pcStats.powerNote then
			showMessage(`{pcStats.powerNote}.`, RED)
		else
			showMessage("Buy PC parts at the hardware store to upgrade.", INK)
		end
		return
	end
	local reason = if openModel then openModel:GetAttribute(Config.ATTR_STATUS_REASON) else nil
	if machine.poweredOn then
		if openModel and openModel:GetAttribute(Config.ATTR_IS_ONLINE) == true then
			showMessage(machine.limitNote or `Online with {machine.playerSlots} player slots!`, GREEN)
		elseif machine.bootProblem then
			showMessage(machine.bootProblem, RED)
		else
			local missing = MISSING_CONNECTIONS[tostring(reason)] or "its cables"
			showMessage(`Switched on. Now connect {missing} at the back.`, RED)
		end
	elseif selectedSlotId then
		local part = machine.parts[selectedSlotId]
		showMessage(if part then PartsCatalog[part.partId].name else "", INK)
	elseif selectedPartId then
		showMessage(`Tap the green spot to fit the {PartsCatalog[selectedPartId].name}.`, INK)
	elseif machine.bootProblem and #snapshot.looseParts > 0 then
		showMessage(`{machine.bootProblem}. Pick a part from the list.`, INK)
	elseif machine.bootProblem then
		showMessage(`{machine.bootProblem}. Get parts at the hardware store.`, RED)
	else
		showMessage(machine.limitNote or "Ready! Turn it on.", GREEN)
	end
end

local function close()
	if not openMachineId then
		return
	end
	openMachineId = nil
	openModel = nil
	selectedPartId = nil
	selectedSlotId = nil
	clearGhosts()
	for _, connection in openConnections do
		connection:Disconnect()
	end
	table.clear(openConnections)
	if workLight then
		workLight:Destroy()
		workLight = nil
	end
	RunService:UnbindFromRenderStep(CAMERA_BINDING)
	for part, original in hiddenParts do
		part.LocalTransparencyModifier = original
	end
	table.clear(hiddenParts)
	gui.Enabled = false
	ProximityPromptService.Enabled = promptsWereEnabled
	local camera = Workspace.CurrentCamera
	if camera then
		if savedCameraCFrame then
			camera.CFrame = savedCameraCFrame
		end
		camera.CameraType = savedCameraType
	end
end

local function runAction(action: () -> Types.ActionResult, onSuccess: ((machine: Types.MachineBuild) -> ())?)
	if busy then
		return
	end
	busy = true
	local machineId = openMachineId
	local ok, result = pcall(action)
	busy = false
	if not machineId or openMachineId ~= machineId then
		return
	end
	if ok and result.ok then
		local latest = Remotes.Get().GetBuildState:InvokeServer() :: Types.BuildSnapshot
		if openMachineId ~= machineId then
			return
		end
		snapshot = latest
		local machine = snapshot.machines[machineId]
		if machine and onSuccess then
			onSuccess(machine)
		end
		refresh()
	else
		showMessage(if ok then result.error or "That didn't work." else "That didn't work. Try again.", RED)
	end
end

local function playSnap()
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxasset://sounds/snap.mp3"
	sound.Volume = 0.5
	sound.PlayOnRemove = true
	sound.Parent = SoundService
	sound:Destroy()
end

local function installSelected(slotId: string)
	local machineId = openMachineId
	local partId = selectedPartId
	if not machineId or not partId then
		return
	end
	for _, part in snapshot.looseParts do
		if part.partId == partId then
			runAction(function()
				return Remotes.Get().InstallPart:InvokeServer(machineId, slotId, part.ownedItemId)
			end, function(machine)
				playSnap()
				selectNextPart(machine)
			end)
			return
		end
	end
end

local function findSlotId(instance: Instance?): string?
	local current = instance
	while current and current ~= Workspace do
		if current:IsA("Model") then
			local slotId = current:GetAttribute(Config.ATTR_SLOT_ID)
			if typeof(slotId) == "string" then
				return slotId
			end
		end
		current = current.Parent
	end
	return nil
end

local function handleTap(position: Vector3)
	local camera = Workspace.CurrentCamera
	local machine = if openMachineId then snapshot.machines[openMachineId] else nil
	if not camera or not machine or not openModel or busy then
		return
	end
	local ray = camera:ScreenPointToRay(position.X, position.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include

	if ghostFolder then
		params.FilterDescendantsInstances = { ghostFolder }
		local ghostHit = Workspace:Raycast(ray.Origin, ray.Direction * 20, params)
		local slotId = if ghostHit then findSlotId(ghostHit.Instance) else nil
		if slotId then
			installSelected(slotId)
			return
		end
	end

	params.FilterDescendantsInstances = { openModel }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 20, params)
	local tappedSlot = if hit then findSlotId(hit.Instance) else nil
	selectedSlotId = if tappedSlot and machine.parts[tappedSlot] then tappedSlot else nil
	if selectedSlotId then
		selectedPartId = nil
	end
	refresh()
end

local function makeText(parent: Instance, size: number, color: Color3, bold: boolean): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = if bold then Paper.MARKER else Paper.HAND
	label.Text = ""
	label.TextColor3 = color
	label.TextSize = size
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Parent = parent
	return label
end

local function makeButton(parent: Instance, text: string, onActivated: () -> ()): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = BUTTON
	button.Font = Paper.MARKER
	button.Text = text
	button.TextColor3 = INK
	button.TextSize = 16
	button.BorderSizePixel = 0
	Paper.Border(button, Color3.fromRGB(176, 164, 130), 1)
	button.Activated:Connect(onActivated)
	button.Parent = parent
	return button
end

local function buildPartList(machine: Types.MachineBuild)
	for _, child in partList:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	local counts = countLooseParts()
	for index, partId in getLoosePartIds() do
		local button = makeButton(partList, `  {PartsCatalog[partId].name}  x{counts[partId]}`, function()
			if busy then
				return
			end
			selectedSlotId = nil
			selectedPartId = partId
			refresh()
			if not isLocked(machine) and #getFittingSlots(machine, partId) == 0 then
				local _, reason = BuildRules.CanInstall(
					getInstalled(machine),
					BuildRules.GetSlotForKind(PartsCatalog[partId].kind),
					partId
				)
				showMessage(reason or "There's no free slot for that part.", RED)
			end
		end)
		button.LayoutOrder = index
		button.Size = UDim2.new(1, -8, 0, 36)
		button.TextXAlignment = Enum.TextXAlignment.Left
		button.TextTruncate = Enum.TextTruncate.AtEnd
		button.Font = Paper.HAND
		button.TextSize = 18
		button.BackgroundColor3 = if partId == selectedPartId then SELECTED else BUTTON
	end
end

refresh = function()
	local machine = if openMachineId then snapshot.machines[openMachineId] else nil
	if not machine then
		close()
		return
	end
	if selectedPartId and not countLooseParts()[selectedPartId] then
		selectedPartId = nil
	end
	if selectedSlotId and not machine.parts[selectedSlotId] then
		selectedSlotId = nil
	end
	local pcStats = machine.pcStats
	titleLabel.Text = if pcStats then "Upgrade PC" else "Build Server"
	statsLabel.Text = if pcStats
		then `Updates up to {if pcStats.maxVersion == math.huge then "any version" else GameTypes.FormatVersion(pcStats.maxVersion)}\nBuilds {string.format("%.3g", pcStats.updateSpeed)}x as fast, +{pcStats.demand} players`
		else `{machine.playerSlots} player slots\n{machine.watts} W used of {machine.supplyWatts} W`
	powerButton.Visible = pcStats == nil
	powerButton.Text = if machine.poweredOn then "Turn off" else "Turn on"
	powerButton.BackgroundColor3 = if machine.poweredOn then RED else GREEN
	takeOutButton.Visible = selectedSlotId ~= nil and not machine.poweredOn and pcStats == nil
	buildPartList(machine)
	showGhosts(machine)
	showHint(machine)
	if isLocked(machine) and (selectedPartId or selectedSlotId) then
		showMessage("Turn the server off to change its parts.", INK)
	end
end

-- The rack a server is in, and the other servers in it. They turn invisible while building, to leave a clear view.
local function getRackAround(model: Model): { Instance }
	local plot = model.Parent
	local rackId = model:GetAttribute(Config.ATTR_RACK_ID)
	local rack = if plot and plot:IsA("Model") then Racks.Find(plot, rackId) else nil
	if not rack then
		return {}
	end
	local around: { Instance } = { rack }
	for _, other in Racks.GetContents(plot :: Model, rackId :: string) do
		if other ~= model then
			table.insert(around, other)
		end
	end
	return around
end

local function getLeanInView(model: Model): CFrame
	local case = getCase(model)
	local view = case:FindFirstChild("LeanInView", true)
	local target = case:GetBoundingBox().Position
	if not view or not view:IsA("Attachment") then
		return CFrame.lookAt(target + model:GetPivot().RightVector * 3.4, target)
	end
	-- Move closer when a wall is in the way.
	local wanted = view.WorldCFrame
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignored = getRackAround(model)
	table.insert(ignored, model)
	if localPlayer.Character then
		table.insert(ignored, localPlayer.Character)
	end
	params.FilterDescendantsInstances = ignored
	local offset = wanted.Position - target
	local blocked = Workspace:Raycast(target, offset, params)
	if blocked then
		return wanted.Rotation + (target + offset.Unit * math.max(1.4, blocked.Distance - 0.2))
	end
	return wanted
end

local function open(machineId: string, model: Model)
	local machine = snapshot.machines[machineId]
	local camera = Workspace.CurrentCamera
	if openMachineId or not machine or not camera then
		return
	end
	openMachineId = machineId
	openModel = model
	selectedSlotId = nil
	selectNextPart(machine)
	savedCameraType = camera.CameraType
	savedCameraCFrame = camera.CFrame
	promptsWereEnabled = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	gui.Enabled = true

	local view = getLeanInView(model)
	local lamp = Instance.new("Part")
	lamp.Name = "BuildWorkLight"
	lamp.Anchored = true
	lamp.CanCollide = false
	lamp.CanQuery = false
	lamp.CanTouch = false
	lamp.Transparency = 1
	lamp.Size = Vector3.one * 0.1
	lamp.CFrame = view * CFrame.new(0.8, 0.5, 0)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 244, 228)
	light.Brightness = 1.6
	light.Range = 7
	light.Parent = lamp
	lamp.Parent = Workspace
	workLight = lamp
	for _, instance in getRackAround(model) do
		for _, descendant in instance:GetDescendants() do
			if descendant:IsA("BasePart") then
				hiddenParts[descendant] = descendant.LocalTransparencyModifier
				descendant.LocalTransparencyModifier = 1
			end
		end
	end
	RunService:BindToRenderStep(CAMERA_BINDING, Enum.RenderPriority.Last.Value, function()
		local character = localPlayer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if not model:IsDescendantOf(Workspace) or not (root and root:IsA("BasePart"))
			or (root.Position - getCase(model):GetPivot().Position).Magnitude > Config.BUILD_INTERACT_DISTANCE
		then
			close()
			return
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = view
		for _, descendant in (character :: Model):GetDescendants() do
			if descendant:IsA("BasePart") then
				if hiddenParts[descendant] == nil then
					hiddenParts[descendant] = descendant.LocalTransparencyModifier
				end
				descendant.LocalTransparencyModifier = 1
			end
		end
	end)
	for _, attribute in { Config.ATTR_IS_ONLINE, Config.ATTR_STATUS_REASON } do
		table.insert(openConnections, model:GetAttributeChangedSignal(attribute):Connect(refresh))
	end
	refresh()
end

local function buildUI()
	gui = Instance.new("ScreenGui")
	gui.Name = "BuildUI"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	-- Catches every world tap while building, so cables and placement never react. Modal frees the cursor.
	local catcher = Instance.new("TextButton")
	catcher.Name = "TapCatcher"
	catcher.AutoButtonColor = false
	catcher.BackgroundTransparency = 1
	catcher.Modal = true
	catcher.Size = UDim2.fromScale(1, 1)
	catcher.Text = ""
	catcher.Activated:Connect(function(input: InputObject)
		handleTap(input.Position)
	end)
	catcher.Parent = gui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Active = true
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.Position = UDim2.new(0, 12, 0.5, 0)
	panel.Size = UDim2.new(0, 236, 1, -16)
	panel.ZIndex = 2
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(236, 460)
	limit.Parent = panel
	Paper.StylePanel(panel, Paper.CARD)
	Paper.Tape(panel, UDim2.new(0.5, 0, 0, -12), -1.5, 90)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = panel

	titleLabel = makeText(panel, 20, INK, true)
	titleLabel.Size = UDim2.new(1, -70, 0, 24)
	local doneButton = makeButton(panel, "Done", close)
	doneButton.AnchorPoint = Vector2.new(1, 0)
	doneButton.Position = UDim2.fromScale(1, 0)
	doneButton.Size = UDim2.fromOffset(62, 30)
	statsLabel = makeText(panel, 17, MUTED, false)
	statsLabel.Position = UDim2.fromOffset(0, 32)
	statsLabel.Size = UDim2.new(1, 0, 0, 34)
	messageLabel = makeText(panel, 19, INK, false)
	messageLabel.Position = UDim2.fromOffset(0, 70)
	messageLabel.Size = UDim2.new(1, 0, 0, 52)

	partList = Instance.new("ScrollingFrame")
	partList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	partList.BackgroundTransparency = 1
	partList.BorderSizePixel = 0
	partList.CanvasSize = UDim2.new()
	partList.Position = UDim2.fromOffset(0, 126)
	partList.ScrollBarImageColor3 = BORDER
	partList.ScrollBarThickness = 5
	partList.Size = UDim2.new(1, 0, 1, -212)
	partList.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = partList

	takeOutButton = makeButton(panel, "Take out", function()
		local machineId = openMachineId
		local slotId = selectedSlotId
		if machineId and slotId then
			runAction(function()
				return Remotes.Get().RemovePart:InvokeServer(machineId, slotId)
			end)
		end
	end)
	takeOutButton.AnchorPoint = Vector2.new(0, 1)
	takeOutButton.Position = UDim2.new(0, 0, 1, -44)
	takeOutButton.Size = UDim2.new(1, 0, 0, 36)

	powerButton = makeButton(panel, "Turn on", function()
		local machineId = openMachineId
		local machine = if machineId then snapshot.machines[machineId] else nil
		if machineId and machine then
			local turnOn = not machine.poweredOn
			runAction(function()
				return Remotes.Get().SetMachinePower:InvokeServer(machineId, turnOn)
			end, function(updated)
				selectedSlotId = nil
				selectNextPart(updated)
			end)
		end
	end)
	powerButton.AnchorPoint = Vector2.new(0, 1)
	powerButton.Position = UDim2.fromScale(0, 1)
	powerButton.Size = UDim2.new(1, 0, 0, 38)
	powerButton.TextColor3 = Color3.fromRGB(255, 255, 255)
end

local function refreshPrompts()
	if next(snapshot.machines) == nil then
		return
	end
	local plotModel = getOwnPlotModel()
	if not plotModel then
		return
	end
	local canBuild = localPlayer:GetAttribute("IsCarryingHardware") ~= true
		and localPlayer:GetAttribute("InLayoutEditMode") ~= true
	for _, model in plotModel:GetDescendants() do
		if not model:IsA("Model") then
			continue
		end
		local machineId = model:GetAttribute(Config.ATTR_DEVICE_ID)
		if typeof(machineId) ~= "string" or not snapshot.machines[machineId] then
			continue
		end
		local primary = getCase(model).PrimaryPart
		if not primary then
			continue
		end
		local prompt = primary:FindFirstChild(PROMPT_NAME) :: ProximityPrompt?
		if not prompt then
			local created = Instance.new("ProximityPrompt")
			created.Name = PROMPT_NAME
			local isPc = snapshot.machines[machineId].pcStats ~= nil
			created.ActionText = if isPc then "Upgrade" else "Build"
			created.ObjectText = if isPc then "PC" else "Server"
			-- Its own key, because the PC prompt covers most of the garage with E.
			created.KeyboardKeyCode = Enum.KeyCode.F
			created.GamepadKeyCode = Enum.KeyCode.ButtonY
			created.MaxActivationDistance = 8
			created.RequiresLineOfSight = false
			created.Parent = primary
			created.Triggered:Connect(function()
				open(machineId, model)
			end)
			prompt = created
		end
		(prompt :: ProximityPrompt).Enabled = canBuild
	end
end

function BuildController.Init()
	if initialized then
		return
	end
	initialized = true
	buildUI()

	local remotes = Remotes.Get()
	local receivedUpdate = false
	remotes.BuildStateUpdated.OnClientEvent:Connect(function(latest: Types.BuildSnapshot)
		receivedUpdate = true
		snapshot = latest
		if openMachineId and not busy then
			refresh()
		end
	end)
	task.spawn(function()
		local initial = remotes.GetBuildState:InvokeServer() :: Types.BuildSnapshot
		if not receivedUpdate then
			snapshot = initial
		end
	end)
	-- Load part textures early, so a newly fitted part doesn't flash white.
	task.spawn(function()
		local templates = ReplicatedStorage:WaitForChild(Config.PART_TEMPLATES_FOLDER_NAME, 30)
		if templates then
			ContentProvider:PreloadAsync(templates:GetChildren())
		end
	end)
	task.spawn(function()
		while true do
			refreshPrompts()
			task.wait(PROMPT_REFRESH_SECONDS)
		end
	end)

	localPlayer.CharacterRemoving:Connect(close)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Escape then
			close()
		end
	end)
end

return BuildController
