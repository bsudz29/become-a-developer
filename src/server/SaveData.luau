--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Covers = require(ReplicatedStorage.Shared.Covers)
local GameToggles = require(ReplicatedStorage.Shared.GameToggles)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Launches = require(ReplicatedStorage.Shared.Launches)
local Moves = require(ReplicatedStorage.Shared.Moves)
local Placements = require(ReplicatedStorage.Shared.Placements)
local Buildings = require(ReplicatedStorage.Shared.Buildings)
local Team = require(ReplicatedStorage.Shared.Team)
local Themes = require(ReplicatedStorage.Shared.Themes)
local Types = require(ReplicatedStorage.Shared.Types)

export type Placement = { x: number, z: number, yaw: number, rackId: string?, rackSlot: number? } -- the last two only in a rack
-- Carried: in hand or waiting to be carried. Delivery: ordered hardware still in its box. Crate/Shelf: loose parts. Installed: inside a machine's slot.
export type ItemLocation = "Carried" | "Delivery" | "Placed" | "Crate" | "Shelf" | "Installed"
export type Item = {
	id: string,
	itemId: string,
	location: ItemLocation,
	placement: Placement?, -- Placed only
	machineId: string?, -- Installed only
	slotId: string?, -- Installed only
	poweredOff: boolean?, -- hand-built machines only; missing means on
}
export type Cable = { a: Types.PortRef, b: Types.PortRef }
export type SavedGame = {
	id: number, -- never reused within a save, so two games can share a name
	title: string,
	gameType: string,
	version: number,
	upgradeLevel: number,
	picks: GameTypes.Picks,
	layout: Placements.Layout,
	held: GameTypes.Picks, -- finished updates waiting for a launch; not counted in version
	heldLayout: Placements.Layout,
	isHolding: boolean,
	eventEndsAt: number, -- os.time(), as is eventReadyAt
	eventReadyAt: number,
	toggles: GameToggles.Toggles,
	theme: string,
	cover: Covers.Cover?,
	visits: number,
	move: string?, -- recorded on the motion capture stage
	likes: { number }, -- the user IDs of everyone who gave it a thumbs-up
}
export type Portfolio = {
	games: { SavedGame }, -- published games, in slot order
	selectedId: number, -- the one open on the PC; 0 if there are none
	nextId: number,
	totalVisits: number, -- to every game the player has ever had, even replaced ones
}
export type Profile = {
	version: number,
	cash: number,
	buildingLevel: number,
	portfolio: Portfolio,
	goals: { [string]: number }, -- goal ID -> best progress, for the current building
	team: Team.Roster,
	items: { Item },
	layout: { [string]: Placement },
	cables: { Cable }?,
}

local SaveData = {}
local VERSION = 9 -- 3 added the portfolio; 4 added deliveries; 5 added likes; 6 added the team; 7 added visits; 8 added a third building; 9 added the garage and goals
local OLDEST_READABLE_VERSION = 1

function SaveData.New(): Profile
	return {
		version = VERSION,
		cash = Config.STARTING_CASH,
		buildingLevel = 0,
		portfolio = { games = {}, selectedId = 0, nextId = 1, totalVisits = 0 },
		goals = {},
		team = {},
		items = {},
		layout = {},
		-- A new plot uses the artist's prewires. A saved empty list means none of the removable cables are connected.
		cables = nil,
	}
end

local function isFinite(value: any): boolean
	return typeof(value) == "number" and math.abs(value) < math.huge
end

local function isInteger(value: any, minimum: number): boolean
	return isFinite(value) and value >= minimum and value % 1 == 0 and value <= 9007199254740991
end

local function isId(value: any): boolean
	return typeof(value) == "string" and #value > 0 and #value <= 128 and utf8.len(value) ~= nil
end

local function readPlacement(raw: any): Placement?
	if typeof(raw) ~= "table" or not isFinite(raw.x) or not isFinite(raw.z) or not isFinite(raw.yaw)
		or math.abs(raw.x) > 100000 or math.abs(raw.z) > 100000 or math.abs(raw.yaw) > math.pi + 0.00001
	then
		return nil
	end
	local placement: Placement = { x = raw.x, z = raw.z, yaw = raw.yaw }
	if isId(raw.rackId) and isInteger(raw.rackSlot, 1) then
		placement.rackId = raw.rackId
		placement.rackSlot = raw.rackSlot
	end
	return placement
end

local function readPort(raw: any): Types.PortRef?
	if typeof(raw) ~= "table" or not isId(raw.deviceId) or not isId(raw.portId) then
		return nil
	end
	return { deviceId = raw.deviceId, portId = raw.portId }
end

local function readItem(raw: any, version: number): Item
	local placement = readPlacement(raw.placement)
	local item: Item = { id = raw.id, itemId = raw.itemId, location = "Carried" }

	-- Version 1 had no location: an item was either placed or waiting to be carried.
	if version == 1 or raw.location == "Placed" then
		if placement then
			item.location = "Placed"
			item.placement = placement
		end
	elseif raw.location == "Installed" and isId(raw.machineId) and isId(raw.slotId) then
		item.location = "Installed"
		item.machineId = raw.machineId
		item.slotId = raw.slotId
	elseif raw.location == "Crate" or raw.location == "Delivery" then
		item.location = raw.location
	elseif raw.location ~= "Carried" then
		-- Never drop an owned item because its location is damaged.
		item.location = "Shelf"
	end
	if raw.poweredOff == true then
		item.poweredOff = true
	end
	return item
end

-- A saved os.time() that can't be further ahead than `most` seconds.
local function readTime(raw: any, most: number): number
	return if isInteger(raw, 0) then math.min(raw, os.time() + most) else 0
end

-- Saves from before launches hold nothing.
local function readHeld(raw: any): { any }
	return if typeof(raw) == "table" and #raw <= Launches.MOST_UPDATES then raw else {}
end

-- Saves from before visits were counted have none.
local function readCount(raw: any): number
	return if isInteger(raw, 0) then raw else 0
end

-- Saves from before kiosks have none. Each player counts once.
local function readLikes(raw: any): { number }
	local likes: { number } = {}
	local seen: { [number]: boolean } = {}
	if typeof(raw) == "table" then
		for _, userId in raw do
			if #likes < Config.MAX_LIKES and isInteger(userId, 1) and not seen[userId] then
				seen[userId] = true
				table.insert(likes, userId)
			end
		end
	end
	return likes
end

local function readGame(progress: any, id: number): SavedGame?
	if typeof(progress) ~= "table" or typeof(progress.title) ~= "string" or #progress.title > 128 or not utf8.len(progress.title)
		or not isInteger(progress.version, 1) or not isInteger(progress.upgradeLevel, 1)
	then
		return nil
	end

	local gameType = GameTypes.Get(progress.gameType)
	-- Held updates are checked together with the live ones they build on.
	local rawHeld = readHeld(progress.held)
	local rawPicks, rawLayout = progress.picks, progress.layout
	if #rawHeld > 0 and typeof(rawPicks) == "table" then
		rawPicks, rawLayout = Launches.Combine(
			rawPicks,
			if typeof(rawLayout) == "table" then rawLayout else {},
			rawHeld,
			if typeof(progress.heldLayout) == "table" then progress.heldLayout else {}
		)
	end
	local allPicks = GameTypes.ReadPicks(gameType.id, rawPicks, progress.version + #rawHeld)
	local allLayout = Placements.Read(allPicks, rawLayout) -- older saves get the original spots
	local picks, layout, held, heldLayout = Launches.Split(allPicks, allLayout, #rawHeld)
	return {
		id = id,
		title = if progress.title ~= "" then progress.title else gameType.defaultTitle,
		gameType = gameType.id,
		version = progress.version,
		upgradeLevel = progress.upgradeLevel,
		picks = picks,
		layout = layout,
		held = held,
		heldLayout = heldLayout,
		isHolding = progress.isHolding == true or #held > 0,
		eventEndsAt = readTime(progress.eventEndsAt, Config.EVENT_SECONDS),
		eventReadyAt = readTime(progress.eventReadyAt, Config.EVENT_SECONDS + Config.EVENT_COOLDOWN_SECONDS),
		toggles = GameToggles.Read(gameType.id, progress.toggles),
		theme = Themes.Get(progress.theme).id, -- saves from before skins have none
		cover = Covers.Read(gameType.id, progress.cover, progress.version),
		visits = readCount(progress.visits),
		move = if Moves.Get(progress.move) then progress.move else nil,
		likes = readLikes(progress.likes),
	}
end

-- Before version 3 there was one game, in gameProgress. Version 0 meant it wasn't published yet.
local function readOnlyGame(progress: any): Portfolio?
	if typeof(progress) == "table" and progress.version == 0 then
		return SaveData.New().portfolio
	end
	local only = readGame(progress, 1)
	return if only then { games = { only }, selectedId = 1, nextId = 2, totalVisits = 0 } else nil
end

-- One damaged game fails the whole read, so the save is never written back without it.
local function readPortfolio(raw: any): Portfolio?
	if typeof(raw) ~= "table" or typeof(raw.games) ~= "table" or not isInteger(raw.nextId, 1) then
		return nil
	end
	local portfolio: Portfolio = { games = {}, selectedId = 0, nextId = raw.nextId, totalVisits = readCount(raw.totalVisits) }
	local seen: { [number]: boolean } = {}
	for _, rawGame in raw.games do
		local id = if typeof(rawGame) == "table" then rawGame.id else nil
		local saved = if isInteger(id, 1) and not seen[id] then readGame(rawGame, id) else nil
		if not saved then
			return nil
		end
		seen[id] = true
		table.insert(portfolio.games, saved)
		portfolio.nextId = math.max(portfolio.nextId, id + 1)
	end
	if #portfolio.games > 0 then
		portfolio.selectedId = if seen[raw.selectedId] then raw.selectedId else portfolio.games[1].id
	end
	return portfolio
end

-- Before version 9 this was rebirthLevel, and the garage didn't exist, so the office and loft were one lower.
local function readBuildingLevel(raw: any): number?
	local level = if raw.version < 9 then raw.rebirthLevel else raw.buildingLevel
	if not isInteger(level, 0) then
		return nil
	end
	level += if raw.version < 9 and level > 0 then 1 else 0
	return if level <= Buildings.HIGHEST then level else nil
end

local function readGoals(raw: any, buildingLevel: number): { [string]: number }
	local goals: { [string]: number } = {}
	if typeof(raw) == "table" then
		for _, goal in Buildings.Get(buildingLevel).goals do
			if isInteger(raw[goal.id], 0) then
				goals[goal.id] = math.min(raw[goal.id], goal.need)
			end
		end
	end
	return goals
end

function SaveData.Read(raw: any): Profile?
	if typeof(raw) ~= "table" or not isInteger(raw.version, OLDEST_READABLE_VERSION)
		or raw.version > VERSION or not isInteger(raw.cash, 0)
	then
		return nil
	end
	local buildingLevel = readBuildingLevel(raw)
	if not buildingLevel then
		return nil
	end
	if typeof(raw.items) ~= "table" or typeof(raw.layout) ~= "table"
		or (raw.cables ~= nil and typeof(raw.cables) ~= "table")
	then
		return nil
	end
	local portfolio = if raw.version < 3 then readOnlyGame(raw.gameProgress) else readPortfolio(raw.portfolio)
	if not portfolio then
		return nil
	end
	local profile = SaveData.New()
	profile.cash = raw.cash
	profile.buildingLevel = buildingLevel
	profile.goals = readGoals(raw.goals, buildingLevel)
	profile.portfolio = portfolio
	profile.team = Team.Read(raw.team)

	local seenItems: { [string]: boolean } = {}
	for _, item in raw.items do
		if typeof(item) == "table" and isId(item.id) and string.match(item.id, "^owned_[%w%-]+$")
			and isId(item.itemId) and not seenItems[item.id]
		then
			seenItems[item.id] = true
			table.insert(profile.items, readItem(item, raw.version))
		end
	end
	for deviceId, placement in raw.layout do
		local validPlacement = readPlacement(placement)
		if isId(deviceId) and validPlacement then
			profile.layout[deviceId] = validPlacement
		end
	end
	if raw.cables then
		local cables: { Cable } = {}
		for _, cable in raw.cables do
			if typeof(cable) == "table" then
				local a = readPort(cable.a)
				local b = readPort(cable.b)
				if a and b then
					table.insert(cables, { a = a, b = b })
				end
			end
		end
		profile.cables = cables
	end
	return profile
end

return SaveData
