--!strict

-- Lets players try their own game. Its world exists only on their screen, high above their plot,
-- while hosting keeps running. Beating it once per run asks the server for Launch Hype, which also
-- finishes the update being built.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local ObbyRun = require(script.Parent.ObbyRun)
local Paper = require(script.Parent.Paper)
local PlaytestTools = require(script.Parent.PlaytestTools)
local SimulatorRun = require(script.Parent.SimulatorRun)

type Session = {
	playtest: PlaytestTools.Playtest,
	run: PlaytestTools.Run,
	returnCFrame: CFrame,
	connections: { RBXScriptConnection },
	attempt: number, -- goes up on every restart
	hasClaimed: boolean, -- this attempt already asked for its reward
	finishedUpdate: boolean,
}

-- How to play each game type. Each builds its world in the playtest's folder.
local RUNS: { [string]: (PlaytestTools.Playtest) -> PlaytestTools.Run } = {
	obby = ObbyRun,
	simulator = SimulatorRun,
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

local function startRun(current: Session)
	if againButton then
		againButton.Text = "Restart"
	end
	current.attempt += 1
	current.hasClaimed = false
	current.finishedUpdate = false
	Remotes.Get().StartPlaytest:FireServer()
	current.run.restart()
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
		end
	end)
end

local function getRewardText(current: Session): (string, Color3)
	local snapshot = hosting
	if not snapshot then
		return "", INK_TEXT
	end
	local hypeLeft = snapshot.hypeSecondsLeft
	if current.finishedUpdate then
		return if hypeLeft then "Update is live, with Launch Hype!" else "Your update is live!", Paper.GREEN
	elseif snapshot.buildingId and not current.hasClaimed then
		return `{current.run.goal} to finish your update`, INK_TEXT
	elseif hypeLeft then
		local bonus = math.round((Config.HYPE_CASH_MULTIPLIER - 1) * 100)
		return `Launch Hype! +{bonus}% cash, {math.ceil(hypeLeft)}s`, Paper.GREEN
	elseif snapshot.onlineServers == 0 then
		return "Launch Hype needs a server online", Paper.RED
	elseif snapshot.hypeReadyIn > 0 then
		return `Launch Hype is back in {math.ceil(snapshot.hypeReadyIn)}s`, Paper.MUTED
	elseif current.hasClaimed then
		return "Play again for Launch Hype", INK_TEXT
	end
	return `{current.run.goal} for Launch Hype`, INK_TEXT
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
end

local function step(current: Session, dt: number)
	local position = PlaytestTools.GetPosition(current.playtest)
	if math.abs(position.X - 45) > 200 or math.abs(position.Z) > 200 or position.Y < -80 then
		stop(false) -- Something else moved the player, such as a rebirth.
		return
	end
	local status, isBeaten = current.run.step(dt)
	if statusLabel then
		statusLabel.Text = status
	end
	if againButton then
		againButton.Text = if isBeaten then "Play again" else "Restart"
	end
	if not current.hasClaimed and current.run.isGoalMet() then
		claimReward(current)
	end
	if rewardLabel then
		rewardLabel.Text, rewardLabel.TextColor3 = getRewardText(current)
	end
end

-- Returns false with a reason when the player can't start right now.
function PlaytestController.Start(gameType: string, picks: GameTypes.Picks, title: string): (boolean, string?)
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
	local playtest: PlaytestTools.Playtest = {
		folder = folder,
		picks = picks,
		origin = origin,
		character = character,
		root = root,
		humanoid = humanoid,
		walkSpeed = humanoid.WalkSpeed,
	}
	local current: Session = {
		playtest = playtest,
		run = RUNS[gameType](playtest),
		returnCFrame = character:GetPivot(),
		connections = {},
		attempt = 0,
		hasClaimed = false,
		finishedUpdate = false,
	}
	session = current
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
		titleLabel.Text = `{title} ({GameTypes.FormatVersion(#picks + 1)})`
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
	makeButton(card, "Back to PC", RED_BTN, 0.5, function()
		stop(true)
	end)

	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
	gui = screenGui

	Remotes.Get().HostingStateUpdated.OnClientEvent:Connect(function(snapshot: Types.HostingSnapshot)
		hosting = snapshot
	end)
end

return PlaytestController
