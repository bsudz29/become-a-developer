--!strict

-- Hardware orders from the office PC. Small parts go straight to the owner's spares. Bulky hardware waits in the
-- studio as boxes, to be picked up one at a time and placed like anything bought at the store.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Config = require(ReplicatedStorage.Shared.Config)
local Buildings = require(ReplicatedStorage.Shared.Buildings)
local HardwareProducts = require(ReplicatedStorage.Shared.HardwareProducts)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local BuildService = require(script.Parent.BuildService)
local CarryBoxes = require(script.Parent.CarryBoxes)
local DeliveryPile = require(script.Parent.DeliveryPile)
local EconomyService = require(script.Parent.EconomyService)
local HostingService = require(script.Parent.HostingService)
local PlotService = require(script.Parent.PlotService)
local StoreService = require(script.Parent.StoreService)

local OrderService = {}

local lastOrderByUserId: { [number]: number } = {}
local initialized = false

-- Oldest first. Hardware removed from the catalog stays saved but can't be picked up.
local function getWaiting(player: Player): { StoreService.OwnedItem }
	local waiting: { StoreService.OwnedItem } = {}
	for _, owned in StoreService.GetOwnedItems(player) or {} do
		if owned.location == "Delivery" and Catalog[owned.itemId] then
			table.insert(waiting, owned)
		end
	end
	return waiting
end

local function showDelivery(player: Player)
	local waiting = getWaiting(player)
	player:SetAttribute(Config.ATTR_DELIVERY_COUNT, #waiting)
	local plot = PlotService.GetPlot(player)
	if plot then
		local kinds: { CarryBoxes.BoxKind } = {}
		for _, owned in waiting do
			table.insert(kinds, CarryBoxes.GetKind(Catalog[owned.itemId].deviceType))
		end
		DeliveryPile.Show(plot, kinds, if waiting[1] then Catalog[waiting[1].itemId].name else "")
	end
end

-- `orderId` goes up with each order in a session. Sending the same one again, after a lost reply, doesn't buy twice.
-- Nothing here yields between the checks and the delivery, so two orders can't overlap.
local function handleOrder(player: Player, orderId: any, cart: any): Types.ActionResult
	local ownedItems = StoreService.GetOwnedItems(player)
	if not ownedItems then
		return { ok = false, error = "Wait for your plot to load." }
	end
	if Buildings.GetLevel(player) < Buildings.OFFICE then
		return { ok = false, error = "Orders unlock with the office." }
	end
	if typeof(orderId) ~= "number" or orderId % 1 ~= 0 or orderId < 1 then
		return { ok = false, error = "That order didn't work. Try again." }
	end
	if orderId <= (lastOrderByUserId[player.UserId] or 0) then
		return { ok = true }
	end
	local problem = HostingService.CheckComputer(player)
	if problem then
		return { ok = false, error = problem }
	end
	local order = HardwareProducts.ReadCart(cart, Buildings.GetLevel(player))
	if not order then
		return { ok = false, error = "That order didn't work. Try again." }
	end

	local looseCount = 0
	for _, owned in ownedItems do
		if owned.location == "Crate" or owned.location == "Shelf" then
			looseCount += 1
		end
	end
	if order.partCount > 0 and looseCount + order.partCount > Config.MAX_LOOSE_PARTS then
		return { ok = false, error = `You can keep {Config.MAX_LOOSE_PARTS} spare parts, and you have {looseCount}.` }
	end
	local waitingCount = #getWaiting(player)
	if order.deviceCount > 0 and waitingCount + order.deviceCount > Config.MAX_WAITING_BOXES then
		return { ok = false, error = `{Config.MAX_WAITING_BOXES} boxes can wait at once, and you have {waitingCount}.` }
	end
	if not EconomyService.TrySpend(player, order.total) then
		return { ok = false, error = `Not enough cash (${order.total} needed).` }
	end

	lastOrderByUserId[player.UserId] = orderId
	local function deliver(items: { [string]: number }, location: "Delivery" | "Shelf")
		for itemId, count in items do
			for _ = 1, count do
				table.insert(ownedItems, {
					ownedItemId = `owned_{HttpService:GenerateGUID(false)}`,
					itemId = itemId,
					location = location,
				} :: StoreService.OwnedItem)
			end
		end
	end
	deliver(order.devices, "Delivery")
	deliver(order.parts, "Shelf")
	showDelivery(player)
	BuildService.Broadcast(player)
	return { ok = true }
end

-- Only ever looks at the player's own plot and items, so nobody can take another studio's delivery.
local function handlePickUp(player: Player): Types.ActionResult
	local plot = PlotService.GetPlot(player)
	local pile = if plot then plot.model:FindFirstChild("DeliveryPile") else nil
	local nextItem = getWaiting(player)[1]
	if not pile or not pile:IsA("Model") or not nextItem then
		return { ok = false, error = "Nothing to pick up." }
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not (root and root:IsA("BasePart")) then
		return { ok = false, error = "Character not ready." }
	end
	if (root.Position - pile:GetPivot().Position).Magnitude > Config.STORE_INTERACT_DISTANCE then
		return { ok = false, error = "Move closer to your delivery." }
	end
	if not StoreService.StartCarrying(player, nextItem) then
		return { ok = false, error = "Place the item you're carrying first." }
	end
	showDelivery(player)
	return { ok = true }
end

-- Call after the plot, its items, or both are replaced.
function OrderService.StartPlayer(player: Player)
	showDelivery(player)
end

function OrderService.StopPlayer(player: Player)
	lastOrderByUserId[player.UserId] = nil
end

function OrderService.Init()
	if initialized then
		return
	end
	initialized = true
	local remotes = Remotes.Get()
	remotes.OrderHardware.OnServerInvoke = handleOrder
	remotes.PickUpDelivery.OnServerInvoke = handlePickUp
end

return OrderService
