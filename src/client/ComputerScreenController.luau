--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local ObbyVersions = require(ReplicatedStorage.Shared.ObbyVersions)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)
local PlaytestController = require(script.Parent.PlaytestController)
local StudioBoard = require(script.Parent.StudioBoard)
local StudioSoftware = require(script.Parent.StudioSoftware)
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
local lastPreviewVersion = -1
local refreshUI: () -> ()

-- 3D obby course refs (all positions derived from these constants)
type RunnerSegment = {
	kind: "run" | "jump" | "ride" | "celebrate",
	duration: number,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	jumpH: number,
	stageNum: number,
}

type RunnerRig = {
	head: Part,
	torso: Part,
	leftArm: Part,
	rightArm: Part,
	leftLeg: Part,
	rightLeg: Part,
}

local SPAWN_X1 = ObbyCourse.SPAWN_X1
local MID_X0, MID_X1 = ObbyCourse.MID_X0, ObbyCourse.MID_X1
local FINISH_X0, FINISH_X1 = ObbyCourse.FINISH_X0, ObbyCourse.FINISH_X1
local UPPER_X0, UPPER_X1, UPPER_Y = ObbyCourse.UPPER_X0, ObbyCourse.UPPER_X1, ObbyCourse.UPPER_Y
local CROWN_X0, CROWN_Y = ObbyCourse.CROWN_X0, ObbyCourse.CROWN_Y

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
local previewTime = 0
local previewPicks: ObbyVersions.Picks = {}
local previewSegments: { RunnerSegment } = {}
local previewTotalDuration = 1
local previewWorld: WorldModel? = nil
local previewCamera: Camera? = nil
local previewCameraPos = Vector3.new(6, 7.5, 22)
local previewRunner: RunnerRig? = nil
local movingPart: Part? = nil
local laserPart: Part? = nil
local checkpointFlagPart: Part? = nil
local spinnerPart: Part? = nil
local crownPart: Part? = nil

local SIDE_FACES: { Enum.NormalId } = {
	Enum.NormalId.Front,
	Enum.NormalId.Back,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
}

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function stopPreviewAnimation()
	if previewAnimConn then
		previewAnimConn:Disconnect()
		previewAnimConn = nil
	end
end

local function buildRunnerRig(parent: Instance): RunnerRig
	local model = Instance.new("Model")
	model.Name = "ObbyRunner"
	model.Parent = parent

	local skin = Color3.fromRGB(240, 204, 96)
	local shirt = Color3.fromRGB(58, 118, 182)
	local pants = Color3.fromRGB(62, 72, 84)

	local function limb(name: string, size: Vector3, color: Color3): Part
		return ObbyCourse.MakePart(model, name, size, CFrame.identity, color)
	end

	return {
		head = limb("Head", Vector3.new(1.2, 1.2, 1.2), skin),
		torso = limb("Torso", Vector3.new(1.0, 2.0, 2.0), shirt),
		leftArm = limb("LeftArm", Vector3.new(0.85, 1.9, 0.85), skin),
		rightArm = limb("RightArm", Vector3.new(0.85, 1.9, 0.85), skin),
		leftLeg = limb("LeftLeg", Vector3.new(0.9, 2.0, 0.9), pants),
		rightLeg = limb("RightLeg", Vector3.new(0.9, 2.0, 0.9), pants),
	}
end

local function poseRunner(rig: RunnerRig, footX: number, footY: number, legSwing: number, celebrate: boolean)
	-- Runner faces +X; torso spans Z width
	local rootPos = Vector3.new(footX, footY, 0)
	rig.torso.CFrame = CFrame.new(rootPos + Vector3.new(0, 3.0, 0))
	rig.head.CFrame = CFrame.new(rootPos + Vector3.new(0, 4.6, 0))

	local legPivotL = CFrame.new(rootPos + Vector3.new(0, 2.0, -0.5)) * CFrame.Angles(0, 0, legSwing)
	rig.leftLeg.CFrame = legPivotL * CFrame.new(0, -1.0, 0)
	local legPivotR = CFrame.new(rootPos + Vector3.new(0, 2.0, 0.5)) * CFrame.Angles(0, 0, -legSwing)
	rig.rightLeg.CFrame = legPivotR * CFrame.new(0, -1.0, 0)

	local armAngleL = if celebrate then math.rad(155) else -legSwing
	local armAngleR = if celebrate then math.rad(155) else legSwing
	local armPivotL = CFrame.new(rootPos + Vector3.new(0, 3.85, -1.42)) * CFrame.Angles(0, 0, armAngleL)
	rig.leftArm.CFrame = armPivotL * CFrame.new(0, -0.8, 0)
	local armPivotR = CFrame.new(rootPos + Vector3.new(0, 3.85, 1.42)) * CFrame.Angles(0, 0, armAngleR)
	rig.rightArm.CFrame = armPivotR * CFrame.new(0, -0.8, 0)
end

local function rebuildCourse(picks: ObbyVersions.Picks)
	if not previewWorld then
		return
	end
	for _, child in previewWorld:GetChildren() do
		child:Destroy()
	end

	local course = ObbyCourse.Build(previewWorld, picks)
	movingPart = course.moving
	laserPart = course.laser
	checkpointFlagPart = course.checkpointFlag
	spinnerPart = course.spinner
	crownPart = course.crown
	previewPicks = picks

	local hasMoving = ObbyVersions.HasFeature(picks, "moving_platform")
	local hasLaser = ObbyVersions.HasFeature(picks, "laser_bar")
	local hasStairs = ObbyVersions.HasFeature(picks, "elevated_stairs")
	local hasSpinner = ObbyVersions.HasFeature(picks, "spinner_hazard")
	local hasCrown = ObbyVersions.HasFeature(picks, "crown_island")

	-- Build exact synchronized movement timeline from the platform edges
	local segs: { RunnerSegment } = {
		{ kind = "run", duration = 1.0, x0 = 1.5, y0 = 0, x1 = SPAWN_X1 - 0.8, y1 = 0, jumpH = 0, stageNum = 1 },
	}

	if hasMoving then
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = SPAWN_X1 - 0.8, y0 = 0, x1 = 10.6, y1 = 0, jumpH = 3.2, stageNum = 1 })
		table.insert(segs, { kind = "ride", duration = 0.85, x0 = 10.6, y0 = 0, x1 = 13.4, y1 = 0, jumpH = 0, stageNum = 2 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = 13.4, y0 = 0, x1 = MID_X0 + 1.0, y1 = 0, jumpH = 3.2, stageNum = 2 })
	else
		table.insert(segs, { kind = "jump", duration = 0.9, x0 = SPAWN_X1 - 0.8, y0 = 0, x1 = MID_X0 + 1.0, y1 = 0, jumpH = 4.6, stageNum = 2 })
	end

	-- Mid platform (hop cleanly over laser bar if unlocked)
	if hasLaser then
		table.insert(segs, { kind = "run", duration = 0.6, x0 = MID_X0 + 1.0, y0 = 0, x1 = 20.0, y1 = 0, jumpH = 0, stageNum = 2 })
		table.insert(segs, { kind = "jump", duration = 0.65, x0 = 20.0, y0 = 0, x1 = 25.0, y1 = 0, jumpH = 3.6, stageNum = 2 })
		table.insert(segs, { kind = "run", duration = 0.55, x0 = 25.0, y0 = 0, x1 = MID_X1 - 0.8, y1 = 0, jumpH = 0, stageNum = 2 })
	else
		table.insert(segs, { kind = "run", duration = 1.4, x0 = MID_X0 + 1.0, y0 = 0, x1 = MID_X1 - 0.8, y1 = 0, jumpH = 0, stageNum = 2 })
	end

	-- Jump Gap 2 -> Finish
	table.insert(segs, { kind = "jump", duration = 0.72, x0 = MID_X1 - 0.8, y0 = 0, x1 = FINISH_X0 + 1.2, y1 = 0, jumpH = 4.0, stageNum = 3 })

	-- Sky Wing Expansion (v1.6+)
	if hasStairs then
		table.insert(segs, { kind = "run", duration = 0.5, x0 = FINISH_X0 + 1.2, y0 = 0, x1 = FINISH_X1 - 0.8, y1 = 0, jumpH = 0, stageNum = 3 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = FINISH_X1 - 0.8, y0 = 0, x1 = 48, y1 = 2.5, jumpH = 3.2, stageNum = 4 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = 48, y0 = 2.5, x1 = 54, y1 = 5.0, jumpH = 3.2, stageNum = 4 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = 54, y0 = 5.0, x1 = 60, y1 = 7.5, jumpH = 3.2, stageNum = 4 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = 60, y0 = 7.5, x1 = UPPER_X0 + 1.5, y1 = UPPER_Y, jumpH = 2.8, stageNum = 4 })

		if hasSpinner then
			table.insert(segs, { kind = "jump", duration = 0.85, x0 = UPPER_X0 + 1.5, y0 = UPPER_Y, x1 = UPPER_X1 - 1.5, y1 = UPPER_Y, jumpH = 3.8, stageNum = 5 })
		else
			table.insert(segs, { kind = "run", duration = 0.9, x0 = UPPER_X0 + 1.5, y0 = UPPER_Y, x1 = UPPER_X1 - 1.5, y1 = UPPER_Y, jumpH = 0, stageNum = 5 })
		end

		if hasCrown then
			table.insert(segs, { kind = "jump", duration = 0.75, x0 = UPPER_X1 - 1.5, y0 = UPPER_Y, x1 = CROWN_X0 + 2.0, y1 = CROWN_Y, jumpH = 4.0, stageNum = 5 })
			table.insert(segs, { kind = "run", duration = 0.45, x0 = CROWN_X0 + 2.0, y0 = CROWN_Y, x1 = CROWN_X0 + 5.0, y1 = CROWN_Y, jumpH = 0, stageNum = 5 })
			table.insert(segs, { kind = "celebrate", duration = 1.1, x0 = CROWN_X0 + 5.0, y0 = CROWN_Y, x1 = CROWN_X0 + 5.0, y1 = CROWN_Y, jumpH = 0, stageNum = 5 })
		else
			table.insert(segs, { kind = "celebrate", duration = 1.0, x0 = UPPER_X1 - 1.5, y0 = UPPER_Y, x1 = UPPER_X1 - 1.5, y1 = UPPER_Y, jumpH = 0, stageNum = 5 })
		end
	else
		table.insert(segs, { kind = "run", duration = 0.45, x0 = FINISH_X0 + 1.2, y0 = 0, x1 = FINISH_X0 + 4.4, y1 = 0, jumpH = 0, stageNum = 3 })
		table.insert(segs, { kind = "celebrate", duration = 1.0, x0 = FINISH_X0 + 4.4, y0 = 0, x1 = FINISH_X0 + 4.4, y1 = 0, jumpH = 0, stageNum = 3 })
	end

	previewSegments = segs
	local total = 0
	for _, seg in segs do
		total += seg.duration
	end
	previewTotalDuration = math.max(1, total)
	previewRunner = buildRunnerRig(previewWorld)
	previewTime = 0
	previewCameraPos = Vector3.new(6, 7.5, 22)
end

local function startPreviewAnimation()
	stopPreviewAnimation()
	previewAnimConn = RunService.RenderStepped:Connect(function(dt: number)
		if not isOSOpen or not previewRunner or not previewCamera then
			return
		end

		local speedMult = if ObbyVersions.HasFeature(previewPicks, "speed_pad") then 1.22 else 1.0
		previewTime = (previewTime + dt * speedMult) % previewTotalDuration

		local elapsed = previewTime
		local activeSeg: RunnerSegment = previewSegments[1]
		local localT = 0
		for _, seg in previewSegments do
			if elapsed <= seg.duration then
				activeSeg = seg
				localT = elapsed / seg.duration
				break
			end
			elapsed -= seg.duration
		end

		local x = lerp(activeSeg.x0, activeSeg.x1, localT)
		local y = lerp(activeSeg.y0, activeSeg.y1, localT)
		local celebrate = activeSeg.kind == "celebrate"
		local swing = 0

		if activeSeg.kind == "jump" then
			y += math.sin(localT * math.pi) * activeSeg.jumpH
			swing = math.rad(24)
		elseif activeSeg.kind == "run" then
			swing = math.sin(previewTime * 11) * math.rad(34)
		elseif celebrate then
			y += math.abs(math.sin(localT * math.pi * 3)) * 1.4
		end

		poseRunner(previewRunner, x, y, swing, celebrate)

		-- Moving platform stays directly beneath the runner during ride segments
		if movingPart then
			local mCenter = if activeSeg.kind == "ride"
				then x
				elseif x < 10.6 then 10.6
				else 13.4
			movingPart.CFrame = CFrame.new(mCenter, -0.7, 0)
		end

		-- Checkpoint flips green once runner passes x=27
		if checkpointFlagPart then
			checkpointFlagPart.Color = if x >= 27.0
				then Color3.fromRGB(64, 178, 92)
				else Color3.fromRGB(72, 128, 198)
		end

		-- Laser gently pulses
		if laserPart then
			laserPart.Transparency = 0.08 + 0.18 * (0.5 + 0.5 * math.sin(previewTime * 8))
		end

		-- Upper deck spinning bumper
		if spinnerPart then
			spinnerPart.CFrame = CFrame.new(69, UPPER_Y + 0.9, 0) * CFrame.Angles(0, previewTime * 2.2, 0)
		end

		-- Crown gently bobs and rotates
		if crownPart then
			crownPart.CFrame = CFrame.new(84, CROWN_Y + 3.0 + math.sin(previewTime * 3) * 0.45, 0)
				* CFrame.Angles(0, previewTime * 1.8, 0)
		end

		-- Smooth 3/4 following camera that pulls back slightly as course expands upward
		local extraDist = if ObbyVersions.HasFeature(previewPicks, "elevated_stairs") then 4.5 else 0
		local desiredPos = Vector3.new(x + 2.5, y + 7.5, 22 + extraDist)
		previewCameraPos = previewCameraPos:Lerp(desiredPos, math.min(1, dt * 6))
		previewCamera.CFrame = CFrame.lookAt(previewCameraPos, Vector3.new(x + 1.5, y + 2.4, 0))

		if photoRefs then
			if photoRefs.stageLabel.Visible then
				local totalStages = if ObbyVersions.HasFeature(previewPicks, "elevated_stairs") then 5 else 3
				photoRefs.stageLabel.Text = `Stage {math.min(totalStages, activeSeg.stageNum)} / {totalStages}`
			end
			photoRefs.clearLabel.Visible = celebrate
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
	if snapshot.queuedPlayers > 0 and snapshot.activePlayers >= snapshot.totalCapacity then
		return "Servers are full", "Add another one to let the line in.", Paper.RED
	end
	if not snapshot.hasPublishedGame then
		return "Ready to publish", "Name your obby and publish it.", Paper.MUTED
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
			worldTitleLabel.Text = `{snapshot.gameTitle} ({ObbyVersions.FormatVersion(snapshot.version)})`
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
		lastPreviewVersion = -1
		stopPreviewAnimation()
		return
	end
	if snapshot.version ~= lastPreviewVersion then
		lastPreviewVersion = snapshot.version
		rebuildCourse(snapshot.picks)
		if photoRefs then
			photoRefs.stageLabel.Visible = ObbyVersions.HasFeature(snapshot.picks, "mini_menu")
		end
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
		setFeedback(if label == "Update" then "On it!" else "It's live!", false)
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
	StudioBoard.SetOpen(open and not isOffice)
	StudioSoftware.SetOpen(open and isOffice)
	if computerPrompt then
		computerPrompt.Enabled = not open
	end
	refreshUI()
end

-- The shack's corkboard gives way to real software once the player owns the office.
local function useRightScreen()
	isOffice = localPlayer:GetAttribute(Config.ATTR_REBIRTH_LEVEL) == 1
	if isOSOpen then
		setOSOpen(false)
	end
	stopPreviewAnimation()
	local photo = if isOffice then softwarePhoto else boardPhoto
	photoRefs = photo
	previewWorld = if photo then photo.world else nil
	previewCamera = if photo then photo.camera else nil
	previewRunner = nil
	lastPreviewVersion = -1
end

local function buildScreens()
	local handlers: StudioBoard.Handlers = {
		close = function()
			setOSOpen(false)
		end,
		publish = function(title: string)
			invokeAction("Publish", function()
				return Remotes.Get().PublishGame:InvokeServer(title) :: Types.ActionResult
			end)
		end,
		play = function()
			local snapshot = latestSnapshot
			if not snapshot or not snapshot.hasPublishedGame or not snapshot.hasPoweredComputer then
				return
			end
			local started, problem = PlaytestController.Start(snapshot.picks, snapshot.gameTitle)
			if started then
				setOSOpen(false)
			elseif problem then
				setFeedback(problem, true)
			end
		end,
		pick = function(featureId: string)
			invokeAction("Update", function()
				return Remotes.Get().ReleaseUpdate:InvokeServer(featureId) :: Types.ActionResult
			end)
		end,
	}
	boardPhoto = StudioBoard.Build(handlers)
	softwarePhoto = StudioSoftware.Build(handlers)
	useRightScreen()
	localPlayer:GetAttributeChangedSignal(Config.ATTR_REBIRTH_LEVEL):Connect(useRightScreen)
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

	UserInputService.InputBegan:Connect(function(input: InputObject)
		if isOSOpen and input.KeyCode == Enum.KeyCode.Escape then
			setOSOpen(false)
		end
	end)
end

return ComputerScreenController
