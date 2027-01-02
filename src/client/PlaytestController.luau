--!strict

-- Lets players try their own game, or visit someone else's from its kiosk. The world exists only on their screen,
-- high above the owner's plot, while hosting keeps running. Finishing your own obby asks the server for Launch Hype,
-- which also finishes the update being built. Other game types and visits give no reward.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local GameToggles = require(ReplicatedStorage.Shared.GameToggles)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Launches = require(ReplicatedStorage.Shared.Launches)
local PcEffects = require(ReplicatedStorage.Shared.PcEffects)
local Placements = require(ReplicatedStorage.Shared.Placements)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Themes = require(ReplicatedStorage.Shared.Themes)
local Types = require(ReplicatedStorage.Shared.Types)
local GameCrowd = require(script.Parent.GameCrowd)
local GameGraphics = require(script.Parent.GameGraphics)
local ObbyRun = require(script.Parent.ObbyRun)
local Paper = require(script.Parent.Paper)
local PlaytestTools = require(script.Parent.PlaytestTools)
local SimulatorRun = require(script.Parent.SimulatorRun)
local ThemeSky = require(script.Parent.ThemeSky)
local TycoonRun = require(script.Parent.TycoonRun)

export type Game = {
	id: number,
	title: string,
	gameType: string,
	theme: string,
	picks: GameTypes.Picks,
	layout: Placements.Layout,
	toggles: GameToggles.Toggles,
}
-- Someone else's game.
export type Visit = {
	plot: Model, -- the visit ends if this goes away
	ownerName: string,
	activePlayers: number,
	eventEndsAt: number, -- os.clock() time
	onEnd: (isClosed: boolean) -> (), -- whether the owner's studio went away
}

type Session = {
	gameType: string,
	gameId: number, -- the reward goes to this game
	visit: Visit?,
	playtest: PlaytestTools.Playtest,
	updateCount: number, -- without the extras
	run: PlaytestTools.Run,
	stepGraphics: (number) -> (),
	stepCrowd: (number, number, number) -> (),
	getCrowdStep: (number) -> number, -- moves the crowd at the CPU's speed
	returnCFrame: CFrame,
	connections: { RBXScriptConnection },
	givesReward: boolean,
	attempt: number, -- goes up on every restart
	hasClaimed: boolean, -- this attempt already asked for its reward
	finishedUpdate: boolean,
	isRace: boolean, -- this attempt started during an Obby Race
	raceText: string?, -- its result, once the server has timed it
}

-- How to play each game type. Each builds its world in the playtest's folder.
local RUNS: { [string]: (PlaytestTools.Playtest) -> PlaytestTools.Run } = {
	obby = ObbyRun,
	simulator = SimulatorRun,
	tycoon = TycoonRun,
}

local INK_TEXT = Paper.INK
local GREEN_BTN = Paper.GREEN_TAG
local RED_BTN = Paper.RED_TAG

local PlaytestController = {}

local localPlayer = Players.LocalPlayer
local session: Session? = nil
local starting = false
local hosting: Types.HostingSnapshot? = nil

local gui: ScreenGui? = nil
local titleLabel: TextLabel? = nil
local statusLabel: TextLabel? = nil
local rewardLabel: TextLabel? = nil
local againButton: TextButton? = nil
local backButton: TextButton? = nil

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

local function getOriginAbove(plot: Model): CFrame
	return CFrame.new(plot:GetPivot().Position + Config.PLAYTEST_OFFSET)
end

local function isEventOn(): boolean
	return hosting ~= nil and hosting.eventSecondsLeft ~= nil
end

local function startRun(current: Session)
	if againButton then
		againButton.Text = "Restart"
	end
	current.attempt += 1
	current.hasClaimed = false
	current.finishedUpdate = false
	current.raceText = nil
	current.isRace = current.givesReward and isEventOn()
	if current.givesReward then
		Remotes.Get().StartPlaytest:FireServer(current.gameId, current.updateCount, current.isRace)
	end
	current.run.restart(current.isRace)
end

local function claimReward(current: Session)
	current.hasClaimed = true
	local attempt = current.attempt
	task.spawn(function()
		local ok, result = pcall(function(): Types.PlaytestResult
			return Remotes.Get().FinishPlaytest:InvokeServer()
		end)
		if ok and result.ok and current.attempt == attempt then
			current.finishedUpdate = result.finishedUpdate == true
			if result.raceSeconds and result.raceBest then
				current.raceText = string.format("Race time %.1fs, best %.1fs", result.raceSeconds, result.raceBest)
			end
		end
	end)
end

local function getRewardText(current: Session): (string, Color3)
	local visit = current.visit
	local eventName = Launches.GetEvent(current.gameType).name
	if visit then
		local left = visit.eventEndsAt - os.clock()
		if left > 0 and current.playtest.isEventOn() then
			return `{eventName}! {Paper.Clock(left)} left`, Paper.GREEN
		end
		return `Made by {visit.ownerName}`, INK_TEXT
	end
	local snapshot = hosting
	if not snapshot then
		return "", INK_TEXT
	end
	local eventLeft = snapshot.eventSecondsLeft
	if not current.givesReward then
		return if eventLeft then `{eventName}! {Paper.Clock(eventLeft)} left` else "", Paper.GREEN
	elseif current.raceText then
		return current.raceText, Paper.GREEN
	elseif current.isRace and not current.hasClaimed then
		return if eventLeft then `Obby Race: {Paper.Clock(eventLeft)} left` else "The race is over", INK_TEXT
	end
	local hypeLeft = snapshot.hypeSecondsLeft
	if current.finishedUpdate then
		return "Update finished, with Launch Hype!", Paper.GREEN
	elseif snapshot.buildingId and not current.hasClaimed then
		return "Reach the finish to finish your update", INK_TEXT
	elseif hypeLeft and current.hasClaimed then
		local bonus = math.round((Config.HYPE_DEMAND_MULTIPLIER - 1) * 100)
		return `Launch Hype! +{bonus}% players, {Paper.Clock(hypeLeft)}`, Paper.GREEN
	elseif hypeLeft then
		return `Finish to restart Launch Hype ({Paper.Clock(hypeLeft)})`, INK_TEXT
	end
	return if current.hasClaimed then "Play again for Launch Hype" else "Reach the finish for Launch Hype", INK_TEXT
end

local function stop(goBack: boolean)
	local current = session
	if not current then
		return
	end
	session = nil
	ThemeSky.Restore()
	for _, connection in current.connections do
		connection:Disconnect()
	end
	local playtest = current.playtest
	if playtest.humanoid.Parent then
		playtest.humanoid.WalkSpeed = playtest.walkSpeed
	end
	if goBack and playtest.character.Parent and playtest.root.Parent then
		PlaytestTools.MoveTo(playtest, current.returnCFrame)
	end
	playtest.folder:Destroy()
	if gui then
		gui.Enabled = false
	end
	local visit = current.visit
	if visit then
		visit.onEnd(visit.plot.Parent == nil)
	end
end

local function step(current: Session, dt: number)
	local visit = current.visit
	if visit and not visit.plot.Parent then
		stop(true) -- the owner left or rebirthed
		return
	end
	local position = PlaytestTools.GetPosition(current.playtest)
	if math.abs(position.X - 45) > 200 or math.abs(position.Z) > 200 or position.Y < -80 then
		stop(false) -- Something else moved the player, such as a rebirth.
		return
	end
	local status, isBeaten = current.run.step(dt)
	current.stepGraphics(dt)
	local crowdStep = current.getCrowdStep(dt)
	if crowdStep > 0 then
		local getPlatformZ = current.run.getPlatformZ
		local activePlayers = if visit then visit.activePlayers elseif hosting then hosting.activePlayers else 0
		current.stepCrowd(
			crowdStep,
			PcEffects.GetCrowd(current.playtest.pcTiers.ram, activePlayers),
			if getPlatformZ then getPlatformZ() else 0
		)
	end
	if statusLabel then
		statusLabel.Text = status
	end
	if againButton then
		againButton.Text = if isBeaten then "Play again" else "Restart"
	end
	if isBeaten and current.givesReward and not current.hasClaimed then
		claimReward(current)
	end
	if rewardLabel then
		rewardLabel.Text, rewardLabel.TextColor3 = getRewardText(current)
	end
end

-- Where the player's floating game goes. Nil until they have a plot.
function PlaytestController.GetOrigin(): CFrame?
	local plot = findOwnPlot()
	return if plot then getOriginAbove(plot) else nil
end

function PlaytestController.IsPlaying(): boolean
	return session ~= nil or starting
end

-- Returns false with a reason when the player can't start right now. `pcTiers` is the PC of whoever made the game.
function PlaytestController.Start(playable: Game, pcTiers: Types.PcTiers, visit: Visit?): (boolean, string?)
	local gameType, picks, layout = playable.gameType, playable.picks, playable.layout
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
	local origin = if visit then getOriginAbove(visit.plot) else PlaytestController.GetOrigin()
	if not character or not root or not humanoid or not origin then
		return false, "Your character isn't ready yet."
	end

	local everything = GameToggles.AddTo(picks, playable.toggles)
	local folder = Instance.new("Folder")
	folder.Name = "Playtest"
	folder.Parent = Workspace
	local playtest: PlaytestTools.Playtest = {
		folder = folder,
		picks = everything,
		layout = layout,
		theme = Themes.Get(playable.theme),
		pcTiers = pcTiers,
		origin = origin,
		character = character,
		root = root,
		humanoid = humanoid,
		walkSpeed = humanoid.WalkSpeed,
		isEventOn = if visit
			then function()
				return gameType ~= "obby" and os.clock() < visit.eventEndsAt
			end
			else isEventOn,
	}
	local run = RUNS[gameType](playtest)
	local current: Session = {
		gameType = gameType,
		gameId = playable.id,
		visit = visit,
		playtest = playtest,
		updateCount = #picks,
		run = run,
		stepGraphics = GameGraphics.Dress(folder, playtest.theme, pcTiers.gpu, origin),
		stepCrowd = GameCrowd.New(folder, gameType, everything, layout, origin, root),
		getCrowdStep = PcEffects.MakeStepper(pcTiers.cpu),
		returnCFrame = character:GetPivot(),
		connections = {},
		givesReward = gameType == "obby" and not visit,
		attempt = 0,
		hasClaimed = false,
		finishedUpdate = false,
		isRace = false,
		raceText = nil,
	}
	session = current
	ThemeSky.Apply(playtest.theme, pcTiers.gpu)
	table.insert(current.connections, humanoid.Died:Connect(function()
		stop(false)
	end))
	table.insert(current.connections, localPlayer.CharacterRemoving:Connect(function()
		stop(false)
	end))
	table.insert(current.connections, RunService.PreSimulation:Connect(function(dt: number)
		if session == current then
			step(current, dt)
		end
	end))

	if titleLabel then
		titleLabel.Text = `{playable.title} ({GameTypes.FormatVersion(#picks + 1)})`
	end
	if backButton then
		backButton.Text = if visit then "Leave game" else "Back to PC"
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
	button.Position = UDim2.new(x, if x == 0 then 10 else 4, 0, 78)
	button.Size = UDim2.new(0.5, -14, 0, 40)
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = Paper.MARKER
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
	card.Size = UDim2.fromOffset(290, 128)
	Paper.StylePanel(card, Paper.CARD)
	Paper.Tape(card, UDim2.fromScale(0.5, 0), 1.5, 90)
	card.Parent = screenGui

	titleLabel = makeLabel(card, 8, 22, Paper.MARKER, 18)
	statusLabel = makeLabel(card, 30, 22, Paper.HAND, 20)
	rewardLabel = makeLabel(card, 52, 22, Paper.HAND, 18)
	againButton = makeButton(card, "Restart", GREEN_BTN, 0, function()
		if session then
			startRun(session)
		end
	end)
	backButton = makeButton(card, "Back to PC", RED_BTN, 0.5, function()
		stop(true)
	end)

	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
	gui = screenGui

	Remotes.Get().HostingStateUpdated.OnClientEvent:Connect(function(snapshot: Types.HostingSnapshot)
		hosting = snapshot
	end)
end

return PlaytestController
