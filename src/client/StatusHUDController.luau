--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local StatusHUDController = {}

local localPlayer = Players.LocalPlayer
local initialized = false

local cashLabel: TextLabel? = nil
local serversLabel: TextLabel? = nil
local slotsLabel: TextLabel? = nil
local queueLabel: TextLabel? = nil
local viralBadge: TextLabel? = nil
local computerPromptLabel: TextLabel? = nil

local deviceIndicators: { [Model]: BillboardGui } = {}
local deviceConnections: { [Model]: { RBXScriptConnection } } = {}

local POWER_ON_COLOR = Config.CABLE_COLORS.Power
local NET_ON_COLOR = Config.CABLE_COLORS.Ethernet
local OFF_COLOR = Color3.fromRGB(95, 95, 108)
local ONLINE_TEXT_COLOR = Color3.fromRGB(110, 240, 145)
local OFFLINE_TEXT_COLOR = Color3.fromRGB(255, 125, 105)

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function makeStatRow(parent: Frame, labelText: string, valueText: string, order: number): TextLabel
	local row = Instance.new("Frame")
	row.Name = `{labelText}Row`
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 20)
	row.LayoutOrder = order
	row.Parent = parent

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(0.55, 0, 1, 0)
	label.Font = Enum.Font.GothamMedium
	label.Text = labelText
	label.TextColor3 = Color3.fromRGB(185, 195, 210)
	label.TextSize = 13
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = row

	local value = Instance.new("TextLabel")
	value.BackgroundTransparency = 1
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, 0, 0, 0)
	value.Size = UDim2.new(0.45, 0, 1, 0)
	value.Font = Enum.Font.GothamBold
	value.Text = valueText
	value.TextColor3 = Color3.fromRGB(245, 247, 252)
	value.TextSize = 13
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.Parent = row

	return value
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
	card.Position = UDim2.fromOffset(16, 16)
	card.Size = UDim2.fromOffset(230, 178)
	card.BackgroundColor3 = Color3.fromRGB(22, 25, 34)
	card.BackgroundTransparency = 0.12
	card.BorderSizePixel = 0
	card.Parent = screenGui
	addCorner(card, 12)

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(70, 82, 108)
	stroke.Thickness = 1.5
	stroke.Parent = card

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = card

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = card

	local header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, 22)
	header.LayoutOrder = 1
	header.Parent = card

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(0.65, 0, 1, 0)
	title.Font = Enum.Font.GothamBlack
	title.Text = "STUDIO STATUS"
	title.TextColor3 = Color3.fromRGB(245, 247, 252)
	title.TextSize = 14
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	local viral = Instance.new("TextLabel")
	viral.Name = "ViralBadge"
	viral.AnchorPoint = Vector2.new(1, 0.5)
	viral.Position = UDim2.new(1, 0, 0.5, 0)
	viral.Size = UDim2.fromOffset(62, 18)
	viral.BackgroundColor3 = Color3.fromRGB(235, 84, 84)
	viral.Font = Enum.Font.GothamBlack
	viral.Text = "VIRAL!"
	viral.TextColor3 = Color3.new(1, 1, 1)
	viral.TextSize = 11
	viral.Visible = false
	viral.Parent = header
	addCorner(viral, 6)
	viralBadge = viral

	cashLabel = makeStatRow(card, "Cash", "$0", 2)
	serversLabel = makeStatRow(card, "Online Servers", "0", 3)
	slotsLabel = makeStatRow(card, "NPC Slots", "0 / 0", 4)
	queueLabel = makeStatRow(card, "Waiting Queue", "0", 5)

	local prompt = Instance.new("TextLabel")
	prompt.Name = "ComputerPrompt"
	prompt.Size = UDim2.new(1, 0, 0, 32)
	prompt.LayoutOrder = 6
	prompt.BackgroundColor3 = Color3.fromRGB(40, 48, 66)
	prompt.Font = Enum.Font.GothamBold
	prompt.Text = "Use your computer to publish"
	prompt.TextColor3 = Color3.fromRGB(225, 232, 245)
	prompt.TextSize = 12
	prompt.TextWrapped = true
	prompt.Parent = card
	addCorner(prompt, 8)
	computerPromptLabel = prompt
end

local function applyHostingSnapshot(snapshot: Types.HostingSnapshot)
	if cashLabel then
		local incomeSuffix = if snapshot.cashPerTick > 0 then ` (+${snapshot.cashPerTick})` else ""
		cashLabel.Text = `${snapshot.cash}{incomeSuffix}`
	end
	if serversLabel then
		serversLabel.Text = tostring(snapshot.onlineServers)
	end
	if slotsLabel then
		slotsLabel.Text = `{snapshot.activePlayers} / {snapshot.totalCapacity}`
	end
	if queueLabel then
		queueLabel.Text = tostring(snapshot.queuedPlayers)
		queueLabel.TextColor3 = if snapshot.queuedPlayers > 0
			then Color3.fromRGB(255, 196, 85)
			else Color3.fromRGB(245, 247, 252)
	end
	if viralBadge then
		viralBadge.Visible = snapshot.isViral
	end
	if computerPromptLabel then
		if snapshot.hasPublishedGame then
			local minor = math.max(0, snapshot.version - 1)
			computerPromptLabel.Text = `Live: {snapshot.gameTitle} (v1.{minor})`
			computerPromptLabel.BackgroundColor3 = Color3.fromRGB(42, 118, 76)
			computerPromptLabel.TextColor3 = Color3.new(1, 1, 1)
		elseif snapshot.hasPoweredComputer then
			computerPromptLabel.Text = "Use your computer to publish"
			computerPromptLabel.BackgroundColor3 = Color3.fromRGB(46, 78, 122)
			computerPromptLabel.TextColor3 = Color3.fromRGB(235, 242, 255)
		else
			computerPromptLabel.Text = "Power your PC to publish"
			computerPromptLabel.BackgroundColor3 = Color3.fromRGB(108, 66, 52)
			computerPromptLabel.TextColor3 = Color3.fromRGB(255, 224, 200)
		end
	end
end

local function updateDeviceIndicator(model: Model)
	local gui = deviceIndicators[model]
	if not gui or not gui.Parent then
		return
	end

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
	if deviceType ~= "Computer" and deviceType ~= "Server" and deviceType ~= "Switch" then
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
	gui.StudsOffset = Vector3.new(0, 3.2, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = Config.STATUS_INDICATOR_MAX_DISTANCE
	gui.Adornee = adornee

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = Color3.fromRGB(18, 21, 30)
	panel.BackgroundTransparency = 0.2
	panel.BorderSizePixel = 0
	panel.Parent = gui
	addCorner(panel, 8)

	local pwrPill = Instance.new("TextLabel")
	pwrPill.Name = "PwrPill"
	pwrPill.Position = UDim2.fromOffset(6, 5)
	pwrPill.Size = UDim2.fromOffset(56, 16)
	pwrPill.Font = Enum.Font.GothamBlack
	pwrPill.Text = "⚡ PWR"
	pwrPill.TextSize = 10
	pwrPill.Parent = panel
	addCorner(pwrPill, 4)

	local netPill = Instance.new("TextLabel")
	netPill.Name = "NetPill"
	netPill.AnchorPoint = Vector2.new(1, 0)
	netPill.Position = UDim2.new(1, -6, 0, 5)
	netPill.Size = UDim2.fromOffset(56, 16)
	netPill.Font = Enum.Font.GothamBlack
	netPill.Text = "E NET"
	netPill.TextSize = 10
	netPill.Parent = panel
	addCorner(netPill, 4)

	local reasonLabel = Instance.new("TextLabel")
	reasonLabel.Name = "Reason"
	reasonLabel.Position = UDim2.fromOffset(4, 24)
	reasonLabel.Size = UDim2.new(1, -8, 0, 16)
	reasonLabel.BackgroundTransparency = 1
	reasonLabel.Font = Enum.Font.GothamBold
	reasonLabel.Text = "..."
	reasonLabel.TextSize = 11
	reasonLabel.TextScaled = true
	reasonLabel.Parent = panel

	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	deviceIndicators[model] = gui

	local conns: { RBXScriptConnection } = {}
	for _, attrName in
		{ Config.ATTR_HAS_POWER, Config.ATTR_HAS_NETWORK, Config.ATTR_IS_ONLINE, Config.ATTR_STATUS_REASON }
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
			scanActivePlots()
			activePlots.DescendantAdded:Connect(function(descendant)
				if descendant:IsA("Model") then
					task.defer(attachDeviceIndicator, descendant)
				end
			end)
		end
	end)
end

return StatusHUDController
