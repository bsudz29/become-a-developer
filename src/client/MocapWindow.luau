--!strict

-- The window on the motion capture stage: choose one of the studio's games, then press a move to record it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Moves = require(ReplicatedStorage.Shared.Moves)
local Types = require(ReplicatedStorage.Shared.Types)
local GameCrowd = require(script.Parent.GameCrowd)
local Paper = require(script.Parent.Paper)
local RunnerRig = require(script.Parent.RunnerRig)

export type Window = {
	open: (games: { Types.GameSummary }, record: (gameId: number, move: Moves.Move) -> ()) -> (),
	close: () -> (),
	isOpen: () -> boolean,
	setRecording: (text: string?) -> (), -- the strip along the top while recording
	notice: (text: string) -> (),
}

local COLUMNS = 3
local CARD = Vector2.new(196, 142)
local GAP = 12
local EDGE = 16
local WIDTH = EDGE * 2 + COLUMNS * CARD.X + (COLUMNS - 1) * GAP
local GAMES_TOP = 76
local GAMES_HEIGHT = 50
local TOP = GAMES_TOP + GAMES_HEIGHT + 14
local HEIGHT = TOP + 2 * CARD.Y + GAP + EDGE
local NOTICE_SECONDS = 6
local BACKDROPS = {
	Color3.fromRGB(190, 222, 246), Color3.fromRGB(250, 214, 158), Color3.fromRGB(196, 232, 200),
	Color3.fromRGB(246, 200, 208), Color3.fromRGB(216, 206, 244), Color3.fromRGB(246, 232, 170),
}

local MocapWindow = {}

local function place(object: GuiObject, x: number, y: number, width: number, height: number)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(width, height)
end

function MocapWindow.Build(playerGui: Instance): Window
	local gui = Instance.new("ScreenGui")
	gui.Name = "MocapUI"
	gui.DisplayOrder = 6
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	local card: Frame? = nil
	local dancing: RBXScriptConnection? = nil
	local noticeCount = 0

	local function close()
		if dancing then
			dancing:Disconnect()
			dancing = nil
		end
		if card then
			card:Destroy()
			card = nil
		end
	end

	local function setStrip(name: string, text: string?)
		local old = gui:FindFirstChild(name)
		if old and text then
			(old :: TextLabel).Text = text
			return
		elseif old then
			old:Destroy()
		end
		if not text then
			return
		end
		local strip = Paper.Label(gui, text, Paper.HAND, 21, Paper.INK)
		strip.Name = name
		strip.AnchorPoint = Vector2.new(0.5, 0)
		strip.AutomaticSize = Enum.AutomaticSize.X
		strip.Position = UDim2.new(0.5, 0, 0, 16)
		strip.Size = UDim2.fromOffset(0, 42)
		Paper.StylePanel(strip, Paper.STICKY)
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 16)
		padding.PaddingRight = UDim.new(0, 16)
		padding.Parent = strip
	end

	local function open(games: { Types.GameSummary }, record: (gameId: number, move: Moves.Move) -> ())
		close()
		local frame = Instance.new("Frame")
		frame.Name = "Card"
		frame.Active = true
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromOffset(WIDTH, HEIGHT)
		Paper.StylePanel(frame, Paper.CARD)
		local camera = Workspace.CurrentCamera
		local screen = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local scale = Instance.new("UIScale")
		scale.Scale = math.min(1, (screen.X - 20) / WIDTH, (screen.Y - 70) / HEIGHT)
		scale.Parent = frame
		place(Paper.Label(frame, "Record a move", Paper.MARKER, 24, Paper.INK), EDGE, 10, WIDTH - 90, 34)
		local about = `Press a move and your avatar performs it. Everyone in that game does it too, for +{Paper.Money(Config.MOCAP_CASH)} per player.`
		place(Paper.Label(frame, about, Paper.HAND, 16, Paper.MUTED), EDGE, 44, WIDTH - EDGE * 2, 24)
		local closeButton = Paper.Button(frame, "CloseButton", "X", 20, Paper.RED_TAG)
		place(closeButton, WIDTH - 54, 8, 42, 36)
		closeButton.Activated:Connect(close)

		-- Starts on a game that still needs a move.
		local chosen = games[1]
		for _, each in games do
			if not each.move then
				chosen = each
				break
			end
		end
		local tabs: { [number]: TextButton } = {}
		local cards: { [string]: TextButton } = {}
		local function refresh()
			for index, each in games do
				tabs[index].BackgroundColor3 = if each == chosen then Paper.BLUE else Paper.OFF_TAG
			end
			for id, button in cards do
				local isCurrent = chosen.move == id
				button.BackgroundColor3 = if isCurrent then Paper.GREEN_TAG else Paper.BLUE
				local move = Moves.Get(id)
				button.Text = if not move then "" elseif isCurrent then `{move.name} (now)` else move.name
			end
		end
		local tabWidth = (WIDTH - EDGE * 2 - (#games - 1) * 8) / #games
		for index, each in games do
			local move = Moves.Get(each.move)
			local tab = Paper.Button(frame, `Game{index}`, `{each.title}\n{if move then move.name else "No move yet"}`, 15, Paper.OFF_TAG)
			tab.TextTruncate = Enum.TextTruncate.AtEnd
			place(tab, EDGE + (index - 1) * (tabWidth + 8), GAMES_TOP, tabWidth, GAMES_HEIGHT)
			tab.Activated:Connect(function()
				chosen = each
				refresh()
			end)
			tabs[index] = tab
		end

		local dancers: { { rig: RunnerRig.Rig, id: string } } = {}
		for index, move in Moves.List do
			local x = EDGE + (index - 1) % COLUMNS * (CARD.X + GAP)
			local y = TOP + (index - 1) // COLUMNS * (CARD.Y + GAP)
			local function start()
				local game = chosen
				close()
				record(game.id, move)
			end
			local viewport = Instance.new("ViewportFrame")
			viewport.Name = `{move.id}Picture`
			viewport.Active = true
			viewport.Ambient = Color3.fromRGB(190, 190, 200)
			viewport.BackgroundColor3 = BACKDROPS[(index - 1) % #BACKDROPS + 1]
			viewport.BorderSizePixel = 0
			viewport.LightDirection = Vector3.new(-1, -1.4, -0.6)
			place(viewport, x, y, CARD.X, CARD.Y - 38)
			viewport.Parent = frame
			viewport.InputEnded:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					start()
				end
			end)
			local view = Instance.new("Camera")
			view.FieldOfView = 40
			view.CFrame = CFrame.lookAt(Vector3.new(10.5, 4, -2.5), Vector3.new(0, 2.9, 0))
			view.Parent = viewport
			viewport.CurrentCamera = view
			table.insert(dancers, { rig = RunnerRig.Build(viewport, GameCrowd.GetLook(index)), id = move.id })
			local button = Paper.Button(frame, move.id, move.name, 18, Paper.BLUE)
			place(button, x, y + CARD.Y - 38, CARD.X, 38)
			button.Activated:Connect(start)
			cards[move.id] = button
		end
		refresh()
		dancing = RunService.RenderStepped:Connect(function()
			for _, dancer in dancers do
				RunnerRig.PoseMove(dancer.rig, CFrame.identity, Moves.GetPose(dancer.id, os.clock()))
			end
		end)
		frame.Parent = gui
		card = frame
	end

	return {
		open = open,
		close = close,
		isOpen = function()
			return card ~= nil
		end,
		setRecording = function(text: string?)
			setStrip("Recording", text)
		end,
		notice = function(text: string)
			noticeCount += 1
			local number = noticeCount
			setStrip("Notice", text)
			task.delay(NOTICE_SECONDS, function()
				if noticeCount == number then
					setStrip("Notice", nil)
				end
			end)
		end,
	}
end

return MocapWindow
