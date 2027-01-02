--!strict

-- The Cover window: turn, move, and zoom a view of the player's game, add a badge, and save it as the cover.
-- Both PCs use it with their own colors and fonts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Covers = require(ReplicatedStorage.Shared.Covers)
local Types = require(ReplicatedStorage.Shared.Types)
local CoverPicture = require(script.Parent.CoverPicture)
local Paper = require(script.Parent.Paper)

export type Style = {
	panel: Color3,
	ink: Color3,
	muted: Color3,
	edge: Color3,
	chosen: Color3,
	plain: Color3, -- badge buttons
	go: Color3,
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
type BadgeButton = { id: string?, button: TextButton, border: UIStroke }

local SIZE = Vector2.new(772, 358)
local TOP = 50
local VIEW = Vector2.new(480, 270)
local SIDE_X = 508
local SIDE_WIDTH = 248
local ZOOM_STEP = 0.8

local CoverWindow = {}

-- Fits itself to `parent`, which should be the whole PC screen. `save` returns true once the cover is saved.
function CoverWindow.Build(
	parent: GuiObject,
	style: Style,
	save: (framing: Covers.Framing, badge: string?) -> boolean
): Window
	-- Covers the screen behind. Clicking it does nothing, because a drag can easily end out here.
	local cover = Instance.new("TextButton")
	cover.Name = "CoverWindow"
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
	local heading = Paper.Label(panel, "Take a cover shot", style.font, 24, style.ink)
	heading.Position = UDim2.fromOffset(16, 8)
	heading.Size = UDim2.new(1, -80, 0, 34)
	local closeButton = Paper.Button(panel, "CloseButton", "X", 20, style.close)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Font = style.font
	closeButton.Position = UDim2.new(1, -10, 0, 6)
	closeButton.Size = UDim2.fromOffset(40, 36)

	local editor = CoverPicture.Build(panel)
	local view = editor.viewport
	view.Name = "View"
	view.Active = true
	view.Position = UDim2.fromOffset(16, TOP)
	view.Size = UDim2.fromOffset(VIEW.X, VIEW.Y)
	local hint = Paper.Label(panel, "", style.bodyFont, 17, style.muted)
	hint.Name = "Hint"
	hint.Position = UDim2.fromOffset(16, TOP + VIEW.Y + 6)
	hint.Size = UDim2.fromOffset(VIEW.X, 24)

	local savedLabel = Paper.Label(panel, "", style.bodyFont, 18, style.ink)
	savedLabel.Name = "SavedLabel"
	savedLabel.Position = UDim2.fromOffset(SIDE_X, TOP - 2)
	savedLabel.Size = UDim2.fromOffset(SIDE_WIDTH, 20)
	local saved = CoverPicture.Build(panel)
	saved.viewport.Name = "Saved"
	saved.viewport.Position = UDim2.fromOffset(SIDE_X, TOP + 22)
	saved.viewport.Size = UDim2.fromOffset(192, 108)
	local badgeLabel = Paper.Label(panel, "Badge", style.bodyFont, 18, style.ink)
	badgeLabel.Position = UDim2.fromOffset(SIDE_X, TOP + 134)
	badgeLabel.Size = UDim2.fromOffset(SIDE_WIDTH, 22)
	local saveButton = Paper.Button(panel, "SaveButton", "Save cover", 21, style.go)
	saveButton.Font = style.font
	saveButton.Position = UDim2.fromOffset(SIDE_X, TOP + 250)
	saveButton.Size = UDim2.fromOffset(SIDE_WIDTH, 46)

	local latest: Types.HostingSnapshot? = nil
	local isBusy = false
	local framing: Covers.Framing? = nil
	local badgeId: string? = nil
	local badgeButtons: { BadgeButton } = {}
	local badgesFor = ""
	local justSaved = 0
	-- Every mouse button or finger dragging the view, and where it was last.
	local pointers: { [InputObject]: Vector2 } = {}

	local function showEditor()
		local snapshot, current = latest, framing
		if snapshot and current then
			editor.show(snapshot.gameType, {
				version = snapshot.version,
				picks = snapshot.picks,
				layout = snapshot.layout,
				toggles = snapshot.toggles,
				theme = snapshot.theme,
				gpuTier = snapshot.pcTiers.gpu,
				framing = current,
				badge = badgeId,
			})
		end
	end

	local function close()
		cover.Visible = false
		table.clear(pointers)
	end
	local function fit()
		local base = parent.Size
		scale.Scale = math.min((base.X.Offset - 16) / SIZE.X, (base.Y.Offset - 12) / SIZE.Y, 1.6)
	end

	local function markBadge()
		for _, entry in badgeButtons do
			local isChosen = entry.id == badgeId
			entry.border.Color = if isChosen then style.chosen else style.edge
			entry.border.Thickness = if isChosen then 4 else 1
		end
	end
	local function buildBadges(gameType: string)
		for _, entry in badgeButtons do
			entry.button:Destroy()
		end
		table.clear(badgeButtons)
		local function add(id: string?, text: string, color: Color3)
			local index = #badgeButtons
			local button = Paper.Button(panel, `{id or "no"}Badge`, text, 15, color)
			button.Font = style.font
			button.Position = UDim2.fromOffset(SIDE_X + (index % 3) * 84, TOP + 160 + (index // 3) * 42)
			button.Size = UDim2.fromOffset(80, 36)
			local border = button:FindFirstChildOfClass("UIStroke") :: UIStroke
			table.insert(badgeButtons, { id = id, button = button, border = border })
			button.Activated:Connect(function()
				badgeId = id
				markBadge()
				showEditor()
			end)
		end
		add(nil, "None", style.plain)
		for _, badge in Covers.GetBadges(gameType) do
			add(badge.id, badge.text, badge.color)
		end
	end

	local function refresh()
		local snapshot = latest
		if not snapshot or not snapshot.hasPublishedGame then
			close()
			return
		end
		if badgesFor ~= snapshot.gameType then
			badgesFor = snapshot.gameType
			buildBadges(snapshot.gameType)
			markBadge()
		end
		local current = snapshot.cover
		saved.viewport.Visible = current ~= nil
		savedLabel.Text = if current then "Your cover now" else "No cover yet. Save your first one!"
		if current then
			saved.show(snapshot.gameType, current)
		end
		local canSave = snapshot.hasPoweredComputer and not isBusy
		saveButton.Active = canSave
		saveButton.AutoButtonColor = canSave
		saveButton.BackgroundColor3 = if canSave then style.go else style.off
		saveButton.Text = if isBusy then "Saving..." elseif os.clock() < justSaved then "Saved!" else "Save cover"
		hint.Text = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled
			then "One finger turns. Two fingers move and zoom."
			else "Drag to turn, right-drag to move, scroll to zoom."
		showEditor()
	end

	local function change(new: Covers.Framing)
		framing = new
		showEditor()
	end
	local function addZoomButton(name: string, text: string, x: number, factor: number)
		local button = Paper.Button(view, name, text, 24, style.plain)
		button.AnchorPoint = Vector2.new(1, 1)
		button.Font = style.font
		button.Position = UDim2.new(1, x, 1, -8)
		button.Size = UDim2.fromOffset(40, 40)
		button.Activated:Connect(function()
			if framing then
				change(Covers.Zoom(framing, factor))
			end
		end)
	end
	addZoomButton("ZoomOut", "-", -54, 1 / ZOOM_STEP)
	addZoomButton("ZoomIn", "+", -8, ZOOM_STEP)

	local function isPointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.MouseButton2
	end
	local function getPlace(input: InputObject): Vector2
		return Vector2.new(input.Position.X, input.Position.Y)
	end
	view.InputBegan:Connect(function(input: InputObject)
		if isPointer(input) then
			pointers[input] = getPlace(input)
		end
	end)
	view.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseWheel and framing then
			change(Covers.Zoom(framing, if input.Position.Z > 0 then ZOOM_STEP else 1 / ZOOM_STEP))
		end
	end)
	-- These listen everywhere, so a drag can leave the picture.
	UserInputService.InputEnded:Connect(function(input: InputObject)
		pointers[input] = nil
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local current = framing
		if not cover.Visible or not current or not next(pointers) then
			return
		end
		local height = view.AbsoluteSize.Y
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			for button, last in pointers do
				if button.UserInputType ~= Enum.UserInputType.Touch then
					local place = getPlace(input)
					local moved = (place - last) / height
					pointers[button] = place
					local isMoving = button.UserInputType == Enum.UserInputType.MouseButton2
					change((if isMoving then Covers.Pan else Covers.Orbit)(current, moved.X, moved.Y))
					return
				end
			end
		elseif pointers[input] then
			local last, place = pointers[input], getPlace(input)
			local moved = (place - last) / height
			pointers[input] = place
			local other: Vector2? = nil
			for finger, spot in pointers do
				if finger ~= input then
					other = spot
				end
			end
			if other then
				-- Fingers report one at a time, so each one moves the view half as far.
				local before, after = (last - other).Magnitude, (place - other).Magnitude
				local panned = Covers.Pan(current, moved.X / 2, moved.Y / 2)
				change(Covers.Zoom(panned, math.clamp(before / math.max(after, 1), 0.5, 2)))
			else
				change(Covers.Orbit(current, moved.X, moved.Y))
			end
		end
	end)

	saveButton.Activated:Connect(function()
		if saveButton.Active and framing and save(framing, badgeId) then
			justSaved = os.clock() + 1.5
			refresh()
			task.delay(1.6, function()
				if cover.Visible then
					refresh()
				end
			end)
		end
	end)
	closeButton.Activated:Connect(close)
	parent:GetPropertyChangedSignal("Size"):Connect(fit)
	fit()

	return {
		-- Starts from the saved cover's angle and badge, so a retake is one press.
		open = function()
			local snapshot = latest
			if not snapshot or not snapshot.hasPublishedGame then
				return
			end
			local current = snapshot.cover
			framing = if current then table.clone(current.framing) else Covers.GetDefaultFraming(snapshot.gameType)
			badgeId = if current then current.badge else "new"
			cover.Visible = true
			refresh()
			markBadge()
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

return CoverWindow
