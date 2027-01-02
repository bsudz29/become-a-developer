--!strict

-- Everything the hardware store sells, described the same way for its shelves and for orders from the office PC.

local BuildRules = require(script.Parent.BuildRules)
local Buildings = require(script.Parent.Buildings)
local Catalog = require(script.Parent.Catalog)
local Config = require(script.Parent.Config)
local GameTypes = require(script.Parent.GameTypes)
local PartsCatalog = require(script.Parent.PartsCatalog)
local PartsKits = require(script.Parent.PartsKits)
local PcEffects = require(script.Parent.PcEffects)

export type Product = {
	id: string,
	name: string,
	detail: string,
	price: number,
	parts: { [string]: number }?, -- small parts inside; nil for hardware that is carried and placed
}
export type Section = { title: string, ids: { string } }
export type Order = {
	devices: { [string]: number }, -- Catalog ID -> how many
	parts: { [string]: number }, -- PartsCatalog ID -> how many, with kits unpacked
	deviceCount: number,
	partCount: number,
	total: number,
}

local HardwareProducts = {}

-- What the office PC can order, in the order it's listed. IDs come from Catalog, PartsKits, or PartsCatalog.
HardwareProducts.SECTIONS = {
	{ title = "Shelves and racks", ids = { "equipment_shelf", "server_rack", "rack_server" } },
	{ title = "Servers", ids = { "starter_server", "server_chassis_basic", "server_basic" } },
	{ title = "Power and network", ids = { "network_switch", "power_outlet" } },
	{
		title = "Server parts",
		ids = { "server_board_basic", "server_cpu_basic", "server_cooler_basic", "server_ram_basic", "server_storage_basic", "server_psu_basic" },
	},
	{
		title = "PC upgrades",
		ids = { "pc_ram_basic", "pc_ram_pro", "pc_ram_elite", "pc_cpu_basic", "pc_cpu_pro", "pc_gpu_basic", "pc_gpu_pro", "pc_gpu_elite" },
	},
} :: { Section }

-- Shorter than the store's text, to fit one line of the order form.
local DEVICE_DETAILS: { [string]: string } = {
	starter_server = "Holds 4 players. Ready to plug in",
	server_chassis_basic = "Empty case for a server you build yourself",
	network_switch = "More Ethernet ports for more servers",
	power_outlet = "More power sockets",
	equipment_shelf = "Keeps 3 things off the floor",
	server_rack = "Holds 6 servers on one pair of cables",
	rack_server = "Holds 40 players. Goes in a rack",
}

local function describePart(part: PartsCatalog.Part): string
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

function HardwareProducts.GetPart(id: any): Product?
	local part = if typeof(id) == "string" then PartsCatalog[id] else nil
	return if part
		then { id = part.id, name = part.name, detail = describePart(part), price = part.price, parts = { [part.id] = 1 } }
		else nil
end

function HardwareProducts.GetKit(id: any): Product?
	local kit = if typeof(id) == "string" then PartsKits[id] else nil
	if not kit then
		return nil
	end
	local price = 0
	for partId, count in kit.parts do
		price += PartsCatalog[partId].price * count
	end
	return { id = id, name = kit.name, detail = kit.detail, price = price, parts = kit.parts }
end

-- The empty server case is in both catalogs. It's hardware to place, so the hardware catalog comes first.
function HardwareProducts.Get(id: any): Product?
	local device = if typeof(id) == "string" then Catalog[id] else nil
	if device then
		return { id = device.id, name = device.name, detail = DEVICE_DETAILS[device.id] or device.benefit, price = device.price }
	end
	return HardwareProducts.GetKit(id) or HardwareProducts.GetPart(id)
end

-- The building that unlocks a product the player can't order yet, or nil if they can.
function HardwareProducts.GetLock(id: string, buildingLevel: number): string?
	local unlockLevel = if Catalog[id] then Catalog[id].unlockLevel else nil
	return if unlockLevel and unlockLevel > buildingLevel then string.lower(Buildings.Get(unlockLevel).name) else nil
end

-- Checks a cart of product IDs and quantities. Nil if any line is wrong, so an order is never partly filled.
function HardwareProducts.ReadCart(cart: any, buildingLevel: number): Order?
	if typeof(cart) ~= "table" then
		return nil
	end
	local order: Order = { devices = {}, parts = {}, deviceCount = 0, partCount = 0, total = 0 }
	for id, count in cart do
		local product = HardwareProducts.Get(id)
		if not product or typeof(count) ~= "number" or count % 1 ~= 0 or count < 1 or count > Config.MAX_PARTS_PER_LINE then
			return nil
		end
		local device = Catalog[id]
		if device and (device.unlockRequirement or HardwareProducts.GetLock(id, buildingLevel)) then
			return nil
		end
		order.total += product.price * count
		if product.parts then
			for partId, each in product.parts do
				order.parts[partId] = (order.parts[partId] or 0) + each * count
				order.partCount += each * count
			end
		else
			order.devices[id] = count
			order.deviceCount += count
		end
	end
	return if order.deviceCount + order.partCount > 0 then order else nil
end

return HardwareProducts
