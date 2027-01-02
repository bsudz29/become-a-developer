--!strict

-- The office PC's Hardware Orders window: a price list, a cart, and one button to order it all.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Buildings = require(ReplicatedStorage.Shared.Buildings)
local Config = require(ReplicatedStorage.Shared.Config)
local HardwareProducts = require(ReplicatedStorage.Shared.HardwareProducts)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)

export type Style = {
	panel: Color3,
	tile: Color3,
	ink: Color3,
	muted: Color3,
	edge: Color3,
	plain: Color3, -- the + and - buttons
	go: Color3,
	good: Color3,
	bad: Color3,
	off: Color3,
	close: Color3,
	font: Enum.Font,
	bodyFont: Enum.Font,
}
export type Cart = { [string]: number }
export type Window = {
	open: () -> (),
	close: () -> (),
	render: (snapshot: Types.HostingSnapshot?, busy: boolean) -> (),
}
type Row = { product: HardwareProducts.Product, detail: TextLabel, count: TextLabel, less: TextButton, more: TextButton }

local SIZE = Vector2.new(772, 362)
local TOP = 50
local LIST_WIDTH = 530
local SIDE_X = 556
local SIDE_WIDTH = 200
local ROW_HEIGHT = 44
local SECTION_HEIGHT = 28

local OrdersWindow = {}

local function setEnabled(button: TextButton, enabled: boolean, color: Color3, off: Color3)
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.BackgroundColor3 = if enabled then color else off
end

local function makeList(parent: Instance, name: string): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.Name = name
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 8
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	return list
end

-- Fits itself to `parent`, which should be the whole PC screen. `placeOrder` yields until the server answers.
function OrdersWindow.Build(parent: GuiObject, style: Style, placeOrder: (cart: Cart) -> Types.ActionResult): Window
	local cover = Instance.new("TextButton")
	cover.Name = "OrdersWindow"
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
	panel.Size = UDim2.fromOffset(SIZE.X, SIZE.Y)
	panel.Parent = cover
	Paper.Border(panel, style.edge, 1)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local heading = Paper.Label(panel, "Hardware orders", style.font, 24, style.ink)
	heading.Position = UDim2.fromOffset(16, 8)
	heading.Size = UDim2.new(1, -80, 0, 34)
	local closeButton = Paper.Button(panel, "CloseButton", "X", 20, style.close)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Font = style.font
	closeButton.Position = UDim2.new(1, -10, 0, 6)
	closeButton.Size = UDim2.fromOffset(40, 36)

	local list = makeList(panel, "Products")
	list.Position = UDim2.fromOffset(16, TOP)
	list.ScrollBarImageColor3 = style.muted
	list.Size = UDim2.fromOffset(LIST_WIDTH, SIZE.Y - TOP - 14)

	local side = Instance.new("Frame")
	side.Name = "Cart"
	side.BackgroundColor3 = style.tile
	side.BorderSizePixel = 0
	side.Position = UDim2.fromOffset(SIDE_X, TOP)
	side.Size = UDim2.fromOffset(SIDE_WIDTH, SIZE.Y - TOP - 14)
	side.Parent = panel
	Paper.Border(side, style.edge, 1)
	local function addSideLabel(name: string, y: number, height: number, font: Enum.Font, size: number, color: Color3): TextLabel
		local label = Paper.Label(side, "", font, size, color)
		label.Name = name
		label.Position = UDim2.new(0, 10, 1, y)
		label.Size = UDim2.new(1, -20, 0, height)
		return label
	end
	local cartTitle = Paper.Label(side, "Your cart", style.font, 17, style.ink)
	cartTitle.Position = UDim2.fromOffset(10, 6)
	cartTitle.Size = UDim2.new(1, -20, 0, 22)
	local cartList = makeList(side, "Lines")
	cartList.Position = UDim2.fromOffset(10, 32)
	cartList.ScrollBarImageColor3 = style.muted
	cartList.Size = UDim2.new(1, -16, 1, -174)
	local totalLabel = addSideLabel("Total", -138, 26, style.font, 20, style.ink)
	local cashLabel = addSideLabel("Cash", -112, 18, style.bodyFont, 14, style.muted)
	local statusLabel = addSideLabel("Status", -92, 36, style.bodyFont, 14, style.muted)
	statusLabel.TextWrapped = true
	local orderButton = Paper.Button(side, "OrderButton", "Order", 20, style.go)
	orderButton.AnchorPoint = Vector2.new(0, 1)
	orderButton.Font = style.font
	orderButton.Position = UDim2.new(0, 8, 1, -8)
	orderButton.Size = UDim2.new(1, -16, 0, 42)

	local latest: Types.HostingSnapshot? = nil
	local isOrdering = false
	local cart: Cart = {}
	local rows: { Row } = {}
	local message, messageIsError = "", false

	local function close()
		cover.Visible = false
	end
	local function fit()
		local base = parent.Size
		scale.Scale = math.min((base.X.Offset - 16) / SIZE.X, (base.Y.Offset - 12) / SIZE.Y, 1.6)
	end

	local function refresh()
		local snapshot = latest
		if not snapshot then
			return
		end
		local total = 0
		for _, row in rows do
			local count = cart[row.product.id] or 0
			total += row.product.price * count
			row.count.Text = tostring(count)
			row.count.TextColor3 = if count > 0 then style.ink else style.muted
			setEnabled(row.less, count > 0 and not isOrdering, style.plain, style.off)
			local lock = HardwareProducts.GetLock(row.product.id, Buildings.GetLevel(Players.LocalPlayer))
			row.detail.Text = if lock then `Unlocks with the {lock}` else row.product.detail
			setEnabled(row.more, not lock and count < Config.MAX_PARTS_PER_LINE and not isOrdering, style.plain, style.off)
		end
		local isEmpty = total == 0
		local isShort = total > snapshot.cash
		totalLabel.Text = `Total {Paper.Money(total)}`
		cashLabel.Text = `You have {Paper.Money(snapshot.cash)}`
		cashLabel.TextColor3 = if isShort then style.bad else style.muted
		local waiting = Players.LocalPlayer:GetAttribute(Config.ATTR_DELIVERY_COUNT)
		local boxes = if typeof(waiting) == "number" then waiting else 0
		statusLabel.Text = if message ~= "" then message
			elseif boxes > 0 then `{boxes} {if boxes == 1 then "box is" else "boxes are"} waiting in your studio.`
			else "Delivered to your studio right away."
		statusLabel.TextColor3 = if message == "" then style.muted elseif messageIsError then style.bad else style.good
		orderButton.Text = if isOrdering then "Ordering..." elseif isShort then "Not enough cash" else "Order"
		setEnabled(orderButton, not isEmpty and not isShort and not isOrdering and snapshot.hasPoweredComputer, style.go, style.off)
	end

	local function rebuildCart()
		for _, child in cartList:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		for index, row in rows do
			local count = cart[row.product.id]
			if count then
				local line = Paper.Label(cartList, `{count} x {row.product.name}`, style.bodyFont, 14, style.ink)
				line.LayoutOrder = index
				line.Size = UDim2.new(1, -10, 0, 20)
				line.TextTruncate = Enum.TextTruncate.AtEnd
			end
		end
		refresh()
	end

	local function change(product: HardwareProducts.Product, by: number)
		local count = math.clamp((cart[product.id] or 0) + by, 0, Config.MAX_PARTS_PER_LINE)
		cart[product.id] = if count > 0 then count else nil
		message = ""
		rebuildCart()
	end

	local function addRow(product: HardwareProducts.Product, order: number)
		local frame = Instance.new("Frame")
		frame.Name = product.id
		frame.BackgroundTransparency = 1
		frame.LayoutOrder = order
		frame.Size = UDim2.new(1, -12, 0, ROW_HEIGHT)
		frame.Parent = list
		local line = Instance.new("Frame")
		line.BackgroundColor3 = style.edge
		line.BackgroundTransparency = 0.6
		line.BorderSizePixel = 0
		line.Position = UDim2.new(0, 0, 1, -1)
		line.Size = UDim2.new(1, 0, 0, 1)
		line.Parent = frame
		local name = Paper.Label(frame, product.name, style.font, 15, style.ink)
		name.Position = UDim2.fromOffset(4, 3)
		name.Size = UDim2.new(1, -192, 0, 19)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local detail = Paper.Label(frame, product.detail, style.bodyFont, 13, style.muted)
		detail.Position = UDim2.fromOffset(4, 22)
		detail.Size = UDim2.new(1, -174, 0, 17)
		detail.TextTruncate = Enum.TextTruncate.AtEnd
		local price = Paper.Label(frame, Paper.Money(product.price), style.font, 15, style.good)
		price.Position = UDim2.new(1, -174, 0, 0)
		price.Size = UDim2.new(0, 52, 1, 0)
		price.TextXAlignment = Enum.TextXAlignment.Right
		local function addButton(buttonName: string, text: string, x: number, by: number): TextButton
			local button = Paper.Button(frame, buttonName, text, 20, style.plain)
			button.AnchorPoint = Vector2.new(1, 0.5)
			button.Font = style.font
			button.Position = UDim2.new(1, x, 0.5, 0)
			button.Size = UDim2.fromOffset(38, 34)
			button.Activated:Connect(function()
				if button.Active then
					change(product, by)
				end
			end)
			return button
		end
		local count = Paper.Label(frame, "0", style.font, 16, style.muted)
		count.Name = "Count"
		count.Position = UDim2.new(1, -72, 0, 0)
		count.Size = UDim2.new(0, 32, 1, 0)
		count.TextXAlignment = Enum.TextXAlignment.Center
		table.insert(rows, {
			product = product,
			detail = detail,
			count = count,
			less = addButton("Less", "-", -74, -1),
			more = addButton("More", "+", -2, 1),
		})
	end

	local order = 0
	for _, section in HardwareProducts.SECTIONS do
		order += 1
		local title = Paper.Label(list, section.title, style.font, 14, style.muted)
		title.LayoutOrder = order
		title.Size = UDim2.new(1, -12, 0, SECTION_HEIGHT)
		title.TextYAlignment = Enum.TextYAlignment.Bottom
		for _, id in section.ids do
			local product = HardwareProducts.Get(id)
			if product then
				order += 1
				addRow(product, order)
			end
		end
	end

	orderButton.Activated:Connect(function()
		local sent = HardwareProducts.ReadCart(cart, Buildings.GetLevel(Players.LocalPlayer))
		if not orderButton.Active or not sent then
			return
		end
		isOrdering = true
		message = ""
		refresh()
		local result = placeOrder(cart)
		isOrdering = false
		messageIsError = not result.ok
		if result.ok then
			table.clear(cart)
			message = if sent.deviceCount == 0 then "Delivered to your spare parts!"
				elseif sent.partCount == 0 then "Delivered! Boxes are in the back corner."
				else "Delivered! Boxes in the back corner, parts in your spares."
		else
			message = result.error or "That order didn't work. Try again."
		end
		rebuildCart()
	end)
	closeButton.Activated:Connect(close)
	cover.Activated:Connect(close)
	parent:GetPropertyChangedSignal("Size"):Connect(fit)
	fit()

	return {
		-- The cart stays as it was, in case the player closed the window to go and check something.
		open = function()
			message = ""
			cover.Visible = true
			rebuildCart()
		end,
		close = close,
		render = function(snapshot: Types.HostingSnapshot?)
			latest = snapshot
			if cover.Visible then
				refresh()
			end
		end,
	}
end

return OrdersWindow
