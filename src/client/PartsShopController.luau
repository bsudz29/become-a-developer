--!strict

-- Every part has its own spot on a store shelf. One press buys one and drops it in the crate on the player's back.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Config = require(ReplicatedStorage.Shared.Config)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local PartsCatalog = require(ReplicatedStorage.Shared.PartsCatalog)
local PartsKits = require(ReplicatedStorage.Shared.PartsKits)
local PcEffects = require(ReplicatedStorage.Shared.PcEffects)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)

local PartsShopController = {}

local INK = Paper.INK
local MUTED = Paper.MUTED
local GREEN = Paper.GREEN
local RED = Paper.RED
local MESSAGE_SECONDS = 2.5

type Product = {
	name: string,
	detail: string,
	price: number,
	cart: { [string]: number },
}

local localPlayer = Players.LocalPlayer
local initialized = false
local busy = false
local looseCounts: { [string]: number } = {}
local shownShelf: Instance? = nil
local shownProduct: Product? = nil
local messageId = 0

local card: Frame
local nameLabel: TextLabel
local priceLabel: TextLabel
local detailLabel: TextLabel
local statusLabel: TextLabel
local highlight: Highlight

local function describe(part: PartsCatalog.Part): string
	local effect = PcEffects.Describe(part.kind, BuildRules.GetTierNumber(part.tier))
	if part.kind == "Cpu" then
		return `Holds {part.playerSlots or 0} players, uses {part.watts} W`
	elseif part.kind == "Ram" then
		return `Holds {part.playerSlots or 0} players per stick, uses {part.watts} W`
	elseif part.kind == "PowerSupply" then
		return `Supplies {part.supplyWatts or 0} W`
	elseif part.kind == "Motherboard" then
		return `{part.ramSlots or 0} RAM slots, uses {part.watts} W`
	elseif part.kind == "PcRam" then
		local updates = if part.maxVersion then `Updates up to {GameTypes.FormatVersion(part.maxVersion)}` else "Build any update"
		return `{updates}. {effect}`
	elseif part.kind == "PcCpu" then
		return `Updates {part.updateSpeed or 1}x faster. {effect}. Needs wall power`
	elseif part.kind == "PcGpu" then
		return `+{part.demand or 0} players. {effect}. Needs wall power`
	end
	return `Needed to start, uses {part.watts} W`
end

local function getProduct(shelf: Instance): Product?
	local partId = shelf:GetAttribute(Config.ATTR_PART_ID)
	local part = if typeof(partId) == "string" then PartsCatalog[partId] else nil
	if part then
		return { name = part.name, detail = describe(part), price = part.price, cart = { [part.id] = 1 } }
	end
	local kitId = shelf:GetAttribute(Config.ATTR_KIT_ID)
	local kit = if typeof(kitId) == "string" then PartsKits[kitId] else nil
	if kit then
		local price = 0
		for id, count in kit.parts do
			price += PartsCatalog[id].price * count
		end
		return { name = kit.name, detail = kit.detail, price = price, cart = kit.parts }
	end
	return nil
end

local function showStatus()
	local product = shownProduct
	if not product then
		return
	end
	local owned = math.huge
	for id, count in product.cart do
		owned = math.min(owned, (looseCounts[id] or 0) // count)
	end
	statusLabel.TextColor3 = MUTED
	statusLabel.Text = if owned > 0 then `You have {owned} spare` else "Goes in the crate on your back"
end

local function showMessage(text: string, color: Color3)
	messageId += 1
	local id = messageId
	statusLabel.Text = text
	statusLabel.TextColor3 = color
	task.delay(MESSAGE_SECONDS, function()
		if messageId == id then
			showStatus()
		end
	end)
end

local function buy(product: Product)
	if busy then
		return
	end
	busy = true
	local ok, result = pcall(function(): Types.ActionResult
		return Remotes.Get().BuyParts:InvokeServer(product.cart)
	end)
	busy = false
	if ok and result.ok then
		showMessage("Bought! It's in your crate.", GREEN)
	else
		showMessage(if ok then result.error or "Purchase failed." else "Purchase failed. Try again.", RED)
	end
end

local function makeText(text: string, size: number, color: Color3, bold: boolean, y: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = if bold then Paper.MARKER else Paper.HAND
	label.Text = text
	label.TextColor3 = color
	label.TextSize = size
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Position = UDim2.fromOffset(0, y)
	label.Size = UDim2.new(1, 0, 0, size + 4)
	label.Parent = card
	return label
end

local function buildUI()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PartsShopUI"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	card = Instance.new("Frame")
	card.Name = "ShelfCard"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 14)
	card.Size = UDim2.new(0.9, 0, 0, 86)
	Paper.StylePanel(card, Paper.CARD)
	Paper.Tape(card, UDim2.new(0.5, 0, 0, -10), 1.5, 90)
	card.Visible = false
	card.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(380, 86)
	limit.Parent = card
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = card

	nameLabel = makeText("", 20, INK, true, 0)
	nameLabel.Size = UDim2.new(1, -90, 0, 24)
	priceLabel = makeText("", 20, GREEN, true, 0)
	priceLabel.TextXAlignment = Enum.TextXAlignment.Right
	detailLabel = makeText("", 18, INK, false, 26)
	statusLabel = makeText("", 18, MUTED, false, 49)

	highlight = Instance.new("Highlight")
	highlight.Name = "ShelfHighlight"
	highlight.FillTransparency = 1
	highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Enabled = false
	highlight.Parent = gui
end

local function attachPrompt(shelf: Instance)
	if not shelf:IsA("BasePart") or shelf:FindFirstChild("ShelfPrompt") then
		return
	end
	local product = getProduct(shelf)
	if not product then
		warn(`[PartsShopController] Shelf '{shelf:GetFullName()}' has no known PartId or KitId.`)
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ShelfPrompt"
	prompt.ActionText = `Buy for ${product.price}`
	prompt.ObjectText = product.name
	prompt.MaxActivationDistance = Config.PARTS_SHELF_PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = shelf

	prompt.PromptShown:Connect(function()
		shownShelf = shelf
		shownProduct = product
		messageId += 1
		nameLabel.Text = product.name
		priceLabel.Text = `${product.price}`
		detailLabel.Text = product.detail
		showStatus()
		card.Visible = true
		highlight.Adornee = shelf.Parent
		highlight.Enabled = true
	end)
	prompt.PromptHidden:Connect(function()
		if shownShelf == shelf then
			shownShelf = nil
			shownProduct = nil
			card.Visible = false
			highlight.Enabled = false
			highlight.Adornee = nil
		end
	end)
	prompt.Triggered:Connect(function()
		buy(product)
	end)
end

-- Price tags read the catalog, so they can't fall out of date.
local function fillPriceTag(tag: Instance)
	local product: { name: string, price: number }? = getProduct(tag)
	if not product then
		local itemId = tag:GetAttribute(Config.ATTR_ITEM_ID)
		product = if typeof(itemId) == "string" then Catalog[itemId] else nil
	end
	local nameText = tag:FindFirstChild("NameText", true)
	local priceText = tag:FindFirstChild("PriceText", true)
	if product and nameText and nameText:IsA("TextLabel") and priceText and priceText:IsA("TextLabel") then
		nameText.Text = product.name
		priceText.Text = `${product.price}`
	end
end

local function watchTag(tagName: string, callback: (Instance) -> ())
	for _, instance in CollectionService:GetTagged(tagName) do
		task.spawn(callback, instance)
	end
	CollectionService:GetInstanceAddedSignal(tagName):Connect(callback)
end

function PartsShopController.Init()
	if initialized then
		return
	end
	initialized = true
	buildUI()

	local remotes = Remotes.Get()
	local receivedUpdate = false
	local function applySnapshot(snapshot: Types.BuildSnapshot)
		table.clear(looseCounts)
		for _, loose in snapshot.looseParts do
			looseCounts[loose.partId] = (looseCounts[loose.partId] or 0) + 1
		end
	end
	remotes.BuildStateUpdated.OnClientEvent:Connect(function(snapshot: Types.BuildSnapshot)
		receivedUpdate = true
		applySnapshot(snapshot)
	end)
	task.spawn(function()
		local initial = remotes.GetBuildState:InvokeServer() :: Types.BuildSnapshot
		if not receivedUpdate then
			applySnapshot(initial)
		end
	end)

	watchTag(Config.PARTS_SHELF_TAG, attachPrompt)
	watchTag(Config.PRICE_TAG_TAG, fillPriceTag)
end

return PartsShopController
