--!strict

-- The horror game running in the PC's game view: a player collects every key and gets out, with the Lurker behind.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local HorrorPlan = require(ReplicatedStorage.Shared.HorrorPlan)
local HorrorWorld = require(ReplicatedStorage.Shared.HorrorWorld)
local Placements = require(ReplicatedStorage.Shared.Placements)
local Themes = require(ReplicatedStorage.Shared.Themes)
local GameCrowd = require(script.Parent.GameCrowd)
local GameGraphics = require(script.Parent.GameGraphics)
local RunnerRig = require(script.Parent.RunnerRig)

type Step = {
	from: Vector3,
	to: Vector3,
	startsAt: number,
	duration: number,
	key: number?, -- collected when this step starts
	banner: string?, -- celebrates with this text
}

local RUN_SPEED = 13
local BEHIND_SECONDS = 1.1 -- how far back the Lurker is
local CAMERA_OFFSET = Vector3.new(-5, 19, 22)

local function getSteps(picks: GameTypes.Picks, world: HorrorWorld.World): ({ Step }, number)
	local steps: { Step } = {}
	local clock = 0
	local here = HorrorPlan.SPAWN_SPOT
	local function add(to: Vector3, duration: number, key: number?, banner: string?)
		table.insert(steps, { from = here, to = to, startsAt = clock, duration = duration, key = key, banner = banner })
		clock += duration
		here = to
	end
	local function run(to: Vector3)
		for _, stop in HorrorPlan.GetRoute(here, to, world.sections) or { to } do
			add(stop, math.max(0.05, (stop - here).Magnitude / RUN_SPEED))
		end
	end
	add(here, 0.8)
	run(Vector3.new(HorrorPlan.HOUSE_X + 1, 0, 0))
	for index, spot in HorrorWorld.GetUsualKeySpots(picks) do
		-- Stops just short, so the key stays in view.
		run(spot - Vector3.new(0, 0, math.sign(spot.Z) * 1.4))
		add(here, 0.7, index)
	end
	run(Vector3.new(world.endX - 1.5, 0, 0))
	add(here, 0.6)
	add(Vector3.new(world.endX + 6, 0, 0), 0.6)
	add(here, 2.4, nil, "Escaped!")
	return steps, clock
end

-- Each step returns the text for the corner badge and the banner, if there is any.
return function(worldModel: WorldModel, picks: GameTypes.Picks, layout: Placements.Layout, theme: Themes.Theme, gpuTier: number): (number, Camera, number) -> (string?, string?)
	local world = HorrorWorld.Build(worldModel, picks, layout, theme)
	local rig = RunnerRig.Build(worldModel)
	local stepGraphics = GameGraphics.Dress(worldModel, theme, gpuTier)
	local stepCrowd = GameCrowd.New(worldModel, "horror", picks, layout)
	local steps, total = getSteps(picks, world)
	local clock = 0
	local facing = 0
	local cameraPosition = HorrorPlan.SPAWN_SPOT + CAMERA_OFFSET
	local lastStart = -1

	local function sample(time: number): (Step, number)
		local current = steps[1]
		for _, step in steps do
			if step.startsAt > time then
				break
			end
			current = step
		end
		return current, math.clamp((time - current.startsAt) / current.duration, 0, 1)
	end

	return function(dt: number, camera: Camera, crowd: number): (string?, string?)
		clock += dt
		stepGraphics(dt)
		stepCrowd(dt, crowd - 1, 0)
		local time = clock % total
		local step, progress = sample(time)
		if step.startsAt ~= lastStart then
			lastStart = step.startsAt
			local isOut = step.from.X >= world.endX - 2 and step.to.X > HorrorPlan.HOUSE_X
			HorrorWorld.SetExitOpen(world, CFrame.identity, if isOut then 1 else 0, false)
		end
		local keys = 0
		for _, each in steps do
			if each.key and each.startsAt <= time then
				keys = each.key
			end
		end
		for index, key in world.keys do
			key.Parent = if index <= keys then nil else worldModel
			key:PivotTo(CFrame.new(key:GetPivot().Position) * CFrame.Angles(0, clock * 1.6, 0))
		end
		for index, lamp in world.lamps do
			if lamp.isFlickering then
				HorrorWorld.SetLamp(lamp, if math.noise(clock * 5, index * 7.3) > -0.1 then 1 else 0.1)
			end
		end

		local position = step.from:Lerp(step.to, progress)
		local move = step.to - step.from
		local isMoving = move.Magnitude > 0.1
		if isMoving then
			facing = math.atan2(-move.Z, move.X)
		elseif step.banner then
			facing = -math.pi / 2 -- toward the camera
		end
		local hop = if step.banner then math.abs(math.sin(progress * math.pi * 4)) * 1.4 else 0
		RunnerRig.Pose(rig, CFrame.new(position + Vector3.new(0, hop, 0)) * CFrame.Angles(0, facing, 0), if isMoving then math.sin(clock * 11) * math.rad(34) else 0, step.banner ~= nil)

		local lurker = world.lurker
		if lurker then
			-- It walks where the player just was, and never leaves the house.
			local behind, share = sample(math.max(0, time - BEHIND_SECONDS))
			local spot = behind.from:Lerp(behind.to, share)
			local look = behind.to - behind.from
			spot = Vector3.new(math.clamp(spot.X, HorrorPlan.HOUSE_X + 2, world.endX - 3), 0.15 + math.sin(clock * 3) * 0.15, spot.Z)
			local away = spot - position
			if away.Magnitude < 4 and away.Magnitude > 0.1 then
				spot = Vector3.new(position.X, spot.Y, position.Z) + away.Unit * 4 * Vector3.new(1, 0, 1)
			end
			lurker:PivotTo(CFrame.lookAlong(spot, if look.Magnitude > 0.1 then look else lurker:GetPivot().LookVector))
		end

		local goal = Vector3.new(math.clamp(position.X, 13, world.endX - 5), 0, position.Z * 0.35 - 2) + CAMERA_OFFSET
		if (cameraPosition - goal).Magnitude > 60 then
			cameraPosition = goal
		end
		cameraPosition = cameraPosition:Lerp(goal, math.min(1, dt * 3))
		camera.CFrame = CFrame.lookAt(cameraPosition, cameraPosition + Vector3.new(5, -18, -22))
		return `Keys {keys} / {#world.keys}`, step.banner
	end
end
