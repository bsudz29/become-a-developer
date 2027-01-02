--!strict

-- The simulator's islands, shared by the PC preview, the update pictures, and the game players try themselves.
-- Their ground is Y = 0. The first island starts at the origin and runs along +X; Placements decides where the
-- others go. Each has a frame at the middle of its near edge, with +X pointing away from the bridge that leads to it.

local GameTypes = require(script.Parent.GameTypes)
local Placements = require(script.Parent.Placements)
local Themes = require(script.Parent.Themes)
local decorate = require(script.Parent.ThemeDetails)
local makePart = require(script.Parent.MakePart)

export type Pile = {
	coins: { Part }, -- taken from the end first
	hitbox: Part,
	position: Vector3,
	zone: number,
	value: number, -- for each coin
	isDouble: boolean, -- in a 2x Coin Zone, which `value` already counts
}
export type World = {
	piles: { Pile },
	sellPad: Part,
	gates: { [number]: Part }, -- by the zone each one blocks; only in a world players can walk in
	pup: Model?,
	dragon: Model?,
	sellSpot: Vector3,
	golem: Model?,
	golemHitbox: Part?,
}
type Zone = { value: number, name: string, featureId: string? }

local HALF_DEPTH = 13
local ZONE_LENGTH = 34
local BRIDGE_LENGTH = 24
local SIDE_BRIDGE_X = 24 -- where the side bridges leave the first island
local GOLD = Color3.fromRGB(245, 196, 48)
local WHITE = Color3.fromRGB(240, 242, 245)
local BLACK = Color3.fromRGB(28, 30, 34)
local COIN_ZONE = Color3.fromRGB(150, 74, 230)
local GEM = Color3.fromRGB(206, 72, 214)

-- Each skin colors the ground; see Themes.
local ZONES: { Zone } = {
	{ value = 1, name = "Meadow" },
	{ value = 3, name = "Beach Zone", featureId = "beach_zone" },
	{ value = 8, name = "Lava Zone", featureId = "lava_zone" },
}
local PILE_SPOTS = { Vector3.new(14, 0, -6), Vector3.new(20, 0, 6), Vector3.new(28, 0, -6), Vector3.new(29, 0, 8) }
local GEM_SPOT = Vector3.new(21, 0, -9)
local COIN_OFFSETS = {
	Vector3.new(-1.1, 0.25, -0.6),
	Vector3.new(1.1, 0.25, -0.5),
	Vector3.new(0, 0.25, 1.2),
	Vector3.new(-0.2, 0.75, 0),
	Vector3.new(0.3, 1.25, 0.2),
}

local SimulatorWorld = {
	Zones = ZONES,
	ZONE_LENGTH = ZONE_LENGTH,
	BRIDGE_LENGTH = BRIDGE_LENGTH,
	HALF_DEPTH = HALF_DEPTH,
	PILE_SPOTS = PILE_SPOTS, -- in each zone's frame
	GEM_MULTIPLIER = 5,
	SPAWN_SPOT = Vector3.new(4, 0, 3),
	GOLEM_SPOT = Vector3.new(27, 0, -5), -- in the last zone's frame
}

local FIRST_FRAMES: { [string]: CFrame } = {
	ahead = CFrame.new(ZONE_LENGTH + BRIDGE_LENGTH, 0, 0),
	left = CFrame.new(SIDE_BRIDGE_X, 0, -HALF_DEPTH - BRIDGE_LENGTH) * CFrame.Angles(0, math.pi / 2, 0),
	right = CFrame.new(SIDE_BRIDGE_X, 0, HALF_DEPTH + BRIDGE_LENGTH) * CFrame.Angles(0, -math.pi / 2, 0),
}

-- The zone each zone's bridge leads back to. 0 for the first.
function SimulatorWorld.GetParentZone(layout: Placements.Layout, zone: number): number
	if zone == 3 and Placements.Get(layout, "lava_zone").id == "past" then
		return 2
	end
	return if zone == 1 then 0 else 1
end

function SimulatorWorld.GetZoneFrame(layout: Placements.Layout, zone: number): CFrame
	local featureId = ZONES[zone].featureId
	if not featureId then
		return CFrame.identity
	end
	local spotId = Placements.Get(layout, featureId).id
	return FIRST_FRAMES[spotId] or SimulatorWorld.GetZoneFrame(layout, 2) * FIRST_FRAMES.ahead
end

local function makeBall(parent: Instance, size: Vector3, cframe: CFrame, color: Color3): Part
	local ball = makePart(parent, "Ball", size, cframe, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = ball
	return ball
end

-- Stands upright, unlike Roblox's own cylinders.
local function makeDisc(parent: Instance, name: string, width: number, height: number, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local disc = makePart(parent, name, Vector3.new(height, width, width), cframe * CFrame.Angles(0, 0, math.pi / 2), color, material)
	disc.Shape = Enum.PartType.Cylinder
	return disc
end

-- Creatures stand at their pivot, face its look direction, and never get in the way of clicks.
local function finishCreature(model: Model, parent: Instance, at: CFrame): Model
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.CanQuery = false
		end
	end
	model.WorldPivot = CFrame.identity
	model:PivotTo(at)
	model.Parent = parent
	return model
end

local function makePup(parent: Instance, at: CFrame): Model
	local pup = Instance.new("Model")
	pup.Name = "Pup"
	local fur, dark = Color3.fromRGB(214, 158, 92), Color3.fromRGB(122, 78, 44)
	makePart(pup, "Body", Vector3.new(1.3, 1.1, 1.9), CFrame.new(0, 1.15, 0.2), fur)
	makePart(pup, "Chest", Vector3.new(0.9, 0.8, 0.2), CFrame.new(0, 1.1, -0.8), WHITE)
	makePart(pup, "Head", Vector3.new(1.5, 1.3, 1.2), CFrame.new(0, 2.2, -0.9), fur)
	makePart(pup, "Snout", Vector3.new(0.8, 0.55, 0.5), CFrame.new(0, 1.95, -1.7), WHITE)
	makePart(pup, "Nose", Vector3.new(0.35, 0.25, 0.15), CFrame.new(0, 2.15, -1.98), BLACK)
	makePart(pup, "Collar", Vector3.new(1.35, 0.25, 0.9), CFrame.new(0, 1.62, -0.55), Color3.fromRGB(208, 50, 46))
	makePart(pup, "Tail", Vector3.new(0.3, 1, 0.3), CFrame.new(0, 1.95, 1.25) * CFrame.Angles(0.5, 0, 0), dark)
	for _, side in { -1, 1 } do
		makePart(pup, "Ear", Vector3.new(0.25, 0.95, 0.6), CFrame.new(side * 0.85, 2.3, -0.8) * CFrame.Angles(0, 0, side * 0.2), dark)
		makePart(pup, "Eye", Vector3.new(0.24, 0.34, 0.1), CFrame.new(side * 0.38, 2.38, -1.52), BLACK)
		for _, z in { -0.4, 0.8 } do
			makePart(pup, "Leg", Vector3.new(0.42, 0.7, 0.42), CFrame.new(side * 0.42, 0.35, z), fur)
		end
	end
	return finishCreature(pup, parent, at)
end

local function makeDragon(parent: Instance, at: CFrame): Model
	local dragon = Instance.new("Model")
	dragon.Name = "Dragon"
	local scale, belly, wing = Color3.fromRGB(196, 58, 50), Color3.fromRGB(246, 204, 120), Color3.fromRGB(240, 128, 48)
	-- Flies a little above the ground.
	makePart(dragon, "Body", Vector3.new(1.3, 1.4, 2), CFrame.new(0, 2.6, 0.2), scale)
	makePart(dragon, "Belly", Vector3.new(0.95, 1.1, 0.2), CFrame.new(0, 2.5, -0.86), belly)
	makePart(dragon, "Head", Vector3.new(1.4, 1.2, 1.2), CFrame.new(0, 3.8, -0.9), scale)
	makePart(dragon, "Snout", Vector3.new(0.95, 0.6, 0.6), CFrame.new(0, 3.55, -1.75), scale)
	makePart(dragon, "TailBase", Vector3.new(0.7, 0.7, 1.2), CFrame.new(0, 2.3, 1.6) * CFrame.Angles(0.35, 0, 0), scale)
	makePart(dragon, "TailTip", Vector3.new(0.4, 0.4, 1), CFrame.new(0, 2.05, 2.5), wing)
	for index = 0, 2 do
		makePart(dragon, "Spike", Vector3.new(0.2, 0.5, 0.5), CFrame.new(0, 3.35, -0.3 + index * 0.65) * CFrame.Angles(math.pi / 4, 0, 0), belly)
	end
	for _, side in { -1, 1 } do
		makePart(dragon, "Horn", Vector3.new(0.25, 0.7, 0.25), CFrame.new(side * 0.45, 4.65, -0.65) * CFrame.Angles(0.35, 0, 0), belly)
		makePart(dragon, "Eye", Vector3.new(0.24, 0.36, 0.1), CFrame.new(side * 0.4, 3.98, -1.52), BLACK)
		makePart(dragon, "Wing", Vector3.new(2, 0.15, 1.5), CFrame.new(side * 1.5, 3.35, 0.3) * CFrame.Angles(0, side * -0.2, side * 0.45), wing)
		makePart(dragon, "Foot", Vector3.new(0.45, 0.6, 0.6), CFrame.new(side * 0.4, 1.7, 0.1), scale)
	end
	return finishCreature(dragon, parent, at)
end

local function makeGolem(parent: Instance, at: CFrame): Model
	local golem = Instance.new("Model")
	golem.Name = "CoinGolem"
	local deep = Color3.fromRGB(196, 140, 28)
	local glow = Color3.fromRGB(255, 92, 40)
	makePart(golem, "Torso", Vector3.new(5, 4.2, 3), CFrame.new(0, 5, 0), GOLD, Enum.Material.Metal)
	makePart(golem, "Waist", Vector3.new(3.4, 1.2, 2.4), CFrame.new(0, 2.6, 0), deep, Enum.Material.Metal)
	makePart(golem, "Head", Vector3.new(2.4, 2, 2.2), CFrame.new(0, 8, -0.3), GOLD, Enum.Material.Metal)
	makePart(golem, "Brow", Vector3.new(2.6, 0.5, 0.4), CFrame.new(0, 8.55, -1.45), deep, Enum.Material.Metal)
	makePart(golem, "Mouth", Vector3.new(1.3, 0.25, 0.1), CFrame.new(0, 7.4, -1.42), glow, Enum.Material.Neon)
	local core = makePart(golem, "Core", Vector3.new(0.4, 2, 2), CFrame.new(0, 5.2, -1.5) * CFrame.Angles(0, math.pi / 2, 0), glow, Enum.Material.Neon)
	core.Shape = Enum.PartType.Cylinder
	for _, side in { -1, 1 } do
		makePart(golem, "Eye", Vector3.new(0.5, 0.35, 0.1), CFrame.new(side * 0.6, 8.05, -1.42), glow, Enum.Material.Neon)
		makePart(golem, "Shoulder", Vector3.new(2, 1.9, 2.4), CFrame.new(side * 3.3, 6.4, 0), deep, Enum.Material.Metal)
		makePart(golem, "Arm", Vector3.new(1.4, 3, 1.5), CFrame.new(side * 3.5, 4.1, 0), GOLD, Enum.Material.Metal)
		makePart(golem, "Fist", Vector3.new(2, 1.7, 2), CFrame.new(side * 3.5, 2, -0.2), deep, Enum.Material.Metal)
		makePart(golem, "Leg", Vector3.new(1.6, 2.2, 1.9), CFrame.new(side * 1.2, 1.1, 0), GOLD, Enum.Material.Metal)
	end
	return finishCreature(golem, parent, at)
end

-- Builds the islands with every update the player has chosen. The ground is solid only when `origin` is given,
-- for a world players walk around in. That world also has gates on the bridges.
function SimulatorWorld.Build(parent: Instance, picks: GameTypes.Picks, layout: Placements.Layout, theme: Themes.Theme, origin: CFrame?): World
	local wood, darkLeaves, lightLeaves = theme.wood, theme.leaves[1], theme.leaves[2]
	local base = origin or CFrame.identity
	local solid = origin ~= nil

	local function has(id: string): boolean
		return GameTypes.HasFeature(picks, id)
	end
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local function inZone(zone: number, x: number, y: number, z: number): CFrame
		return base * SimulatorWorld.GetZoneFrame(layout, zone) * CFrame.new(x, y, z)
	end
	local function block(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
		return makePart(parent, name, size, cframe, color, material)
	end
	local function tree(x: number, z: number, size: number)
		block("Trunk", Vector3.new(0.9, 3 * size, 0.9), at(x, 1.5 * size, z), wood.color, wood.material)
		makeBall(parent, Vector3.new(4.4, 3.8, 4.4) * size, at(x, 4.2 * size, z), darkLeaves)
		makeBall(parent, Vector3.new(3, 2.6, 3) * size, at(x + 0.8, 5.8 * size, z + 0.3), lightLeaves)
	end
	local function palm(x: number, z: number)
		block("Trunk", Vector3.new(0.7, 6, 0.7), inZone(2, x, 3, z) * CFrame.Angles(0, 0, 0.12), wood.color, wood.material)
		for index = 0, 5 do
			block(
				"Leaf",
				Vector3.new(3.4, 0.2, 1),
				inZone(2, x - 0.35, 6, z) * CFrame.Angles(0, index * math.pi / 3, 0) * CFrame.Angles(0, 0, -0.35) * CFrame.new(1.6, 0, 0),
				if theme.id == Themes.DEFAULT then Color3.fromRGB(70, 158, 72) else lightLeaves
			)
		end
	end

	local world: World = {
		piles = {},
		sellPad = nil :: any,
		sellSpot = Placements.Get(layout, "golden_sell_pad").position,
		gates = {},
	}

	local function addPile(spot: Vector3, zone: number, isGem: boolean, isDouble: boolean)
		local position = SimulatorWorld.GetZoneFrame(layout, zone) * spot
		local pieces: { Part } = {}
		for index, offset in COIN_OFFSETS do
			local place = position + offset
			if isGem then
				local gem = block(
					"Gem",
					Vector3.new(0.9, 1.7, 0.9),
					at(place.X, place.Y + 0.5, place.Z) * CFrame.Angles(0.35, index * 1.3, 0.35),
					GEM,
					Enum.Material.Neon
				)
				gem.CanQuery = false
				table.insert(pieces, gem)
			else
				local coin = makeDisc(parent, "Coin", 2.1, 0.45, at(place.X, place.Y, place.Z), GOLD)
				coin.CanQuery = false
				table.insert(pieces, coin)
			end
		end
		local hitbox = block("Hitbox", Vector3.new(5, 3.4, 5), at(position.X, 1.7, position.Z), GOLD)
		hitbox.Transparency = 1
		table.insert(world.piles, {
			coins = pieces,
			hitbox = hitbox,
			position = position,
			zone = zone,
			value = ZONES[zone].value * (if isGem then SimulatorWorld.GEM_MULTIPLIER elseif isDouble then 2 else 1),
			isDouble = isDouble,
		})
	end

	-- A ring around the pile with a "2x" board above it, turned to face the path and readable from both sides.
	local function makeCoinZone(position: Vector3)
		makeDisc(parent, "CoinZoneEdge", 8.4, 0.1, at(position.X, 0.05, position.Z), WHITE)
		makeDisc(parent, "CoinZone", 7.8, 0.14, at(position.X, 0.07, position.Z), COIN_ZONE)
		local sign = at(position.X, 5, position.Z) * CFrame.Angles(0, -math.pi / 4, 0)
		block("CoinZoneSign", Vector3.new(4.6, 3.3, 0.3), sign, COIN_ZONE).CanQuery = false
		for _, face in { sign, sign * CFrame.Angles(0, math.pi, 0) } do
			local function stroke(x: number, y: number, width: number, height: number, turn: number)
				block("CoinZoneText", Vector3.new(width, height, 0.1), face * CFrame.new(x, y, 0.18) * CFrame.Angles(0, 0, turn), WHITE).CanQuery = false
			end
			for _, y in { -1, 0, 1 } do
				stroke(-0.95, y, 1.3, 0.35, 0)
			end
			stroke(-0.48, 0.5, 0.35, 1, 0)
			stroke(-1.42, -0.5, 0.35, 1, 0)
			stroke(1, -0.4, 1.8, 0.35, math.pi / 4)
			stroke(1, -0.4, 1.8, 0.35, -math.pi / 4)
		end
	end

	for index, zone in ZONES do
		if zone.featureId and not has(zone.featureId) then
			continue
		end
		local middle = ZONE_LENGTH / 2
		local ground = block("Ground", Vector3.new(ZONE_LENGTH, 1.6, HALF_DEPTH * 2), inZone(index, middle, -0.8, 0), theme.zones[index].color, theme.zones[index].material)
		ground.CanCollide = solid
		ground.Reflectance = theme.shine or 0
		decorate(parent, theme, inZone(index, middle, 0, 0), ZONE_LENGTH, HALF_DEPTH * 2)
		block("Dirt", Vector3.new(ZONE_LENGTH - 3, 2.4, HALF_DEPTH * 2 - 3), inZone(index, middle, -2.8, 0), theme.dirt.color, theme.dirt.material)
		if index > 1 then
			local isClassic = theme.id == Themes.DEFAULT
			local bridge = block("Bridge", Vector3.new(BRIDGE_LENGTH, 0.6, 7), inZone(index, -BRIDGE_LENGTH / 2, -0.32, 0), if isClassic then Color3.fromRGB(164, 118, 74) else wood.color:Lerp(Color3.new(1, 1, 1), 0.15), if isClassic then Enum.Material.WoodPlanks else wood.material)
			bridge.CanCollide = solid
			for _, z in { -3.4, 3.4 } do
				block("Rail", Vector3.new(BRIDGE_LENGTH, 0.3, 0.3), inZone(index, -BRIDGE_LENGTH / 2, 1.7, z), wood.color, wood.material)
				for x = -BRIDGE_LENGTH, 0, 6 do
					block("Post", Vector3.new(0.4, 2, 0.4), inZone(index, x, 0.9, z), wood.color, wood.material)
				end
			end
			if solid then
				local gate = block("Gate", Vector3.new(1, 9, 9), inZone(index, 8 - BRIDGE_LENGTH, 4.5, 0), Color3.fromRGB(206, 62, 56), Enum.Material.ForceField)
				gate.Transparency = 0.35
				gate.CanCollide = true
				world.gates[index] = gate
			end
		end
		for spotIndex, spot in PILE_SPOTS do
			-- The boss needs the far end of the last island.
			if index < 3 or spotIndex <= 2 then
				local isDouble = spotIndex == 1 and has("coin_zone")
				addPile(spot, index, false, isDouble)
				if isDouble then
					makeCoinZone(SimulatorWorld.GetZoneFrame(layout, index) * spot)
				end
			end
		end
		if has("lucky_gems") then
			addPile(GEM_SPOT, index, true, false)
		end
	end

	local sell = world.sellSpot
	local golden = has("golden_sell_pad")
	makeDisc(parent, "SellPadEdge", 8, 0.3, at(sell.X, 0.12, sell.Z), if golden then WHITE else Color3.fromRGB(44, 96, 60))
	world.sellPad = makeDisc(
		parent,
		"SellPad",
		7,
		0.4,
		at(sell.X, 0.2, sell.Z),
		if golden then GOLD else Color3.fromRGB(82, 196, 104)
	)
	if golden then
		for _, x in { -3.6, 3.6 } do
			makeDisc(parent, "Pillar", 0.9, 5, at(sell.X + x, 2.5, sell.Z - 3), GOLD, Enum.Material.Metal)
			makeBall(parent, Vector3.one * 1.5, at(sell.X + x, 5.5, sell.Z - 3), WHITE)
		end
	end
	tree(31, -11, 1)
	tree(14, -11.5, 1.15)
	-- The bush steps aside for a bridge on that side.
	local rightBridge = (has("beach_zone") and Placements.Get(layout, "beach_zone").id == "right")
		or (has("lava_zone") and Placements.Get(layout, "lava_zone").id == "right")
	local bushX = if rightBridge then 30.5 else 24
	makeBall(parent, Vector3.new(3.4, 2.4, 2.8), at(bushX, 0.6, 11.3), darkLeaves)
	makeBall(parent, Vector3.new(2.2, 1.7, 2), at(bushX + 2, 0.4, 11.8), lightLeaves)

	if has("big_backpack") then
		local red, navy = Color3.fromRGB(206, 62, 56), Color3.fromRGB(44, 62, 104)
		block("Stand", Vector3.new(4, 1, 3), at(12, 0.5, 10.5), wood.color, if wood.material == Enum.Material.Wood then Enum.Material.WoodPlanks else wood.material)
		block("Backpack", Vector3.new(2.8, 3.4, 1.5), at(12, 2.7, 10.5), red)
		block("Flap", Vector3.new(3, 1.2, 1.8), at(12, 4, 10.4), navy)
		block("Pocket", Vector3.new(2, 1.3, 0.6), at(12, 1.95, 9.6), navy)
		block("Buckle", Vector3.new(0.5, 0.7, 0.2), at(12, 3.45, 9.45), GOLD, Enum.Material.Metal)
		block("Handle", Vector3.new(1.2, 0.35, 0.35), at(12, 4.75, 10.5), navy)
	end
	if has("speed_shoes") then
		block("ShoeStand", Vector3.new(4.4, 1, 3.4), at(17.5, 0.5, 11), wood.color, if wood.material == Enum.Material.Wood then Enum.Material.WoodPlanks else wood.material)
		for _, x in { -1, 1 } do
			local cyan = Color3.fromRGB(48, 170, 226)
			block("Sole", Vector3.new(1.4, 0.4, 3), at(17.5 + x, 1.2, 10.8), WHITE)
			block("Toe", Vector3.new(1.3, 0.8, 1.5), at(17.5 + x, 1.8, 10.1), cyan)
			block("Heel", Vector3.new(1.3, 1.7, 1.4), at(17.5 + x, 2.25, 11.5), cyan)
			block("Stripe", Vector3.new(1.4, 0.3, 1), at(17.5 + x, 2.3, 11.4), GOLD)
			block("Tongue", Vector3.new(0.8, 0.8, 0.3), at(17.5 + x, 2.5, 10.7) * CFrame.Angles(0.4, 0, 0), WHITE)
		end
	end
	if has("beach_zone") then
		palm(3, -10)
		palm(31, 11)
		block("UmbrellaPole", Vector3.new(0.3, 5, 0.3), inZone(2, 11, 2.5, 10), WHITE)
		for index = 0, 7 do
			block(
				"Umbrella",
				Vector3.new(3, 0.2, 2.1),
				inZone(2, 11, 5.2, 10) * CFrame.Angles(0, index * math.pi / 4, 0) * CFrame.Angles(0, 0, -0.35) * CFrame.new(1.4, 0, 0),
				if index % 2 == 0 then Color3.fromRGB(226, 72, 62) else WHITE
			)
		end
		block("Towel", Vector3.new(2.4, 0.1, 5), inZone(2, 15, 0.06, 9.5), Color3.fromRGB(64, 150, 214), Enum.Material.Fabric)
		makeBall(parent, Vector3.one * 1.8, inZone(2, 8, 0.9, 7.5), Color3.fromRGB(246, 206, 70))
	end
	if has("lava_zone") then
		local lava = Color3.fromRGB(255, 104, 28)
		makeDisc(parent, "Lava", 7, 0.12, inZone(3, 8, 0.03, 8.5), lava, Enum.Material.Neon)
		makeDisc(parent, "Lava", 5, 0.12, inZone(3, 5, 0.03, -9.5), lava, Enum.Material.Neon)
		makeDisc(parent, "Lava", 6, 0.12, inZone(3, 28, 0.03, 9.5), lava, Enum.Material.Neon)
		for index, spot in { Vector3.new(2, 0, 11), Vector3.new(14, 0, 11.5), Vector3.new(10, 0, -11.5), Vector3.new(32, 0, 4) } do
			block(
				"Rock",
				Vector3.new(2.6, 3 + index, 2.6),
				inZone(3, spot.X, 1, spot.Z) * CFrame.Angles(0.2, index, 0.15),
				Color3.fromRGB(52, 44, 48),
				Enum.Material.Slate
			)
		end
	end
	if has("coin_golem") then
		local spot = SimulatorWorld.GOLEM_SPOT
		-- Faces players as they arrive.
		local place = inZone(3, spot.X, 0, spot.Z) * CFrame.Angles(0, math.pi / 2, 0)
		world.golem = makeGolem(parent, place)
		local hitbox = block("GolemHitbox", Vector3.new(9, 9.5, 4), place * CFrame.new(0, 4.75, 0), GOLD)
		hitbox.Transparency = 1
		hitbox.CanCollide = solid
		world.golemHitbox = hitbox
	end
	if has("pet_pup") or has("starter_pet") then
		world.pup = makePup(parent, at(9, 0, 2) * CFrame.Angles(0, -2.4, 0))
	end
	if has("pet_dragon") then
		world.dragon = makeDragon(parent, at(9, 0, 7) * CFrame.Angles(0, -2.4, 0))
	end
	return world
end

-- Shows the first `count` pieces of a pile.
function SimulatorWorld.ShowPile(pile: Pile, count: number)
	for index, piece in pile.coins do
		piece.Transparency = if index <= count then 0 else 1
	end
end

return SimulatorWorld
