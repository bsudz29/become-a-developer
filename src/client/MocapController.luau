--!strict

-- Runs every motion capture stage in range: the big screen, the camera lights, and the dots on whoever is performing.
-- On the player's own stage it also opens the window and films them while they record.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Moves = require(ReplicatedStorage.Shared.Moves)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local MocapScreen = require(script.Parent.MocapScreen)
local MocapWindow = require(script.Parent.MocapWindow)
local PlaytestController = require(script.Parent.PlaytestController)

type Stage = {
	plot: Instance,
	spot: BasePart,
	screen: MocapScreen.Screen,
	lights: { BasePart },
	dots: { Part },
	prompt: ProximityPrompt?,
	isLit: boolean?,
}

local SHOW_DISTANCE = 120
local CHECK_SECONDS = 0.5
local WALK_AWAY_DISTANCE = 18 -- closes the window
local CAMERA_BINDING = "MocapCamera"
local READY_COLOR = Color3.fromRGB(70, 214, 255)
local RECORDING_COLOR = Color3.fromRGB(255, 66, 58)

local MocapController = {}

local localPlayer = Players.LocalPlayer
local stages: { [Model]: Stage } = {}
local window: MocapWindow.Window? = nil
local openStage: Stage? = nil
local hosting: Types.HostingSnapshot? = nil
local isRecording = false
local initialized = false

local function getTrack(humanoid: Humanoid, move: Moves.Move): AnimationTrack?
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = if humanoid.RigType == Enum.HumanoidRigType.R15 then move.animation else move.oldAnimation
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		return nil
	end
	track.Looped = true
	track.Priority = Enum.AnimationPriority.Action4
	return track
end

-- The player's avatar stands on the spot and does the move, filmed from in front, then everything goes back.
local function perform(stage: Stage, move: Moves.Move)
	local character = localPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local camera = Workspace.CurrentCamera
	if not character or not humanoid or not root or not root:IsA("BasePart") or not camera or not window then
		return
	end
	local ground = stage.spot.CFrame * CFrame.new(0, -stage.spot.Size.Y / 2, 0)
	local oldType, hadPrompts = camera.CameraType, ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	humanoid.Sit = false
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	character:PivotTo(ground * CFrame.new(0, humanoid.HipHeight + root.Size.Y / 2 + (if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else 0), 0))
	local track = getTrack(humanoid, move)
	if track then
		track:Play(0.2)
	end
	local startedAt = os.clock()
	-- Set last in every frame, or the normal camera takes over again.
	RunService:BindToRenderStep(CAMERA_BINDING, Enum.RenderPriority.Last.Value, function()
		local share = (os.clock() - startedAt) / Config.MOCAP_SECONDS
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(
			(ground * CFrame.new(-8.5 + share * 2, 4.5, -10.5)).Position, -- from one side, so the big screen shows too
			(ground * CFrame.new(1, 4.3, 3)).Position
		)
	end)
	while os.clock() - startedAt < Config.MOCAP_SECONDS and humanoid.Health > 0 and stage.spot.Parent do
		window.setRecording(`Recording the {move.name}: {math.ceil(Config.MOCAP_SECONDS - (os.clock() - startedAt))}`)
		task.wait(0.1)
	end
	RunService:UnbindFromRenderStep(CAMERA_BINDING)
	camera.CameraType = oldType
	ProximityPromptService.Enabled = hadPrompts
	if track then
		track:Stop(0.2)
		track:Destroy()
	end
	root.Anchored = false
	window.setRecording(nil)
end

local function record(stage: Stage, gameId: number, move: Moves.Move)
	if isRecording or not window or PlaytestController.IsPlaying() then
		return
	end
	isRecording = true
	local title = ""
	for _, each in if hosting then hosting.games else {} do
		title = if each.id == gameId then each.title else title
	end
	local ok, result = pcall(function(): Types.ActionResult
		return Remotes.Get().RecordMove:InvokeServer(gameId, move.id)
	end)
	if ok and result.ok then
		perform(stage, move)
		window.notice(`Got it! Everyone in {title} does the {move.name} now.`)
	else
		window.notice(if ok and result.error then result.error else "That didn't record. Try again.")
	end
	isRecording = false
end

local function addPrompt(stage: Stage): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Record a move"
	prompt.ObjectText = "Motion capture stage"
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = stage.spot
	prompt.Triggered:Connect(function()
		local snapshot = hosting
		if isRecording or not window or PlaytestController.IsPlaying() then
			return
		elseif not snapshot or #snapshot.games == 0 then
			window.notice("Publish a game first, then record a move for it.")
			return
		end
		openStage = stage
		window.open(snapshot.games, function(gameId: number, move: Moves.Move)
			record(stage, gameId, move)
		end)
	end)
	return prompt
end

local function findPlot(model: Instance): Instance?
	local current = model.Parent
	while current and current ~= Workspace do
		if current:GetAttribute(Config.ATTR_OWNER_USER_ID) ~= nil then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function remove(model: Model)
	local stage = stages[model]
	if not stage then
		return
	end
	stages[model] = nil
	stage.screen.destroy()
	for _, dot in stage.dots do
		dot:Destroy()
	end
	if stage.prompt then
		stage.prompt:Destroy()
	end
	if openStage == stage and window then
		openStage = nil
		window.close()
	end
end

local function build(model: Model)
	local plot, spot, display = findPlot(model), model:FindFirstChild("Spot"), model:FindFirstChild("Screen")
	if not plot or not (spot and spot:IsA("BasePart")) or not (display and display:IsA("BasePart")) then
		return
	end
	local lights: { BasePart } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and (item.Name == "CameraRing" or item.Name == "Beacon") then
			table.insert(lights, item)
		end
	end
	local stage: Stage = { plot = plot, spot = spot, screen = MocapScreen.New(display, spot), lights = lights, dots = {} }
	if plot:GetAttribute(Config.ATTR_OWNER_USER_ID) == localPlayer.UserId then
		stage.prompt = addPrompt(stage)
	end
	stages[model] = stage
end

local function checkAll()
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for _, model in CollectionService:GetTagged(Config.MOCAP_STAGE_TAG) do
		if not model:IsA("Model") or not model:IsDescendantOf(Workspace) then
			continue
		end
		local isNear = (model:GetPivot().Position - eye).Magnitude < SHOW_DISTANCE
		if isNear and not stages[model] then
			build(model)
		elseif not isNear then
			remove(model)
		end
	end
	for model in stages do
		if not model:IsDescendantOf(Workspace) then
			remove(model)
		end
	end
	local character = localPlayer.Character
	if openStage and window and window.isOpen()
		and (not character or (character:GetPivot().Position - openStage.spot.Position).Magnitude > WALK_AWAY_DISTANCE)
	then
		openStage = nil
		window.close()
	end
end

-- White dots on the performer's joints, like the real suits have.
local function showDots(stage: Stage, bones: { { from: Vector3, to: Vector3 } })
	for index, bone in bones do
		local dot = stage.dots[index]
		if not dot then
			dot = Instance.new("Part")
			dot.Name = "MocapDot"
			dot.Anchored = true
			dot.CanCollide = false
			dot.CanQuery = false
			dot.CanTouch = false
			dot.CastShadow = false
			dot.Material = Enum.Material.Neon
			dot.Shape = Enum.PartType.Ball
			dot.Size = Vector3.new(0.34, 0.34, 0.34)
			dot.Parent = Workspace
			stage.dots[index] = dot
		end
		-- Just in front of the body, so they aren't buried in it.
		dot.CFrame = CFrame.new(bone.to + stage.spot.CFrame.LookVector * 0.5)
	end
	for index = #stage.dots, #bones + 1, -1 do
		stage.dots[index]:Destroy()
		stage.dots[index] = nil
	end
end

local function stepAll()
	for _, stage in stages do
		local move = Moves.Get(stage.plot:GetAttribute(Config.ATTR_MOCAP_MOVE))
		local owner = Players:GetPlayerByUserId(stage.plot:GetAttribute(Config.ATTR_OWNER_USER_ID) :: any)
		local character = if move and owner then owner.Character else nil
		stage.screen.step(character, if move then move.name else nil)
		showDots(stage, if character then MocapScreen.GetBones(character) else {})
		local isLit = move ~= nil
		if stage.isLit ~= isLit then
			stage.isLit = isLit
			for _, light in stage.lights do
				light.Color = if isLit then RECORDING_COLOR elseif light.Name == "Beacon" then Color3.fromRGB(92, 30, 28) else READY_COLOR
				light.Material = if isLit or light.Name ~= "Beacon" then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end
end

function MocapController.Init()
	if initialized then
		return
	end
	initialized = true
	window = MocapWindow.Build(localPlayer:WaitForChild("PlayerGui"))
	Remotes.Get().HostingStateUpdated.OnClientEvent:Connect(function(snapshot: Types.HostingSnapshot)
		hosting = snapshot
	end)
	task.spawn(function()
		while true do
			checkAll()
			task.wait(CHECK_SECONDS)
		end
	end)
	RunService.RenderStepped:Connect(stepAll)
end

return MocapController
