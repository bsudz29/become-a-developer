--!strict

export type PartKind = "Chassis" | "Motherboard" | "Cpu" | "Cooler" | "Ram" | "Storage" | "PowerSupply"
export type Tier = "Basic" | "Pro" | "Elite"

export type Part = {
	id: string,
	name: string,
	kind: PartKind,
	tier: Tier,
	price: number, -- placeholder until the balancing pass
	watts: number,
	playerSlots: number?, -- Cpu and Ram
	ramSlots: number?, -- Motherboard
	supplyWatts: number?, -- PowerSupply
}

-- Basic server parts. Pro and Elite arrive in PC building step 5.
local PartsCatalog: { [string]: Part } = {
	server_chassis_basic = {
		id = "server_chassis_basic",
		name = "Basic Server Chassis",
		kind = "Chassis",
		tier = "Basic",
		price = 15,
		watts = 0,
	},
	server_board_basic = {
		id = "server_board_basic",
		name = "Basic Server Motherboard",
		kind = "Motherboard",
		tier = "Basic",
		price = 18,
		watts = 30,
		ramSlots = 2,
	},
	server_cpu_basic = {
		id = "server_cpu_basic",
		name = "Basic Server CPU",
		kind = "Cpu",
		tier = "Basic",
		price = 26,
		watts = 65,
		playerSlots = 8,
	},
	server_cooler_basic = {
		id = "server_cooler_basic",
		name = "Basic CPU Cooler",
		kind = "Cooler",
		tier = "Basic",
		price = 8,
		watts = 5,
	},
	server_ram_basic = {
		id = "server_ram_basic",
		name = "Basic RAM Stick",
		kind = "Ram",
		tier = "Basic",
		price = 12,
		watts = 5,
		playerSlots = 4,
	},
	server_storage_basic = {
		id = "server_storage_basic",
		name = "Basic Storage Drive",
		kind = "Storage",
		tier = "Basic",
		price = 11,
		watts = 10,
	},
	server_psu_basic = {
		id = "server_psu_basic",
		name = "Basic Power Supply",
		kind = "PowerSupply",
		tier = "Basic",
		price = 18,
		watts = 0,
		supplyWatts = 200,
	},
}

return table.freeze(PartsCatalog)
