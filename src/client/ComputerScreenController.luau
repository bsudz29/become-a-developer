--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

type ScreenRefs = {
	unpublishedPage: Frame,
	publishedPage: Frame,
	unpubStatus: TextLabel,
	publishBtn: TextButton,
	titleLabel: TextLabel,
	activeCountLabel: TextLabel,
	playersCaption: TextLabel,
	queueNoteLabel: TextLabel,
	updateBtn: TextButton,
	upgradeBtn: TextButton,
	feedbackLabel: TextLabel,
}

local ComputerScreenController = {}

local localPlayer = Players.LocalPlayer
local initialized = false
local latestSnapshot: Types.HostingSnapshot? = nil
local actionBusy = false
local feedbackText = ""
local feedbackIsError = false
local feedbackToken = 0

local mountedComputer: Model? = nil
local surfaceGui: SurfaceGui? = nil
local computerPrompt: ProximityPrompt? = nil
local zoomModal: Frame? = nil
local allScreenRefs: { ScreenRefs } = {}

local SIDE_FACES: { Enum.NormalId } = {
	Enum.NormalId.Front,
	Enum.NormalId.Back,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
}

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function formatVersion(version: number): string
	local minor = math.max(0, version - 1)
	return `v1.{minor}`
end

local function setFeedback(text: string, isError: boolean)
	feedbackToken += 1
	local token = feedbackToken
	feedbackText = text
	feedbackIsError = isError

	for _, refs in allScreenRefs do
		refs.feedbackLabel.Text = text
		refs.feedbackLabel.TextColor3 = if isError
			then Color3.fromRGB(255, 130, 115)
			else Color3.fromRGB(115, 245, 155)
		refs.feedbackLabel.Visible = text ~= ""
	end

	if text ~= "" then
		task.delay(3, function()
			if feedbackToken == token then
				setFeedback("", false)
			end
		end)
	end
end

local function applySnapshotToRefs(refs: ScreenRefs, snapshot: Types.HostingSnapshot?)
	if not snapshot then
		refs.unpublishedPage.Visible = true
		refs.publishedPage.Visible = false
		refs.unpubStatus.Text = "Booting DEV OS..."
		refs.publishBtn.Active = false
		refs.publishBtn.BackgroundColor3 = Color3.fromRGB(78, 86, 104)
		return
	end

	if not snapshot.hasPublishedGame then
		refs.unpublishedPage.Visible = true
		refs.publishedPage.Visible = false

		if snapshot.hasPoweredComputer then
			refs.unpubStatus.Text = "Ready to publish your first game!"
			refs.unpubStatus.TextColor3 = Color3.fromRGB(130, 240, 160)
			refs.publishBtn.Text = if actionBusy then "Publishing..." else "Publish Game"
			refs.publishBtn.BackgroundColor3 = Color3.fromRGB(58, 178, 106)
			refs.publishBtn.Active = not actionBusy
		else
			refs.unpubStatus.Text = "Connect power to your PC"
			refs.unpubStatus.TextColor3 = Color3.fromRGB(255, 165, 110)
			refs.publishBtn.Text = "No Power"
			refs.publishBtn.BackgroundColor3 = Color3.fromRGB(92, 92, 106)
			refs.publishBtn.Active = false
		end
		return
	end

	refs.unpublishedPage.Visible = false
	refs.publishedPage.Visible = true

	refs.titleLabel.Text = `{snapshot.gameTitle}  ({formatVersion(snapshot.version)})`
	-- Always show live active NPC player count directly below the title (0 when nobody is playing)
	refs.activeCountLabel.Text = tostring(snapshot.activePlayers)
	refs.activeCountLabel.TextColor3 = if snapshot.activePlayers > 0
		then Color3.fromRGB(115, 245, 155)
		else Color3.fromRGB(215, 222, 236)
	refs.playersCaption.Text = if snapshot.activePlayers == 1 then "PLAYER ONLINE" else "PLAYERS ONLINE"

	if snapshot.isViral then
		refs.queueNoteLabel.Text = `VIRAL! {snapshot.queuedPlayers} waiting  •  ${snapshot.cashPerPlayer}/player`
		refs.queueNoteLabel.TextColor3 = Color3.fromRGB(255, 125, 115)
	elseif snapshot.queuedPlayers > 0 then
		refs.queueNoteLabel.Text = `{snapshot.queuedPlayers} waiting for a slot  •  ${snapshot.cashPerPlayer}/player`
		refs.queueNoteLabel.TextColor3 = Color3.fromRGB(255, 204, 95)
	elseif snapshot.totalCapacity == 0 then
		refs.queueNoteLabel.Text = "Wire your server to host players"
		refs.queueNoteLabel.TextColor3 = Color3.fromRGB(255, 165, 110)
	else
		refs.queueNoteLabel.Text = `Lv.{snapshot.upgradeLevel}  •  ${snapshot.cashPerPlayer}/player`
		refs.queueNoteLabel.TextColor3 = Color3.fromRGB(170, 190, 215)
	end

	local canUpdate = not actionBusy and snapshot.hasPoweredComputer and snapshot.cash >= snapshot.updateCost
	refs.updateBtn.Text = `Release Update (${snapshot.updateCost})`
	refs.updateBtn.Active = canUpdate
	refs.updateBtn.BackgroundColor3 = if canUpdate
		then Color3.fromRGB(64, 156, 255)
		else Color3.fromRGB(70, 82, 102)

	local canUpgrade = not actionBusy and snapshot.hasPoweredComputer and snapshot.cash >= snapshot.upgradeCost
	refs.upgradeBtn.Text = `Upgrade Game (${snapshot.upgradeCost})`
	refs.upgradeBtn.Active = canUpgrade
	refs.upgradeBtn.BackgroundColor3 = if canUpgrade
		then Color3.fromRGB(235, 178, 56)
		else Color3.fromRGB(70, 82, 102)

	refs.feedbackLabel.Text = feedbackText
	refs.feedbackLabel.TextColor3 = if feedbackIsError
		then Color3.fromRGB(255, 130, 115)
		else Color3.fromRGB(115, 245, 155)
	refs.feedbackLabel.Visible = feedbackText ~= ""
end

local function refreshAllScreens()
	for _, refs in allScreenRefs do
		applySnapshotToRefs(refs, latestSnapshot)
	end
end

local function invokeRemoteAction(label: string, invokeFn: () -> Types.ActionResult)
	if actionBusy then
		return
	end
	actionBusy = true
	refreshAllScreens()

	local ok, result = pcall(invokeFn)
	actionBusy = false

	if not ok then
		setFeedback(`{label} failed.`, true)
	elseif result.ok then
		setFeedback(`{label} successful!`, false)
	else
		setFeedback(result.error or `{label} failed.`, true)
	end
	refreshAllScreens()
end

local function buildScreenContent(parent: GuiObject, compact: boolean): ScreenRefs
	local root = Instance.new("Frame")
	root.Name = "MonitorRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.fromRGB(14, 22, 32)
	root.BackgroundTransparency = 0.08
	root.BorderSizePixel = 0
	root.Parent = parent
	addCorner(root, if compact then 12 else 6)

	local pad = Instance.new("UIPadding")
	local px = if compact then 16 else 22
	pad.PaddingTop = UDim.new(0, px)
	pad.PaddingBottom = UDim.new(0, px)
	pad.PaddingLeft = UDim.new(0, px)
	pad.PaddingRight = UDim.new(0, px)
	pad.Parent = root

	-- Unpublished page
	local unpub = Instance.new("Frame")
	unpub.Name = "UnpublishedPage"
	unpub.Size = UDim2.new(1, 0, 1, -26)
	unpub.BackgroundTransparency = 1
	unpub.Parent = root

	local osTitle = Instance.new("TextLabel")
	osTitle.BackgroundTransparency = 1
	osTitle.Size = UDim2.new(1, 0, 0, if compact then 32 else 46)
	osTitle.Font = Enum.Font.Code
	osTitle.Text = "DEV OS  •  SHACK EDITION"
	osTitle.TextColor3 = Color3.fromRGB(120, 225, 255)
	osTitle.TextSize = if compact then 18 else 28
	osTitle.TextScaled = true
	osTitle.Parent = unpub

	local unpubStatus = Instance.new("TextLabel")
	unpubStatus.BackgroundTransparency = 1
	unpubStatus.Position = UDim2.new(0, 0, 0.25, 0)
	unpubStatus.Size = UDim2.new(1, 0, 0, if compact then 36 else 52)
	unpubStatus.Font = Enum.Font.GothamBold
	unpubStatus.Text = "Ready to publish your first game!"
	unpubStatus.TextColor3 = Color3.fromRGB(130, 240, 160)
	unpubStatus.TextSize = if compact then 15 else 24
	unpubStatus.TextWrapped = true
	unpubStatus.Parent = unpub

	local publishBtn = Instance.new("TextButton")
	publishBtn.Name = "PublishButton"
	publishBtn.AnchorPoint = Vector2.new(0.5, 1)
	publishBtn.Position = UDim2.new(0.5, 0, 1, -10)
	publishBtn.Size = UDim2.new(0.86, 0, 0, if compact then 48 else 78)
	publishBtn.BackgroundColor3 = Color3.fromRGB(58, 178, 106)
	publishBtn.Font = Enum.Font.GothamBlack
	publishBtn.Text = "Publish Game"
	publishBtn.TextColor3 = Color3.new(1, 1, 1)
	publishBtn.TextSize = if compact then 20 else 34
	publishBtn.Parent = unpub
	addCorner(publishBtn, 10)
	publishBtn.Activated:Connect(function()
		invokeRemoteAction("Publish", function()
			return Remotes.Get().PublishGame:InvokeServer(Config.DEFAULT_GAME_TITLE) :: Types.ActionResult
		end)
	end)

	-- Published page
	local pub = Instance.new("Frame")
	pub.Name = "PublishedPage"
	pub.Size = UDim2.new(1, 0, 1, -26)
	pub.BackgroundTransparency = 1
	pub.Visible = false
	pub.Parent = root

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "GameTitle"
	titleLabel.BackgroundTransparency = 1
	titleLabel.Size = UDim2.new(1, 0, 0, if compact then 28 else 44)
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.Text = Config.DEFAULT_GAME_TITLE
	titleLabel.TextColor3 = Color3.fromRGB(245, 248, 255)
	titleLabel.TextSize = if compact then 18 else 30
	titleLabel.TextScaled = true
	titleLabel.Parent = pub

	-- Active NPC player count directly below the title
	local activeCountLabel = Instance.new("TextLabel")
	activeCountLabel.Name = "ActivePlayers"
	activeCountLabel.BackgroundTransparency = 1
	activeCountLabel.Position = UDim2.new(0, 0, 0, if compact then 32 else 48)
	activeCountLabel.Size = UDim2.new(1, 0, 0, if compact then 58 else 112)
	activeCountLabel.Font = Enum.Font.GothamBlack
	activeCountLabel.Text = "0"
	activeCountLabel.TextColor3 = Color3.fromRGB(215, 222, 236)
	activeCountLabel.TextSize = if compact then 48 else 96
	activeCountLabel.TextScaled = true
	activeCountLabel.Parent = pub

	local playersCaption = Instance.new("TextLabel")
	playersCaption.Name = "PlayersCaption"
	playersCaption.BackgroundTransparency = 1
	playersCaption.Position = UDim2.new(0, 0, 0, if compact then 88 else 158)
	playersCaption.Size = UDim2.new(1, 0, 0, if compact then 18 else 26)
	playersCaption.Font = Enum.Font.GothamBold
	playersCaption.Text = "PLAYERS ONLINE"
	playersCaption.TextColor3 = Color3.fromRGB(150, 170, 198)
	playersCaption.TextSize = if compact then 12 else 18
	playersCaption.Parent = pub

	local queueNoteLabel = Instance.new("TextLabel")
	queueNoteLabel.Name = "QueueNote"
	queueNoteLabel.BackgroundTransparency = 1
	queueNoteLabel.Position = UDim2.new(0, 0, 0, if compact then 110 else 192)
	queueNoteLabel.Size = UDim2.new(1, 0, 0, if compact then 24 else 32)
	queueNoteLabel.Font = Enum.Font.GothamBold
	queueNoteLabel.Text = "Wire your server to host players"
	queueNoteLabel.TextColor3 = Color3.fromRGB(255, 165, 110)
	queueNoteLabel.TextSize = if compact then 13 else 20
	queueNoteLabel.TextScaled = true
	queueNoteLabel.Parent = pub

	local btnRow = Instance.new("Frame")
	btnRow.BackgroundTransparency = 1
	btnRow.AnchorPoint = Vector2.new(0, 1)
	btnRow.Position = UDim2.new(0, 0, 1, -4)
	btnRow.Size = UDim2.new(1, 0, 0, if compact then 46 else 74)
	btnRow.Parent = pub

	local updateBtn = Instance.new("TextButton")
	updateBtn.Name = "UpdateButton"
	updateBtn.Size = UDim2.new(0.5, -6, 1, 0)
	updateBtn.BackgroundColor3 = Color3.fromRGB(64, 156, 255)
	updateBtn.Font = Enum.Font.GothamBold
	updateBtn.Text = "Release Update ($20)"
	updateBtn.TextColor3 = Color3.new(1, 1, 1)
	updateBtn.TextSize = if compact then 13 else 21
	updateBtn.TextWrapped = true
	updateBtn.Parent = btnRow
	addCorner(updateBtn, 8)
	updateBtn.Activated:Connect(function()
		invokeRemoteAction("Update", function()
			return Remotes.Get().ReleaseUpdate:InvokeServer() :: Types.ActionResult
		end)
	end)

	local upgradeBtn = Instance.new("TextButton")
	upgradeBtn.Name = "UpgradeButton"
	upgradeBtn.AnchorPoint = Vector2.new(1, 0)
	upgradeBtn.Position = UDim2.new(1, 0, 0, 0)
	upgradeBtn.Size = UDim2.new(0.5, -6, 1, 0)
	upgradeBtn.BackgroundColor3 = Color3.fromRGB(235, 178, 56)
	upgradeBtn.Font = Enum.Font.GothamBold
	upgradeBtn.Text = "Upgrade Game ($35)"
	upgradeBtn.TextColor3 = Color3.fromRGB(20, 22, 28)
	upgradeBtn.TextSize = if compact then 13 else 21
	upgradeBtn.TextWrapped = true
	upgradeBtn.Parent = btnRow
	addCorner(upgradeBtn, 8)
	upgradeBtn.Activated:Connect(function()
		invokeRemoteAction("Upgrade", function()
			return Remotes.Get().UpgradeGame:InvokeServer() :: Types.ActionResult
		end)
	end)

	-- Feedback footer shared by both views
	local feedback = Instance.new("TextLabel")
	feedback.Name = "Feedback"
	feedback.AnchorPoint = Vector2.new(0, 1)
	feedback.Position = UDim2.new(0, 0, 1, 0)
	feedback.Size = UDim2.new(1, 0, 0, if compact then 20 else 26)
	feedback.BackgroundTransparency = 1
	feedback.Font = Enum.Font.GothamBold
	feedback.Text = ""
	feedback.TextSize = if compact then 12 else 18
	feedback.Visible = false
	feedback.Parent = root

	local refs: ScreenRefs = {
		unpublishedPage = unpub,
		publishedPage = pub,
		unpubStatus = unpubStatus,
		publishBtn = publishBtn,
		titleLabel = titleLabel,
		activeCountLabel = activeCountLabel,
		playersCaption = playersCaption,
		queueNoteLabel = queueNoteLabel,
		updateBtn = updateBtn,
		upgradeBtn = upgradeBtn,
		feedbackLabel = feedback,
	}
	table.insert(allScreenRefs, refs)
	applySnapshotToRefs(refs, latestSnapshot)
	return refs
end

local function buildZoomModal()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("ComputerZoomUI")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "ComputerZoomUI"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	local modal = Instance.new("Frame")
	modal.Name = "MonitorModal"
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.fromOffset(360, 270)
	modal.BackgroundColor3 = Color3.fromRGB(36, 42, 54)
	modal.BorderSizePixel = 0
	modal.Visible = false
	modal.Parent = screenGui
	addCorner(modal, 14)

	local body = Instance.new("Frame")
	body.Position = UDim2.fromOffset(8, 30)
	body.Size = UDim2.new(1, -16, 1, -38)
	body.BackgroundTransparency = 1
	body.Parent = modal

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -8, 0, 5)
	closeBtn.Size = UDim2.fromOffset(58, 22)
	closeBtn.BackgroundColor3 = Color3.fromRGB(90, 96, 114)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Text = "Close"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.TextSize = 11
	closeBtn.Parent = modal
	addCorner(closeBtn, 6)
	closeBtn.Activated:Connect(function()
		modal.Visible = false
	end)

	buildScreenContent(body, true)
	zoomModal = modal
end

local function findScreenPart(computer: Model): BasePart?
	local bestNamed: BasePart? = nil
	local largestFallback: BasePart? = nil
	local largestArea = 0

	for _, descendant in computer:GetDescendants() do
		if not descendant:IsA("BasePart") then
			continue
		end
		local lower = string.lower(descendant.Name)
		if string.find(lower, "screen", 1, true) or string.find(lower, "display", 1, true) then
			bestNamed = descendant
			break
		end
		if
			not string.find(lower, "potato", 1, true)
			and not string.find(lower, "cord", 1, true)
			and not string.find(lower, "cable", 1, true)
			and not string.find(lower, "keyboard", 1, true)
		then
			local s = descendant.Size
			local area = math.max(s.X * s.Y, s.Y * s.Z, s.X * s.Z)
			if area > largestArea then
				largestArea = area
				largestFallback = descendant
			end
		end
	end

	return bestNamed or largestFallback
end

local function pickMonitorFace(screenPart: BasePart, plotModel: Model): Enum.NormalId
	local entrance = plotModel:FindFirstChild(Config.ENTRANCE_SPAWN_NAME, true)
	local lookTarget: Vector3
	if entrance and entrance:IsA("BasePart") then
		lookTarget = entrance.Position
	else
		lookTarget = plotModel:GetPivot().Position + plotModel:GetPivot().LookVector * 10
	end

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
	if surfaceGui then
		surfaceGui:Destroy()
		surfaceGui = nil
	end
	if computerPrompt then
		computerPrompt:Destroy()
		computerPrompt = nil
	end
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
	if mountedComputer == computer and surfaceGui and surfaceGui.Parent then
		return
	end

	unmountComputerScreen()

	local screenPart = findScreenPart(computer)
	if not screenPart then
		return
	end

	local face = pickMonitorFace(screenPart, ownPlot)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ComputerMonitorGui"
	gui.Adornee = screenPart
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(600, 380)
	gui.LightInfluence = 0
	gui.Brightness = 1.25
	gui.AlwaysOnTop = false
	gui.Active = true
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	buildScreenContent(gui, false)
	surfaceGui = gui
	mountedComputer = computer

	-- ProximityPrompt provides an easy zoomed view on mobile/small screens
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "UseComputerPrompt"
	prompt.ActionText = "Use Computer"
	prompt.ObjectText = "Developer PC"
	prompt.MaxActivationDistance = Config.COMPUTER_INTERACT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = screenPart
	prompt.Triggered:Connect(function()
		if zoomModal then
			zoomModal.Visible = true
		end
	end)
	computerPrompt = prompt
end

function ComputerScreenController.Init()
	if initialized then
		return
	end
	initialized = true

	buildZoomModal()

	local remotes = Remotes.Get()
	remotes.HostingStateUpdated.OnClientEvent:Connect(function(snapshot: Types.HostingSnapshot)
		latestSnapshot = snapshot
		refreshAllScreens()
	end)
	remotes.PlotStateUpdated.OnClientEvent:Connect(function()
		tryMountComputerScreen()
	end)

	task.spawn(function()
		local initial = remotes.GetHostingState:InvokeServer()
		if initial then
			latestSnapshot = initial :: Types.HostingSnapshot
			refreshAllScreens()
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
end

return ComputerScreenController
