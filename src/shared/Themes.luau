--!strict

-- The skins a player can put on their game. They change only how it looks, never sizes or positions. See Trending for the one that pays extra.
-- Hazards, coins, and pads keep their own colors in every skin, so players can always read them.

export type Detail = {
	kind: "edges" | "blocks" | "studs" | "cracks" | "spikes" | "lanterns", -- see ThemeDetails
	color: Color3,
	second: Color3?, -- blocks only: the color they alternate with
	rows: number?, -- blocks only
	material: Enum.Material?,
}
export type Ground = { color: Color3, material: Enum.Material }
-- The sky while playing. Classic and Toy have none, so the town's own sky stays.
export type Mood = {
	clock: number,
	haze: number,
	density: number,
	air: Color3, -- color of the haze
	glow: Color3, -- color of the haze around the sun
	ambient: Color3,
	brightness: number,
	exposure: number?, -- brightens the sky along with everything else
}
export type Theme = {
	id: string,
	name: string,
	platforms: { Color3 }, -- along the obby, from the start; repeats if the course is longer
	platformMaterial: Enum.Material,
	shine: number?, -- how much platforms and islands reflect
	moving: Color3, -- the sliding platform
	trim: Color3, -- top of the start platform
	zones: { Ground }, -- the simulator's three islands
	dirt: Ground,
	wood: Ground,
	leaves: { Color3 }, -- dark, light
	detail: Detail?,
	-- Pictures and the PC preview
	backdrop: Color3,
	pictureAmbient: Color3,
	pictureLight: Color3,
	mood: Mood?,
}

local rgb = Color3.fromRGB
local M = Enum.Material

local DEFAULT = "classic"
local THEMES: { Theme } = {
	{
		id = "classic",
		name = "Classic",
		platforms = {
			rgb(132, 138, 146), rgb(196, 128, 76), rgb(82, 162, 104), rgb(162, 196, 224),
			rgb(142, 184, 222), rgb(122, 172, 218), rgb(98, 152, 198), rgb(218, 176, 62),
		},
		platformMaterial = M.Plastic,
		moving = rgb(224, 182, 62),
		trim = rgb(82, 174, 104),
		zones = {
			{ color = rgb(98, 176, 78), material = M.Grass },
			{ color = rgb(236, 212, 152), material = M.Sand },
			{ color = rgb(70, 60, 62), material = M.Slate },
		},
		dirt = { color = rgb(120, 86, 58), material = M.Ground },
		wood = { color = rgb(128, 88, 54), material = M.Wood },
		leaves = { rgb(64, 142, 62), rgb(86, 166, 74) },
		backdrop = rgb(150, 196, 226),
		pictureAmbient = rgb(180, 192, 206),
		pictureLight = rgb(250, 244, 232),
	},
	{
		id = "space",
		name = "Space",
		platforms = { rgb(58, 74, 122), rgb(84, 96, 140), rgb(70, 88, 150), rgb(98, 108, 156) },
		platformMaterial = M.DiamondPlate,
		moving = rgb(176, 186, 214),
		trim = rgb(108, 124, 176),
		zones = {
			{ color = rgb(76, 84, 128), material = M.Slate },
			{ color = rgb(142, 146, 172), material = M.Concrete },
			{ color = rgb(78, 52, 112), material = M.Basalt },
		},
		dirt = { color = rgb(44, 48, 78), material = M.Rock },
		wood = { color = rgb(128, 136, 164), material = M.Metal },
		leaves = { rgb(92, 76, 176), rgb(132, 112, 214) },
		detail = { kind = "edges", color = rgb(112, 156, 255), material = M.Neon },
		backdrop = rgb(14, 18, 46),
		pictureAmbient = rgb(136, 144, 190),
		pictureLight = rgb(226, 232, 255),
		mood = { clock = 0, haze = 0, density = 0.12, air = rgb(40, 50, 110), glow = rgb(20, 24, 60), ambient = rgb(132, 140, 190), brightness = 2 },
	},
	{
		id = "candy",
		name = "Candy",
		platforms = { rgb(255, 196, 220), rgb(186, 236, 214), rgb(214, 198, 250), rgb(255, 224, 184) },
		platformMaterial = M.SmoothPlastic,
		moving = rgb(255, 244, 196),
		trim = rgb(255, 250, 246),
		zones = {
			{ color = rgb(250, 182, 210), material = M.SmoothPlastic },
			{ color = rgb(192, 234, 222), material = M.SmoothPlastic },
			{ color = rgb(122, 78, 66), material = M.SmoothPlastic },
		},
		dirt = { color = rgb(148, 96, 76), material = M.SmoothPlastic },
		wood = { color = rgb(255, 246, 240), material = M.SmoothPlastic },
		leaves = { rgb(244, 130, 178), rgb(168, 214, 250) },
		detail = { kind = "blocks", color = rgb(238, 92, 122), second = rgb(255, 250, 248), rows = 1 },
		backdrop = rgb(255, 222, 236),
		pictureAmbient = rgb(206, 190, 204),
		pictureLight = rgb(255, 246, 242),
		mood = { clock = 14, haze = 8, density = 0.34, air = rgb(255, 150, 178), glow = rgb(255, 190, 210), ambient = rgb(120, 106, 116), brightness = 1.5, exposure = 0.8 },
	},
	{
		id = "lava",
		name = "Lava",
		platforms = { rgb(68, 58, 60), rgb(56, 48, 52), rgb(80, 64, 62), rgb(62, 52, 54) },
		platformMaterial = M.Basalt,
		moving = rgb(150, 122, 108),
		trim = rgb(96, 76, 70),
		zones = {
			{ color = rgb(92, 76, 72), material = M.Slate },
			{ color = rgb(156, 110, 84), material = M.Sandstone },
			{ color = rgb(44, 38, 42), material = M.Basalt },
		},
		dirt = { color = rgb(48, 36, 36), material = M.Basalt },
		wood = { color = rgb(70, 52, 46), material = M.Wood },
		leaves = { rgb(104, 50, 38), rgb(146, 68, 40) },
		detail = { kind = "cracks", color = rgb(255, 126, 24), material = M.Neon },
		backdrop = rgb(92, 38, 30),
		pictureAmbient = rgb(188, 150, 138),
		pictureLight = rgb(255, 220, 190),
		mood = { clock = 18, haze = 6, density = 0.4, air = rgb(196, 78, 44), glow = rgb(255, 120, 50), ambient = rgb(168, 118, 100), brightness = 2 },
	},
	{
		id = "haunted",
		name = "Haunted",
		platforms = { rgb(146, 154, 154), rgb(130, 136, 146), rgb(156, 158, 150), rgb(138, 132, 148) },
		platformMaterial = M.Cobblestone,
		moving = rgb(134, 112, 88),
		trim = rgb(84, 98, 86),
		zones = {
			{ color = rgb(84, 98, 78), material = M.LeafyGrass },
			{ color = rgb(132, 126, 120), material = M.Cobblestone },
			{ color = rgb(66, 56, 78), material = M.Slate },
		},
		dirt = { color = rgb(66, 58, 54), material = M.Ground },
		wood = { color = rgb(72, 60, 56), material = M.WoodPlanks },
		leaves = { rgb(70, 62, 82), rgb(92, 80, 104) },
		detail = { kind = "lanterns", color = rgb(84, 236, 128) },
		backdrop = rgb(70, 78, 92),
		pictureAmbient = rgb(148, 160, 168),
		pictureLight = rgb(214, 226, 226),
		mood = { clock = 14, haze = 9, density = 0.36, air = rgb(150, 180, 160), glow = rgb(130, 150, 140), ambient = rgb(120, 132, 130), brightness = 1.6, exposure = 0.2 },
	},
	{
		id = "retro",
		name = "Retro",
		platforms = { rgb(150, 76, 60), rgb(206, 158, 90), rgb(116, 138, 84), rgb(184, 110, 64) },
		platformMaterial = M.SmoothPlastic,
		moving = rgb(244, 226, 178),
		trim = rgb(224, 190, 122),
		zones = {
			{ color = rgb(128, 148, 78), material = M.SmoothPlastic },
			{ color = rgb(212, 170, 108), material = M.SmoothPlastic },
			{ color = rgb(96, 52, 56), material = M.SmoothPlastic },
		},
		dirt = { color = rgb(112, 64, 48), material = M.Brick },
		wood = { color = rgb(122, 74, 48), material = M.SmoothPlastic },
		leaves = { rgb(84, 112, 56), rgb(128, 148, 68) },
		detail = { kind = "blocks", color = rgb(64, 38, 40), second = rgb(246, 214, 150), rows = 2 },
		backdrop = rgb(242, 190, 128),
		pictureAmbient = rgb(196, 176, 158),
		pictureLight = rgb(255, 238, 208),
		mood = { clock = 14, haze = 8, density = 0.34, air = rgb(255, 150, 64), glow = rgb(255, 190, 110), ambient = rgb(112, 96, 80), brightness = 1.3, exposure = 0.9 },
	},
	{
		id = "rainbow",
		name = "Rainbow",
		platforms = {
			rgb(248, 146, 56), rgb(250, 214, 74), rgb(98, 200, 98), rgb(62, 196, 190),
			rgb(74, 142, 236), rgb(104, 98, 224), rgb(168, 92, 220), rgb(244, 104, 170),
		},
		platformMaterial = M.SmoothPlastic,
		moving = rgb(240, 90, 90),
		trim = rgb(255, 255, 255),
		zones = {
			{ color = rgb(240, 112, 124), material = M.SmoothPlastic },
			{ color = rgb(88, 190, 136), material = M.SmoothPlastic },
			{ color = rgb(106, 104, 220), material = M.SmoothPlastic },
		},
		dirt = { color = rgb(255, 255, 255), material = M.SmoothPlastic },
		wood = { color = rgb(250, 250, 252), material = M.SmoothPlastic },
		leaves = { rgb(74, 142, 236), rgb(168, 92, 220) },
		detail = { kind = "edges", color = rgb(255, 255, 255) },
		backdrop = rgb(168, 220, 252),
		pictureAmbient = rgb(190, 196, 206),
		pictureLight = rgb(255, 252, 244),
		mood = { clock = 14, haze = 5, density = 0.34, air = rgb(255, 214, 236), glow = rgb(255, 236, 246), ambient = rgb(104, 108, 118), brightness = 1.8, exposure = 0.6 },
	},
	{
		id = "gold",
		name = "Gold",
		platforms = { rgb(214, 168, 64), rgb(184, 138, 48), rgb(228, 186, 84), rgb(200, 152, 54) },
		platformMaterial = M.SmoothPlastic, -- real Metal turns blue under the sky
		shine = 0.05,
		moving = rgb(74, 62, 50),
		trim = rgb(246, 214, 124),
		-- Dark ground, so gold coins still stand out.
		zones = {
			{ color = rgb(62, 52, 46), material = M.Marble },
			{ color = rgb(112, 84, 56), material = M.Marble },
			{ color = rgb(34, 30, 32), material = M.Marble },
		},
		dirt = { color = rgb(190, 144, 52), material = M.SmoothPlastic },
		wood = { color = rgb(198, 152, 58), material = M.SmoothPlastic },
		leaves = { rgb(206, 158, 54), rgb(232, 192, 92) },
		detail = { kind = "edges", color = rgb(44, 36, 32), material = M.SmoothPlastic },
		backdrop = rgb(250, 226, 170),
		pictureAmbient = rgb(200, 184, 154),
		pictureLight = rgb(255, 242, 208),
		mood = { clock = 14, haze = 8, density = 0.34, air = rgb(255, 172, 72), glow = rgb(255, 210, 120), ambient = rgb(118, 104, 80), brightness = 1.4, exposure = 0.9 },
	},
	{
		id = "evil",
		name = "Evil",
		platforms = { rgb(82, 72, 84), rgb(70, 64, 76), rgb(92, 72, 82), rgb(76, 68, 80) },
		platformMaterial = M.Slate,
		moving = rgb(112, 98, 104),
		trim = rgb(98, 24, 36),
		zones = {
			{ color = rgb(54, 46, 54), material = M.Slate },
			{ color = rgb(106, 40, 50), material = M.Sandstone },
			{ color = rgb(26, 22, 28), material = M.Basalt },
		},
		dirt = { color = rgb(30, 24, 28), material = M.Slate },
		wood = { color = rgb(58, 42, 46), material = M.Wood },
		leaves = { rgb(96, 22, 34), rgb(132, 30, 42) },
		-- Darker than the laser, and not glowing like it.
		detail = { kind = "spikes", color = rgb(150, 26, 42), material = M.Slate },
		backdrop = rgb(66, 22, 32),
		pictureAmbient = rgb(172, 150, 160),
		pictureLight = rgb(255, 214, 214),
		mood = { clock = 18, haze = 8, density = 0.36, air = rgb(140, 26, 42), glow = rgb(104, 16, 30), ambient = rgb(206, 176, 184), brightness = 2.4 },
	},
	{
		id = "chrome",
		name = "Chrome",
		platforms = { rgb(204, 210, 218), rgb(176, 184, 194), rgb(216, 222, 230), rgb(190, 198, 208) },
		platformMaterial = M.SmoothPlastic, -- real Metal turns blue under the sky
		shine = 0.15,
		moving = rgb(72, 78, 88),
		trim = rgb(236, 240, 246),
		zones = {
			{ color = rgb(140, 148, 160), material = M.SmoothPlastic },
			{ color = rgb(198, 206, 216), material = M.SmoothPlastic },
			{ color = rgb(62, 68, 78), material = M.SmoothPlastic },
		},
		dirt = { color = rgb(66, 72, 82), material = M.SmoothPlastic },
		wood = { color = rgb(88, 94, 106), material = M.SmoothPlastic },
		leaves = { rgb(122, 144, 168), rgb(168, 190, 212) },
		detail = { kind = "edges", color = rgb(52, 58, 68), material = M.SmoothPlastic },
		backdrop = rgb(196, 212, 228),
		pictureAmbient = rgb(184, 192, 204),
		pictureLight = rgb(244, 248, 255),
		mood = { clock = 14, haze = 6, density = 0.34, air = rgb(236, 232, 232), glow = rgb(245, 242, 240), ambient = rgb(108, 112, 118), brightness = 1.7, exposure = 0.6 },
	},
	{
		id = "toy",
		name = "Toy",
		platforms = { rgb(36, 108, 200), rgb(248, 204, 52), rgb(52, 160, 76), rgb(212, 50, 46) },
		platformMaterial = M.Plastic,
		moving = rgb(244, 130, 40),
		trim = rgb(248, 248, 244),
		zones = {
			{ color = rgb(44, 120, 208), material = M.Plastic },
			{ color = rgb(62, 166, 82), material = M.Plastic },
			{ color = rgb(206, 54, 50), material = M.Plastic },
		},
		dirt = { color = rgb(248, 248, 244), material = M.Plastic },
		wood = { color = rgb(216, 54, 48), material = M.Plastic },
		leaves = { rgb(46, 148, 70), rgb(86, 184, 92) },
		detail = { kind = "studs", color = rgb(248, 248, 244), material = M.Plastic },
		backdrop = rgb(168, 214, 246),
		pictureAmbient = rgb(190, 194, 200),
		pictureLight = rgb(255, 250, 238),
	},
	{
		id = "neon",
		name = "Neon",
		platforms = { rgb(38, 36, 54), rgb(30, 30, 46), rgb(44, 36, 60), rgb(34, 34, 52) },
		platformMaterial = M.SmoothPlastic,
		moving = rgb(214, 208, 236),
		trim = rgb(66, 56, 96),
		zones = {
			{ color = rgb(44, 40, 66), material = M.SmoothPlastic },
			{ color = rgb(30, 58, 78), material = M.SmoothPlastic },
			{ color = rgb(74, 28, 72), material = M.SmoothPlastic },
		},
		dirt = { color = rgb(24, 22, 36), material = M.SmoothPlastic },
		wood = { color = rgb(70, 62, 102), material = M.SmoothPlastic },
		leaves = { rgb(150, 60, 230), rgb(246, 72, 190) },
		detail = { kind = "edges", color = rgb(255, 64, 200), second = rgb(44, 226, 255), material = M.Neon },
		backdrop = rgb(28, 16, 50),
		pictureAmbient = rgb(150, 142, 190),
		pictureLight = rgb(236, 224, 255),
		mood = { clock = 0, haze = 3, density = 0.3, air = rgb(84, 32, 130), glow = rgb(60, 20, 100), ambient = rgb(142, 130, 184), brightness = 1.8 },
	},
}

local byId: { [string]: Theme } = {}
for _, theme in THEMES do
	byId[theme.id] = theme
end

local Themes = { DEFAULT = DEFAULT, List = THEMES }

-- Unknown or missing skins are Classic, which is how every game looked before there was a choice.
function Themes.Get(id: any): Theme
	return byId[id] or byId[DEFAULT]
end

function Themes.Exists(id: any): boolean
	return byId[id] ~= nil
end

-- The color of the obby's nth platform.
function Themes.GetPlatformColor(theme: Theme, index: number): Color3
	return theme.platforms[(index - 1) % #theme.platforms + 1]
end

return Themes
