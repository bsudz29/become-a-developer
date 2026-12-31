--!strict

-- The panel on the PC where players choose which update to build next.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ObbyVersions = require(ReplicatedStorage.Shared.ObbyVersions)

type Card = {
	frame: Frame,
	name: TextLabel,
	summary: TextLabel,
	bonus: TextLabel,
	button: TextButton,
	featureId: string?,
}

local WINDOW_BG = Color3.fromRGB(234, 232, 226)
local PANEL_BG = Color3.fromRGB(247, 246, 242)
local BORDER = Color3.fromRGB(154, 152, 145)
local INK_TEXT = Color3.fromRGB(34, 36, 40)
local MUTED_TEXT = Color3.fromRGB(98, 100, 104)
local PLAYERS_COLOR = Color3.fromRGB(52, 108, 168)
local CASH_COLOR = Color3.fromRGB(56, 134, 78)
local DISABLED_BTN = Color3.fromRGB(168, 166, 158)

local UpdateChooser = {}

local panel: Frame? = nil
local cards: { Card } = {}
local canBuild = false

local function makeText(parent: Instance, font: Enum.Font, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = font
	label.Text = ""
	label.TextColor3 = color
	label.TextSize = size
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function makeButton(parent: Instance, text: string, color: Color3): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = Enum.Font.SourceSansBold
	button.Text = text
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextSize = 18
	button.Parent = parent
	return button
end

local function makeCard(parent: Instance, order: number, onPick: (string) -> ()): Card
	local frame = Instance.new("Frame")
	frame.Name = `Choice{order}`
	frame.LayoutOrder = order
	frame.BackgroundColor3 = PANEL_BG
	frame.BorderSizePixel = 0
	frame.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Color = BORDER
	stroke.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 12)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = frame

	local name = makeText(frame, Enum.Font.SourceSansBold, 21, INK_TEXT)
	name.Size = UDim2.new(1, 0, 0, 26)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local summary = makeText(frame, Enum.Font.SourceSans, 16, MUTED_TEXT)
	summary.Position = UDim2.fromOffset(0, 30)
	summary.Size = UDim2.new(1, 0, 1, -108)
	summary.TextYAlignment = Enum.TextYAlignment.Top
	local bonus = makeText(frame, Enum.Font.SourceSansBold, 19, PLAYERS_COLOR)
	bonus.AnchorPoint = Vector2.new(0, 1)
	bonus.Position = UDim2.new(0, 0, 1, -50)
	bonus.Size = UDim2.new(1, 0, 0, 24)
	local button = makeButton(frame, "Build", CASH_COLOR)
	button.Name = "BuildUpdateButton"
	button.AnchorPoint = Vector2.new(0, 1)
	button.Position = UDim2.fromScale(0, 1)
	button.Size = UDim2.new(1, 0, 0, 44)

	local card: Card = { frame = frame, name = name, summary = summary, bonus = bonus, button = button, featureId = nil }
	button.Activated:Connect(function()
		if canBuild and card.featureId then
			UpdateChooser.SetOpen(false)
			onPick(card.featureId)
		end
	end)
	return card
end

function UpdateChooser.SetOpen(open: boolean)
	if panel then
		panel.Visible = open and canBuild
	end
end

function UpdateChooser.Refresh(picks: ObbyVersions.Picks, cost: number, canBuildNow: boolean)
	canBuild = canBuildNow
	if not canBuild then
		UpdateChooser.SetOpen(false)
	end
	local offers = ObbyVersions.GetOffers(picks)
	for index, card in cards do
		local feature = offers[index]
		card.frame.Visible = feature ~= nil
		card.featureId = if feature then feature.id else nil
		if feature then
			card.name.Text = feature.name
			card.summary.Text = feature.summary
			card.bonus.Text = ObbyVersions.FormatBonus(feature)
			card.bonus.TextColor3 = if feature.cash > 0 then CASH_COLOR else PLAYERS_COLOR
			card.button.Text = `Build for ${cost}`
			card.button.BackgroundColor3 = if canBuild then CASH_COLOR else DISABLED_BTN
		end
	end
end

function UpdateChooser.Mount(parent: Instance, onPick: (featureId: string) -> ())
	local frame = Instance.new("Frame")
	frame.Name = "UpdateChooser"
	-- Slightly oversized to cover the outlines of the panes underneath.
	frame.Position = UDim2.fromOffset(-2, -2)
	frame.Size = UDim2.new(1, 4, 1, 4)
	frame.BackgroundColor3 = WINDOW_BG
	frame.BorderSizePixel = 0
	frame.Active = true -- keeps clicks off the buttons underneath
	frame.Visible = false
	frame.ZIndex = 10
	frame.Parent = parent

	local heading = makeText(frame, Enum.Font.SourceSansBold, 24, INK_TEXT)
	heading.Size = UDim2.new(1, -120, 0, 40)
	heading.Text = "Choose your next update"
	local cancel = makeButton(frame, "Cancel", DISABLED_BTN)
	cancel.AnchorPoint = Vector2.new(1, 0)
	cancel.Position = UDim2.fromScale(1, 0)
	cancel.Size = UDim2.fromOffset(104, 40)
	cancel.TextColor3 = INK_TEXT
	cancel.Activated:Connect(function()
		UpdateChooser.SetOpen(false)
	end)

	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.new(0.5, 0, 0.5, 25)
	row.Size = UDim2.new(1, -4, 1, -54)
	row.Parent = frame
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(1100, 280)
	limit.Parent = row
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalFlex = Enum.UIFlexAlignment.Fill
	layout.VerticalFlex = Enum.UIFlexAlignment.Fill
	layout.Padding = UDim.new(0, 12)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	table.clear(cards)
	for order = 1, 3 do
		table.insert(cards, makeCard(row, order, onPick))
	end
	panel = frame
end

return UpdateChooser
