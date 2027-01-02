--!strict

-- A studio's game as a small floating model with people playing it. It exists only on this client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HorrorPlan = require(ReplicatedStorage.Shared.HorrorPlan)
local HorrorWorld = require(ReplicatedStorage.Shared.HorrorWorld)
local Moves = require(ReplicatedStorage.Shared.Moves)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local ShownGame = require(ReplicatedStorage.Shared.ShownGame)
local SimulatorWorld = require(ReplicatedStorage.Shared.SimulatorWorld)
local Themes = require(ReplicatedStorage.Shared.Themes)
local TycoonWorld = require(ReplicatedStorage.Shared.TycoonWorld)
local FriendAvatars = require(script.Parent.FriendAvatars)
local GameCrowd = require(script.Parent.GameCrowd)
local RunnerRig = require(script.Parent.RunnerRig)
local TycoonBelt = require(script.Parent.TycoonBelt)

export type Miniature = {
	position: Vector3,
	step: (dt: number, playerCount: number, friends: { Model }) -> (),
	destroy: () -> (),
}

type Figure = {
	getPlace: GameCrowd.Walker,
	pose: (feet: CFrame, swing: number, celebrate: boolean) -> (),
	poseMove: (feet: CFrame, pose: Moves.Pose) -> (),
	model: Instance,
	isFriend: boolean, -- or meant to be, so a copy that fails isn't tried again
}
type Pile = { pile: SimulatorWorld.Pile, shown: number, idleFor: number }

local MAX_SIZE = Vector3.new(44, 20, 28) -- plots are 50 studs apart
local MAX_SCALE = 0.8
local MIN_FIGURE_SCALE = 0.5 -- people stay easy to see in a big game
local MAX_FIGURES = 6
local BOTTOM = 17.5 -- clears the shack's roof, the taller of the two
local FORWARD = 2 -- toward the street
-- Leaned toward the street, so people on the ground see the top. Every other kind is flat and needs more.
local OBBY_LEAN = math.rad(24)
local FLAT_LEAN = math.rad(38)
local PLATFORM_DRIFT = 2.5
local REFILL_SECONDS = 1

local GameMiniature = {}

-- Built at full size first, then shrunk. `toWorld` places anything that moves afterward.
function GameMiniature.New(parent: Instance, plotFrame: CFrame, shown: ShownGame.ShownGame): Miniature
	local isObby = shown.gameType == "obby"
	local theme = Themes.Get(shown.theme)
	local model = Instance.new("Model")
	model.Name = "Miniature"
	local course: ObbyCourse.Course? = nil
	local piles: { [string]: Pile } = {}
	local factory: TycoonWorld.World? = nil
	local house: HorrorWorld.World? = nil
	if isObby then
		course = ObbyCourse.Build(model, shown.picks, shown.layout, theme)
	elseif shown.gameType == "tycoon" then
		factory = TycoonWorld.Build(model, shown.picks, shown.layout, theme)
	elseif shown.gameType == "horror" then
		house = HorrorWorld.Build(model, shown.picks, shown.layout, theme)
	else
		local world = SimulatorWorld.Build(model, shown.picks, shown.layout, theme)
		local counts: { [number]: number } = {}
		for _, pile in world.piles do
			counts[pile.zone] = (counts[pile.zone] or 0) + 1
			piles[`{pile.zone} {counts[pile.zone]}`] = { pile = pile, shown = #pile.coins, idleFor = 0 }
			pile.hitbox:Destroy()
		end
		if world.golemHitbox then
			world.golemHitbox:Destroy()
		end
	end
	local spinnerHome = if course and course.spinner then CFrame.new(course.spinner.Position) else CFrame.identity
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanQuery = false
			item.CanTouch = false
			item.CastShadow = false
		end
	end

	model.WorldPivot = CFrame.identity
	local middle, size = model:GetBoundingBox()
	-- The long side faces the street.
	local isTurned = size.Z > size.X
	local width, depth = if isTurned then size.Z else size.X, if isTurned then size.X else size.Z
	local scale = math.min(MAX_SCALE, MAX_SIZE.X / width, MAX_SIZE.Y / size.Y, MAX_SIZE.Z / depth)
	local lean = if isObby then OBBY_LEAN else FLAT_LEAN
	local height = (size.Y * math.cos(lean) + depth * math.sin(lean)) * scale
	local center = plotFrame
		* CFrame.new(0, BOTTOM + height / 2, -FORWARD)
		* CFrame.Angles(0, math.pi, 0) -- the front of a plot is its -Z side, and games are seen from +Z
		* CFrame.Angles(lean, 0, 0)
		* CFrame.Angles(0, if isTurned then math.pi / 2 else 0, 0)
	local origin = center * CFrame.new(-middle.Position * scale)
	local function toWorld(place: CFrame): CFrame
		return origin * CFrame.new(place.Position * scale) * place.Rotation
	end
	model:ScaleTo(scale)
	model:PivotTo(origin)
	model.Parent = parent

	local belt = if factory then TycoonBelt.New(model, factory, toWorld, scale) else nil
	local figureScale = math.max(scale, MIN_FIGURE_SCALE)
	local makeWalker = GameCrowd.MakeWalkers(shown.gameType, shown.picks, shown.layout, true, shown.move)
	local figures: { Figure } = {}
	local clock = 0

	local function hideShadows(figure: Instance)
		for _, item in figure:GetDescendants() do
			if item:IsA("BasePart") then
				item.CastShadow = false
			end
		end
	end
	local function makeFigure(index: number, friend: Model?): Figure
		local avatar = if friend then FriendAvatars.Copy(friend, model, figureScale) else nil
		if avatar then
			hideShadows(avatar.model)
			return {
				getPlace = makeWalker(index),
				pose = function(feet, swing, celebrate)
					FriendAvatars.Pose(avatar, feet, swing, celebrate)
				end,
				poseMove = function(feet, pose)
					FriendAvatars.PoseMove(avatar, feet, pose)
				end,
				model = avatar.model,
				isFriend = true,
			}
		end
		local rig = RunnerRig.Build(model, GameCrowd.GetLook(index), figureScale)
		hideShadows(rig.torso.Parent :: Instance)
		return {
			getPlace = makeWalker(index),
			pose = function(feet, swing, celebrate)
				RunnerRig.Pose(rig, feet, swing, celebrate)
			end,
			poseMove = function(feet, pose)
				RunnerRig.PoseMove(rig, feet, pose)
			end,
			model = rig.torso.Parent :: Instance,
			isFriend = friend ~= nil,
		}
	end

	local function showPile(pile: Pile, count: number)
		if pile.shown ~= count then
			pile.shown = count
			SimulatorWorld.ShowPile(pile.pile, count)
		end
	end

	local function step(dt: number, playerCount: number, friends: { Model })
		clock += dt
		local count = math.min(MAX_FIGURES, playerCount)
		while #figures > count do
			local figure = table.remove(figures) :: Figure
			figure.model:Destroy()
		end
		for index = 1, count do
			-- Every other person is a friend, once their avatar is ready.
			local friend = if index % 2 == 0 then friends[index / 2] else nil
			local figure = figures[index]
			if not figure then
				figures[index] = makeFigure(index, friend)
			elseif friend and not figure.isFriend then
				figure.model:Destroy()
				figures[index] = makeFigure(index, friend)
			end
		end

		local platformZ = math.sin(clock * 1.2) * PLATFORM_DRIFT
		local left: { [Pile]: number } = {} -- coins in each pile someone is collecting
		for _, figure in figures do
			local place = figure.getPlace(clock, platformZ)
			if shown.move and place.dance then
				figure.poseMove(toWorld(place.feet), Moves.GetPose(shown.move, place.dance))
			else
				figure.pose(toWorld(place.feet), place.swing, place.celebrate)
			end
			local pile = if place.zone then piles[`{place.zone} {place.pile}`] else nil
			if pile and place.collected then
				local coins = #pile.pile.coins
				left[pile] = math.min(left[pile] or coins, coins - math.floor(place.collected * (coins + 0.99)))
			end
		end
		if belt then
			belt.step(math.min(dt, 0.1), function()
				return true
			end, 1)
		end
		if house and house.lurker then
			-- Up and down the hall, after everyone.
			local length = house.endX - HorrorPlan.HOUSE_X - 6
			local way = clock * 5 % (length * 2)
			local isBack = way > length
			local x = HorrorPlan.HOUSE_X + 3 + (if isBack then length * 2 - way else way)
			house.lurker:PivotTo(toWorld(CFrame.lookAlong(Vector3.new(x, 0, 0), Vector3.new(if isBack then -1 else 1, 0, 0))))
		end
		for _, pile in piles do
			local count = left[pile]
			pile.idleFor = if count then 0 else pile.idleFor + dt
			if count then
				showPile(pile, count)
			elseif pile.idleFor >= REFILL_SECONDS then
				showPile(pile, #pile.pile.coins)
			end
		end

		if course then
			if course.moving then
				course.moving.CFrame = toWorld(CFrame.new(ObbyCourse.MOVING_X, -0.7, platformZ))
			end
			if course.laser then
				course.laser.Transparency = 0.17 + 0.09 * math.sin(clock * 8)
			end
			if course.spinner then
				course.spinner.CFrame = toWorld(spinnerHome * CFrame.Angles(0, clock * 2.2, 0))
			end
			if course.crown then
				course.crown.CFrame = toWorld(
					CFrame.new(ObbyCourse.CROWN_X, ObbyCourse.CROWN_Y + 3 + math.sin(clock * 3) * 0.45, 0) * CFrame.Angles(0, clock * 1.8, 0)
				)
			end
		end
	end

	return {
		position = center.Position,
		step = step,
		destroy = function()
			model:Destroy()
		end,
	}
end

return GameMiniature
