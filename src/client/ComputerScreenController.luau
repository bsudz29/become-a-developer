--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local ObbyVersions = require(ReplicatedStorage.Shared.ObbyVersions)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local WiringController = require(script.Parent.WiringController)

local ComputerScreenController = {}

type DesktopPage = "Home" | "Games" | "Obby" | "Analytics"

local localPlayer = Players.LocalPlayer
local initialized = false
local latestSnapshot: Types.HostingSnapshot? = nil
local actionBusy = false
local isOSOpen = false
local activePage: DesktopPage = "Home"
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

local SPAWN_X0, SPAWN_X1 = 0, 8
local MID_X0, MID_X1 = 16, 30
local FINISH_X0, FINISH_X1 = 36, 44
local MOVING_W = 5
local UPPER_X0, UPPER_X1, UPPER_Y = 64, 74, 7.5
local CROWN_X0, CROWN_X1, CROWN_Y = 79, 89, 9.5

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
local osBackdrop: ScreenGui? = nil
local modalBlocker: TextButton? = nil
local osWindowBounds: UISizeConstraint? = nil
local osCashLabel: TextLabel? = nil
local osPowerLabel: TextLabel? = nil
local osPageTitle: TextLabel? = nil
local osBackButton: TextButton? = nil
local desktopPages: { [DesktopPage]: Frame } = {}
local obbyLibraryStatus: TextLabel? = nil
local analyticsLabels: {
	players: TextLabel,
	queue: TextLabel,
	income: TextLabel,
	status: TextLabel,
	detail: TextLabel,
}? = nil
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

-- 3D ViewportFrame preview refs
local previewAnimConn: RBXScriptConnection? = nil
local previewTime = 0
local previewCourseVersion = 1
local previewSegments: { RunnerSegment } = {}
local previewTotalDuration = 1
local previewViewport: ViewportFrame? = nil
local previewWorld: WorldModel? = nil
local previewCamera: Camera? = nil
local previewCameraPos = Vector3.new(6, 7.5, 22)
local previewRunner: RunnerRig? = nil
local movingPart: Part? = nil
local laserPart: Part? = nil
local checkpointFlagPart: Part? = nil
local spinnerPart: Part? = nil
local crownPart: Part? = nil
local previewNewBadge: TextLabel? = nil
local previewExpansionLabel: TextLabel? = nil
local previewFeatureList: TextLabel? = nil
local miniMenuBar: Frame? = nil
local miniStageLabel: TextLabel? = nil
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

local function makeCoursePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function makePlatform(parent: Instance, name: string, x0: number, x1: number, topY: number, color: Color3, depth: number?): Part
	local width = x1 - x0
	local height = 1.4
	return makeCoursePart(
		parent,
		name,
		Vector3.new(width, height, depth or 7),
		CFrame.new((x0 + x1) * 0.5, topY - height * 0.5, 0),
		color,
		Enum.Material.Plastic
	)
end

local function buildRunnerRig(parent: Instance): RunnerRig
	local model = Instance.new("Model")
	model.Name = "ObbyRunner"
	model.Parent = parent

	local skin = Color3.fromRGB(240, 204, 96)
	local shirt = Color3.fromRGB(58, 118, 182)
	local pants = Color3.fromRGB(62, 72, 84)

	local function limb(name: string, size: Vector3, color: Color3): Part
		return makeCoursePart(model, name, size, CFrame.identity, color, Enum.Material.SmoothPlastic)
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

local function rebuildCourseForVersion(version: number)
	if not previewWorld then
		return
	end
	for _, child in previewWorld:GetChildren() do
		child:Destroy()
	end

	movingPart = nil
	laserPart = nil
	checkpointFlagPart = nil
	spinnerPart = nil
	crownPart = nil
	previewCourseVersion = version

	local hasMoving = ObbyVersions.HasFeature(version, "moving_platform")
	local hasLaser = ObbyVersions.HasFeature(version, "laser_bar")
	local hasCheckpoint = ObbyVersions.HasFeature(version, "checkpoint_flag")
	local hasSpeed = ObbyVersions.HasFeature(version, "speed_pad")
	local hasStairs = ObbyVersions.HasFeature(version, "elevated_stairs")
	local hasSpinner = ObbyVersions.HasFeature(version, "spinner_hazard")
	local hasArch = ObbyVersions.HasFeature(version, "finish_arch")
	local hasCrown = ObbyVersions.HasFeature(version, "crown_island")

	-- Base platforms (always visible from v1.0)
	makePlatform(previewWorld, "SpawnPlat", SPAWN_X0, SPAWN_X1, 0, Color3.fromRGB(132, 138, 146))
	makeCoursePart(
		previewWorld,
		"SpawnTrim",
		Vector3.new(SPAWN_X1 - SPAWN_X0, 0.25, 7.1),
		CFrame.new((SPAWN_X0 + SPAWN_X1) * 0.5, 0.02, 0),
		Color3.fromRGB(82, 174, 104)
	)
	makePlatform(previewWorld, "MidPlat", MID_X0, MID_X1, 0, Color3.fromRGB(196, 128, 76))
	makePlatform(previewWorld, "FinishPlat", FINISH_X0, FINISH_X1, 0, Color3.fromRGB(82, 162, 104))

	-- Build exact synchronized movement timeline from the platform edges
	local segs: { RunnerSegment } = {
		{ kind = "run", duration = 1.0, x0 = 1.5, y0 = 0, x1 = SPAWN_X1 - 0.8, y1 = 0, jumpH = 0, stageNum = 1 },
	}

	if hasMoving then
		movingPart = makePlatform(previewWorld, "MovingPlat", 8.5, 8.5 + MOVING_W, 0, Color3.fromRGB(224, 182, 62), 6)
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = SPAWN_X1 - 0.8, y0 = 0, x1 = 10.6, y1 = 0, jumpH = 3.2, stageNum = 1 })
		table.insert(segs, { kind = "ride", duration = 0.85, x0 = 10.6, y0 = 0, x1 = 13.4, y1 = 0, jumpH = 0, stageNum = 2 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = 13.4, y0 = 0, x1 = MID_X0 + 1.0, y1 = 0, jumpH = 3.2, stageNum = 2 })
	else
		table.insert(segs, { kind = "jump", duration = 0.9, x0 = SPAWN_X1 - 0.8, y0 = 0, x1 = MID_X0 + 1.0, y1 = 0, jumpH = 4.6, stageNum = 2 })
	end

	-- Mid platform (hop cleanly over laser bar if unlocked)
	if hasLaser then
		laserPart = makeCoursePart(
			previewWorld,
			"LaserBar",
			Vector3.new(0.45, 0.45, 7.2),
			CFrame.new(22.5, 0.85, 0),
			Color3.fromRGB(224, 58, 58),
			Enum.Material.Neon
		)
		table.insert(segs, { kind = "run", duration = 0.6, x0 = MID_X0 + 1.0, y0 = 0, x1 = 20.0, y1 = 0, jumpH = 0, stageNum = 2 })
		table.insert(segs, { kind = "jump", duration = 0.65, x0 = 20.0, y0 = 0, x1 = 25.0, y1 = 0, jumpH = 3.6, stageNum = 2 })
		table.insert(segs, { kind = "run", duration = 0.55, x0 = 25.0, y0 = 0, x1 = MID_X1 - 0.8, y1 = 0, jumpH = 0, stageNum = 2 })
	else
		table.insert(segs, { kind = "run", duration = 1.4, x0 = MID_X0 + 1.0, y0 = 0, x1 = MID_X1 - 0.8, y1 = 0, jumpH = 0, stageNum = 2 })
	end

	if hasCheckpoint then
		makeCoursePart(
			previewWorld,
			"CheckpointPole",
			Vector3.new(0.32, 4.5, 0.32),
			CFrame.new(27.0, 2.25, -2.5),
			Color3.fromRGB(228, 232, 236)
		)
		checkpointFlagPart = makeCoursePart(
			previewWorld,
			"CheckpointFlag",
			Vector3.new(1.8, 1.1, 0.2),
			CFrame.new(27.9, 3.85, -2.5),
			Color3.fromRGB(72, 128, 198)
		)
	end

	if hasSpeed then
		makeCoursePart(
			previewWorld,
			"SpeedPad",
			Vector3.new(3.2, 0.18, 4.2),
			CFrame.new(27.8, 0.09, 0),
			Color3.fromRGB(64, 184, 218),
			Enum.Material.Neon
		)
	end

	-- Jump Gap 2 -> Finish
	table.insert(segs, { kind = "jump", duration = 0.72, x0 = MID_X1 - 0.8, y0 = 0, x1 = FINISH_X0 + 1.2, y1 = 0, jumpH = 4.0, stageNum = 3 })

	-- Sky Wing Expansion (v1.6+)
	if hasStairs then
		makePlatform(previewWorld, "Step1", 46, 50, 2.5, Color3.fromRGB(162, 196, 224), 6)
		makePlatform(previewWorld, "Step2", 52, 56, 5.0, Color3.fromRGB(142, 184, 222), 6)
		makePlatform(previewWorld, "Step3", 58, 62, 7.5, Color3.fromRGB(122, 172, 218), 6)
		makePlatform(previewWorld, "UpperDeck", UPPER_X0, UPPER_X1, UPPER_Y, Color3.fromRGB(98, 152, 198), 7)

		table.insert(segs, { kind = "run", duration = 0.5, x0 = FINISH_X0 + 1.2, y0 = 0, x1 = FINISH_X1 - 0.8, y1 = 0, jumpH = 0, stageNum = 3 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = FINISH_X1 - 0.8, y0 = 0, x1 = 48, y1 = 2.5, jumpH = 3.2, stageNum = 4 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = 48, y0 = 2.5, x1 = 54, y1 = 5.0, jumpH = 3.2, stageNum = 4 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = 54, y0 = 5.0, x1 = 60, y1 = 7.5, jumpH = 3.2, stageNum = 4 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = 60, y0 = 7.5, x1 = UPPER_X0 + 1.5, y1 = UPPER_Y, jumpH = 2.8, stageNum = 4 })

		if hasSpinner then
			spinnerPart = makeCoursePart(
				previewWorld,
				"SpinnerBar",
				Vector3.new(6.0, 0.5, 0.5),
				CFrame.new(69, UPPER_Y + 0.9, 0),
				Color3.fromRGB(232, 128, 48),
				Enum.Material.SmoothPlastic
			)
			table.insert(segs, { kind = "jump", duration = 0.85, x0 = UPPER_X0 + 1.5, y0 = UPPER_Y, x1 = UPPER_X1 - 1.5, y1 = UPPER_Y, jumpH = 3.8, stageNum = 5 })
		else
			table.insert(segs, { kind = "run", duration = 0.9, x0 = UPPER_X0 + 1.5, y0 = UPPER_Y, x1 = UPPER_X1 - 1.5, y1 = UPPER_Y, jumpH = 0, stageNum = 5 })
		end

		if hasArch then
			makeCoursePart(previewWorld, "ArchLeft", Vector3.new(0.7, 7.5, 0.7), CFrame.new(73, UPPER_Y + 3.75, -3.2), Color3.fromRGB(230, 232, 236))
			makeCoursePart(previewWorld, "ArchRight", Vector3.new(0.7, 7.5, 0.7), CFrame.new(73, UPPER_Y + 3.75, 3.2), Color3.fromRGB(230, 232, 236))
			makeCoursePart(previewWorld, "ArchTop", Vector3.new(0.8, 0.8, 7.2), CFrame.new(73, UPPER_Y + 7.4, 0), Color3.fromRGB(224, 182, 62))
		end

		if hasCrown then
			makePlatform(previewWorld, "CrownIsland", CROWN_X0, CROWN_X1, CROWN_Y, Color3.fromRGB(218, 176, 62), 7)
			crownPart = makeCoursePart(
				previewWorld,
				"CrownTrophy",
				Vector3.new(2.2, 1.4, 2.2),
				CFrame.new(84, CROWN_Y + 3.2, 0),
				Color3.fromRGB(245, 204, 68),
				Enum.Material.Metal
			)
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
		if not isOSOpen or not previewRunner or not previewCamera or not (osPubPage and osPubPage.Visible) then
			return
		end

		local speedMult = if ObbyVersions.HasFeature(previewCourseVersion, "speed_pad") then 1.22 else 1.0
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
		local extraDist = if ObbyVersions.HasFeature(previewCourseVersion, "elevated_stairs") then 4.5 else 0
		local desiredPos = Vector3.new(x + 2.5, y + 7.5, 22 + extraDist)
		previewCameraPos = previewCameraPos:Lerp(desiredPos, math.min(1, dt * 6))
		previewCamera.CFrame = CFrame.lookAt(previewCameraPos, Vector3.new(x + 1.5, y + 2.4, 0))

		if miniStageLabel and miniMenuBar and miniMenuBar.Visible then
			local totalStages = if ObbyVersions.HasFeature(previewCourseVersion, "elevated_stairs") then 5 else 3
			miniStageLabel.Text = `Stage {math.min(totalStages, activeSeg.stageNum)} / {totalStages}`
		end

		if celebrationBadge then
			celebrationBadge.Visible = celebrate
		end
	end)
end

local function refreshObbyPreviewFeatures(version: number, isNewUpgrade: boolean)
	rebuildCourseForVersion(version)

	if miniMenuBar then
		miniMenuBar.Visible = ObbyVersions.HasFeature(version, "mini_menu")
	end

	local latestFeature = ObbyVersions.GetFeatureForVersion(version)
	if previewNewBadge then
		local prefix = if isNewUpgrade then "Added in" else "Latest:"
		previewNewBadge.Text = ` {prefix} {ObbyVersions.FormatVersion(version)} — {latestFeature.name} `
	end
	if previewExpansionLabel then
		previewExpansionLabel.Text = ` Expansion: {latestFeature.expansion} `
	end
	if previewFeatureList then
		local names: { string } = {}
		for _, feature in ObbyVersions.GetUnlockedFeatures(version) do
			table.insert(names, feature.name)
		end
		previewFeatureList.Text = `Included: {table.concat(names, "  •  ")}`
	end
end

local function getHostingHealth(snapshot: Types.HostingSnapshot): (string, string, Color3)
	if not snapshot.hasPoweredComputer then
		return "Computer has no power", "Connect the PC to a power source.", RED_BTN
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
		return title, detail, RED_BTN
	end
	if snapshot.onlineServers == 0 then
		return "No servers online", "A server needs power and an Ethernet path to your PC.", RED_BTN
	end
	if snapshot.queuedPlayers > 0 and snapshot.activePlayers >= snapshot.totalCapacity then
		return "Servers are full", "Players in the queue are waiting for open slots.", Color3.fromRGB(136, 87, 35)
	end
	if not snapshot.hasPublishedGame then
		return "Ready to publish", "Open Games and select Obby to publish your first game.", MUTED_TEXT
	end
	return "No hosting issues", "Your game is online and ready to admit players.", GREEN_BTN
end

local function refreshAnalytics()
	local labels = analyticsLabels
	if activePage ~= "Analytics" or not labels then
		return
	end

	local snapshot = latestSnapshot
	if not snapshot then
		labels.players.Text = "—"
		labels.queue.Text = "—"
		labels.income.Text = "—"
		labels.status.Text = "Loading hosting data…"
		labels.status.TextColor3 = MUTED_TEXT
		labels.detail.Text = ""
		return
	end

	labels.players.Text = `{snapshot.activePlayers} / {snapshot.totalCapacity}`
	labels.queue.Text = tostring(snapshot.queuedPlayers)
	local rate = snapshot.cashPerTick / Config.HOSTING_TICK_SECONDS
	labels.income.Text = if rate % 1 == 0 then `${rate}/s` else string.format("$%.2f/s", rate)
	local status, detail, color = getHostingHealth(snapshot)
	labels.status.Text = status
	labels.status.TextColor3 = color
	labels.detail.Text = detail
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

	if obbyLibraryStatus then
		obbyLibraryStatus.Text = if snapshot and snapshot.hasPublishedGame then snapshot.gameTitle else "Unpublished"
	end
	refreshAnalytics()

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
		stopPreviewAnimation()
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
	local updateLeft = snapshot.updateSecondsLeft
	local needsRam = snapshot.version + 1 > snapshot.maxVersion
	local canUpdate = not actionBusy and not updateLeft and not needsRam and snapshot.hasPoweredComputer and snapshot.cash >= snapshot.updateCost
	if osUpdateBtn then
		osUpdateBtn.Text = if updateLeft then `Building update... {math.ceil(updateLeft)}s`
			elseif actionBusy then "Updating..."
			elseif needsRam then `Needs {BuildRules.GetRamForVersion(snapshot.version + 1)}`
			else "Update Game"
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

	if isOSOpen and activePage == "Obby" then
		if not previewAnimConn then
			startPreviewAnimation()
		end
	else
		stopPreviewAnimation()
	end
end

local function layoutDesktopHeader()
	local title = osPageTitle
	local titleBar = title and title.Parent
	if not title or not titleBar or not titleBar:IsA("Frame") then
		return
	end

	local left = if activePage == "Home" then 14 else 74
	local compact = titleBar.AbsoluteSize.X < 480
	title.Position = UDim2.fromOffset(left, 0)
	title.Size = UDim2.new(1, -left - (if compact then 184 else 282), 1, 0)
	title.Text = if activePage == "Home" then "Shack PC"
		elseif activePage == "Obby" then "Game Manager — Shack PC"
		else activePage
	if osPowerLabel then
		osPowerLabel.Visible = not compact
	end
end

local function setDesktopPage(page: DesktopPage)
	if activePage == "Obby" and page ~= "Obby" and osTitleInput then
		osTitleInput:ReleaseFocus()
	end
	activePage = page
	for name, frame in desktopPages do
		frame.Visible = name == page
	end
	if osWindowBounds then
		osWindowBounds.MaxSize = if page == "Obby" then Vector2.new(math.huge, math.huge) else Vector2.new(720, 360)
	end
	if osBackButton then
		osBackButton.Visible = page ~= "Home"
	end
	layoutDesktopHeader()
	refreshUI()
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

	if not open and osTitleInput then
		osTitleInput:ReleaseFocus()
	end
	if osGui then
		osGui.Enabled = open
	end
	if osBackdrop then
		osBackdrop.Enabled = open
	end
	if modalBlocker then
		-- GuiButton.Modal = true releases/restores first-person mouse lock cleanly via Roblox's CameraModule
		modalBlocker.Visible = open
	end
	if computerPrompt then
		computerPrompt.Enabled = not open
	end

	if open then
		setDesktopPage("Home")
	else
		stopPreviewAnimation()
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

local function makeDesktopPage(parent: Frame, name: DesktopPage): Frame
	local page = Instance.new("Frame")
	page.Name = name .. "Page"
	page.Size = UDim2.fromScale(1, 1)
	page.BackgroundTransparency = 1
	page.Visible = name == "Home"
	page.Parent = parent
	desktopPages[name] = page
	return page
end

local function makeAppSection(parent: Frame, maxWidth: number, height: number): Frame
	local section = Instance.new("Frame")
	section.AnchorPoint = Vector2.new(0.5, 0.5)
	section.Position = UDim2.fromScale(0.5, 0.5)
	section.Size = UDim2.new(1, 0, 0, height)
	section.BackgroundTransparency = 1
	section.Parent = parent

	local bounds = Instance.new("UISizeConstraint")
	bounds.MaxSize = Vector2.new(maxWidth, height)
	bounds.Parent = section
	return section
end

local function makeAppLabel(parent: GuiObject, text: string, textSize: number, bold: boolean): TextLabel
	local label = Instance.new("TextLabel")
	label.Text = text
	label.TextSize = textSize
	label.Font = if bold then Enum.Font.SourceSansBold else Enum.Font.SourceSans
	label.TextColor3 = if bold then INK_TEXT else MUTED_TEXT
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.BackgroundTransparency = 1
	label.Parent = parent
	return label
end

local function makeAppIcon(parent: GuiObject, name: string, color: Color3): Frame
	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.Size = UDim2.fromOffset(42, 42)
	icon.BackgroundColor3 = color
	icon.BorderSizePixel = 0
	icon.Parent = parent
	addCorner(icon, 5)

	local function mark(x: number, y: number, width: number, height: number): Frame
		local shape = Instance.new("Frame")
		shape.BackgroundColor3 = PANEL_BG
		shape.BorderSizePixel = 0
		shape.Position = UDim2.fromOffset(x, y)
		shape.Size = UDim2.fromOffset(width, height)
		shape.Parent = icon
		return shape
	end

	if name == "Games" then
		mark(9, 19, 14, 4)
		mark(14, 14, 4, 14)
		addCorner(mark(26, 16, 5, 5), 3)
		addCorner(mark(31, 22, 5, 5), 3)
	elseif name == "Analytics" then
		mark(10, 23, 5, 9)
		mark(18, 16, 5, 16)
		mark(26, 10, 5, 22)
	elseif name == "Shop" then
		local shackle = mark(15, 10, 12, 15)
		shackle.BackgroundTransparency = 1
		addCorner(shackle, 6)
		addStroke(shackle, PANEL_BG, 2)
		addCorner(mark(12, 20, 18, 12), 2)
	else
		mark(7, 28, 8, 3)
		mark(17, 22, 8, 3)
		mark(27, 16, 8, 3)
		addCorner(mark(29, 9, 4, 4), 2)
	end
	return icon
end

local function buildAppPages(body: Frame)
	local home = makeDesktopPage(body, "Home")
	local apps = makeAppSection(home, 620, 136)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = apps

	local function addTile(name: string, order: number, color: Color3, destination: DesktopPage?)
		local tile = Instance.new("TextButton")
		tile.Name = name .. "App"
		tile.LayoutOrder = order
		tile.Size = UDim2.new(1 / 3, -7, 1, 0)
		tile.Text = ""
		tile.BackgroundColor3 = if destination then PANEL_BG else INSET_BG
		tile.BorderSizePixel = 0
		tile.Interactable = destination ~= nil
		tile.Selectable = destination ~= nil
		tile.AutoButtonColor = destination ~= nil
		tile.Parent = apps
		addStroke(tile, BORDER_MID, 1)

		local icon = makeAppIcon(tile, name, color)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 22)

		local title = makeAppLabel(tile, name, 18, true)
		title.Position = UDim2.fromOffset(0, 74)
		title.Size = UDim2.new(1, 0, 0, 24)
		title.TextXAlignment = Enum.TextXAlignment.Center

		if destination then
			tile.Activated:Connect(function()
				setDesktopPage(destination)
			end)
		else
			local locked = makeAppLabel(tile, "Locked", 14, false)
			locked.Position = UDim2.fromOffset(0, 99)
			locked.Size = UDim2.new(1, 0, 0, 18)
			locked.TextXAlignment = Enum.TextXAlignment.Center
		end
	end

	addTile("Games", 1, BLUE_BTN, "Games")
	addTile("Analytics", 2, GREEN_BTN, "Analytics")
	addTile("Shop", 3, MUTED_TEXT, nil)

	local games = makeDesktopPage(body, "Games")
	local library = makeAppSection(games, 560, 116)
	local libraryTitle = makeAppLabel(library, "Unlocked games", 20, true)
	libraryTitle.Size = UDim2.new(1, 0, 0, 26)

	local obby = Instance.new("TextButton")
	obby.Name = "ObbyGame"
	obby.Position = UDim2.fromOffset(0, 34)
	obby.Size = UDim2.new(1, 0, 0, 72)
	obby.Text = ""
	obby.BackgroundColor3 = PANEL_BG
	obby.BorderSizePixel = 0
	obby.Parent = library
	addStroke(obby, BORDER_MID, 1)
	obby.Activated:Connect(function()
		setDesktopPage("Obby")
	end)

	local obbyIcon = makeAppIcon(obby, "Obby", GREEN_BTN)
	obbyIcon.Position = UDim2.fromOffset(14, 15)
	local obbyTitle = makeAppLabel(obby, "Obby", 20, true)
	obbyTitle.Position = UDim2.fromOffset(70, 11)
	obbyTitle.Size = UDim2.new(1, -104, 0, 25)
	local obbyStatus = makeAppLabel(obby, "Unpublished", 16, false)
	obbyStatus.Position = UDim2.fromOffset(70, 37)
	obbyStatus.Size = UDim2.new(1, -104, 0, 22)
	obbyStatus.TextTruncate = Enum.TextTruncate.AtEnd
	obbyLibraryStatus = obbyStatus
	local arrow = makeAppLabel(obby, "›", 24, true)
	arrow.Position = UDim2.new(1, -28, 0, 0)
	arrow.Size = UDim2.fromOffset(18, 72)

	local analytics = makeDesktopPage(body, "Analytics")
	local report = makeAppSection(analytics, 560, 192)
	local stats = Instance.new("Frame")
	stats.Size = UDim2.new(1, 0, 0, 84)
	stats.BackgroundColor3 = PANEL_BG
	stats.BorderSizePixel = 0
	stats.Parent = report
	addStroke(stats, BORDER_MID, 1)
	local statLayout = Instance.new("UIListLayout")
	statLayout.SortOrder = Enum.SortOrder.LayoutOrder
	statLayout.Parent = stats

	local health = Instance.new("Frame")
	health.Position = UDim2.fromOffset(0, 96)
	health.Size = UDim2.new(1, 0, 0, 96)
	health.BackgroundColor3 = PANEL_BG
	health.BorderSizePixel = 0
	health.Parent = report
	addStroke(health, BORDER_MID, 1)
	local healthHeading = makeAppLabel(health, "Hosting status", 15, false)
	healthHeading.Position = UDim2.fromOffset(12, 9)
	healthHeading.Size = UDim2.new(1, -24, 0, 20)
	local status = makeAppLabel(health, "", 20, true)
	status.Name = "HostingStatus"
	status.Position = UDim2.fromOffset(12, 29)
	status.Size = UDim2.new(1, -24, 0, 26)
	local detail = makeAppLabel(health, "", 16, false)
	detail.Position = UDim2.fromOffset(12, 57)
	detail.Size = UDim2.new(1, -24, 1, -65)
	detail.TextWrapped = true
	detail.TextYAlignment = Enum.TextYAlignment.Top
	analyticsLabels = {
		players = makeStatRow(stats, "Active players", 1),
		queue = makeStatRow(stats, "Waiting queue", 2),
		income = makeStatRow(stats, "Revenue / second", 3),
		status = status,
		detail = detail,
	}
end

local function buildObbyPreviewStage(parent: Frame)
	local stageBorder = Instance.new("Frame")
	stageBorder.Size = UDim2.new(1, 0, 1, -28)
	stageBorder.BackgroundColor3 = BORDER_DARK
	stageBorder.BorderSizePixel = 0
	stageBorder.Parent = parent

	local vp = Instance.new("ViewportFrame")
	vp.Name = "ObbyViewport"
	vp.Position = UDim2.fromOffset(2, 2)
	vp.Size = UDim2.new(1, -4, 1, -4)
	vp.BackgroundColor3 = Color3.fromRGB(134, 186, 224)
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(180, 192, 206)
	vp.LightColor = Color3.fromRGB(250, 244, 232)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.6)
	vp.Parent = stageBorder

	local world = Instance.new("WorldModel")
	world.Parent = vp

	local cam = Instance.new("Camera")
	cam.FieldOfView = 52
	cam.CFrame = CFrame.lookAt(Vector3.new(6, 7.5, 22), Vector3.new(6, 2.4, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam

	previewViewport = vp
	previewWorld = world
	previewCamera = cam

	-- Overlays inside viewport border
	local newBadge = Instance.new("TextLabel")
	newBadge.Position = UDim2.fromOffset(10, 10)
	newBadge.AutomaticSize = Enum.AutomaticSize.X
	newBadge.Size = UDim2.fromOffset(0, 24)
	newBadge.BackgroundColor3 = PANEL_BG
	newBadge.Font = Enum.Font.SourceSansBold
	newBadge.Text = " Latest: v1.0 — Base Obby "
	newBadge.TextColor3 = INK_TEXT
	newBadge.TextSize = 14
	newBadge.Parent = stageBorder
	addStroke(newBadge, BORDER_DARK, 1)
	previewNewBadge = newBadge

	local expLabel = Instance.new("TextLabel")
	expLabel.Position = UDim2.fromOffset(10, 38)
	expLabel.AutomaticSize = Enum.AutomaticSize.X
	expLabel.Size = UDim2.fromOffset(0, 20)
	expLabel.BackgroundColor3 = TITLE_BAR_BG
	expLabel.Font = Enum.Font.SourceSansSemibold
	expLabel.Text = " Expansion: Starter Course "
	expLabel.TextColor3 = Color3.fromRGB(240, 244, 246)
	expLabel.TextSize = 12
	expLabel.Parent = stageBorder
	previewExpansionLabel = expLabel

	local miniMenu = Instance.new("Frame")
	miniMenu.Name = "MiniMenu"
	miniMenu.AnchorPoint = Vector2.new(1, 0)
	miniMenu.Position = UDim2.new(1, -10, 0, 10)
	miniMenu.Size = UDim2.fromOffset(108, 24)
	miniMenu.BackgroundColor3 = WINDOW_BG
	miniMenu.BorderSizePixel = 0
	miniMenu.Visible = false
	miniMenu.Parent = stageBorder
	addStroke(miniMenu, BORDER_DARK, 1)

	local stageLbl = Instance.new("TextLabel")
	stageLbl.BackgroundTransparency = 1
	stageLbl.Size = UDim2.fromScale(1, 1)
	stageLbl.Font = Enum.Font.SourceSansBold
	stageLbl.Text = "Stage 1 / 3"
	stageLbl.TextColor3 = INK_TEXT
	stageLbl.TextSize = 13
	stageLbl.Parent = miniMenu
	miniStageLabel = stageLbl
	miniMenuBar = miniMenu

	local win = Instance.new("TextLabel")
	win.AnchorPoint = Vector2.new(0.5, 1)
	win.Position = UDim2.new(0.5, 0, 1, -12)
	win.Size = UDim2.fromOffset(88, 24)
	win.BackgroundColor3 = PANEL_BG
	win.Font = Enum.Font.SourceSansBold
	win.Text = "Course Clear!"
	win.TextColor3 = GREEN_BTN
	win.TextSize = 14
	win.Visible = false
	win.Parent = stageBorder
	addStroke(win, BORDER_DARK, 1)
	celebrationBadge = win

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

	rebuildCourseForVersion(1)
end

local function buildDesktopOS()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("DeveloperDesktopOS")
	if existing then
		existing:Destroy()
	end
	local existingBackdrop = playerGui:FindFirstChild("DeveloperDesktopBackdrop")
	if existingBackdrop then
		existingBackdrop:Destroy()
	end

	local backdrop = Instance.new("ScreenGui")
	backdrop.Name = "DeveloperDesktopBackdrop"
	backdrop.ResetOnSpawn = false
	backdrop.ScreenInsets = Enum.ScreenInsets.None
	backdrop.DisplayOrder = 19
	backdrop.Enabled = false
	backdrop.Parent = playerGui
	osBackdrop = backdrop

	local backdropFill = Instance.new("Frame")
	backdropFill.Size = UDim2.fromScale(1, 1)
	backdropFill.BackgroundColor3 = DESKTOP_BG
	backdropFill.BorderSizePixel = 0
	backdropFill.Active = true
	backdropFill.Parent = backdrop

	local gui = Instance.new("ScreenGui")
	gui.Name = "DeveloperDesktopOS"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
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

	-- Full-screen classic desktop background (Active blocks camera drag/scroll behind the OS)
	local desktop = Instance.new("Frame")
	desktop.Name = "Desktop"
	desktop.Size = UDim2.fromScale(1, 1)
	desktop.BackgroundColor3 = DESKTOP_BG
	desktop.BorderSizePixel = 0
	desktop.Active = true
	desktop.Parent = gui

	-- Centered classic application window filling most of the screen
	local window = Instance.new("Frame")
	window.Name = "StudioWindow"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.new(0.5, 0, 0.5, -14)
	window.Size = UDim2.new(0.94, 0, 0.88, -12)
	window.BackgroundColor3 = WINDOW_BG
	window.BorderSizePixel = 0
	window.Parent = desktop
	addStroke(window, BORDER_DARK, 2)
	local windowBounds = Instance.new("UISizeConstraint")
	windowBounds.MaxSize = Vector2.new(720, 360)
	windowBounds.Parent = window
	osWindowBounds = windowBounds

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
	brand.Size = UDim2.new(1, -296, 1, 0)
	brand.Font = Enum.Font.SourceSansBold
	brand.Text = "Shack PC"
	brand.TextColor3 = Color3.fromRGB(246, 246, 244)
	brand.TextSize = 18
	brand.TextXAlignment = Enum.TextXAlignment.Left
	brand.TextTruncate = Enum.TextTruncate.AtEnd
	brand.Parent = titleBar
	osPageTitle = brand

	local backBtn = Instance.new("TextButton")
	backBtn.Name = "BackButton"
	backBtn.Position = UDim2.fromOffset(8, 6)
	backBtn.Size = UDim2.fromOffset(56, 26)
	backBtn.BackgroundColor3 = Color3.fromRGB(59, 88, 109)
	backBtn.BorderSizePixel = 0
	backBtn.Font = Enum.Font.SourceSansSemibold
	backBtn.Text = "‹ Back"
	backBtn.TextColor3 = Color3.new(1, 1, 1)
	backBtn.TextSize = 16
	backBtn.Visible = false
	backBtn.Parent = titleBar
	addStroke(backBtn, Color3.fromRGB(96, 121, 139), 1)
	backBtn.Activated:Connect(function()
		setDesktopPage(if activePage == "Obby" then "Games" else "Home")
	end)
	osBackButton = backBtn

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
	titleBar:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutDesktopHeader)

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
	buildAppPages(body)
	local obbyPage = makeDesktopPage(body, "Obby")

	-- UNPUBLISHED VIEW
	local unpub = Instance.new("Frame")
	unpub.Name = "UnpublishedPage"
	unpub.AnchorPoint = Vector2.new(0.5, 0.5)
	unpub.Position = UDim2.fromScale(0.5, 0.48)
	unpub.Size = UDim2.fromOffset(440, 250)
	unpub.BackgroundColor3 = PANEL_BG
	unpub.BorderSizePixel = 0
	unpub.Parent = obbyPage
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
	pub.Parent = obbyPage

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

	buildDesktopOS()

	local remotes = Remotes.Get()
	remotes.HostingStateUpdated.OnClientEvent:Connect(function(snapshot: Types.HostingSnapshot)
		latestSnapshot = snapshot
		refreshUI()
	end)
	remotes.PlotStateUpdated.OnClientEvent:Connect(function()
		tryMountComputerScreen()
		task.defer(refreshAnalytics)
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
