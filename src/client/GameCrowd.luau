--!strict

-- The other people playing the player's game. They are only for show: nobody can bump into them or click them,
-- and they never touch hazards or coins.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local HorrorPlan = require(ReplicatedStorage.Shared.HorrorPlan)
local Moves = require(ReplicatedStorage.Shared.Moves)
local Placements = require(ReplicatedStorage.Shared.Placements)
local SimulatorWorld = require(ReplicatedStorage.Shared.SimulatorWorld)
local ObbyPath = require(script.Parent.ObbyPath)
local RunnerRig = require(script.Parent.RunnerRig)

export type Place = {
	feet: CFrame,
	swing: number,
	celebrate: boolean,
	dance: number?, -- how long they have been doing the game's recorded move, in seconds
	zone: number?, -- the island and coin pile being collected, by its place in SimulatorWorld.PILE_SPOTS
	pile: number?,
	collected: number?, -- how much of it, 0 to 1
}
-- Where someone is at a time, given how far the obby's sliding platform has drifted sideways.
export type Walker = (clock: number, platformZ: number) -> Place
type Step = { from: Vector3, to: Vector3, duration: number, pile: number? }

local rgb = Color3.fromRGB
local SHIRTS = {
	rgb(206, 72, 66), rgb(92, 168, 84), rgb(232, 150, 52), rgb(140, 92, 190), rgb(238, 238, 240),
	rgb(44, 48, 58), rgb(226, 116, 168), rgb(62, 164, 168), rgb(150, 104, 66),
}
local SKINS = { rgb(240, 204, 96), rgb(234, 184, 146), rgb(142, 96, 68), rgb(204, 142, 100) }
local PANTS = { rgb(62, 72, 84), rgb(40, 62, 110), rgb(96, 78, 62) }

local GOLDEN_RATIO = 0.618 -- spreads runners along a loop without bunching, however many there are
local LANES = { 1.3, -0.9, 0.5, -0.3 } -- clear of the checkpoint pole and arch posts
local WALK_SPEED = 13
local FADE_DISTANCE = 11
local FADED = 0.65
local COLLECT_SECONDS = 1.6
local PILE_SIDES = { Vector3.new(3, 0, 1.5), Vector3.new(-2, 0, -3), Vector3.new(3, 0, -1.5), Vector3.new(-2, 0, 2.6) }
local TYCOON_LOOPS: { [string]: { Vector3 } } = {
	factory = { Vector3.new(37, 0, 0), Vector3.new(30, 0, -4.5), Vector3.new(21, 0, -4.5), Vector3.new(11, 0, -3), Vector3.new(18, 0, 1.5) },
	lawn = { Vector3.new(13, 0, 9), Vector3.new(26, 0, 13.5), Vector3.new(41, 0, 12), Vector3.new(29, 0, 7) },
	deck = { Vector3.new(50.5, 8, -2), Vector3.new(51, 8, -12), Vector3.new(45.5, 8, -12), Vector3.new(50, 8, -7) },
}

local DANCE_EVERY = 11 -- seconds
local DANCE_SECONDS = 3.5

local GameCrowd = {}

-- Everyone stops now and then to do the game's recorded move. In an obby they do it at the finish instead,
-- because they could be in the middle of a jump.
local function addDance(walk: Walker, isObby: boolean, index: number): Walker
	local startedAt: number? = nil
	return function(clock: number, platformZ: number): Place
		if isObby then
			local place = walk(clock, platformZ)
			startedAt = if place.celebrate then startedAt or clock else nil
			place.dance = if startedAt then clock - startedAt else nil
			return place
		end
		local shifted = clock + index * GOLDEN_RATIO * DANCE_EVERY
		local round, part = shifted // DANCE_EVERY, shifted % DANCE_EVERY
		local walking = DANCE_EVERY - DANCE_SECONDS
		local place = walk(round * walking + math.min(part, walking), platformZ)
		if part > walking then
			place.dance = part - walking
		end
		return place
	end
end

-- How much of the sliding platform's drift a runner shares: all of it while riding.
local function getRideShare(moment: ObbyPath.Moment): number
	if moment.segment.kind == "ride" then
		return 1
	elseif moment.segment.kind == "jump" and moment.segment.x1 == 10.6 then
		return moment.progress
	elseif moment.segment.kind == "jump" and moment.segment.x0 == 13.4 then
		return 1 - moment.progress
	end
	return 0
end

local function makeObbyRunner(path: ObbyPath.Path, index: number): Walker
	local lane = LANES[(index - 1) % #LANES + 1]
	local head = (index * GOLDEN_RATIO % 1) * path.duration
	return function(clock: number, platformZ: number): Place
		local moment = ObbyPath.Sample(path, clock + head)
		return {
			feet = CFrame.new(moment.x, moment.y, lane + platformZ * getRideShare(moment)),
			swing = moment.swing,
			celebrate = moment.segment.kind == "celebrate",
		}
	end
end

-- Walks around the stops forever, waiting a moment at each. The first `pileCount` stops are coin piles.
local function makeLoop(stops: { Vector3 }, pileCount: number, zone: number?, index: number): Walker
	local steps: { Step } = {}
	local total = 0
	for stop, to in stops do
		local from = stops[(stop - 2) % #stops + 1]
		local walk: Step = { from = from, to = to, duration = (to - from).Magnitude / WALK_SPEED }
		local collect: Step = { from = to, to = to, duration = COLLECT_SECONDS, pile = if stop <= pileCount then stop else nil }
		for _, step in { walk, collect } do
			table.insert(steps, step)
			total += step.duration
		end
	end
	local head = (index * GOLDEN_RATIO % 1) * total
	local facing = 0
	return function(clock: number): Place
		local elapsed = (clock + head) % total
		local current = steps[#steps]
		for _, step in steps do
			current = step
			if elapsed <= step.duration then
				break
			end
			elapsed -= step.duration
		end
		local move = current.to - current.from
		local isMoving = move.Magnitude > 0.1
		if isMoving then
			facing = math.atan2(-move.Z, move.X)
		end
		local progress = math.clamp(elapsed / current.duration, 0, 1)
		local position = current.from:Lerp(current.to, progress)
		return {
			feet = CFrame.new(position) * CFrame.Angles(0, facing, 0),
			swing = if isMoving then math.sin((clock + head) * 11) * math.rad(34) else math.sin((clock + head) * 16) * math.rad(18),
			celebrate = false,
			zone = if current.pile then zone else nil,
			pile = current.pile,
			collected = if current.pile then progress else nil,
		}
	end
end

-- Each collector walks between the coin piles of one island, and the first island's also visit the sell pad.
local function makeCollector(picks: GameTypes.Picks, layout: Placements.Layout, index: number): Walker
	local zones = { 1 }
	if GameTypes.HasFeature(picks, "beach_zone") then
		table.insert(zones, 2)
	end
	if GameTypes.HasFeature(picks, "lava_zone") then
		table.insert(zones, 3)
	end
	local zone = zones[(index - 1) % #zones + 1]
	local side = PILE_SIDES[(index - 1) % #PILE_SIDES + 1]
	local frame = SimulatorWorld.GetZoneFrame(layout, zone)
	local stops: { Vector3 } = {}
	local pileCount = 0
	for pile, spot in SimulatorWorld.PILE_SPOTS do
		-- The boss has the far end of the last island.
		if zone < 3 or pile <= 2 then
			table.insert(stops, frame * spot + side)
			pileCount += 1
		end
	end
	if zone == 1 then
		table.insert(stops, Placements.Get(layout, "golden_sell_pad").position + side * 0.5)
	end

	return makeLoop(stops, pileCount, zone, index)
end

-- People in a tycoon walk past the machines or around the lawn, and along the second floor if it's there to stand on.
local function makeTycoonist(picks: GameTypes.Picks, index: number, isComplete: boolean): Walker
	local loops = { TYCOON_LOOPS.factory, TYCOON_LOOPS.lawn }
	if isComplete and GameTypes.HasFeature(picks, "second_floor") then
		table.insert(loops, TYCOON_LOOPS.deck)
	end
	return makeLoop(loops[(index - 1) % #loops + 1], 0, nil, index)
end

-- People in a horror game walk up and down the hall, or through the rooms on one side.
local function makeVisitor(picks: GameTypes.Picks, index: number): Walker
	local sections = HorrorPlan.GetSections(picks)
	local stops: { Vector3 } = {}
	local row = index % 3 - 1
	for section = 1, sections do
		table.insert(stops, HorrorPlan.GetSpot({ section = section, row = row }) + Vector3.new(0, 0, if row == 0 then 1.2 else 0))
	end
	for section = sections, 1, -1 do
		table.insert(stops, HorrorPlan.GetSpot({ section = section, row = 0 }) + Vector3.new(0, 0, if row == 0 then -1.2 else 0))
	end
	return makeLoop(stops, 0, nil, index)
end

function GameCrowd.GetLook(index: number): RunnerRig.Look
	return {
		skin = SKINS[(index - 1) % #SKINS + 1],
		shirt = SHIRTS[(index - 1) % #SHIRTS + 1],
		pants = PANTS[(index - 1) % #PANTS + 1],
	}
end

-- Returns a function that gives each member of a crowd their own way around the game. `isComplete` is for a tycoon
-- shown with everything bought.
function GameCrowd.MakeWalkers(gameType: string, picks: GameTypes.Picks, layout: Placements.Layout, isComplete: boolean?, move: string?): (index: number) -> Walker
	local path = ObbyPath.New(picks, layout)
	return function(index: number): Walker
		local walker = if gameType == "obby" then makeObbyRunner(path, index)
			elseif gameType == "tycoon" then makeTycoonist(picks, index, isComplete == true)
			elseif gameType == "horror" then makeVisitor(picks, index)
			else makeCollector(picks, layout, index)
		return if move then addDance(walker, gameType == "obby", index) else walker
	end
end

-- Returns a function that moves the crowd: the time since the last step, how many to show,
-- and how far the obby's sliding platform has drifted sideways. Members near `viewer` turn see-through,
-- so they never hide a jump or a hazard from the person playing.
function GameCrowd.New(
	parent: Instance,
	gameType: string,
	picks: GameTypes.Picks,
	layout: Placements.Layout,
	origin: CFrame?,
	viewer: BasePart?,
	move: string?
): (number, number, number) -> ()
	local base = origin or CFrame.identity
	local folder = Instance.new("Folder")
	folder.Name = "Crowd"
	folder.Parent = parent
	local makeWalker = GameCrowd.MakeWalkers(gameType, picks, layout, false, move)
	local members: { { rig: RunnerRig.Rig, getPlace: Walker } } = {}
	local clock = 0

	return function(dt: number, count: number, platformZ: number)
		clock += dt
		while #members < count do
			local index = #members + 1
			table.insert(members, { rig = RunnerRig.Build(folder, GameCrowd.GetLook(index)), getPlace = makeWalker(index) })
		end
		while #members > math.max(0, count) do
			local member = table.remove(members)
			local model = if member then member.rig.torso.Parent else nil
			if model then
				model:Destroy()
			end
		end
		for _, member in members do
			local place = member.getPlace(clock, platformZ)
			local feet = base * place.feet
			if move and place.dance then
				RunnerRig.PoseMove(member.rig, feet, Moves.GetPose(move, place.dance))
			else
				RunnerRig.Pose(member.rig, feet, place.swing, place.celebrate)
			end
			if viewer then
				local isNear = (feet.Position - viewer.Position).Magnitude < FADE_DISTANCE
				RunnerRig.SetTransparency(member.rig, if isNear then FADED else 0)
			end
		end
	end
end

return GameCrowd
