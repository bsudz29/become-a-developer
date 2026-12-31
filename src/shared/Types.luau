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

export type HostingSnapshot = {
	cash: number,
	hasPublishedGame: boolean,
	hasPoweredComputer: boolean,
	gameTitle: string,
	version: number,
	upgradeLevel: number,
	updateCost: number,
	activePlayers: number,
	queuedPlayers: number,
	totalCapacity: number,
	onlineServers: number,
	isViral: boolean,
	cashPerPlayer: number,
	cashPerTick: number,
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

export type MachineBuild = {
	machineId: string,
	parts: { [string]: LoosePart }, -- slot ID -> installed part
	poweredOn: boolean,
	playerSlots: number,
	watts: number,
	supplyWatts: number,
	bootProblem: string?,
	limitNote: string?,
}

export type BuildSnapshot = {
	machines: { [string]: MachineBuild },
	looseParts: { LoosePart },
}

return {}
