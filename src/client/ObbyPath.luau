--!strict

-- The way a computer-controlled runner clears an obby. Every runner follows it, starting at different times.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)

export type Segment = {
	kind: "run" | "jump" | "ride" | "celebrate",
	duration: number,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	jumpH: number,
	stageNum: number,
}
export type Path = { segments: { Segment }, duration: number }
export type Moment = {
	segment: Segment,
	progress: number, -- through the segment, 0 to 1
	x: number,
	y: number,
	swing: number,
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

local ObbyPath = {}

function ObbyPath.New(picks: GameTypes.Picks): Path
	local segments = getSegments(picks)
	local duration = 0
	for _, segment in segments do
		duration += segment.duration
	end
	return { segments = segments, duration = duration }
end

-- Where a runner is `clock` seconds in. The path repeats.
function ObbyPath.Sample(path: Path, clock: number): Moment
	local elapsed = clock % path.duration
	local segment = path.segments[#path.segments]
	local progress = 1
	for _, candidate in path.segments do
		if elapsed <= candidate.duration then
			segment = candidate
			progress = elapsed / candidate.duration
			break
		end
		elapsed -= candidate.duration
	end

	local y = lerp(segment.y0, segment.y1, progress)
	local swing = 0
	if segment.kind == "jump" then
		y += math.sin(progress * math.pi) * segment.jumpH
		swing = math.rad(24)
	elseif segment.kind == "run" then
		swing = math.sin(clock * 11) * math.rad(34)
	elseif segment.kind == "celebrate" then
		y += math.abs(math.sin(progress * math.pi * 3)) * 1.4
	end
	return { segment = segment, progress = progress, x = lerp(segment.x0, segment.x1, progress), y = y, swing = swing }
end

return ObbyPath
