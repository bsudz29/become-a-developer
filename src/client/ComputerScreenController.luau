--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Covers = require(ReplicatedStorage.Shared.Covers)
local GameToggles = require(ReplicatedStorage.Shared.GameToggles)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Launches = require(ReplicatedStorage.Shared.Launches)
local PcEffects = require(ReplicatedStorage.Shared.PcEffects)
local Placements = require(ReplicatedStorage.Shared.Placements)
local Buildings = require(ReplicatedStorage.Shared.Buildings)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Themes = require(ReplicatedStorage.Shared.Themes)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)
local ObbyPreview = require(script.Parent.ObbyPreview)
local PlaytestController = require(script.Parent.PlaytestController)
local SimulatorPreview = require(script.Parent.SimulatorPreview)
local SpotPicker = require(script.Parent.SpotPicker)
local StagePictures = require(script.Parent.StagePictures)
local StudioBoard = require(script.Parent.StudioBoard)
local StudioSoftware = require(script.Parent.StudioSoftware)
local HorrorPreview = require(script.Parent.HorrorPreview)
local TycoonPreview = require(script.Parent.TycoonPreview)
local WiringController = require(script.Parent.WiringController)

local ComputerScreenController = {}

local localPlayer = Players.LocalPlayer
local initialized = false
local latestSnapshot: Types.HostingSnapshot? = nil
local actionBusy = false
local isOSOpen = false
local feedbackText = ""
local feedbackIsError = false
local feedbackToken = 0
local nextOrderId = 1
local shownPreview = ""
local refreshUI: () -> ()

-- 3D monitor refs
local mountedComputer: Model? = nil
local surfaceGui: SurfaceGui? = nil
local computerPrompt: ProximityPrompt? = nil
local worldTitleLabel: TextLabel? = nil
local worldCountLabel: TextLabel? = nil
local worldCaptionLabel: TextLabel? = nil
local worldHintLabel: TextLabel? = nil

-- Moving photo on the board
local photoRefs: StudioBoard.Photo? = nil
local boardPhoto: StudioBoard.Photo? = nil
local softwarePhoto: StudioBoard.Photo? = nil
local isOffice = false
local previewAnimConn: RBXScriptConnection? = nil
local previewWorld: WorldModel? = nil
local previewCamera: Camera? = nil
local stepPreview: ((number, Camera, number) -> (string?, string?))? = nil
local getPreviewStep = PcEffects.MakeStepper(0) -- moves the preview at the CPU's speed

-- The moving picture for each game type. Each builds its world at the GPU's tier and returns a function that
-- moves it, given how many players to show.
local PREVIEWS: { [string]: (WorldModel, GameTypes.Picks, Placements.Layout, Themes.Theme, number) -> ((number, Camera, number) -> (string?, string?)) } = {
	obby = ObbyPreview,
	simulator = SimulatorPreview,
	tycoon = TycoonPreview,
	horror = HorrorPreview,
}

local SUCCESS_TEXT: { [string]: string } = {
	Publish = "It's live!",
	Switch = "Here it is!",
	Update = "On it!",
	Extra = "Game changed!",
	Skin = "New look!",
	Sprint = "Nice work, that's faster!",
	Hold = "Got it!",
	Cover = "Cover saved!",
	Launch = "Counting down!",
	Hire = "Welcome to the team!",
}

local SIDE_FACES: { Enum.NormalId } = {
	Enum.NormalId.Front,
	Enum.NormalId.Back,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
}

local function stopPreviewAnimation()
	if previewAnimConn then
		previewAnimConn:Disconnect()
		previewAnimConn = nil
	end
end

local function startPreviewAnimation()
	stopPreviewAnimation()
	previewAnimConn = RunService.RenderStepped:Connect(function(dt: number)
		if not isOSOpen or not stepPreview or not previewCamera then
			return
		end
		local snapshot = latestSnapshot
		local step = getPreviewStep(dt)
		if step == 0 or not snapshot then
			return
		end
		local crowd = PcEffects.GetCrowd(snapshot.pcTiers.ram, snapshot.activePlayers)
		local badge, banner = stepPreview(step, previewCamera, crowd)
		if photoRefs then
			photoRefs.stageLabel.Visible = badge ~= nil
			photoRefs.stageLabel.Text = badge or ""
			photoRefs.clearLabel.Visible = banner ~= nil
			photoRefs.clearLabel.Text = banner or ""
		end
	end)
end

local function getHostingHealth(snapshot: Types.HostingSnapshot): (string, string, Color3)
	if not snapshot.hasPoweredComputer then
		return "Computer has no power", "Connect the PC to a power source.", Paper.RED
	end

	local plot = WiringController.GetSnapshot()
	local offlineServers = 0
	local needsPower = false
	local needsNetwork = false
	if plot then
		for _, device in plot.devices do
			if device.deviceType == "Server" and not device.isOnline then
				offlineServers += 1
				needsPower = needsPower or not device.hasPower
				needsNetwork = needsNetwork or not device.hasNetwork
			end
		end
	end

	if offlineServers > 0 then
		local title = if offlineServers == 1 then "1 server offline" else `{offlineServers} servers offline`
		local detail = if needsPower and needsNetwork then "Check power and Ethernet connections on offline servers."
			elseif needsPower then "Check the power connections on offline servers."
			else "Check the Ethernet path from offline servers to your PC."
		return title, detail, Paper.RED
	end
	if snapshot.onlineServers == 0 then
		return "No servers online", "A server needs power and an Ethernet path to your PC.", Paper.RED
	end
	if snapshot.studioQueued > 0 and snapshot.studioPlayers >= snapshot.totalCapacity then
		return "Servers are full", "Add another one to let the line in.", Paper.RED
	end
	if not snapshot.hasPublishedGame then
		return "Ready to publish", "Name your game and publish it.", Paper.MUTED
	end
	if snapshot.hypeSecondsLeft then
		return `Launch Hype {Paper.Clock(snapshot.hypeSecondsLeft)}`, "More players want to join.", Paper.GREEN
	elseif snapshot.gameType == "obby" then
		return "All good", "Finish your own obby for Launch Hype.", Paper.GREEN
	end
	return "All good", "Your game is online.", Paper.GREEN
end

refreshUI = function()
	local snapshot = latestSnapshot

	-- 3D physical monitor (simple readable readout)
	if worldTitleLabel and worldCountLabel and worldCaptionLabel and worldHintLabel then
		if not snapshot or not snapshot.hasPublishedGame then
			worldTitleLabel.Text = "Studio PC"
			worldCountLabel.Text = if snapshot and snapshot.hasPoweredComputer then "Ready" else "No Power"
			worldCountLabel.TextColor3 = if snapshot and snapshot.hasPoweredComputer
				then Paper.GREEN
				else Paper.RED
			worldCaptionLabel.Text = "Game not published"
			worldHintLabel.Text = "Press E to open"
		else
			worldTitleLabel.Text = `{snapshot.gameTitle} ({GameTypes.FormatVersion(snapshot.version)})`
			worldCountLabel.Text = tostring(snapshot.activePlayers)
			worldCountLabel.TextColor3 = if snapshot.activePlayers > 0
				then Paper.GREEN
				else Paper.INK
			worldCaptionLabel.Text = if snapshot.activePlayers == 1 then "player online" else "players online"
			worldHintLabel.Text = "Press E to open"
		end
	end

	if not isOSOpen then
		stopPreviewAnimation()
		return
	end
	local healthTitle, healthDetail, healthColor = "", "", Paper.INK
	if snapshot then
		healthTitle, healthDetail, healthColor = getHostingHealth(snapshot)
	end
	local render = if isOffice then StudioSoftware.Render else StudioBoard.Render
	render({
		snapshot = snapshot,
		busy = actionBusy,
		message = feedbackText,
		messageIsError = feedbackIsError,
		healthTitle = healthTitle,
		healthDetail = healthDetail,
		healthColor = healthColor,
	})

	if not snapshot or not snapshot.hasPublishedGame then
		shownPreview = ""
		stopPreviewAnimation()
		return
	end
	local tiers = snapshot.pcTiers
	local everything = GameToggles.AddTo(snapshot.picks, snapshot.toggles)
	local preview = `{snapshot.gameType}/{snapshot.theme}/{tiers.gpu}/{tiers.cpu}/{Placements.GetKey(everything, snapshot.layout)}`
	if preview ~= shownPreview and previewWorld then
		shownPreview = preview
		previewWorld:ClearAllChildren()
		local theme = Themes.Get(snapshot.theme)
		StagePictures.SetTheme(previewWorld.Parent :: ViewportFrame, theme, snapshot.gameType)
		stepPreview = PREVIEWS[snapshot.gameType](previewWorld, everything, snapshot.layout, theme, tiers.gpu)
		getPreviewStep = PcEffects.MakeStepper(tiers.cpu)
	end
	if not previewAnimConn then
		startPreviewAnimation()
	end
end

local function setFeedback(text: string, isError: boolean)
	feedbackToken += 1
	local token = feedbackToken
	feedbackText = text
	feedbackIsError = isError
	refreshUI()
	if text ~= "" then
		task.delay(3.2, function()
			if feedbackToken == token then
				setFeedback("", false)
			end
		end)
	end
end

local function invokeAction(label: string, invokeFn: () -> Types.ActionResult): boolean
	if actionBusy then
		return false
	end
	actionBusy = true
	refreshUI()

	local ok, result = pcall(invokeFn)
	actionBusy = false

	if not ok then
		setFeedback(`{label} failed. Try again.`, true)
	elseif result.ok then
		setFeedback(SUCCESS_TEXT[label], false)
	else
		setFeedback(result.error or `{label} failed.`, true)
	end
	refreshUI()
	return ok and result.ok
end

local function setOSOpen(open: boolean)
	if isOSOpen == open or (open and SpotPicker.IsOpen()) then
		return
	end
	isOSOpen = open
	StudioBoard.SetOpen(open and not isOffice)
	StudioSoftware.SetOpen(open and isOffice)
	if computerPrompt then
		computerPrompt.Enabled = not open
	end
	refreshUI()
end

-- The shack's corkboard gives way to real software once the player owns the office.
local function useRightScreen()
	SpotPicker.Cancel()
	isOffice = Buildings.GetLevel(localPlayer) >= Buildings.GARAGE
	if isOSOpen then
		setOSOpen(false)
	end
	stopPreviewAnimation()
	local photo = if isOffice then softwarePhoto else boardPhoto
	photoRefs = photo
	previewWorld = if photo then photo.world else nil
	previewCamera = if photo then photo.camera else nil
	stepPreview = nil
	shownPreview = ""
end

-- Actions are for the game on screen when the player pressed the button.
local function getGameId(): number
	return if latestSnapshot then latestSnapshot.gameId else 0
end

local function buildScreens()
	local handlers: StudioBoard.Handlers = {
		close = function()
			setOSOpen(false)
		end,
		publish = function(title: string, gameType: string, replaceId: number?, theme: string): boolean
			return invokeAction("Publish", function()
				return Remotes.Get().PublishGame:InvokeServer(title, gameType, replaceId, theme) :: Types.ActionResult
			end)
		end,
		selectGame = function(gameId: number): boolean
			return invokeAction("Switch", function()
				return Remotes.Get().SelectGame:InvokeServer(gameId) :: Types.ActionResult
			end)
		end,
		setTheme = function(theme: string)
			invokeAction("Skin", function()
				return Remotes.Get().SetTheme:InvokeServer(getGameId(), theme) :: Types.ActionResult
			end)
		end,
		finishSprint = function(sprintId: number, answer: { string }): boolean
			return invokeAction("Sprint", function()
				return Remotes.Get().FinishSprint:InvokeServer(getGameId(), sprintId, answer) :: Types.ActionResult
			end)
		end,
		setToggle = function(id: string, isOn: boolean)
			invokeAction("Extra", function()
				return Remotes.Get().SetToggle:InvokeServer(getGameId(), id, isOn) :: Types.ActionResult
			end)
		end,
		saveCover = function(framing: Covers.Framing, badge: string?): boolean
			return invokeAction("Cover", function()
				return Remotes.Get().SaveCover:InvokeServer(getGameId(), framing, badge) :: Types.ActionResult
			end)
		end,
		setHolding = function(isHolding: boolean)
			invokeAction("Hold", function()
				return Remotes.Get().SetHolding:InvokeServer(getGameId(), isHolding) :: Types.ActionResult
			end)
		end,
		startLaunch = function(kind: Launches.Kind)
			invokeAction("Launch", function()
				return Remotes.Get().StartLaunch:InvokeServer(getGameId(), kind) :: Types.ActionResult
			end)
		end,
		hire = function(roleId: string)
			invokeAction("Hire", function()
				return Remotes.Get().HireDev:InvokeServer(roleId) :: Types.ActionResult
			end)
		end,
		order = function(cart: { [string]: number }): Types.ActionResult
			local ok, result = pcall(function(): Types.ActionResult
				return Remotes.Get().OrderHardware:InvokeServer(nextOrderId, cart)
			end)
			if not ok then
				-- The order may have gone through, so trying again uses the same number.
				return { ok = false, error = "No answer from the store. Try again." }
			end
			if result.ok then
				nextOrderId += 1
			end
			return result
		end,
		play = function()
			local snapshot = latestSnapshot
			if not snapshot or not snapshot.hasPublishedGame or not snapshot.hasPoweredComputer then
				return
			end
			local started, problem = PlaytestController.Start({
				id = snapshot.gameId,
				title = snapshot.gameTitle,
				gameType = snapshot.gameType,
				theme = snapshot.theme,
				picks = snapshot.picks,
				layout = snapshot.layout,
				toggles = snapshot.toggles,
				move = snapshot.move,
				cover = snapshot.cover,
			}, snapshot.pcTiers, nil, function()
				setOSOpen(false)
			end)
			if not started and problem then
				setFeedback(problem, true)
			end
		end,
		pick = function(featureId: string)
			local gameId = getGameId()
			local function release(spotId: string?)
				invokeAction("Update", function()
					return Remotes.Get().ReleaseUpdate:InvokeServer(gameId, featureId, spotId) :: Types.ActionResult
				end)
			end
			local snapshot, origin = latestSnapshot, PlaytestController.GetOrigin()
			if not snapshot or actionBusy then
				return
			elseif not origin or #Placements.GetFree(snapshot.builtPicks, snapshot.builtLayout, featureId) == 0 then
				release(nil)
				return
			end
			-- Shows held updates too, because this one gets built on top of them.
			snapshot = table.clone(snapshot)
			snapshot.picks, snapshot.layout = snapshot.builtPicks, snapshot.builtLayout
			local isPicking = SpotPicker.Open(snapshot, featureId, origin, function(spotId: string?, goBack: boolean)
				if goBack then
					setOSOpen(true)
				end
				if spotId then
					release(spotId)
				end
			end)
			if isPicking then
				setOSOpen(false)
			end
		end,
	}
	boardPhoto = StudioBoard.Build(handlers)
	softwarePhoto = StudioSoftware.Build(handlers)
	useRightScreen()
	localPlayer:GetAttributeChangedSignal(Config.ATTR_BUILDING_LEVEL):Connect(useRightScreen)
end

local function buildWorldMonitorContent(gui: SurfaceGui)
	local root = Instance.new("TextButton")
	root.Name = "MonitorClickSurface"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Paper.CARD
	root.BorderSizePixel = 0
	root.Text = ""
	root.AutoButtonColor = false
	root.Parent = gui
	root.Activated:Connect(function()
		setOSOpen(true)
	end)

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 26)
	pad.PaddingBottom = UDim.new(0, 22)
	pad.PaddingLeft = UDim.new(0, 24)
	pad.PaddingRight = UDim.new(0, 24)
	pad.Parent = root

	local tLbl = Instance.new("TextLabel")
	tLbl.BackgroundTransparency = 1
	tLbl.Size = UDim2.new(1, 0, 0, 50)
	tLbl.Font = Paper.MARKER
	tLbl.Text = "Studio PC"
	tLbl.TextColor3 = Paper.INK
	tLbl.TextScaled = true
	tLbl.Parent = root
	worldTitleLabel = tLbl

	local cLbl = Instance.new("TextLabel")
	cLbl.BackgroundTransparency = 1
	cLbl.Position = UDim2.fromOffset(0, 74)
	cLbl.Size = UDim2.new(1, 0, 0, 142)
	cLbl.Font = Paper.MARKER
	cLbl.Text = "0"
	cLbl.TextColor3 = Paper.GREEN
	cLbl.TextScaled = true
	cLbl.Parent = root
	worldCountLabel = cLbl

	local capLbl = Instance.new("TextLabel")
	capLbl.BackgroundTransparency = 1
	capLbl.Position = UDim2.fromOffset(0, 220)
	capLbl.Size = UDim2.new(1, 0, 0, 32)
	capLbl.Font = Paper.HAND
	capLbl.Text = "players online"
	capLbl.TextColor3 = Paper.MUTED
	capLbl.TextScaled = true
	capLbl.Parent = root
	worldCaptionLabel = capLbl

	local hint = Instance.new("TextLabel")
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.fromScale(0.5, 1)
	hint.Size = UDim2.new(0.68, 0, 0, 40)
	hint.BackgroundColor3 = Paper.STICKY
	hint.Font = Paper.MARKER
	hint.Text = "Press E to open"
	hint.TextColor3 = Paper.INK
	hint.TextScaled = true
	hint.Parent = root
	worldHintLabel = hint
end

local function findScreenPart(computer: Model): BasePart?
	local screen = computer:FindFirstChild("Screen", true)
	if screen and screen:IsA("BasePart") then
		return screen
	end
	local largestFallback: BasePart? = nil
	local largestArea = 0

	for _, descendant in computer:GetDescendants() do
		if not descendant:IsA("BasePart") then
			continue
		end
		local lower = string.lower(descendant.Name)
		if lower == "screen" then
			return descendant
		end
		if string.find(lower, "screen", 1, true) or string.find(lower, "display", 1, true) then
			return descendant
		end
		if
			not string.find(lower, "potato", 1, true)
			and not string.find(lower, "cord", 1, true)
			and not string.find(lower, "cable", 1, true)
			and not string.find(lower, "keyboard", 1, true)
			and not string.find(lower, "bezel", 1, true)
		then
			local s = descendant.Size
			local area = math.max(s.X * s.Y, s.Y * s.Z, s.X * s.Z)
			if area > largestArea then
				largestArea = area
				largestFallback = descendant
			end
		end
	end

	return largestFallback
end

local function pickMonitorFace(screenPart: BasePart, plotModel: Model): Enum.NormalId
	local entrance = plotModel:FindFirstChild(Config.ENTRANCE_SPAWN_NAME, true)
	local lookTarget = if entrance and entrance:IsA("BasePart")
		then entrance.Position
		else plotModel:GetPivot().Position + plotModel:GetPivot().LookVector * 10

	local toViewer = lookTarget - screenPart.Position
	if toViewer.Magnitude < 0.01 then
		return Enum.NormalId.Front
	end
	toViewer = toViewer.Unit

	local bestFace = Enum.NormalId.Front
	local bestDot = -math.huge
	for _, face in SIDE_FACES do
		local worldNormal = screenPart.CFrame:VectorToWorldSpace(Vector3.FromNormalId(face))
		local dot = worldNormal:Dot(toViewer)
		if dot > bestDot then
			bestDot = dot
			bestFace = face
		end
	end
	return bestFace
end

local function unmountComputerScreen()
	if isOSOpen then
		setOSOpen(false)
	end
	if surfaceGui then
		surfaceGui:Destroy()
		surfaceGui = nil
	end
	if computerPrompt then
		computerPrompt:Destroy()
		computerPrompt = nil
	end
	worldTitleLabel = nil
	worldCountLabel = nil
	worldCaptionLabel = nil
	worldHintLabel = nil
	mountedComputer = nil
end

local function tryMountComputerScreen()
	local activePlots = Workspace:FindFirstChild(Config.ACTIVE_PLOTS_FOLDER_NAME)
	if not activePlots then
		return
	end

	local ownPlot: Model? = nil
	for _, child in activePlots:GetChildren() do
		if child:IsA("Model") and child:GetAttribute(Config.ATTR_OWNER_USER_ID) == localPlayer.UserId then
			ownPlot = child
			break
		end
	end
	if not ownPlot then
		unmountComputerScreen()
		return
	end

	local computer: Model? = nil
	for _, descendant in ownPlot:GetDescendants() do
		if descendant:IsA("Model") then
			if descendant:GetAttribute(Config.ATTR_DEVICE_TYPE) == "Computer" or descendant.Name == "Computer" then
				computer = descendant
				break
			end
		end
	end
	if not computer then
		return
	end
	local screenPart = findScreenPart(computer)
	if not screenPart then
		return
	end
	if mountedComputer == computer and surfaceGui and surfaceGui.Parent and surfaceGui.Adornee == screenPart then
		return
	end

	unmountComputerScreen()

	local gui = Instance.new("SurfaceGui")
	gui.Name = "ComputerMonitorGui"
	gui.Adornee = screenPart
	gui.Face = pickMonitorFace(screenPart, ownPlot)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(600, 380)
	gui.LightInfluence = 0
	gui.Brightness = 1.05
	gui.AlwaysOnTop = false
	gui.Active = true
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	buildWorldMonitorContent(gui)
	surfaceGui = gui
	mountedComputer = computer

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "UseComputerPrompt"
	prompt.ActionText = "Open PC"
	prompt.ObjectText = "Computer"
	prompt.MaxActivationDistance = Config.COMPUTER_INTERACT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Enabled = not isOSOpen
	prompt.Parent = screenPart
	prompt.Triggered:Connect(function()
		setOSOpen(true)
	end)
	computerPrompt = prompt

	refreshUI()
end

function ComputerScreenController.Init()
	if initialized then
		return
	end
	initialized = true

	buildScreens()

	local remotes = Remotes.Get()
	remotes.HostingStateUpdated.OnClientEvent:Connect(function(snapshot: Types.HostingSnapshot)
		latestSnapshot = snapshot
		StudioSoftware.Observe(snapshot)
		refreshUI()
	end)
	remotes.PlotStateUpdated.OnClientEvent:Connect(function()
		tryMountComputerScreen()
		task.defer(refreshUI)
	end)

	task.spawn(function()
		local initial = remotes.GetHostingState:InvokeServer()
		if initial and not latestSnapshot then
			latestSnapshot = initial :: Types.HostingSnapshot
			refreshUI()
		end
	end)

	task.spawn(function()
		local activePlots = Workspace:WaitForChild(Config.ACTIVE_PLOTS_FOLDER_NAME, 30)
		if activePlots then
			tryMountComputerScreen()
			activePlots.DescendantAdded:Connect(function()
				task.defer(tryMountComputerScreen)
			end)
			activePlots.ChildRemoved:Connect(function()
				task.defer(tryMountComputerScreen)
			end)
		end
	end)

	-- Keeps the hot skin's countdown moving, even before there is a game to send updates.
	task.spawn(function()
		while true do
			task.wait(1)
			if isOSOpen then
				refreshUI()
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject)
		if isOSOpen and input.KeyCode == Enum.KeyCode.Escape then
			setOSOpen(false)
		end
	end)
end

return ComputerScreenController
