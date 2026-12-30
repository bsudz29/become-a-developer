--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local ObbyVersions = require(ReplicatedStorage.Shared.ObbyVersions)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local ComputerScreenController = {}

local localPlayer = Players.LocalPlayer
local initialized = false
local latestSnapshot: Types.HostingSnapshot? = nil
local actionBusy = false
local isOSOpen = false
local savedMouseBehavior: Enum.MouseBehavior? = nil
local savedMouseIconEnabled: boolean? = nil
local feedbackText = ""
local feedbackIsError = false
local feedbackToken = 0
local lastPreviewVersion = -1

-- 3D monitor refs
local mountedComputer: Model? = nil
local surfaceGui: SurfaceGui? = nil
local computerPrompt: ProximityPrompt? = nil
local worldTitleLabel: TextLabel? = nil
local worldCountLabel: TextLabel? = nil
local worldCaptionLabel: TextLabel? = nil
local worldHintLabel: TextLabel? = nil

-- Full-screen OS refs
local osGui: ScreenGui? = nil
local modalBlocker: TextButton? = nil
local osCashLabel: TextLabel? = nil
local osPowerPill: TextLabel? = nil
local osUnpubPage: Frame? = nil
local osPubPage: Frame? = nil
local osTitleInput: TextBox? = nil
local osUnpubStatus: TextLabel? = nil
local osPublishBtn: TextButton? = nil

local osGameTitleLabel: TextLabel? = nil
local osVersionBadge: TextLabel? = nil
local osStatPlayers: TextLabel? = nil
local osStatQueue: TextLabel? = nil
local osStatIncome: TextLabel? = nil
local osStatServers: TextLabel? = nil
local osUpdateBtn: TextButton? = nil
local osUpdateCostLabel: TextLabel? = nil
local osNextFeatureLabel: TextLabel? = nil
local osFeedbackLabel: TextLabel? = nil

-- Animated obby preview refs
local previewAnimConn: RBXScriptConnection? = nil
local previewTime = 0
local previewNewBadge: TextLabel? = nil
local previewFeaturePills: Frame? = nil
local movingPlatformFrame: Frame? = nil
local laserBarFrame: Frame? = nil
local checkpointGroup: Frame? = nil
local checkpointFlag: Frame? = nil
local miniMenuBar: Frame? = nil
local miniStageLabel: TextLabel? = nil
local speedPadFrame: Frame? = nil
local runnerFrame: Frame? = nil
local leftLegFrame: Frame? = nil
local rightLegFrame: Frame? = nil
local celebrationBadge: TextLabel? = nil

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

local function addStroke(parent: GuiObject, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = parent
end

local function setFeedback(text: string, isError: boolean)
	feedbackToken += 1
	local token = feedbackToken
	feedbackText = text
	feedbackIsError = isError

	if osFeedbackLabel then
		osFeedbackLabel.Text = text
		osFeedbackLabel.TextColor3 = if isError
			then Color3.fromRGB(255, 130, 115)
			else Color3.fromRGB(115, 245, 155)
		osFeedbackLabel.Visible = text ~= ""
	end

	if text ~= "" then
		task.delay(3.2, function()
			if feedbackToken == token then
				setFeedback("", false)
			end
		end)
	end
end

local function stopPreviewAnimation()
	if previewAnimConn then
		previewAnimConn:Disconnect()
		previewAnimConn = nil
	end
end

local function startPreviewAnimation()
	stopPreviewAnimation()
	previewAnimConn = RunService.RenderStepped:Connect(function(dt: number)
		if not isOSOpen or not runnerFrame or not (osPubPage and osPubPage.Visible) then
			return
		end

		local version = if latestSnapshot then latestSnapshot.version else 1
		local hasSpeed = ObbyVersions.HasFeature(version, "speed_pad")
		local speedMult = if hasSpeed then 1.25 else 1.0
		previewTime = (previewTime + dt * 0.24 * speedMult) % 1.0
		local t = previewTime

		-- Horizontal progress across the obby stage (0.06 -> 0.88)
		local xScale = 0.06 + t * 0.82
		-- Parabolic jumps over gaps + slight hop over laser + finish celebrate
		local groundY = 0.72
		local jumpOffset = 0
		if t > 0.16 and t < 0.34 then
			local u = (t - 0.16) / 0.18
			jumpOffset = math.sin(u * math.pi) * 0.19
		elseif t > 0.39 and t < 0.54 then
			local u = (t - 0.39) / 0.15
			jumpOffset = math.sin(u * math.pi) * 0.17
		elseif t > 0.62 and t < 0.77 then
			local u = (t - 0.62) / 0.15
			jumpOffset = math.sin(u * math.pi) * 0.18
		elseif t > 0.88 then
			local u = (t - 0.88) / 0.12
			jumpOffset = math.abs(math.sin(u * math.pi * 2)) * 0.09
		end

		local yScale = groundY - jumpOffset
		runnerFrame.Position = UDim2.fromScale(xScale, yScale)

		-- Leg swing animation
		if leftLegFrame and rightLegFrame then
			local swing = if jumpOffset > 0.03 then 18 else math.sin(t * 50) * 26
			leftLegFrame.Rotation = swing
			rightLegFrame.Rotation = -swing
		end

		-- Moving platform oscillates across the first gap (unlocked at v1.1)
		if movingPlatformFrame and movingPlatformFrame.Visible then
			local slide = 0.27 + math.sin(t * math.pi * 2) * 0.055
			movingPlatformFrame.Position = UDim2.fromScale(slide, 0.76)
		end

		-- Laser sweeper pulses gently (unlocked at v1.2)
		if laserBarFrame and laserBarFrame.Visible then
			local pulse = 0.5 + 0.5 * math.sin(t * math.pi * 6)
			laserBarFrame.BackgroundTransparency = pulse * 0.35
			laserBarFrame.Rotation = math.sin(t * math.pi * 2) * 22
		end

		-- Checkpoint flag turns green when runner passes it (unlocked at v1.3)
		if checkpointFlag and checkpointGroup and checkpointGroup.Visible then
			if t >= 0.56 then
				checkpointFlag.BackgroundColor3 = Color3.fromRGB(78, 232, 130)
			else
				checkpointFlag.BackgroundColor3 = Color3.fromRGB(82, 165, 255)
			end
		end

		-- Mini HUD stage counter (unlocked at v1.4)
		if miniStageLabel and miniMenuBar and miniMenuBar.Visible then
			local stage = if t < 0.36 then 1 elseif t < 0.62 then 2 elseif t < 0.86 then 3 else 4
			miniStageLabel.Text = `STAGE {stage}/4`
		end

		-- Finish celebration pop
		if celebrationBadge then
			celebrationBadge.Visible = t >= 0.86
		end
	end)
end

local function refreshObbyPreviewFeatures(version: number, isNewUpgrade: boolean)
	if not previewFeaturePills or not previewNewBadge then
		return
	end

	local hasMoving = ObbyVersions.HasFeature(version, "moving_platform")
	local hasLaser = ObbyVersions.HasFeature(version, "laser_bar")
	local hasCheckpoint = ObbyVersions.HasFeature(version, "checkpoint_flag")
	local hasMenu = ObbyVersions.HasFeature(version, "mini_menu")
	local hasSpeed = ObbyVersions.HasFeature(version, "speed_pad")

	if movingPlatformFrame then
		movingPlatformFrame.Visible = hasMoving
	end
	if laserBarFrame then
		laserBarFrame.Visible = hasLaser
	end
	if checkpointGroup then
		checkpointGroup.Visible = hasCheckpoint
	end
	if miniMenuBar then
		miniMenuBar.Visible = hasMenu
	end
	if speedPadFrame then
		speedPadFrame.Visible = hasSpeed
	end

	local latestFeature = ObbyVersions.GetFeatureForVersion(version)
	local prefix = if isNewUpgrade then "ADDED" else "NEW"
	previewNewBadge.Text = `{prefix} IN {ObbyVersions.FormatVersion(version)}: {string.upper(latestFeature.name)}`
	previewNewBadge.BackgroundColor3 = if version > 1
		then Color3.fromRGB(58, 178, 106)
		else Color3.fromRGB(54, 108, 186)

	for _, child in previewFeaturePills:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end

	for idx, feature in ObbyVersions.GetUnlockedFeatures(version) do
		local pill = Instance.new("TextLabel")
		pill.LayoutOrder = idx
		pill.AutomaticSize = Enum.AutomaticSize.X
		pill.Size = UDim2.fromOffset(0, 20)
		pill.BackgroundColor3 = if feature.version == version
			then Color3.fromRGB(48, 148, 88)
			else Color3.fromRGB(36, 46, 64)
		pill.Font = Enum.Font.GothamBold
		pill.Text = `  {feature.name}  `
		pill.TextColor3 = Color3.fromRGB(240, 245, 255)
		pill.TextSize = 11
		pill.Parent = previewFeaturePills
		addCorner(pill, 6)
	end
end

local function refreshUI()
	local snapshot = latestSnapshot

	-- Update 3D physical monitor (at-a-glance status)
	if worldTitleLabel and worldCountLabel and worldCaptionLabel and worldHintLabel then
		if not snapshot or not snapshot.hasPublishedGame then
			worldTitleLabel.Text = "DEV OS"
			worldCountLabel.Text = if snapshot and snapshot.hasPoweredComputer then "READY" else "NO PWR"
			worldCountLabel.TextColor3 = if snapshot and snapshot.hasPoweredComputer
				then Color3.fromRGB(115, 245, 155)
				else Color3.fromRGB(255, 155, 110)
			worldCaptionLabel.Text = "FIRST GAME UNPUBLISHED"
			worldHintLabel.Text = "[E] Open Computer"
		else
			worldTitleLabel.Text = `{snapshot.gameTitle} ({ObbyVersions.FormatVersion(snapshot.version)})`
			worldCountLabel.Text = tostring(snapshot.activePlayers)
			worldCountLabel.TextColor3 = if snapshot.activePlayers > 0
				then Color3.fromRGB(115, 245, 155)
				else Color3.fromRGB(220, 226, 240)
			worldCaptionLabel.Text = if snapshot.activePlayers == 1 then "PLAYER ONLINE" else "PLAYERS ONLINE"
			worldHintLabel.Text = "[E] Open PC OS"
		end
	end

	-- Update full-screen desktop OS
	if osCashLabel then
		osCashLabel.Text = if snapshot then `${snapshot.cash}` else "$0"
	end
	if osPowerPill then
		local powered = snapshot ~= nil and snapshot.hasPoweredComputer
		osPowerPill.Text = if powered then "⚡ PC POWERED" else "⚡ NO POWER"
		osPowerPill.BackgroundColor3 = if powered
			then Color3.fromRGB(218, 172, 52)
			else Color3.fromRGB(120, 62, 52)
		osPowerPill.TextColor3 = if powered
			then Color3.fromRGB(24, 18, 6)
			else Color3.fromRGB(255, 220, 210)
	end

	if not snapshot or not snapshot.hasPublishedGame then
		if osUnpubPage then
			osUnpubPage.Visible = true
		end
		if osPubPage then
			osPubPage.Visible = false
		end
		if osUnpubStatus and osPublishBtn then
			local powered = snapshot ~= nil and snapshot.hasPoweredComputer
			if powered then
				osUnpubStatus.Text = "Your starter obby is built and ready to launch!"
				osUnpubStatus.TextColor3 = Color3.fromRGB(130, 240, 160)
				osPublishBtn.Text = if actionBusy then "Publishing..." else "Publish Game"
				osPublishBtn.BackgroundColor3 = Color3.fromRGB(58, 178, 106)
				osPublishBtn.Active = not actionBusy
			else
				osUnpubStatus.Text = "Connect power to your computer before publishing."
				osUnpubStatus.TextColor3 = Color3.fromRGB(255, 165, 110)
				osPublishBtn.Text = "No Power"
				osPublishBtn.BackgroundColor3 = Color3.fromRGB(92, 92, 106)
				osPublishBtn.Active = false
			end
		end
		lastPreviewVersion = -1
		return
	end

	if osUnpubPage then
		osUnpubPage.Visible = false
	end
	if osPubPage then
		osPubPage.Visible = true
	end

	if osGameTitleLabel then
		osGameTitleLabel.Text = snapshot.gameTitle
	end
	if osVersionBadge then
		osVersionBadge.Text = `LIVE • {ObbyVersions.FormatVersion(snapshot.version)}`
	end
	if osStatPlayers then
		osStatPlayers.Text = tostring(snapshot.activePlayers)
		osStatPlayers.TextColor3 = if snapshot.activePlayers > 0
			then Color3.fromRGB(115, 245, 155)
			else Color3.fromRGB(220, 228, 240)
	end
	if osStatQueue then
		osStatQueue.Text = if snapshot.isViral
			then `{snapshot.queuedPlayers} (VIRAL!)`
			else tostring(snapshot.queuedPlayers)
		osStatQueue.TextColor3 = if snapshot.isViral
			then Color3.fromRGB(255, 120, 110)
			elseif snapshot.queuedPlayers > 0 then Color3.fromRGB(255, 204, 95)
			else Color3.fromRGB(220, 228, 240)
	end
	if osStatIncome then
		osStatIncome.Text = `${snapshot.cashPerTick}/s`
	end
	if osStatServers then
		osStatServers.Text = if snapshot.onlineServers > 0
			then `{snapshot.onlineServers} ({snapshot.totalCapacity} slots)`
			else "0 — Wire Ethernet!"
		osStatServers.TextColor3 = if snapshot.onlineServers > 0
			then Color3.fromRGB(120, 195, 255)
			else Color3.fromRGB(255, 165, 110)
	end

	local nextFeature = ObbyVersions.GetNextFeature(snapshot.version)
	local canUpdate = not actionBusy and snapshot.hasPoweredComputer and snapshot.cash >= snapshot.updateCost
	if osUpdateBtn then
		osUpdateBtn.Text = if actionBusy then "Updating..." else "Update Game"
		osUpdateBtn.Active = canUpdate
		osUpdateBtn.BackgroundColor3 = if canUpdate
			then Color3.fromRGB(64, 156, 255)
			else Color3.fromRGB(68, 78, 98)
	end
	if osUpdateCostLabel then
		osUpdateCostLabel.Text = `Cost: ${snapshot.updateCost}`
		osUpdateCostLabel.TextColor3 = if snapshot.cash >= snapshot.updateCost
			then Color3.fromRGB(245, 196, 66)
			else Color3.fromRGB(255, 130, 115)
	end
	if osNextFeatureLabel then
		osNextFeatureLabel.Text = `Next ({ObbyVersions.FormatVersion(snapshot.version + 1)}): {nextFeature.name} — {nextFeature.summary}`
	end

	local isNewUpgrade = lastPreviewVersion ~= -1 and snapshot.version > lastPreviewVersion
	if snapshot.version ~= lastPreviewVersion then
		lastPreviewVersion = snapshot.version
		refreshObbyPreviewFeatures(snapshot.version, isNewUpgrade)
	end
end

local function invokeAction(label: string, invokeFn: () -> Types.ActionResult)
	if actionBusy then
		return
	end
	actionBusy = true
	refreshUI()

	local ok, result = pcall(invokeFn)
	actionBusy = false

	if not ok then
		setFeedback(`{label} failed. Try again.`, true)
	elseif result.ok then
		setFeedback(`{label} complete!`, false)
	else
		setFeedback(result.error or `{label} failed.`, true)
	end
	refreshUI()
end

local function setOSOpen(open: boolean)
	if isOSOpen == open then
		return
	end
	isOSOpen = open

	if osGui then
		osGui.Enabled = open
	end
	if modalBlocker then
		modalBlocker.Visible = open
	end
	if computerPrompt then
		computerPrompt.Enabled = not open
	end

	if open then
		-- Release mouse cursor cleanly in first-person
		savedMouseBehavior = UserInputService.MouseBehavior
		savedMouseIconEnabled = UserInputService.MouseIconEnabled
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		refreshUI()
		startPreviewAnimation()
	else
		stopPreviewAnimation()
		if savedMouseBehavior ~= nil then
			UserInputService.MouseBehavior = savedMouseBehavior
			savedMouseBehavior = nil
		end
		if savedMouseIconEnabled ~= nil then
			UserInputService.MouseIconEnabled = savedMouseIconEnabled
			savedMouseIconEnabled = nil
		end
	end
end

local function makeStatTile(parent: Instance, labelText: string, order: number): TextLabel
	local tile = Instance.new("Frame")
	tile.LayoutOrder = order
	tile.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
	tile.BorderSizePixel = 0
	tile.Parent = parent
	addCorner(tile, 10)
	addStroke(tile, Color3.fromRGB(56, 68, 92), 1)

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = tile

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.new(1, 0, 0, 16)
	lbl.Font = Enum.Font.GothamBold
	lbl.Text = string.upper(labelText)
	lbl.TextColor3 = Color3.fromRGB(145, 160, 186)
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = tile

	local val = Instance.new("TextLabel")
	val.BackgroundTransparency = 1
	val.Position = UDim2.fromOffset(0, 18)
	val.Size = UDim2.new(1, 0, 1, -18)
	val.Font = Enum.Font.GothamBlack
	val.Text = "0"
	val.TextColor3 = Color3.fromRGB(240, 245, 255)
	val.TextSize = 20
	val.TextScaled = true
	val.TextXAlignment = Enum.TextXAlignment.Left
	val.Parent = tile

	return val
end

local function buildObbyPreviewStage(parent: Frame)
	local stage = Instance.new("Frame")
	stage.Name = "ObbyStage"
	stage.Size = UDim2.new(1, 0, 1, -36)
	stage.BackgroundColor3 = Color3.fromRGB(96, 174, 246)
	stage.BorderSizePixel = 0
	stage.ClipsDescendants = true
	stage.Parent = parent
	addCorner(stage, 12)
	addStroke(stage, Color3.fromRGB(70, 92, 128), 1.5)

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(82, 152, 236)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(178, 224, 255)),
	})
	grad.Rotation = 90
	grad.Parent = stage

	-- Soft clouds
	for _, spec in { { 0.14, 0.18, 0.16, 0.08 }, { 0.56, 0.12, 0.2, 0.09 }, { 0.82, 0.26, 0.14, 0.07 } } do
		local cloud = Instance.new("Frame")
		cloud.Position = UDim2.fromScale(spec[1], spec[2])
		cloud.Size = UDim2.fromScale(spec[3], spec[4])
		cloud.BackgroundColor3 = Color3.new(1, 1, 1)
		cloud.BackgroundTransparency = 0.35
		cloud.BorderSizePixel = 0
		cloud.Parent = stage
		addCorner(cloud, 24)
	end

	-- Base obby platforms (always visible from v1.0)
	local function addPlatform(name: string, x: number, y: number, w: number, h: number, color: Color3): Frame
		local plat = Instance.new("Frame")
		plat.Name = name
		plat.Position = UDim2.fromScale(x, y)
		plat.Size = UDim2.fromScale(w, h)
		plat.BackgroundColor3 = color
		plat.BorderSizePixel = 0
		plat.Parent = stage
		addCorner(plat, 6)
		addStroke(plat, Color3.fromRGB(28, 36, 48), 1.5)
		return plat
	end

	local startPlat = addPlatform("SpawnPlatform", 0.03, 0.76, 0.16, 0.07, Color3.fromRGB(108, 122, 142))
	local startStripe = Instance.new("Frame")
	startStripe.Size = UDim2.new(1, 0, 0, 5)
	startStripe.BackgroundColor3 = Color3.fromRGB(115, 245, 155)
	startStripe.BorderSizePixel = 0
	startStripe.Parent = startPlat

	addPlatform("MidPlatform", 0.39, 0.76, 0.24, 0.07, Color3.fromRGB(235, 132, 68))
	addPlatform("FinishPlatform", 0.78, 0.76, 0.18, 0.07, Color3.fromRGB(78, 206, 122))

	-- v1.1: Moving Platform
	local moving = addPlatform("MovingPlatform", 0.24, 0.76, 0.11, 0.055, Color3.fromRGB(245, 196, 66))
	moving.Visible = false
	movingPlatformFrame = moving

	-- v1.2: Laser Sweeper obstacle
	local laser = Instance.new("Frame")
	laser.Name = "LaserSweeper"
	laser.AnchorPoint = Vector2.new(0.5, 0.5)
	laser.Position = UDim2.fromScale(0.47, 0.71)
	laser.Size = UDim2.fromScale(0.025, 0.14)
	laser.BackgroundColor3 = Color3.fromRGB(255, 68, 78)
	laser.BorderSizePixel = 0
	laser.Visible = false
	laser.Parent = stage
	addCorner(laser, 4)
	laserBarFrame = laser

	-- v1.3: Checkpoint Flag
	local cpGroup = Instance.new("Frame")
	cpGroup.Name = "Checkpoint"
	cpGroup.BackgroundTransparency = 1
	cpGroup.Position = UDim2.fromScale(0.54, 0.57)
	cpGroup.Size = UDim2.fromScale(0.06, 0.19)
	cpGroup.Visible = false
	cpGroup.Parent = stage

	local pole = Instance.new("Frame")
	pole.Position = UDim2.fromScale(0.15, 0)
	pole.Size = UDim2.new(0, 4, 1, 0)
	pole.BackgroundColor3 = Color3.fromRGB(235, 240, 248)
	pole.BorderSizePixel = 0
	pole.Parent = cpGroup

	local flag = Instance.new("Frame")
	flag.Position = UDim2.fromOffset(4, 2)
	flag.Size = UDim2.fromScale(0.75, 0.34)
	flag.BackgroundColor3 = Color3.fromRGB(82, 165, 255)
	flag.BorderSizePixel = 0
	flag.Parent = cpGroup
	addCorner(flag, 3)
	checkpointFlag = flag
	checkpointGroup = cpGroup

	-- v1.4: In-game mini menu / HUD bar inside preview
	local miniMenu = Instance.new("Frame")
	miniMenu.Name = "MiniMenu"
	miniMenu.AnchorPoint = Vector2.new(1, 0)
	miniMenu.Position = UDim2.new(1, -12, 0, 12)
	miniMenu.Size = UDim2.fromOffset(144, 30)
	miniMenu.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
	miniMenu.BackgroundTransparency = 0.18
	miniMenu.BorderSizePixel = 0
	miniMenu.Visible = false
	miniMenu.Parent = stage
	addCorner(miniMenu, 8)
	addStroke(miniMenu, Color3.fromRGB(90, 120, 165), 1)

	local stageLbl = Instance.new("TextLabel")
	stageLbl.BackgroundTransparency = 1
	stageLbl.Size = UDim2.fromScale(1, 1)
	stageLbl.Font = Enum.Font.GothamBlack
	stageLbl.Text = "STAGE 1/4"
	stageLbl.TextColor3 = Color3.fromRGB(240, 246, 255)
	stageLbl.TextSize = 12
	stageLbl.Parent = miniMenu
	miniStageLabel = stageLbl
	miniMenuBar = miniMenu

	-- v1.5: Speed Boost Pad
	local boost = addPlatform("SpeedPad", 0.64, 0.77, 0.11, 0.045, Color3.fromRGB(66, 224, 255))
	local chevrons = Instance.new("TextLabel")
	chevrons.BackgroundTransparency = 1
	chevrons.Size = UDim2.fromScale(1, 1)
	chevrons.Font = Enum.Font.GothamBlack
	chevrons.Text = ">>>"
	chevrons.TextColor3 = Color3.fromRGB(16, 32, 48)
	chevrons.TextScaled = true
	chevrons.Parent = boost
	boost.Visible = false
	speedPadFrame = boost

	-- Looping blocky Roblox runner character
	local runner = Instance.new("Frame")
	runner.Name = "ObbyRunner"
	runner.AnchorPoint = Vector2.new(0.5, 1)
	runner.Position = UDim2.fromScale(0.1, 0.72)
	runner.Size = UDim2.fromOffset(30, 52)
	runner.BackgroundTransparency = 1
	runner.ZIndex = 4
	runner.Parent = stage

	local head = Instance.new("Frame")
	head.AnchorPoint = Vector2.new(0.5, 0)
	head.Position = UDim2.fromScale(0.5, 0)
	head.Size = UDim2.fromOffset(18, 18)
	head.BackgroundColor3 = Color3.fromRGB(248, 212, 92)
	head.BorderSizePixel = 0
	head.ZIndex = 5
	head.Parent = runner
	addCorner(head, 4)

	local torso = Instance.new("Frame")
	torso.AnchorPoint = Vector2.new(0.5, 0)
	torso.Position = UDim2.new(0.5, 0, 0, 19)
	torso.Size = UDim2.fromOffset(20, 18)
	torso.BackgroundColor3 = Color3.fromRGB(58, 146, 245)
	torso.BorderSizePixel = 0
	torso.ZIndex = 5
	torso.Parent = runner
	addCorner(torso, 3)

	local legL = Instance.new("Frame")
	legL.AnchorPoint = Vector2.new(0.5, 0)
	legL.Position = UDim2.new(0.32, 0, 0, 36)
	legL.Size = UDim2.fromOffset(8, 16)
	legL.BackgroundColor3 = Color3.fromRGB(48, 62, 86)
	legL.BorderSizePixel = 0
	legL.ZIndex = 4
	legL.Parent = runner
	addCorner(legL, 2)

	local legR = Instance.new("Frame")
	legR.AnchorPoint = Vector2.new(0.5, 0)
	legR.Position = UDim2.new(0.68, 0, 0, 36)
	legR.Size = UDim2.fromOffset(8, 16)
	legR.BackgroundColor3 = Color3.fromRGB(36, 48, 68)
	legR.BorderSizePixel = 0
	legR.ZIndex = 4
	legR.Parent = runner
	addCorner(legR, 2)

	runnerFrame = runner
	leftLegFrame = legL
	rightLegFrame = legR

	-- Finish celebration badge
	local win = Instance.new("TextLabel")
	win.AnchorPoint = Vector2.new(0.5, 1)
	win.Position = UDim2.fromScale(0.87, 0.56)
	win.Size = UDim2.fromOffset(82, 24)
	win.BackgroundColor3 = Color3.fromRGB(48, 178, 96)
	win.Font = Enum.Font.GothamBlack
	win.Text = "WIN!"
	win.TextColor3 = Color3.new(1, 1, 1)
	win.TextSize = 13
	win.Visible = false
	win.Parent = stage
	addCorner(win, 8)
	celebrationBadge = win

	-- Newest feature callout badge (top-left)
	local newBadge = Instance.new("TextLabel")
	newBadge.Position = UDim2.fromOffset(12, 12)
	newBadge.AutomaticSize = Enum.AutomaticSize.X
	newBadge.Size = UDim2.fromOffset(0, 26)
	newBadge.BackgroundColor3 = Color3.fromRGB(54, 108, 186)
	newBadge.Font = Enum.Font.GothamBlack
	newBadge.Text = "  NEW IN v1.0: BASE OBBY  "
	newBadge.TextColor3 = Color3.new(1, 1, 1)
	newBadge.TextSize = 12
	newBadge.Parent = stage
	addCorner(newBadge, 8)
	previewNewBadge = newBadge

	-- Unlocked features pill strip under the preview stage
	local pills = Instance.new("Frame")
	pills.Name = "FeaturePills"
	pills.AnchorPoint = Vector2.new(0, 1)
	pills.Position = UDim2.fromScale(0, 1)
	pills.Size = UDim2.new(1, 0, 0, 28)
	pills.BackgroundTransparency = 1
	pills.Parent = parent

	local pillLayout = Instance.new("UIListLayout")
	pillLayout.FillDirection = Enum.FillDirection.Horizontal
	pillLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pillLayout.Padding = UDim.new(0, 6)
	pillLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	pillLayout.Parent = pills
	previewFeaturePills = pills
end

local function buildDesktopOS()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("DeveloperDesktopOS")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "DeveloperDesktopOS"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	-- Invisible Modal button releases mouse lock automatically in first-person
	local blocker = Instance.new("TextButton")
	blocker.Name = "MouseUnlockBlocker"
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.BackgroundColor3 = Color3.fromRGB(10, 13, 20)
	blocker.BackgroundTransparency = 0.04
	blocker.Text = ""
	blocker.AutoButtonColor = false
	blocker.Modal = true
	blocker.Visible = false
	blocker.Parent = gui
	modalBlocker = blocker

	-- Full-screen OS desktop shell
	local shell = Instance.new("Frame")
	shell.Name = "OSShell"
	shell.Size = UDim2.fromScale(1, 1)
	shell.BackgroundColor3 = Color3.fromRGB(15, 19, 28)
	shell.BorderSizePixel = 0
	shell.Parent = gui

	-- Top taskbar
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.new(1, 0, 0, 56)
	topBar.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
	topBar.BorderSizePixel = 0
	topBar.Parent = shell

	local topDivider = Instance.new("Frame")
	topDivider.AnchorPoint = Vector2.new(0, 1)
	topDivider.Position = UDim2.fromScale(0, 1)
	topDivider.Size = UDim2.new(1, 0, 0, 2)
	topDivider.BackgroundColor3 = Color3.fromRGB(48, 60, 86)
	topDivider.BorderSizePixel = 0
	topDivider.Parent = topBar

	local brand = Instance.new("TextLabel")
	brand.BackgroundTransparency = 1
	brand.Position = UDim2.fromOffset(24, 0)
	brand.Size = UDim2.fromOffset(220, 56)
	brand.Font = Enum.Font.GothamBlack
	brand.Text = "DEV OS  •  STUDIO PC"
	brand.TextColor3 = Color3.fromRGB(120, 222, 255)
	brand.TextSize = 18
	brand.TextXAlignment = Enum.TextXAlignment.Left
	brand.Parent = topBar

	local powerPill = Instance.new("TextLabel")
	powerPill.AnchorPoint = Vector2.new(1, 0.5)
	powerPill.Position = UDim2.new(1, -246, 0.5, 0)
	powerPill.Size = UDim2.fromOffset(124, 30)
	powerPill.BackgroundColor3 = Color3.fromRGB(218, 172, 52)
	powerPill.Font = Enum.Font.GothamBlack
	powerPill.Text = "⚡ PC POWERED"
	powerPill.TextSize = 12
	powerPill.Parent = topBar
	addCorner(powerPill, 8)
	osPowerPill = powerPill

	local cashLbl = Instance.new("TextLabel")
	cashLbl.AnchorPoint = Vector2.new(1, 0.5)
	cashLbl.Position = UDim2.new(1, -134, 0.5, 0)
	cashLbl.Size = UDim2.fromOffset(100, 30)
	cashLbl.BackgroundColor3 = Color3.fromRGB(32, 42, 60)
	cashLbl.Font = Enum.Font.GothamBlack
	cashLbl.Text = "$0"
	cashLbl.TextColor3 = Color3.fromRGB(115, 245, 155)
	cashLbl.TextSize = 15
	cashLbl.Parent = topBar
	addCorner(cashLbl, 8)
	osCashLabel = cashLbl

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -20, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(102, 34)
	closeBtn.BackgroundColor3 = Color3.fromRGB(196, 68, 72)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Text = "Close [ESC]"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.TextSize = 13
	closeBtn.Parent = topBar
	addCorner(closeBtn, 8)
	closeBtn.Activated:Connect(function()
		setOSOpen(false)
	end)

	-- Main desktop body
	local body = Instance.new("Frame")
	body.Position = UDim2.fromOffset(28, 76)
	body.Size = UDim2.new(1, -56, 1, -104)
	body.BackgroundTransparency = 1
	body.Parent = shell

	-- UNPUBLISHED VIEW
	local unpub = Instance.new("Frame")
	unpub.Name = "UnpublishedPage"
	unpub.AnchorPoint = Vector2.new(0.5, 0.5)
	unpub.Position = UDim2.fromScale(0.5, 0.48)
	unpub.Size = UDim2.fromOffset(520, 320)
	unpub.BackgroundColor3 = Color3.fromRGB(24, 30, 44)
	unpub.BorderSizePixel = 0
	unpub.Parent = body
	addCorner(unpub, 16)
	addStroke(unpub, Color3.fromRGB(64, 80, 112), 1.5)

	local unpubTitle = Instance.new("TextLabel")
	unpubTitle.BackgroundTransparency = 1
	unpubTitle.Position = UDim2.fromOffset(28, 28)
	unpubTitle.Size = UDim2.new(1, -56, 0, 36)
	unpubTitle.Font = Enum.Font.GothamBlack
	unpubTitle.Text = "Launch Your First Obby"
	unpubTitle.TextColor3 = Color3.fromRGB(245, 248, 255)
	unpubTitle.TextSize = 26
	unpubTitle.TextXAlignment = Enum.TextXAlignment.Left
	unpubTitle.Parent = unpub

	local unpubStatus = Instance.new("TextLabel")
	unpubStatus.BackgroundTransparency = 1
	unpubStatus.Position = UDim2.fromOffset(28, 70)
	unpubStatus.Size = UDim2.new(1, -56, 0, 26)
	unpubStatus.Font = Enum.Font.GothamMedium
	unpubStatus.Text = "Your starter obby is built and ready to launch!"
	unpubStatus.TextColor3 = Color3.fromRGB(130, 240, 160)
	unpubStatus.TextSize = 15
	unpubStatus.TextXAlignment = Enum.TextXAlignment.Left
	unpubStatus.Parent = unpub
	osUnpubStatus = unpubStatus

	local inputLabel = Instance.new("TextLabel")
	inputLabel.BackgroundTransparency = 1
	inputLabel.Position = UDim2.fromOffset(28, 120)
	inputLabel.Size = UDim2.new(1, -56, 0, 20)
	inputLabel.Font = Enum.Font.GothamBold
	inputLabel.Text = "GAME TITLE"
	inputLabel.TextColor3 = Color3.fromRGB(150, 168, 198)
	inputLabel.TextSize = 12
	inputLabel.TextXAlignment = Enum.TextXAlignment.Left
	inputLabel.Parent = unpub

	local titleInput = Instance.new("TextBox")
	titleInput.Position = UDim2.fromOffset(28, 144)
	titleInput.Size = UDim2.new(1, -56, 0, 44)
	titleInput.BackgroundColor3 = Color3.fromRGB(15, 19, 28)
	titleInput.Font = Enum.Font.GothamBold
	titleInput.Text = Config.DEFAULT_GAME_TITLE
	titleInput.PlaceholderText = "Enter game name..."
	titleInput.TextColor3 = Color3.fromRGB(245, 248, 255)
	titleInput.TextSize = 17
	titleInput.ClearTextOnFocus = false
	titleInput.Parent = unpub
	addCorner(titleInput, 10)
	addStroke(titleInput, Color3.fromRGB(72, 90, 126), 1.5)
	osTitleInput = titleInput

	local publishBtn = Instance.new("TextButton")
	publishBtn.Name = "PublishButton"
	publishBtn.Position = UDim2.fromOffset(28, 214)
	publishBtn.Size = UDim2.new(1, -56, 0, 56)
	publishBtn.BackgroundColor3 = Color3.fromRGB(58, 178, 106)
	publishBtn.Font = Enum.Font.GothamBlack
	publishBtn.Text = "Publish Game"
	publishBtn.TextColor3 = Color3.new(1, 1, 1)
	publishBtn.TextSize = 20
	publishBtn.Parent = unpub
	addCorner(publishBtn, 12)
	publishBtn.Activated:Connect(function()
		local chosenTitle = if osTitleInput then osTitleInput.Text else Config.DEFAULT_GAME_TITLE
		invokeAction("Publish", function()
			return Remotes.Get().PublishGame:InvokeServer(chosenTitle) :: Types.ActionResult
		end)
	end)
	osPublishBtn = publishBtn
	osUnpubPage = unpub

	-- PUBLISHED VIEW (Split: Left = Animated Obby Preview, Right = Stats + Single Update Game)
	local pub = Instance.new("Frame")
	pub.Name = "PublishedPage"
	pub.Size = UDim2.fromScale(1, 1)
	pub.BackgroundTransparency = 1
	pub.Visible = false
	pub.Parent = body

	local leftPane = Instance.new("Frame")
	leftPane.Name = "PreviewPane"
	leftPane.Size = UDim2.new(0.58, -14, 1, 0)
	leftPane.BackgroundTransparency = 1
	leftPane.Parent = pub
	buildObbyPreviewStage(leftPane)

	local rightPane = Instance.new("Frame")
	rightPane.Name = "ControlPane"
	rightPane.AnchorPoint = Vector2.new(1, 0)
	rightPane.Position = UDim2.fromScale(1, 0)
	rightPane.Size = UDim2.new(0.42, -14, 1, 0)
	rightPane.BackgroundColor3 = Color3.fromRGB(22, 27, 40)
	rightPane.BorderSizePixel = 0
	rightPane.Parent = pub
	addCorner(rightPane, 14)
	addStroke(rightPane, Color3.fromRGB(58, 72, 98), 1.5)

	local rPad = Instance.new("UIPadding")
	rPad.PaddingTop = UDim.new(0, 22)
	rPad.PaddingBottom = UDim.new(0, 22)
	rPad.PaddingLeft = UDim.new(0, 22)
	rPad.PaddingRight = UDim.new(0, 22)
	rPad.Parent = rightPane

	local gTitle = Instance.new("TextLabel")
	gTitle.BackgroundTransparency = 1
	gTitle.Size = UDim2.new(1, 0, 0, 34)
	gTitle.Font = Enum.Font.GothamBlack
	gTitle.Text = Config.DEFAULT_GAME_TITLE
	gTitle.TextColor3 = Color3.fromRGB(245, 248, 255)
	gTitle.TextSize = 26
	gTitle.TextXAlignment = Enum.TextXAlignment.Left
	gTitle.TextScaled = true
	gTitle.Parent = rightPane
	osGameTitleLabel = gTitle

	local vBadge = Instance.new("TextLabel")
	vBadge.Position = UDim2.fromOffset(0, 40)
	vBadge.Size = UDim2.fromOffset(128, 24)
	vBadge.BackgroundColor3 = Color3.fromRGB(48, 138, 86)
	vBadge.Font = Enum.Font.GothamBlack
	vBadge.Text = "LIVE • v1.0"
	vBadge.TextColor3 = Color3.new(1, 1, 1)
	vBadge.TextSize = 12
	vBadge.Parent = rightPane
	addCorner(vBadge, 6)
	osVersionBadge = vBadge

	-- 2x2 live analytics grid
	local statsGrid = Instance.new("Frame")
	statsGrid.Position = UDim2.fromOffset(0, 80)
	statsGrid.Size = UDim2.new(1, 0, 0, 148)
	statsGrid.BackgroundTransparency = 1
	statsGrid.Parent = rightPane

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0.5, -6, 0.5, -6)
	gridLayout.CellPadding = UDim2.fromOffset(12, 12)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = statsGrid

	osStatPlayers = makeStatTile(statsGrid, "Active Players", 1)
	osStatQueue = makeStatTile(statsGrid, "Waiting Queue", 2)
	osStatIncome = makeStatTile(statsGrid, "Income / sec", 3)
	osStatServers = makeStatTile(statsGrid, "Online Servers", 4)

	-- Next update description
	local nextLbl = Instance.new("TextLabel")
	nextLbl.BackgroundTransparency = 1
	nextLbl.AnchorPoint = Vector2.new(0, 1)
	nextLbl.Position = UDim2.new(0, 0, 1, -124)
	nextLbl.Size = UDim2.new(1, 0, 0, 44)
	nextLbl.Font = Enum.Font.GothamMedium
	nextLbl.Text = "Next (v1.1): Moving Platform"
	nextLbl.TextColor3 = Color3.fromRGB(185, 200, 224)
	nextLbl.TextSize = 13
	nextLbl.TextWrapped = true
	nextLbl.TextXAlignment = Enum.TextXAlignment.Left
	nextLbl.Parent = rightPane
	osNextFeatureLabel = nextLbl

	-- Single Update Game button + cost directly below
	local updateBtn = Instance.new("TextButton")
	updateBtn.Name = "UpdateGameButton"
	updateBtn.AnchorPoint = Vector2.new(0, 1)
	updateBtn.Position = UDim2.new(0, 0, 1, -56)
	updateBtn.Size = UDim2.new(1, 0, 0, 58)
	updateBtn.BackgroundColor3 = Color3.fromRGB(64, 156, 255)
	updateBtn.Font = Enum.Font.GothamBlack
	updateBtn.Text = "Update Game"
	updateBtn.TextColor3 = Color3.new(1, 1, 1)
	updateBtn.TextSize = 20
	updateBtn.Parent = rightPane
	addCorner(updateBtn, 12)
	updateBtn.Activated:Connect(function()
		invokeAction("Update", function()
			return Remotes.Get().ReleaseUpdate:InvokeServer() :: Types.ActionResult
		end)
	end)
	osUpdateBtn = updateBtn

	local costLbl = Instance.new("TextLabel")
	costLbl.Name = "UpdateCost"
	costLbl.AnchorPoint = Vector2.new(0, 1)
	costLbl.Position = UDim2.new(0, 0, 1, -28)
	costLbl.Size = UDim2.new(1, 0, 0, 22)
	costLbl.BackgroundTransparency = 1
	costLbl.Font = Enum.Font.GothamBold
	costLbl.Text = "Cost: $20"
	costLbl.TextColor3 = Color3.fromRGB(245, 196, 66)
	costLbl.TextSize = 15
	costLbl.Parent = rightPane
	osUpdateCostLabel = costLbl

	local feedback = Instance.new("TextLabel")
	feedback.AnchorPoint = Vector2.new(0, 1)
	feedback.Position = UDim2.new(0, 0, 1, 0)
	feedback.Size = UDim2.new(1, 0, 0, 22)
	feedback.BackgroundTransparency = 1
	feedback.Font = Enum.Font.GothamBold
	feedback.Text = ""
	feedback.TextSize = 13
	feedback.Visible = false
	feedback.Parent = rightPane
	osFeedbackLabel = feedback

	osPubPage = pub
	osGui = gui
end

local function buildWorldMonitorContent(gui: SurfaceGui)
	local root = Instance.new("TextButton")
	root.Name = "MonitorClickSurface"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.fromRGB(12, 20, 30)
	root.BackgroundTransparency = 0.08
	root.BorderSizePixel = 0
	root.Text = ""
	root.AutoButtonColor = false
	root.Parent = gui
	root.Activated:Connect(function()
		setOSOpen(true)
	end)

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 24)
	pad.PaddingBottom = UDim.new(0, 22)
	pad.PaddingLeft = UDim.new(0, 22)
	pad.PaddingRight = UDim.new(0, 22)
	pad.Parent = root

	local tLbl = Instance.new("TextLabel")
	tLbl.BackgroundTransparency = 1
	tLbl.Size = UDim2.new(1, 0, 0, 52)
	tLbl.Font = Enum.Font.GothamBlack
	tLbl.Text = "DEV OS"
	tLbl.TextColor3 = Color3.fromRGB(240, 246, 255)
	tLbl.TextScaled = true
	tLbl.Parent = root
	worldTitleLabel = tLbl

	local cLbl = Instance.new("TextLabel")
	cLbl.BackgroundTransparency = 1
	cLbl.Position = UDim2.fromOffset(0, 74)
	cLbl.Size = UDim2.new(1, 0, 0, 148)
	cLbl.Font = Enum.Font.GothamBlack
	cLbl.Text = "0"
	cLbl.TextColor3 = Color3.fromRGB(115, 245, 155)
	cLbl.TextScaled = true
	cLbl.Parent = root
	worldCountLabel = cLbl

	local capLbl = Instance.new("TextLabel")
	capLbl.BackgroundTransparency = 1
	capLbl.Position = UDim2.fromOffset(0, 226)
	capLbl.Size = UDim2.new(1, 0, 0, 30)
	capLbl.Font = Enum.Font.GothamBold
	capLbl.Text = "PLAYERS ONLINE"
	capLbl.TextColor3 = Color3.fromRGB(150, 172, 200)
	capLbl.TextScaled = true
	capLbl.Parent = root
	worldCaptionLabel = capLbl

	local hint = Instance.new("TextLabel")
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.fromScale(0.5, 1)
	hint.Size = UDim2.new(0.84, 0, 0, 44)
	hint.BackgroundColor3 = Color3.fromRGB(46, 98, 168)
	hint.Font = Enum.Font.GothamBold
	hint.Text = "[E] Open PC OS"
	hint.TextColor3 = Color3.new(1, 1, 1)
	hint.TextScaled = true
	hint.Parent = root
	addCorner(hint, 10)
	worldHintLabel = hint
end

local function findScreenPart(computer: Model): BasePart?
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
	if mountedComputer == computer and surfaceGui and surfaceGui.Parent then
		return
	end

	unmountComputerScreen()

	local screenPart = findScreenPart(computer)
	if not screenPart then
		return
	end

	local gui = Instance.new("SurfaceGui")
	gui.Name = "ComputerMonitorGui"
	gui.Adornee = screenPart
	gui.Face = pickMonitorFace(screenPart, ownPlot)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(600, 380)
	gui.LightInfluence = 0
	gui.Brightness = 1.2
	gui.AlwaysOnTop = false
	gui.Active = true
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	buildWorldMonitorContent(gui)
	surfaceGui = gui
	mountedComputer = computer

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "UseComputerPrompt"
	prompt.ActionText = "Open PC"
	prompt.ObjectText = "Developer Computer"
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

	buildDesktopOS()

	local remotes = Remotes.Get()
	remotes.HostingStateUpdated.OnClientEvent:Connect(function(snapshot: Types.HostingSnapshot)
		latestSnapshot = snapshot
		refreshUI()
	end)
	remotes.PlotStateUpdated.OnClientEvent:Connect(function()
		tryMountComputerScreen()
	end)

	task.spawn(function()
		local initial = remotes.GetHostingState:InvokeServer()
		if initial then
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

	UserInputService.InputBegan:Connect(function(input: InputObject)
		if isOSOpen and input.KeyCode == Enum.KeyCode.Escape then
			setOSOpen(false)
		end
	end)
end

return ComputerScreenController
