--!strict

-- Lets players run their own obby. The course exists only on their screen, high above their plot,
-- and gives no reward, so the server has nothing to check. Hosting keeps running meanwhile.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local ObbyVersions = require(ReplicatedStorage.Shared.ObbyVersions)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

type Session = {
	folder: Folder,
	course: ObbyCourse.Course,
	picks: ObbyVersions.Picks,
	origin: CFrame,
	returnCFrame: CFrame,
	character: Model,
	root: BasePart,
	humanoid: Humanoid,
	walkSpeed: number,
	respawnX: number,
	startedAt: number,
	finishedIn: number?,
	boostEndsAt: number,
	bumpReadyAt: number,
	connections: { RBXScriptConnection },
}

local WINDOW_BG = Color3.fromRGB(234, 232, 226)
local BORDER_DARK = Color3.fromRGB(78, 80, 82)
local INK_TEXT = Color3.fromRGB(34, 36, 40)
local GREEN_BTN = Color3.fromRGB(56, 134, 78)
local RED_BTN = Color3.fromRGB(172, 66, 62)
local FLAG_REACHED = Color3.fromRGB(64, 178, 92)
local FLAG_WAITING = Color3.fromRGB(72, 128, 198)

local PlaytestController = {}

local localPlayer = Players.LocalPlayer
local session: Session? = nil
local starting = false
local bestTimes: { [string]: number } = {} -- by the updates in the course, for this visit

local gui: ScreenGui? = nil
local titleLabel: TextLabel? = nil
local statusLabel: TextLabel? = nil
local againButton: TextButton? = nil

local function getParts(): (Model?, BasePart?, Humanoid?)
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return character, root, humanoid
	end
	return nil, nil, nil
end

local function findOwnPlot(): Model?
	local plots = Workspace:FindFirstChild(Config.ACTIVE_PLOTS_FOLDER_NAME)
	if plots then
		for _, plot in plots:GetChildren() do
			if plot:IsA("Model") and plot:GetAttribute(Config.ATTR_OWNER_USER_ID) == localPlayer.UserId then
				return plot
			end
		end
	end
	return nil
end

local function moveTo(current: Session, target: CFrame)
	current.root.AssemblyLinearVelocity = Vector3.zero
	current.root.AssemblyAngularVelocity = Vector3.zero
	current.character:PivotTo(target)
end

local function sendToCourse(current: Session, x: number)
	local position = current.origin * Vector3.new(x, current.humanoid.HipHeight + current.root.Size.Y / 2 + 0.5, 0)
	local forward = current.origin.XVector
	moveTo(current, CFrame.lookAlong(position, forward))
	current.humanoid.WalkSpeed = current.walkSpeed
	current.boostEndsAt = 0
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CFrame = CFrame.lookAt(position - forward * 12 + Vector3.new(0, 6, 0), position + forward * 6)
	end
end

local function startRun(current: Session)
	current.respawnX = 2.5
	current.finishedIn = nil
	current.startedAt = os.clock()
	if current.course.checkpointFlag then
		current.course.checkpointFlag.Color = FLAG_WAITING
	end
	if againButton then
		againButton.Text = "Restart"
	end
	sendToCourse(current, current.respawnX)
end

local function stop(goBack: boolean)
	local current = session
	if not current then
		return
	end
	session = nil
	for _, connection in current.connections do
		connection:Disconnect()
	end
	if current.humanoid.Parent then
		current.humanoid.WalkSpeed = current.walkSpeed
	end
	if goBack and current.character.Parent and current.root.Parent then
		moveTo(current, current.returnCFrame)
	end
	current.folder:Destroy()
	if gui then
		gui.Enabled = false
	end
end

local function getCourseKey(picks: ObbyVersions.Picks): string
	local sorted = table.clone(picks)
	table.sort(sorted)
	return table.concat(sorted, ",")
end

local function getFinish(picks: ObbyVersions.Picks): (number, number)
	if ObbyVersions.HasFeature(picks, "crown_island") then
		return ObbyCourse.CROWN_X - 1.5, ObbyCourse.CROWN_Y
	elseif ObbyVersions.HasFeature(picks, "elevated_stairs") then
		return ObbyCourse.UPPER_X1 - 2, ObbyCourse.UPPER_Y
	end
	return ObbyCourse.FINISH_X0 + 3, 0
end

local function getStage(picks: ObbyVersions.Picks, x: number): (number, number)
	local total = if ObbyVersions.HasFeature(picks, "elevated_stairs") then 5 else 3
	local stage = if x < ObbyCourse.MOVING_X then 1
		elseif x < ObbyCourse.MID_X1 + 3 then 2
		elseif x < ObbyCourse.FINISH_X1 + 1 then 3
		elseif x < ObbyCourse.UPPER_X0 then 4
		else 5
	return math.min(stage, total), total
end

local function celebrate(current: Session, position: Vector3)
	local attachment = Instance.new("Part")
	attachment.Name = "Confetti"
	attachment.Anchored = true
	attachment.CanCollide = false
	attachment.CanQuery = false
	attachment.Transparency = 1
	attachment.Size = Vector3.new(6, 1, 6)
	attachment.Position = position + Vector3.new(0, 6, 0)
	attachment.Parent = current.folder
	for _, color in { Color3.fromRGB(245, 204, 68), Color3.fromRGB(82, 174, 104), Color3.fromRGB(64, 156, 255) } do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(color)
		emitter.Size = NumberSequence.new(0.3)
		emitter.Lifetime = NumberRange.new(1.2, 2)
		emitter.Speed = NumberRange.new(4, 9)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, -12, 0)
		emitter.Rate = 0
		emitter.Parent = attachment
		emitter:Emit(18)
	end
	task.delay(2.5, function()
		attachment:Destroy()
	end)
end

local function updateStatus(current: Session, x: number)
	local label = statusLabel
	if not label then
		return
	end
	local finishedIn = current.finishedIn
	if finishedIn then
		label.Text = string.format("Finished in %.1fs  •  Best %.1fs", finishedIn, bestTimes[getCourseKey(current.picks)])
		return
	end
	local text = string.format("%.1fs", os.clock() - current.startedAt)
	-- The stage counter is one of the updates players buy for their game.
	if ObbyVersions.HasFeature(current.picks, "mini_menu") then
		local stage, total = getStage(current.picks, x)
		text = `Stage {stage} / {total}  •  {text}`
	end
	label.Text = text
end

-- Moves the course and works out what the player touched, in the course's own space.
local function step(current: Session)
	local now = os.clock()
	local clock = now - current.startedAt
	local origin = current.origin
	local course = current.course
	local position = origin:PointToObjectSpace(current.root.Position)
	local footY = position.Y - current.root.Size.Y / 2 - current.humanoid.HipHeight

	if math.abs(position.X - 45) > 200 or math.abs(position.Z) > 200 or position.Y < -80 then
		stop(false) -- Something else moved the player, such as a rebirth.
		return
	end
	if position.Y < -14 then
		sendToCourse(current, current.respawnX)
		return
	end

	if course.moving then
		local speed = 1.3
		course.moving.CFrame = origin * CFrame.new(ObbyCourse.MOVING_X, -0.7, math.sin(clock * speed) * 5)
		-- An anchored part's velocity carries whoever stands on it.
		course.moving.AssemblyLinearVelocity = origin.ZVector * math.cos(clock * speed) * 5 * speed
	end
	if course.laser then
		local laserX = ObbyCourse.LASER_X + math.sin(clock * 1.4) * 2
		course.laser.CFrame = origin * CFrame.new(laserX, ObbyCourse.LASER_Y, 0)
		if math.abs(position.X - laserX) < 0.9 and math.abs(position.Z) < 4.2 and footY < 1 and footY > -2 then
			sendToCourse(current, current.respawnX)
			return
		end
	end
	if course.checkpointFlag and current.respawnX < ObbyCourse.CHECKPOINT_X
		and position.X >= ObbyCourse.CHECKPOINT_X and footY > -1
	then
		current.respawnX = ObbyCourse.CHECKPOINT_X
		course.checkpointFlag.Color = FLAG_REACHED
	end
	if course.speedPad then
		if math.abs(position.X - 27.8) < 2 and math.abs(position.Z) < 2.5 and math.abs(footY) < 0.8 then
			current.boostEndsAt = now + 1.5
		end
		current.humanoid.WalkSpeed = if now < current.boostEndsAt then current.walkSpeed * 1.5 else current.walkSpeed
	end
	if course.spinner then
		local angle = clock * 2.2
		course.spinner.CFrame = origin
			* CFrame.new(ObbyCourse.SPINNER_X, ObbyCourse.UPPER_Y + 0.9, 0)
			* CFrame.Angles(0, angle, 0)
		local offset = Vector3.new(position.X - ObbyCourse.SPINNER_X, 0, position.Z)
		local inBar = CFrame.Angles(0, angle, 0):VectorToObjectSpace(offset)
		local height = footY - ObbyCourse.UPPER_Y
		if now >= current.bumpReadyAt and math.abs(inBar.X) < 3.5 and math.abs(inBar.Z) < 1 and height > -1 and height < 1 then
			current.bumpReadyAt = now + 0.6
			local away = if offset.Magnitude > 0.1 then offset.Unit else Vector3.zAxis
			current.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			current.root.AssemblyLinearVelocity = origin:VectorToWorldSpace(away * 42 + Vector3.new(0, 28, 0))
		end
	end
	if course.crown then
		course.crown.CFrame = origin
			* CFrame.new(ObbyCourse.CROWN_X, ObbyCourse.CROWN_Y + 3 + math.sin(clock * 3) * 0.45, 0)
			* CFrame.Angles(0, clock * 1.8, 0)
	end

	local finishX, finishY = getFinish(current.picks)
	if not current.finishedIn and position.X >= finishX and math.abs(footY - finishY) < 1
		and current.humanoid.FloorMaterial ~= Enum.Material.Air
	then
		current.finishedIn = clock
		local best = bestTimes[getCourseKey(current.picks)]
		bestTimes[getCourseKey(current.picks)] = if best then math.min(best, clock) else clock
		if againButton then
			againButton.Text = "Play again"
		end
		celebrate(current, current.root.Position)
	end
	updateStatus(current, position.X)
end

-- Returns false with a reason when the player can't start right now.
function PlaytestController.Start(picks: ObbyVersions.Picks, title: string): (boolean, string?)
	if session or starting then
		return false, nil
	end
	starting = true
	local ok, carried = pcall(function()
		return Remotes.Get().GetCarriedItem:InvokeServer()
	end)
	starting = false
	if ok and carried then
		return false, "Place the box you're carrying first."
	end
	local character, root, humanoid = getParts()
	local plot = findOwnPlot()
	if not character or not root or not humanoid or not plot then
		return false, "Your character isn't ready yet."
	end

	local folder = Instance.new("Folder")
	folder.Name = "Playtest"
	folder.Parent = Workspace
	local origin = CFrame.new(plot:GetPivot().Position + Vector3.new(-45, Config.PLAYTEST_HEIGHT, 0))
	local current: Session = {
		folder = folder,
		course = ObbyCourse.Build(folder, picks, origin),
		picks = picks,
		origin = origin,
		returnCFrame = character:GetPivot(),
		character = character,
		root = root,
		humanoid = humanoid,
		walkSpeed = humanoid.WalkSpeed,
		respawnX = 0,
		startedAt = 0,
		finishedIn = nil,
		boostEndsAt = 0,
		bumpReadyAt = 0,
		connections = {},
	}
	session = current
	table.insert(current.connections, humanoid.Died:Connect(function()
		stop(false)
	end))
	table.insert(current.connections, localPlayer.CharacterRemoving:Connect(function()
		stop(false)
	end))
	table.insert(current.connections, RunService.PreSimulation:Connect(function()
		if session == current then
			step(current)
		end
	end))

	if titleLabel then
		titleLabel.Text = `{title} ({ObbyVersions.FormatVersion(#picks + 1)})`
	end
	if gui then
		gui.Enabled = true
	end
	startRun(current)
	return true, nil
end

local function makeLabel(parent: Instance, y: number, height: number, font: Enum.Font, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(10, y)
	label.Size = UDim2.new(1, -20, 0, height)
	label.Font = font
	label.Text = ""
	label.TextColor3 = INK_TEXT
	label.TextSize = size
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = parent
	return label
end

local function makeButton(parent: Instance, text: string, color: Color3, x: number, onClick: () -> ()): TextButton
	local button = Instance.new("TextButton")
	button.Position = UDim2.new(x, if x == 0 then 10 else 4, 0, 56)
	button.Size = UDim2.new(0.5, -14, 0, 40)
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = Enum.Font.SourceSansBold
	button.Text = text
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextSize = 18
	button.Parent = parent
	button.Activated:Connect(onClick)
	return button
end

function PlaytestController.Init()
	if gui then
		return
	end
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "PlaytestUI"
	screenGui.ResetOnSpawn = false
	screenGui.Enabled = false

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 14)
	card.Size = UDim2.fromOffset(270, 106)
	card.BackgroundColor3 = WINDOW_BG
	card.BorderSizePixel = 0
	card.Parent = screenGui
	local stroke = Instance.new("UIStroke")
	stroke.Color = BORDER_DARK
	stroke.Parent = card

	titleLabel = makeLabel(card, 6, 22, Enum.Font.SourceSansBold, 18)
	statusLabel = makeLabel(card, 28, 22, Enum.Font.SourceSansSemibold, 17)
	againButton = makeButton(card, "Restart", GREEN_BTN, 0, function()
		if session then
			startRun(session)
		end
	end)
	makeButton(card, "Back to PC", RED_BTN, 0.5, function()
		stop(true)
	end)

	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
	gui = screenGui
end

return PlaytestController
