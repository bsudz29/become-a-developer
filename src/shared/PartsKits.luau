--!strict

-- Bundles sold from one shelf at the hardware store. The price is the sum of the parts.
export type Kit = { name: string, detail: string, parts: { [string]: number } }

local PartsKits: { [string]: Kit } = {
	server_basic = {
		name = "Complete Server Kit",
		detail = "Every part for one Basic server. The case is sold separately.",
		parts = {
			server_board_basic = 1,
			server_cpu_basic = 1,
			server_cooler_basic = 1,
			server_ram_basic = 2,
			server_storage_basic = 1,
			server_psu_basic = 1,
		},
	},
}

return table.freeze(PartsKits)
