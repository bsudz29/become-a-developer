--!strict

-- The office PC screen: game-making software with a toolbox, a game view, and an output log.
-- Small screens show one panel at a time, chosen with tabs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Launches = require(ReplicatedStorage.Shared.Launches)
local Buildings = require(ReplicatedStorage.Shared.Buildings)
local Team = require(ReplicatedStorage.Shared.Team)
local Themes = require(ReplicatedStorage.Shared.Themes)
local Types = require(ReplicatedStorage.Shared.Types)
local CoverWindow = require(script.Parent.CoverWindow)
local DevSprintWindow = require(script.Parent.DevSprintWindow)
local ExtrasWindow = require(script.Parent.ExtrasWindow)
local LaunchWindow = require(script.Parent.LaunchWindow)
local MyGamesWindow = require(script.Parent.MyGamesWindow)
local OrdersWindow = require(script.Parent.OrdersWindow)
local Paper = require(script.Parent.Paper)
local StagePictures = require(script.Parent.StagePictures)
local StudioBoard = require(script.Parent.StudioBoard)
local TeamWindow = require(script.Parent.TeamWindow)
local ThemePicker = require(script.Parent.ThemePicker)
local TrendPanel = require(script.Parent.TrendPanel)

type Item = {
	frame: Frame,
	picture: ViewportFrame,
	name: TextLabel,
	summary: TextLabel,
	bonus: TextLabel,
	button: TextButton,
	featureId: string?,
	theme: string?,
}
type TypeChoice = {
	frame: TextButton,
	border: UIStroke,
	picture: ViewportFrame,
	labels: { TextLabel }, -- name, what it is, what it earns
	gameType: GameTypes.GameType,
}
type PanelName = "Toolbox" | "Game" | "Properties" | "Output"

local WINDOW = Color3.fromRGB(214, 217, 222)
local PANEL = Color3.fromRGB(255, 255, 255)
local HEADER = Color3.fromRGB(232, 235, 240)
local EDGE = Color3.fromRGB(154, 160, 168)
local TITLE_BAR = Color3.fromRGB(47, 59, 76)
local INK = Color3.fromRGB(27, 27, 27)
local MUTED = Color3.fromRGB(88, 92, 98)
local GREEN = Color3.fromRGB(19, 122, 35)
local ORANGE = Color3.fromRGB(176, 88, 6)
local RED = Color3.fromRGB(184, 40, 34)
local BLUE = Color3.fromRGB(20, 99, 196)
local SELECTED = Color3.fromRGB(51, 153, 255)
local PLAIN = Enum.Font.Arimo
local BOLD = Enum.Font.ArimoBold
local CODE = Enum.Font.Code

local TITLE_HEIGHT = 28
local RIBBON_HEIGHT = 66
local MAX_LOG_LINES = 40
local FULL_LOG_SECONDS = 60
local PANEL_NAMES: { PanelName } = { "Toolbox", "Game", "Properties", "Output" }
-- Explorer icon colors, matching the stages themselves.
local ICONS: { [string]: Color3 } = {
	moving_platform = Color3.fromRGB(224, 182, 62),
	laser_bar = Color3.fromRGB(224, 58, 58),
	checkpoint_flag = Color3.fromRGB(72, 128, 198),
	speed_pad = Color3.fromRGB(64, 184, 218),
	elevated_stairs = Color3.fromRGB(142, 184, 222),
	spinner_hazard = Color3.fromRGB(232, 128, 48),
	finish_arch = Color3.fromRGB(224, 224, 228),
	crown_island = Color3.fromRGB(245, 204, 68),
	big_backpack = Color3.fromRGB(206, 62, 56),
	golden_sell_pad = Color3.fromRGB(245, 196, 48),
	pet_pup = Color3.fromRGB(214, 158, 92),
	beach_zone = Color3.fromRGB(236, 212, 152),
	lucky_gems = Color3.fromRGB(206, 72, 214),
	speed_shoes = Color3.fromRGB(48, 170, 226),
	pet_dragon = Color3.fromRGB(196, 58, 50),
	lava_zone = Color3.fromRGB(255, 104, 28),
	coin_golem = Color3.fromRGB(196, 140, 28),
	second_dropper = Color3.fromRGB(64, 118, 190),
	brick_upgrader = Color3.fromRGB(64, 200, 240),
	fast_belt = Color3.fromRGB(52, 56, 64),
	factory_walls = Color3.fromRGB(196, 128, 76),
	gem_dropper = Color3.fromRGB(104, 60, 156),
	auto_collector = Color3.fromRGB(82, 196, 104),
	laser_door = Color3.fromRGB(232, 48, 48),
	second_floor = Color3.fromRGB(226, 84, 76),
	golden_statue = Color3.fromRGB(245, 196, 48),
}
local PROPERTIES = { "Playing", "Waiting", "CashPerSecond", "ServersOnline", "Memory", "Status" }

local StudioSoftware = {}

local localPlayer = Players.LocalPlayer
local gui: ScreenGui? = nil
local backdrop: ScreenGui? = nil
local root: Frame
local rootScale: UIScale
local titleText: TextLabel
local ribbon: Frame
local tabs: Frame
local tabButtons: { [PanelName]: TextButton } = {}
local playButton: TextButton
local cashLabel: TextLabel
local incomeLabel: TextLabel
local taskLabel: TextLabel
local sprintButton: TextButton -- in the ribbon, or under the toolbox on small screens
local sprintWindow: DevSprintWindow.Window
local toolbox: Frame
local toolboxHeader: TextLabel
local toolboxNote: TextLabel
local gameView: Frame
local trend: Frame
local trendHeader: Frame
local trendPanel: TrendPanel.Panel
local explorer: Frame
local explorerList: ScrollingFrame
local properties: Frame
local propertyValues: { [string]: TextLabel } = {}
local output: Frame
local outputList: ScrollingFrame
local items: { Item } = {}
local newGame: Frame
local titleInput: TextBox
local newGameStatus: TextLabel
local publishButton: TextButton
local cancelButton: TextButton
local ordersButton: TextButton -- under the properties
local ordersWindow: OrdersWindow.Window
local teamButton: TextButton -- beside it
local teamWindow: TeamWindow.Window
local gamesButton: TextButton
local gamesWindow: MyGamesWindow.Window
local skinButton: TextButton
local extrasButton: TextButton
local extrasWindow: ExtrasWindow.Window
local coverButton: TextButton -- on the game view
local coverWindow: CoverWindow.Window
local launchButton: TextButton -- in the ribbon, or under the toolbox on small screens
local launchWindow: LaunchWindow.Window
local newGameSkinButton: TextButton
local picker: ThemePicker.Picker
local chosenTheme = Themes.DEFAULT -- for the game being published
local typeChoices: { TypeChoice } = {}
local chosenType = GameTypes.DEFAULT
local isMakingGame = false -- choosing a new game while another is already published
local replaceId: number? = nil -- the live game it goes over, if any
local replaceConfirmed = false
local latestState: StudioBoard.State? = nil
local isCompact = false
local shownOffers = Config.OFFERS
local activePanel: PanelName = "Toolbox"
local shownPicks = "?"
local logCount = 0
local lastFullLog = -math.huge
local lastVersions: { [number]: number } = {} -- by game ID
local lastSeen: { gameId: number, online: number, full: boolean, viral: boolean, hyped: boolean, rush: boolean, event: boolean, buildingId: string? }? = nil

local function makeFrame(parent: Instance, name: string, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function makeButton(parent: Instance, name: string, text: string, size: number, color: Color3, textColor: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = BOLD
	button.Text = text
	button.TextColor3 = textColor
	button.TextSize = size
	button.Parent = parent
	Paper.Border(button, EDGE, 1)
	return button
end

-- Returns the panel and its header text. Content starts 26 pixels down.
local function makePanel(name: string, title: string): (Frame, TextLabel)
	local panel = makeFrame(root, name, PANEL)
	Paper.Border(panel, EDGE, 1)
	local header = makeFrame(panel, "Header", HEADER)
	header.Size = UDim2.new(1, 0, 0, 25)
	local label = Paper.Label(header, title, BOLD, 14, INK)
	label.Position = UDim2.fromOffset(9, 0)
	label.RichText = true
	label.Size = UDim2.new(1, -16, 1, 0)
	label.TextTruncate = Enum.TextTruncate.AtEnd
	return panel, label
end

local function makeList(parent: Instance): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.new()
	list.Position = UDim2.fromOffset(0, 28)
	list.ScrollBarImageColor3 = EDGE
	list.ScrollBarThickness = 6
	list.Size = UDim2.new(1, 0, 1, -30)
	list.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	return list
end

local function setBox(object: GuiObject, x: number, y: number, width: number, height: number)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(width, height)
end

local function applyLayout()
	local screen = gui
	if not screen then
		return
	end
	local space = screen.AbsoluteSize
	isCompact = space.Y < 520 or space.X < 900
	local scale = if isCompact then 1 else math.clamp(math.min(space.X / 1280, space.Y / 680), 0.8, 1.6)
	rootScale.Scale = scale
	local width, height = space.X / scale, space.Y / scale
	root.Size = UDim2.fromOffset(width, height)

	tabs.Visible = isCompact
	taskLabel.Visible = not isCompact
	incomeLabel.Visible = not isCompact
	local ribbonHeight = if isCompact then 44 else RIBBON_HEIGHT
	ribbon.Position = UDim2.fromOffset(0, TITLE_HEIGHT)
	ribbon.Size = UDim2.new(1, 0, 0, ribbonHeight)
	playButton.Size = if isCompact then UDim2.fromOffset(74, 34) else UDim2.fromOffset(112, 44)
	playButton.Position = UDim2.new(0, if isCompact then 6 else 12, 0.5, 0)
	tabs.Position = UDim2.fromOffset(88, 5)
	tabs.Size = UDim2.new(1, -360, 0, 34)
	cashLabel.Size = UDim2.new(0, if isCompact then 90 else 200, 0, if isCompact then 44 else 34)
	cashLabel.TextSize = if isCompact then 18 else 26

	local top = TITLE_HEIGHT + ribbonHeight + 6
	local bodyHeight = height - top - 6
	if isCompact then
		for name, panel in { Toolbox = toolbox, Game = gameView, Properties = properties, Output = output } do
			setBox(panel, 6, top, width - 12, bodyHeight)
			panel.Visible = name == activePanel
		end
		-- One line below the game view.
		gameView.Size = UDim2.fromOffset(width - 12, bodyHeight - 34)
		setBox(trend, 6, top + bodyHeight - 28, width - 12, 28)
		trend.Visible = activePanel == "Game"
		explorer.Visible = false
	else
		local left, right = 330, 270
		local logHeight = math.floor(bodyHeight * 0.24)
		local upper = bodyHeight - logHeight - 6
		local propertiesHeight = 26 + 26 * #PROPERTIES + 20 + 46 -- a taller Status row, then the orders button
		setBox(toolbox, 6, top, left, upper)
		local hot = 180
		setBox(gameView, left + 12, top, width - left - right - hot - 30, upper)
		setBox(trend, width - right - hot - 12, top, hot, upper)
		setBox(explorer, width - right - 6, top, right, upper - propertiesHeight - 6)
		setBox(properties, width - right - 6, top + upper - propertiesHeight, right, propertiesHeight)
		setBox(output, 6, top + upper + 6, width - 12, logHeight)
		for _, panel in { toolbox, gameView, trend, explorer, properties, output } do
			panel.Visible = true
		end
	end
	trendHeader.Visible = not isCompact
	trendPanel.setCompact(isCompact)
	-- The New game window: one picture for each kind of game.
	local pictureHeight = if isCompact then 60 else 116
	local newGameWidth = if #typeChoices > 2 then math.min(690, width - 24) else 500
	newGame.Size = UDim2.fromOffset(newGameWidth, pictureHeight + 236)
	newGame.Position = UDim2.fromScale(0.5, if isCompact then 0.5 else 0.54)
	local choiceWidth = (newGameWidth - 36 - 12 * (#typeChoices - 1)) / math.max(1, #typeChoices)
	for index, choice in typeChoices do
		setBox(choice.frame, 18 + (index - 1) * (choiceWidth + 12), 40, choiceWidth, pictureHeight + 66)
		choice.picture.Size = UDim2.new(1, 0, 0, pictureHeight)
		for line, label in choice.labels do
			label.Position = UDim2.fromOffset(9, pictureHeight + 4 + (line - 1) * 19)
		end
	end
	local below = pictureHeight + 114
	titleInput.Position = UDim2.fromOffset(18, below)
	newGameSkinButton.Position = UDim2.new(1, -18, 0, below)
	newGameStatus.Position = UDim2.fromOffset(18, below + 36)
	gamesButton.Size = if isCompact then UDim2.fromOffset(54, 34) else UDim2.fromOffset(104, 44)
	gamesButton.Text = if isCompact then "Games" else "My games"
	gamesButton.Position = UDim2.new(1, if isCompact then -104 else -220, 0.5, 0)
	skinButton.Size = if isCompact then UDim2.fromOffset(52, 34) else UDim2.fromOffset(84, 44)
	skinButton.Position = UDim2.new(1, if isCompact then -160 else -332, 0.5, 0)
	extrasButton.Size = if isCompact then UDim2.fromOffset(54, 34) else UDim2.fromOffset(84, 44)
	extrasButton.Position = UDim2.new(1, if isCompact then -214 else -424, 0.5, 0)
	launchButton.Parent = if isCompact then toolbox else ribbon
	launchButton.Size = if isCompact then UDim2.fromOffset(104, 34) else UDim2.fromOffset(104, 44)
	taskLabel.Size = UDim2.new(1, -900, 1, 0)
	sprintButton.Parent = if isCompact then toolbox else ribbon
	sprintButton.Size = if isCompact then UDim2.fromOffset(112, 34) else UDim2.fromOffset(112, 44)

	-- Shorter rows on small screens, so every update and the note fit without scrolling.
	local rowSpace = (toolbox.Size.Y.Offset - 26 - 42) / shownOffers
	local rowHeight = math.clamp(math.floor(rowSpace), 42, 92)
	local isTight = rowHeight < 54
	for index, item in items do
		item.frame.Position = UDim2.fromOffset(0, 26 + (index - 1) * rowHeight)
		item.frame.Size = UDim2.new(1, 0, 0, rowHeight)
		item.picture.Size = UDim2.fromOffset(110, rowHeight - 18)
		item.name.Position = UDim2.fromOffset(128, if isCompact then 3 else 8)
		item.summary.Visible = not isTight
		item.summary.Position = UDim2.fromOffset(128, if isCompact then 20 else 27)
		item.summary.Size = UDim2.new(1, if isCompact then -220 else -136, 0, if isCompact then 16 else 30)
		item.bonus.Position = UDim2.new(0, 128, 1, if isCompact then -21 else -32)
		item.bonus.Size = UDim2.new(1, -210, 0, if isCompact then 18 else 24)
	end
	toolboxNote.Position = UDim2.fromOffset(10, 26 + shownOffers * rowHeight + 5)
	sprintButton.Position = if isCompact then UDim2.new(1, -233, 0, 26 + shownOffers * rowHeight + 4) else UDim2.new(0, 136, 0.5, -22)
	launchButton.Position = if isCompact then UDim2.new(1, -113, 0, 26 + shownOffers * rowHeight + 4) else UDim2.new(1, -620, 0.5, -22)
	for name, button in tabButtons do
		local isActive = name == activePanel
		button.BackgroundColor3 = if isActive then SELECTED else HEADER
		button.TextColor3 = if isActive then Color3.new(1, 1, 1) else INK
	end
end

local function addLog(text: string, color: Color3)
	if not gui then
		return
	end
	logCount += 1
	local line = Paper.Label(outputList, `{os.date("%H:%M:%S")}   {text}`, CODE, 15, color)
	line.AutomaticSize = Enum.AutomaticSize.Y
	line.LayoutOrder = logCount
	line.Name = tostring(logCount)
	line.Size = UDim2.new(1, -20, 0, 20)
	line.TextWrapped = true
	local old = outputList:FindFirstChild(tostring(logCount - MAX_LOG_LINES))
	if old then
		old:Destroy()
	end
	task.defer(function()
		outputList.CanvasPosition = Vector2.new(0, math.max(0, outputList.AbsoluteCanvasSize.Y))
	end)
end

local function buildItem(index: number, onPick: (string) -> ()): Item
	local frame = makeFrame(toolbox, `Choice{index}`, PANEL)
	frame.Position = UDim2.fromOffset(0, 26 + (index - 1) * 92)
	frame.Size = UDim2.new(1, 0, 0, 92)
	local line = makeFrame(frame, "Line", Color3.fromRGB(226, 228, 232))
	line.Position = UDim2.new(0, 0, 1, -1)
	line.Size = UDim2.new(1, 0, 0, 1)
	local picture = StagePictures.MakeViewport(frame)
	picture.Position = UDim2.fromOffset(9, 9)
	picture.Size = UDim2.fromOffset(110, 74)
	local name = Paper.Label(frame, "", BOLD, 16, INK)
	name.Position = UDim2.fromOffset(128, 8)
	name.Size = UDim2.new(1, -136, 0, 18)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local summary = Paper.Label(frame, "", PLAIN, 13, MUTED)
	summary.Position = UDim2.fromOffset(128, 27)
	summary.Size = UDim2.new(1, -136, 0, 30)
	summary.TextWrapped = true
	summary.TextYAlignment = Enum.TextYAlignment.Top
	local bonus = Paper.Label(frame, "", BOLD, 14, GREEN)
	bonus.Position = UDim2.fromOffset(128, 60)
	bonus.Size = UDim2.new(1, -210, 0, 24)
	local button = makeButton(frame, "PickButton", "Insert", 14, HEADER, INK)
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(1, -9, 1, -8)
	button.Size = UDim2.fromOffset(72, 28)
	local item: Item = {
		frame = frame,
		picture = picture,
		name = name,
		summary = summary,
		bonus = bonus,
		button = button,
		featureId = nil,
		theme = nil,
	}
	button.Activated:Connect(function()
		if item.featureId then
			onPick(item.featureId)
		end
	end)
	return item
end

local function buildProperties()
	properties = makePanel("Properties", "Properties")
	for index, name in PROPERTIES do
		local isStatus = name == "Status"
		local y = 26 + (index - 1) * 26
		local row = makeFrame(properties, name, PANEL)
		row.Position = UDim2.fromOffset(0, y)
		row.Size = UDim2.new(1, 0, 0, if isStatus then 44 else 26)
		local line = makeFrame(row, "Line", Color3.fromRGB(226, 228, 232))
		line.Position = UDim2.new(0, 0, 1, -1)
		line.Size = UDim2.new(1, 0, 0, 1)
		local label = Paper.Label(row, name, PLAIN, 14, INK)
		label.Position = UDim2.fromOffset(9, 0)
		label.Size = UDim2.new(0.46, -9, 1, 0)
		local value = Paper.Label(row, "", PLAIN, 14, INK)
		value.Position = UDim2.new(0.46, 6, 0, 0)
		value.Size = UDim2.new(0.54, -12, 1, 0)
		value.TextWrapped = true
		propertyValues[name] = value
	end
end

local function pickType(gameType: GameTypes.GameType)
	-- Keep a name the player typed, but swap the suggested one.
	if titleInput.Text == "" or titleInput.Text == GameTypes.Get(chosenType).defaultTitle then
		titleInput.Text = gameType.defaultTitle
	end
	chosenType = gameType.id
	replaceConfirmed = false
	for _, choice in typeChoices do
		local isChosen = choice.gameType.id == chosenType
		choice.border.Color = if isChosen then SELECTED else EDGE
		choice.border.Thickness = if isChosen then 3 else 1
	end
end

local function buildTypeChoices()
	for _, choice in typeChoices do
		choice.frame:Destroy()
	end
	table.clear(typeChoices)
	for _, gameType in GameTypes.GetUnlocked(Buildings.GetLevel(localPlayer)) do
		local frame = makeButton(newGame, `{gameType.name}Choice`, "", 14, PANEL, INK)
		frame.AutoButtonColor = false
		local picture = StagePictures.MakeViewport(frame)
		picture.Interactable = false
		StagePictures.ShowGame(picture, gameType.id, chosenTheme)
		local labels: { TextLabel } = {}
		for line, text in { gameType.name, gameType.summary, `{Paper.Money(gameType.cashPerPlayer)} a second per player` } do
			local label = Paper.Label(frame, text, if line == 1 then BOLD else PLAIN, if line == 1 then 17 else 14, if line == 1 then INK elseif line == 2 then MUTED else GREEN)
			label.Size = UDim2.new(1, -18, 0, 19)
			label.TextTruncate = Enum.TextTruncate.AtEnd
			table.insert(labels, label)
		end
		table.insert(typeChoices, {
			frame = frame,
			border = frame:FindFirstChildOfClass("UIStroke") :: UIStroke,
			picture = picture,
			labels = labels,
			gameType = gameType,
		})
		frame.Activated:Connect(function()
			pickType(gameType)
			if latestState then
				StudioSoftware.Render(latestState)
			end
		end)
	end
	pickType(GameTypes.Get(chosenType))
	applyLayout()
end

local function chooseTheme(theme: string)
	newGameSkinButton.Text = `Skin: {Themes.Get(theme).name}`
	if theme == chosenTheme then
		return
	end
	chosenTheme = theme
	for _, choice in typeChoices do
		StagePictures.ShowGame(choice.picture, choice.gameType.id, theme)
	end
end

-- Opens or closes the New game window. `overId` is the live game it would replace.
local function setMakingGame(open: boolean, overId: number?)
	isMakingGame = open
	replaceId = overId
	if open and latestState and latestState.snapshot then
		chooseTheme(latestState.snapshot.theme)
	end
	replaceConfirmed = false
	if latestState then
		StudioSoftware.Render(latestState)
	end
end

local function buildNewGame(onPublish: (string, string, number?, string) -> boolean)
	newGame = makeFrame(root, "NewGame", PANEL)
	newGame.Active = true
	newGame.AnchorPoint = Vector2.new(0.5, 0.5)
	newGame.ZIndex = 8
	Paper.Border(newGame, EDGE, 1)
	local bar = makeFrame(newGame, "Bar", TITLE_BAR)
	bar.Size = UDim2.new(1, 0, 0, 30)
	local heading = Paper.Label(bar, "New game", BOLD, 15, Color3.new(1, 1, 1))
	heading.Position = UDim2.fromOffset(12, 0)
	heading.Size = UDim2.new(1, -24, 1, 0)
	titleInput = Instance.new("TextBox")
	titleInput.Name = "GameTitleInput"
	titleInput.BackgroundColor3 = Color3.new(1, 1, 1)
	titleInput.BorderSizePixel = 0
	titleInput.ClearTextOnFocus = false
	titleInput.Font = PLAIN
	titleInput.PlaceholderText = "Game name"
	titleInput.Size = UDim2.new(1, -192, 0, 32)
	titleInput.Text = GameTypes.Get(chosenType).defaultTitle
	titleInput.TextColor3 = INK
	titleInput.TextSize = 17
	titleInput.TextXAlignment = Enum.TextXAlignment.Left
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, 10)
	inset.Parent = titleInput
	titleInput.Parent = newGame
	Paper.Border(titleInput, EDGE, 1)
	newGameSkinButton = makeButton(newGame, "SkinButton", "", 14, HEADER, INK)
	newGameSkinButton.AnchorPoint = Vector2.new(1, 0)
	newGameSkinButton.Size = UDim2.fromOffset(146, 32)
	newGameSkinButton.Activated:Connect(function()
		picker.open(chosenType, chosenTheme, chooseTheme)
	end)
	chooseTheme(chosenTheme)
	newGameStatus = Paper.Label(newGame, "", PLAIN, 14, MUTED)
	newGameStatus.Size = UDim2.new(1, -36, 0, 34)
	newGameStatus.TextWrapped = true
	publishButton = makeButton(newGame, "PublishButton", "Publish", 17, GREEN, Color3.new(1, 1, 1))
	publishButton.AnchorPoint = Vector2.new(1, 1)
	publishButton.Position = UDim2.new(1, -18, 1, -12)
	publishButton.Size = UDim2.fromOffset(150, 36)
	publishButton.Activated:Connect(function()
		if replaceId and not replaceConfirmed then
			replaceConfirmed = true
			if latestState then
				StudioSoftware.Render(latestState)
			end
		elseif onPublish(titleInput.Text, chosenType, replaceId, chosenTheme) then
			setMakingGame(false)
		end
	end)
	cancelButton = makeButton(newGame, "CancelButton", "Cancel", 15, HEADER, INK)
	cancelButton.AnchorPoint = Vector2.new(1, 1)
	cancelButton.Position = UDim2.new(1, -178, 1, -12)
	cancelButton.Size = UDim2.fromOffset(100, 36)
	cancelButton.Activated:Connect(function()
		setMakingGame(false)
	end)
	buildTypeChoices()
	localPlayer:GetAttributeChangedSignal(Config.ATTR_BUILDING_LEVEL):Connect(buildTypeChoices)
end

function StudioSoftware.Build(handlers: StudioBoard.Handlers): StudioBoard.Photo
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local behind = Instance.new("ScreenGui")
	behind.Name = "StudioSoftwareBackdrop"
	behind.DisplayOrder = 19
	behind.Enabled = false
	behind.ResetOnSpawn = false
	behind.ScreenInsets = Enum.ScreenInsets.None
	behind.Parent = playerGui
	makeFrame(behind, "Fill", TITLE_BAR).Size = UDim2.fromScale(1, 1)
	backdrop = behind

	local screen = Instance.new("ScreenGui")
	screen.Name = "StudioSoftware"
	screen.DisplayOrder = 20
	screen.Enabled = false
	screen.ResetOnSpawn = false
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = playerGui
	gui = screen

	-- Frees the mouse in first person and keeps clicks and scrolling away from the world.
	local blocker = Instance.new("TextButton")
	blocker.Name = "MouseUnlockBlocker"
	blocker.AutoButtonColor = false
	blocker.BackgroundTransparency = 1
	blocker.Modal = true
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.Text = ""
	blocker.Parent = screen

	root = makeFrame(screen, "Window", WINDOW)
	rootScale = Instance.new("UIScale")
	rootScale.Parent = root

	local bar = makeFrame(root, "TitleBar", TITLE_BAR)
	bar.Size = UDim2.new(1, 0, 0, TITLE_HEIGHT)
	titleText = Paper.Label(bar, "Blok Studio", PLAIN, 14, Color3.fromRGB(232, 236, 241))
	titleText.Position = UDim2.fromOffset(12, 0)
	titleText.Size = UDim2.new(1, -80, 1, 0)
	titleText.TextTruncate = Enum.TextTruncate.AtEnd
	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.BackgroundColor3 = RED
	closeButton.BorderSizePixel = 0
	closeButton.Font = BOLD
	closeButton.Position = UDim2.fromScale(1, 0)
	closeButton.Size = UDim2.fromOffset(54, TITLE_HEIGHT)
	closeButton.Text = "X"
	closeButton.TextColor3 = Color3.new(1, 1, 1)
	closeButton.TextSize = 15
	closeButton.Parent = bar
	closeButton.Activated:Connect(handlers.close)

	ribbon = makeFrame(root, "Ribbon", Color3.fromRGB(250, 251, 252))
	Paper.Border(ribbon, EDGE, 1)
	playButton = makeButton(ribbon, "PlayGameButton", "▶  Play", 17, GREEN, Color3.new(1, 1, 1))
	playButton.AnchorPoint = Vector2.new(0, 0.5)
	playButton.Activated:Connect(handlers.play)
	gamesButton = makeButton(ribbon, "MyGamesButton", "My games", 15, HEADER, INK)
	gamesButton.AnchorPoint = Vector2.new(1, 0.5)
	gamesButton.Activated:Connect(function()
		if gamesButton.Active then
			gamesWindow.open()
		end
	end)
	skinButton = makeButton(ribbon, "SkinButton", "Skins", 15, HEADER, INK)
	skinButton.AnchorPoint = Vector2.new(1, 0.5)
	skinButton.Activated:Connect(function()
		local snapshot = if latestState then latestState.snapshot else nil
		if snapshot then
			picker.open(snapshot.gameType, snapshot.theme, handlers.setTheme)
		end
	end)
	extrasButton = makeButton(ribbon, "ExtrasButton", "Extras", 15, HEADER, INK)
	extrasButton.AnchorPoint = Vector2.new(1, 0.5)
	extrasButton.Activated:Connect(function()
		if extrasButton.Active then
			extrasWindow.open()
		end
	end)
	launchButton = makeButton(ribbon, "LaunchButton", "Launch", 15, ORANGE, Color3.new(1, 1, 1))
	launchButton.Activated:Connect(function()
		if launchButton.Active then
			launchWindow.open()
		end
	end)
	taskLabel = Paper.Label(ribbon, "", PLAIN, 16, INK)
	taskLabel.Name = "Task"
	taskLabel.Position = UDim2.fromOffset(142, 0)
	taskLabel.Size = UDim2.new(1, -380, 1, 0)
	sprintButton = makeButton(ribbon, "SprintButton", "Dev Sprint", 15, BLUE, Color3.new(1, 1, 1))
	sprintButton.Visible = false
	sprintButton.Activated:Connect(function()
		sprintWindow.open()
	end)
	cashLabel = Paper.Label(ribbon, "$0", BOLD, 26, GREEN)
	cashLabel.AnchorPoint = Vector2.new(1, 0)
	cashLabel.Position = UDim2.new(1, -12, 0, 4)
	cashLabel.TextXAlignment = Enum.TextXAlignment.Right
	incomeLabel = Paper.Label(ribbon, "", PLAIN, 14, MUTED)
	incomeLabel.AnchorPoint = Vector2.new(1, 1)
	incomeLabel.Position = UDim2.new(1, -12, 1, -7)
	incomeLabel.Size = UDim2.fromOffset(200, 18)
	incomeLabel.TextXAlignment = Enum.TextXAlignment.Right
	tabs = makeFrame(ribbon, "Tabs", PANEL)
	tabs.BackgroundTransparency = 1
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 4)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabs
	for index, name in PANEL_NAMES do
		local tab = makeButton(tabs, `{name}Tab`, name, 14, HEADER, INK)
		tab.LayoutOrder = index
		tab.Size = UDim2.new(1 / #PANEL_NAMES, -4, 1, 0)
		tab.Activated:Connect(function()
			activePanel = name
			applyLayout()
		end)
		tabButtons[name] = tab
	end

	toolbox, toolboxHeader = makePanel("Toolbox", "Toolbox")
	table.clear(items)
	for index = 1, Config.TEAM_OFFERS do
		table.insert(items, buildItem(index, handlers.pick))
	end
	toolboxNote = Paper.Label(toolbox, "", PLAIN, 14, MUTED)
	toolboxNote.Position = UDim2.fromOffset(10, 26 + 3 * 92 + 8)
	toolboxNote.Size = UDim2.new(1, -20, 0, 36)
	toolboxNote.TextWrapped = true
	toolboxNote.TextYAlignment = Enum.TextYAlignment.Top

	gameView = makePanel("GameView", "Game")
	local viewport = StagePictures.MakeViewport(gameView)
	viewport.Name = "GameViewport"
	viewport.Position = UDim2.fromOffset(0, 25)
	viewport.Size = UDim2.new(1, 0, 1, -25)
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local stageLabel = Paper.Label(viewport, "", BOLD, 15, INK)
	stageLabel.AnchorPoint = Vector2.new(1, 0)
	stageLabel.BackgroundColor3 = PANEL
	stageLabel.BackgroundTransparency = 0
	stageLabel.Position = UDim2.new(1, -10, 0, 10)
	stageLabel.Size = UDim2.fromOffset(96, 24)
	stageLabel.TextXAlignment = Enum.TextXAlignment.Center
	stageLabel.Visible = false
	local clearLabel = Paper.Label(viewport, "Course clear", BOLD, 18, GREEN)
	clearLabel.AnchorPoint = Vector2.new(0, 1)
	clearLabel.BackgroundColor3 = PANEL
	clearLabel.BackgroundTransparency = 0
	clearLabel.TextXAlignment = Enum.TextXAlignment.Center
	clearLabel.Position = UDim2.new(0, 12, 1, -8)
	clearLabel.Size = UDim2.fromOffset(130, 24)
	clearLabel.Visible = false

	coverButton = makeButton(gameView, "CoverButton", "Cover", 15, HEADER, INK)
	coverButton.AnchorPoint = Vector2.new(1, 1)
	coverButton.Position = UDim2.new(1, -10, 1, -10)
	coverButton.Size = UDim2.fromOffset(84, 38)
	coverButton.ZIndex = 3
	coverButton.Activated:Connect(function()
		if coverButton.Active then
			coverWindow.open()
		end
	end)

	local trendTitle: TextLabel
	trend, trendTitle = makePanel("WhatsHot", "What's hot")
	trendHeader = trendTitle.Parent :: Frame
	trendPanel = TrendPanel.Build(trend, 36, {
		font = BOLD,
		bodyFont = PLAIN,
		ink = INK,
		muted = MUTED,
		good = GREEN,
		bodySize = 14,
	})

	explorer = makePanel("Explorer", "Explorer")
	explorerList = makeList(explorer)
	buildProperties()
	ordersButton = makeButton(properties, "OrdersButton", "Order hardware", 15, BLUE, Color3.new(1, 1, 1))
	ordersButton.Position = UDim2.fromOffset(8, 26 + 26 * #PROPERTIES + 24)
	ordersButton.Size = UDim2.new(1, -106, 0, 36)
	ordersButton.Activated:Connect(function()
		if ordersButton.Active then
			ordersWindow.open()
		end
	end)
	teamButton = makeButton(properties, "TeamButton", "Team", 15, BLUE, Color3.new(1, 1, 1))
	teamButton.AnchorPoint = Vector2.new(1, 0)
	teamButton.Position = UDim2.new(1, -8, 0, 26 + 26 * #PROPERTIES + 24)
	teamButton.Size = UDim2.fromOffset(82, 36)
	teamButton.Activated:Connect(function()
		if teamButton.Active then
			teamWindow.open()
		end
	end)
	output = makePanel("Output", "Output")
	outputList = makeList(output)
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, 10)
	inset.Parent = outputList
	buildNewGame(handlers.publish)
	picker = ThemePicker.Build(root, {
		panel = PANEL,
		tile = HEADER,
		ink = INK,
		edge = EDGE,
		chosen = SELECTED,
		close = RED,
		font = BOLD,
		dims = true,
	})

	gamesWindow = MyGamesWindow.Build(root, {
		panel = PANEL,
		tile = HEADER,
		ink = INK,
		muted = MUTED,
		edge = EDGE,
		chosen = SELECTED,
		go = GREEN,
		good = GREEN,
		warn = ORANGE,
		off = Color3.fromRGB(128, 134, 142),
		close = RED,
		font = BOLD,
		bodyFont = PLAIN,
	}, {
		select = handlers.selectGame,
		make = function()
			setMakingGame(true)
		end,
		replace = function(gameId: number)
			setMakingGame(true, gameId)
		end,
	})
	ordersWindow = OrdersWindow.Build(root, {
		panel = PANEL,
		tile = HEADER,
		ink = INK,
		muted = MUTED,
		edge = EDGE,
		plain = Color3.fromRGB(88, 96, 108),
		go = GREEN,
		good = GREEN,
		bad = RED,
		off = Color3.fromRGB(176, 181, 188),
		close = RED,
		font = BOLD,
		bodyFont = PLAIN,
	}, handlers.order)
	teamWindow = TeamWindow.Build(root, {
		panel = PANEL,
		tile = HEADER,
		ink = INK,
		muted = MUTED,
		edge = EDGE,
		plain = Color3.fromRGB(88, 96, 108),
		go = GREEN,
		good = GREEN,
		bad = RED,
		off = Color3.fromRGB(128, 134, 142),
		close = RED,
		font = BOLD,
		bodyFont = PLAIN,
	}, handlers.hire)
	extrasWindow = ExtrasWindow.Build(root, {
		panel = PANEL,
		tile = HEADER,
		ink = INK,
		muted = MUTED,
		edge = EDGE,
		on = GREEN,
		off = Color3.fromRGB(128, 134, 142),
		close = RED,
		font = BOLD,
		bodyFont = PLAIN,
		dims = true,
	}, handlers.setToggle)
	coverWindow = CoverWindow.Build(root, {
		panel = PANEL,
		ink = INK,
		muted = MUTED,
		edge = EDGE,
		chosen = INK,
		plain = Color3.fromRGB(88, 96, 108),
		go = GREEN,
		off = Color3.fromRGB(128, 134, 142),
		close = RED,
		font = BOLD,
		bodyFont = PLAIN,
		dims = true,
	}, handlers.saveCover)
	launchWindow = LaunchWindow.Build(root, {
		panel = PANEL,
		tile = HEADER,
		ink = INK,
		muted = MUTED,
		edge = EDGE,
		go = GREEN,
		plain = BLUE,
		off = Color3.fromRGB(128, 134, 142),
		good = GREEN,
		bad = RED,
		close = RED,
		font = BOLD,
		bodyFont = PLAIN,
		dims = true,
	}, handlers.setHolding, handlers.startLaunch)
	sprintWindow = DevSprintWindow.Build(root, {
		panel = PANEL,
		tile = HEADER,
		ink = INK,
		muted = MUTED,
		edge = EDGE,
		good = GREEN,
		bad = RED,
		close = RED,
		font = BOLD,
		bodyFont = PLAIN,
		dims = true,
	}, handlers.finishSprint)

	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)
	applyLayout()

	local camera = viewport.CurrentCamera :: Camera
	camera.FieldOfView = 52
	return { world = world, camera = camera, stageLabel = stageLabel, clearLabel = clearLabel }
end

function StudioSoftware.SetOpen(open: boolean)
	if not open and titleInput then
		titleInput:ReleaseFocus()
		picker.close()
		sprintWindow.close()
		extrasWindow.close()
		launchWindow.close()
		coverWindow.close()
		gamesWindow.close()
		ordersWindow.close()
		teamWindow.close()
		setMakingGame(false)
	end
	if gui then
		gui.Enabled = open
	end
	if backdrop then
		backdrop.Enabled = open
	end
end

local function setEnabled(button: TextButton, enabled: boolean, color: Color3, textColor: Color3)
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.BackgroundColor3 = if enabled then color else Color3.fromRGB(206, 209, 214)
	button.TextColor3 = if enabled then textColor else Color3.fromRGB(110, 114, 120)
end

local function renderExplorer(snapshot: Types.HostingSnapshot)
	local key = `{snapshot.gameTitle}/{snapshot.gameType}/{table.concat(snapshot.picks, ",")}`
	if key == shownPicks then
		return
	end
	shownPicks = key
	for _, child in explorerList:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local order = 0
	local function addRow(text: string, color: Color3, indent: number)
		order += 1
		local row = makeFrame(explorerList, "Row", PANEL)
		row.LayoutOrder = order
		row.Size = UDim2.new(1, 0, 0, 22)
		local icon = makeFrame(row, "Icon", color)
		icon.Position = UDim2.fromOffset(9 + indent, 5)
		icon.Size = UDim2.fromOffset(12, 12)
		Paper.Border(icon, Color3.fromRGB(90, 94, 100), 1)
		local label = Paper.Label(row, text, PLAIN, 14, INK)
		label.Position = UDim2.fromOffset(28 + indent, 0)
		label.Size = UDim2.new(1, -32 - indent, 1, 0)
		label.TextTruncate = Enum.TextTruncate.AtEnd
	end
	addRow(snapshot.gameTitle, Color3.fromRGB(108, 180, 238), 0)
	addRow(GameTypes.Get(snapshot.gameType).baseName, Color3.fromRGB(88, 199, 146), 18)
	for _, id in snapshot.picks do
		local feature = GameTypes.GetFeature(id)
		if feature then
			addRow(string.gsub(feature.name, " ", ""), ICONS[id] or Color3.fromRGB(200, 204, 210), 18)
		end
	end
end

-- Writes the output log. Called for every snapshot, even while the PC is closed.
function StudioSoftware.Observe(snapshot: Types.HostingSnapshot)
	local before = lastSeen
	local isFull = snapshot.onlineServers > 0
		and snapshot.studioQueued > 0
		and snapshot.studioPlayers >= snapshot.totalCapacity
	lastSeen = {
		gameId = snapshot.gameId,
		online = snapshot.onlineServers,
		full = isFull,
		viral = snapshot.isViral,
		hyped = snapshot.hypeSecondsLeft ~= nil,
		rush = snapshot.rushSecondsLeft ~= nil,
		event = snapshot.eventSecondsLeft ~= nil,
		buildingId = snapshot.buildingId,
	}
	local versionsBefore = lastVersions
	lastVersions = {}
	for _, each in snapshot.games do
		lastVersions[each.id] = each.version
		if before and each.version > (versionsBefore[each.id] or 0) then
			addLog(`{each.title} {GameTypes.FormatVersion(each.version)} published`, INK)
		end
	end
	if not before then
		return
	end
	local isSameGame = snapshot.gameId == before.gameId
	if isSameGame and snapshot.buildingId and snapshot.buildingId ~= before.buildingId then
		local feature = GameTypes.GetFeature(snapshot.buildingId)
		if feature then
			addLog(`Building {feature.name}...`, INK)
		end
	end
	if snapshot.onlineServers > before.online then
		addLog(`Server online, {snapshot.onlineServers} running`, GREEN)
	elseif snapshot.onlineServers < before.online then
		addLog(`Server went offline, {snapshot.onlineServers} still running`, RED)
	end
	if isFull and not before.full and os.clock() - lastFullLog > FULL_LOG_SECONDS then
		lastFullLog = os.clock()
		addLog("Servers are full and players are waiting. Add another server.", ORANGE)
	end
	-- The rest is about the game on the PC, so switching to another one isn't news.
	if not isSameGame then
		return
	end
	if snapshot.eventSecondsLeft and not before.event then
		addLog(`{Launches.GetEvent(snapshot.gameType).name} started`, BLUE)
	elseif not snapshot.eventSecondsLeft and before.event then
		addLog("Your event is over", INK)
	end
	if snapshot.rushSecondsLeft and not before.rush then
		addLog(`Launch crowd: {snapshot.rushAdmitted} got in, {snapshot.queuedPlayers} waiting`, if snapshot.queuedPlayers > 0 then ORANGE else GREEN)
	end
	if snapshot.isViral and not before.viral then
		addLog("Your game is going viral!", BLUE)
	end
	if snapshot.hypeSecondsLeft and not before.hyped then
		addLog(`Launch Hype started, {Paper.Clock(snapshot.hypeSecondsLeft)} of extra players`, BLUE)
	end
end

function StudioSoftware.Render(state: StudioBoard.State)
	if not gui then
		return
	end
	latestState = state
	local snapshot = state.snapshot
	local isPublished = snapshot ~= nil and snapshot.hasPublishedGame
	newGame.Visible = not isPublished or isMakingGame
	cancelButton.Visible = isPublished
	trend.Visible = not newGame.Visible and (not isCompact or activePanel == "Game") -- the window would half cover it
	cashLabel.Text = Paper.Money(if snapshot then snapshot.cash else 0)
	trendPanel.render(snapshot)
	sprintWindow.render(snapshot)
	extrasWindow.render(snapshot, state.busy)
	launchWindow.render(snapshot, state.busy)
	coverWindow.render(snapshot, state.busy)
	gamesWindow.render(snapshot, state.busy)
	ordersWindow.render(snapshot, state.busy)
	teamWindow.render(snapshot, state.busy, state.message, state.messageIsError)
	sprintButton.Visible = snapshot ~= nil and snapshot.sprint ~= nil
	taskLabel.Position = UDim2.fromOffset(if sprintButton.Visible then 262 else 142, 0)
	toolboxNote.Size = UDim2.new(1, if not isCompact then -20 elseif sprintButton.Visible then -252 else -132, 0, 36)
	incomeLabel.Text = if snapshot then `+{Paper.Money(snapshot.studioCashPerTick)} / sec` else ""
	local powered = snapshot ~= nil and snapshot.hasPoweredComputer
	setEnabled(playButton, isPublished and powered, GREEN, Color3.new(1, 1, 1))
	setEnabled(skinButton, isPublished and powered and not state.busy, HEADER, INK)
	setEnabled(coverButton, isPublished and powered and not state.busy, HEADER, INK)
	setEnabled(extrasButton, isPublished and powered and not state.busy, HEADER, INK)
	setEnabled(launchButton, isPublished and powered and not state.busy, ORANGE, Color3.new(1, 1, 1))
	launchButton.Text = if snapshot and isPublished then LaunchWindow.GetButtonText(snapshot) else "Launch"
	local hasOffice = Buildings.GetLevel(localPlayer) >= Buildings.OFFICE
	ordersButton.Visible = hasOffice
	teamButton.Visible = hasOffice
	setEnabled(ordersButton, powered, BLUE, Color3.new(1, 1, 1))
	setEnabled(teamButton, snapshot ~= nil, BLUE, Color3.new(1, 1, 1))
	setEnabled(gamesButton, isPublished and powered, HEADER, INK)

	local replaced: Types.GameSummary? = nil
	if snapshot and replaceId then
		for _, each in snapshot.games do
			if each.id == replaceId then
				replaced = each
			end
		end
	end
	local isReplacedBusy = replaced ~= nil and (replaced.updateSecondsLeft ~= nil or replaced.isLaunching)
	local warning = if replaced
		then `This replaces {replaced.title} ({GameTypes.Get(replaced.gameType).name} {GameTypes.FormatVersion(replaced.version)}) and its cover for good.`
		else nil
	newGameStatus.Text = if state.message ~= "" then state.message
		elseif not powered then "The PC has no power. Plug it in first."
		else warning or `{TrendPanel.GetLine(Team.GetTrendPercent(if snapshot then snapshot.team else {}))}.\nPlayers show up once a server is running.`
	newGameStatus.TextColor3 = if state.message ~= "" and not state.messageIsError then GREEN
		elseif powered and not state.messageIsError and not warning then MUTED
		else RED
	publishButton.Text = if state.busy then "Publishing..."
		elseif not warning then "Publish"
		elseif replaceConfirmed then "Yes, replace it"
		else "Replace game"
	setEnabled(publishButton, powered and not state.busy and not isReplacedBusy, if warning then RED else GREEN, Color3.new(1, 1, 1))

	if not snapshot or not isPublished then
		titleText.Text = "Blok Studio"
		toolboxHeader.Text = "Toolbox"
		toolboxNote.Text = ""
		taskLabel.Text = ""
		for _, item in items do
			item.frame.Visible = false
		end
		for _, value in propertyValues do
			value.Text = ""
		end
		return
	end

	titleText.Text = `{snapshot.gameTitle} {GameTypes.FormatVersion(snapshot.version)} - Blok Studio`
	local building = if snapshot.buildingId then GameTypes.GetFeature(snapshot.buildingId) else nil
	local nextVersion = snapshot.version + snapshot.heldCount + 1
	local needsRam = nextVersion > snapshot.maxVersion
	local block = Launches.GetBlock(snapshot.heldCount, if snapshot.launch then snapshot.launch.kind else nil)
	local canAfford = snapshot.cash >= snapshot.updateCost
	local cost = Paper.Money(snapshot.updateCost)
	toolboxHeader.Text = `Toolbox: next update, {cost}, {math.ceil(snapshot.updateSeconds)}s`
	local task = if building then `Building {building.name}... {math.ceil(snapshot.updateSecondsLeft or 0)}s{if snapshot.gameType == "obby" then ", or beat your game" else ""}`
		elseif block then block
		elseif needsRam then `This PC needs {BuildRules.GetRamForVersion(nextVersion)} for the next update.`
		elseif not canAfford then `The next update costs {cost}.`
		else "Pick one to add to your game."
	toolboxNote.Text = if state.message ~= "" then state.message else task
	toolboxNote.TextColor3 = if state.message == "" then MUTED elseif state.messageIsError then RED else GREEN
	taskLabel.Text = if state.message ~= "" then state.message elseif building then task else ""
	taskLabel.TextColor3 = if state.messageIsError and state.message ~= "" then RED else INK

	local canPick = not building and not block and not needsRam and canAfford and powered and not state.busy
	local offerCount = Team.GetOfferCount(snapshot.team)
	local offers = GameTypes.GetOffers(snapshot.gameType, snapshot.builtPicks, offerCount)
	if offerCount ~= shownOffers then
		shownOffers = offerCount
		applyLayout()
	end
	for index, item in items do
		local feature = offers[index]
		item.frame.Visible = feature ~= nil
		if feature and (item.featureId ~= feature.id or item.theme ~= snapshot.theme) then
			item.featureId = feature.id
			item.theme = snapshot.theme
			item.name.Text = feature.name
			item.summary.Text = feature.summary
			item.bonus.Text = GameTypes.FormatBonus(feature)
			StagePictures.Show(item.picture, feature, snapshot.theme)
		elseif not feature then
			item.featureId = nil
		end
		setEnabled(item.button, canPick, HEADER, INK)
	end

	renderExplorer(snapshot)
	propertyValues.Playing.Text = if #snapshot.games > 1
		then `{snapshot.activePlayers} here, {snapshot.studioPlayers} / {snapshot.totalCapacity} total`
		else `{snapshot.activePlayers} / {snapshot.totalCapacity}`
	propertyValues.Waiting.Text = tostring(snapshot.queuedPlayers)
	propertyValues.CashPerSecond.Text = Paper.Money(snapshot.cashPerTick)
	propertyValues.ServersOnline.Text = tostring(snapshot.onlineServers)
	propertyValues.Memory.Text = if snapshot.maxVersion == math.huge
		then "Any update"
		else `Up to {GameTypes.FormatVersion(snapshot.maxVersion)}`
	propertyValues.Status.Text = state.healthTitle
	propertyValues.Status.TextColor3 = state.healthColor
end

return StudioSoftware
