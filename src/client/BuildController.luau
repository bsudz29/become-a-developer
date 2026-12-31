--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local PartsCatalog = require(ReplicatedStorage.Shared.PartsCatalog)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local SeatingSteps = require(script.Parent.SeatingSteps)

local BuildController = {}

local INK = Color3.fromRGB(34, 36, 40)
local MUTED = Color3.fromRGB(98, 100, 104)
local GREEN = Color3.fromRGB(56, 134, 78)
local RED = Color3.fromRGB(172, 66, 62)
local BORDER = Color3.fromRGB(78, 80, 82)
local BUTTON = Color3.fromRGB(214, 211, 203)
local SELECTED = Color3.fromRGB(196, 224, 203)

local MISSING_CONNECTIONS: { [string]: string } = {
	["No Power & No Network"] = "power and network",
	["No Power"] = "power",
	["No Network"] = "a network cable",
}

local PROMPT_NAME = "BuildPrompt"
local CAMERA_BINDING = "BuildLeanIn"
local PROMPT_REFRESH_SECONDS = 0.5
-- Parts are offered in the order a server goes together.
local KIND_ORDER = { "Motherboard", "Cpu", "Cooler", "Ram", "Storage", "PowerSupply" }

local localPlayer = Players.LocalPlayer
local initialized = false
local busy = false

-- The part being seated by hand. Only the finished result is sent to the server.
type Seating = {
	slotId: string,
	partId: string,
	plan: SeatingSteps.Plan,
	stepIndex: number,
	turns: number,
	lift: number,
	tilt: number,
	slotCFrame: CFrame,
	part: Model,
	folder: Folder,
	markers: { [BasePart]: boolean },
	lever: BasePart?,
	bumpUntil: number,
}
local seating: Seating? = nil
local snapshot: Types.BuildSnapshot = { machines = {}, looseParts = {} }

local openMachineId: string? = nil
local openModel: Model? = nil
local openConnections: { RBXScriptConnection } = {}
local selectedPartId: string? = nil
local selectedSlotId: string? = nil -- an installed part the player tapped
local ghostFolder: Folder? = nil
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
local turnButton: TextButton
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
	if machine.poweredOn then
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
	if not model or not partId or machine.poweredOn or not template or not template:IsA("Model") then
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

local function playSound(soundId: string)
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = 0.5
	sound.PlayOnRemove = true
	sound.Parent = SoundService
	sound:Destroy()
end

local function makeDecoration(parent: Instance, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.Color = color
	part.CFrame = cframe
	part.Parent = parent
	return part
end

local function cancelSeating()
	if seating then
		seating.folder:Destroy()
		seating = nil
	end
	turnButton.Visible = false
end

local function showStep(state: Seating)
	for marker in state.markers do
		marker:Destroy()
	end
	table.clear(state.markers)
	local step = state.plan.steps[state.stepIndex]
	for _, offset in step.markers do
		local marker = makeDecoration(state.folder, Vector3.one * 0.13, state.slotCFrame * CFrame.new(offset), Config.HIGHLIGHT_COMPATIBLE_COLOR)
		marker.Shape = Enum.PartType.Ball
		marker.Material = Enum.Material.Neon
		-- Drawn on top, because the part being fitted often sits in front of the spot to tap.
		local highlight = Instance.new("Highlight")
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.FillColor = Config.HIGHLIGHT_COMPATIBLE_COLOR
		highlight.FillTransparency = 0.1
		highlight.OutlineColor = Color3.new(1, 1, 1)
		highlight.Adornee = marker
		highlight.Parent = marker
		state.markers[marker] = true
	end
	turnButton.Visible = step.needsMatch == true and state.plan.turnStep ~= nil
	showMessage(step.hint, INK)
end

local function startSeating(slotId: string)
	local partId = selectedPartId
	local model = openModel
	local templates = ReplicatedStorage:FindFirstChild(Config.PART_TEMPLATES_FOLDER_NAME)
	local template = if templates and partId then templates:FindFirstChild(partId) else nil
	local attachment = if model then getSlotAttachments(model)[slotId] else nil
	if not partId or not attachment or not template or not template:IsA("Model") then
		return
	end
	clearGhosts()
	cancelSeating()

	local plan = SeatingSteps[PartsCatalog[partId].kind]
	local folder = Instance.new("Folder")
	folder.Name = "BuildSeating"
	local part = template:Clone()
	for _, descendant in part:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		end
	end
	part.Parent = folder
	folder.Parent = Workspace

	-- Always start turned the wrong way, so matching the marks is a real step.
	local turnStep = plan.turnStep
	local turns = if turnStep == 1 then math.random(1, 3) elseif turnStep then turnStep else 0
	local state: Seating = {
		slotId = slotId,
		partId = partId,
		plan = plan,
		stepIndex = 1,
		turns = turns,
		lift = plan.startLift,
		tilt = plan.startTilt or 0,
		slotCFrame = attachment.WorldCFrame,
		part = part,
		folder = folder,
		markers = {},
		lever = nil,
		bumpUntil = 0,
	}
	part:PivotTo(state.slotCFrame * CFrame.new(state.lift + 0.4, 0, 0) * CFrame.Angles(math.rad(turns * 90), 0, 0))
	if PartsCatalog[partId].kind == "Cpu" then
		state.lever = makeDecoration(folder, Vector3.new(0.4, 0.04, 0.04), state.slotCFrame * CFrame.new(0.22, 0.26, 0.28), Color3.fromRGB(185, 185, 176))
	end
	seating = state
	showStep(state)
end

-- Runs every frame while building: eases the part toward where the current step wants it.
local function animateSeating(deltaTime: number)
	local state = seating
	if not state then
		return
	end
	local shake = if os.clock() < state.bumpUntil then math.sin(os.clock() * 60) * 0.04 else 0
	local goal = state.slotCFrame
		* CFrame.new(state.lift, if state.stepIndex == 1 then -(state.plan.startAside or 0) else 0, shake)
		* CFrame.Angles(math.rad(state.turns * 90), 0, math.rad(-state.tilt))
	state.part:PivotTo(state.part:GetPivot():Lerp(goal, 1 - math.exp(-16 * deltaTime)))
end

local function turnPart()
	local state = seating
	if not state or busy or not state.plan.turnStep or not state.plan.steps[state.stepIndex].needsMatch then
		return
	end
	state.turns = (state.turns + state.plan.turnStep) % 4
	playSound("rbxasset://sounds/clickfast.wav")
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
	cancelSeating()
	for _, connection in openConnections do
		connection:Disconnect()
	end
	table.clear(openConnections)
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
		cancelSeating()
		refresh()
		showMessage(if ok then result.error or "That didn't work." else "That didn't work. Try again.", RED)
	end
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
				cancelSeating()
				selectNextPart(machine)
			end)
			return
		end
	end
end

local function tapSeatingMarker(state: Seating, position: Vector3)
	local camera = Workspace.CurrentCamera
	local nearest: BasePart? = nil
	local nearestDistance = 44 -- pixels, sized for a thumb
	for marker in state.markers do
		local point = camera:WorldToScreenPoint(marker.Position)
		local distance = (Vector2.new(point.X, point.Y) - Vector2.new(position.X, position.Y)).Magnitude
		if distance < nearestDistance then
			nearest = marker
			nearestDistance = distance
		end
	end
	if not nearest then
		return
	end

	local step = state.plan.steps[state.stepIndex]
	if step.needsMatch and state.turns % 4 ~= 0 then
		state.bumpUntil = os.clock() + 0.25
		showMessage("The gold marks don't match yet. Turn the part.", RED)
		return
	end
	playSound(step.sound)
	if step.effect == "Screws" then
		makeDecoration(state.folder, Vector3.new(0.04, 0.09, 0.09), CFrame.new(nearest.Position) * state.slotCFrame.Rotation, Color3.fromRGB(202, 204, 208))
	elseif step.effect == "Paste" then
		local paste = makeDecoration(state.folder, Vector3.new(0.03, 0.12, 0.12), state.slotCFrame * CFrame.new(0.06, 0, 0), Color3.fromRGB(205, 208, 212))
		paste.Shape = Enum.PartType.Ball
	elseif step.effect == "Lever" and state.lever then
		state.lever.CFrame = state.slotCFrame * CFrame.new(0.05, 0, 0.26) * CFrame.Angles(0, 0, math.rad(90))
	end
	state.markers[nearest] = nil
	nearest:Destroy()
	if next(state.markers) then
		return
	end

	state.lift = step.lift
	state.tilt = step.tilt or 0
	if state.stepIndex < #state.plan.steps then
		state.stepIndex += 1
		showStep(state)
	else
		turnButton.Visible = false
		installSelected(state.slotId)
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
	if seating then
		tapSeatingMarker(seating, position)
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
			startSeating(slotId)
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
	label.Font = if bold then Enum.Font.SourceSansBold else Enum.Font.SourceSans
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
	button.Font = Enum.Font.SourceSansBold
	button.Text = text
	button.TextColor3 = INK
	button.TextSize = 16
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = button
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
			cancelSeating()
			selectedSlotId = nil
			selectedPartId = partId
			refresh()
			if not machine.poweredOn and #getFittingSlots(machine, partId) == 0 then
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
	titleLabel.Text = "Build Server"
	statsLabel.Text = `{machine.playerSlots} player slots\n{machine.watts} W used of {machine.supplyWatts} W`
	powerButton.Text = if machine.poweredOn then "Turn off" else "Turn on"
	powerButton.BackgroundColor3 = if machine.poweredOn then RED else GREEN
	takeOutButton.Visible = selectedSlotId ~= nil and not machine.poweredOn
	buildPartList(machine)
	if seating then
		if not machine.poweredOn and selectedPartId == seating.partId and not machine.parts[seating.slotId] then
			return -- Keep the hand-fitting steps and their hint on screen.
		end
		cancelSeating()
	end
	showGhosts(machine)
	showHint(machine)
	if machine.poweredOn and (selectedPartId or selectedSlotId) then
		showMessage("Turn the server off to change its parts.", INK)
	end
end

local function getLeanInView(model: Model): CFrame
	local view = model:FindFirstChild("LeanInView", true)
	local target = model:GetBoundingBox().Position
	if not view or not view:IsA("Attachment") then
		return CFrame.lookAt(target + model:GetPivot().RightVector * 3.4, target)
	end
	-- Move closer when a wall is in the way.
	local wanted = view.WorldCFrame
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignored: { Instance } = { model }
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
	RunService:BindToRenderStep(CAMERA_BINDING, Enum.RenderPriority.Last.Value, function(deltaTime: number)
		local character = localPlayer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if not model:IsDescendantOf(Workspace) or not (root and root:IsA("BasePart"))
			or (root.Position - model:GetPivot().Position).Magnitude > Config.BUILD_INTERACT_DISTANCE
		then
			close()
			return
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = view
		animateSeating(deltaTime)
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
	panel.BackgroundColor3 = Color3.fromRGB(234, 232, 226)
	panel.Position = UDim2.new(0, 12, 0.5, 0)
	panel.Size = UDim2.new(0, 236, 1, -16)
	panel.ZIndex = 2
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(236, 460)
	limit.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = BORDER
	stroke.Thickness = 2
	stroke.Parent = panel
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
	statsLabel = makeText(panel, 15, MUTED, false)
	statsLabel.Position = UDim2.fromOffset(0, 32)
	statsLabel.Size = UDim2.new(1, 0, 0, 34)
	messageLabel = makeText(panel, 16, INK, true)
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

	turnButton = makeButton(panel, "Turn part (R)", turnPart)
	turnButton.AnchorPoint = Vector2.new(0, 1)
	turnButton.BackgroundColor3 = SELECTED
	turnButton.Position = UDim2.new(0, 0, 1, -44)
	turnButton.Size = UDim2.new(1, 0, 0, 36)
	turnButton.Visible = false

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
		local primary = model.PrimaryPart
		if not primary then
			continue
		end
		local prompt = primary:FindFirstChild(PROMPT_NAME) :: ProximityPrompt?
		if not prompt then
			local created = Instance.new("ProximityPrompt")
			created.Name = PROMPT_NAME
			created.ActionText = "Build"
			created.ObjectText = "Server"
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
		elseif input.KeyCode == Enum.KeyCode.R then
			turnPart()
		end
	end)
end

return BuildController
