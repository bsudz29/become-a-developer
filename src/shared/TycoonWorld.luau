--!strict

-- The tycoon's factory and lawn, shared by the PC preview, the pictures, and the game players try themselves.
-- The ground is Y = 0. It starts at the origin and runs along +X, with the factory at the back (-Z).
-- Everything a player can buy is an item with a button. TycoonBelt moves the bricks.

local GameTypes = require(script.Parent.GameTypes)
local Placements = require(script.Parent.Placements)
local Themes = require(script.Parent.Themes)
local decorate = require(script.Parent.ThemeDetails)
local makePart = require(script.Parent.MakePart)

type Look = { part: BasePart, transparency: number, isSolid: boolean }
export type Item = {
	id: string,
	name: string,
	price: number,
	button: Part,
	spot: Vector3, -- of the button
	looks: { Look },
}
export type Dropper = { id: string, x: number, value: number, interval: number, color: Color3, isGem: boolean }
export type World = {
	items: { Item }, -- in the order they're offered
	droppers: { Dropper },
	upgraderX: number?,
	hasFastBelt: boolean,
	hasAutoCollector: boolean,
	collectSpot: Vector3,
	collectPad: Part,
	doublePad: Part?, -- the Double Cash extra
	starterBag: Model?, -- the Starter Cash extra
}

local LENGTH = 56
local HALF_DEPTH = 17
local FACTORY_X0, FACTORY_X1 = 6, 42
local FRONT_Z, BACK_Z = 4, -16
local DOOR_X0, DOOR_X1 = 20, 28
local BELT_X0, BELT_X1 = 10.5, 39.5
local BELT_Z = -8
local BELT_TOP = 1.2
local DECK_Y = 8

local GOLD = Color3.fromRGB(245, 196, 48)
local WHITE = Color3.fromRGB(240, 242, 245)
local DARK = Color3.fromRGB(52, 56, 64)
local GREY = Color3.fromRGB(128, 134, 144)
local GREEN = Color3.fromRGB(82, 196, 104)
local GEM = Color3.fromRGB(206, 72, 214)
local CYAN = Color3.fromRGB(64, 200, 240)
local RED = Color3.fromRGB(232, 48, 48)
local BRICK = Color3.fromRGB(214, 96, 58)

-- Base items have no update. Everything else shows up once its update is built.
type ItemInfo = { id: string, name: string, price: number, spot: Vector3, isBase: boolean? }
local ITEMS: { ItemInfo } = {
	{ id = "dropper", name = "Dropper", price = 0, spot = Vector3.new(35, 0, -2.5), isBase = true },
	{ id = "fence", name = "Fence", price = 20, spot = Vector3.new(27, 0, 11), isBase = true },
	{ id = "second_dropper", name = "Second Dropper", price = 30, spot = Vector3.new(28.5, 0, -2.5) },
	{ id = "flag", name = "Flag", price = 40, spot = Vector3.new(10, 0, 10.5), isBase = true },
	{ id = "brick_upgrader", name = "Brick Upgrader", price = 60, spot = Vector3.new(20, 0, -2.5) },
	{ id = "fast_belt", name = "Faster Belt", price = 100, spot = Vector3.new(14, 0, -2.5) },
	{ id = "factory_walls", name = "Factory Walls", price = 150, spot = Vector3.new(31, 0, 8) },
	{ id = "gem_dropper", name = "Gem Dropper", price = 250, spot = Vector3.new(24, 0, -2.5) },
	{ id = "auto_collector", name = "Auto Collector", price = 350, spot = Vector3.new(12, 0, 1) },
	{ id = "laser_door", name = "Laser Door", price = 450, spot = Vector3.new(17.5, 0, 7) },
	{ id = "second_floor", name = "Second Floor", price = 700, spot = Vector3.new(40, 0, 8) },
	{ id = "golden_statue", name = "Golden Statue", price = 1200, spot = Vector3.new(33, 0, 8) },
}

local TycoonWorld = {
	LENGTH = LENGTH,
	HALF_DEPTH = HALF_DEPTH,
	BELT_X0 = BELT_X0,
	BELT_X1 = BELT_X1,
	BELT_Z = BELT_Z,
	BELT_TOP = BELT_TOP,
	DECK_Y = DECK_Y,
	SPAWN_SPOT = Vector3.new(4, 0, 8),
	BUTTON_RADIUS = 2.1,
	COLLECT_RADIUS = 2.8,
	DOUBLE_SPOT = Vector3.new(21, 0, 12.5),
	BAG_SPOT = Vector3.new(8.5, 0, 6.5),
}

-- Where to walk to get from one spot to another: through the door if one is inside and the other isn't.
function TycoonWorld.GetWay(from: Vector3, to: Vector3): { Vector3 }
	local way: { Vector3 } = {}
	local isInside, goesInside = from.Z < FRONT_Z, to.Z < FRONT_Z
	if isInside ~= goesInside then
		local door = (DOOR_X0 + DOOR_X1) / 2
		local step = if goesInside then -2 else 2
		table.insert(way, Vector3.new(door, 0, FRONT_Z - step))
		table.insert(way, Vector3.new(door, 0, FRONT_Z + step))
	end
	table.insert(way, to)
	return way
end

-- Shows or hides something that can be bought. Only worlds players walk in have solid parts.
function TycoonWorld.SetBought(item: Item, isBought: boolean)
	for _, look in item.looks do
		look.part.Transparency = if isBought then look.transparency else 1
		look.part.CanCollide = isBought and look.isSolid
	end
end

function TycoonWorld.ShowButton(item: Item, isShown: boolean)
	item.button.Transparency = if isShown then 0 else 1
end

-- Builds the whole factory as if everything was already bought, with the buttons hidden.
-- Things are solid only when `origin` is given, for a world players walk around in.
function TycoonWorld.Build(parent: Instance, picks: GameTypes.Picks, layout: Placements.Layout, theme: Themes.Theme, origin: CFrame?): World
	local base = origin or CFrame.identity
	local isWalkable = origin ~= nil
	local wood, wall, trim = theme.wood, theme.platforms[2] or theme.platforms[1], theme.trim
	local target: Instance = parent
	local looks: { Look }? = nil

	local function has(id: string): boolean
		return GameTypes.HasFeature(picks, id)
	end
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	-- Anything made while `looks` is set belongs to the item being built.
	local function keep(part: Part, isSolid: boolean?)
		part.CanCollide = isSolid == true and isWalkable
		if looks then
			table.insert(looks, { part = part, transparency = part.Transparency, isSolid = isSolid == true and isWalkable })
		end
	end
	local function block(name: string, size: Vector3, place: CFrame, color: Color3, material: Enum.Material?, isSolid: boolean?, transparency: number?): Part
		local part = makePart(target, name, size, place, color, material)
		part.Transparency = transparency or 0
		keep(part, isSolid)
		return part
	end
	local function disc(name: string, width: number, height: number, place: CFrame, color: Color3, material: Enum.Material?, isSolid: boolean?, transparency: number?): Part
		local part = makePart(target, name, Vector3.new(height, width, width), place * CFrame.Angles(0, 0, math.pi / 2), color, material)
		part.Shape = Enum.PartType.Cylinder
		part.Transparency = transparency or 0
		keep(part, isSolid)
		return part
	end
	local function ball(size: Vector3, place: CFrame, color: Color3)
		local part = block("Ball", size, place, color)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	local function tree(x: number, z: number, size: number)
		block("Trunk", Vector3.new(0.9, 3 * size, 0.9), at(x, 1.5 * size, z), wood.color, wood.material)
		ball(Vector3.new(4.2, 3.6, 4.2) * size, at(x, 4.1 * size, z), theme.leaves[1])
		ball(Vector3.new(2.8, 2.5, 2.8) * size, at(x + 0.6, 5.6 * size, z + 0.3), theme.leaves[2])
	end

	local collectSpot = Vector3.new(8.5, 0, -2)
	local world: World = {
		items = {},
		droppers = {},
		upgraderX = nil,
		hasFastBelt = has("fast_belt"),
		hasAutoCollector = has("auto_collector"),
		collectSpot = collectSpot,
		collectPad = nil :: any,
	}

	-- The lot
	local ground = block("Ground", Vector3.new(LENGTH, 1.6, HALF_DEPTH * 2), at(LENGTH / 2, -0.8, 0), theme.zones[1].color, theme.zones[1].material, true)
	ground.Reflectance = theme.shine or 0
	decorate(parent, theme, at(LENGTH / 2, 0, 0), LENGTH, HALF_DEPTH * 2)
	block("Dirt", Vector3.new(LENGTH - 3, 2.4, HALF_DEPTH * 2 - 3), at(LENGTH / 2, -2.8, 0), theme.dirt.color, theme.dirt.material)
	local middleX, middleZ = (FACTORY_X0 + FACTORY_X1) / 2, (FRONT_Z + BACK_Z) / 2
	block("FactoryFloor", Vector3.new(FACTORY_X1 - FACTORY_X0, 0.2, FRONT_Z - BACK_Z), at(middleX, 0, middleZ), Color3.fromRGB(176, 180, 186), Enum.Material.Concrete, true)
	block("Path", Vector3.new(DOOR_X1 - DOOR_X0 - 2, 0.16, 8), at((DOOR_X0 + DOOR_X1) / 2, 0, FRONT_Z + 4), Color3.fromRGB(196, 198, 202), Enum.Material.Concrete)
	tree(2.8, -12, 1)
	tree(53.4, 13.5, 0.9)
	if not has("second_floor") then
		tree(49, -10, 1.15)
	end

	-- The belt and collector are there from the start.
	local beltLength = BELT_X1 - BELT_X0
	local beltX = (BELT_X0 + BELT_X1) / 2
	block("Belt", Vector3.new(beltLength, 0.4, 3.2), at(beltX, BELT_TOP - 0.2, BELT_Z), DARK, nil, true)
	for _, side in { -1, 1 } do
		block("BeltEdge", Vector3.new(beltLength + 0.4, 0.7, 0.35), at(beltX, BELT_TOP - 0.15, BELT_Z + side * 1.75), GREY, Enum.Material.Metal, true)
	end
	for x = BELT_X0 + 2, BELT_X1, 6.25 do
		block("BeltLeg", Vector3.new(0.5, BELT_TOP - 0.4, 3), at(x, (BELT_TOP - 0.4) / 2, BELT_Z), GREY, Enum.Material.Metal)
	end
	block("Collector", Vector3.new(4, 3.8, 5), at(8.5, 1.9, BELT_Z), GREEN, nil, true)
	block("CollectorTop", Vector3.new(4.4, 0.4, 5.4), at(8.5, 3.9, BELT_Z), WHITE, nil, true)
	block("CollectorMouth", Vector3.new(0.2, 1.9, 3.2), at(10.48, 1.95, BELT_Z), Color3.fromRGB(28, 30, 34))
	disc("CollectorCoin", 2, 0.35, at(8.5, 5.3, BELT_Z) * CFrame.Angles(math.pi / 2, 0, 0), GOLD)
	disc("CollectPadEdge", 5.4, 0.3, at(collectSpot.X, 0.1, collectSpot.Z), WHITE)
	world.collectPad = disc("CollectPad", 4.6, 0.4, at(collectSpot.X, 0.15, collectSpot.Z), GREEN)

	local function addDropper(id: string, x: number, value: number, interval: number, color: Color3, isGem: boolean)
		table.insert(world.droppers, { id = id, x = x, value = value, interval = interval, color = color, isGem = isGem })
		local body = if isGem then Color3.fromRGB(104, 60, 156) else Color3.fromRGB(64, 118, 190)
		block("DropperBase", Vector3.new(3.4, 5, 3), at(x, 2.5, -12.6), body, nil, true)
		block("DropperBand", Vector3.new(3.5, 0.5, 3.1), at(x, 1, -12.6), GOLD)
		block("DropperTop", Vector3.new(2.6, 1.2, 2.2), at(x, 5.6, -12.6), DARK)
		block("DropperArm", Vector3.new(1.4, 1, 4.6), at(x, 5, -9.3), GREY, Enum.Material.Metal)
		block("DropperSpout", Vector3.new(1.7, 1.3, 1.7), at(x, 4.6, BELT_Z), DARK)
		disc("DropperLight", 0.9, 0.3, at(x, 3.3, -11.05) * CFrame.Angles(math.pi / 2, 0, 0), color, Enum.Material.Neon)
	end

	local BUILDERS: { [string]: () -> () } = {
		dropper = function()
			addDropper("dropper", 35, 3, 1, BRICK, false)
		end,
		fence = function()
			local function rail(x: number, z: number, length: number, isAlongX: boolean)
				for _, y in { 0.9, 1.8 } do
					block("FenceRail", if isAlongX then Vector3.new(length, 0.3, 0.2) else Vector3.new(0.2, 0.3, length), at(x, y, z), wood.color, wood.material, true)
				end
			end
			rail(LENGTH / 2, 16.4, LENGTH - 1, true)
			rail(0.6, 10.2, 12.4, false)
			for x = 0.6, LENGTH, 6.1 do
				block("FencePost", Vector3.new(0.45, 2.4, 0.45), at(x, 1.2, 16.4), wood.color, wood.material, true)
			end
		end,
		second_dropper = function()
			addDropper("second_dropper", 28.5, 3, 1, BRICK, false)
		end,
		flag = function()
			block("FlagFoot", Vector3.new(2, 0.5, 2), at(5, 0.25, 13.5), GREY, Enum.Material.Concrete, true)
			block("FlagPole", Vector3.new(0.3, 10, 0.3), at(5, 5.4, 13.5), WHITE, nil, true)
			ball(Vector3.one * 0.7, at(5, 10.6, 13.5), GOLD)
			block("FlagCloth", Vector3.new(4, 2.4, 0.15), at(7.1, 9, 13.5), trim)
			block("FlagStripe", Vector3.new(4, 0.6, 0.17), at(7.1, 9, 13.5), WHITE)
		end,
		brick_upgrader = function()
			local x = Placements.Get(layout, "brick_upgrader").position.X
			world.upgraderX = x
			for _, side in { -1, 1 } do
				block("UpgraderPost", Vector3.new(1.3, 4.6, 0.8), at(x, 2.3, BELT_Z + side * 2.4), DARK, nil, true)
				block("UpgraderStrip", Vector3.new(0.3, 3.4, 0.9), at(x, 2.4, BELT_Z + side * 2.4), CYAN, Enum.Material.Neon)
			end
			block("UpgraderTop", Vector3.new(1.5, 1, 5.8), at(x, 5, BELT_Z), DARK)
			block("UpgraderGlow", Vector3.new(0.15, 3.3, 4), at(x, 2.9, BELT_Z), CYAN, Enum.Material.Neon, false, 0.6)
			-- An arrow pointing up, toward the lawn.
			block("UpgraderArrow", Vector3.new(0.3, 1, 0.1), at(x, 5, BELT_Z + 2.95), WHITE)
			for _, side in { -1, 1 } do
				block("UpgraderArrow", Vector3.new(0.3, 0.7, 0.1), at(x + side * 0.2, 5.25, BELT_Z + 2.95) * CFrame.Angles(0, 0, side * 0.75), WHITE)
			end
		end,
		fast_belt = function()
			for x = BELT_X0 + 2, BELT_X1 - 1, 3.1 do
				for _, side in { -1, 1 } do
					block("BeltArrow", Vector3.new(0.35, 0.06, 1.3), at(x, BELT_TOP + 0.02, BELT_Z + side * 0.42) * CFrame.Angles(0, side * -0.75, 0), GOLD, Enum.Material.Neon)
				end
			end
			block("Motor", Vector3.new(1.8, 2, 3.4), at(BELT_X1 + 0.9, 1, BELT_Z), Color3.fromRGB(226, 132, 40), nil, true)
			disc("MotorWheel", 1.5, 0.4, at(BELT_X1 + 0.9, 1.1, BELT_Z + 1.85) * CFrame.Angles(math.pi / 2, 0, 0), DARK)
		end,
		factory_walls = function()
			local material = theme.platformMaterial
			local function panel(x: number, y: number, z: number, size: Vector3)
				block("Wall", size, at(x, y, z), wall, material, true)
			end
			-- Tall at the back and low in front, so the machines can be seen.
			panel(middleX, 4.75, BACK_Z, Vector3.new(FACTORY_X1 - FACTORY_X0 + 0.8, 9.5, 0.8))
			for _, x in { FACTORY_X0, FACTORY_X1 } do
				panel(x, 4.75, -12, Vector3.new(0.8, 9.5, 7.2))
				panel(x, 1.4, -2.2, Vector3.new(0.8, 2.8, 12.4))
			end
			for _, span in { { FACTORY_X0, DOOR_X0 }, { DOOR_X1, FACTORY_X1 } } do
				panel((span[1] + span[2]) / 2, 1.4, FRONT_Z, Vector3.new(span[2] - span[1], 2.8, 0.8))
				block("WallCap", Vector3.new(span[2] - span[1], 0.3, 1.1), at((span[1] + span[2]) / 2, 2.95, FRONT_Z), trim)
			end
			block("WallCap", Vector3.new(FACTORY_X1 - FACTORY_X0 + 1.2, 0.4, 1.2), at(middleX, 9.7, BACK_Z), trim)
			for x = 11, 38, 9 do
				block("Window", Vector3.new(5, 3, 0.2), at(x, 7, BACK_Z + 0.42), Color3.fromRGB(168, 214, 236))
				block("WindowBar", Vector3.new(0.25, 3, 0.3), at(x, 7, BACK_Z + 0.45), WHITE)
				block("WindowBar", Vector3.new(5, 0.25, 0.3), at(x, 7, BACK_Z + 0.45), WHITE)
			end
			for _, x in { DOOR_X0, DOOR_X1 } do
				block("DoorPost", Vector3.new(1, 7.4, 1.2), at(x, 3.7, FRONT_Z), trim, nil, true)
			end
			block("DoorTop", Vector3.new(DOOR_X1 - DOOR_X0 + 1, 1.2, 1.2), at((DOOR_X0 + DOOR_X1) / 2, 7.9, FRONT_Z), trim)
		end,
		gem_dropper = function()
			addDropper("gem_dropper", 22, 15, 2, GEM, true)
			block("DropperGem", Vector3.new(1.2, 1.8, 1.2), at(22, 7.3, -12.6) * CFrame.Angles(0.4, 0.6, 0.4), GEM, Enum.Material.Neon)
		end,
		auto_collector = function()
			disc("Tank", 3, 5.6, at(8.5, 2.9, -13.2), Color3.fromRGB(190, 220, 232), Enum.Material.Glass, true, 0.55)
			disc("TankCash", 2.6, 3.6, at(8.5, 1.9, -13.2), GOLD)
			disc("TankLid", 3.3, 0.5, at(8.5, 5.9, -13.2), DARK)
			block("TankPipe", Vector3.new(0.8, 0.8, 2.6), at(8.5, 4.9, -11.2), GREY, Enum.Material.Metal)
			block("TankPipe", Vector3.new(0.8, 1.4, 0.8), at(8.5, 4.6, -9.9), GREY, Enum.Material.Metal)
		end,
		laser_door = function()
			local width = DOOR_X1 - DOOR_X0 - 1
			for y = 1, 6.5, 1.1 do
				block("Laser", Vector3.new(width, 0.16, 0.16), at((DOOR_X0 + DOOR_X1) / 2, y, FRONT_Z), RED, Enum.Material.Neon)
			end
			block("LaserGlow", Vector3.new(width, 6.9, 0.08), at((DOOR_X0 + DOOR_X1) / 2, 3.5, FRONT_Z), RED, Enum.Material.Neon, false, 0.82)
			for _, x in { DOOR_X0, DOOR_X1 } do
				block("LaserBox", Vector3.new(0.5, 6.4, 0.5), at(x, 3.7, FRONT_Z + 0.75), DARK)
			end
		end,
		second_floor = function()
			local deckX, deckZ = 48.5, -7
			block("Deck", Vector3.new(11, 0.8, 17), at(deckX, DECK_Y - 0.4, deckZ), wall, theme.platformMaterial, true)
			for _, x in { 43.8, 53.2 } do
				for _, z in { -14.8, 0.8 } do
					block("DeckPost", Vector3.new(0.9, DECK_Y - 0.8, 0.9), at(x, (DECK_Y - 0.8) / 2, z), trim, nil, true)
				end
			end
			for step = 1, 16 do
				block("Stair", Vector3.new(4.4, 0.5, 1), at(49.6, step * 0.5 - 0.25, 15 - step * 0.85), wood.color, wood.material, true)
			end
			for _, rail in { { 43.1, deckZ, 0.25, 17 }, { 53.9, deckZ, 0.25, 17 }, { deckX, -15.4, 11, 0.25 }, { 45.1, 1.4, 4, 0.25 }, { 53, 1.4, 2, 0.25 } } do
				block("DeckRail", Vector3.new(rail[3], 0.3, rail[4]), at(rail[1], DECK_Y + 2, rail[2]), WHITE, nil, true)
				block("DeckGlass", Vector3.new(math.max(0.1, rail[3] - 0.15), 1.9, math.max(0.1, rail[4] - 0.15)), at(rail[1], DECK_Y + 0.95, rail[2]), Color3.fromRGB(190, 224, 238), Enum.Material.Glass, true, 0.6)
			end
			local sofa = Color3.fromRGB(226, 84, 76)
			block("SofaSeat", Vector3.new(2.2, 1, 5), at(45, DECK_Y + 0.5, -4.5), sofa, nil, true)
			block("SofaBack", Vector3.new(0.8, 2.2, 5), at(43.9, DECK_Y + 1.1, -4.5), sofa, nil, true)
			block("Table", Vector3.new(1.8, 0.7, 2.6), at(47.9, DECK_Y + 0.35, -4.5), wood.color, wood.material, true)
		end,
		golden_statue = function()
			local spot = Placements.Get(layout, "golden_statue").position
			local function gold(name: string, size: Vector3, x: number, y: number)
				block(name, size, at(spot.X + x, spot.Y + y, spot.Z), GOLD, Enum.Material.Metal)
			end
			block("StatueBase", Vector3.new(3.6, 1.4, 3.2), at(spot.X, spot.Y + 0.7, spot.Z), WHITE, Enum.Material.Marble, true)
			for _, side in { -1, 1 } do
				gold("StatueLeg", Vector3.new(0.85, 2, 0.9), side * 0.47, 2.4)
			end
			gold("StatueBody", Vector3.new(1.9, 2, 1), 0, 4.4)
			gold("StatueHead", Vector3.new(1.2, 1.2, 1.2), 0, 6.05)
			gold("StatueArm", Vector3.new(0.8, 2, 0.9), -1.4, 4.4)
			gold("StatueArm", Vector3.new(0.8, 2.2, 0.9), 1.4, 6)
			block("StatueGem", Vector3.new(1, 1.4, 1), at(spot.X + 1.4, spot.Y + 7.9, spot.Z) * CFrame.Angles(0.35, 0.5, 0.35), CYAN, Enum.Material.Neon)
		end,
	}

	for _, info in ITEMS do
		if info.isBase or has(info.id) then
			local model = Instance.new("Model")
			model.Name = info.id
			local made: { Look } = {}
			target, looks = model, made
			BUILDERS[info.id]()
			target, looks = parent, nil
			model.Parent = parent
			local button = disc("Button", 3.6, 0.35, at(info.spot.X, 0.25, info.spot.Z), GREEN, Enum.Material.Neon)
			button.Transparency = 1
			table.insert(world.items, { id = info.id, name = info.name, price = info.price, button = button, spot = info.spot, looks = made })
		end
	end

	-- Extras the owner can switch on
	if has("double_cash") then
		local spot = TycoonWorld.DOUBLE_SPOT
		disc("DoublePadEdge", 5, 0.3, at(spot.X, 0.1, spot.Z), WHITE)
		world.doublePad = disc("DoublePad", 4.2, 0.4, at(spot.X, 0.15, spot.Z), GOLD, Enum.Material.Neon)
	end
	if has("starter_cash") then
		local spot = TycoonWorld.BAG_SPOT
		local bag = Instance.new("Model")
		bag.Name = "StarterBag"
		target = bag
		local cloth = Color3.fromRGB(196, 158, 104)
		ball(Vector3.new(2.6, 2.4, 2.4), at(spot.X, 1.15, spot.Z), cloth)
		ball(Vector3.new(1.3, 1.1, 1.2), at(spot.X, 2.5, spot.Z), cloth)
		block("BagTie", Vector3.new(1, 0.3, 1), at(spot.X, 2.25, spot.Z), Color3.fromRGB(132, 88, 48))
		disc("BagCoin", 1.3, 0.2, at(spot.X, 1.2, spot.Z + 1.15) * CFrame.Angles(math.pi / 2, 0, 0), GOLD)
		target = parent
		bag.Parent = parent
		world.starterBag = bag
	end
	return world
end

return TycoonWorld
