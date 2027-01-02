--!strict

local PartsCatalog = require(script.Parent.PartsCatalog)
local Types = require(script.Parent.Types)

export type CatalogItem = {
	id: string,
	name: string,
	category: "Server" | "Networking" | "Power",
	deviceType: Types.DeviceType,
	templateName: string,
	price: number,
	benefit: string,
	compatibility: string,
	slotCapacity: number?,
	unlockRequirement: string?,
}

local Catalog: { [string]: CatalogItem } = {
	starter_server = {
		id = "starter_server",
		name = "Starter Server Box",
		category = "Server",
		deviceType = "Server",
		templateName = "StarterServer",
		price = 150,
		benefit = "+4 concurrent NPC player slots once powered and connected to Ethernet.",
		compatibility = "Needs 1 Power port and 1 Ethernet path to a powered PC.",
		slotCapacity = 4,
		unlockRequirement = nil,
	},
	-- The empty chassis is placed like other hardware. BuildService handles the parts inside it.
	server_chassis_basic = {
		id = "server_chassis_basic",
		name = PartsCatalog.server_chassis_basic.name,
		category = "Server",
		deviceType = "Server",
		templateName = "ServerChassisBasic",
		price = PartsCatalog.server_chassis_basic.price,
		benefit = "Empty case for a server you build yourself. A full Basic build holds 16 players.",
		compatibility = "Needs a motherboard, CPU, cooler, RAM, storage, and power supply.",
		slotCapacity = 0,
		unlockRequirement = nil,
	},
	network_switch = {
		id = "network_switch",
		name = "Basic Network Switch",
		category = "Networking",
		deviceType = "Switch",
		templateName = "BasicSwitch",
		price = 150,
		benefit = "Adds extra Ethernet ports to link more servers to your PC.",
		compatibility = "Must be powered before Ethernet passes through it.",
		slotCapacity = 0,
		unlockRequirement = nil,
	},
	power_outlet = {
		id = "power_outlet",
		name = "Spare Power Strip",
		category = "Power",
		deviceType = "Outlet",
		templateName = "SpareOutlet",
		price = 80,
		benefit = "Provides extra power ports for additional servers or switches.",
		compatibility = "Connects Power cables to any equipment inside your plot.",
		slotCapacity = 0,
		unlockRequirement = nil,
	},
}

return table.freeze(Catalog)
