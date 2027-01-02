--!strict

-- The obby running in the PC's game view: a runner clears every stage the player has added.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local Themes = require(ReplicatedStorage.Shared.Themes)
local RunnerRig = require(script.Parent.RunnerRig)

type Segment = {
	kind: "run" | "jump" | "ride" | "celebrate",
	duration: number,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	jumpH: number,
	stageNum: number,
}

local SPAWN_X1 = ObbyCourse.SPAWN_X1
local MID_X0, MID_X1 = ObbyCourse.MID_X0, ObbyCourse.MID_X1
local FINISH_X0, FINISH_X1 = ObbyCourse.FINISH_X0, ObbyCourse.FINISH_X1
local UPPER_X0, UPPER_X1, UPPER_Y = ObbyCourse.UPPER_X0, ObbyCourse.UPPER_X1, ObbyCourse.UPPER_Y
local CROWN_X0, CROWN_Y = ObbyCourse.CROWN_X0, ObbyCourse.CROWN_Y

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function getSegments(picks: GameTypes.Picks): { Segment }
	local hasMoving = GameTypes.HasFeature(picks, "moving_platform")
	local hasLaser = GameTypes.HasFeature(picks, "laser_bar")
	local hasStairs = GameTypes.HasFeature(picks, "elevated_stairs")
	local hasSpinner = GameTypes.HasFeature(picks, "spinner_hazard")
	local hasCrown = GameTypes.HasFeature(picks, "crown_island")

	-- Build exact synchronized movement timeline from the platform edges
	local segs: { Segment } = {
		{ kind = "run", duration = 1.0, x0 = 1.5, y0 = 0, x1 = SPAWN_X1 - 0.8, y1 = 0, jumpH = 0, stageNum = 1 },
	}

	if hasMoving then
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = SPAWN_X1 - 0.8, y0 = 0, x1 = 10.6, y1 = 0, jumpH = 3.2, stageNum = 1 })
		table.insert(segs, { kind = "ride", duration = 0.85, x0 = 10.6, y0 = 0, x1 = 13.4, y1 = 0, jumpH = 0, stageNum = 2 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = 13.4, y0 = 0, x1 = MID_X0 + 1.0, y1 = 0, jumpH = 3.2, stageNum = 2 })
	else
		table.insert(segs, { kind = "jump", duration = 0.9, x0 = SPAWN_X1 - 0.8, y0 = 0, x1 = MID_X0 + 1.0, y1 = 0, jumpH = 4.6, stageNum = 2 })
	end

	-- Mid platform (hop cleanly over laser bar if unlocked)
	if hasLaser then
		table.insert(segs, { kind = "run", duration = 0.6, x0 = MID_X0 + 1.0, y0 = 0, x1 = 20.0, y1 = 0, jumpH = 0, stageNum = 2 })
		table.insert(segs, { kind = "jump", duration = 0.65, x0 = 20.0, y0 = 0, x1 = 25.0, y1 = 0, jumpH = 3.6, stageNum = 2 })
		table.insert(segs, { kind = "run", duration = 0.55, x0 = 25.0, y0 = 0, x1 = MID_X1 - 0.8, y1 = 0, jumpH = 0, stageNum = 2 })
	else
		table.insert(segs, { kind = "run", duration = 1.4, x0 = MID_X0 + 1.0, y0 = 0, x1 = MID_X1 - 0.8, y1 = 0, jumpH = 0, stageNum = 2 })
	end

	-- Jump Gap 2 -> Finish
	table.insert(segs, { kind = "jump", duration = 0.72, x0 = MID_X1 - 0.8, y0 = 0, x1 = FINISH_X0 + 1.2, y1 = 0, jumpH = 4.0, stageNum = 3 })

	-- Sky Wing Expansion (v1.6+)
	if hasStairs then
		table.insert(segs, { kind = "run", duration = 0.5, x0 = FINISH_X0 + 1.2, y0 = 0, x1 = FINISH_X1 - 0.8, y1 = 0, jumpH = 0, stageNum = 3 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = FINISH_X1 - 0.8, y0 = 0, x1 = 48, y1 = 2.5, jumpH = 3.2, stageNum = 4 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = 48, y0 = 2.5, x1 = 54, y1 = 5.0, jumpH = 3.2, stageNum = 4 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = 54, y0 = 5.0, x1 = 60, y1 = 7.5, jumpH = 3.2, stageNum = 4 })
		table.insert(segs, { kind = "jump", duration = 0.55, x0 = 60, y0 = 7.5, x1 = UPPER_X0 + 1.5, y1 = UPPER_Y, jumpH = 2.8, stageNum = 4 })

		if hasSpinner then
			table.insert(segs, { kind = "jump", duration = 0.85, x0 = UPPER_X0 + 1.5, y0 = UPPER_Y, x1 = UPPER_X1 - 1.5, y1 = UPPER_Y, jumpH = 3.8, stageNum = 5 })
		else
			table.insert(segs, { kind = "run", duration = 0.9, x0 = UPPER_X0 + 1.5, y0 = UPPER_Y, x1 = UPPER_X1 - 1.5, y1 = UPPER_Y, jumpH = 0, stageNum = 5 })
		end

		if hasCrown then
			table.insert(segs, { kind = "jump", duration = 0.75, x0 = UPPER_X1 - 1.5, y0 = UPPER_Y, x1 = CROWN_X0 + 2.0, y1 = CROWN_Y, jumpH = 4.0, stageNum = 5 })
			table.insert(segs, { kind = "run", duration = 0.45, x0 = CROWN_X0 + 2.0, y0 = CROWN_Y, x1 = CROWN_X0 + 5.0, y1 = CROWN_Y, jumpH = 0, stageNum = 5 })
			table.insert(segs, { kind = "celebrate", duration = 1.1, x0 = CROWN_X0 + 5.0, y0 = CROWN_Y, x1 = CROWN_X0 + 5.0, y1 = CROWN_Y, jumpH = 0, stageNum = 5 })
		else
			table.insert(segs, { kind = "celebrate", duration = 1.0, x0 = UPPER_X1 - 1.5, y0 = UPPER_Y, x1 = UPPER_X1 - 1.5, y1 = UPPER_Y, jumpH = 0, stageNum = 5 })
		end
	else
		table.insert(segs, { kind = "run", duration = 0.45, x0 = FINISH_X0 + 1.2, y0 = 0, x1 = FINISH_X0 + 4.4, y1 = 0, jumpH = 0, stageNum = 3 })
		table.insert(segs, { kind = "celebrate", duration = 1.0, x0 = FINISH_X0 + 4.4, y0 = 0, x1 = FINISH_X0 + 4.4, y1 = 0, jumpH = 0, stageNum = 3 })
	end
	return segs
end

-- Each step returns the text for the corner badge and the banner, if there is any.
return function(world: WorldModel, picks: GameTypes.Picks, theme: Themes.Theme): (number, Camera) -> (string?, string?)
	local course = ObbyCourse.Build(world, picks, theme)
	local rig = RunnerRig.Build(world)
	local segments = getSegments(picks)
	local totalDuration = 0
	for _, segment in segments do
		totalDuration += segment.duration
	end
	local clock = 0
	local cameraPosition = Vector3.new(6, 7.5, 22)

	return function(dt: number, camera: Camera): (string?, string?)
		local speedMult = if GameTypes.HasFeature(picks, "speed_pad") then 1.22 else 1.0
		clock = (clock + dt * speedMult) % totalDuration

		local elapsed = clock
		local activeSeg: Segment = segments[1]
		local localT = 0
		for _, seg in segments do
			if elapsed <= seg.duration then
				activeSeg = seg
				localT = elapsed / seg.duration
				break
			end
			elapsed -= seg.duration
		end

		local x = lerp(activeSeg.x0, activeSeg.x1, localT)
		local y = lerp(activeSeg.y0, activeSeg.y1, localT)
		local celebrate = activeSeg.kind == "celebrate"
		local swing = 0

		if activeSeg.kind == "jump" then
			y += math.sin(localT * math.pi) * activeSeg.jumpH
			swing = math.rad(24)
		elseif activeSeg.kind == "run" then
			swing = math.sin(clock * 11) * math.rad(34)
		elseif celebrate then
			y += math.abs(math.sin(localT * math.pi * 3)) * 1.4
		end

		RunnerRig.Pose(rig, CFrame.new(x, y, 0), swing, celebrate)

		-- Moving platform stays directly beneath the runner during ride segments
		if course.moving then
			local mCenter = if activeSeg.kind == "ride"
				then x
				elseif x < 10.6 then 10.6
				else 13.4
			course.moving.CFrame = CFrame.new(mCenter, -0.7, 0)
		end

		-- Checkpoint flips green once runner passes x=27
		if course.checkpointFlag then
			course.checkpointFlag.Color = if x >= 27.0
				then Color3.fromRGB(64, 178, 92)
				else Color3.fromRGB(72, 128, 198)
		end

		-- Laser gently pulses
		if course.laser then
			course.laser.Transparency = 0.08 + 0.18 * (0.5 + 0.5 * math.sin(clock * 8))
		end

		-- Upper deck spinning bumper
		if course.spinner then
			course.spinner.CFrame = CFrame.new(69, UPPER_Y + 0.9, 0) * CFrame.Angles(0, clock * 2.2, 0)
		end

		-- Crown gently bobs and rotates
		if course.crown then
			course.crown.CFrame = CFrame.new(84, CROWN_Y + 3.0 + math.sin(clock * 3) * 0.45, 0)
				* CFrame.Angles(0, clock * 1.8, 0)
		end

		-- Smooth 3/4 following camera that pulls back slightly as course expands upward
		local extraDist = if GameTypes.HasFeature(picks, "elevated_stairs") then 4.5 else 0
		local desiredPos = Vector3.new(x + 2.5, y + 7.5, 22 + extraDist)
		cameraPosition = cameraPosition:Lerp(desiredPos, math.min(1, dt * 6))
		camera.CFrame = CFrame.lookAt(cameraPosition, Vector3.new(x + 1.5, y + 2.4, 0))

		local badge: string? = nil
		if GameTypes.HasFeature(picks, "mini_menu") then
			local totalStages = if GameTypes.HasFeature(picks, "elevated_stairs") then 5 else 3
			badge = `Stage {math.min(totalStages, activeSeg.stageNum)} / {totalStages}`
		end
		return badge, if celebrate then "Course clear" else nil
	end
end
