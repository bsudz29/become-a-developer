--!strict

-- The obby's layout, shared by the PC preview and the course players run themselves.
-- The course runs along +X from the spawn pad, and the top of the first platforms is Y = 0.

local ObbyVersions = require(script.Parent.ObbyVersions)

export type Course = {
	moving: Part?,
	laser: Part?,
	checkpointFlag: Part?,
	speedPad: Part?,
	spinner: Part?,
	crown: Part?,
}

local ObbyCourse = {
	SPAWN_X0 = 0,
	SPAWN_X1 = 8,
	MID_X0 = 16,
	MID_X1 = 30,
	FINISH_X0 = 36,
	FINISH_X1 = 44,
	MOVING_X = 12,
	MOVING_WIDTH = 5,
	LASER_X = 22.5,
	LASER_Y = 0.85,
	CHECKPOINT_X = 27,
	SPINNER_X = 69,
	UPPER_X0 = 64,
	UPPER_X1 = 74,
	UPPER_Y = 7.5,
	CROWN_X0 = 79,
	CROWN_X1 = 89,
	CROWN_Y = 9.5,
	CROWN_X = 84,
}

local PLATFORM_HEIGHT = 1.4
local WHITE = Color3.fromRGB(230, 232, 236)

function ObbyCourse.MakePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Builds every stage the player has chosen. Platforms are solid only when `origin` is given, for a course players run.
function ObbyCourse.Build(parent: Instance, picks: ObbyVersions.Picks, origin: CFrame?): Course
	local base = origin or CFrame.identity
	local solid = origin ~= nil
	local course: Course = {}

	local function has(id: string): boolean
		return ObbyVersions.HasFeature(picks, id)
	end
	local function part(name: string, size: Vector3, position: Vector3, color: Color3, material: Enum.Material?): Part
		return ObbyCourse.MakePart(parent, name, size, base * CFrame.new(position), color, material)
	end
	local function platform(name: string, x0: number, x1: number, topY: number, color: Color3, depth: number): Part
		local made = part(
			name,
			Vector3.new(x1 - x0, PLATFORM_HEIGHT, depth),
			Vector3.new((x0 + x1) / 2, topY - PLATFORM_HEIGHT / 2, 0),
			color,
			Enum.Material.Plastic
		)
		made.CanCollide = solid
		return made
	end

	platform("SpawnPlat", ObbyCourse.SPAWN_X0, ObbyCourse.SPAWN_X1, 0, Color3.fromRGB(132, 138, 146), 7)
	part("SpawnTrim", Vector3.new(8, 0.25, 7.1), Vector3.new(4, 0.02, 0), Color3.fromRGB(82, 174, 104))
	platform("MidPlat", ObbyCourse.MID_X0, ObbyCourse.MID_X1, 0, Color3.fromRGB(196, 128, 76), 7)
	platform("FinishPlat", ObbyCourse.FINISH_X0, ObbyCourse.FINISH_X1, 0, Color3.fromRGB(82, 162, 104), 7)

	if has("moving_platform") then
		local half = ObbyCourse.MOVING_WIDTH / 2
		course.moving = platform(
			"MovingPlat",
			ObbyCourse.MOVING_X - half,
			ObbyCourse.MOVING_X + half,
			0,
			Color3.fromRGB(224, 182, 62),
			6
		)
	end
	if has("laser_bar") then
		course.laser = part(
			"LaserBar",
			Vector3.new(0.45, 0.45, 7.2),
			Vector3.new(ObbyCourse.LASER_X, ObbyCourse.LASER_Y, 0),
			Color3.fromRGB(224, 58, 58),
			Enum.Material.Neon
		)
	end
	if has("checkpoint_flag") then
		part("CheckpointPole", Vector3.new(0.32, 4.5, 0.32), Vector3.new(27, 2.25, -2.5), Color3.fromRGB(228, 232, 236))
		course.checkpointFlag = part(
			"CheckpointFlag",
			Vector3.new(1.8, 1.1, 0.2),
			Vector3.new(27.9, 3.85, -2.5),
			Color3.fromRGB(72, 128, 198)
		)
	end
	if has("speed_pad") then
		course.speedPad = part(
			"SpeedPad",
			Vector3.new(3.2, 0.18, 4.2),
			Vector3.new(27.8, 0.09, 0),
			Color3.fromRGB(64, 184, 218),
			Enum.Material.Neon
		)
	end

	-- The upper stages all sit on the Sky Stairs deck.
	if not has("elevated_stairs") then
		return course
	end
	local upperY = ObbyCourse.UPPER_Y
	platform("Step1", 46, 50, 2.5, Color3.fromRGB(162, 196, 224), 6)
	platform("Step2", 52, 56, 5, Color3.fromRGB(142, 184, 222), 6)
	platform("Step3", 58, 62, 7.5, Color3.fromRGB(122, 172, 218), 6)
	platform("UpperDeck", ObbyCourse.UPPER_X0, ObbyCourse.UPPER_X1, upperY, Color3.fromRGB(98, 152, 198), 7)

	if has("spinner_hazard") then
		course.spinner = part(
			"SpinnerBar",
			Vector3.new(6, 0.5, 0.5),
			Vector3.new(ObbyCourse.SPINNER_X, upperY + 0.9, 0),
			Color3.fromRGB(232, 128, 48)
		)
	end
	if has("finish_arch") then
		part("ArchLeft", Vector3.new(0.7, 7.5, 0.7), Vector3.new(73, upperY + 3.75, -3.2), WHITE)
		part("ArchRight", Vector3.new(0.7, 7.5, 0.7), Vector3.new(73, upperY + 3.75, 3.2), WHITE)
		part("ArchTop", Vector3.new(0.8, 0.8, 7.2), Vector3.new(73, upperY + 7.4, 0), Color3.fromRGB(224, 182, 62))
	end
	if has("crown_island") then
		local crownY = ObbyCourse.CROWN_Y
		platform("CrownIsland", ObbyCourse.CROWN_X0, ObbyCourse.CROWN_X1, crownY, Color3.fromRGB(218, 176, 62), 7)
		course.crown = part(
			"CrownTrophy",
			Vector3.new(2.2, 1.4, 2.2),
			Vector3.new(ObbyCourse.CROWN_X, crownY + 3.2, 0),
			Color3.fromRGB(245, 204, 68),
			Enum.Material.Metal
		)
	end
	return course
end

return ObbyCourse
