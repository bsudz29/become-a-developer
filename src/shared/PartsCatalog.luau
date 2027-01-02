--!strict

export type PartKind = "Chassis" | "Motherboard" | "Cpu" | "Cooler" | "Ram" | "Storage" | "PowerSupply"
	| "PcRam" | "PcCpu" | "PcGpu"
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
	maxVersion: number?, -- PcRam: highest game version it can build; nil means no limit
	updateSpeed: number?, -- PcCpu: divides the update time
	demand: number?, -- PcGpu: extra players who want to play
}

-- Server parts are Basic only until PC building step 5. Dev PC parts have every tier.
local PartsCatalog: { [string]: Part } = {
	server_chassis_basic = {
		id = "server_chassis_basic",
		name = "Basic Server Chassis",
		kind = "Chassis",
		tier = "Basic",
		price = 120,
		watts = 0,
	},
	server_board_basic = {
		id = "server_board_basic",
		name = "Basic Server Motherboard",
		kind = "Motherboard",
		tier = "Basic",
		price = 160,
		watts = 30,
		ramSlots = 2,
	},
	server_cpu_basic = {
		id = "server_cpu_basic",
		name = "Basic Server CPU",
		kind = "Cpu",
		tier = "Basic",
		price = 240,
		watts = 65,
		playerSlots = 16,
	},
	server_cooler_basic = {
		id = "server_cooler_basic",
		name = "Basic CPU Cooler",
		kind = "Cooler",
		tier = "Basic",
		price = 60,
		watts = 5,
	},
	server_ram_basic = {
		id = "server_ram_basic",
		name = "Basic RAM Stick",
		kind = "Ram",
		tier = "Basic",
		price = 90,
		watts = 5,
		playerSlots = 8,
	},
	server_storage_basic = {
		id = "server_storage_basic",
		name = "Basic Storage Drive",
		kind = "Storage",
		tier = "Basic",
		price = 100,
		watts = 10,
	},
	server_psu_basic = {
		id = "server_psu_basic",
		name = "Basic Power Supply",
		kind = "PowerSupply",
		tier = "Basic",
		price = 140,
		watts = 0,
		supplyWatts = 200,
	},
	pc_ram_basic = {
		id = "pc_ram_basic",
		name = "8 GB RAM",
		kind = "PcRam",
		tier = "Basic",
		price = 60,
		watts = 0,
		maxVersion = 4,
	},
	pc_ram_pro = {
		id = "pc_ram_pro",
		name = "16 GB RAM",
		kind = "PcRam",
		tier = "Pro",
		price = 1500,
		watts = 0,
		maxVersion = 7,
	},
	pc_ram_elite = {
		id = "pc_ram_elite",
		name = "32 GB RAM",
		kind = "PcRam",
		tier = "Elite",
		price = 12000,
		watts = 0,
	},
	pc_cpu_basic = {
		id = "pc_cpu_basic",
		name = "Quick CPU",
		kind = "PcCpu",
		tier = "Basic",
		price = 600,
		watts = 0,
		updateSpeed = 1.5,
	},
	pc_cpu_pro = {
		id = "pc_cpu_pro",
		name = "Fast CPU",
		kind = "PcCpu",
		tier = "Pro",
		price = 6000,
		watts = 0,
		updateSpeed = 2,
	},
	pc_gpu_basic = {
		id = "pc_gpu_basic",
		name = "Starter GPU",
		kind = "PcGpu",
		tier = "Basic",
		price = 400,
		watts = 0,
		demand = 2,
	},
	pc_gpu_pro = {
		id = "pc_gpu_pro",
		name = "Pro GPU",
		kind = "PcGpu",
		tier = "Pro",
		price = 4000,
		watts = 0,
		demand = 5,
	},
	pc_gpu_elite = {
		id = "pc_gpu_elite",
		name = "Elite GPU",
		kind = "PcGpu",
		tier = "Elite",
		price = 25000,
		watts = 0,
		demand = 9,
	},
}

return table.freeze(PartsCatalog)
