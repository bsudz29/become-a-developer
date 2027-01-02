--!strict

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
	version: number,
	picks: { string }, -- chosen update IDs, oldest first (see GameTypes)
	upgradeLevel: number,
	updateCost: number,
	activePlayers: number,
	queuedPlayers: number,
	totalCapacity: number,
	onlineServers: number,
	isViral: boolean,
	cashPerPlayer: number,
	cashPerTick: number,
	maxVersion: number, -- highest version the PC's RAM can build
	updateSecondsLeft: number?, -- set while an update is being built
	buildingId: string?, -- the update being built
	hypeSecondsLeft: number?, -- set while Launch Hype is on
	hypeReadyIn: number, -- seconds until beating the game can start Launch Hype again; 0 when ready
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

export type PcStats = {
	maxVersion: number, -- highest game version the PC can build
	updateSeconds: number,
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
