--!strict

-- The tycoon running in the PC's game view: a player runs between buttons and the factory appears piece by piece.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Placements = require(ReplicatedStorage.Shared.Placements)
local Themes = require(ReplicatedStorage.Shared.Themes)
local TycoonWorld = require(ReplicatedStorage.Shared.TycoonWorld)
local GameCrowd = require(script.Parent.GameCrowd)
local GameGraphics = require(script.Parent.GameGraphics)
local RunnerRig = require(script.Parent.RunnerRig)
local TycoonBelt = require(script.Parent.TycoonBelt)

type Step = {
	from: Vector3,
	to: Vector3,
	duration: number,
	item: TycoonWorld.Item?, -- bought when this step starts
	banner: string?, -- celebrates with this text
}

local RUN_SPEED = 15
local CAMERA_OFFSET = Vector3.new(-3, 16, 26)

local function getSteps(world: TycoonWorld.World): { Step }
	local steps: { Step } = {}
	local here = TycoonWorld.SPAWN_SPOT
	local function walk(to: Vector3)
		for _, stop in TycoonWorld.GetWay(here, to) do
			table.insert(steps, { from = here, to = stop, duration = math.max(0.05, (stop - here).Magnitude / RUN_SPEED) })
			here = stop
		end
	end
	for index, item in world.items do
		walk(item.spot)
		table.insert(steps, { from = here, to = here, duration = 1.1, item = item })
		if index == 3 then
			walk(world.collectSpot)
			table.insert(steps, { from = here, to = here, duration = 1 })
		end
	end
	walk(Vector3.new(24, 0, 9))
	table.insert(steps, { from = here, to = here, duration = 2.4, banner = "Tycoon complete" })
	return steps
end

-- Each step returns the text for the corner badge and the banner, if there is any.
return function(worldModel: WorldModel, picks: GameTypes.Picks, layout: Placements.Layout, theme: Themes.Theme, gpuTier: number): (number, Camera, number) -> (string?, string?)
	local world = TycoonWorld.Build(worldModel, picks, layout, theme)
	local rig = RunnerRig.Build(worldModel)
	local stepGraphics = GameGraphics.Dress(worldModel, theme, gpuTier)
	local stepCrowd = GameCrowd.New(worldModel, "tycoon", picks, layout)
	local belt = TycoonBelt.New(worldModel, world, function(place: CFrame): CFrame
		return place
	end)
	local steps = getSteps(world)
	local bought: { [string]: boolean } = {}
	local index, elapsed, clock, cash = 0, math.huge, 0, 0
	local facing = 0
	local cameraPosition = TycoonWorld.SPAWN_SPOT + CAMERA_OFFSET

	local function isBought(id: string): boolean
		return bought[id] == true
	end
	local function startOver()
		cash = 0
		table.clear(bought)
		belt.clear()
		for _, item in world.items do
			TycoonWorld.SetBought(item, false)
			TycoonWorld.ShowButton(item, true)
		end
	end

	return function(dt: number, camera: Camera, crowd: number): (string?, string?)
		clock += dt
		stepGraphics(dt)
		stepCrowd(dt, crowd - 1, 0)
		cash += belt.step(dt, isBought, 1)
		elapsed += dt
		if index == 0 or elapsed >= steps[index].duration then
			elapsed = 0
			index = index % #steps + 1
			if index == 1 then
				startOver()
			end
			local item = steps[index].item
			if item then
				bought[item.id] = true
				TycoonWorld.SetBought(item, true)
				TycoonWorld.ShowButton(item, false)
			end
		end

		local step = steps[index]
		local progress = math.min(1, elapsed / step.duration)
		local position = step.from:Lerp(step.to, progress)
		local move = step.to - step.from
		local isMoving = move.Magnitude > 0.1
		if isMoving then
			facing = math.atan2(-move.Z, move.X)
		elseif step.banner then
			facing = -math.pi / 2 -- toward the camera
		end
		local feet = CFrame.new(position) * CFrame.Angles(0, facing, 0)
		if step.banner or (step.item and progress < 0.5) then
			feet *= CFrame.new(0, math.abs(math.sin(progress * math.pi * (if step.banner then 4 else 2))) * 1.4, 0)
		end
		RunnerRig.Pose(rig, feet, if isMoving then math.sin(clock * 11) * math.rad(34) else 0, step.banner ~= nil)

		local goal = Vector3.new(math.clamp(position.X, 14, 42), 0, position.Z * 0.4 - 3) + CAMERA_OFFSET
		if (cameraPosition - goal).Magnitude > 60 then
			cameraPosition = goal
		end
		cameraPosition = cameraPosition:Lerp(goal, math.min(1, dt * 3))
		camera.CFrame = CFrame.lookAt(cameraPosition, cameraPosition + Vector3.new(4, -14, -26))
		return `${cash}`, step.banner
	end
end
