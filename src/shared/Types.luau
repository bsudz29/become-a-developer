--!strict

local DevSprints = require(script.Parent.DevSprints)

export type PortType = "Power" | "Ethernet"

export type DeviceType = "Computer" | "Battery" | "Potato" | "Server" | "Switch" | "Outlet"

export type PortRef = {
	deviceId: string,
	portId: string,
}

export type CableConnection = {
	id: string,
	portType: PortType,
	a: PortRef,
	b: PortRef,
	locked: boolean,
}

export type DeviceStatus = {
	deviceId: string,
	deviceType: DeviceType,
	hasPower: boolean,
	hasNetwork: boolean,
	isOnline: boolean,
	statusReason: string,
	slotCapacity: number,
}

export type PlotSnapshot = {
	plotId: string,
	ownerUserId: number,
	totalCapacity: number,
	onlineServers: number,
	devices: { [string]: DeviceStatus },
	connections: { [string]: CableConnection },
}

export type ActionResult = {
	ok: boolean,
	error: string?,
}

export type PlaytestResult = {
	ok: boolean,
	error: string?,
	finishedUpdate: boolean?, -- the update being built went live early
}

export type HostingSnapshot = {
	cash: number,
	hasPublishedGame: boolean,
	hasPoweredComputer: boolean,
	gameTitle: string,
	gameType: string, -- see GameTypes
	theme: string, -- the game's skin; see Themes
	version: number,
	picks: { string }, -- chosen update IDs, oldest first (see GameTypes)
	layout: { [string]: string }, -- where they were put (see Placements)
	toggles: { [string]: boolean }, -- the extras switched on (see GameToggles)
	upgradeLevel: number,
	updateCost: number,
	updateSeconds: number, -- how long the next update would take
	activePlayers: number,
	queuedPlayers: number,
	totalCapacity: number,
	onlineServers: number,
	isViral: boolean,
	cashPerPlayer: number,
	cashPerTick: number,
	maxVersion: number, -- highest version the PC's RAM can build
	pcTiers: PcTiers, -- how good the game looks, moves, and how busy it is; see PcEffects
	updateSecondsLeft: number?, -- set while an update is being built
	buildingId: string?, -- the update being built
	sprint: DevSprints.Sprint?, -- the Dev Sprint for it, until it's done
	hypeSecondsLeft: number?, -- set while Launch Hype is on
}

export type CarriedItemSnapshot = {
	ownedItemId: string,
	itemId: string,
	name: string,
	deviceType: DeviceType,
}

export type LoosePart = {
	ownedItemId: string,
	partId: string,
	location: string, -- "Crate" or "Shelf"
}

-- How good each dev PC part is, from 0 (original) to 3 (Elite). A CPU or GPU without wall power counts as 0.
export type PcTiers = { gpu: number, cpu: number, ram: number }

export type PcStats = {
	tiers: PcTiers,
	maxVersion: number, -- highest game version the PC can build
	updateSpeed: number, -- from the CPU; divides how long updates take
	demand: number,
	powerNote: string?, -- set when fitted parts are waiting for wall power
}

export type MachineBuild = {
	machineId: string,
	parts: { [string]: LoosePart }, -- slot ID -> installed part
	poweredOn: boolean,
	playerSlots: number,
	watts: number,
	supplyWatts: number,
	bootProblem: string?,
	limitNote: string?,
	pcStats: PcStats?, -- set only for the dev PC
}

export type BuildSnapshot = {
	machines: { [string]: MachineBuild },
	looseParts: { LoosePart },
}

return {}
