--!strict

-- The office PC screen: game-making software with a toolbox, a game view, and an output log.
-- Small screens show one panel at a time, chosen with tabs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local ObbyVersions = require(ReplicatedStorage.Shared.ObbyVersions)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)
local StagePictures = require(script.Parent.StagePictures)
local StudioBoard = require(script.Parent.StudioBoard)

type Item = {
	frame: Frame,
	picture: ViewportFrame,
	name: TextLabel,
	summary: TextLabel,
	bonus: TextLabel,
	button: TextButton,
	featureId: string?,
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
local toolbox: Frame
local toolboxHeader: TextLabel
local toolboxNote: TextLabel
local gameView: Frame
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
local isCompact = false
local activePanel: PanelName = "Toolbox"
local shownPicks = "?"
local logCount = 0
local lastFullLog = -math.huge
local lastSeen: { version: number, online: number, full: boolean, viral: boolean, buildingId: string? }? = nil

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
	tabs.Size = UDim2.new(1, -190, 0, 34)
	cashLabel.Size = UDim2.new(0, if isCompact then 90 else 200, 0, if isCompact then 44 else 34)
	cashLabel.TextSize = if isCompact then 18 else 26

	local top = TITLE_HEIGHT + ribbonHeight + 6
	local bodyHeight = height - top - 6
	if isCompact then
		for name, panel in { Toolbox = toolbox, Game = gameView, Properties = properties, Output = output } do
			setBox(panel, 6, top, width - 12, bodyHeight)
			panel.Visible = name == activePanel
		end
		explorer.Visible = false
	else
		local left, right = 330, 270
		local logHeight = math.floor(bodyHeight * 0.24)
		local upper = bodyHeight - logHeight - 6
		local propertiesHeight = 26 + 26 * #PROPERTIES + 20
		setBox(toolbox, 6, top, left, upper)
		setBox(gameView, left + 12, top, width - left - right - 24, upper)
		setBox(explorer, width - right - 6, top, right, upper - propertiesHeight - 6)
		setBox(properties, width - right - 6, top + upper - propertiesHeight, right, propertiesHeight)
		setBox(output, 6, top + upper + 6, width - 12, logHeight)
		for _, panel in { toolbox, gameView, explorer, properties, output } do
			panel.Visible = true
		end
	end
	-- Shorter rows on small screens, so all three updates and the note fit without scrolling.
	local rowHeight = if isCompact then math.clamp(math.floor((bodyHeight - 26 - 26) / 3), 56, 92) else 92
	for index, item in items do
		item.frame.Position = UDim2.fromOffset(0, 26 + (index - 1) * rowHeight)
		item.frame.Size = UDim2.new(1, 0, 0, rowHeight)
		item.picture.Size = UDim2.fromOffset(110, rowHeight - 18)
		item.name.Position = UDim2.fromOffset(128, if isCompact then 3 else 8)
		item.summary.Position = UDim2.fromOffset(128, if isCompact then 20 else 27)
		item.summary.Size = UDim2.new(1, if isCompact then -220 else -136, 0, if isCompact then 16 else 30)
		item.bonus.Position = UDim2.new(0, 128, 1, if isCompact then -21 else -32)
		item.bonus.Size = UDim2.new(1, -210, 0, if isCompact then 18 else 24)
	end
	toolboxNote.Position = UDim2.fromOffset(10, 26 + 3 * rowHeight + 5)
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

local function buildNewGame(onPublish: (string) -> ())
	newGame = makeFrame(root, "NewGame", PANEL)
	newGame.AnchorPoint = Vector2.new(0.5, 0.5)
	newGame.Position = UDim2.fromScale(0.5, 0.56)
	newGame.Size = UDim2.fromOffset(400, 210)
	newGame.ZIndex = 8
	Paper.Border(newGame, EDGE, 1)
	local bar = makeFrame(newGame, "Bar", TITLE_BAR)
	bar.Size = UDim2.new(1, 0, 0, 30)
	local heading = Paper.Label(bar, "New game", BOLD, 15, Color3.new(1, 1, 1))
	heading.Position = UDim2.fromOffset(12, 0)
	heading.Size = UDim2.new(1, -24, 1, 0)
	local prompt = Paper.Label(newGame, "Name", BOLD, 15, INK)
	prompt.Position = UDim2.fromOffset(18, 44)
	prompt.Size = UDim2.new(1, -36, 0, 20)
	titleInput = Instance.new("TextBox")
	titleInput.Name = "GameTitleInput"
	titleInput.BackgroundColor3 = Color3.new(1, 1, 1)
	titleInput.BorderSizePixel = 0
	titleInput.ClearTextOnFocus = false
	titleInput.Font = PLAIN
	titleInput.PlaceholderText = "Game name"
	titleInput.Position = UDim2.fromOffset(18, 68)
	titleInput.Size = UDim2.new(1, -36, 0, 34)
	titleInput.Text = Config.DEFAULT_GAME_TITLE
	titleInput.TextColor3 = INK
	titleInput.TextSize = 17
	titleInput.TextXAlignment = Enum.TextXAlignment.Left
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, 10)
	inset.Parent = titleInput
	titleInput.Parent = newGame
	Paper.Border(titleInput, EDGE, 1)
	newGameStatus = Paper.Label(newGame, "", PLAIN, 14, MUTED)
	newGameStatus.Position = UDim2.fromOffset(18, 108)
	newGameStatus.Size = UDim2.new(1, -36, 0, 38)
	newGameStatus.TextWrapped = true
	publishButton = makeButton(newGame, "PublishButton", "Publish", 17, GREEN, Color3.new(1, 1, 1))
	publishButton.AnchorPoint = Vector2.new(1, 1)
	publishButton.Position = UDim2.new(1, -18, 1, -16)
	publishButton.Size = UDim2.fromOffset(130, 38)
	publishButton.Activated:Connect(function()
		onPublish(titleInput.Text)
	end)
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
	taskLabel = Paper.Label(ribbon, "", PLAIN, 16, INK)
	taskLabel.Name = "Task"
	taskLabel.Position = UDim2.fromOffset(142, 0)
	taskLabel.Size = UDim2.new(1, -380, 1, 0)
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
	for index = 1, 3 do
		table.insert(items, buildItem(index, handlers.pick))
	end
	toolboxNote = Paper.Label(toolbox, "", PLAIN, 14, MUTED)
	toolboxNote.Position = UDim2.fromOffset(10, 26 + 3 * 92 + 8)
	toolboxNote.Size = UDim2.new(1, -20, 0, 36)
	toolboxNote.TextWrapped = true
	toolboxNote.TextYAlignment = Enum.TextYAlignment.Top

	gameView = makePanel("GameView", "Game")
	local viewport = StagePictures.MakeViewport(gameView)
	viewport.Name = "ObbyViewport"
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
	clearLabel.Position = UDim2.new(0, 12, 1, -8)
	clearLabel.Size = UDim2.fromOffset(130, 24)
	clearLabel.Visible = false

	explorer = makePanel("Explorer", "Explorer")
	explorerList = makeList(explorer)
	buildProperties()
	output = makePanel("Output", "Output")
	outputList = makeList(output)
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, 10)
	inset.Parent = outputList
	buildNewGame(handlers.publish)

	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)
	applyLayout()

	local camera = viewport.CurrentCamera :: Camera
	camera.FieldOfView = 52
	return { world = world, camera = camera, stageLabel = stageLabel, clearLabel = clearLabel }
end

function StudioSoftware.SetOpen(open: boolean)
	if not open and titleInput then
		titleInput:ReleaseFocus()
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
	local key = `{snapshot.gameTitle}/{table.concat(snapshot.picks, ",")}`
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
	addRow("Platforms", Color3.fromRGB(88, 199, 146), 18)
	for _, id in snapshot.picks do
		local feature = ObbyVersions.GetFeature(id)
		if feature then
			addRow(string.gsub(feature.name, " ", ""), ICONS[id] or Color3.fromRGB(200, 204, 210), 18)
		end
	end
end

-- Writes the output log. Called for every snapshot, even while the PC is closed.
function StudioSoftware.Observe(snapshot: Types.HostingSnapshot)
	local before = lastSeen
	local isFull = snapshot.onlineServers > 0
		and snapshot.queuedPlayers > 0
		and snapshot.activePlayers >= snapshot.totalCapacity
	lastSeen = {
		version = snapshot.version,
		online = snapshot.onlineServers,
		full = isFull,
		viral = snapshot.isViral,
		buildingId = snapshot.buildingId,
	}
	if not before then
		return
	end
	if snapshot.version > before.version then
		addLog(`{snapshot.gameTitle} {ObbyVersions.FormatVersion(snapshot.version)} published`, INK)
	end
	if snapshot.buildingId and snapshot.buildingId ~= before.buildingId then
		local feature = ObbyVersions.GetFeature(snapshot.buildingId)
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
	if snapshot.isViral and not before.viral then
		addLog("Your game is going viral!", BLUE)
	end
end

function StudioSoftware.Render(state: StudioBoard.State)
	if not gui then
		return
	end
	local snapshot = state.snapshot
	local isPublished = snapshot ~= nil and snapshot.hasPublishedGame
	newGame.Visible = not isPublished
	cashLabel.Text = Paper.Money(if snapshot then snapshot.cash else 0)
	incomeLabel.Text = if snapshot then `+{Paper.Money(snapshot.cashPerTick)} / sec` else ""
	local powered = snapshot ~= nil and snapshot.hasPoweredComputer
	setEnabled(playButton, isPublished and powered, GREEN, Color3.new(1, 1, 1))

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
		newGameStatus.Text = if state.message ~= "" then state.message
			elseif powered then "Players show up once a server is running."
			else "The PC has no power. Plug it in first."
		newGameStatus.TextColor3 = if powered and not state.messageIsError then MUTED else RED
		publishButton.Text = if state.busy then "Publishing..." else "Publish"
		setEnabled(publishButton, powered and not state.busy, GREEN, Color3.new(1, 1, 1))
		return
	end

	titleText.Text = `{snapshot.gameTitle} {ObbyVersions.FormatVersion(snapshot.version)} - Blok Studio`
	local building = if snapshot.buildingId then ObbyVersions.GetFeature(snapshot.buildingId) else nil
	local needsRam = snapshot.version + 1 > snapshot.maxVersion
	local canAfford = snapshot.cash >= snapshot.updateCost
	local cost = Paper.Money(snapshot.updateCost)
	toolboxHeader.Text = `Toolbox: next update, {cost}`
	local task = if building then `Building {building.name}... {math.ceil(snapshot.updateSecondsLeft or 0)}s`
		elseif needsRam then `This PC needs {BuildRules.GetRamForVersion(snapshot.version + 1)} for the next update.`
		elseif not canAfford then `The next update costs {cost}.`
		else "Pick one to add to your game."
	toolboxNote.Text = if state.message ~= "" then state.message else task
	toolboxNote.TextColor3 = if state.message == "" then MUTED elseif state.messageIsError then RED else GREEN
	taskLabel.Text = if state.message ~= "" then state.message elseif building then task else ""
	taskLabel.TextColor3 = if state.messageIsError and state.message ~= "" then RED else INK

	local canPick = not building and not needsRam and canAfford and powered and not state.busy
	local offers = ObbyVersions.GetOffers(snapshot.picks)
	for index, item in items do
		local feature = offers[index]
		item.frame.Visible = feature ~= nil
		if feature and item.featureId ~= feature.id then
			item.featureId = feature.id
			item.name.Text = feature.name
			item.summary.Text = feature.summary
			item.bonus.Text = ObbyVersions.FormatBonus(feature)
			StagePictures.Show(item.picture, feature)
		elseif not feature then
			item.featureId = nil
		end
		setEnabled(item.button, canPick, HEADER, INK)
	end

	renderExplorer(snapshot)
	propertyValues.Playing.Text = `{snapshot.activePlayers} / {snapshot.totalCapacity}`
	propertyValues.Waiting.Text = tostring(snapshot.queuedPlayers)
	propertyValues.CashPerSecond.Text = Paper.Money(snapshot.cashPerTick)
	propertyValues.ServersOnline.Text = tostring(snapshot.onlineServers)
	propertyValues.Memory.Text = if snapshot.maxVersion == math.huge
		then "Any update"
		else `Up to {ObbyVersions.FormatVersion(snapshot.maxVersion)}`
	propertyValues.Status.Text = state.healthTitle
	propertyValues.Status.TextColor3 = state.healthColor
end

return StudioSoftware
