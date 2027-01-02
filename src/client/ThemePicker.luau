--!strict

-- The window for choosing a game's skin: one small picture for each, and one click to pick.
-- Both PCs use it with their own colors and fonts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Themes = require(ReplicatedStorage.Shared.Themes)
local Paper = require(script.Parent.Paper)
local StagePictures = require(script.Parent.StagePictures)

export type Style = {
	panel: Color3,
	tile: Color3,
	ink: Color3,
	edge: Color3,
	chosen: Color3,
	close: Color3,
	font: Enum.Font,
	dims: boolean, -- darkens the screen behind
}
export type Picker = {
	open: (gameType: string, current: string, onPick: (string) -> ()) -> (),
	close: () -> (),
}

type Tile = { button: TextButton, border: UIStroke, picture: ViewportFrame, theme: Themes.Theme }

local SIZE = Vector2.new(780, 360)
local COLUMNS = 6
local TILE = Vector2.new(120, 146)
local GAP = 6
local TOP = 50

local ThemePicker = {}

-- Fits itself to `parent`, which should be the whole PC screen.
function ThemePicker.Build(parent: GuiObject, style: Style): Picker
	-- Covers the screen behind, so a click outside closes the window and presses nothing else.
	local cover = Instance.new("TextButton")
	cover.Name = "SkinPicker"
	cover.AutoButtonColor = false
	cover.BackgroundColor3 = Color3.new(0, 0, 0)
	cover.BackgroundTransparency = if style.dims then 0.55 else 1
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
	panel.Size = UDim2.fromOffset(SIZE.X, SIZE.Y)
	panel.Parent = cover
	Paper.Border(panel, style.edge, if style.dims then 1 else 4)
	local scale = Instance.new("UIScale")
	scale.Parent = panel

	local heading = Paper.Label(panel, "Pick a skin", style.font, 24, style.ink)
	heading.Position = UDim2.fromOffset(16, 8)
	heading.Size = UDim2.new(1, -80, 0, 34)
	local closeButton = Paper.Button(panel, "CloseButton", "X", 20, style.close)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Font = style.font
	closeButton.Position = UDim2.new(1, -10, 0, 8)
	closeButton.Size = UDim2.fromOffset(36, 34)

	local tiles: { Tile } = {}
	local shownType = ""
	local choose: ((string) -> ())? = nil

	local function close()
		cover.Visible = false
		choose = nil
	end
	local function fit()
		local base = parent.Size
		scale.Scale = math.min((base.X.Offset - 16) / SIZE.X, (base.Y.Offset - 12) / SIZE.Y, 1.35)
	end

	local left = (SIZE.X - COLUMNS * TILE.X - (COLUMNS - 1) * GAP) / 2
	for index, theme in Themes.List do
		local column, row = (index - 1) % COLUMNS, (index - 1) // COLUMNS
		local button = Instance.new("TextButton")
		button.Name = `{theme.name}Skin`
		button.BackgroundColor3 = style.tile
		button.BorderSizePixel = 0
		button.Position = UDim2.fromOffset(left + column * (TILE.X + GAP), TOP + row * (TILE.Y + GAP))
		button.Size = UDim2.fromOffset(TILE.X, TILE.Y)
		button.Text = ""
		button.Parent = panel
		local picture = StagePictures.MakeViewport(button)
		picture.Interactable = false
		picture.Position = UDim2.fromOffset(6, 6)
		picture.Size = UDim2.new(1, -12, 0, 108)
		local label = Paper.Label(button, theme.name, style.font, 18, style.ink)
		label.Position = UDim2.fromOffset(4, 116)
		label.Size = UDim2.new(1, -8, 0, 28)
		label.TextXAlignment = Enum.TextXAlignment.Center
		local border = Instance.new("UIStroke")
		border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		border.LineJoinMode = Enum.LineJoinMode.Miter
		border.Parent = button
		table.insert(tiles, { button = button, border = border, picture = picture, theme = theme })
		button.Activated:Connect(function()
			local onPick = choose
			close()
			if onPick then
				onPick(theme.id)
			end
		end)
	end
	closeButton.Activated:Connect(close)
	cover.Activated:Connect(close)
	parent:GetPropertyChangedSignal("Size"):Connect(fit)
	fit()

	return {
		open = function(gameType: string, current: string, onPick: (string) -> ())
			choose = onPick
			for _, tile in tiles do
				-- Built on first use, because most visits to the PC never open this.
				if shownType ~= gameType then
					StagePictures.ShowSkin(tile.picture, gameType, tile.theme.id)
				end
				local isChosen = tile.theme.id == current
				tile.border.Color = if isChosen then style.chosen else style.edge
				tile.border.Thickness = if isChosen then 4 else 1
			end
			shownType = gameType
			cover.Visible = true
		end,
		close = close,
	}
end

return ThemePicker
