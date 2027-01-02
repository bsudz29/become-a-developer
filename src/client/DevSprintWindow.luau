--!strict

-- The Dev Sprint window on both PCs: snap a tiny script together or hit a burst of keys to speed up the update.
-- The countdown keeps going while it is open, and closing it costs nothing.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local DevSprints = require(ReplicatedStorage.Shared.DevSprints)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)

export type Style = {
	panel: Color3,
	tile: Color3,
	ink: Color3,
	muted: Color3,
	edge: Color3,
	good: Color3,
	bad: Color3,
	close: Color3,
	font: Enum.Font,
	bodyFont: Enum.Font,
	dims: boolean, -- darkens the screen behind
}
export type Window = {
	open: () -> (),
	close: () -> (),
	render: (Types.HostingSnapshot?) -> (),
}

local SIZE = Vector2.new(560, 320)
local BLOCK = Vector2.new(236, 44)
local STACK_GAP = 48 -- snapped blocks sit almost touching
local LEFT_X, RIGHT_X, STACK_Y = 24, 300, 112
local KEY_ACTION = "DevSprintKeys"
local EVENT_COLOR = Color3.fromRGB(255, 191, 52) -- "When..." and loop blocks
local STEP_COLOR = Color3.fromRGB(62, 120, 214)
local WHITE = Color3.new(1, 1, 1)
local DARK = Color3.fromRGB(38, 33, 28)
local SNAP = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local DevSprintWindow = {}

-- Fits itself to `parent`, which should be the whole PC screen. `finish` sends the answer and returns whether it counted.
function DevSprintWindow.Build(parent: GuiObject, style: Style, finish: (id: number, answer: { string }) -> boolean): Window
	local cover = Instance.new("TextButton")
	cover.Name = "DevSprint"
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

	local heading = Paper.Label(panel, "", style.font, 22, style.ink)
	heading.Position = UDim2.fromOffset(20, 10)
	heading.Size = UDim2.new(1, -80, 0, 30)
	heading.TextTruncate = Enum.TextTruncate.AtEnd
	local note = Paper.Label(panel, "", style.bodyFont, 20, style.muted)
	note.Name = "Note"
	note.Position = UDim2.fromOffset(20, 42)
	note.Size = UDim2.new(1, -40, 0, 26)
	local closeButton = Paper.Button(panel, "CloseButton", "X", 20, style.close)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Font = style.font
	closeButton.Position = UDim2.new(1, -10, 0, 10)
	closeButton.Size = UDim2.fromOffset(40, 36)
	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.BackgroundTransparency = 1
	stage.Size = UDim2.fromScale(1, 1)
	stage.ZIndex = 2
	stage.Parent = panel

	local latest: Types.HostingSnapshot? = nil
	local sprint: DevSprints.Sprint? = nil
	local isDone = false -- answered, so taps do nothing more
	local round = 0 -- goes up whenever the window opens or closes, so old timers stop

	local function close()
		round += 1
		sprint = nil
		cover.Visible = false
		ContextActionService:UnbindAction(KEY_ACTION)
		stage:ClearAllChildren()
	end
	local function setNote(text: string, color: Color3)
		note.Text = text
		note.TextColor3 = color
	end
	local function showTime()
		local snapshot = latest
		local feature = if snapshot and snapshot.buildingId then GameTypes.GetFeature(snapshot.buildingId) else nil
		if snapshot and feature then
			heading.Text = `{feature.name}: {math.ceil(snapshot.updateSecondsLeft or 0)}s left`
		end
	end

	local function submit(current: DevSprints.Sprint, answer: { string })
		isDone = true
		local thisRound = round
		task.spawn(function()
			local counted = finish(current.id, answer)
			if round ~= thisRound then
				return
			end
			if counted then
				heading.Text = "Sprint done!"
				setNote(`Nice! That's {math.round(Config.SPRINT_TIME_CUT * 100)}% off the wait.`, style.good)
				task.wait(1.1)
			end
			if round == thisRound then
				close()
			end
		end)
	end

	local function makeTile(name: string, text: string, size: number, color: Color3, textColor: Color3): TextButton
		local button = Instance.new("TextButton")
		button.Name = name
		button.BackgroundColor3 = color
		button.BorderSizePixel = 0
		button.Font = style.font
		button.Text = text
		button.TextColor3 = textColor
		button.TextSize = size
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = button
		button.Parent = stage
		return button
	end

	-- Tap a block to snap it under the last one. Tap a snapped block to take it back.
	local function showBlocks(current: DevSprints.Sprint, tiny: DevSprints.Script)
		setNote(tiny.goal, style.muted)
		for index, text in { "Tap the blocks in order", "Your script" } do
			local label = Paper.Label(stage, text, style.bodyFont, 18, style.muted)
			label.Position = UDim2.fromOffset(if index == 1 then LEFT_X else RIGHT_X, 82)
			label.Size = UDim2.fromOffset(BLOCK.X, 24)
		end
		for index in current.steps do
			local slot = Instance.new("Frame")
			slot.Name = "Slot"
			slot.BackgroundColor3 = style.tile
			slot.BorderSizePixel = 0
			slot.Position = UDim2.fromOffset(RIGHT_X, STACK_Y + (index - 1) * STACK_GAP)
			slot.Size = UDim2.fromOffset(BLOCK.X, BLOCK.Y)
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 6)
			corner.Parent = slot
			Paper.Border(slot, style.edge, 1)
			slot.Parent = stage
		end

		local script: { string } = {}
		local buttons: { [string]: TextButton } = {}
		local function arrange()
			for index, text in current.steps do
				local place = table.find(script, text)
				local goal = if place
					then UDim2.fromOffset(RIGHT_X, STACK_Y + (place - 1) * STACK_GAP)
					else UDim2.fromOffset(LEFT_X, STACK_Y + (index - 1) * (STACK_GAP + 8))
				TweenService:Create(buttons[text], SNAP, { Position = goal }):Play()
			end
		end
		for index, text in current.steps do
			local isEvent = text == tiny.blocks[1]
			local color = if isEvent then EVENT_COLOR else STEP_COLOR
			local button = makeTile(`Block{index}`, text, 18, color, if isEvent then DARK else WHITE)
			button.Position = UDim2.fromOffset(LEFT_X, STACK_Y + (index - 1) * (STACK_GAP + 8))
			button.Size = UDim2.fromOffset(BLOCK.X, BLOCK.Y)
			button.ZIndex = 3
			-- The bump that fits into the next block.
			local bump = Instance.new("Frame")
			bump.Name = "Bump"
			bump.BackgroundColor3 = color:Lerp(DARK, 0.18)
			bump.BorderSizePixel = 0
			bump.Position = UDim2.new(0, 20, 1, 0)
			bump.Size = UDim2.fromOffset(28, 5)
			bump.Parent = button
			buttons[text] = button
			button.Activated:Connect(function()
				if isDone then
					return
				end
				local place = table.find(script, text)
				if place then
					table.remove(script, place)
				else
					table.insert(script, text)
				end
				setNote(tiny.goal, style.muted)
				arrange()
				if #script < #current.steps then
					return
				elseif table.concat(script, "|") == table.concat(tiny.blocks, "|") then
					submit(current, table.clone(script))
					return
				end
				-- Show the wrong order for a moment, then hand the blocks back.
				isDone = true
				setNote("Not quite. " .. tiny.goal, style.bad)
				local thisRound = round
				task.delay(0.6, function()
					if round == thisRound then
						isDone = false
						table.clear(script)
						arrange()
					end
				end)
			end)
		end
	end

	-- Press the keys from left to right. A wrong one starts the burst over.
	local function showKeys(current: DevSprints.Sprint)
		local goal = "Hit these in order, on your keyboard or below."
		setNote(goal, style.muted)
		local count = #current.steps
		local caps: { TextLabel } = {}
		for index, key in current.steps do
			local cap = Paper.Label(stage, key, style.font, 30, style.ink)
			cap.Name = `Cap{index}`
			cap.BackgroundColor3 = style.tile
			cap.BackgroundTransparency = 0
			cap.Position = UDim2.fromOffset(SIZE.X / 2 + (index - (count + 1) / 2) * 72 - 30, 88)
			cap.Size = UDim2.fromOffset(60, 60)
			cap.TextXAlignment = Enum.TextXAlignment.Center
			Paper.Border(cap, style.edge, 2)
			table.insert(caps, cap)
		end
		local pressed = 0
		local function showPressed()
			for index, cap in caps do
				local isHit = index <= pressed
				cap.BackgroundColor3 = if isHit then style.good else style.tile
				cap.TextColor3 = if isHit then WHITE else style.ink
			end
		end
		local function press(key: string)
			if isDone then
				return
			end
			if current.steps[pressed + 1] == key then
				pressed += 1
				setNote(goal, style.muted)
			else
				pressed = 0
				setNote("Wrong key. Start from the left.", style.bad)
			end
			showPressed()
			if pressed == count then
				submit(current, table.clone(current.steps))
			end
		end

		local codes: { Enum.KeyCode } = {}
		for index, key in DevSprints.Keys do
			local button = makeTile(`Key{key}`, key, 34, STEP_COLOR, WHITE)
			button.Position = UDim2.fromOffset(SIZE.X / 2 + (index - (#DevSprints.Keys + 1) / 2) * 124 - 56, 186)
			button.Size = UDim2.fromOffset(112, 104)
			-- On the way down rather than up, so quick taps all count.
			button.InputBegan:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					press(key)
				end
			end)
			table.insert(codes, (Enum.KeyCode :: any)[key])
		end
		ContextActionService:BindActionAtPriority(KEY_ACTION, function(_, inputState: Enum.UserInputState, input: InputObject)
			if inputState == Enum.UserInputState.Begin then
				press(input.KeyCode.Name)
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, table.unpack(codes))
	end

	closeButton.Activated:Connect(close)
	cover.Activated:Connect(close)
	local function fit()
		local base = parent.Size
		scale.Scale = math.min((base.X.Offset - 16) / SIZE.X, (base.Y.Offset - 12) / SIZE.Y, 1.35)
	end
	parent:GetPropertyChangedSignal("Size"):Connect(fit)
	fit()

	return {
		open = function()
			local current = if latest then latest.sprint else nil
			if not latest or not current or sprint then
				return
			end
			close()
			sprint = current
			isDone = false
			showTime()
			local tiny = if current.kind == "blocks" and latest.buildingId then DevSprints.GetScript(latest.buildingId) else nil
			if tiny then
				showBlocks(current, tiny)
			else
				showKeys(current)
			end
			cover.Visible = true
		end,
		close = close,
		render = function(snapshot: Types.HostingSnapshot?)
			latest = snapshot
			if not sprint or isDone then
				return
			end
			local now = if snapshot then snapshot.sprint else nil
			if now and now.id == sprint.id then
				showTime()
			else
				close() -- the update went live first
			end
		end,
	}
end

return DevSprintWindow
