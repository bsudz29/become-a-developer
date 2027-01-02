--!strict

local Covers = require(script.Parent.Covers)
local DevSprints = require(script.Parent.DevSprints)

export type PortType = "Power" | "Ethernet"

export type DeviceType = "Computer" | "Battery" | "Potato" | "Server" | "Switch" | "Outlet" | "Rack" | "Shelf"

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
	finishedUpdate: boolean?, -- the update being built was finished early
	raceSeconds: number?, -- set if this run counted for an Obby Race
	raceBest: number?,
}

-- One published game, as My Games shows it.
export type GameSummary = {
	id: number,
	title: string,
	gameType: string,
	theme: string,
	version: number,
	picks: { string },
	layout: { [string]: string },
	toggles: { [string]: boolean },
	cover: Covers.Cover?,
	activePlayers: number,
	queuedPlayers: number,
	cashPerTick: number,
	move: string?, -- recorded for its players; see Moves
	visits: number,
	updateSecondsLeft: number?,
	isLaunching: boolean,
}

-- Describes the selected game, except for the fields marked as the whole studio's.
export type HostingSnapshot = {
	cash: number,
	hasPublishedGame: boolean,
	hasPoweredComputer: boolean,
	gameId: number, -- the selected game, or 0 if there are none; actions name the game they are for
	games: { GameSummary }, -- the whole studio's, in slot order
	gameSlots: number, -- how many games the studio can have
	studioPlayers: number, -- playing any of the studio's games
	studioQueued: number,
	studioCashPerTick: number,
	gameTitle: string,
	gameType: string, -- see GameTypes
	theme: string, -- the game's skin; see Themes
	version: number,
	picks: { string }, -- chosen update IDs, oldest first (see GameTypes)
	layout: { [string]: string }, -- where they were put (see Placements)
	toggles: { [string]: boolean }, -- the extras switched on (see GameToggles)
	move: string?, -- recorded for its players; see Moves
	upgradeLevel: number,
	cover: Covers.Cover?, -- the saved cover shot
	builtPicks: { string }, -- the live updates plus any held for a launch; the next one is added to these
	builtLayout: { [string]: string },
	heldCount: number,
	isHolding: boolean, -- finished updates wait for a launch
	launch: { kind: "bundle" | "event", secondsLeft: number }?, -- set while a launch counts down
	rushSecondsLeft: number?, -- set while a launch is bringing extra players
	rushAdmitted: number, -- how many got in when it launched
	eventSecondsLeft: number?, -- set while a timed event is on
	eventReadyIn: number?, -- set while the next event isn't ready
	updateCost: number,
	updateSeconds: number, -- how long the next update would take
	activePlayers: number,
	queuedPlayers: number,
	totalCapacity: number, -- shared by all the studio's games
	onlineServers: number,
	isViral: boolean,
	cashPerPlayer: number,
	cashPerTick: number,
	maxVersion: number, -- highest version the PC's RAM can build
	pcTiers: PcTiers, -- how good the game looks, moves, and how busy it is; see PcEffects
	team: { string }, -- who the player has hired; see Team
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

-- One game at a studio's kiosk, as visitors see it.
export type KioskGame = {
	id: number,
	title: string, -- filtered, so it can differ from what the owner typed
	gameType: string,
	theme: string,
	version: number,
	picks: { string },
	layout: { [string]: string },
	toggles: { [string]: boolean },
	cover: Covers.Cover?,
	move: string?, -- recorded for its players; see Moves
	gpuTier: number,
	likes: number,
	isLiked: boolean, -- by the player asking
}

export type Kiosk = {
	ownerName: string,
	games: { KioskGame },
	selectedId: number, -- the game on the sign
}

export type VisitResult = {
	ok: boolean,
	error: string?,
	game: KioskGame?,
	pcTiers: PcTiers?, -- the owner's, because their PC decides how the game looks
	activePlayers: number?,
	eventSecondsLeft: number?,
}

export type LikeResult = {
	ok: boolean,
	error: string?,
	likes: number?,
}

return {}
