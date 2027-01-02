--!strict

-- The office PC's Team window: the people to hire, what they do, and one button each.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Buildings = require(ReplicatedStorage.Shared.Buildings)
local Team = require(ReplicatedStorage.Shared.Team)
local Types = require(ReplicatedStorage.Shared.Types)
local OrdersWindow = require(script.Parent.OrdersWindow)
local Paper = require(script.Parent.Paper)
local StagePictures = require(script.Parent.StagePictures)
local TeamPeople = require(script.Parent.TeamPeople)

export type Window = {
	open: () -> (),
	close: () -> (),
	render: (snapshot: Types.HostingSnapshot?, busy: boolean, message: string, messageIsError: boolean) -> (),
}
type Card = { role: Team.Role, frame: Frame, button: TextButton }

local WIDTH = 772
local TOP = 76
local COLUMNS = 4
local CARD_SIZE = Vector2.new(176, 222)
local GAP = 12
local PICTURE_HEIGHT = 80
local BACKDROPS = {
	Color3.fromRGB(188, 208, 232),
	Color3.fromRGB(246, 218, 172),
	Color3.fromRGB(236, 200, 212),
	Color3.fromRGB(190, 226, 208),
	Color3.fromRGB(214, 204, 240),
	Color3.fromRGB(250, 208, 180),
	Color3.fromRGB(196, 224, 244),
	Color3.fromRGB(222, 222, 200),
}

local TeamWindow = {}

local function addPicture(parent: GuiObject, index: number, roleId: string)
	local picture = StagePictures.MakeViewport(parent)
	picture.BackgroundColor3 = BACKDROPS[index]
	picture.Size = UDim2.new(1, 0, 0, PICTURE_HEIGHT)
	local world = Instance.new("WorldModel")
	world.Parent = picture
	local person = TeamPeople.Build(world, roleId, 1)
	if person then
		TeamPeople.Pose(person, CFrame.identity, false, 0)
	end
	-- They face -Z.
	local camera = picture.CurrentCamera :: Camera
	camera.CFrame = CFrame.lookAt(Vector3.new(-1.7, 2.9, -4), Vector3.new(0, 2.15, 0.3))
end

-- Fits itself to `parent`, which should be the whole PC screen.
function TeamWindow.Build(parent: GuiObject, style: OrdersWindow.Style, hire: (roleId: string) -> ()): Window
	local cover = Instance.new("TextButton")
	cover.Name = "TeamWindow"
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
	panel.Size = UDim2.fromOffset(WIDTH, 300)
	panel.Parent = cover
	Paper.Border(panel, style.edge, 1)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local heading = Paper.Label(panel, "Your team", style.font, 24, style.ink)
	heading.Position = UDim2.fromOffset(16, 8)
	heading.Size = UDim2.new(1, -80, 0, 34)
	local line = Paper.Label(panel, "", style.bodyFont, 16, style.muted)
	line.Name = "Status"
	line.Position = UDim2.fromOffset(16, 42)
	line.Size = UDim2.new(1, -80, 0, 24)
	local closeButton = Paper.Button(panel, "CloseButton", "X", 20, style.close)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Font = style.font
	closeButton.Position = UDim2.new(1, -10, 0, 6)
	closeButton.Size = UDim2.fromOffset(40, 36)

	local cards: { Card } = {}
	for index, role in Team.List do
		local frame = Instance.new("Frame")
		frame.Name = role.id
		frame.BackgroundColor3 = style.tile
		frame.BorderSizePixel = 0
		frame.Position = UDim2.fromOffset(
			16 + (index - 1) % COLUMNS * (CARD_SIZE.X + GAP),
			TOP + (index - 1) // COLUMNS * (CARD_SIZE.Y + GAP)
		)
		frame.Size = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y)
		frame.Parent = panel
		Paper.Border(frame, style.edge, 1)
		addPicture(frame, index, role.id)
		local name = Paper.Label(frame, role.name, style.font, 18, style.ink)
		name.Position = UDim2.fromOffset(10, PICTURE_HEIGHT + 6)
		name.Size = UDim2.new(1, -16, 0, 24)
		local summary = Paper.Label(frame, role.summary, style.bodyFont, 14, style.muted)
		summary.Position = UDim2.fromOffset(10, PICTURE_HEIGHT + 32)
		summary.Size = UDim2.new(1, -16, 0, 52)
		summary.TextWrapped = true
		summary.TextYAlignment = Enum.TextYAlignment.Top
		local button = Paper.Button(frame, "HireButton", "Hire", 17, style.go)
		button.AnchorPoint = Vector2.new(0, 1)
		button.Font = style.font
		button.Position = UDim2.new(0, 8, 1, -8)
		button.Size = UDim2.new(1, -16, 0, 42)
		button.Activated:Connect(function()
			if button.Active then
				hire(role.id)
			end
		end)
		table.insert(cards, { role = role, frame = frame, button = button })
	end

	local function fit()
		local space = parent.AbsoluteSize
		local parentScale = parent:FindFirstChildOfClass("UIScale")
		local zoom = if parentScale then parentScale.Scale else 1
		-- Only the people this building has desks for.
		local level = Buildings.GetLevel(Players.LocalPlayer)
		local shown = 0
		for _, card in cards do
			card.frame.Visible = level >= card.role.unlockLevel
			shown += if card.frame.Visible then 1 else 0
		end
		local height = TOP + math.ceil(shown / COLUMNS) * (CARD_SIZE.Y + GAP) + 4
		panel.Size = UDim2.fromOffset(WIDTH, height)
		scale.Scale = math.min(1, (space.X / zoom - 16) / WIDTH, (space.Y / zoom - 16) / height)
	end
	local function close()
		cover.Visible = false
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	closeButton.Activated:Connect(close)
	cover.Activated:Connect(close)

	return {
		open = function()
			fit()
			cover.Visible = true
		end,
		close = close,
		render = function(snapshot: Types.HostingSnapshot?, busy: boolean, message: string, messageIsError: boolean)
			if not snapshot then
				return
			end
			line.Text = if message ~= "" then message else `Everyone stays for good. You have {Paper.Money(snapshot.cash)}.`
			line.TextColor3 = if message == "" then style.muted elseif messageIsError then style.bad else style.good
			for _, card in cards do
				local isHired = Team.Has(snapshot.team, card.role.id)
				local canHire = not isHired and not busy and snapshot.hasPoweredComputer and snapshot.cash >= card.role.price
				card.button.Active = canHire
				card.button.AutoButtonColor = canHire
				card.button.BackgroundColor3 = if canHire then style.go else style.off
				card.button.Text = if isHired then "Hired" else `Hire for {Paper.Money(card.role.price)}`
			end
		end,
	}
end

return TeamWindow
