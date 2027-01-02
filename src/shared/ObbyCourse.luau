--!strict

-- The obby's layout, shared by the PC preview and the course players run themselves.
-- The course runs along +X from the spawn pad, and the top of the first platforms is Y = 0.

local GameTypes = require(script.Parent.GameTypes)
local Placements = require(script.Parent.Placements)
local Themes = require(script.Parent.Themes)
local decorate = require(script.Parent.ThemeDetails)
local makePart = require(script.Parent.MakePart)

export type Course = {
	moving: Part?,
	laser: Part?,
	checkpointFlag: Part?,
	speedPad: Part?,
	spinner: Part?,
	crown: Part?,
	skipSigns: { [number]: Part }, -- by the stage each one skips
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
	LASER_HEIGHT = 0.85,
	CHECKPOINT_X = 27,
	SPINNER_HEIGHT = 0.9,
	UPPER_X0 = 64,
	UPPER_X1 = 74,
	UPPER_Y = 7.5,
	CROWN_X0 = 79,
	CROWN_X1 = 89,
	CROWN_Y = 9.5,
	CROWN_X = 84,
	-- Where a skip lands in each stage: on the platform, clear of its hazard wherever that was placed.
	STAGE_SPOTS = {
		Vector3.new(2.5, 0, 0),
		Vector3.new(17, 0, 2.6),
		Vector3.new(36.8, 0, 2.6),
		Vector3.new(48, 2.5, 0),
		Vector3.new(64.9, 7.5, 2.6),
	},
}
-- At the back edge of each stage that can be skipped.
local SKIP_SIGN_SPOTS = { Vector3.new(3.5, 0, -2.9), Vector3.new(17.2, 0, -2.9), Vector3.new(37.2, 0, -2.9), Vector3.new(48, 2.5, -2.5) }

local PLATFORM_HEIGHT = 1.4
local WHITE = Color3.fromRGB(230, 232, 236)

-- Builds every stage the player has chosen. Platforms are solid only when `origin` is given, for a course players run.
function ObbyCourse.Build(parent: Instance, picks: GameTypes.Picks, layout: Placements.Layout, theme: Themes.Theme, origin: CFrame?): Course
	local base = origin or CFrame.identity
	local solid = origin ~= nil
	local course: Course = { skipSigns = {} }

	local function has(id: string): boolean
		return GameTypes.HasFeature(picks, id)
	end
	local function part(name: string, size: Vector3, position: Vector3, color: Color3, material: Enum.Material?): Part
		return makePart(parent, name, size, base * CFrame.new(position), color, material)
	end
	-- `index` is the platform's place along the course, which decides its color.
	local function platform(name: string, x0: number, x1: number, topY: number, index: number, depth: number): Part
		local made = part(
			name,
			Vector3.new(x1 - x0, PLATFORM_HEIGHT, depth),
			Vector3.new((x0 + x1) / 2, topY - PLATFORM_HEIGHT / 2, 0),
			Themes.GetPlatformColor(theme, index),
			theme.platformMaterial
		)
		made.CanCollide = solid
		made.Reflectance = theme.shine or 0
		decorate(parent, theme, base * CFrame.new((x0 + x1) / 2, topY, 0), x1 - x0, depth)
		return made
	end

	platform("SpawnPlat", ObbyCourse.SPAWN_X0, ObbyCourse.SPAWN_X1, 0, 1, 7)
	part("SpawnTrim", Vector3.new(8, 0.25, 7.1), Vector3.new(4, 0.02, 0), theme.trim)
	platform("MidPlat", ObbyCourse.MID_X0, ObbyCourse.MID_X1, 0, 2, 7)
	platform("FinishPlat", ObbyCourse.FINISH_X0, ObbyCourse.FINISH_X1, 0, 3, 7)

	if has("moving_platform") then
		-- Left plain, because its edging would stay behind when it moves.
		local moving = part(
			"MovingPlat",
			Vector3.new(ObbyCourse.MOVING_WIDTH, PLATFORM_HEIGHT, 6),
			Vector3.new(ObbyCourse.MOVING_X, -PLATFORM_HEIGHT / 2, 0),
			theme.moving,
			theme.platformMaterial
		)
		moving.CanCollide = solid
		course.moving = moving
	end
	if has("laser_bar") then
		course.laser = part(
			"LaserBar",
			Vector3.new(0.45, 0.45, 7.2),
			Placements.Get(layout, "laser_bar").position + Vector3.new(0, ObbyCourse.LASER_HEIGHT, 0),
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
			Placements.Get(layout, "speed_pad").position + Vector3.new(0, 0.09, 0),
			Color3.fromRGB(64, 184, 218),
			Enum.Material.Neon
		)
	end

	if has("skip_stage") then
		for stage = 1, ObbyCourse.GetStageCount(picks) - 1 do
			local foot = SKIP_SIGN_SPOTS[stage]
			part("SkipPost", Vector3.new(0.3, 1.6, 0.3), foot + Vector3.new(0, 0.8, 0), WHITE)
			course.skipSigns[stage] = part("SkipBoard", Vector3.new(2.4, 1.5, 0.25), foot + Vector3.new(0, 2.3, 0), Color3.fromRGB(46, 150, 74))
			-- Two arrows pointing along the course.
			for _, x in { -0.45, 0.35 } do
				for _, side in { -1, 1 } do
					local arm = part("SkipArrow", Vector3.new(0.7, 0.2, 0.1), foot, WHITE)
					arm.CFrame = base * CFrame.new(foot + Vector3.new(x, 2.3 + side * 0.22, 0.16)) * CFrame.Angles(0, 0, -side * math.pi / 4)
				end
			end
		end
	end

	-- The upper stages all sit on the Sky Stairs deck.
	if not has("elevated_stairs") then
		return course
	end
	local upperY = ObbyCourse.UPPER_Y
	platform("Step1", 46, 50, 2.5, 4, 6)
	platform("Step2", 52, 56, 5, 5, 6)
	platform("Step3", 58, 62, 7.5, 6, 6)
	platform("UpperDeck", ObbyCourse.UPPER_X0, ObbyCourse.UPPER_X1, upperY, 7, 7)

	if has("spinner_hazard") then
		course.spinner = part(
			"SpinnerBar",
			Vector3.new(6, 0.5, 0.5),
			Placements.Get(layout, "spinner_hazard").position + Vector3.new(0, ObbyCourse.SPINNER_HEIGHT, 0),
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
		platform("CrownIsland", ObbyCourse.CROWN_X0, ObbyCourse.CROWN_X1, crownY, 8, 7)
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

function ObbyCourse.GetStageCount(picks: GameTypes.Picks): number
	return if GameTypes.HasFeature(picks, "elevated_stairs") then 5 else 3
end

-- Returns how far along the course the finish starts, and how high it is.
function ObbyCourse.GetFinish(picks: GameTypes.Picks, layout: Placements.Layout): (number, number)
	if GameTypes.HasFeature(picks, "crown_island") then
		return ObbyCourse.CROWN_X - 1.5, ObbyCourse.CROWN_Y
	elseif GameTypes.HasFeature(picks, "elevated_stairs") then
		return ObbyCourse.UPPER_X1 - 2, ObbyCourse.UPPER_Y
	elseif GameTypes.HasFeature(picks, "laser_bar") and Placements.Get(layout, "laser_bar").id == "finish" then
		return ObbyCourse.FINISH_X1 - 2, 0 -- past the laser
	end
	return ObbyCourse.FINISH_X0 + 3, 0
end

return ObbyCourse
