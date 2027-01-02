--!strict

-- The shack's PC screen: one corkboard with the game's photo, its numbers, and the updates to choose from.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Covers = require(ReplicatedStorage.Shared.Covers)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Launches = require(ReplicatedStorage.Shared.Launches)
local Team = require(ReplicatedStorage.Shared.Team)
local Rebirths = require(ReplicatedStorage.Shared.Rebirths)
local Themes = require(ReplicatedStorage.Shared.Themes)
local Types = require(ReplicatedStorage.Shared.Types)
local CoverWindow = require(script.Parent.CoverWindow)
local DevSprintWindow = require(script.Parent.DevSprintWindow)
local ExtrasWindow = require(script.Parent.ExtrasWindow)
local LaunchWindow = require(script.Parent.LaunchWindow)
local Paper = require(script.Parent.Paper)
local StagePictures = require(script.Parent.StagePictures)
local ThemePicker = require(script.Parent.ThemePicker)
local TrendPanel = require(script.Parent.TrendPanel)

export type Handlers = {
	close: () -> (),
	publish: (title: string, gameType: string, replaceId: number?, theme: string) -> boolean, -- true once it is live
	selectGame: (gameId: number) -> boolean, -- true once it is open on the PC
	setTheme: (theme: string) -> (),
	setToggle: (id: string, isOn: boolean) -> (),
	saveCover: (framing: Covers.Framing, badge: string?) -> boolean, -- true once it is saved
	setHolding: (isHolding: boolean) -> (),
	startLaunch: (kind: Launches.Kind) -> (),
	play: () -> (),
	pick: (featureId: string) -> (),
	hire: (roleId: string) -> (), -- from the office PC
	order: (cart: { [string]: number }) -> Types.ActionResult, -- hardware, from the office PC
	finishSprint: (sprintId: number, answer: { string }) -> boolean, -- true if it sped up the update
}

export type State = {
	snapshot: Types.HostingSnapshot?,
	busy: boolean,
	message: string,
	messageIsError: boolean,
	healthTitle: string,
	healthDetail: string,
	healthColor: Color3,
}

-- What the controller needs to animate the photo.
export type Photo = {
	world: WorldModel,
	camera: Camera,
	stageLabel: TextLabel,
	clearLabel: TextLabel,
}

type Card = {
	paper: Paper.Sheet,
	picture: ViewportFrame,
	name: TextLabel,
	summary: TextLabel,
	bonus: TextLabel,
	button: TextButton,
	featureId: string?,
	theme: string?,
}

type Box = { number } -- x, y, width, height
type Layout = {
	size: Vector2,
	photo: Box,
	play: Box,
	skin: Box,
	extras: Box,
	launch: Box,
	cover: Box,
	trend: Box,
	publishTrend: Box, -- where it sits while the publish sheet is up
	note: Box,
	cash: Box,
	list: Box,
	close: Box,
	heading: Box,
	sprint: Box,
	message: Box,
	cards: { Box },
	publish: Box,
	isCompact: boolean,
}

local WIDE: Layout = {
	size = Vector2.new(1370, 650),
	photo = { 30, 34, 470, 306 },
	play = { 386, 270, 140, 54 },
	skin = { 14, 46, 104, 40 },
	extras = { 14, 94, 104, 40 },
	cover = { 14, 142, 104, 40 },
	launch = { 14, 190, 124, 40 },
	trend = { 536, 42, 180, 288 },
	publishTrend = { 958, 176, 180, 288 },
	note = { 744, 40, 256, 292 },
	cash = { 1030, 38, 254, 96 },
	list = { 1042, 160, 300, 170 },
	close = { 1298, 36, 50, 50 },
	heading = { 34, 362, 660, 44 },
	sprint = { 540, 360, 148, 48 },
	message = { 714, 364, 626, 40 },
	cards = { { 34, 422, 412, 212 }, { 479, 422, 412, 212 }, { 924, 422, 412, 212 } },
	publish = { 445, 170, 480, 300 },
	isCompact = false,
}

-- For phones: no update pictures or feature list, so the text can stay readable.
local COMPACT: Layout = {
	size = Vector2.new(780, 372),
	photo = { 14, 14, 262, 162 },
	play = { 190, 126, 100, 42 },
	skin = { 6, 24, 72, 36 },
	extras = { 82, 24, 72, 36 },
	launch = { 548, 216, 118, 40 },
	cover = { 680, 216, 86, 40 },
	trend = { 14, 184, 274, 28 },
	publishTrend = { 170, 336, 440, 30 },
	note = { 304, 14, 226, 196 },
	cash = { 552, 16, 150, 76 },
	list = { 0, 0, 0, 0 },
	close = { 720, 14, 46, 46 },
	heading = { 14, 220, 516, 32 },
	sprint = { 416, 216, 112, 40 },
	message = { 548, 104, 220, 106 },
	cards = { { 14, 262, 242, 102 }, { 269, 262, 242, 102 }, { 524, 262, 242, 102 } },
	publish = { 170, 40, 440, 290 },
	isCompact = true,
}

local StudioBoard = {}

local localPlayer = Players.LocalPlayer
local gui: ScreenGui? = nil
local backdrop: ScreenGui? = nil
local canvas: Frame
local canvasScale: UIScale
local photo: Paper.Sheet
local playButton: TextButton
local skinButton: TextButton
local extrasButton: TextButton
local extrasWindow: ExtrasWindow.Window
local launchButton: TextButton
local coverButton: TextButton
local coverWindow: CoverWindow.Window
local launchWindow: LaunchWindow.Window
local picker: ThemePicker.Picker
local titleLabel: TextLabel
local note: Paper.Sheet
local trend: Paper.Sheet
local trendPanel: TrendPanel.Panel
local trendHeading: TextLabel
local noteLabel: TextLabel
local healthLabel: TextLabel
local cash: Paper.Sheet
local cashLabel: TextLabel
local goalLabel: TextLabel
local list: Paper.Sheet
local listLabel: TextLabel
local closeButton: TextButton
local heading: Paper.Sheet
local headingLabel: TextLabel
local sprintButton: TextButton
local sprintWindow: DevSprintWindow.Window
local messageLabel: TextLabel
local cards: { Card } = {}
local publish: Paper.Sheet
local titleInput: TextBox
local publishStatus: TextLabel
local publishButton: TextButton
local publishSkinButton: TextButton
local publishTheme = Themes.DEFAULT
local shownSnapshot: Types.HostingSnapshot? = nil
local layout = WIDE

local function place(object: GuiObject, box: Box)
	object.Position = UDim2.fromOffset(box[1], box[2])
	object.Size = UDim2.fromOffset(box[3], box[4])
end

local function applyLayout()
	local screen = gui
	if not screen then
		return
	end
	local space = screen.AbsoluteSize
	layout = if space.Y < 520 or space.X < 1000 then COMPACT else WIDE
	local compact = layout.isCompact
	canvas.Size = UDim2.fromOffset(layout.size.X, layout.size.Y)
	canvasScale.Scale = math.min((space.X - 24) / layout.size.X, (space.Y - 24) / layout.size.Y, 1.6)

	place(photo.holder, layout.photo)
	place(playButton, layout.play)
	place(skinButton, layout.skin)
	place(extrasButton, layout.extras)
	place(launchButton, layout.launch)
	place(coverButton, layout.cover)
	place(note.holder, layout.note)
	place(cash.holder, layout.cash)
	place(list.holder, layout.list)
	place(closeButton, layout.close)
	place(heading.holder, layout.heading)
	place(sprintButton, layout.sprint)
	place(messageLabel, layout.message)
	place(publish.holder, layout.publish)

	trendHeading.Visible = not compact
	local tape = trend.sheet:FindFirstChild("Tape") :: Frame
	tape.Visible = not compact
	trendPanel.setCompact(compact)

	titleLabel.TextSize = if compact then 18 else 26
	playButton.TextSize = if compact then 20 else 27
	skinButton.TextSize = if compact then 17 else 22
	extrasButton.TextSize = skinButton.TextSize
	coverButton.TextSize = skinButton.TextSize
	launchButton.TextSize = if compact then 18 else 20
	noteLabel.TextSize = if compact then 21 else 28
	noteLabel.Size = UDim2.new(1, -28, 0, if compact then 104 else 150)
	noteLabel.Position = UDim2.fromOffset(16, if compact then 14 else 26)
	healthLabel.TextSize = if compact then 18 else 22
	healthLabel.Position = UDim2.fromOffset(16, if compact then 118 else 180)
	healthLabel.Size = UDim2.new(1, -28, 1, if compact then -124 else -188)
	cashLabel.TextSize = if compact then 27 else 38
	goalLabel.TextSize = if compact then 16 else 21
	headingLabel.TextSize = if compact then 18 else 24
	sprintButton.TextSize = if compact then 17 else 21
	messageLabel.TextSize = if compact then 18 else 21
	messageLabel.TextWrapped = true

	for index, card in cards do
		place(card.paper.holder, layout.cards[index])
		card.picture.Visible = not compact
		local top = if compact then 6 else 112
		card.name.Position = UDim2.fromOffset(12, top)
		card.name.TextSize = if compact then 18 else 22
		card.summary.Position = UDim2.fromOffset(12, top + (if compact then 22 else 25))
		card.summary.TextSize = if compact then 16 else 20
		card.summary.Size = UDim2.new(1, -24, 0, if compact then 32 else 38)
		card.bonus.TextSize = if compact then 16 else 20
		card.button.Size = UDim2.fromOffset(if compact then 82 else 104, if compact then 32 else 34)
		card.button.TextSize = if compact then 16 else 18
	end
end

local function buildCard(index: number, onPick: (string) -> ()): Card
	local paper = Paper.Sheet(canvas, `Choice{index}`, Paper.PHOTO, if index == 2 then 0.8 else -0.9)
	local sheet = paper.sheet
	Paper.Pin(sheet, UDim2.fromScale(0.5, 0))
	local picture = StagePictures.MakeViewport(sheet)
	picture.Position = UDim2.fromOffset(9, 9)
	picture.Size = UDim2.new(1, -18, 0, 100)
	local name = Paper.Label(sheet, "", Paper.MARKER, 20, Paper.INK)
	name.Size = UDim2.new(1, -24, 0, 24)
	local summary = Paper.Label(sheet, "", Paper.HAND, 17, Paper.MUTED)
	summary.TextWrapped = true
	summary.TextYAlignment = Enum.TextYAlignment.Top
	local bonus = Paper.Label(sheet, "", Paper.MARKER, 18, Paper.GREEN)
	bonus.AnchorPoint = Vector2.new(0, 1)
	bonus.Position = UDim2.new(0, 12, 1, -8)
	bonus.Size = UDim2.new(1, -130, 0, 30)
	local button = Paper.Button(sheet, "PickButton", "Add it", 18, Paper.GREEN_TAG)
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(1, -10, 1, -8)

	local card: Card = {
		paper = paper,
		picture = picture,
		name = name,
		summary = summary,
		bonus = bonus,
		button = button,
		featureId = nil,
		theme = nil,
	}
	button.Activated:Connect(function()
		if card.featureId then
			onPick(card.featureId)
		end
	end)
	return card
end

local function buildPublishSheet(onPublish: (string, string, number?, string) -> boolean)
	publish = Paper.Sheet(canvas, "PublishSheet", Paper.CARD, -0.8)
	local sheet = publish.sheet
	Paper.Tape(sheet, UDim2.fromScale(0.5, 0), 2, 110)
	local title = Paper.Label(sheet, "Put your first obby out there", Paper.MARKER, 24, Paper.INK)
	title.Position = UDim2.fromOffset(24, 24)
	title.Size = UDim2.new(1, -48, 0, 32)
	local prompt = Paper.Label(sheet, "What's it called?", Paper.HAND, 25, Paper.INK)
	prompt.Position = UDim2.fromOffset(24, 70)
	prompt.Size = UDim2.new(1, -48, 0, 26)

	titleInput = Instance.new("TextBox")
	titleInput.Name = "GameTitleInput"
	titleInput.BackgroundColor3 = Color3.new(1, 1, 1)
	titleInput.BorderSizePixel = 0
	titleInput.ClearTextOnFocus = false
	titleInput.Font = Paper.MARKER
	titleInput.PlaceholderText = "Game name"
	titleInput.Position = UDim2.fromOffset(24, 102)
	titleInput.Size = UDim2.new(1, -212, 0, 46)
	titleInput.Text = GameTypes.Get(GameTypes.DEFAULT).defaultTitle
	titleInput.TextColor3 = Paper.BLUE
	titleInput.TextSize = 23
	titleInput.Parent = sheet
	Paper.Border(titleInput, Paper.MUTED, 2)

	publishSkinButton = Paper.Button(sheet, "SkinButton", "", 17, Paper.BLUE)
	publishSkinButton.AnchorPoint = Vector2.new(1, 0)
	publishSkinButton.Position = UDim2.new(1, -24, 0, 102)
	publishSkinButton.Size = UDim2.fromOffset(154, 46)
	local function showSkin()
		publishSkinButton.Text = `Skin: {Themes.Get(publishTheme).name}`
	end
	showSkin()
	publishSkinButton.Activated:Connect(function()
		picker.open(GameTypes.DEFAULT, publishTheme, function(theme: string)
			publishTheme = theme
			showSkin()
		end)
	end)

	publishStatus = Paper.Label(sheet, "", Paper.HAND, 22, Paper.MUTED)
	publishStatus.Position = UDim2.fromOffset(24, 158)
	publishStatus.Size = UDim2.new(1, -48, 0, 50)
	publishStatus.TextWrapped = true
	publishButton = Paper.Button(sheet, "PublishButton", "Publish it", 25, Paper.GREEN_TAG)
	publishButton.AnchorPoint = Vector2.new(0, 1)
	publishButton.Position = UDim2.new(0, 24, 1, -22)
	publishButton.Size = UDim2.new(1, -48, 0, 52)
	publishButton.Activated:Connect(function()
		onPublish(titleInput.Text, GameTypes.DEFAULT, nil, publishTheme)
	end)
end

function StudioBoard.Build(handlers: Handlers): Photo
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local behind = Instance.new("ScreenGui")
	behind.Name = "StudioBoardBackdrop"
	behind.DisplayOrder = 19
	behind.Enabled = false
	behind.ResetOnSpawn = false
	behind.ScreenInsets = Enum.ScreenInsets.None
	behind.Parent = playerGui
	backdrop = behind
	local cork = Instance.new("Frame")
	cork.Name = "Cork"
	cork.BackgroundColor3 = Paper.CORK
	cork.BorderSizePixel = 0
	cork.Size = UDim2.fromScale(1, 1)
	cork.Parent = behind
	Paper.Cork(cork, 220)
	for _, edge in {
		{ Vector2.new(0, 0), UDim2.new(1, 0, 0, 10) },
		{ Vector2.new(0, 1), UDim2.new(1, 0, 0, 10) },
		{ Vector2.new(0, 0), UDim2.new(0, 10, 1, 0) },
		{ Vector2.new(1, 0), UDim2.new(0, 10, 1, 0) },
	} do
		local anchor = edge[1] :: Vector2
		local plank = Instance.new("Frame")
		plank.Name = "WoodFrame"
		plank.AnchorPoint = anchor
		plank.BackgroundColor3 = Paper.WOOD
		plank.BorderSizePixel = 0
		plank.Position = UDim2.fromScale(anchor.X, anchor.Y)
		plank.Size = edge[2] :: UDim2
		plank.ZIndex = 2
		plank.Parent = cork
	end

	local screen = Instance.new("ScreenGui")
	screen.Name = "StudioBoard"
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

	canvas = Instance.new("Frame")
	canvas.Name = "Board"
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.BackgroundTransparency = 1
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	canvas.Parent = screen
	canvasScale = Instance.new("UIScale")
	canvasScale.Parent = canvas

	-- The game's photo
	photo = Paper.Sheet(canvas, "GamePhoto", Paper.PHOTO, -1.3)
	Paper.Tape(photo.sheet, UDim2.fromScale(0.5, 0), 2, 100)
	local viewport = StagePictures.MakeViewport(photo.sheet)
	viewport.Name = "GameViewport"
	viewport.Position = UDim2.fromOffset(11, 11)
	viewport.Size = UDim2.new(1, -22, 1, -61)
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local stageLabel = Paper.Label(viewport, "", Paper.HAND, 18, Paper.INK)
	stageLabel.AnchorPoint = Vector2.new(1, 0)
	stageLabel.BackgroundColor3 = Paper.CARD
	stageLabel.BackgroundTransparency = 0
	stageLabel.Position = UDim2.new(1, -10, 0, 14)
	stageLabel.Size = UDim2.fromOffset(96, 24)
	stageLabel.TextXAlignment = Enum.TextXAlignment.Center
	stageLabel.Visible = false
	local clearLabel = Paper.Label(viewport, "Finished!", Paper.MARKER, 22, Paper.GREEN)
	clearLabel.AnchorPoint = Vector2.new(0, 1)
	clearLabel.BackgroundColor3 = Paper.CARD
	clearLabel.BackgroundTransparency = 0
	clearLabel.TextXAlignment = Enum.TextXAlignment.Center
	clearLabel.Position = UDim2.new(0, 14, 1, -8)
	clearLabel.Size = UDim2.fromOffset(130, 26)
	clearLabel.Visible = false
	titleLabel = Paper.Label(photo.sheet, "", Paper.MARKER, 26, Paper.INK)
	titleLabel.AnchorPoint = Vector2.new(0, 1)
	titleLabel.Position = UDim2.new(0, 14, 1, -6)
	titleLabel.RichText = true
	titleLabel.Size = UDim2.new(1, -120, 0, 40)
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	playButton = Paper.Button(canvas, "PlayGameButton", "Play it", 27, Paper.GREEN_TAG)
	playButton.Rotation = -4
	playButton.ZIndex = 4
	playButton.Activated:Connect(handlers.play)
	skinButton = Paper.Button(canvas, "SkinButton", "Skins", 22, Paper.BLUE)
	skinButton.Rotation = -3
	skinButton.ZIndex = 4
	skinButton.Activated:Connect(function()
		local snapshot = shownSnapshot
		if snapshot then
			picker.open(snapshot.gameType, snapshot.theme, handlers.setTheme)
		end
	end)

	extrasButton = Paper.Button(canvas, "ExtrasButton", "Extras", 22, Paper.BLUE)
	extrasButton.Rotation = -2
	extrasButton.ZIndex = 4
	extrasButton.Activated:Connect(function()
		if extrasButton.Active then
			extrasWindow.open()
		end
	end)

	coverButton = Paper.Button(canvas, "CoverButton", "Cover", 22, Paper.BLUE)
	coverButton.Rotation = -3
	coverButton.ZIndex = 4
	coverButton.Activated:Connect(function()
		if coverButton.Active then
			coverWindow.open()
		end
	end)

	launchButton = Paper.Button(canvas, "LaunchButton", "Launch", 20, Paper.RED_TAG)
	launchButton.Rotation = -2
	launchButton.ZIndex = 4
	launchButton.Activated:Connect(function()
		if launchButton.Active then
			launchWindow.open()
		end
	end)

	-- Today's hot skin
	trend = Paper.Sheet(canvas, "WhatsHot", Paper.CARD, 1)
	Paper.Tape(trend.sheet, UDim2.fromScale(0.5, 0), -3, 70)
	trendHeading = Paper.Label(trend.sheet, "What's hot", Paper.MARKER, 21, Paper.RED)
	trendHeading.Position = UDim2.fromOffset(12, 14)
	trendHeading.Size = UDim2.new(1, -20, 0, 28)
	trendPanel = TrendPanel.Build(trend.sheet, 48, {
		font = Paper.MARKER,
		bodyFont = Paper.HAND,
		ink = Paper.INK,
		muted = Paper.MUTED,
		good = Paper.GREEN,
		bodySize = 19,
	})

	-- How it's going
	note = Paper.Sheet(canvas, "NumbersNote", Paper.STICKY, 1.5)
	Paper.Pin(note.sheet, UDim2.new(0.5, 0, 0, 13))
	noteLabel = Paper.Label(note.sheet, "", Paper.HAND, 24, Paper.INK)
	noteLabel.LineHeight = 1.08
	noteLabel.RichText = true
	noteLabel.TextYAlignment = Enum.TextYAlignment.Top
	healthLabel = Paper.Label(note.sheet, "", Paper.HAND, 20, Paper.INK)
	healthLabel.Name = "HostingStatus"
	healthLabel.TextWrapped = true
	healthLabel.TextYAlignment = Enum.TextYAlignment.Top

	cash = Paper.Sheet(canvas, "Cash", Paper.CARDBOARD, -1)
	cashLabel = Paper.Label(cash.sheet, "$0", Paper.MARKER, 38, Color3.fromRGB(24, 58, 28))
	cashLabel.Position = UDim2.fromOffset(14, 4)
	cashLabel.Size = UDim2.new(1, -20, 0.62, 0)
	goalLabel = Paper.Label(cash.sheet, "", Paper.HAND, 19, Paper.INK)
	goalLabel.AnchorPoint = Vector2.new(0, 1)
	goalLabel.Position = UDim2.new(0, 14, 1, -7)
	goalLabel.Size = UDim2.new(1, -20, 0.32, 0)

	list = Paper.Sheet(canvas, "FeatureList", Paper.CARD, 1.6)
	Paper.Tape(list.sheet, UDim2.new(0, 34, 0, 2), -24, 76)
	for line = 1, 5 do
		local rule = Instance.new("Frame")
		rule.BackgroundColor3 = Color3.fromRGB(172, 200, 224)
		rule.BorderSizePixel = 0
		rule.Position = UDim2.fromOffset(0, 12 + line * 25)
		rule.Size = UDim2.new(1, 0, 0, 1)
		rule.Parent = list.sheet
	end
	listLabel = Paper.Label(list.sheet, "", Paper.HAND, 22, Paper.INK)
	listLabel.Position = UDim2.fromOffset(16, 14)
	listLabel.Size = UDim2.new(1, -28, 1, -18)
	listLabel.LineHeight = 1.2 -- matches the 25-pixel ruled lines
	listLabel.RichText = true
	listLabel.TextWrapped = true
	listLabel.TextYAlignment = Enum.TextYAlignment.Top

	closeButton = Paper.Button(canvas, "CloseButton", "X", 27, Paper.RED_TAG)
	closeButton.Rotation = 3
	closeButton.Activated:Connect(handlers.close)

	-- What to add next
	heading = Paper.Sheet(canvas, "NextHeading", Paper.TAPE, -0.6)
	headingLabel = Paper.Label(heading.sheet, "", Paper.MARKER, 24, Paper.INK)
	headingLabel.Position = UDim2.fromOffset(16, 0)
	headingLabel.RichText = true
	headingLabel.Size = UDim2.new(1, -24, 1, 0)
	sprintButton = Paper.Button(canvas, "SprintButton", "Dev Sprint", 21, Paper.BLUE)
	sprintButton.Rotation = 1.5
	sprintButton.ZIndex = 4
	sprintButton.Activated:Connect(function()
		sprintWindow.open()
	end)
	messageLabel = Paper.Label(canvas, "", Paper.HAND, 21, Paper.INK)
	messageLabel.Name = "Message"
	messageLabel.BackgroundColor3 = Paper.CARD
	messageLabel.BackgroundTransparency = 0
	messageLabel.TextXAlignment = Enum.TextXAlignment.Center
	messageLabel.Visible = false
	table.clear(cards)
	for index = 1, 3 do
		table.insert(cards, buildCard(index, handlers.pick))
	end
	buildPublishSheet(handlers.publish)
	picker = ThemePicker.Build(canvas, {
		panel = Paper.TAPE,
		tile = Paper.PHOTO,
		ink = Paper.INK,
		edge = Paper.CARDBOARD,
		chosen = Paper.GREEN_TAG,
		close = Paper.RED_TAG,
		font = Paper.MARKER,
		dims = false,
	})

	extrasWindow = ExtrasWindow.Build(canvas, {
		panel = Paper.TAPE,
		tile = Paper.PHOTO,
		ink = Paper.INK,
		muted = Paper.MUTED,
		edge = Paper.CARDBOARD,
		on = Paper.GREEN_TAG,
		off = Paper.OFF_TAG,
		close = Paper.RED_TAG,
		font = Paper.MARKER,
		bodyFont = Paper.HAND,
		dims = false,
	}, handlers.setToggle)
	coverWindow = CoverWindow.Build(canvas, {
		panel = Paper.TAPE,
		ink = Paper.INK,
		muted = Paper.MUTED,
		edge = Paper.CARDBOARD,
		chosen = Paper.INK,
		plain = Paper.BLUE,
		go = Paper.GREEN_TAG,
		off = Paper.OFF_TAG,
		close = Paper.RED_TAG,
		font = Paper.MARKER,
		bodyFont = Paper.HAND,
		dims = false,
	}, handlers.saveCover)
	launchWindow = LaunchWindow.Build(canvas, {
		panel = Paper.TAPE,
		tile = Paper.PHOTO,
		ink = Paper.INK,
		muted = Paper.MUTED,
		edge = Paper.CARDBOARD,
		go = Paper.GREEN_TAG,
		plain = Paper.BLUE,
		off = Paper.OFF_TAG,
		good = Paper.GREEN,
		bad = Paper.RED,
		close = Paper.RED_TAG,
		font = Paper.MARKER,
		bodyFont = Paper.HAND,
		dims = false,
	}, handlers.setHolding, handlers.startLaunch)
	sprintWindow = DevSprintWindow.Build(canvas, {
		panel = Paper.CARD,
		tile = Color3.fromRGB(236, 230, 210),
		ink = Paper.INK,
		muted = Paper.MUTED,
		edge = Paper.CARDBOARD,
		good = Paper.GREEN_TAG,
		bad = Paper.RED,
		close = Paper.RED_TAG,
		font = Paper.MARKER,
		bodyFont = Paper.HAND,
		dims = false,
	}, handlers.finishSprint)

	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)
	applyLayout()

	local camera = viewport.CurrentCamera :: Camera
	camera.FieldOfView = 52
	return { world = world, camera = camera, stageLabel = stageLabel, clearLabel = clearLabel }
end

function StudioBoard.SetOpen(open: boolean)
	if not open and titleInput then
		titleInput:ReleaseFocus()
		picker.close()
		sprintWindow.close()
		extrasWindow.close()
		launchWindow.close()
		coverWindow.close()
	end
	if gui then
		gui.Enabled = open
	end
	if backdrop then
		backdrop.Enabled = open
	end
end

local function setEnabled(button: TextButton, enabled: boolean)
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.BackgroundColor3 = if enabled then Paper.GREEN_TAG else Paper.OFF_TAG
end

local function escape(text: string): string
	return (string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

local function renderCards(snapshot: Types.HostingSnapshot, canPick: boolean)
	local offers = GameTypes.GetOffers(snapshot.gameType, snapshot.builtPicks, Team.GetOfferCount(snapshot.team))
	for index, card in cards do
		local feature = offers[index]
		card.paper.holder.Visible = feature ~= nil
		if feature and (card.featureId ~= feature.id or card.theme ~= snapshot.theme) then
			card.featureId = feature.id
			card.theme = snapshot.theme
			card.name.Text = feature.name
			card.summary.Text = feature.summary
			card.bonus.Text = GameTypes.FormatBonus(feature)
			card.bonus.TextColor3 = if feature.cash > 0 then Paper.GREEN else Paper.BLUE
			StagePictures.Show(card.picture, feature, snapshot.theme)
		elseif not feature then
			card.featureId = nil
		end
		setEnabled(card.button, canPick)
	end
end

function StudioBoard.Render(state: State)
	if not gui then
		return
	end
	local snapshot = state.snapshot
	local isPublished = snapshot ~= nil and snapshot.hasPublishedGame
	shownSnapshot = snapshot
	photo.holder.Visible = isPublished
	skinButton.Visible = isPublished
	extrasButton.Visible = isPublished
	launchButton.Visible = isPublished
	coverButton.Visible = isPublished
	playButton.Visible = isPublished
	note.holder.Visible = isPublished
	list.holder.Visible = isPublished and not layout.isCompact
	heading.holder.Visible = isPublished
	publish.holder.Visible = not isPublished
	place(trend.holder, if isPublished then layout.trend else layout.publishTrend)
	trendPanel.render(snapshot)
	sprintWindow.render(snapshot)
	extrasWindow.render(snapshot, state.busy)
	launchWindow.render(snapshot, state.busy)
	coverWindow.render(snapshot, state.busy)
	sprintButton.Visible = snapshot ~= nil and snapshot.sprint ~= nil

	messageLabel.Text = state.message
	messageLabel.TextColor3 = if state.messageIsError then Paper.RED else Paper.GREEN
	messageLabel.Visible = state.message ~= "" and isPublished
	cashLabel.Text = Paper.Money(if snapshot then snapshot.cash else 0)
	goalLabel.Text = `saving for the office: {Paper.Money((Rebirths.GetNext(0) :: Rebirths.Studio).cost)}`

	if not snapshot or not isPublished then
		for _, card in cards do
			card.paper.holder.Visible = false
		end
		local powered = snapshot ~= nil and snapshot.hasPoweredComputer
		publishStatus.Text = if state.message ~= "" then state.message
			elseif powered then "It's ready. Players show up once a server is running."
			else "The PC has no power. Plug it in first."
		publishStatus.TextColor3 = if powered and not state.messageIsError then Paper.MUTED else Paper.RED
		publishButton.Text = if state.busy then "Publishing..." else "Publish it"
		setEnabled(publishButton, powered and not state.busy)
		return
	end

	titleLabel.Text = `{escape(snapshot.gameTitle)}  <font color="#B02A1C" size="{if layout.isCompact then 15 else 19}">{GameTypes.FormatVersion(snapshot.version)}</font>`
	setEnabled(playButton, snapshot.hasPoweredComputer)
	skinButton.Active = snapshot.hasPoweredComputer and not state.busy
	extrasButton.Active = skinButton.Active
	launchButton.Active = skinButton.Active
	coverButton.Active = skinButton.Active
	coverButton.BackgroundColor3 = if skinButton.Active then Paper.BLUE else Paper.OFF_TAG
	launchButton.BackgroundColor3 = if skinButton.Active then Paper.RED_TAG else Paper.OFF_TAG
	launchButton.Text = LaunchWindow.GetButtonText(snapshot)
	extrasButton.BackgroundColor3 = if skinButton.Active then Paper.BLUE else Paper.OFF_TAG
	skinButton.BackgroundColor3 = if skinButton.Active then Paper.BLUE else Paper.OFF_TAG
	local queue = if snapshot.queuedPlayers > 0
		then `<font color="#B02A1C">{snapshot.queuedPlayers}</font>`
		else "0"
	noteLabel.Text = `playing: {snapshot.activePlayers} of {snapshot.totalCapacity}\nin line: {queue}{if snapshot.rushSecondsLeft then " (launch!)" elseif snapshot.isViral then " (viral!)" elseif snapshot.hypeSecondsLeft then ` (hype {Paper.Clock(snapshot.hypeSecondsLeft)})` else ""}\nmaking: {Paper.Money(snapshot.cashPerTick)} a sec\nservers: {snapshot.onlineServers} running`
	healthLabel.Text = if layout.isCompact then state.healthTitle else `{state.healthTitle}. {state.healthDetail}`
	healthLabel.TextColor3 = state.healthColor

	local names: { string } = {}
	for _, id in snapshot.picks do
		local feature = GameTypes.GetFeature(id)
		if feature then
			table.insert(names, string.lower(feature.name))
		end
	end
	listLabel.Text = if #names == 0
		then "<b>in the game so far:</b>\nthree platforms. that's it."
		else `<b>in the game so far:</b>\n{table.concat(names, ", ")}`

	local building = if snapshot.buildingId then GameTypes.GetFeature(snapshot.buildingId) else nil
	local nextVersion = snapshot.version + snapshot.heldCount + 1
	local needsRam = nextVersion > snapshot.maxVersion
	local block = Launches.GetBlock(snapshot.heldCount, if snapshot.launch then snapshot.launch.kind else nil)
	local canAfford = snapshot.cash >= snapshot.updateCost
	headingLabel.Text = if building
		then `Building {building.name}... {math.ceil(snapshot.updateSecondsLeft or 0)}s{if snapshot.gameType == "obby" then ", or beat your game" else ""}`
		elseif block then block
		elseif needsRam then `Your PC needs {BuildRules.GetRamForVersion(nextVersion)} to add more`
		else `What do we add next? <font color="#B02A1C">({Paper.Money(snapshot.updateCost)}, {math.ceil(snapshot.updateSeconds)}s{if canAfford then ", pick one" else ", keep saving"})</font>`
	renderCards(snapshot, not building and not block and not needsRam and canAfford and snapshot.hasPoweredComputer and not state.busy)
end

return StudioBoard
