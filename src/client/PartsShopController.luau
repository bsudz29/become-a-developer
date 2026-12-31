--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PartsCatalog = require(ReplicatedStorage.Shared.PartsCatalog)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local PartsShopController = {}

local INK = Color3.fromRGB(34, 36, 40)
local MUTED = Color3.fromRGB(98, 100, 104)
local GREEN = Color3.fromRGB(56, 134, 78)
local RED = Color3.fromRGB(172, 66, 62)
local BORDER = Color3.fromRGB(78, 80, 82)
local BUTTON = Color3.fromRGB(214, 211, 203)

-- Shown in the order a server is assembled. The count is what one full kit needs.
local LINES = {
	{ partId = "server_board_basic", kitCount = 1 },
	{ partId = "server_cpu_basic", kitCount = 1 },
	{ partId = "server_cooler_basic", kitCount = 1 },
	{ partId = "server_ram_basic", kitCount = 2 },
	{ partId = "server_storage_basic", kitCount = 1 },
	{ partId = "server_psu_basic", kitCount = 1 },
}

local localPlayer = Players.LocalPlayer
local initialized = false
local busy = false
local cart: { [string]: number } = {}
local openCounter: BasePart? = nil

local modal: Frame
local messageLabel: TextLabel
local buyButton: TextButton
local countLabels: { [string]: TextLabel } = {}

local function describe(part: PartsCatalog.Part): string
	if part.kind == "Cpu" then
		return `Holds {part.playerSlots or 0} players, uses {part.watts} W`
	elseif part.kind == "Ram" then
		return `Holds {part.playerSlots or 0} players per stick, uses {part.watts} W`
	elseif part.kind == "PowerSupply" then
		return `Supplies {part.supplyWatts or 0} W`
	elseif part.kind == "Motherboard" then
		return `{part.ramSlots or 0} RAM slots, uses {part.watts} W`
	end
	return `Needed to start, uses {part.watts} W`
end

local function makeText(parent: Instance, text: string, size: number, color: Color3, bold: boolean): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = if bold then Enum.Font.SourceSansBold else Enum.Font.SourceSans
	label.Text = text
	label.TextColor3 = color
	label.TextSize = size
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function makeButton(parent: Instance, text: string, onActivated: () -> ()): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = BUTTON
	button.Font = Enum.Font.SourceSansBold
	button.Text = text
	button.TextColor3 = INK
	button.TextSize = 17
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = button
	button.Activated:Connect(onActivated)
	button.Parent = parent
	return button
end

local function refresh()
	local total = 0
	for _, line in LINES do
		local count = cart[line.partId] or 0
		total += PartsCatalog[line.partId].price * count
		countLabels[line.partId].Text = tostring(count)
	end
	buyButton.Text = if busy then "Buying..." else `Buy (${total})`
	buyButton.BackgroundColor3 = if total > 0 and not busy then GREEN else Color3.fromRGB(150, 152, 150)
	buyButton.Active = total > 0 and not busy
end

local function showMessage(text: string, color: Color3)
	messageLabel.Text = text
	messageLabel.TextColor3 = color
end

local function close()
	openCounter = nil
	modal.Visible = false
end

local function open(counter: BasePart)
	openCounter = counter
	table.clear(cart)
	showMessage("Parts ride home in a crate on your back.", MUTED)
	refresh()
	modal.Visible = true
end

local function changeCount(partId: string, change: number)
	if busy then
		return
	end
	local count = math.clamp((cart[partId] or 0) + change, 0, Config.MAX_PARTS_PER_LINE)
	cart[partId] = if count > 0 then count else nil
	refresh()
end

local function buy()
	if busy or next(cart) == nil then
		return
	end
	busy = true
	refresh()
	local ok, result = pcall(function(): Types.ActionResult
		return Remotes.Get().BuyParts:InvokeServer(cart)
	end)
	busy = false
	if ok and result.ok then
		table.clear(cart)
		showMessage("Packed! Take the crate to your server case.", GREEN)
	else
		showMessage(if ok then result.error or "Purchase failed." else "Purchase failed. Try again.", RED)
	end
	refresh()
end

local function buildUI()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PartsShopUI"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	modal = Instance.new("Frame")
	modal.Name = "PartsShop"
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.new(0.94, 0, 0.94, 0)
	modal.BackgroundColor3 = Color3.fromRGB(234, 232, 226)
	modal.Visible = false
	modal.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(440, 440)
	limit.Parent = modal
	local stroke = Instance.new("UIStroke")
	stroke.Color = BORDER
	stroke.Thickness = 2
	stroke.Parent = modal
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 12)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = modal

	makeText(modal, "Server Parts", 21, INK, true).Size = UDim2.new(1, -40, 0, 26)
	local closeButton = makeButton(modal, "X", close)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.fromScale(1, 0)
	closeButton.Size = UDim2.fromOffset(32, 28)
	closeButton.Modal = true -- frees the cursor in first person

	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(0, 34)
	list.Size = UDim2.new(1, 0, 1, -108)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 5
	list.ScrollBarImageColor3 = BORDER
	list.Parent = modal
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = list

	for index, line in LINES do
		local part = PartsCatalog[line.partId]
		local row = Instance.new("Frame")
		row.Name = line.partId
		row.BackgroundColor3 = Color3.fromRGB(243, 241, 236)
		row.BorderSizePixel = 0
		row.LayoutOrder = index
		row.Size = UDim2.new(1, -8, 0, 48)
		row.Parent = list

		local nameLabel = makeText(row, `{part.name}  ${part.price}`, 16, INK, true)
		nameLabel.Position = UDim2.fromOffset(8, 4)
		nameLabel.Size = UDim2.new(1, -134, 0, 20)
		local detail = makeText(row, describe(part), 14, MUTED, false)
		detail.Position = UDim2.fromOffset(8, 24)
		detail.Size = UDim2.new(1, -134, 0, 18)

		local minus = makeButton(row, "-", function()
			changeCount(line.partId, -1)
		end)
		minus.Position = UDim2.new(1, -120, 0, 6)
		minus.Size = UDim2.fromOffset(36, 36)
		local count = makeText(row, "0", 17, INK, true)
		count.Position = UDim2.new(1, -84, 0, 6)
		count.Size = UDim2.fromOffset(40, 36)
		count.TextXAlignment = Enum.TextXAlignment.Center
		countLabels[line.partId] = count
		local plus = makeButton(row, "+", function()
			changeCount(line.partId, 1)
		end)
		plus.Position = UDim2.new(1, -44, 0, 6)
		plus.Size = UDim2.fromOffset(36, 36)
	end

	messageLabel = makeText(modal, "", 15, MUTED, false)
	messageLabel.AnchorPoint = Vector2.new(0, 1)
	messageLabel.Position = UDim2.new(0, 0, 1, -44)
	messageLabel.Size = UDim2.new(1, 0, 0, 22)

	local kitButton = makeButton(modal, "Add full kit", function()
		for _, line in LINES do
			changeCount(line.partId, line.kitCount)
		end
	end)
	kitButton.AnchorPoint = Vector2.new(0, 1)
	kitButton.Position = UDim2.fromScale(0, 1)
	kitButton.Size = UDim2.new(0.5, -5, 0, 38)

	buyButton = makeButton(modal, "Buy", buy)
	buyButton.AnchorPoint = Vector2.new(1, 1)
	buyButton.Position = UDim2.fromScale(1, 1)
	buyButton.Size = UDim2.new(0.5, -5, 0, 38)
	buyButton.TextColor3 = Color3.fromRGB(255, 255, 255)
end

local function attachPrompt(counter: Instance)
	if not counter:IsA("BasePart") or counter:FindFirstChild("PartsShopPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PartsShopPrompt"
	prompt.ActionText = "Shop"
	prompt.ObjectText = "Server Parts"
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	prompt.Triggered:Connect(function()
		open(counter)
	end)
end

function PartsShopController.Init()
	if initialized then
		return
	end
	initialized = true
	buildUI()
	for _, counter in CollectionService:GetTagged(Config.PARTS_COUNTER_TAG) do
		attachPrompt(counter)
	end
	CollectionService:GetInstanceAddedSignal(Config.PARTS_COUNTER_TAG):Connect(attachPrompt)

	-- Close the menu when the player walks away.
	RunService.Heartbeat:Connect(function()
		local counter = openCounter
		if not counter then
			return
		end
		local character = localPlayer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if not (root and root:IsA("BasePart"))
			or (root.Position - counter.Position).Magnitude > Config.PARTS_COUNTER_DISTANCE
		then
			close()
		end
	end)
end

return PartsShopController
