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

-- Classic indie desktop palette (warm putty window, slate title bar, crisp borders)
local DESKTOP_BG = Color3.fromRGB(58, 92, 102)
local WINDOW_BG = Color3.fromRGB(234, 232, 226)
local PANEL_BG = Color3.fromRGB(247, 246, 242)
local INSET_BG = Color3.fromRGB(218, 215, 207)
local TITLE_BAR_BG = Color3.fromRGB(42, 66, 84)
local BORDER_DARK = Color3.fromRGB(78, 80, 82)
local BORDER_MID = Color3.fromRGB(154, 152, 145)
local INK_TEXT = Color3.fromRGB(34, 36, 40)
local MUTED_TEXT = Color3.fromRGB(98, 100, 104)
local GREEN_BTN = Color3.fromRGB(56, 134, 78)
local BLUE_BTN = Color3.fromRGB(52, 108, 168)
local RED_BTN = Color3.fromRGB(172, 66, 62)
local DISABLED_BTN = Color3.fromRGB(168, 166, 158)

-- Exact single-source-of-truth obby geometry (normalized 0..1 inside stage)
local TOP_Y = 0.75
local PLAT_H = 0.08
local SPAWN_X0, SPAWN_X1 = 0.04, 0.22
local MID_X0, MID_X1 = 0.42, 0.66
local FINISH_X0, FINISH_X1 = 0.78, 0.96
local MOVING_W = 0.12

-- 3D monitor refs
local mountedComputer: Model? = nil
local surfaceGui: SurfaceGui? = nil
local computerPrompt: ProximityPrompt? = nil
local worldTitleLabel: TextLabel? = nil
local worldCountLabel: TextLabel? = nil
local worldCaptionLabel: TextLabel? = nil
local worldHintLabel: TextLabel? = nil

-- Desktop OS refs
local osGui: ScreenGui? = nil
local modalBlocker: TextButton? = nil
local osCashLabel: TextLabel? = nil
local osPowerLabel: TextLabel? = nil
local osUnpubPage: Frame? = nil
local osPubPage: Frame? = nil
local osTitleInput: TextBox? = nil
local osUnpubStatus: TextLabel? = nil
local osPublishBtn: TextButton? = nil

local osGameTitleLabel: TextLabel? = nil
local osVersionLabel: TextLabel? = nil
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
local previewFeatureList: TextLabel? = nil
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

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function setFeedback(text: string, isError: boolean)
	feedbackToken += 1
	local token = feedbackToken
	feedbackText = text
	feedbackIsError = isError

	if osFeedbackLabel then
		osFeedbackLabel.Text = text
		osFeedbackLabel.TextColor3 = if isError then RED_BTN else GREEN_BTN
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

-- Every takeoff and landing coordinate comes directly from SPAWN_*, MID_*, FINISH_*, and MOVING_W
-- so the runner's feet never miss a platform or walk on air.
local function startPreviewAnimation()
	stopPreviewAnimation()
	previewAnimConn = RunService.RenderStepped:Connect(function(dt: number)
		if not isOSOpen or not runnerFrame or not (osPubPage and osPubPage.Visible) then
			return
		end

		local version = if latestSnapshot then latestSnapshot.version else 1
		local hasMoving = ObbyVersions.HasFeature(version, "moving_platform")
		local hasLaser = ObbyVersions.HasFeature(version, "laser_bar")
		local hasCheckpoint = ObbyVersions.HasFeature(version, "checkpoint_flag")
		local hasSpeed = ObbyVersions.HasFeature(version, "speed_pad")
		local hasMenu = ObbyVersions.HasFeature(version, "mini_menu")

		local speedMult = if hasSpeed then 1.18 else 1.0
		previewTime = (previewTime + dt * 0.22 * speedMult) % 1.0
		local t = previewTime

		local x = SPAWN_X0 + 0.04
		local y = TOP_Y
		local airborne = false
		local stageNum = 1

		-- Moving platform travels smoothly inside Gap 1 [0.23, 0.41]
		local movingCenterX = 0.32
		if t < 0.22 then
			-- Run across Spawn platform to right edge
			local u = t / 0.22
			x = lerp(SPAWN_X0 + 0.04, SPAWN_X1 - 0.02, u)
			y = TOP_Y
			movingCenterX = 0.28
		elseif hasMoving then
			if t < 0.32 then
				-- Jump onto left side of moving platform (center at 0.28)
				local u = (t - 0.22) / 0.10
				movingCenterX = 0.28
				x = lerp(SPAWN_X1 - 0.02, movingCenterX, u)
				y = TOP_Y - math.sin(u * math.pi) * 0.13
				airborne = true
			elseif t < 0.42 then
				-- Ride moving platform cleanly from 0.28 -> 0.36
				local u = (t - 0.32) / 0.10
				movingCenterX = lerp(0.28, 0.36, u)
				x = movingCenterX
				y = TOP_Y
				stageNum = 2
			elseif t < 0.50 then
				-- Jump from moving platform (at 0.36) onto Mid platform
				local u = (t - 0.42) / 0.08
				movingCenterX = 0.36
				x = lerp(movingCenterX, MID_X0 + 0.02, u)
				y = TOP_Y - math.sin(u * math.pi) * 0.13
				airborne = true
				stageNum = 2
			elseif t < 0.72 then
				-- Cross Mid platform (hopping over laser if unlocked)
				local u = (t - 0.50) / 0.22
				x = lerp(MID_X0 + 0.02, MID_X1 - 0.02, u)
				if hasLaser and u > 0.22 and u < 0.54 then
					local ju = (u - 0.22) / 0.32
					y = TOP_Y - math.sin(ju * math.pi) * 0.15
					airborne = true
				else
					y = TOP_Y
				end
				movingCenterX = lerp(0.36, 0.28, u)
				stageNum = 2
			elseif t < 0.84 then
				-- Jump from Mid platform onto Finish platform
				local u = (t - 0.72) / 0.12
				x = lerp(MID_X1 - 0.02, FINISH_X0 + 0.04, u)
				y = TOP_Y - math.sin(u * math.pi) * 0.16
				airborne = true
				movingCenterX = 0.28
				stageNum = 3
			else
				-- Run to center of Finish and hop in place
				local u = (t - 0.84) / 0.16
				x = lerp(FINISH_X0 + 0.04, FINISH_X0 + 0.11, math.min(1, u * 1.8))
				local hop = if u > 0.5 then math.abs(math.sin((u - 0.5) * math.pi * 4)) * 0.06 else 0
				y = TOP_Y - hop
				airborne = hop > 0.015
				movingCenterX = 0.28
				stageNum = 4
			end
		else
			-- Base course without moving platform: clean arc from Spawn straight to Mid
			if t < 0.42 then
				local u = (t - 0.22) / 0.20
				x = lerp(SPAWN_X1 - 0.02, MID_X0 + 0.02, u)
				y = TOP_Y - math.sin(u * math.pi) * 0.18
				airborne = true
				stageNum = 2
			elseif t < 0.70 then
				local u = (t - 0.42) / 0.28
				x = lerp(MID_X0 + 0.02, MID_X1 - 0.02, u)
				if hasLaser and u > 0.22 and u < 0.54 then
					local ju = (u - 0.22) / 0.32
					y = TOP_Y - math.sin(ju * math.pi) * 0.15
					airborne = true
				else
					y = TOP_Y
				end
				stageNum = 2
			elseif t < 0.84 then
				local u = (t - 0.70) / 0.14
				x = lerp(MID_X1 - 0.02, FINISH_X0 + 0.04, u)
				y = TOP_Y - math.sin(u * math.pi) * 0.16
				airborne = true
				stageNum = 3
			else
				local u = (t - 0.84) / 0.16
				x = lerp(FINISH_X0 + 0.04, FINISH_X0 + 0.11, math.min(1, u * 1.8))
				local hop = if u > 0.5 then math.abs(math.sin((u - 0.5) * math.pi * 4)) * 0.06 else 0
				y = TOP_Y - hop
				airborne = hop > 0.015
				stageNum = 4
			end
		end

		runnerFrame.Position = UDim2.fromScale(x, y)

		if leftLegFrame and rightLegFrame then
			local swing = if airborne then 18 else math.sin(t * 56) * 24
			leftLegFrame.Rotation = swing
			rightLegFrame.Rotation = -swing
		end

		if movingPlatformFrame and movingPlatformFrame.Visible then
			movingPlatformFrame.Position = UDim2.fromScale(movingCenterX - MOVING_W * 0.5, TOP_Y)
		end

		if laserBarFrame and laserBarFrame.Visible then
			local pulse = 0.5 + 0.5 * math.sin(t * math.pi * 8)
			laserBarFrame.BackgroundTransparency = pulse * 0.25
		end

		if checkpointFlag and checkpointGroup and checkpointGroup.Visible and hasCheckpoint then
			checkpointFlag.BackgroundColor3 = if x >= 0.585
				then Color3.fromRGB(64, 178, 92)
				else Color3.fromRGB(72, 128, 198)
		end

		if miniStageLabel and miniMenuBar and miniMenuBar.Visible and hasMenu then
			miniStageLabel.Text = `Stage {stageNum} / 4`
		end

		if celebrationBadge then
			celebrationBadge.Visible = t >= 0.88
		end
	end)
end

local function refreshObbyPreviewFeatures(version: number, isNewUpgrade: boolean)
	if not previewNewBadge or not previewFeatureList then
		return
	end

	if movingPlatformFrame then
		movingPlatformFrame.Visible = ObbyVersions.HasFeature(version, "moving_platform")
	end
	if laserBarFrame then
		laserBarFrame.Visible = ObbyVersions.HasFeature(version, "laser_bar")
	end
	if checkpointGroup then
		checkpointGroup.Visible = ObbyVersions.HasFeature(version, "checkpoint_flag")
	end
	if miniMenuBar then
		miniMenuBar.Visible = ObbyVersions.HasFeature(version, "mini_menu")
	end
	if speedPadFrame then
		speedPadFrame.Visible = ObbyVersions.HasFeature(version, "speed_pad")
	end

	local latestFeature = ObbyVersions.GetFeatureForVersion(version)
	local prefix = if isNewUpgrade then "New in" else "Latest:"
	previewNewBadge.Text = ` {prefix} {ObbyVersions.FormatVersion(version)} — {latestFeature.name} `

	local names: { string } = {}
	for _, feature in ObbyVersions.GetUnlockedFeatures(version) do
		table.insert(names, feature.name)
	end
	previewFeatureList.Text = `Included: {table.concat(names, "  •  ")}`
end

local function refreshUI()
	local snapshot = latestSnapshot

	-- 3D physical monitor (simple readable readout)
	if worldTitleLabel and worldCountLabel and worldCaptionLabel and worldHintLabel then
		if not snapshot or not snapshot.hasPublishedGame then
			worldTitleLabel.Text = "Studio PC"
			worldCountLabel.Text = if snapshot and snapshot.hasPoweredComputer then "Ready" else "No Power"
			worldCountLabel.TextColor3 = if snapshot and snapshot.hasPoweredComputer
				then Color3.fromRGB(130, 224, 152)
				else Color3.fromRGB(238, 168, 118)
			worldCaptionLabel.Text = "Game not published"
			worldHintLabel.Text = "Press E to open"
		else
			worldTitleLabel.Text = `{snapshot.gameTitle} ({ObbyVersions.FormatVersion(snapshot.version)})`
			worldCountLabel.Text = tostring(snapshot.activePlayers)
			worldCountLabel.TextColor3 = if snapshot.activePlayers > 0
				then Color3.fromRGB(130, 224, 152)
				else Color3.fromRGB(224, 228, 232)
			worldCaptionLabel.Text = if snapshot.activePlayers == 1 then "player online" else "players online"
			worldHintLabel.Text = "Press E to open"
		end
	end

	if osCashLabel then
		osCashLabel.Text = if snapshot then `${snapshot.cash}` else "$0"
	end
	if osPowerLabel then
		local powered = snapshot ~= nil and snapshot.hasPoweredComputer
		osPowerLabel.Text = if powered then "Power: OK" else "Power: OFF"
		osPowerLabel.TextColor3 = if powered
			then Color3.fromRGB(154, 232, 168)
			else Color3.fromRGB(245, 178, 154)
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
				osUnpubStatus.Text = "Your starter obby is ready. Name it and publish."
				osUnpubStatus.TextColor3 = GREEN_BTN
				osPublishBtn.Text = if actionBusy then "Publishing..." else "Publish Game"
				osPublishBtn.BackgroundColor3 = GREEN_BTN
				osPublishBtn.Active = not actionBusy
			else
				osUnpubStatus.Text = "Connect power to your computer before publishing."
				osUnpubStatus.TextColor3 = RED_BTN
				osPublishBtn.Text = "No Power"
				osPublishBtn.BackgroundColor3 = DISABLED_BTN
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
	if osVersionLabel then
		osVersionLabel.Text = `Version {ObbyVersions.FormatVersion(snapshot.version)}  (Live)`
	end
	if osStatPlayers then
		osStatPlayers.Text = tostring(snapshot.activePlayers)
	end
	if osStatQueue then
		osStatQueue.Text = if snapshot.isViral
			then `{snapshot.queuedPlayers} (viral)`
			else tostring(snapshot.queuedPlayers)
	end
	if osStatIncome then
		osStatIncome.Text = `${snapshot.cashPerTick}/s`
	end
	if osStatServers then
		osStatServers.Text = if snapshot.onlineServers > 0
			then `{snapshot.onlineServers} ({snapshot.totalCapacity} slots)`
			else "0 (wire Ethernet)"
	end

	local nextFeature = ObbyVersions.GetNextFeature(snapshot.version)
	local canUpdate = not actionBusy and snapshot.hasPoweredComputer and snapshot.cash >= snapshot.updateCost
	if osUpdateBtn then
		osUpdateBtn.Text = if actionBusy then "Updating..." else "Update Game"
		osUpdateBtn.Active = canUpdate
		osUpdateBtn.BackgroundColor3 = if canUpdate then BLUE_BTN else DISABLED_BTN
	end
	if osUpdateCostLabel then
		osUpdateCostLabel.Text = `${snapshot.updateCost}`
		osUpdateCostLabel.TextColor3 = if snapshot.cash >= snapshot.updateCost then INK_TEXT else RED_BTN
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
		setFeedback(`{label} saved.`, false)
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

local function makeStatRow(parent: Frame, labelText: string, order: number): TextLabel
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 28)
	row.BackgroundColor3 = if order % 2 == 0 then WINDOW_BG else PANEL_BG
	row.BorderSizePixel = 0
	row.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Position = UDim2.fromOffset(10, 0)
	lbl.Size = UDim2.new(0.5, -10, 1, 0)
	lbl.Font = Enum.Font.SourceSansSemibold
	lbl.Text = labelText
	lbl.TextColor3 = MUTED_TEXT
	lbl.TextSize = 16
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = row

	local val = Instance.new("TextLabel")
	val.BackgroundTransparency = 1
	val.AnchorPoint = Vector2.new(1, 0)
	val.Position = UDim2.new(1, -10, 0, 0)
	val.Size = UDim2.new(0.5, -10, 1, 0)
	val.Font = Enum.Font.SourceSansBold
	val.Text = "0"
	val.TextColor3 = INK_TEXT
	val.TextSize = 16
	val.TextXAlignment = Enum.TextXAlignment.Right
	val.Parent = row

	return val
end

local function buildObbyPreviewStage(parent: Frame)
	local stageBorder = Instance.new("Frame")
	stageBorder.Size = UDim2.new(1, 0, 1, -28)
	stageBorder.BackgroundColor3 = BORDER_DARK
	stageBorder.BorderSizePixel = 0
	stageBorder.Parent = parent

	local stage = Instance.new("Frame")
	stage.Name = "ObbyStage"
	stage.Position = UDim2.fromOffset(2, 2)
	stage.Size = UDim2.new(1, -4, 1, -4)
	stage.BackgroundColor3 = Color3.fromRGB(132, 186, 224)
	stage.BorderSizePixel = 0
	stage.ClipsDescendants = true
	stage.Parent = stageBorder

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(112, 168, 212)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(204, 228, 244)),
	})
	grad.Rotation = 90
	grad.Parent = stage

	-- Simple clouds
	for _, spec in { { 0.12, 0.16, 0.15, 0.08 }, { 0.56, 0.11, 0.18, 0.09 }, { 0.80, 0.24, 0.13, 0.07 } } do
		local cloud = Instance.new("Frame")
		cloud.Position = UDim2.fromScale(spec[1], spec[2])
		cloud.Size = UDim2.fromScale(spec[3], spec[4])
		cloud.BackgroundColor3 = Color3.fromRGB(246, 248, 250)
		cloud.BackgroundTransparency = 0.25
		cloud.BorderSizePixel = 0
		cloud.Parent = stage
		addCorner(cloud, 18)
	end

	local function addPlatform(name: string, x: number, y: number, w: number, h: number, color: Color3): Frame
		local plat = Instance.new("Frame")
		plat.Name = name
		plat.Position = UDim2.fromScale(x, y)
		plat.Size = UDim2.fromScale(w, h)
		plat.BackgroundColor3 = color
		plat.BorderSizePixel = 0
		plat.Parent = stage
		addStroke(plat, Color3.fromRGB(48, 52, 58), 1)
		return plat
	end

	local spawnPlat = addPlatform("SpawnPlatform", SPAWN_X0, TOP_Y, SPAWN_X1 - SPAWN_X0, PLAT_H, Color3.fromRGB(130, 134, 140))
	local spawnTop = Instance.new("Frame")
	spawnTop.Size = UDim2.new(1, 0, 0, 5)
	spawnTop.BackgroundColor3 = Color3.fromRGB(88, 178, 108)
	spawnTop.BorderSizePixel = 0
	spawnTop.Parent = spawnPlat

	addPlatform("MidPlatform", MID_X0, TOP_Y, MID_X1 - MID_X0, PLAT_H, Color3.fromRGB(196, 128, 76))
	addPlatform("FinishPlatform", FINISH_X0, TOP_Y, FINISH_X1 - FINISH_X0, PLAT_H, Color3.fromRGB(82, 162, 104))

	-- v1.1: Moving Platform (travels cleanly across Gap 1)
	local moving = addPlatform("MovingPlatform", 0.22, TOP_Y, MOVING_W, 0.055, Color3.fromRGB(218, 176, 62))
	moving.Visible = false
	movingPlatformFrame = moving

	-- v1.2: Laser hazard block sitting solidly on Mid platform at x=0.50
	local laser = Instance.new("Frame")
	laser.Name = "LaserSweeper"
	laser.AnchorPoint = Vector2.new(0.5, 1)
	laser.Position = UDim2.fromScale(0.50, TOP_Y)
	laser.Size = UDim2.fromScale(0.022, 0.095)
	laser.BackgroundColor3 = Color3.fromRGB(214, 58, 58)
	laser.BorderSizePixel = 0
	laser.Visible = false
	laser.Parent = stage
	addStroke(laser, Color3.fromRGB(120, 26, 26), 1)
	laserBarFrame = laser

	-- v1.3: Checkpoint Flag on Mid platform at x=0.585
	local cpGroup = Instance.new("Frame")
	cpGroup.Name = "Checkpoint"
	cpGroup.AnchorPoint = Vector2.new(0.5, 1)
	cpGroup.BackgroundTransparency = 1
	cpGroup.Position = UDim2.fromScale(0.585, TOP_Y)
	cpGroup.Size = UDim2.fromScale(0.05, 0.17)
	cpGroup.Visible = false
	cpGroup.Parent = stage

	local pole = Instance.new("Frame")
	pole.Position = UDim2.fromScale(0.15, 0)
	pole.Size = UDim2.new(0, 3, 1, 0)
	pole.BackgroundColor3 = Color3.fromRGB(235, 236, 240)
	pole.BorderSizePixel = 0
	pole.Parent = cpGroup

	local flag = Instance.new("Frame")
	flag.Position = UDim2.fromOffset(3, 2)
	flag.Size = UDim2.fromScale(0.75, 0.34)
	flag.BackgroundColor3 = Color3.fromRGB(72, 128, 198)
	flag.BorderSizePixel = 0
	flag.Parent = cpGroup
	checkpointFlag = flag
	checkpointGroup = cpGroup

	-- v1.4: In-game mini stage counter inside preview
	local miniMenu = Instance.new("Frame")
	miniMenu.Name = "MiniMenu"
	miniMenu.AnchorPoint = Vector2.new(1, 0)
	miniMenu.Position = UDim2.new(1, -10, 0, 10)
	miniMenu.Size = UDim2.fromOffset(108, 26)
	miniMenu.BackgroundColor3 = WINDOW_BG
	miniMenu.BorderSizePixel = 0
	miniMenu.Visible = false
	miniMenu.Parent = stage
	addStroke(miniMenu, BORDER_DARK, 1)

	local stageLbl = Instance.new("TextLabel")
	stageLbl.BackgroundTransparency = 1
	stageLbl.Size = UDim2.fromScale(1, 1)
	stageLbl.Font = Enum.Font.SourceSansBold
	stageLbl.Text = "Stage 1 / 4"
	stageLbl.TextColor3 = INK_TEXT
	stageLbl.TextSize = 14
	stageLbl.Parent = miniMenu
	miniStageLabel = stageLbl
	miniMenuBar = miniMenu

	-- v1.5: Speed Boost Pad flush on right side of Mid platform
	local boost = addPlatform("SpeedPad", 0.60, TOP_Y - 0.015, 0.055, 0.02, Color3.fromRGB(66, 178, 214))
	boost.Visible = false
	speedPadFrame = boost

	-- Blocky Roblox runner (AnchorPoint 0.5, 1 so Position is exact foot contact point)
	local runner = Instance.new("Frame")
	runner.Name = "ObbyRunner"
	runner.AnchorPoint = Vector2.new(0.5, 1)
	runner.Position = UDim2.fromScale(0.10, TOP_Y)
	runner.Size = UDim2.fromOffset(26, 48)
	runner.BackgroundTransparency = 1
	runner.ZIndex = 4
	runner.Parent = stage

	local head = Instance.new("Frame")
	head.AnchorPoint = Vector2.new(0.5, 0)
	head.Position = UDim2.fromScale(0.5, 0)
	head.Size = UDim2.fromOffset(16, 16)
	head.BackgroundColor3 = Color3.fromRGB(238, 200, 88)
	head.BorderSizePixel = 0
	head.ZIndex = 5
	head.Parent = runner
	addStroke(head, Color3.fromRGB(82, 68, 34), 1)

	local torso = Instance.new("Frame")
	torso.AnchorPoint = Vector2.new(0.5, 0)
	torso.Position = UDim2.new(0.5, 0, 0, 17)
	torso.Size = UDim2.fromOffset(18, 16)
	torso.BackgroundColor3 = Color3.fromRGB(62, 118, 182)
	torso.BorderSizePixel = 0
	torso.ZIndex = 5
	torso.Parent = runner
	addStroke(torso, Color3.fromRGB(32, 56, 86), 1)

	local legL = Instance.new("Frame")
	legL.AnchorPoint = Vector2.new(0.5, 0)
	legL.Position = UDim2.new(0.32, 0, 0, 33)
	legL.Size = UDim2.fromOffset(7, 15)
	legL.BackgroundColor3 = Color3.fromRGB(68, 76, 88)
	legL.BorderSizePixel = 0
	legL.ZIndex = 4
	legL.Parent = runner

	local legR = Instance.new("Frame")
	legR.AnchorPoint = Vector2.new(0.5, 0)
	legR.Position = UDim2.new(0.68, 0, 0, 33)
	legR.Size = UDim2.fromOffset(7, 15)
	legR.BackgroundColor3 = Color3.fromRGB(52, 58, 68)
	legR.BorderSizePixel = 0
	legR.ZIndex = 4
	legR.Parent = runner

	runnerFrame = runner
	leftLegFrame = legL
	rightLegFrame = legR

	-- Simple finish text popup
	local win = Instance.new("TextLabel")
	win.AnchorPoint = Vector2.new(0.5, 1)
	win.Position = UDim2.fromScale(0.87, 0.56)
	win.Size = UDim2.fromOffset(76, 22)
	win.BackgroundColor3 = PANEL_BG
	win.Font = Enum.Font.SourceSansBold
	win.Text = "Finish!"
	win.TextColor3 = GREEN_BTN
	win.TextSize = 14
	win.Visible = false
	win.Parent = stage
	addStroke(win, BORDER_DARK, 1)
	celebrationBadge = win

	-- Plain callout tag in top-left corner of preview
	local newBadge = Instance.new("TextLabel")
	newBadge.Position = UDim2.fromOffset(10, 10)
	newBadge.AutomaticSize = Enum.AutomaticSize.X
	newBadge.Size = UDim2.fromOffset(0, 24)
	newBadge.BackgroundColor3 = PANEL_BG
	newBadge.Font = Enum.Font.SourceSansBold
	newBadge.Text = " Latest: v1.0 — Base Obby "
	newBadge.TextColor3 = INK_TEXT
	newBadge.TextSize = 14
	newBadge.Parent = stage
	addStroke(newBadge, BORDER_DARK, 1)
	previewNewBadge = newBadge

	-- Simple text line listing unlocked features under the stage
	local listLbl = Instance.new("TextLabel")
	listLbl.AnchorPoint = Vector2.new(0, 1)
	listLbl.Position = UDim2.fromScale(0, 1)
	listLbl.Size = UDim2.new(1, 0, 0, 22)
	listLbl.BackgroundTransparency = 1
	listLbl.Font = Enum.Font.SourceSans
	listLbl.Text = "Included: Base Obby"
	listLbl.TextColor3 = MUTED_TEXT
	listLbl.TextSize = 14
	listLbl.TextXAlignment = Enum.TextXAlignment.Left
	listLbl.TextTruncate = Enum.TextTruncate.AtEnd
	listLbl.Parent = parent
	previewFeatureList = listLbl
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

	-- Invisible Modal button unlocks mouse cursor cleanly in first-person
	local blocker = Instance.new("TextButton")
	blocker.Name = "MouseUnlockBlocker"
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.BackgroundColor3 = DESKTOP_BG
	blocker.Text = ""
	blocker.AutoButtonColor = false
	blocker.Modal = true
	blocker.Visible = false
	blocker.Parent = gui
	modalBlocker = blocker

	-- Full-screen classic desktop background
	local desktop = Instance.new("Frame")
	desktop.Name = "Desktop"
	desktop.Size = UDim2.fromScale(1, 1)
	desktop.BackgroundColor3 = DESKTOP_BG
	desktop.BorderSizePixel = 0
	desktop.Parent = gui

	-- Centered classic application window filling most of the screen
	local window = Instance.new("Frame")
	window.Name = "StudioWindow"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.new(0.5, 0, 0.5, -10)
	window.Size = UDim2.new(0.94, 0, 0.88, 0)
	window.BackgroundColor3 = WINDOW_BG
	window.BorderSizePixel = 0
	window.Parent = desktop
	addStroke(window, BORDER_DARK, 2)

	-- Classic title bar
	local titleBar = Instance.new("Frame")
	titleBar.Name = "TitleBar"
	titleBar.Size = UDim2.new(1, 0, 0, 38)
	titleBar.BackgroundColor3 = TITLE_BAR_BG
	titleBar.BorderSizePixel = 0
	titleBar.Parent = window

	local brand = Instance.new("TextLabel")
	brand.BackgroundTransparency = 1
	brand.Position = UDim2.fromOffset(14, 0)
	brand.Size = UDim2.fromOffset(220, 38)
	brand.Font = Enum.Font.SourceSansBold
	brand.Text = "Game Manager — Shack PC"
	brand.TextColor3 = Color3.fromRGB(246, 246, 244)
	brand.TextSize = 18
	brand.TextXAlignment = Enum.TextXAlignment.Left
	brand.Parent = titleBar

	local powerLbl = Instance.new("TextLabel")
	powerLbl.AnchorPoint = Vector2.new(1, 0.5)
	powerLbl.Position = UDim2.new(1, -182, 0.5, 0)
	powerLbl.Size = UDim2.fromOffset(92, 24)
	powerLbl.BackgroundTransparency = 1
	powerLbl.Font = Enum.Font.SourceSansSemibold
	powerLbl.Text = "Power: OK"
	powerLbl.TextColor3 = Color3.fromRGB(154, 232, 168)
	powerLbl.TextSize = 15
	powerLbl.Parent = titleBar
	osPowerLabel = powerLbl

	local cashLbl = Instance.new("TextLabel")
	cashLbl.AnchorPoint = Vector2.new(1, 0.5)
	cashLbl.Position = UDim2.new(1, -94, 0.5, 0)
	cashLbl.Size = UDim2.fromOffset(82, 24)
	cashLbl.BackgroundColor3 = Color3.fromRGB(30, 48, 62)
	cashLbl.Font = Enum.Font.SourceSansBold
	cashLbl.Text = "$0"
	cashLbl.TextColor3 = Color3.fromRGB(242, 238, 224)
	cashLbl.TextSize = 16
	cashLbl.Parent = titleBar
	osCashLabel = cashLbl

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -8, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(74, 26)
	closeBtn.BackgroundColor3 = RED_BTN
	closeBtn.Font = Enum.Font.SourceSansBold
	closeBtn.Text = "Close"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.TextSize = 15
	closeBtn.Parent = titleBar
	addStroke(closeBtn, Color3.fromRGB(98, 32, 30), 1)
	closeBtn.Activated:Connect(function()
		setOSOpen(false)
	end)

	-- Subtle bottom status strip
	local taskbar = Instance.new("Frame")
	taskbar.AnchorPoint = Vector2.new(0, 1)
	taskbar.Position = UDim2.fromScale(0, 1)
	taskbar.Size = UDim2.new(1, 0, 0, 28)
	taskbar.BackgroundColor3 = INSET_BG
	taskbar.BorderSizePixel = 0
	taskbar.Parent = desktop

	local escHint = Instance.new("TextLabel")
	escHint.BackgroundTransparency = 1
	escHint.Position = UDim2.fromOffset(14, 0)
	escHint.Size = UDim2.new(1, -28, 1, 0)
	escHint.Font = Enum.Font.SourceSans
	escHint.Text = "Press Esc or click Close to return to your shack."
	escHint.TextColor3 = INK_TEXT
	escHint.TextSize = 14
	escHint.TextXAlignment = Enum.TextXAlignment.Left
	escHint.Parent = taskbar

	-- Window content area
	local body = Instance.new("Frame")
	body.Position = UDim2.fromOffset(18, 54)
	body.Size = UDim2.new(1, -36, 1, -72)
	body.BackgroundTransparency = 1
	body.Parent = window

	-- UNPUBLISHED VIEW
	local unpub = Instance.new("Frame")
	unpub.Name = "UnpublishedPage"
	unpub.AnchorPoint = Vector2.new(0.5, 0.5)
	unpub.Position = UDim2.fromScale(0.5, 0.48)
	unpub.Size = UDim2.fromOffset(440, 250)
	unpub.BackgroundColor3 = PANEL_BG
	unpub.BorderSizePixel = 0
	unpub.Parent = body
	addStroke(unpub, BORDER_DARK, 1)

	local unpubTitle = Instance.new("TextLabel")
	unpubTitle.BackgroundTransparency = 1
	unpubTitle.Position = UDim2.fromOffset(22, 20)
	unpubTitle.Size = UDim2.new(1, -44, 0, 30)
	unpubTitle.Font = Enum.Font.SourceSansBold
	unpubTitle.Text = "Publish Your First Obby"
	unpubTitle.TextColor3 = INK_TEXT
	unpubTitle.TextSize = 24
	unpubTitle.TextXAlignment = Enum.TextXAlignment.Left
	unpubTitle.Parent = unpub

	local unpubStatus = Instance.new("TextLabel")
	unpubStatus.BackgroundTransparency = 1
	unpubStatus.Position = UDim2.fromOffset(22, 54)
	unpubStatus.Size = UDim2.new(1, -44, 0, 22)
	unpubStatus.Font = Enum.Font.SourceSans
	unpubStatus.Text = "Your starter obby is ready. Name it and publish."
	unpubStatus.TextColor3 = GREEN_BTN
	unpubStatus.TextSize = 16
	unpubStatus.TextXAlignment = Enum.TextXAlignment.Left
	unpubStatus.Parent = unpub
	osUnpubStatus = unpubStatus

	local inputLabel = Instance.new("TextLabel")
	inputLabel.BackgroundTransparency = 1
	inputLabel.Position = UDim2.fromOffset(22, 92)
	inputLabel.Size = UDim2.new(1, -44, 0, 20)
	inputLabel.Font = Enum.Font.SourceSansSemibold
	inputLabel.Text = "Game Title"
	inputLabel.TextColor3 = INK_TEXT
	inputLabel.TextSize = 15
	inputLabel.TextXAlignment = Enum.TextXAlignment.Left
	inputLabel.Parent = unpub

	local titleInput = Instance.new("TextBox")
	titleInput.Position = UDim2.fromOffset(22, 114)
	titleInput.Size = UDim2.new(1, -44, 0, 38)
	titleInput.BackgroundColor3 = Color3.new(1, 1, 1)
	titleInput.Font = Enum.Font.SourceSansSemibold
	titleInput.Text = Config.DEFAULT_GAME_TITLE
	titleInput.PlaceholderText = "Enter game name..."
	titleInput.TextColor3 = INK_TEXT
	titleInput.TextSize = 18
	titleInput.ClearTextOnFocus = false
	titleInput.Parent = unpub
	addStroke(titleInput, BORDER_DARK, 1)
	osTitleInput = titleInput

	local publishBtn = Instance.new("TextButton")
	publishBtn.Name = "PublishButton"
	publishBtn.Position = UDim2.fromOffset(22, 174)
	publishBtn.Size = UDim2.new(1, -44, 0, 48)
	publishBtn.BackgroundColor3 = GREEN_BTN
	publishBtn.Font = Enum.Font.SourceSansBold
	publishBtn.Text = "Publish Game"
	publishBtn.TextColor3 = Color3.new(1, 1, 1)
	publishBtn.TextSize = 20
	publishBtn.Parent = unpub
	addStroke(publishBtn, Color3.fromRGB(32, 82, 46), 1)
	publishBtn.Activated:Connect(function()
		local chosenTitle = if osTitleInput then osTitleInput.Text else Config.DEFAULT_GAME_TITLE
		invokeAction("Publish", function()
			return Remotes.Get().PublishGame:InvokeServer(chosenTitle) :: Types.ActionResult
		end)
	end)
	osPublishBtn = publishBtn
	osUnpubPage = unpub

	-- PUBLISHED VIEW (Left: Animated Obby Preview, Right: Clean Stats + Single Update Game)
	local pub = Instance.new("Frame")
	pub.Name = "PublishedPage"
	pub.Size = UDim2.fromScale(1, 1)
	pub.BackgroundTransparency = 1
	pub.Visible = false
	pub.Parent = body

	local leftPane = Instance.new("Frame")
	leftPane.Name = "PreviewPane"
	leftPane.Size = UDim2.new(0.60, -10, 1, 0)
	leftPane.BackgroundTransparency = 1
	leftPane.Parent = pub
	buildObbyPreviewStage(leftPane)

	local rightPane = Instance.new("Frame")
	rightPane.Name = "ControlPane"
	rightPane.AnchorPoint = Vector2.new(1, 0)
	rightPane.Position = UDim2.fromScale(1, 0)
	rightPane.Size = UDim2.new(0.40, -10, 1, 0)
	rightPane.BackgroundColor3 = PANEL_BG
	rightPane.BorderSizePixel = 0
	rightPane.Parent = pub
	addStroke(rightPane, BORDER_DARK, 1)

	local rPad = Instance.new("UIPadding")
	rPad.PaddingTop = UDim.new(0, 18)
	rPad.PaddingBottom = UDim.new(0, 18)
	rPad.PaddingLeft = UDim.new(0, 18)
	rPad.PaddingRight = UDim.new(0, 18)
	rPad.Parent = rightPane

	local gTitle = Instance.new("TextLabel")
	gTitle.BackgroundTransparency = 1
	gTitle.Size = UDim2.new(1, 0, 0, 32)
	gTitle.Font = Enum.Font.SourceSansBold
	gTitle.Text = Config.DEFAULT_GAME_TITLE
	gTitle.TextColor3 = INK_TEXT
	gTitle.TextSize = 26
	gTitle.TextXAlignment = Enum.TextXAlignment.Left
	gTitle.TextTruncate = Enum.TextTruncate.AtEnd
	gTitle.Parent = rightPane
	osGameTitleLabel = gTitle

	local vLabel = Instance.new("TextLabel")
	vLabel.BackgroundTransparency = 1
	vLabel.Position = UDim2.fromOffset(0, 32)
	vLabel.Size = UDim2.new(1, 0, 0, 20)
	vLabel.Font = Enum.Font.SourceSans
	vLabel.Text = "Version v1.0  (Live)"
	vLabel.TextColor3 = MUTED_TEXT
	vLabel.TextSize = 15
	vLabel.TextXAlignment = Enum.TextXAlignment.Left
	vLabel.Parent = rightPane
	osVersionLabel = vLabel

	-- Clean flat table for live numbers (no pill soup!)
	local statsTable = Instance.new("Frame")
	statsTable.Position = UDim2.fromOffset(0, 64)
	statsTable.Size = UDim2.new(1, 0, 0, 114)
	statsTable.BackgroundColor3 = WINDOW_BG
	statsTable.BorderSizePixel = 0
	statsTable.Parent = rightPane
	addStroke(statsTable, BORDER_MID, 1)

	local tableLayout = Instance.new("UIListLayout")
	tableLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tableLayout.Parent = statsTable

	osStatPlayers = makeStatRow(statsTable, "Active players", 1)
	osStatQueue = makeStatRow(statsTable, "Waiting queue", 2)
	osStatIncome = makeStatRow(statsTable, "Revenue", 3)
	osStatServers = makeStatRow(statsTable, "Servers online", 4)

	-- Single Update Game button + cost directly below
	local nextLbl = Instance.new("TextLabel")
	nextLbl.BackgroundTransparency = 1
	nextLbl.AnchorPoint = Vector2.new(0, 1)
	nextLbl.Position = UDim2.new(0, 0, 1, -110)
	nextLbl.Size = UDim2.new(1, 0, 0, 42)
	nextLbl.Font = Enum.Font.SourceSans
	nextLbl.Text = "Next (v1.1): Moving Platform"
	nextLbl.TextColor3 = MUTED_TEXT
	nextLbl.TextSize = 15
	nextLbl.TextWrapped = true
	nextLbl.TextXAlignment = Enum.TextXAlignment.Left
	nextLbl.Parent = rightPane
	osNextFeatureLabel = nextLbl

	local updateBtn = Instance.new("TextButton")
	updateBtn.Name = "UpdateGameButton"
	updateBtn.AnchorPoint = Vector2.new(0, 1)
	updateBtn.Position = UDim2.new(0, 0, 1, -54)
	updateBtn.Size = UDim2.new(1, 0, 0, 48)
	updateBtn.BackgroundColor3 = BLUE_BTN
	updateBtn.Font = Enum.Font.SourceSansBold
	updateBtn.Text = "Update Game"
	updateBtn.TextColor3 = Color3.new(1, 1, 1)
	updateBtn.TextSize = 20
	updateBtn.Parent = rightPane
	addStroke(updateBtn, Color3.fromRGB(28, 62, 98), 1)
	updateBtn.Activated:Connect(function()
		invokeAction("Update", function()
			return Remotes.Get().ReleaseUpdate:InvokeServer() :: Types.ActionResult
		end)
	end)
	osUpdateBtn = updateBtn

	local costLbl = Instance.new("TextLabel")
	costLbl.Name = "UpdateCost"
	costLbl.AnchorPoint = Vector2.new(0, 1)
	costLbl.Position = UDim2.new(0, 0, 1, -24)
	costLbl.Size = UDim2.new(1, 0, 0, 22)
	costLbl.BackgroundTransparency = 1
	costLbl.Font = Enum.Font.SourceSansBold
	costLbl.Text = "$20"
	costLbl.TextColor3 = INK_TEXT
	costLbl.TextSize = 18
	costLbl.Parent = rightPane
	osUpdateCostLabel = costLbl

	local feedback = Instance.new("TextLabel")
	feedback.AnchorPoint = Vector2.new(0, 1)
	feedback.Position = UDim2.new(0, 0, 1, 0)
	feedback.Size = UDim2.new(1, 0, 0, 20)
	feedback.BackgroundTransparency = 1
	feedback.Font = Enum.Font.SourceSansSemibold
	feedback.Text = ""
	feedback.TextSize = 15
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
	root.BackgroundColor3 = Color3.fromRGB(24, 38, 48)
	root.BackgroundTransparency = 0.08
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
	tLbl.Font = Enum.Font.SourceSansBold
	tLbl.Text = "Studio PC"
	tLbl.TextColor3 = Color3.fromRGB(238, 242, 244)
	tLbl.TextScaled = true
	tLbl.Parent = root
	worldTitleLabel = tLbl

	local cLbl = Instance.new("TextLabel")
	cLbl.BackgroundTransparency = 1
	cLbl.Position = UDim2.fromOffset(0, 74)
	cLbl.Size = UDim2.new(1, 0, 0, 142)
	cLbl.Font = Enum.Font.SourceSansBold
	cLbl.Text = "0"
	cLbl.TextColor3 = Color3.fromRGB(130, 224, 152)
	cLbl.TextScaled = true
	cLbl.Parent = root
	worldCountLabel = cLbl

	local capLbl = Instance.new("TextLabel")
	capLbl.BackgroundTransparency = 1
	capLbl.Position = UDim2.fromOffset(0, 220)
	capLbl.Size = UDim2.new(1, 0, 0, 32)
	capLbl.Font = Enum.Font.SourceSans
	capLbl.Text = "players online"
	capLbl.TextColor3 = Color3.fromRGB(184, 198, 208)
	capLbl.TextScaled = true
	capLbl.Parent = root
	worldCaptionLabel = capLbl

	local hint = Instance.new("TextLabel")
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.fromScale(0.5, 1)
	hint.Size = UDim2.new(0.68, 0, 0, 40)
	hint.BackgroundColor3 = TITLE_BAR_BG
	hint.Font = Enum.Font.SourceSansSemibold
	hint.Text = "Press E to open"
	hint.TextColor3 = Color3.fromRGB(240, 244, 246)
	hint.TextScaled = true
	hint.Parent = root
	addStroke(hint, Color3.fromRGB(110, 134, 152), 1)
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
