--!strict

-- The office's general UI, styled like an old game website: a leaderboard at the top right
-- and cash at the bottom left. Replaces the shack's sticky note and cash sign after the first rebirth.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)

local WHITE = Color3.new(1, 1, 1)
local OTHER_PLAYER = Color3.fromRGB(200, 202, 206)
local CASH = Color3.fromRGB(255, 226, 96)
local LINK = Color3.fromRGB(150, 200, 255)
local READY = Color3.fromRGB(38, 132, 62)
local NOT_READY = Color3.fromRGB(78, 80, 86)
local PLAIN = Enum.Font.Arimo
local BOLD = Enum.Font.ArimoBold
local ROW_HEIGHT = 27
local HEADER_HEIGHT = 32
local MAX_ROWS = 8

type Row = { frame: Frame, name: TextLabel, cash: TextLabel, players: TextLabel }

local OfficeHud = {}

local localPlayer = Players.LocalPlayer
local gui: ScreenGui
local board: Frame
local renameButton: TextButton
local rebirthButton: TextButton
local cashLabel: TextLabel
local infoLabel: TextLabel
local rows: { Row } = {}

local function outlineText(label: TextLabel)
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0.35
end

local function makeRow(y: number, height: number, font: Enum.Font): Row
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromOffset(12, y)
	frame.Size = UDim2.new(1, -20, 0, height)
	frame.Parent = board
	local function cell(x: number, width: number): TextLabel
		local label = Paper.Label(frame, "", font, 16, WHITE)
		label.Position = UDim2.fromScale(x, 0)
		label.Size = UDim2.new(width, -6, 1, 0)
		label.TextTruncate = Enum.TextTruncate.AtEnd
		return label
	end
	return { frame = frame, name = cell(0, 0.5), cash = cell(0.5, 0.28), players = cell(0.78, 0.22) }
end

local function getCash(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local cash = if stats then stats:FindFirstChild("Cash") else nil
	return if cash and cash:IsA("IntValue") then cash.Value else 0
end

local function getStudioName(player: Player): string
	local name = player:GetAttribute(Config.ATTR_STUDIO_NAME)
	return if typeof(name) == "string" and name ~= Config.DEFAULT_STUDIO_NAME then name else player.DisplayName
end

local function refreshBoard()
	local everyone = Players:GetPlayers()
	table.sort(everyone, function(a, b)
		local cashA, cashB = getCash(a), getCash(b)
		return if cashA == cashB then a.UserId < b.UserId else cashA > cashB
	end)
	-- Keep the local player listed even when they are below the last row.
	local ownPlace = table.find(everyone, localPlayer)
	if ownPlace and ownPlace > MAX_ROWS then
		everyone[MAX_ROWS] = localPlayer
	end
	local shown = math.min(#everyone, MAX_ROWS)
	for index, row in rows do
		local player = if index <= shown then everyone[index] else nil
		row.frame.Visible = player ~= nil
		if player then
			local isSelf = player == localPlayer
			local hosted = player:GetAttribute(Config.ATTR_PLAYERS_HOSTED)
			row.name.Text = getStudioName(player)
			row.cash.Text = string.sub(Paper.Money(getCash(player)), 2)
			row.players.Text = if typeof(hosted) == "number" then tostring(hosted) else "0"
			for _, label in { row.name, row.cash, row.players } do
				label.Font = if isSelf then BOLD else PLAIN
				label.TextColor3 = if isSelf then WHITE else OTHER_PLAYER
			end
		end
	end
	local bottom = HEADER_HEIGHT + 6 + shown * ROW_HEIGHT
	renameButton.Position = UDim2.fromOffset(12, bottom)
	rebirthButton.Position = UDim2.fromOffset(12, bottom + 28)
	board.Size = UDim2.fromOffset(board.Size.X.Offset, bottom + (if rebirthButton.Visible then 70 else 28))
end

local function applyLayout()
	board.Size = UDim2.fromOffset(if gui.AbsoluteSize.X < 900 then 250 else 330, board.Size.Y.Offset)
	-- The thumbstick uses the bottom-left corner on touch screens.
	local onTouch = UserInputService.TouchEnabled
	local anchor = Vector2.new(0, if onTouch then 0.5 else 1)
	local base = if onTouch then UDim2.new(0, 16, 0.5, 0) else UDim2.new(0, 20, 1, -16)
	infoLabel.AnchorPoint = anchor
	infoLabel.Position = base + UDim2.fromOffset(0, if onTouch then 42 else 0)
	cashLabel.AnchorPoint = anchor
	cashLabel.Position = base - UDim2.fromOffset(0, if onTouch then 0 else 42)
end

-- Returns the buttons that open the rename and rebirth dialogs.
function OfficeHud.Build(): (TextButton, TextButton)
	gui = Instance.new("ScreenGui")
	gui.Name = "OfficeHud"
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	board = Instance.new("Frame")
	board.Name = "Leaderboard"
	board.AnchorPoint = Vector2.new(1, 0)
	board.BackgroundColor3 = Color3.fromRGB(20, 18, 18)
	board.BackgroundTransparency = 0.3
	board.BorderSizePixel = 0
	board.Position = UDim2.fromScale(1, 0)
	board.Parent = gui
	local header = makeRow(0, HEADER_HEIGHT, BOLD)
	header.name.Text = "Studio"
	header.cash.Text = "Cash"
	header.players.Text = "Players"
	local line = Instance.new("Frame")
	line.BackgroundColor3 = WHITE
	line.BackgroundTransparency = 0.5
	line.BorderSizePixel = 0
	line.Position = UDim2.fromOffset(12, HEADER_HEIGHT)
	line.Size = UDim2.new(1, -24, 0, 1)
	line.Parent = board
	for index = 1, MAX_ROWS do
		table.insert(rows, makeRow(HEADER_HEIGHT + 4 + (index - 1) * ROW_HEIGHT, ROW_HEIGHT, PLAIN))
	end
	renameButton = Instance.new("TextButton")
	renameButton.Name = "RenameStudio"
	renameButton.BackgroundTransparency = 1
	renameButton.Font = PLAIN
	renameButton.RichText = true
	renameButton.Size = UDim2.fromOffset(130, 24)
	renameButton.Text = "<u>Rename my studio</u>"
	renameButton.TextColor3 = LINK
	renameButton.TextSize = 14
	renameButton.TextXAlignment = Enum.TextXAlignment.Left
	renameButton.Parent = board
	rebirthButton = Instance.new("TextButton")
	rebirthButton.Name = "Rebirth"
	rebirthButton.BorderSizePixel = 0
	rebirthButton.Font = BOLD
	rebirthButton.Size = UDim2.new(1, -24, 0, 34)
	rebirthButton.TextColor3 = WHITE
	rebirthButton.TextSize = 16
	rebirthButton.Visible = false
	rebirthButton.Parent = board

	cashLabel = Paper.Label(gui, "$0", BOLD, 38, CASH)
	cashLabel.Name = "Cash"
	cashLabel.Size = UDim2.fromOffset(300, 42)
	outlineText(cashLabel)
	infoLabel = Paper.Label(gui, "", BOLD, 17, WHITE)
	infoLabel.Name = "Info"
	infoLabel.Size = UDim2.fromOffset(300, 42)
	infoLabel.TextYAlignment = Enum.TextYAlignment.Top
	outlineText(infoLabel)

	applyLayout()
	refreshBoard()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)
	UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(applyLayout)
	task.spawn(function()
		while true do
			task.wait(1)
			if gui.Enabled then
				refreshBoard()
			end
		end
	end)
	-- The build panel covers this corner.
	task.spawn(function()
		local buildGui = localPlayer:WaitForChild("PlayerGui"):WaitForChild("BuildUI") :: ScreenGui
		buildGui:GetPropertyChangedSignal("Enabled"):Connect(function()
			cashLabel.Visible = not buildGui.Enabled
			infoLabel.Visible = not buildGui.Enabled
		end)
	end)
	return renameButton, rebirthButton
end

-- No text means there is nowhere left to move.
function OfficeHud.SetRebirth(text: string?, isAffordable: boolean)
	rebirthButton.BackgroundColor3 = if isAffordable then READY else NOT_READY
	rebirthButton.Text = text or ""
	if rebirthButton.Visible ~= (text ~= nil) then
		rebirthButton.Visible = text ~= nil
		refreshBoard()
	end
end

function OfficeHud.SetVisible(visible: boolean)
	if gui.Enabled == visible then
		return
	end
	gui.Enabled = visible
	refreshBoard()
	-- Roblox's own player list would sit on top of this leaderboard.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not visible)
	end)
end

function OfficeHud.Update(snapshot: Types.HostingSnapshot)
	cashLabel.Text = Paper.Money(snapshot.cash)
	local status = if not snapshot.hasPoweredComputer then "The PC needs power"
		elseif not snapshot.hasPublishedGame then "Use the PC to publish"
		else `{snapshot.studioPlayers} of {snapshot.totalCapacity} playing{if #snapshot.games > 1 then ` your {#snapshot.games} games` else ""}`
	if snapshot.hasPublishedGame and snapshot.studioQueued > 0 then
		status ..= `, {snapshot.studioQueued} in line`
	end
	if snapshot.hypeSecondsLeft then
		status ..= `, Launch Hype {Paper.Clock(snapshot.hypeSecondsLeft)}`
	elseif snapshot.isViral then
		status ..= ", going viral!"
	end
	infoLabel.Text = `+{Paper.Money(snapshot.studioCashPerTick)} a second\n{status}`
end

return OfficeHud
