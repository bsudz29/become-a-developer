--!strict

-- Small 3D pictures of each update, shown wherever players choose one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameToggles = require(ReplicatedStorage.Shared.GameToggles)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local HorrorWorld = require(ReplicatedStorage.Shared.HorrorWorld)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local Placements = require(ReplicatedStorage.Shared.Placements)
local SimulatorWorld = require(ReplicatedStorage.Shared.SimulatorWorld)
local Themes = require(ReplicatedStorage.Shared.Themes)
local TycoonWorld = require(ReplicatedStorage.Shared.TycoonWorld)
local TycoonBelt = require(script.Parent.TycoonBelt)

-- Where to stand to photograph each update, in the game's own space.
local SHOTS: { [string]: { Vector3 } } = {
	moving_platform = { Vector3.new(3, 6, 13), Vector3.new(12, 0, 0) },
	laser_bar = { Vector3.new(16, 5, 11), Vector3.new(22.5, 0.5, 0) },
	checkpoint_flag = { Vector3.new(22, 5, 10), Vector3.new(27, 2, -1) },
	speed_pad = { Vector3.new(23, 5, 9), Vector3.new(28, 0, 0) },
	elevated_stairs = { Vector3.new(43, 9, 19), Vector3.new(56, 4.5, 0) },
	spinner_hazard = { Vector3.new(61, 13, 12), Vector3.new(69, 8, 0) },
	finish_arch = { Vector3.new(59, 13, 13), Vector3.new(72, 10.5, 0) },
	crown_island = { Vector3.new(74, 15, 14), Vector3.new(84, 11, 0) },
	big_backpack = { Vector3.new(8, 6, 1.5), Vector3.new(12, 2.6, 10.5) },
	golden_sell_pad = { Vector3.new(12, 9, 7), Vector3.new(6, 1.5, -7) },
	pet_pup = { Vector3.new(13.5, 4, 6.5), Vector3.new(9, 1.4, 2) },
	beach_zone = { Vector3.new(62, 13, 24), Vector3.new(75, 1, 0) },
	lucky_gems = { Vector3.new(16, 6, 1), Vector3.new(21, 1, -9) },
	speed_shoes = { Vector3.new(14, 5, 3.5), Vector3.new(17.5, 1.6, 11) },
	pet_dragon = { Vector3.new(14, 5.5, 12), Vector3.new(9, 3.1, 7) },
	lava_zone = { Vector3.new(118, 13, 24), Vector3.new(131, 1, 0) },
	skip_stage = { Vector3.new(7.5, 4.2, 5), Vector3.new(3.8, 1.6, -2.9) },
	coin_zone = { Vector3.new(7, 7, 4), Vector3.new(14, 2.4, -6) },
	starter_pet = { Vector3.new(13.5, 4, 6.5), Vector3.new(9, 1.4, 2) },
	second_dropper = { Vector3.new(24, 8, 4), Vector3.new(29, 3, -11) },
	brick_upgrader = { Vector3.new(21, 7, 2), Vector3.new(14.5, 2.4, -8) },
	fast_belt = { Vector3.new(20, 8, 1), Vector3.new(28, 1, -8) },
	factory_walls = { Vector3.new(14, 15, 25), Vector3.new(24, 2, -4) },
	gem_dropper = { Vector3.new(17, 8, 3), Vector3.new(22, 3.6, -11) },
	auto_collector = { Vector3.new(19, 9, -1), Vector3.new(8.5, 3, -12) },
	laser_door = { Vector3.new(19, 6, 17), Vector3.new(24, 3.4, 4) },
	second_floor = { Vector3.new(36, 17, 22), Vector3.new(48, 5, -4) },
	golden_statue = { Vector3.new(31, 6, 24), Vector3.new(36, 4, 12.5) },
	starter_cash = { Vector3.new(12, 4.5, 14), Vector3.new(8.5, 1.3, 6.5) },
	double_cash = { Vector3.new(16, 6, 21), Vector3.new(21, 0.4, 12.5) },
	the_lurker = { Vector3.new(21, 9, 9), Vector3.new(27, 4, 0) },
	flickering_lights = { Vector3.new(8, 9, 13), Vector3.new(22, 2, 0) },
	thunderstorm = { Vector3.new(8, 11, 26), Vector3.new(22, 5, -6) },
	haunted_portrait = { Vector3.new(18, 4.5, 5), Vector3.new(22, 1.6, -2.6) },
	hiding_closets = { Vector3.new(14, 9, 2), Vector3.new(19.9, 1.6, 13) },
	east_wing = { Vector3.new(49, 17, 20), Vector3.new(57, 0, 0) },
	creepy_doll = { Vector3.new(43, 5, -4), Vector3.new(44.8, 1.7, -11.6) },
	fuse_box = { Vector3.new(57, 7, 4), Vector3.new(63, 1.8, 10) },
	secret_room = { Vector3.new(60, 11, 0), Vector3.new(68, 0.5, -9.5) },
	glowing_keys = { Vector3.new(8, 15, 16), Vector3.new(20, 2, -2) },
	nightmare_mode = { Vector3.new(14, 10, 10), Vector3.new(23, 2, -10) },
	coin_golem = { Vector3.new(130, 7, 4), Vector3.new(143, 4.8, -5) },
}
local GAME_SHOTS: { [string]: { Vector3 } } = {
	obby = { Vector3.new(4, 12, 34), Vector3.new(24, 0, 0) },
	simulator = { Vector3.new(7, 15, 26), Vector3.new(17, 0, -1) },
	tycoon = { Vector3.new(14, 15, 25), Vector3.new(24, 1, -3) },
	horror = { Vector3.new(15, 25, 25), Vector3.new(26, 0, -1) },
}
-- Close up, so a skin's colors and edging show in a small picture.
local SKIN_SHOTS: { [string]: { Vector3 } } = {
	obby = { Vector3.new(14, 10, 16), Vector3.new(22, -0.5, 0) },
	simulator = { Vector3.new(5, 12, 24), Vector3.new(17, 0, 1) },
	tycoon = { Vector3.new(14, 13, 23), Vector3.new(24, 0, -1) },
	horror = { Vector3.new(11, 15, 18), Vector3.new(20, 0, -2) },
}
local BUILDERS: { [string]: (Instance, GameTypes.Picks, Placements.Layout, Themes.Theme) -> any } = {
	obby = ObbyCourse.Build,
	simulator = SimulatorWorld.Build,
	tycoon = function(world, picks, layout, theme)
		TycoonBelt.Fill(world, TycoonWorld.Build(world, picks, layout, theme))
	end,
	horror = HorrorWorld.Build,
}

local NIGHT_BACKDROP = Color3.fromRGB(22, 24, 44)
local NIGHT_AMBIENT = Color3.fromRGB(92, 92, 132)
local NIGHT_LIGHT = Color3.fromRGB(150, 156, 206)

local StagePictures = {}

function StagePictures.MakeViewport(parent: Instance): ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.BorderSizePixel = 0
	viewport.LightDirection = Vector3.new(-0.5, -1, -0.6)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 50
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	StagePictures.SetTheme(viewport, Themes.Get(Themes.DEFAULT))
	viewport.Parent = parent
	return viewport
end

-- The sky and light behind a picture. Horror is at night in every skin.
function StagePictures.SetTheme(viewport: ViewportFrame, theme: Themes.Theme, gameType: string?)
	local night = if gameType == "horror" then 1 else 0
	viewport.BackgroundColor3 = theme.backdrop:Lerp(NIGHT_BACKDROP, 0.8 * night)
	viewport.Ambient = theme.pictureAmbient:Lerp(NIGHT_AMBIENT, 0.6 * night)
	viewport.LightColor = theme.pictureLight:Lerp(NIGHT_LIGHT, 0.6 * night)
end

local function show(viewport: ViewportFrame, gameType: string, picks: GameTypes.Picks, shot: { Vector3 }, themeId: string)
	local old = viewport:FindFirstChildOfClass("WorldModel")
	if old then
		old:Destroy()
	end
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local theme = Themes.Get(themeId)
	StagePictures.SetTheme(viewport, theme, gameType)
	BUILDERS[gameType](world, picks, {}, theme)
	local camera = viewport.CurrentCamera
	if camera then
		camera.CFrame = CFrame.lookAt(shot[1], shot[2])
	end
end

function StagePictures.Show(viewport: ViewportFrame, feature: GameTypes.Feature, themeId: string)
	local picks: GameTypes.Picks = {}
	local needed: GameTypes.Feature? = feature
	while needed do
		table.insert(picks, needed.id)
		needed = if needed.requires then GameTypes.GetFeature(needed.requires) else nil
	end
	local gameType = GameTypes.GetTypeOfFeature(feature.id)
	show(viewport, gameType, picks, SHOTS[feature.id] or GAME_SHOTS[gameType], themeId)
end

function StagePictures.ShowToggle(viewport: ViewportFrame, toggle: GameToggles.Toggle, themeId: string)
	show(viewport, toggle.gameType, { toggle.id }, SHOTS[toggle.id], themeId)
end

-- A picture of a whole game before any updates.
function StagePictures.ShowGame(viewport: ViewportFrame, gameType: string, themeId: string)
	show(viewport, gameType, {}, GAME_SHOTS[gameType], themeId)
end

-- A picture for choosing between skins.
function StagePictures.ShowSkin(viewport: ViewportFrame, gameType: string, themeId: string)
	show(viewport, gameType, {}, SKIN_SHOTS[gameType], themeId)
end

return StagePictures
