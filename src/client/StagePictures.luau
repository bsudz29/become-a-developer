--!strict

-- Small 3D pictures of each update, shown wherever players choose one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local ObbyVersions = require(ReplicatedStorage.Shared.ObbyVersions)

-- Where to stand to photograph each update, in the course's own space.
local SHOTS: { [string]: { Vector3 } } = {
	moving_platform = { Vector3.new(3, 6, 13), Vector3.new(12, 0, 0) },
	laser_bar = { Vector3.new(16, 5, 11), Vector3.new(22.5, 0.5, 0) },
	checkpoint_flag = { Vector3.new(22, 5, 10), Vector3.new(27, 2, -1) },
	speed_pad = { Vector3.new(23, 5, 9), Vector3.new(28, 0, 0) },
	elevated_stairs = { Vector3.new(43, 9, 19), Vector3.new(56, 4.5, 0) },
	spinner_hazard = { Vector3.new(61, 13, 12), Vector3.new(69, 8, 0) },
	finish_arch = { Vector3.new(59, 13, 13), Vector3.new(72, 10.5, 0) },
	crown_island = { Vector3.new(74, 15, 14), Vector3.new(84, 11, 0) },
}
local DEFAULT_SHOT = { Vector3.new(4, 12, 34), Vector3.new(24, 0, 0) }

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

function StagePictures.Show(viewport: ViewportFrame, feature: ObbyVersions.ObbyFeature)
	local old = viewport:FindFirstChildOfClass("WorldModel")
	if old then
		old:Destroy()
	end
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local picks: ObbyVersions.Picks = { feature.id }
	if feature.requires then
		table.insert(picks, feature.requires)
	end
	ObbyCourse.Build(world, picks)
	local shot = SHOTS[feature.id] or DEFAULT_SHOT
	local camera = viewport.CurrentCamera
	if camera then
		camera.CFrame = CFrame.lookAt(shot[1], shot[2])
	end
end

return StagePictures
