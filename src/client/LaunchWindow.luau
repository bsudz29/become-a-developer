--!strict

-- The Launch window: hold updates to ship them together, or start a timed event. It shows the free slots
-- beside the countdown, then how many players got in. Both PCs use it with their own colors and fonts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Launches = require(ReplicatedStorage.Shared.Launches)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)

export type Style = {
	panel: Color3,
	tile: Color3,
	ink: Color3,
	muted: Color3,
	edge: Color3,
	go: Color3, -- buttons that launch
	plain: Color3, -- buttons that don't
	off: Color3,
	good: Color3, -- text
	bad: Color3, -- text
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
type Row = { name: TextLabel, summary: TextLabel, state: TextLabel, button: TextButton }

local WIDTH = 600
local TOP = 52
local ROW_HEIGHT = 112
local HEIGHT = TOP + 2 * ROW_HEIGHT + 56

local LaunchWindow = {}

-- What the button that opens the window says, so a countdown shows while it's closed.
function LaunchWindow.GetButtonText(snapshot: Types.HostingSnapshot): string
	if snapshot.launch then
		return `Live in {math.ceil(snapshot.launch.secondsLeft)}s`
	elseif snapshot.eventSecondsLeft then
		return `Event {Paper.Clock(snapshot.eventSecondsLeft)}`
	end
	return if snapshot.heldCount > 0 then `Launch ({snapshot.heldCount})` else "Launch"
end

-- Fits itself to `parent`, which should be the whole PC screen.
function LaunchWindow.Build(
	parent: GuiObject,
	style: Style,
	setHolding: (isHolding: boolean) -> (),
	startLaunch: (kind: Launches.Kind) -> ()
): Window
	-- Covers the screen behind, so a click outside closes the window and presses nothing else.
	local cover = Instance.new("TextButton")
	cover.Name = "LaunchWindow"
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
	panel.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	panel.Parent = cover
	Paper.Border(panel, style.edge, if style.dims then 1 else 4)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local heading = Paper.Label(panel, "Launch", style.font, 24, style.ink)
	heading.Position = UDim2.fromOffset(16, 8)
	heading.Size = UDim2.new(1, -80, 0, 36)
	local closeButton = Paper.Button(panel, "CloseButton", "X", 20, style.close)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Font = style.font
	closeButton.Position = UDim2.new(1, -10, 0, 8)
	closeButton.Size = UDim2.fromOffset(40, 36)
	local crowd = Paper.Label(panel, "", style.font, 20, style.ink)
	crowd.Name = "Crowd"
	crowd.AnchorPoint = Vector2.new(0, 1)
	crowd.Position = UDim2.new(0, 16, 1, -6)
	crowd.Size = UDim2.new(1, -32, 0, 42)
	crowd.TextWrapped = true
	crowd.TextXAlignment = Enum.TextXAlignment.Center

	local latest: Types.HostingSnapshot? = nil
	local isBusy = false

	local function buildRow(index: number, id: string, onPress: () -> ()): Row
		local frame = Instance.new("Frame")
		frame.Name = id
		frame.BackgroundColor3 = style.tile
		frame.BorderSizePixel = 0
		frame.Position = UDim2.fromOffset(12, TOP + (index - 1) * ROW_HEIGHT)
		frame.Size = UDim2.new(1, -24, 0, ROW_HEIGHT - 10)
		frame.Parent = panel
		local name = Paper.Label(frame, "", style.font, 21, style.ink)
		name.Position = UDim2.fromOffset(14, 6)
		name.Size = UDim2.new(1, -170, 0, 26)
		local summary = Paper.Label(frame, "", style.bodyFont, 18, style.muted)
		summary.Position = UDim2.fromOffset(14, 32)
		summary.Size = UDim2.new(1, -170, 0, 40)
		summary.TextWrapped = true
		summary.TextYAlignment = Enum.TextYAlignment.Top
		local state = Paper.Label(frame, "", style.bodyFont, 18, style.ink)
		state.Name = "State"
		state.Position = UDim2.fromOffset(14, 74)
		state.Size = UDim2.new(1, -28, 0, 24)
		state.TextTruncate = Enum.TextTruncate.AtEnd
		local button = Paper.Button(frame, "Button", "", 20, style.go)
		button.AnchorPoint = Vector2.new(1, 0)
		button.Font = style.font
		button.Position = UDim2.new(1, -12, 0, 14)
		button.Size = UDim2.fromOffset(124, 48)
		button.Activated:Connect(function()
			if button.Active and latest and not isBusy then
				onPress()
			end
		end)
		return { name = name, summary = summary, state = state, button = button }
	end

	local function setButton(button: TextButton, text: string, color: Color3?)
		button.Text = text
		button.Active = color ~= nil
		button.AutoButtonColor = color ~= nil
		button.BackgroundColor3 = color or style.off
	end

	local bundle = buildRow(1, "Bundle", function()
		local snapshot = latest :: Types.HostingSnapshot
		if snapshot.heldCount >= Launches.FEWEST_UPDATES then
			startLaunch("bundle")
		else
			setHolding(not snapshot.isHolding)
		end
	end)
	local event = buildRow(2, "Event", function()
		startLaunch("event")
	end)
	bundle.name.Text = "Big update"
	bundle.summary.Text = "Hold your finished updates, then ship two or three at once."

	local function close()
		cover.Visible = false
	end
	local function fit()
		local base = parent.Size
		scale.Scale = math.min((base.X.Offset - 16) / WIDTH, (base.Y.Offset - 12) / HEIGHT, 1.35)
	end

	local function getHeldNames(snapshot: Types.HostingSnapshot): string
		local names: { string } = {}
		for index = #snapshot.picks + 1, #snapshot.builtPicks do
			local feature = GameTypes.GetFeature(snapshot.builtPicks[index])
			if feature then
				table.insert(names, feature.name)
			end
		end
		return table.concat(names, ", ")
	end

	local function refreshBundle(snapshot: Types.HostingSnapshot)
		local launch = snapshot.launch
		if launch and launch.kind == "bundle" then
			setButton(bundle.button, `{math.ceil(launch.secondsLeft)}s`, nil)
		elseif snapshot.heldCount >= Launches.FEWEST_UPDATES then
			if snapshot.buildingId then
				setButton(bundle.button, "Building...", nil)
			else
				setButton(bundle.button, "Ship it!", if launch then nil else style.go)
			end
		elseif snapshot.heldCount == 1 then
			setButton(bundle.button, "Release it", style.plain)
		else
			setButton(bundle.button, if snapshot.isHolding then "Stop" else "Hold", if snapshot.isHolding then style.plain else style.go)
		end
		bundle.state.Text = if snapshot.heldCount > 0 then `Ready: {getHeldNames(snapshot)}`
			elseif snapshot.isHolding then "Holding. Your next finished update will wait here."
			else "Right now, updates go live as soon as they're built."
	end

	local function refreshEvent(snapshot: Types.HostingSnapshot)
		local details = Launches.GetEvent(snapshot.gameType)
		event.name.Text = details.name
		event.summary.Text = details.summary
		local launch = snapshot.launch
		if launch and launch.kind == "event" then
			setButton(event.button, `{math.ceil(launch.secondsLeft)}s`, nil)
			event.state.Text = "Get ready!"
		elseif snapshot.eventSecondsLeft then
			setButton(event.button, "On now", nil)
			event.state.Text = `{Paper.Clock(snapshot.eventSecondsLeft)} left. Play your game to join in.`
		elseif snapshot.eventReadyIn then
			setButton(event.button, "Resting", nil)
			event.state.Text = `Ready again in {Paper.Clock(snapshot.eventReadyIn)}.`
		else
			setButton(event.button, "Start", if launch then nil else style.go)
			event.state.Text = "Ready. It's free."
		end
	end

	local function refreshCrowd(snapshot: Types.HostingSnapshot)
		local free = math.max(0, snapshot.totalCapacity - snapshot.studioPlayers)
		local slots = if free == 1 then "1 free slot" else `{free} free slots`
		if snapshot.launch then
			crowd.Text = `Launching in {math.ceil(snapshot.launch.secondsLeft)}! {if free == 0 then "No free slots, so new players will wait." else `{slots} for the crowd.`}`
			crowd.TextColor3 = if free == 0 then style.bad else style.good
		elseif snapshot.rushSecondsLeft then
			crowd.Text = `Launched! {snapshot.rushAdmitted} got in, {snapshot.queuedPlayers} waiting in line.`
			crowd.TextColor3 = if snapshot.queuedPlayers > 0 then style.bad else style.good
		else
			crowd.Text = `Launches bring a crowd. You have {slots}.`
			crowd.TextColor3 = style.ink
		end
	end

	local function refresh()
		local snapshot = latest
		if not snapshot or not snapshot.hasPublishedGame then
			close()
			return
		end
		refreshBundle(snapshot)
		refreshEvent(snapshot)
		refreshCrowd(snapshot)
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

return LaunchWindow
