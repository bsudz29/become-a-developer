--!strict

-- A game's cover: a shot of it from one angle, with a badge. It keeps everything needed to draw the same picture
-- again, so the cover stays as it was taken while the game keeps changing.

local GameToggles = require(script.Parent.GameToggles)
local GameTypes = require(script.Parent.GameTypes)
local Placements = require(script.Parent.Placements)
local Themes = require(script.Parent.Themes)

-- The camera looks at (x, y, z) in the game's own space, from `distance` away.
export type Framing = { x: number, y: number, z: number, yaw: number, pitch: number, distance: number }
export type Cover = {
	version: number,
	picks: GameTypes.Picks,
	layout: Placements.Layout,
	toggles: GameToggles.Toggles,
	theme: string,
	gpuTier: number, -- how good the game looked
	framing: Framing,
	badge: string?, -- nil for none
}
export type Badge = { id: string, text: string, color: Color3, gameType: string? } -- no game type means any

local BADGES: { Badge } = { -- IDs are saved, so never rename one
	{ id = "new", text = "NEW!", color = Color3.fromRGB(206, 50, 44) },
	{ id = "update", text = "UPDATE", color = Color3.fromRGB(28, 98, 190) },
	{ id = "race", text = "RACE!", color = Color3.fromRGB(190, 84, 10), gameType = "obby" },
	{ id = "coins", text = "2x COINS", color = Color3.fromRGB(160, 104, 0), gameType = "simulator" },
	{ id = "rush", text = "RUSH!", color = Color3.fromRGB(176, 66, 30), gameType = "tycoon" },
	{ id = "scary", text = "SCARY!", color = Color3.fromRGB(28, 92, 62), gameType = "horror" },
	{ id = "mega", text = "MEGA", color = Color3.fromRGB(122, 52, 176) },
}
local DEFAULTS: { [string]: Framing } = {
	obby = { x = 24, y = 0, z = 0, yaw = -0.53, pitch = 0.3, distance = 41 },
	simulator = { x = 17, y = 0, z = -1, yaw = -0.36, pitch = 0.48, distance = 33 },
	tycoon = { x = 25, y = 1, z = -2, yaw = -0.3, pitch = 0.46, distance = 38 },
	horror = { x = 24, y = 0, z = -2, yaw = -0.3, pitch = 0.72, distance = 38 },
}
-- Lowest and highest for each number. Yaw turns all the way around instead.
local LIMITS: { [string]: { number } } = {
	x = { -10, 180 },
	y = { -6, 20 },
	z = { -130, 130 },
	pitch = { -0.25, 1.45 },
	distance = { 6, 80 },
}
local VIEW_ANGLE = 50
local VIEW_HEIGHT = 2 * math.tan(math.rad(VIEW_ANGLE / 2)) -- studs seen from top to bottom, per stud of distance

local Covers = {
	VIEW_ANGLE = VIEW_ANGLE,
}

function Covers.GetBadges(gameType: string): { Badge }
	local badges: { Badge } = {}
	for _, badge in BADGES do
		if not badge.gameType or badge.gameType == gameType then
			table.insert(badges, badge)
		end
	end
	return badges
end

function Covers.GetBadge(gameType: string, id: any): Badge?
	for _, badge in Covers.GetBadges(gameType) do
		if badge.id == id then
			return badge
		end
	end
	return nil
end

function Covers.GetDefaultFraming(gameType: string): Framing
	return table.clone(DEFAULTS[gameType])
end

-- Keeps a framing near the game. Returns nil if it isn't one. Used for what players send and for saves.
function Covers.ReadFraming(raw: any): Framing?
	if typeof(raw) ~= "table" then
		return nil
	end
	local framing: { [string]: number } = {}
	for _, key in { "x", "y", "z", "yaw", "pitch", "distance" } do
		local value = raw[key]
		if typeof(value) ~= "number" or not (math.abs(value) < 1e6) then
			return nil
		end
		local limits = LIMITS[key]
		value = if limits then math.clamp(value, limits[1], limits[2]) else (value + math.pi) % (2 * math.pi) - math.pi
		framing[key] = math.round(value * 1000) / 1000
	end
	return framing :: any
end

-- A game with no cover shows how it looks now, without a badge.
function Covers.GetPicture(
	of: { cover: Cover?, gameType: string, version: number, picks: GameTypes.Picks, layout: Placements.Layout, toggles: GameToggles.Toggles, theme: string },
	gpuTier: number
): Cover
	return of.cover or {
		version = of.version,
		picks = of.picks,
		layout = of.layout,
		toggles = of.toggles,
		theme = of.theme,
		gpuTier = gpuTier,
		framing = Covers.GetDefaultFraming(of.gameType),
	}
end

function Covers.GetCamera(framing: Framing): CFrame
	return CFrame.new(framing.x, framing.y, framing.z)
		* CFrame.Angles(0, framing.yaw, 0)
		* CFrame.Angles(-framing.pitch, 0, 0)
		* CFrame.new(0, 0, framing.distance)
end

-- Drags are measured in picture heights, so they feel the same at any size.
function Covers.Orbit(framing: Framing, across: number, down: number): Framing
	local turned = table.clone(framing)
	turned.yaw -= across * 3
	turned.pitch += down * 2
	return Covers.ReadFraming(turned) or framing
end

function Covers.Pan(framing: Framing, across: number, down: number): Framing
	local camera = Covers.GetCamera(framing)
	local reach = framing.distance * VIEW_HEIGHT
	local shift = camera.UpVector * down * reach - camera.RightVector * across * reach
	local moved = table.clone(framing)
	moved.x += shift.X
	moved.y += shift.Y
	moved.z += shift.Z
	return Covers.ReadFraming(moved) or framing
end

-- Below 1 moves closer.
function Covers.Zoom(framing: Framing, factor: number): Framing
	local zoomed = table.clone(framing)
	zoomed.distance *= factor
	return Covers.ReadFraming(zoomed) or framing
end

-- Changes whenever the game in the picture would be built differently.
function Covers.GetWorldKey(gameType: string, cover: Cover): string
	local everything = GameToggles.AddTo(cover.picks, cover.toggles)
	return `{gameType}/{cover.theme}/{cover.gpuTier}/{Placements.GetKey(everything, cover.layout)}`
end

-- Returns nil for a game with no cover, or one that can't be drawn.
function Covers.Read(gameType: string, raw: any, liveVersion: number): Cover?
	if typeof(raw) ~= "table" then
		return nil
	end
	local framing = Covers.ReadFraming(raw.framing)
	local version, gpuTier = raw.version, raw.gpuTier
	if not framing or typeof(version) ~= "number" or version % 1 ~= 0 or version < 1 or version > liveVersion then
		return nil
	end
	local picks = GameTypes.ReadPicks(gameType, raw.picks, version)
	local badge = Covers.GetBadge(gameType, raw.badge)
	return {
		version = version,
		picks = picks,
		layout = Placements.Read(picks, raw.layout),
		toggles = GameToggles.Read(gameType, raw.toggles),
		theme = Themes.Get(raw.theme).id,
		gpuTier = if gpuTier == 1 or gpuTier == 2 or gpuTier == 3 then gpuTier else 0,
		framing = framing,
		badge = if badge then badge.id else nil,
	}
end

return Covers
