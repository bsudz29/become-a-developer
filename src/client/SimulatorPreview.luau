--!strict

-- The simulator running in the PC's game view: a player empties coin piles across every zone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local SimulatorWorld = require(ReplicatedStorage.Shared.SimulatorWorld)
local Themes = require(ReplicatedStorage.Shared.Themes)
local GameCrowd = require(script.Parent.GameCrowd)
local GameGraphics = require(script.Parent.GameGraphics)
local RunnerRig = require(script.Parent.RunnerRig)

type Step = {
	from: Vector3,
	to: Vector3,
	duration: number,
	pile: SimulatorWorld.Pile?, -- emptied during this step
	banner: string?, -- celebrates with this text
	isFight: boolean?,
}

local RUN_SPEED = 15

local function getSteps(world: SimulatorWorld.World, picks: GameTypes.Picks): { Step }
	local steps: { Step } = {}
	local here = SimulatorWorld.SELL_SPOT
	local function walk(to: Vector3)
		table.insert(steps, { from = here, to = to, duration = math.max(0.05, (to - here).Magnitude / RUN_SPEED) })
		here = to
	end
	local function stay(duration: number): Step
		local step: Step = { from = here, to = here, duration = duration }
		table.insert(steps, step)
		return step
	end
	local function emptyPiles(zone: number)
		local count = 0
		for _, pile in world.piles do
			if pile.zone == zone and count < 2 then
				count += 1
				walk(pile.position - Vector3.new(3, 0, 0))
				stay(1).pile = pile
			end
		end
	end
	local function crossTo(zone: number)
		local x0 = SimulatorWorld.Zones[zone].x0
		walk(Vector3.new(SimulatorWorld.Zones[zone - 1].x0 + SimulatorWorld.ZONE_LENGTH - 1, 0, 0))
		walk(Vector3.new(x0 + 1, 0, 0))
	end

	emptyPiles(1)
	local hasLava = GameTypes.HasFeature(picks, "lava_zone")
	if GameTypes.HasFeature(picks, "beach_zone") then
		crossTo(2)
		emptyPiles(2)
		if not hasLava then
			walk(Vector3.new(SimulatorWorld.Zones[2].x0 + 1, 0, 0))
			walk(Vector3.new(SimulatorWorld.ZONE_LENGTH - 1, 0, 0))
		end
	end
	if hasLava then
		crossTo(3)
		emptyPiles(3)
		if GameTypes.HasFeature(picks, "coin_golem") then
			walk(SimulatorWorld.GOLEM_SPOT - Vector3.new(5, 0, 0))
			stay(2).isFight = true
			stay(1.4).banner = "Boss beaten"
		else
			stay(1.2).banner = "Bag full"
		end
	else
		walk(SimulatorWorld.SELL_SPOT)
		stay(1.2).banner = "Sold"
	end
	return steps
end

-- Each step returns the text for the corner badge and the banner, if there is any.
return function(worldModel: WorldModel, picks: GameTypes.Picks, theme: Themes.Theme, gpuTier: number): (number, Camera, number) -> (string?, string?)
	local world = SimulatorWorld.Build(worldModel, picks, theme)
	local rig = RunnerRig.Build(worldModel)
	local stepGraphics = GameGraphics.Dress(worldModel, theme, gpuTier)
	local stepCrowd = GameCrowd.New(worldModel, "simulator", picks)
	local steps = getSteps(world, picks)
	local speed = if GameTypes.HasFeature(picks, "speed_shoes") then 1.3 else 1
	local index, elapsed, clock, coins = 1, 0, 0, 0
	local facing = 0
	local cameraPosition = SimulatorWorld.SELL_SPOT + Vector3.new(-3, 13, 24)
	local pets: { { model: Model, position: Vector3, side: number } } = {}
	for _, pet in { world.pup or false, world.dragon or false } do
		if pet then
			table.insert(pets, { model = pet, position = SimulatorWorld.SELL_SPOT, side = if #pets == 0 then 1 else -1 })
		end
	end

	return function(dt: number, camera: Camera, crowd: number): (string?, string?)
		clock += dt
		stepGraphics(dt)
		stepCrowd(dt * speed, crowd - 1, 0)
		elapsed += dt * speed
		if elapsed >= steps[index].duration then
			local done = steps[index].pile
			if done then
				coins += done.value * #done.coins
				SimulatorWorld.ShowPile(done, 0)
			end
			elapsed = 0
			index += 1
			if index > #steps then
				index, coins = 1, 0
				for _, pile in world.piles do
					SimulatorWorld.ShowPile(pile, #pile.coins)
				end
			end
		end

		local step = steps[index]
		local progress = math.min(1, elapsed / step.duration)
		local position = step.from:Lerp(step.to, progress)
		local move = step.to - step.from
		local isMoving = move.Magnitude > 0.1
		if isMoving then
			facing = math.atan2(-move.Z, move.X)
		elseif step.isFight or step.pile then
			facing = 0
		end
		local taken = 0
		if step.pile then
			taken = math.floor(progress * #step.pile.coins)
			SimulatorWorld.ShowPile(step.pile, #step.pile.coins - taken)
		end
		local feet = CFrame.new(position) * CFrame.Angles(0, facing, 0)
		if step.banner then
			feet *= CFrame.new(0, math.abs(math.sin(progress * math.pi * 3)) * 1.4, 0)
		end
		local swing = if isMoving then math.sin(clock * 11) * math.rad(34)
			elseif step.pile or step.isFight then math.sin(clock * 16) * math.rad(18)
			else 0
		RunnerRig.Pose(rig, feet, swing, step.banner ~= nil)

		if world.golem then
			local spot = CFrame.new(SimulatorWorld.GOLEM_SPOT) * CFrame.Angles(0, math.pi / 2, 0)
			local shake = if step.isFight then math.sin(clock * 34) * 0.12 else 0
			local lean = if step.banner then -0.5 * math.min(1, progress * 3) else 0
			world.golem:PivotTo(spot * CFrame.new(shake, 0, 0) * CFrame.Angles(-lean, 0, 0))
		end
		for _, pet in pets do
			local goal = (feet * CFrame.new(-3.4, 0, pet.side * 2.4)).Position * Vector3.new(1, 0, 1)
			if (goal - pet.position).Magnitude > 40 then
				pet.position = goal -- the loop started over
			end
			pet.position = pet.position:Lerp(goal, math.min(1, dt * 5))
			local hop = math.abs(math.sin(clock * 7 + pet.side)) * (if isMoving then 0.7 else 0.15)
			pet.model:PivotTo(CFrame.new(pet.position + Vector3.new(0, hop, 0)) * CFrame.Angles(0, facing - math.pi / 2, 0))
		end

		if (cameraPosition - position).Magnitude > 60 then
			cameraPosition = position + Vector3.new(-3, 13, 24)
		end
		cameraPosition = cameraPosition:Lerp(position + Vector3.new(-3, 13, 24), math.min(1, dt * 4))
		camera.CFrame = CFrame.lookAt(cameraPosition, cameraPosition + Vector3.new(5, -11, -24))
		local pending = if step.pile then step.pile.value * taken else 0
		return `{coins + pending} coins`, step.banner
	end
end
