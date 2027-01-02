--!strict

-- The office PC's My Games window: every game the studio has live, which one is open, and room for new ones.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Covers = require(ReplicatedStorage.Shared.Covers)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Types = require(ReplicatedStorage.Shared.Types)
local CoverPicture = require(script.Parent.CoverPicture)
local Paper = require(script.Parent.Paper)

export type Style = {
	panel: Color3,
	tile: Color3,
	ink: Color3,
	muted: Color3,
	edge: Color3,
	chosen: Color3,
	go: Color3,
	good: Color3,
	warn: Color3,
	off: Color3,
	close: Color3,
	font: Enum.Font,
	bodyFont: Enum.Font,
}
export type Actions = {
	select: (gameId: number) -> boolean, -- true once it's open
	make: () -> (), -- a new game in an empty slot
	replace: (gameId: number) -> (), -- a new game over this one
}
export type Window = {
	open: () -> (),
	close: () -> (),
	render: (snapshot: Types.HostingSnapshot?, busy: boolean) -> (),
}
type Card = {
	frame: Frame,
	border: UIStroke,
	picture: CoverPicture.Picture,
	title: TextLabel,
	kind: TextLabel,
	players: TextLabel,
	status: TextLabel,
	openButton: TextButton,
	replaceButton: TextButton,
	emptyLabel: TextLabel,
	newButton: TextButton,
	gameId: number?,
}

local CARD = Vector2.new(232, 284)
local PICTURE = Vector2.new(224, 126)
local GAP = 12
local TOP = 52

local MyGamesWindow = {}

local function setEnabled(button: TextButton, enabled: boolean, color: Color3, off: Color3)
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.BackgroundColor3 = if enabled then color else off
end

-- A game with no cover shows how it looks now, without a badge.
local function getPicture(summary: Types.GameSummary, gpuTier: number): Covers.Cover
	return summary.cover or {
		version = summary.version,
		picks = summary.picks,
		layout = summary.layout,
		toggles = summary.toggles,
		theme = summary.theme,
		gpuTier = gpuTier,
		framing = Covers.GetDefaultFraming(summary.gameType),
	}
end

-- Fits itself to `parent`, which should be the whole PC screen.
function MyGamesWindow.Build(parent: GuiObject, style: Style, actions: Actions): Window
	local cover = Instance.new("TextButton")
	cover.Name = "MyGamesWindow"
	cover.AutoButtonColor = false
	cover.BackgroundColor3 = Color3.new(0, 0, 0)
	cover.BackgroundTransparency = 0.55
	cover.BorderSizePixel = 0
	cover.Size = UDim2.fromScale(1, 1)
	cover.Text = ""
	cover.Visible = false
	cover.ZIndex = 30
	cover.Parent = parent

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Active = true
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.BackgroundColor3 = style.panel
	panel.BorderSizePixel = 0
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Parent = cover
	Paper.Border(panel, style.edge, 1)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local heading = Paper.Label(panel, "My games", style.font, 24, style.ink)
	heading.Position = UDim2.fromOffset(16, 8)
	heading.Size = UDim2.fromOffset(140, 34)
	local total = Paper.Label(panel, "", style.bodyFont, 16, style.muted)
	total.Name = "Total"
	total.Position = UDim2.fromOffset(160, 10)
	total.Size = UDim2.new(1, -226, 0, 34)
	local closeButton = Paper.Button(panel, "CloseButton", "X", 20, style.close)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Font = style.font
	closeButton.Position = UDim2.new(1, -10, 0, 6)
	closeButton.Size = UDim2.fromOffset(40, 36)

	local latest: Types.HostingSnapshot? = nil
	local isBusy = false
	local cards: { Card } = {}

	local function close()
		cover.Visible = false
	end
	local function fit()
		local base, size = parent.Size, panel.Size
		if size.X.Offset > 0 then
			scale.Scale = math.min((base.X.Offset - 16) / size.X.Offset, (base.Y.Offset - 12) / size.Y.Offset, 1.5)
		end
	end

	local function buildCard(index: number): Card
		local frame = Instance.new("Frame")
		frame.Name = `Game{index}`
		frame.BackgroundColor3 = style.tile
		frame.BorderSizePixel = 0
		frame.Position = UDim2.fromOffset(16 + (index - 1) * (CARD.X + GAP), TOP)
		frame.Size = UDim2.fromOffset(CARD.X, CARD.Y)
		frame.Parent = panel
		Paper.Border(frame, style.edge, 1)
		local picture = CoverPicture.Build(frame)
		picture.viewport.Position = UDim2.fromOffset(4, 4)
		picture.viewport.Size = UDim2.fromOffset(PICTURE.X, PICTURE.Y)
		local function addLine(y: number, height: number, font: Enum.Font, size: number, color: Color3): TextLabel
			local label = Paper.Label(frame, "", font, size, color)
			label.Position = UDim2.fromOffset(10, y)
			label.Size = UDim2.new(1, -20, 0, height)
			label.TextTruncate = Enum.TextTruncate.AtEnd
			return label
		end
		local function addButton(name: string, text: string, color: Color3): TextButton
			local button = Paper.Button(frame, name, text, 16, color)
			button.AnchorPoint = Vector2.new(0, 1)
			button.Font = style.font
			button.Position = UDim2.new(0, 8, 1, -8)
			button.Size = UDim2.new(1, -16, 0, 38)
			return button
		end
		local emptyLabel = addLine(0, CARD.Y - 50, style.bodyFont, 18, style.muted)
		emptyLabel.Text = "Empty slot"
		emptyLabel.TextXAlignment = Enum.TextXAlignment.Center
		local card: Card = {
			frame = frame,
			border = frame:FindFirstChildOfClass("UIStroke") :: UIStroke,
			picture = picture,
			title = addLine(134, 24, style.font, 18, style.ink),
			kind = addLine(158, 20, style.bodyFont, 15, style.muted),
			players = addLine(179, 20, style.bodyFont, 15, style.ink),
			status = addLine(200, 20, style.bodyFont, 15, style.good),
			openButton = addButton("OpenButton", "Open", style.go),
			replaceButton = addButton("ReplaceButton", "Replace", style.close),
			emptyLabel = emptyLabel,
			newButton = addButton("NewGameButton", "New game", style.go),
			gameId = nil,
		}
		card.replaceButton.AnchorPoint = Vector2.new(1, 1)
		card.replaceButton.Position = UDim2.new(1, -8, 1, -8)
		card.replaceButton.Size = UDim2.new(0.5, -12, 0, 38)
		card.openButton.Activated:Connect(function()
			if card.openButton.Active and card.gameId and actions.select(card.gameId) then
				close()
			end
		end)
		card.replaceButton.Activated:Connect(function()
			if card.replaceButton.Active and card.gameId then
				close()
				actions.replace(card.gameId)
			end
		end)
		card.newButton.Activated:Connect(function()
			if card.newButton.Active then
				close()
				actions.make()
			end
		end)
		return card
	end

	local function refreshCard(card: Card, summary: Types.GameSummary?, snapshot: Types.HostingSnapshot)
		local isFull = #snapshot.games >= snapshot.gameSlots
		local canAct = snapshot.hasPoweredComputer and not isBusy
		local isOpen = summary ~= nil and summary.id == snapshot.gameId
		card.gameId = if summary then summary.id else nil
		card.picture.viewport.Visible = summary ~= nil
		for _, object in { card.title, card.kind, card.players, card.status, card.openButton } :: { GuiObject } do
			object.Visible = summary ~= nil
		end
		card.replaceButton.Visible = summary ~= nil and isFull
		card.emptyLabel.Visible = summary == nil
		card.newButton.Visible = summary == nil
		card.border.Color = if isOpen then style.chosen else style.edge
		card.border.Thickness = if isOpen then 3 else 1
		if not summary then
			setEnabled(card.newButton, canAct, style.go, style.off)
			return
		end
		card.picture.show(summary.gameType, getPicture(summary, snapshot.pcTiers.gpu))
		card.title.Text = summary.title
		card.kind.Text = `{GameTypes.Get(summary.gameType).name} {GameTypes.FormatVersion(summary.version)}`
		card.players.Text = `{summary.activePlayers} playing{if summary.queuedPlayers > 0 then `, {summary.queuedPlayers} in line` else ""}`
		local secondsLeft = summary.updateSecondsLeft
		card.status.Text = if secondsLeft then `Building an update, {math.ceil(secondsLeft)}s`
			elseif summary.isLaunching then "Launching!"
			else `+{Paper.Money(summary.cashPerTick)} a second`
		card.status.TextColor3 = if secondsLeft or summary.isLaunching then style.warn else style.good
		card.openButton.Text = if isOpen then "Open now" else "Open"
		card.openButton.Size = if isFull then UDim2.new(0.5, -12, 0, 38) else UDim2.new(1, -16, 0, 38)
		setEnabled(card.openButton, canAct and not isOpen, style.go, style.off)
		setEnabled(card.replaceButton, canAct and not secondsLeft and not summary.isLaunching, style.close, style.off)
	end

	local function refresh()
		local snapshot = latest
		if not snapshot or not snapshot.hasPublishedGame then
			close()
			return
		end
		local count = math.max(snapshot.gameSlots, #snapshot.games)
		if #cards ~= count then
			for _, card in cards do
				card.frame:Destroy()
			end
			table.clear(cards)
			for index = 1, count do
				table.insert(cards, buildCard(index))
			end
			panel.Size = UDim2.fromOffset(32 + count * CARD.X + (count - 1) * GAP, TOP + CARD.Y + 16)
			fit()
		end
		total.Text = `All your games share {snapshot.totalCapacity} player slots. {snapshot.studioPlayers} in use, +{Paper.Money(snapshot.studioCashPerTick)} a second.`
		for index, card in cards do
			refreshCard(card, snapshot.games[index], snapshot)
		end
	end

	closeButton.Activated:Connect(close)
	cover.Activated:Connect(close)
	parent:GetPropertyChangedSignal("Size"):Connect(fit)

	return {
		open = function()
			cover.Visible = true
			refresh()
		end,
		close = close,
		render = function(snapshot: Types.HostingSnapshot?, busy: boolean)
			latest = snapshot
			isBusy = busy
			if cover.Visible then
				refresh()
			end
		end,
	}
end

return MyGamesWindow
