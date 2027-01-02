--!strict

-- The rules of a playable obby: hazards, checkpoints, stages, and the finish.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local Placements = require(ReplicatedStorage.Shared.Placements)
local PlaytestTools = require(script.Parent.PlaytestTools)

local FLAG_REACHED = Color3.fromRGB(64, 178, 92)
local FLAG_WAITING = Color3.fromRGB(72, 128, 198)
local SKIP_READY = Color3.fromRGB(46, 150, 74)
local SKIP_USED = Color3.fromRGB(120, 124, 130)
local START = ObbyCourse.STAGE_SPOTS[1]

local bestTimes: { [string]: number } = {} -- by the updates in the course, for this visit

local function getCourseKey(picks: GameTypes.Picks, layout: Placements.Layout): string
	local sorted = table.clone(picks)
	table.sort(sorted)
	return Placements.GetKey(sorted, layout)
end

local function getStage(picks: GameTypes.Picks, x: number): (number, number)
	local total = ObbyCourse.GetStageCount(picks)
	local stage = if x < ObbyCourse.MOVING_X then 1
		elseif x < ObbyCourse.MID_X1 + 3 then 2
		elseif x < ObbyCourse.FINISH_X1 + 1 then 3
		elseif x < ObbyCourse.UPPER_X0 then 4
		else 5
	return math.min(stage, total), total
end

return function(playtest: PlaytestTools.Playtest): PlaytestTools.Run
	local picks, layout, origin = playtest.picks, playtest.layout, playtest.origin
	local course = ObbyCourse.Build(playtest.folder, picks, layout, playtest.theme, origin)
	local courseKey = getCourseKey(picks, layout)
	local finishX, finishY = ObbyCourse.GetFinish(picks, layout)
	local laser = Placements.Get(layout, "laser_bar")
	local spinnerAt = Placements.Get(layout, "spinner_hazard").position
	local padAt = Placements.Get(layout, "speed_pad").position
	local respawn = START
	local hasSkipped = false -- one skip per run, and none in a race
	local isRace = false
	local isHeld = false -- waiting for a race to start
	local skipPrompts: { [BasePart]: ProximityPrompt } = {}
	local startedAt = 0
	local finishedIn: number? = nil
	local boostEndsAt = 0
	local bumpReadyAt = 0

	local function sendTo(spot: Vector3)
		PlaytestTools.SendTo(playtest, spot)
		playtest.humanoid.WalkSpeed = playtest.walkSpeed
		boostEndsAt = 0
	end

	local function getStatus(x: number): string
		if finishedIn then
			return if isRace then "You finished the race!"
				elseif hasSkipped
				then string.format("Finished in %.1fs, with a skip", finishedIn)
				else string.format("Finished in %.1fs  •  Best %.1fs", finishedIn, bestTimes[courseKey])
		end
		local text = string.format("%.1fs", os.clock() - startedAt)
		-- The stage counter is one of the updates players buy for their game.
		if GameTypes.HasFeature(picks, "mini_menu") then
			local stage, total = getStage(picks, x)
			text = `Stage {stage} / {total}  •  {text}`
		end
		return text
	end

	local function setSkipped(isUsed: boolean)
		hasSkipped = isUsed
		for board, prompt in skipPrompts do
			board.Color = if isUsed or isRace then SKIP_USED else SKIP_READY
			prompt.Enabled = not isUsed and not isRace
		end
	end
	for stage, board in course.skipSigns do
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Skip stage"
		prompt.ObjectText = "One per run"
		prompt.MaxActivationDistance = 7
		prompt.RequiresLineOfSight = false
		prompt.Parent = board
		skipPrompts[board] = prompt
		prompt.Triggered:Connect(function()
			if not hasSkipped and not finishedIn then
				setSkipped(true)
				respawn = ObbyCourse.STAGE_SPOTS[stage + 1]
				sendTo(respawn)
			end
		end)
	end

	local function restart(race: boolean)
		isRace = race
		isHeld = race
		respawn = START
		setSkipped(false)
		finishedIn = nil
		startedAt = os.clock() + (if race then Config.RACE_HOLD_SECONDS else 0)
		if course.checkpointFlag then
			course.checkpointFlag.Color = FLAG_WAITING
		end
		sendTo(respawn)
		if race then
			playtest.humanoid.WalkSpeed = 0
		end
	end

	-- Moves the course and works out what the player touched, in the course's own space.
	local function step(_dt: number): (string, boolean)
		local now = os.clock()
		local clock = now - startedAt
		if isHeld then
			if now < startedAt then
				return `Race starts in {math.ceil(startedAt - now)}`, false
			end
			isHeld = false
			playtest.humanoid.WalkSpeed = playtest.walkSpeed
		end
		local position, footY = PlaytestTools.GetPosition(playtest)
		if position.Y < -14 then
			sendTo(respawn)
			return getStatus(respawn.X), finishedIn ~= nil
		end

		if course.moving then
			local speed = 1.3
			course.moving.CFrame = origin * CFrame.new(ObbyCourse.MOVING_X, -0.7, math.sin(clock * speed) * 5)
			-- An anchored part's velocity carries whoever stands on it.
			course.moving.AssemblyLinearVelocity = origin.ZVector * math.cos(clock * speed) * 5 * speed
		end
		if course.laser then
			local laserX = laser.position.X + math.sin(clock * 1.4) * (laser.sweep or 2)
			local height = footY - laser.position.Y
			course.laser.CFrame = origin * CFrame.new(laserX, laser.position.Y + ObbyCourse.LASER_HEIGHT, 0)
			if math.abs(position.X - laserX) < 0.9 and math.abs(position.Z) < 4.2 and height < 1 and height > -2 then
				sendTo(respawn)
				return getStatus(position.X), finishedIn ~= nil
			end
		end
		if course.checkpointFlag and respawn.X < ObbyCourse.CHECKPOINT_X
			and position.X >= ObbyCourse.CHECKPOINT_X and footY > -1
		then
			respawn = Vector3.new(ObbyCourse.CHECKPOINT_X, 0, 0)
			course.checkpointFlag.Color = FLAG_REACHED
		end
		if course.speedPad then
			if math.abs(position.X - padAt.X) < 2 and math.abs(position.Z) < 2.5 and math.abs(footY) < 0.8 then
				boostEndsAt = now + 1.5
			end
			playtest.humanoid.WalkSpeed = if now < boostEndsAt then playtest.walkSpeed * 1.5 else playtest.walkSpeed
		end
		if course.spinner then
			local angle = clock * 2.2
			course.spinner.CFrame = origin
				* CFrame.new(spinnerAt + Vector3.new(0, ObbyCourse.SPINNER_HEIGHT, 0))
				* CFrame.Angles(0, angle, 0)
			local offset = Vector3.new(position.X - spinnerAt.X, 0, position.Z)
			local inBar = CFrame.Angles(0, angle, 0):VectorToObjectSpace(offset)
			local height = footY - spinnerAt.Y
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
			if not hasSkipped then
				local best = bestTimes[courseKey]
				bestTimes[courseKey] = if best then math.min(best, clock) else clock
			end
			PlaytestTools.Celebrate(playtest, playtest.root.Position)
		end
		return getStatus(position.X), finishedIn ~= nil
	end

	local function getPlatformZ(): number
		return if course.moving then origin:PointToObjectSpace(course.moving.Position).Z else 0
	end

	return { restart = restart, step = step, getPlatformZ = getPlatformZ }
end
