--!strict

-- The rules of a playable obby: hazards, checkpoints, stages, and the finish.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local PlaytestTools = require(script.Parent.PlaytestTools)

local FLAG_REACHED = Color3.fromRGB(64, 178, 92)
local FLAG_WAITING = Color3.fromRGB(72, 128, 198)
local START_X = 2.5

local bestTimes: { [string]: number } = {} -- by the updates in the course, for this visit

local function getCourseKey(picks: GameTypes.Picks): string
	local sorted = table.clone(picks)
	table.sort(sorted)
	return table.concat(sorted, ",")
end

local function getFinish(picks: GameTypes.Picks): (number, number)
	if GameTypes.HasFeature(picks, "crown_island") then
		return ObbyCourse.CROWN_X - 1.5, ObbyCourse.CROWN_Y
	elseif GameTypes.HasFeature(picks, "elevated_stairs") then
		return ObbyCourse.UPPER_X1 - 2, ObbyCourse.UPPER_Y
	end
	return ObbyCourse.FINISH_X0 + 3, 0
end

local function getStage(picks: GameTypes.Picks, x: number): (number, number)
	local total = if GameTypes.HasFeature(picks, "elevated_stairs") then 5 else 3
	local stage = if x < ObbyCourse.MOVING_X then 1
		elseif x < ObbyCourse.MID_X1 + 3 then 2
		elseif x < ObbyCourse.FINISH_X1 + 1 then 3
		elseif x < ObbyCourse.UPPER_X0 then 4
		else 5
	return math.min(stage, total), total
end

return function(playtest: PlaytestTools.Playtest): PlaytestTools.Run
	local picks, origin = playtest.picks, playtest.origin
	local course = ObbyCourse.Build(playtest.folder, picks, origin)
	local courseKey = getCourseKey(picks)
	local finishX, finishY = getFinish(picks)
	local respawnX = START_X
	local startedAt = 0
	local finishedIn: number? = nil
	local boostEndsAt = 0
	local bumpReadyAt = 0

	local function sendTo(x: number)
		PlaytestTools.SendTo(playtest, Vector3.new(x, 0, 0))
		playtest.humanoid.WalkSpeed = playtest.walkSpeed
		boostEndsAt = 0
	end

	local function getStatus(x: number): string
		if finishedIn then
			return string.format("Finished in %.1fs  •  Best %.1fs", finishedIn, bestTimes[courseKey])
		end
		local text = string.format("%.1fs", os.clock() - startedAt)
		-- The stage counter is one of the updates players buy for their game.
		if GameTypes.HasFeature(picks, "mini_menu") then
			local stage, total = getStage(picks, x)
			text = `Stage {stage} / {total}  •  {text}`
		end
		return text
	end

	local function restart()
		respawnX = START_X
		finishedIn = nil
		startedAt = os.clock()
		if course.checkpointFlag then
			course.checkpointFlag.Color = FLAG_WAITING
		end
		sendTo(respawnX)
	end

	-- Moves the course and works out what the player touched, in the course's own space.
	local function step(_dt: number): (string, boolean)
		local now = os.clock()
		local clock = now - startedAt
		local position, footY = PlaytestTools.GetPosition(playtest)
		if position.Y < -14 then
			sendTo(respawnX)
			return getStatus(respawnX), finishedIn ~= nil
		end

		if course.moving then
			local speed = 1.3
			course.moving.CFrame = origin * CFrame.new(ObbyCourse.MOVING_X, -0.7, math.sin(clock * speed) * 5)
			-- An anchored part's velocity carries whoever stands on it.
			course.moving.AssemblyLinearVelocity = origin.ZVector * math.cos(clock * speed) * 5 * speed
		end
		if course.laser then
			local laserX = ObbyCourse.LASER_X + math.sin(clock * 1.4) * 2
			course.laser.CFrame = origin * CFrame.new(laserX, ObbyCourse.LASER_Y, 0)
			if math.abs(position.X - laserX) < 0.9 and math.abs(position.Z) < 4.2 and footY < 1 and footY > -2 then
				sendTo(respawnX)
				return getStatus(position.X), finishedIn ~= nil
			end
		end
		if course.checkpointFlag and respawnX < ObbyCourse.CHECKPOINT_X
			and position.X >= ObbyCourse.CHECKPOINT_X and footY > -1
		then
			respawnX = ObbyCourse.CHECKPOINT_X
			course.checkpointFlag.Color = FLAG_REACHED
		end
		if course.speedPad then
			if math.abs(position.X - 27.8) < 2 and math.abs(position.Z) < 2.5 and math.abs(footY) < 0.8 then
				boostEndsAt = now + 1.5
			end
			playtest.humanoid.WalkSpeed = if now < boostEndsAt then playtest.walkSpeed * 1.5 else playtest.walkSpeed
		end
		if course.spinner then
			local angle = clock * 2.2
			course.spinner.CFrame = origin
				* CFrame.new(ObbyCourse.SPINNER_X, ObbyCourse.UPPER_Y + 0.9, 0)
				* CFrame.Angles(0, angle, 0)
			local offset = Vector3.new(position.X - ObbyCourse.SPINNER_X, 0, position.Z)
			local inBar = CFrame.Angles(0, angle, 0):VectorToObjectSpace(offset)
			local height = footY - ObbyCourse.UPPER_Y
			if now >= bumpReadyAt and math.abs(inBar.X) < 3.5 and math.abs(inBar.Z) < 1 and height > -1 and height < 1 then
				bumpReadyAt = now + 0.6
				local away = if offset.Magnitude > 0.1 then offset.Unit else Vector3.zAxis
				playtest.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
				playtest.root.AssemblyLinearVelocity = origin:VectorToWorldSpace(away * 42 + Vector3.new(0, 28, 0))
			end
		end
		if course.crown then
			course.crown.CFrame = origin
				* CFrame.new(ObbyCourse.CROWN_X, ObbyCourse.CROWN_Y + 3 + math.sin(clock * 3) * 0.45, 0)
				* CFrame.Angles(0, clock * 1.8, 0)
		end

		if not finishedIn and position.X >= finishX and math.abs(footY - finishY) < 1
			and playtest.humanoid.FloorMaterial ~= Enum.Material.Air
		then
			finishedIn = clock
			local best = bestTimes[courseKey]
			bestTimes[courseKey] = if best then math.min(best, clock) else clock
			PlaytestTools.Celebrate(playtest, playtest.root.Position)
		end
		return getStatus(position.X), finishedIn ~= nil
	end

	return {
		goal = "Reach the finish",
		isGoalMet = function(): boolean
			return finishedIn ~= nil
		end,
		restart = restart,
		step = step,
	}
end
