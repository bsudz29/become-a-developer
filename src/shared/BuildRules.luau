--!strict

-- Pure rules for hand-built servers. The client uses them for previews; the server must run them again.
local PartsCatalog = require(script.Parent.PartsCatalog)

-- Slot ID -> part ID for everything inside one chassis.
export type InstalledParts = { [string]: string }

export type BuildStatus = {
	playerSlots: number, -- what the build supports once it boots
	watts: number,
	supplyWatts: number,
	bootProblem: string?, -- first problem to fix; nil means it can boot
	limitNote: string?, -- set when the CPU or RAM is holding the other back
}

local BuildRules = {}

local SINGLE_SLOTS: { [string]: PartsCatalog.PartKind } = {
	motherboard = "Motherboard",
	cpu = "Cpu",
	cooler = "Cooler",
	storage = "Storage",
	power_supply = "PowerSupply",
}

local NEEDS_MOTHERBOARD: { [string]: boolean } = { Cpu = true, Ram = true, Storage = true }
local TIER_MATCHED: { [string]: boolean } = { Cpu = true, Ram = true }

-- Boot check order: players see one problem at a time.
local REQUIRED_SLOTS = {
	{ slotId = "motherboard", problem = "No motherboard installed" },
	{ slotId = "cpu", problem = "No CPU installed" },
	{ slotId = "cooler", problem = "No CPU cooler installed" },
	{ slotId = "ram", problem = "No RAM installed" },
	{ slotId = "storage", problem = "No storage drive installed" },
	{ slotId = "power_supply", problem = "No power supply installed" },
}

local function getInstalledPart(installed: InstalledParts, slotId: string): PartsCatalog.Part?
	local partId = installed[slotId]
	return if partId then PartsCatalog[partId] else nil
end

local function getRamIndex(slotId: string): number?
	local digits = string.match(slotId, "^ram_([1-9])$")
	return if digits then tonumber(digits) else nil
end

local function hasRam(installed: InstalledParts): boolean
	for slotId in installed do
		if getRamIndex(slotId) and getInstalledPart(installed, slotId) then
			return true
		end
	end
	return false
end

function BuildRules.GetSlotKind(slotId: string): PartsCatalog.PartKind?
	return if getRamIndex(slotId) then "Ram" else SINGLE_SLOTS[slotId]
end

-- RAM has several slots, so it reports the first one.
function BuildRules.GetSlotForKind(kind: PartsCatalog.PartKind): string
	for slotId, slotKind in SINGLE_SLOTS do
		if slotKind == kind then
			return slotId
		end
	end
	return "ram_1"
end

function BuildRules.CanInstall(installed: InstalledParts, slotId: string, partId: string): (boolean, string?)
	local part = PartsCatalog[partId]
	local slotKind = BuildRules.GetSlotKind(slotId)
	if not part or not slotKind then
		return false, "Unknown part or slot."
	end
	if part.kind ~= slotKind then
		return false, `{part.name} doesn't go there.`
	end
	if installed[slotId] then
		return false, "Take out the old part first."
	end

	local board = getInstalledPart(installed, "motherboard")
	if NEEDS_MOTHERBOARD[part.kind] and not board then
		return false, "Install the motherboard first."
	end
	if board and TIER_MATCHED[part.kind] and part.tier ~= board.tier then
		return false, `This motherboard needs {board.tier} parts.`
	end
	local ramIndex = getRamIndex(slotId)
	if ramIndex and board and ramIndex > (board.ramSlots or 0) then
		return false, "This motherboard doesn't have that RAM slot."
	end
	if part.kind == "Cooler" and not getInstalledPart(installed, "cpu") then
		return false, "Install the CPU first."
	end
	return true, nil
end

function BuildRules.CanRemove(installed: InstalledParts, slotId: string): (boolean, string?)
	if not installed[slotId] then
		return false, "Nothing is installed there."
	end
	if slotId == "cpu" and installed.cooler then
		return false, "Take off the CPU cooler first."
	end
	if slotId == "motherboard" and (installed.cpu or installed.storage or installed.cooler or hasRam(installed)) then
		return false, "Take out the parts on the motherboard first."
	end
	return true, nil
end

function BuildRules.Evaluate(installed: InstalledParts): BuildStatus
	local watts = 0
	local ramPlayers = 0
	for slotId in installed do
		local part = getInstalledPart(installed, slotId)
		if part then
			watts += part.watts
			if part.kind == "Ram" then
				ramPlayers += part.playerSlots or 0
			end
		end
	end

	local cpu = getInstalledPart(installed, "cpu")
	local supply = getInstalledPart(installed, "power_supply")
	local cpuPlayers = if cpu then cpu.playerSlots or 0 else 0
	local supplyWatts = if supply then supply.supplyWatts or 0 else 0
	local playerSlots = math.min(cpuPlayers, ramPlayers)

	local bootProblem: string? = nil
	for _, required in REQUIRED_SLOTS do
		local present = if required.slotId == "ram"
			then hasRam(installed)
			else getInstalledPart(installed, required.slotId) ~= nil
		if not present then
			bootProblem = required.problem
			break
		end
	end
	if not bootProblem and watts > supplyWatts then
		bootProblem = `Power supply too small: needs {watts} W, has {supplyWatts} W`
	end

	local limitNote: string? = nil
	if not bootProblem and cpuPlayers ~= ramPlayers then
		local limiter = if ramPlayers < cpuPlayers then "RAM" else "CPU"
		limitNote = `{limiter} is limiting this server to {playerSlots} players`
	end

	return {
		playerSlots = playerSlots,
		watts = watts,
		supplyWatts = supplyWatts,
		bootProblem = bootProblem,
		limitNote = limitNote,
	}
end

return BuildRules
