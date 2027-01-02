--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Buildings = require(ReplicatedStorage.Shared.Buildings)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Racks = require(ReplicatedStorage.Shared.Racks)
local Types = require(ReplicatedStorage.Shared.Types)
local GoalPanel = require(script.Parent.GoalPanel)
local OfficeHud = require(script.Parent.OfficeHud)
local Paper = require(script.Parent.Paper)

local StatusHUDController = {}

local localPlayer = Players.LocalPlayer
local initialized = false

local cashLabel: TextLabel? = nil
local incomeLabel: TextLabel? = nil
local serversLabel: TextLabel? = nil
local slotsLabel: TextLabel? = nil
local queueLabel: TextLabel? = nil
local viralBadge: TextLabel? = nil
local computerPromptLabel: TextLabel? = nil
local cashBalance = 0
local refreshMove: (() -> ())? = nil

local deviceIndicators: { [Model]: BillboardGui } = {}
local deviceConnections: { [Model]: { RBXScriptConnection } } = {}

local POWER_ON_COLOR = Config.CABLE_COLORS.Power
local NET_ON_COLOR = Config.CABLE_COLORS.Ethernet
local OFF_COLOR = Paper.OFF_TAG
local ONLINE_TEXT_COLOR = Paper.GREEN
local OFFLINE_TEXT_COLOR = Paper.RED

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function makeStatRow(parent: Frame, labelText: string, valueText: string, order: number): TextLabel
	local row = Instance.new("Frame")
	row.Name = `{labelText}Row`
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 21)
	row.LayoutOrder = order
	row.Parent = parent

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(0.55, 0, 1, 0)
	label.Font = Paper.HAND
	label.Text = labelText
	label.TextColor3 = Paper.INK
	label.TextSize = 19
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = row

	local value = Instance.new("TextLabel")
	value.BackgroundTransparency = 1
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, 0, 0, 0)
	value.Size = UDim2.new(0.45, 0, 1, 0)
	value.Font = Paper.HAND
	value.Text = valueText
	value.TextColor3 = Paper.INK
	value.TextSize = 19
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.Parent = row

	return value
end

local function buildRenameMenu(screenGui: ScreenGui, buttons: { TextButton }, title: TextLabel)
	local overlay = Instance.new("TextButton")
	overlay.Name = "StudioRenameMenu"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(20, 26, 28)
	overlay.BackgroundTransparency = 0.42
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.Modal = true
	overlay.Selectable = false
	overlay.Visible = false
	overlay.ZIndex = 5
	overlay.Parent = screenGui

	local panel = Instance.new("Frame")
	panel.Name = "Dialog"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(1, -32, 0, 190)
	panel.Rotation = -0.5
	Paper.StylePanel(panel, Paper.CARD)
	Paper.Tape(panel, UDim2.fromScale(0.5, 0), 1.5, 100)
	panel.Parent = overlay
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(350, 190)
	limit.Parent = panel

	local heading = Instance.new("TextLabel")
	heading.Position = UDim2.fromOffset(16, 13)
	heading.Size = UDim2.new(1, -32, 0, 26)
	heading.BackgroundTransparency = 1
	heading.Font = Paper.MARKER
	heading.Text = "Rename studio"
	heading.TextSize = 22
	heading.TextColor3 = Paper.INK
	heading.TextXAlignment = Enum.TextXAlignment.Left
	heading.Parent = panel

	local entry = Instance.new("TextBox")
	entry.Name = "StudioNameInput"
	entry.Position = UDim2.fromOffset(16, 50)
	entry.Size = UDim2.new(1, -32, 0, 38)
	entry.BackgroundColor3 = Color3.new(1, 1, 1)
	entry.ClearTextOnFocus = false
	entry.PlaceholderText = "Studio name"
	entry.Font = Paper.HAND
	entry.Text = ""
	entry.TextSize = 19
	entry.TextColor3 = Paper.INK
	entry.TextXAlignment = Enum.TextXAlignment.Left
	entry.ClipsDescendants = true
	entry.Parent = panel
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, 10)
	inset.PaddingRight = UDim.new(0, 10)
	inset.Parent = entry

	local feedback = Instance.new("TextLabel")
	feedback.Name = "Feedback"
	feedback.Position = UDim2.fromOffset(16, 94)
	feedback.Size = UDim2.new(1, -32, 0, 43)
	feedback.BackgroundTransparency = 1
	feedback.TextWrapped = true
	feedback.Font = Paper.HAND
	feedback.TextSize = 18
	feedback.TextColor3 = Color3.fromRGB(87, 83, 77)
	feedback.TextXAlignment = Enum.TextXAlignment.Left
	feedback.TextYAlignment = Enum.TextYAlignment.Top
	feedback.Parent = panel

	local function makeButton(name: string, offset: number, background: Color3, textColor: Color3): TextButton
		local action = Instance.new("TextButton")
		action.Name = name
		action.AnchorPoint = Vector2.new(1, 1)
		action.Position = UDim2.new(1, -offset, 1, -14)
		action.Size = UDim2.fromOffset(78, 34)
		action.BackgroundColor3 = background
		action.Font = Paper.MARKER
		action.Text = name
		action.TextColor3 = textColor
		action.TextSize = 16
		action.Parent = panel
		return action
	end

	local save = makeButton("Save", 16, Paper.GREEN_TAG, Color3.new(1, 1, 1))
	local cancel = makeButton("Cancel", 102, Paper.TAPE, Paper.INK)
	local submitting = false
	local function studioName(): string
		local name = localPlayer:GetAttribute(Config.ATTR_STUDIO_NAME)
		return if typeof(name) == "string" then name else Config.DEFAULT_STUDIO_NAME
	end
	local function refreshTitle()
		title.Text = studioName()
	end
	refreshTitle()
	localPlayer:GetAttributeChangedSignal(Config.ATTR_STUDIO_NAME):Connect(refreshTitle)

	local function close()
		if not submitting then
			overlay.Visible = false
			entry:ReleaseFocus()
		end
	end
	local function submit()
		if submitting or not overlay.Visible then
			return
		end
		local name = string.match(entry.Text, "^%s*(.-)%s*$") or ""
		local length = utf8.len(name)
		if not length or length == 0 or length > Config.MAX_STUDIO_NAME_LENGTH then
			feedback.Text = `Enter a name of 1–{Config.MAX_STUDIO_NAME_LENGTH} characters.`
			return
		end
		submitting = true
		entry.TextEditable = false
		save.Text = "Saving…"
		local ok, result = pcall(function(): Types.ActionResult
			return Remotes.Get().RenameStudio:InvokeServer(name)
		end)
		submitting = false
		entry.TextEditable = true
		save.Text = "Save"
		if ok and result.ok then
			close()
		else
			feedback.Text = if ok and result.error then result.error else "Couldn't rename your studio. Try again."
		end
	end

	for _, button in buttons do
		button.Activated:Connect(function()
			entry.Text = studioName()
			feedback.Text = `Up to {Config.MAX_STUDIO_NAME_LENGTH} characters. This name appears on your entrance sign.`
			overlay.Visible = true
			entry:CaptureFocus()
		end)
	end
	cancel.Activated:Connect(close)
	save.Activated:Connect(submit)
	entry.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			submit()
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if overlay.Visible and input.KeyCode == Enum.KeyCode.Escape then
			close()
		end
	end)
end

local function buildHUD()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("BecomeADevHUD")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "BecomeADevHUD"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	local card = Instance.new("Frame")
	card.Name = "StatusCard"
	card.AnchorPoint = Vector2.new(1, 0)
	card.Position = UDim2.new(1, -16, 0, 18)
	card.Rotation = 1.2
	card.Size = UDim2.fromOffset(224, 160)
	Paper.StylePanel(card, Paper.STICKY)
	card.Parent = screenGui

	Paper.Tape(screenGui, UDim2.new(1, -128, 0, 18), 3, 84)

	-- The left edge, below the chat window and above the thumbstick.
	local cashSheet = Paper.Sheet(screenGui, "Cash", Paper.CARDBOARD, -1.5)
	cashSheet.holder.AnchorPoint = Vector2.new(0, 0.5)
	cashSheet.holder.Position = UDim2.new(0, 14, 0.5, 0)
	cashSheet.holder.Size = UDim2.fromOffset(148, 72)
	Paper.Tape(cashSheet.sheet, UDim2.fromOffset(12, 4), -32, 60)
	local cashText = Paper.Label(cashSheet.sheet, "$0", Paper.MARKER, 32, Color3.fromRGB(24, 58, 28))
	cashText.Position = UDim2.fromOffset(14, 5)
	cashText.Size = UDim2.new(1, -20, 0, 38)
	cashText.TextScaled = true
	local cashLimit = Instance.new("UITextSizeConstraint")
	cashLimit.MaxTextSize = 32
	cashLimit.Parent = cashText
	cashLabel = cashText
	local incomeText = Paper.Label(cashSheet.sheet, "", Paper.HAND, 19, Paper.INK)
	incomeText.Position = UDim2.fromOffset(15, 43)
	incomeText.Size = UDim2.new(1, -20, 0, 22)
	incomeLabel = incomeText

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = card

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = card

	local header = Instance.new("Frame")
	header.Name = "StudioHeader"
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, 30)
	header.LayoutOrder = 1
	header.Parent = card

	local title = Instance.new("TextLabel")
	title.Name = "StudioTitle"
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, -36, 1, 0)
	title.Font = Paper.MARKER
	title.Text = Config.DEFAULT_STUDIO_NAME
	title.TextColor3 = Paper.INK
	title.TextSize = 19
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	local rename = Instance.new("TextButton")
	rename.Name = "RenameStudio"
	rename.AnchorPoint = Vector2.new(1, 0.5)
	rename.Position = UDim2.new(1, 0, 0.5, 0)
	rename.Size = UDim2.fromOffset(30, 28)
	rename.BackgroundColor3 = Color3.fromRGB(240, 212, 84)
	rename.Text = ""
	rename.Parent = header

	local pencil = Instance.new("Frame")
	pencil.Name = "PencilIcon"
	pencil.AnchorPoint = Vector2.new(0.5, 0.5)
	pencil.Position = UDim2.fromScale(0.5, 0.5)
	pencil.Size = UDim2.fromOffset(15, 5)
	pencil.Rotation = -45
	pencil.BackgroundTransparency = 1
	pencil.Parent = rename
	local shaft = Instance.new("Frame")
	shaft.Position = UDim2.fromOffset(4, 0)
	shaft.Size = UDim2.fromOffset(11, 5)
	shaft.BackgroundColor3 = Color3.fromRGB(53, 63, 60)
	shaft.BorderSizePixel = 0
	shaft.Parent = pencil
	addCorner(shaft, 1)
	local tip = Instance.new("Frame")
	tip.Position = UDim2.fromOffset(1, 1)
	tip.Size = UDim2.fromOffset(4, 3)
	tip.BackgroundColor3 = Color3.fromRGB(102, 92, 71)
	tip.BorderSizePixel = 0
	tip.Parent = pencil
	addCorner(tip, 1)
	local officeBoard, officeRename = OfficeHud.Build()
	buildRenameMenu(screenGui, { rename, officeRename }, title)

	local viral = Instance.new("TextLabel")
	viral.Name = "ViralBadge"
	viral.AnchorPoint = Vector2.new(1, 0.5)
	viral.Position = UDim2.new(1, -35, 0.5, 0)
	viral.Size = UDim2.fromOffset(48, 16)
	viral.BackgroundColor3 = Paper.RED_TAG
	viral.Font = Paper.MARKER
	viral.Text = "Viral"
	viral.TextColor3 = Color3.new(1, 1, 1)
	viral.TextSize = 12
	viral.Visible = false
	viral.Parent = header
	addCorner(viral, 4)
	local function fitTitle()
		title.Size = UDim2.new(1, if viral.Visible then -40 - viral.Size.X.Offset else -36, 1, 0)
	end
	viral:GetPropertyChangedSignal("Visible"):Connect(fitTitle)
	viral:GetPropertyChangedSignal("Size"):Connect(fitTitle)
	viralBadge = viral

	serversLabel = makeStatRow(card, "servers", "0", 3)
	slotsLabel = makeStatRow(card, "playing", "0 of 0", 4)
	queueLabel = makeStatRow(card, "in line", "0", 5)

	local prompt = Instance.new("TextLabel")
	prompt.Name = "ComputerPrompt"
	prompt.Size = UDim2.new(1, 0, 0, 22)
	prompt.LayoutOrder = 6
	prompt.BackgroundTransparency = 1
	prompt.TextXAlignment = Enum.TextXAlignment.Left
	prompt.Font = Paper.HAND
	prompt.Text = "Use PC to publish"
	prompt.TextColor3 = Paper.INK
	prompt.TextSize = 19
	prompt.TextTruncate = Enum.TextTruncate.AtEnd
	prompt.Parent = card
	computerPromptLabel = prompt

	local studioSaveWarning: TextLabel? = nil
	if RunService:IsStudio() then
		local warningLabel = Instance.new("TextLabel")
		warningLabel.Name = "TemporarySaveWarning"
		warningLabel.Size = UDim2.new(1, 0, 0, 32)
		warningLabel.LayoutOrder = 7
		warningLabel.BackgroundColor3 = Color3.fromRGB(245, 223, 178)
		warningLabel.TextColor3 = Color3.fromRGB(96, 59, 30)
		warningLabel.Text = "Temporary save\nProgress resets when Play stops"
		warningLabel.TextWrapped = true
		warningLabel.Font = Paper.HAND
		warningLabel.TextSize = 15
		warningLabel.Visible = false
		warningLabel.Parent = card
		studioSaveWarning = warningLabel
	end

	local overlay = Instance.new("TextButton")
	overlay.Name = "MoveConfirmation"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(20, 26, 28)
	overlay.BackgroundTransparency = 0.42
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.Selectable = false
	overlay.Modal = true
	overlay.Visible = false
	overlay.ZIndex = 5
	overlay.Parent = screenGui

	local panel = Instance.new("Frame")
	panel.Name = "Dialog"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(1, -32, 0, 250)
	panel.Rotation = -0.5
	Paper.StylePanel(panel, Paper.CARD)
	Paper.Tape(panel, UDim2.fromScale(0.5, 0), 1.5, 100)
	panel.Parent = overlay
	local limits = Instance.new("UISizeConstraint")
	limits.MaxSize = Vector2.new(388, 250)
	limits.Parent = panel

	local message = Instance.new("TextLabel")
	message.Position = UDim2.fromOffset(16, 14)
	message.Size = UDim2.new(1, -32, 0, 146)
	message.BackgroundTransparency = 1
	message.Font = Paper.HAND
	message.RichText = true
	message.TextColor3 = Paper.INK
	message.TextSize = 19
	message.TextWrapped = true
	message.TextXAlignment = Enum.TextXAlignment.Left
	message.TextYAlignment = Enum.TextYAlignment.Top
	message.Parent = panel

	local feedback = Instance.new("TextLabel")
	feedback.Name = "Feedback"
	feedback.Position = UDim2.fromOffset(16, 162)
	feedback.Size = UDim2.new(1, -32, 0, 34)
	feedback.BackgroundTransparency = 1
	feedback.Font = Paper.HAND
	feedback.TextColor3 = Color3.fromRGB(128, 64, 57)
	feedback.TextSize = 18
	feedback.TextWrapped = true
	feedback.TextXAlignment = Enum.TextXAlignment.Left
	feedback.Parent = panel

	local function action(name: string, text: string, width: number, offset: number, color: Color3): TextButton
		local button = Instance.new("TextButton")
		button.Name = name
		button.AnchorPoint = Vector2.new(1, 1)
		button.Position = UDim2.new(1, -offset, 1, -14)
		button.Size = UDim2.fromOffset(width, 34)
		button.BackgroundColor3 = color
		button.TextColor3 = Color3.new(1, 1, 1)
		button.Font = Paper.MARKER
		button.TextSize = 16
		button.Text = text
		button.Parent = panel
		return button
	end
	local cancel = action("Cancel", "Cancel", 74, 146, Paper.OFF_TAG)
	local confirmColor = Paper.GREEN_TAG
	local confirm = action("Confirm", "Move in", 120, 16, confirmColor)
	local moveButton = GoalPanel.Build(screenGui)
	local pending = false
	local function update()
		local level = Buildings.GetLevel(localPlayer)
		local isShack = level == 0
		local nextBuilding = Buildings.GetNext(level)
		local isReady = nextBuilding ~= nil and cashBalance >= nextBuilding.cost and not Buildings.GetNextGoal(localPlayer)
		if nextBuilding then
			message.Text = `<b>Move into {nextBuilding.title}?</b>\n\n{nextBuilding.reward}\n\nIt costs {Paper.Money(nextBuilding.cost)}. Your games, team, and hardware come with you. Your hardware arrives in boxes, and your server needs plugging in again.`
		end
		card.Visible = isShack
		cashSheet.holder.Visible = isShack
		OfficeHud.SetVisible(not isShack)
		local height = 148
		if studioSaveWarning then
			local temporary = localPlayer:GetAttribute(Config.ATTR_TEMPORARY_SAVE) == true
			studioSaveWarning.Visible = temporary
			if temporary then
				height += 34
			end
		end
		card.Size = UDim2.fromOffset(224, height)
		GoalPanel.SetCash(cashBalance)
		GoalPanel.SetTop(if isShack then 18 + height else officeBoard.AbsoluteSize.Y)
		confirm.Interactable = isReady and not pending
		confirm.BackgroundColor3 = if isReady then confirmColor else Paper.OFF_TAG
	end
	refreshMove = update
	officeBoard:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
	localPlayer:GetAttributeChangedSignal(Config.ATTR_BUILDING_LEVEL):Connect(update)
	if studioSaveWarning then
		localPlayer:GetAttributeChangedSignal(Config.ATTR_TEMPORARY_SAVE):Connect(update)
	end
	moveButton.Activated:Connect(function()
		local nextBuilding, goal = Buildings.GetNext(Buildings.GetLevel(localPlayer)), Buildings.GetNextGoal(localPlayer)
		if nextBuilding then
			feedback.Text = if goal then `Finish this first: {goal.text}.`
				elseif cashBalance < nextBuilding.cost then `You need {Paper.Money(nextBuilding.cost)}.`
				else ""
			update()
			overlay.Visible = true
		end
	end)
	local function close()
		if not pending then
			overlay.Visible = false
		end
	end
	cancel.Activated:Connect(close)
	UserInputService.InputBegan:Connect(function(input)
		if overlay.Visible and input.KeyCode == Enum.KeyCode.Escape then
			close()
		end
	end)
	confirm.Activated:Connect(function()
		if pending or not overlay.Visible then
			return
		end
		pending = true
		feedback.Text = ""
		update()
		local ok, result = pcall(function(): Types.ActionResult
			return Remotes.Get().MoveUp:InvokeServer()
		end)
		pending = false
		update()
		if ok and result.ok then
			close()
		else
			feedback.Text = if ok and result.error then result.error else "Couldn't move. Try again."
		end
	end)
end

local function applyHostingSnapshot(snapshot: Types.HostingSnapshot)
	cashBalance = snapshot.cash
	if refreshMove then
		refreshMove()
	end
	if cashLabel then
		cashLabel.Text = Paper.Money(snapshot.cash)
	end
	if incomeLabel then
		incomeLabel.Text = if snapshot.studioCashPerTick > 0 then `+{Paper.Money(snapshot.studioCashPerTick)} a sec` else "no income yet"
	end
	if serversLabel then
		serversLabel.Text = tostring(snapshot.onlineServers)
	end
	if slotsLabel then
		slotsLabel.Text = `{snapshot.studioPlayers} of {snapshot.totalCapacity}`
	end
	if queueLabel then
		queueLabel.Text = tostring(snapshot.studioQueued)
		queueLabel.TextColor3 = if snapshot.studioQueued > 0
			then Paper.RED
			else Paper.INK
	end
	OfficeHud.Update(snapshot)
	if viralBadge then
		local hypeLeft = snapshot.hypeSecondsLeft
		viralBadge.Text = if hypeLeft then `Hype {Paper.Clock(hypeLeft)}` else "Viral"
		viralBadge.Size = UDim2.fromOffset(if hypeLeft then 68 else 48, 16)
		viralBadge.Visible = snapshot.isViral or snapshot.hypeSecondsLeft ~= nil
	end
	if computerPromptLabel then
		if snapshot.hasPublishedGame then
			local minor = math.max(0, snapshot.version - 1)
			computerPromptLabel.Text = `{snapshot.gameTitle} v1.{minor}`
			computerPromptLabel.TextColor3 = Paper.GREEN
		elseif snapshot.hasPoweredComputer then
			computerPromptLabel.Text = "use the PC to publish"
			computerPromptLabel.TextColor3 = Paper.BLUE
		else
			computerPromptLabel.Text = "the PC needs power"
			computerPromptLabel.TextColor3 = Paper.RED
		end
	end
end

local function updateDeviceIndicator(model: Model)
	local gui = deviceIndicators[model]
	if not gui or not gui.Parent then
		return
	end

	gui.Enabled = not Racks.SharesCables(model) -- a rack's label speaks for its servers
	-- On a shelf, labels go beside the equipment so they don't cover each other.
	local isOnShelf = gui.Enabled and model:GetAttribute(Config.ATTR_RACK_ID) ~= nil
	gui.StudsOffsetWorldSpace = if isOnShelf then model:GetPivot().RightVector * 3 + Vector3.yAxis * 0.4 else Vector3.zero
	gui.StudsOffset = Vector3.yAxis
		* (if isOnShelf then 0 elseif model:GetAttribute(Config.ATTR_DEVICE_TYPE) == "Rack" then 5.4 else 3.2)
	local hasPower = model:GetAttribute(Config.ATTR_HAS_POWER) == true
	local hasNetwork = model:GetAttribute(Config.ATTR_HAS_NETWORK) == true
	local isOnline = model:GetAttribute(Config.ATTR_IS_ONLINE) == true
	local reasonAttr = model:GetAttribute(Config.ATTR_STATUS_REASON)
	local reason = if typeof(reasonAttr) == "string" then reasonAttr else (if isOnline then "Online" else "Offline")

	local frame = gui:FindFirstChild("Panel")
	if not frame then
		return
	end
	local pwrPill = frame:FindFirstChild("PwrPill")
	local netPill = frame:FindFirstChild("NetPill")
	local reasonLabel = frame:FindFirstChild("Reason")

	if pwrPill and pwrPill:IsA("TextLabel") then
		pwrPill.BackgroundColor3 = if hasPower then POWER_ON_COLOR else OFF_COLOR
		pwrPill.TextColor3 = if hasPower then Color3.fromRGB(28, 22, 8) else Color3.fromRGB(230, 230, 235)
	end
	if netPill and netPill:IsA("TextLabel") then
		netPill.BackgroundColor3 = if hasNetwork then NET_ON_COLOR else OFF_COLOR
		netPill.TextColor3 = if hasNetwork then Color3.fromRGB(10, 24, 40) else Color3.fromRGB(230, 230, 235)
	end
	if reasonLabel and reasonLabel:IsA("TextLabel") then
		reasonLabel.Text = reason
		reasonLabel.TextColor3 = if isOnline then ONLINE_TEXT_COLOR else OFFLINE_TEXT_COLOR
	end
end

local function attachDeviceIndicator(model: Model)
	if deviceIndicators[model] then
		updateDeviceIndicator(model)
		return
	end

	local deviceType = model:GetAttribute(Config.ATTR_DEVICE_TYPE)
	if deviceType ~= "Computer" and deviceType ~= "Server" and deviceType ~= "Switch" and deviceType ~= "Rack" then
		return
	end
	if model:GetAttribute(Config.ATTR_OWNER_USER_ID) ~= localPlayer.UserId then
		return
	end

	local adornee: BasePart? = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not adornee then
		return
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "DeviceStatusBillboard"
	gui.Size = UDim2.fromOffset(130, 44)
	gui.AlwaysOnTop = false
	gui.MaxDistance = Config.STATUS_INDICATOR_MAX_DISTANCE
	gui.Adornee = adornee

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = UDim2.fromScale(1, 1)
	Paper.StylePanel(panel, Paper.TAPE)
	panel.BorderSizePixel = 0
	panel.Parent = gui

	local pwrPill = Instance.new("TextLabel")
	pwrPill.Name = "PwrPill"
	pwrPill.Position = UDim2.fromOffset(6, 5)
	pwrPill.Size = UDim2.fromOffset(56, 16)
	pwrPill.Font = Paper.HAND
	pwrPill.Text = "power"
	pwrPill.TextSize = 15
	pwrPill.Parent = panel
	addCorner(pwrPill, 4)

	local netPill = Instance.new("TextLabel")
	netPill.Name = "NetPill"
	netPill.AnchorPoint = Vector2.new(1, 0)
	netPill.Position = UDim2.new(1, -6, 0, 5)
	netPill.Size = UDim2.fromOffset(56, 16)
	netPill.Font = Paper.HAND
	netPill.Text = "net"
	netPill.TextSize = 15
	netPill.Parent = panel
	addCorner(netPill, 4)

	local reasonLabel = Instance.new("TextLabel")
	reasonLabel.Name = "Reason"
	reasonLabel.Position = UDim2.fromOffset(4, 24)
	reasonLabel.Size = UDim2.new(1, -8, 0, 16)
	reasonLabel.BackgroundTransparency = 1
	reasonLabel.Font = Paper.MARKER
	reasonLabel.Text = "..."
	reasonLabel.TextSize = 11
	reasonLabel.TextScaled = true
	reasonLabel.Parent = panel

	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	deviceIndicators[model] = gui

	local conns: { RBXScriptConnection } = {}
	for _, attrName in
		{ Config.ATTR_HAS_POWER, Config.ATTR_HAS_NETWORK, Config.ATTR_IS_ONLINE, Config.ATTR_STATUS_REASON, Config.ATTR_RACK_ID }
	do
		table.insert(
			conns,
			model:GetAttributeChangedSignal(attrName):Connect(function()
				updateDeviceIndicator(model)
			end)
		)
	end
	table.insert(
		conns,
		model.AncestryChanged:Connect(function(_, parent)
			if not parent then
				local oldGui = deviceIndicators[model]
				if oldGui then
					oldGui:Destroy()
					deviceIndicators[model] = nil
				end
				local oldConns = deviceConnections[model]
				if oldConns then
					for _, conn in oldConns do
						conn:Disconnect()
					end
					deviceConnections[model] = nil
				end
			end
		end)
	)
	deviceConnections[model] = conns

	updateDeviceIndicator(model)
end

local function scanActivePlots()
	local activePlots = Workspace:FindFirstChild(Config.ACTIVE_PLOTS_FOLDER_NAME)
	if not activePlots then
		return
	end
	for _, descendant in activePlots:GetDescendants() do
		if descendant:IsA("Model") then
			attachDeviceIndicator(descendant)
		end
	end
end

function StatusHUDController.Init()
	if initialized then
		return
	end
	initialized = true

	buildHUD()

	local remotes = Remotes.Get()
	remotes.HostingStateUpdated.OnClientEvent:Connect(applyHostingSnapshot)
	remotes.PlotStateUpdated.OnClientEvent:Connect(function()
		scanActivePlots()
	end)

	task.spawn(function()
		local initial = remotes.GetHostingState:InvokeServer()
		if initial then
			applyHostingSnapshot(initial :: Types.HostingSnapshot)
		end
	end)

	task.spawn(function()
		local activePlots = Workspace:WaitForChild(Config.ACTIVE_PLOTS_FOLDER_NAME, 30)
		if activePlots then
			-- A machine's parts can stream in after its model, so look again for a while.
			task.spawn(function()
				for _ = 1, 10 do
					scanActivePlots()
					task.wait(1)
				end
			end)
			activePlots.DescendantAdded:Connect(function(descendant)
				if descendant:IsA("Model") then
					task.defer(attachDeviceIndicator, descendant)
				end
			end)
		end
	end)
end

return StatusHUDController
