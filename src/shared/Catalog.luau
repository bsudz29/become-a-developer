--!strict

local Buildings = require(script.Parent.Buildings)
local PartsCatalog = require(script.Parent.PartsCatalog)
local Types = require(script.Parent.Types)

export type CatalogItem = {
	id: string,
	name: string,
	category: "Server" | "Networking" | "Power" | "Rack",
	deviceType: Types.DeviceType,
	templateName: string,
	price: number,
	benefit: string,
	compatibility: string,
	slotCapacity: number?,
	unlockRequirement: string?,
	unlockLevel: number?, -- the building level that can order it; missing means any
	rackOnly: boolean?, -- goes in a rack, never on the floor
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
	equipment_shelf = {
		id = "equipment_shelf",
		name = "Equipment Shelf",
		category = "Rack",
		deviceType = "Shelf",
		templateName = "EquipmentShelf",
		price = 200,
		benefit = "Keeps 3 servers, switches, or power strips off the floor.",
		compatibility = "Equipment on it still needs its own cables.",
		slotCapacity = 0,
	},
	server_rack = {
		id = "server_rack",
		name = "Server Rack",
		category = "Rack",
		deviceType = "Rack",
		templateName = "ServerRack",
		price = 5000,
		benefit = "Holds 6 servers on one power cable and one network cable.",
		compatibility = "Any server fits. Racks can be chained together.",
		slotCapacity = 0,
		unlockLevel = Buildings.WAREHOUSE,
	},
	rack_server = {
		id = "rack_server",
		name = "Rack Server",
		category = "Server",
		deviceType = "Server",
		templateName = "RackServer",
		price = 12000,
		benefit = "Holds 40 players. Ready to run as soon as it's in a rack.",
		compatibility = "Goes in a Server Rack.",
		slotCapacity = 40,
		unlockLevel = Buildings.WAREHOUSE,
		rackOnly = true,
	},
}

return table.freeze(Catalog)
