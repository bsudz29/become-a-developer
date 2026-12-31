--!strict

-- Small 3D pictures of each update, shown wherever players choose one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local SimulatorWorld = require(ReplicatedStorage.Shared.SimulatorWorld)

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
	coin_golem = { Vector3.new(130, 7, 4), Vector3.new(143, 4.8, -5) },
}
local GAME_SHOTS: { [string]: { Vector3 } } = {
	obby = { Vector3.new(4, 12, 34), Vector3.new(24, 0, 0) },
	simulator = { Vector3.new(7, 15, 26), Vector3.new(17, 0, -1) },
}
local BUILDERS: { [string]: (Instance, GameTypes.Picks) -> any } = {
	obby = ObbyCourse.Build,
	simulator = SimulatorWorld.Build,
}

local StagePictures = {}

function StagePictures.MakeViewport(parent: Instance): ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundColor3 = Color3.fromRGB(150, 196, 226)
	viewport.BorderSizePixel = 0
	viewport.Ambient = Color3.fromRGB(180, 192, 206)
	viewport.LightColor = Color3.fromRGB(250, 244, 232)
	viewport.LightDirection = Vector3.new(-0.5, -1, -0.6)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 50
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.Parent = parent
	return viewport
end

local function show(viewport: ViewportFrame, gameType: string, picks: GameTypes.Picks, shot: { Vector3 })
	local old = viewport:FindFirstChildOfClass("WorldModel")
	if old then
		old:Destroy()
	end
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	BUILDERS[gameType](world, picks)
	local camera = viewport.CurrentCamera
	if camera then
		camera.CFrame = CFrame.lookAt(shot[1], shot[2])
	end
end

function StagePictures.Show(viewport: ViewportFrame, feature: GameTypes.Feature)
	local picks: GameTypes.Picks = {}
	local needed: GameTypes.Feature? = feature
	while needed do
		table.insert(picks, needed.id)
		needed = if needed.requires then GameTypes.GetFeature(needed.requires) else nil
	end
	local gameType = GameTypes.GetTypeOfFeature(feature.id)
	show(viewport, gameType, picks, SHOTS[feature.id] or GAME_SHOTS[gameType])
end

-- A picture of a whole game before any updates.
function StagePictures.ShowGame(viewport: ViewportFrame, gameType: string)
	show(viewport, gameType, {}, GAME_SHOTS[gameType])
end

return StagePictures
