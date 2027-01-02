--!strict

-- The window of switches for a published game's extras. Both PCs use it with their own colors and fonts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameToggles = require(ReplicatedStorage.Shared.GameToggles)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)
local StagePictures = require(script.Parent.StagePictures)

export type Style = {
	panel: Color3,
	tile: Color3,
	ink: Color3,
	muted: Color3,
	edge: Color3,
	on: Color3,
	off: Color3,
	close: Color3,
	font: Enum.Font,
	bodyFont: Enum.Font,
	dims: boolean, -- darkens the screen behind
}
export type Window = {
	open: () -> (),
	close: () -> (),
	render: (snapshot: Types.HostingSnapshot?, busy: boolean) -> (),
}
type Row = { toggle: GameToggles.Toggle, effect: TextLabel, switch: TextButton }

local WIDTH = 600
local TOP = 52
local ROW_HEIGHT = 118
local TALLEST = TOP + 2 * ROW_HEIGHT + 8

local ExtrasWindow = {}

local function describe(toggle: GameToggles.Toggle): string
	local function signed(amount: number): string
		return if amount > 0 then `+{amount}` else tostring(amount)
	end
	return `{signed(toggle.players)} players want in, {if toggle.cash > 0 then "+" else "-"}${math.abs(toggle.cash)} per player`
end

-- Fits itself to `parent`, which should be the whole PC screen.
function ExtrasWindow.Build(parent: GuiObject, style: Style, setToggle: (id: string, isOn: boolean) -> ()): Window
	-- Covers the screen behind, so a click outside closes the window and presses nothing else.
	local cover = Instance.new("TextButton")
	cover.Name = "ExtrasWindow"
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
	panel.Parent = cover
	Paper.Border(panel, style.edge, if style.dims then 1 else 4)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local heading = Paper.Label(panel, "Extras in your game", style.font, 24, style.ink)
	heading.Position = UDim2.fromOffset(16, 8)
	heading.Size = UDim2.new(1, -80, 0, 36)
	local closeButton = Paper.Button(panel, "CloseButton", "X", 20, style.close)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Font = style.font
	closeButton.Position = UDim2.new(1, -10, 0, 8)
	closeButton.Size = UDim2.fromOffset(40, 36)
	local list = Instance.new("Frame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(0, TOP)
	list.Size = UDim2.new(1, 0, 1, -TOP)
	list.Parent = panel

	local latest: Types.HostingSnapshot? = nil
	local rows: { Row } = {}
	local shown = ""
	local isBusy = false

	local function close()
		cover.Visible = false
	end
	local function fit()
		local base = parent.Size
		scale.Scale = math.min((base.X.Offset - 16) / WIDTH, (base.Y.Offset - 12) / TALLEST, 1.35)
	end

	-- Built on first use and after a new game or skin, because most visits to the PC never open this.
	local function buildRows(gameType: string, theme: string)
		list:ClearAllChildren()
		table.clear(rows)
		for index, toggle in GameToggles.GetFor(gameType) do
			local frame = Instance.new("Frame")
			frame.Name = toggle.id
			frame.BackgroundColor3 = style.tile
			frame.BorderSizePixel = 0
			frame.Position = UDim2.fromOffset(12, (index - 1) * ROW_HEIGHT)
			frame.Size = UDim2.new(1, -24, 0, ROW_HEIGHT - 10)
			frame.Parent = list
			local picture = StagePictures.MakeViewport(frame)
			picture.Position = UDim2.fromOffset(8, 8)
			picture.Size = UDim2.fromOffset(150, ROW_HEIGHT - 26)
			StagePictures.ShowToggle(picture, toggle, theme)
			local name = Paper.Label(frame, toggle.name, style.font, 21, style.ink)
			name.Position = UDim2.fromOffset(170, 6)
			name.Size = UDim2.new(1, -280, 0, 26)
			local summary = Paper.Label(frame, toggle.summary, style.bodyFont, 18, style.muted)
			summary.Position = UDim2.fromOffset(170, 32)
			summary.Size = UDim2.new(1, -280, 0, 42)
			summary.TextWrapped = true
			summary.TextYAlignment = Enum.TextYAlignment.Top
			local effect = Paper.Label(frame, "", style.bodyFont, 18, style.ink)
			effect.Name = "Effect"
			effect.Position = UDim2.fromOffset(170, 78)
			effect.Size = UDim2.new(1, -180, 0, 24)
			local switch = Paper.Button(frame, "Switch", "", 22, style.off)
			switch.AnchorPoint = Vector2.new(1, 0)
			switch.Font = style.font
			switch.Position = UDim2.new(1, -12, 0, 14)
			switch.Size = UDim2.fromOffset(84, 48)
			switch.Activated:Connect(function()
				if latest and not isBusy and not GameToggles.IsReplaced(toggle, latest.picks) then
					setToggle(toggle.id, not latest.toggles[toggle.id])
				end
			end)
			table.insert(rows, { toggle = toggle, effect = effect, switch = switch })
		end
		panel.Size = UDim2.fromOffset(WIDTH, TOP + #rows * ROW_HEIGHT + 2)
	end

	local function refresh()
		local snapshot = latest
		if not snapshot or not snapshot.hasPublishedGame then
			close()
			return
		end
		local key = `{snapshot.gameType}/{snapshot.theme}`
		if key ~= shown then
			shown = key
			buildRows(snapshot.gameType, snapshot.theme)
		end
		for _, row in rows do
			local isReplaced = GameToggles.IsReplaced(row.toggle, snapshot.picks)
			local isOn = not isReplaced and snapshot.toggles[row.toggle.id] == true
			row.switch.Text = if isReplaced then "Has it" elseif isOn then "On" else "Off"
			row.switch.TextSize = if isReplaced then 17 else 22
			row.switch.BackgroundColor3 = if isOn then style.on else style.off
			row.switch.Active = not isReplaced and not isBusy
			row.switch.AutoButtonColor = row.switch.Active
			row.effect.Text = if isReplaced then "The Pet Pup update already does this." else describe(row.toggle)
		end
	end

	closeButton.Activated:Connect(close)
	cover.Activated:Connect(close)
	parent:GetPropertyChangedSignal("Size"):Connect(fit)
	fit()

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

return ExtrasWindow
