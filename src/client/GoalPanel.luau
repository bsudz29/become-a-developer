--!strict

-- The checklist for the next building: what's left to do, a hint for the next thing, and the button to move.
-- In the shack it doubles as the starter guide. Small screens show only the next goal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Buildings = require(ReplicatedStorage.Shared.Buildings)
local Config = require(ReplicatedStorage.Shared.Config)
local Visits = require(ReplicatedStorage.Shared.Visits)
local Paper = require(script.Parent.Paper)

local WIDTH = 236
local SMALL_SCREEN_HEIGHT = 560
local ROW_HEIGHT = 22
local MOST_GOALS = 4

type Row = { frame: Frame, box: Frame, text: TextLabel, count: TextLabel }

local GoalPanel = {}

local localPlayer = Players.LocalPlayer
local panel: Frame
local heading: TextLabel
local hint: TextLabel
local moveButton: TextButton
local rows: { Row } = {}
local cash = 0
local top = 0 -- below whatever is at the top right

local function place(object: GuiObject, x: number, y: number, width: number, height: number)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(width, height)
end

local function makeRow(): Row
	local frame = Instance.new("Frame")
	frame.Name = "Goal"
	frame.BackgroundTransparency = 1
	frame.Parent = panel
	local box = Instance.new("Frame")
	box.Name = "Box"
	box.BorderSizePixel = 0
	place(box, 0, 5, 12, 12)
	box.Parent = frame
	Paper.Border(box, Paper.INK, 1)
	local text = Paper.Label(frame, "", Paper.HAND, 18, Paper.INK)
	text.TextTruncate = Enum.TextTruncate.AtEnd
	local count = Paper.Label(frame, "", Paper.HAND, 18, Paper.INK)
	count.TextXAlignment = Enum.TextXAlignment.Right
	return { frame = frame, box = box, text = text, count = count }
end

local function formatCount(value: number): string
	return if value >= 10000 then Visits.Format(value) elseif value >= 1000 then string.gsub(string.format("%d", value), "^(%d+)(%d%d%d)$", "%1,%2") else tostring(value)
end

function GoalPanel.Refresh()
	local level = Buildings.GetLevel(localPlayer)
	local nextBuilding = Buildings.GetNext(level)
	panel.Visible = nextBuilding ~= nil and localPlayer:GetAttribute(Config.ATTR_BUILDING_LEVEL) ~= nil
	if not nextBuilding then
		return
	end
	local screen = panel.Parent :: ScreenGui
	local isSmall = screen.AbsoluteSize.Y < SMALL_SCREEN_HEIGHT
	local nextGoal = Buildings.GetNextGoal(localPlayer)
	heading.Text = `Next: {nextBuilding.name}`
	place(heading, 12, 7, WIDTH - 24, 24)
	local y = 33
	local goals = Buildings.Get(level).goals
	for index, row in rows do
		local goal = goals[index]
		local isShown = goal ~= nil and (not isSmall or goal == nextGoal)
		row.frame.Visible = isShown
		if goal and isShown then
			local progress = Buildings.GetProgress(localPlayer, goal)
			local isDone = progress >= goal.need
			place(row.frame, 12, y, WIDTH - 24, ROW_HEIGHT)
			row.box.BackgroundColor3 = if isDone then Paper.GREEN_TAG else Color3.new(1, 1, 1)
			row.text.Text = goal.text
			row.text.TextColor3 = if isDone then Paper.MUTED else Paper.INK
			row.count.Text = if goal.need > 1 then `{formatCount(progress)} / {formatCount(goal.need)}` else ""
			row.count.TextColor3 = if isDone then Paper.MUTED else Paper.INK
			local countWidth = if goal.need >= 1000 then 88 elseif goal.need > 1 then 52 else 0
			place(row.text, 20, 0, WIDTH - 44 - countWidth, ROW_HEIGHT)
			place(row.count, WIDTH - 24 - countWidth, 0, countWidth, ROW_HEIGHT)
			y += ROW_HEIGHT
		end
	end
	local isReady = nextGoal == nil and cash >= nextBuilding.cost
	local boxes = localPlayer:GetAttribute(Config.ATTR_DELIVERY_COUNT)
	hint.Text = if typeof(boxes) == "number" and boxes > 0 then "Your hardware is in boxes at the back, ready to place."
		elseif nextGoal then nextGoal.hint
		elseif isReady then "You're ready to move!"
		else `Save up {Paper.Money(nextBuilding.cost)} to move.`
	place(hint, 12, y + 2, WIDTH - 24, 36)
	moveButton.Text = `{nextBuilding.name}: {Paper.Money(nextBuilding.cost)}`
	moveButton.BackgroundColor3 = if isReady then Paper.GREEN_TAG else Paper.OFF_TAG
	place(moveButton, 12, y + 42, WIDTH - 24, 32)
	panel.Size = UDim2.fromOffset(WIDTH, y + 84)
	-- The jump button needs the right side of a phone.
	panel.AnchorPoint = if isSmall then Vector2.new(0.5, 0) else Vector2.new(1, 0)
	panel.Position = if isSmall then UDim2.new(0.5, 0, 0, 8) else UDim2.new(1, -12, 0, top + 12)
end

function GoalPanel.SetCash(amount: number)
	if cash ~= amount then
		cash = amount
		GoalPanel.Refresh()
	end
end

function GoalPanel.SetTop(y: number)
	if top ~= y then
		top = y
		GoalPanel.Refresh()
	end
end

-- Returns the button that opens the move dialog.
function GoalPanel.Build(screen: ScreenGui): TextButton
	panel = Instance.new("Frame")
	panel.Name = "GoalPanel"
	Paper.StylePanel(panel, Paper.CARD)
	panel.Parent = screen
	heading = Paper.Label(panel, "", Paper.MARKER, 18, Paper.INK)
	hint = Paper.Label(panel, "", Paper.HAND, 17, Paper.BLUE)
	hint.Name = "Hint"
	hint.TextWrapped = true
	hint.TextYAlignment = Enum.TextYAlignment.Top
	moveButton = Paper.Button(panel, "MoveButton", "", 17, Paper.OFF_TAG)
	for _ = 1, MOST_GOALS do
		table.insert(rows, makeRow())
	end
	GoalPanel.Refresh()
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(GoalPanel.Refresh)
	localPlayer.AttributeChanged:Connect(function(name: string)
		if name == Config.ATTR_BUILDING_LEVEL or name == Config.ATTR_DELIVERY_COUNT
			or string.sub(name, 1, #Config.ATTR_GOAL_PREFIX) == Config.ATTR_GOAL_PREFIX then
			GoalPanel.Refresh()
		end
	end)
	return moveButton
end

return GoalPanel
