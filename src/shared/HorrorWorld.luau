--!strict

-- The horror house and its yard, shared by the PC preview, the pictures, and the game players try themselves.
-- HorrorPlan has the rooms. Everywhere but the playable game it's a cutaway with low walls and no ceiling.

local GameTypes = require(script.Parent.GameTypes)
local HorrorFigures = require(script.Parent.HorrorFigures)
local HorrorPlan = require(script.Parent.HorrorPlan)
local Placements = require(script.Parent.Placements)
local Themes = require(script.Parent.Themes)
local decorate = require(script.Parent.ThemeDetails)
local makePart = require(script.Parent.MakePart)

export type Lamp = { part: Part, light: PointLight?, spot: Vector3, color: Color3, isFlickering: boolean }
export type World = {
	sections: number,
	endX: number, -- where the exit is
	keys: { Model }, -- at their usual spots
	lamps: { Lamp },
	windows: { Part },
	exitDoor: Model, -- its pivot is the hinge
	exitLight: Part,
	lurker: Model?,
	doll: Model?,
	dollSpot: Vector3,
	ghost: Model?, -- behind the portrait
	portrait: CFrame, -- on the floor below it, facing into the hall
	closets: { Vector3 }, -- empty without the update
	fuseBox: Part?,
	fuseLight: Part?,
	fuseSpot: Vector3,
	bookcase: Model?, -- slides along the wall to open the secret room
	bookcaseSpot: Vector3,
	treasureSpot: Vector3,
	rainSpots: { { place: CFrame, size: Vector3 } }, -- clear of the house and the secret room
}

local HEIGHT = 9
local DOOR_HEIGHT = 7
-- In the cutaway, walls get lower toward the camera.
local CUT_HEIGHTS: { [number]: number } = { [-15] = 4.6, [-3] = 2.6, [3] = 2, [15] = 1 }
local CUT_CROSS = 2

local HOUSE_X, LENGTH = HorrorPlan.HOUSE_X, HorrorPlan.SECTION_LENGTH
local HALL_Z, SIDE_Z, ROOM_Z = HorrorPlan.HALL_Z, HorrorPlan.SIDE_Z, HorrorPlan.ROOM_Z
local DOOR_HALF = HorrorPlan.DOOR_HALF
local SECRET_Z = -9.5 -- the middle of the secret doorway
local SECRET_LENGTH = 9.5

local M = Enum.Material
local rgb = Color3.fromRGB
local NIGHT = rgb(38, 34, 52) -- what every wall is mixed with
local DARK = rgb(34, 30, 36)
local IRON = rgb(70, 72, 80)
local PAPER = rgb(224, 214, 190)
local GOLD = rgb(255, 204, 60)
local FLAME = rgb(255, 190, 96)
local GLASS = rgb(70, 92, 140)
local GREEN = rgb(80, 230, 130)
local RED = rgb(226, 54, 48)

local HorrorWorld = {
	GLASS = GLASS,
	HEIGHT = HEIGHT,
	LAMP_OFF = rgb(52, 46, 44),
	POWER_ON = GREEN,
	POWER_OFF = RED,
}

local function getKeyFrame(spot: Vector3): CFrame
	return CFrame.new(spot + Vector3.new(0, 2.3, 0))
end
HorrorWorld.GetKeyFrame = getKeyFrame

-- The first keys go in these rooms. The playable game hides them somewhere new each time.
function HorrorWorld.GetUsualKeySpots(picks: GameTypes.Picks): { Vector3 }
	local spots: { Vector3 } = {}
	for index, room in { { 1, -1 }, { 2, 1 }, { 3, -1 }, { 4, 1 } } do
		if index <= HorrorPlan.GetKeyCount(picks) then
			table.insert(spots, HorrorPlan.GetKeySpots(room[1], room[2])[1])
		end
	end
	return spots
end

-- Things are solid only when `origin` is given. `isInside` builds full walls and a ceiling, for playing.
function HorrorWorld.Build(parent: Instance, picks: GameTypes.Picks, layout: Placements.Layout, theme: Themes.Theme, origin: CFrame?, isInside: boolean?): World
	local base = origin or CFrame.identity
	local isWalkable = origin ~= nil
	local sections = HorrorPlan.GetSections(picks)
	local endX = HorrorPlan.GetEnd(sections)
	local worldLength = endX + HorrorPlan.GARDEN
	local target: Instance = parent
	local wood = theme.wood

	local function has(id: string): boolean
		return GameTypes.HasFeature(picks, id)
	end
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local function block(name: string, size: Vector3, place: CFrame, color: Color3, material: Enum.Material?, isSolid: boolean?, transparency: number?): Part
		local part = makePart(target, name, size, place, color, material)
		part.Transparency = transparency or 0
		part.CanCollide = isSolid == true and isWalkable
		return part
	end
	local function ball(size: Vector3, place: CFrame, color: Color3, material: Enum.Material?)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = block("Ball", size, place, color, material)
	end
	local function disc(name: string, width: number, height: number, place: CFrame, color: Color3, material: Enum.Material?, isSolid: boolean?): Part
		local part = block(name, Vector3.new(height, width, width), place * CFrame.Angles(0, 0, math.pi / 2), color, material, isSolid)
		part.Shape = Enum.PartType.Cylinder
		return part
	end
	local function paint(index: number, night: number): Color3
		return theme.platforms[(index - 1) % #theme.platforms + 1]:Lerp(NIGHT, night)
	end

	local portrait = Placements.Get(layout, "haunted_portrait").position
	local world: World = {
		sections = sections,
		endX = endX,
		keys = {},
		lamps = {},
		windows = {},
		exitDoor = nil :: any,
		exitLight = nil :: any,
		dollSpot = Placements.Get(layout, "creepy_doll").position,
		portrait = CFrame.lookAlong(Vector3.new(portrait.X, 0, math.sign(portrait.Z) * (HALL_Z - 0.4)), Vector3.new(0, 0, -math.sign(portrait.Z))),
		closets = if has("hiding_closets") then HorrorPlan.GetClosets(sections) else {},
		fuseSpot = Vector3.new(HorrorPlan.GetMiddle(4) + 6.2, 0, 9.5),
		bookcaseSpot = Vector3.new(endX - 1, 0, SECRET_Z),
		treasureSpot = Vector3.new(endX + 6.6, 0, SECRET_Z),
		rainSpots = {
			{ place = CFrame.new(3, 16, 0), size = Vector3.new(5.5, 0.2, 32) },
			{ place = CFrame.new(endX + 6.5, 16, 6), size = Vector3.new(10, 0.2, 20) },
		},
	}

	---- The yard
	local ground = block("Ground", Vector3.new(worldLength, 1.6, HorrorPlan.HALF_DEPTH * 2), at(worldLength / 2, -0.8, 0), theme.zones[1].color:Lerp(NIGHT, 0.35), theme.zones[1].material, true)
	ground.Reflectance = theme.shine or 0
	decorate(parent, theme, at(worldLength / 2, 0, 0), worldLength, HorrorPlan.HALF_DEPTH * 2)
	block("Dirt", Vector3.new(worldLength - 3, 2.4, HorrorPlan.HALF_DEPTH * 2 - 3), at(worldLength / 2, -2.8, 0), theme.dirt.color, theme.dirt.material)
	block("Path", Vector3.new(HOUSE_X, 0.16, 4), at(HOUSE_X / 2, 0, 0), rgb(112, 112, 122), M.Cobblestone)
	block("Path", Vector3.new(HorrorPlan.GARDEN, 0.16, 4), at(endX + HorrorPlan.GARDEN / 2, 0, 0), rgb(112, 112, 122), M.Cobblestone)
	local function deadTree(x: number, z: number, size: number)
		block("Trunk", Vector3.new(0.8, 5 * size, 0.8), at(x, 2.5 * size, z), wood.color, wood.material)
		for index, turn in { 0.3, 2.3, 4.2 } do
			local foot = at(x, (2.6 + index * 0.8) * size, z) * CFrame.Angles(0, turn, 0.75)
			block("Branch", Vector3.new(0.35, 2.6 * size, 0.35), foot * CFrame.new(0, 1.2 * size, 0), wood.color, wood.material)
		end
	end
	deadTree(3, -12.5, 1)
	deadTree(endX + 9.5, 12, 1.1)
	for index, place in { Vector3.new(2.5, 0, 9), Vector3.new(4.6, 0, 12.4), Vector3.new(endX + 4.5, 0, 9.5) } do
		local foot = at(place.X, 0, place.Z) * CFrame.Angles(0, -math.pi / 2, math.rad(index * 7 - 14))
		block("Gravestone", Vector3.new(1.7, 2, 0.5), foot * CFrame.new(0, 1, 0), rgb(138, 142, 150), M.Slate, true)
		block("GravestoneTop", Vector3.new(1.2, 0.5, 0.5), foot * CFrame.new(0, 2.2, 0), rgb(138, 142, 150), M.Slate)
	end

	---- Floors and walls
	local middleX, houseLength = (HOUSE_X + endX) / 2, endX - HOUSE_X
	local floorColor = wood.color:Lerp(NIGHT, 0.15)
	block("HouseFloor", Vector3.new(houseLength, 0.24, SIDE_Z * 2), at(middleX, 0, 0), floorColor, wood.material, true)
	block("HallRug", Vector3.new(houseLength - 3, 0.1, 2.8), at(middleX, 0.13, 0), rgb(122, 34, 44), M.Fabric)
	local thick = 0.6
	local wallMaterial = theme.platformMaterial
	local function wall(x0: number, x1: number, z0: number, z1: number, low: number, high: number, color: Color3)
		block("Wall", Vector3.new(x1 - x0, high - low, z1 - z0), at((x0 + x1) / 2, (low + high) / 2, (z0 + z1) / 2), color, wallMaterial, true)
	end
	-- A wall along X or Z with doorways cut out of it. Each doorway is its middle.
	local function wallAlong(isAlongX: boolean, across: number, from: number, to: number, doors: { number }, height: number, color: Color3)
		local here = from
		local function piece(a: number, b: number, low: number, high: number)
			if b - a < 0.05 then
				return
			elseif isAlongX then
				wall(a, b, across - thick / 2, across + thick / 2, low, high, color)
			else
				wall(across - thick / 2, across + thick / 2, a, b, low, high, color)
			end
		end
		for _, door in doors do
			piece(here, door - DOOR_HALF, 0, height)
			if height > DOOR_HEIGHT then
				piece(door - DOOR_HALF, door + DOOR_HALF, DOOR_HEIGHT, height)
			end
			for _, side in { -1, 1 } do
				local post = door + side * (DOOR_HALF + 0.1)
				local tall = math.min(height + 0.15, DOOR_HEIGHT)
				local size = if isAlongX then Vector3.new(0.35, tall, thick + 0.3) else Vector3.new(thick + 0.3, tall, 0.35)
				block("DoorFrame", size, if isAlongX then at(post, tall / 2, across) else at(across, tall / 2, post), wood.color:Lerp(NIGHT, 0.45), wood.material)
			end
			here = door + DOOR_HALF
		end
		piece(here, to, 0, height)
	end
	local function getHeight(z: number): number
		return if isInside then HEIGHT else CUT_HEIGHTS[z]
	end
	local crossHeight = if isInside then HEIGHT else CUT_CROSS
	local middles: { number } = {}
	for section = 1, sections do
		table.insert(middles, HorrorPlan.GetMiddle(section))
	end
	for _, side in { -1, 1 } do
		wallAlong(true, side * SIDE_Z, HOUSE_X - 0.3, endX + 0.3, {}, getHeight(side * SIDE_Z), paint(1, 0.5))
		wallAlong(true, side * HALL_Z, HOUSE_X, endX, middles, getHeight(side * HALL_Z), paint(2, 0.42))
		for index = 1, sections - 1 do
			local x = HOUSE_X + index * LENGTH
			local near, far = math.min(side * HALL_Z, side * SIDE_Z), math.max(side * HALL_Z, side * SIDE_Z)
			wallAlong(false, x, near, far, { side * ROOM_Z }, crossHeight, paint(index + 2, 0.42))
		end
	end
	wallAlong(false, HOUSE_X, -SIDE_Z, SIDE_Z, { 0 }, if isInside then HEIGHT else CUT_CROSS, paint(1, 0.5))
	wallAlong(false, endX, -SIDE_Z, SIDE_Z, if has("secret_room") then { SECRET_Z, 0 } else { 0 }, if isInside then HEIGHT else CUT_CROSS, paint(1, 0.5))
	if isInside then
		block("Ceiling", Vector3.new(houseLength + 1, 0.5, SIDE_Z * 2 + 1), at(middleX, HEIGHT + 0.25, 0), paint(1, 0.6), wood.material, true)
		-- A pitched roof, for the view from the yard.
		for _, side in { -1, 1 } do
			local slope = math.rad(28)
			local width = (SIDE_Z + 1.6) / math.cos(slope)
			block("Roof", Vector3.new(houseLength + 3, 0.5, width), at(middleX, HEIGHT + 0.5 + math.sin(slope) * width / 2, side * (SIDE_Z + 1.6) / 2) * CFrame.Angles(side * slope, 0, 0), rgb(48, 42, 58), M.WoodPlanks)
		end
		for _, x in { HOUSE_X, endX } do
			for index = 0, 5 do
				local depth = (SIDE_Z - 0.5) * 2 * (1 - (index + 0.5) / 6)
				block("Gable", Vector3.new(0.5, 1.5, depth), at(x, HEIGHT + 0.9 + index * 1.38, 0), paint(1, 0.55), wallMaterial)
			end
			block("AtticWindow", Vector3.new(0.7, 2, 2), at(x, HEIGHT + 3, 0), rgb(255, 196, 92), M.Neon)
		end
	end

	---- Windows, on the walls players can see
	for section = 1, sections do
		for _, side in if isInside then { -1, 1 } else { -1 } do
			local x = HorrorPlan.GetMiddle(section)
			local y, tall = if isInside then 5.4 else 3, if isInside then 3.4 else 2
			for _, face in if isInside then { -1, 1 } else { 1 } do
				local z = side * SIDE_Z - side * face * (thick / 2 + 0.03)
				local pane = block("Window", Vector3.new(3, tall, 0.1), at(x, y, z), GLASS, M.Neon)
				table.insert(world.windows, pane)
				local front = z - side * face * 0.08
				block("WindowBar", Vector3.new(0.2, tall, 0.14), at(x, y, front), DARK)
				block("WindowBar", Vector3.new(3.3, 0.2, 0.14), at(x, y, front), DARK)
				for _, edge in { -1, 1 } do
					block("WindowFrame", Vector3.new(0.3, tall + 0.3, 0.3), at(x + edge * 1.6, y, front), wood.color, wood.material)
					block("WindowFrame", Vector3.new(3.5, 0.3, 0.3), at(x, y + edge * tall / 2, front), wood.color, wood.material)
				end
			end
		end
	end

	---- Lamps
	local function addLamp(spot: Vector3, height: number, isFlickering: boolean)
		local part = block("LampGlow", Vector3.new(0.7, 0.6, 0.7), at(spot.X, height, spot.Z), FLAME, M.Neon)
		block("LampCap", Vector3.new(1.1, 0.18, 1.1), at(spot.X, height + 0.4, spot.Z), DARK, M.Metal)
		if isInside then
			block("LampCord", Vector3.new(0.1, HEIGHT - height - 0.4, 0.1), at(spot.X, (HEIGHT + height + 0.4) / 2, spot.Z), DARK)
		else
			-- Nothing to hang from, so it's a floor lamp.
			block("LampPost", Vector3.new(0.2, height, 0.2), at(spot.X, height / 2, spot.Z), DARK, M.Metal)
		end
		local light: PointLight? = nil
		if isInside then
			local made = Instance.new("PointLight")
			made.Color = FLAME
			made.Range = 15
			made.Brightness = 0.8
			made.Shadows = false
			made.Parent = part
			light = made
		end
		table.insert(world.lamps, { part = part, light = light, spot = spot, color = FLAME, isFlickering = isFlickering })
	end
	-- One lamp for each pair of rooms, so some are always dark.
	local lampHeight = if isInside then 6.9 else 3.3
	for section = 1, sections do
		addLamp(Vector3.new(HorrorPlan.GetMiddle(section), 0, if section % 2 == 0 then ROOM_Z + 2 else -ROOM_Z - 2), lampHeight, false)
		if has("flickering_lights") then
			addLamp(Vector3.new(HorrorPlan.GetMiddle(section) + (if isInside then 0 else 4), 0, if isInside then 0 else -2.3), lampHeight, true)
		end
	end
	for _, z in { -2.9, 2.9 } do
		block("PorchPost", Vector3.new(0.35, 3.2, 0.35), at(5.5, 1.6, z), DARK, M.Metal, true)
		local glow = block("PorchLamp", Vector3.new(0.8, 0.9, 0.8), at(5.5, 3.6, z), FLAME, M.Neon)
		block("PorchCap", Vector3.new(1.1, 0.2, 1.1), at(5.5, 4.15, z), DARK, M.Metal)
		if isInside then
			local light = Instance.new("PointLight")
			light.Color = FLAME
			light.Range = 14
			light.Parent = glow
		end
	end

	---- Furniture. `across` runs along the house from the room's middle, and `deep` runs in from the hall.
	type Place = (across: number, y: number, deep: number) -> CFrame
	local function shelf(place: Place, across: number, deep: number, width: number, height: number, name: string)
		block(name, Vector3.new(width, height, 1.4), place(across, height / 2, deep), wood.color:Lerp(NIGHT, 0.35), wood.material, true)
		local colors = { rgb(140, 52, 48), rgb(58, 92, 128), rgb(84, 112, 70), rgb(170, 134, 66) }
		for y = 0.9, height - 0.8, 1.5 do
			for index = 0, 3 do
				block("Books", Vector3.new(width / 4 - 0.25, 0.9, 1.5), place(across + (index - 1.5) * (width / 4 - 0.05), y, deep - 0.06), colors[(index + math.round(y)) % 4 + 1])
			end
		end
	end
	local function addTable(place: Place, across: number, deep: number, width: number, length: number)
		block("TableTop", Vector3.new(width, 0.3, length), place(across, 2.5, deep), wood.color, wood.material, true)
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				block("TableLeg", Vector3.new(0.3, 2.4, 0.3), place(across + x * (width / 2 - 0.25), 1.2, deep + z * (length / 2 - 0.25)), wood.color, wood.material)
			end
		end
	end
	local function candle(place: Place, across: number, y: number, deep: number)
		block("Candle", Vector3.new(0.25, 0.7, 0.25), place(across, y + 0.35, deep), PAPER)
		block("CandleFlame", Vector3.new(0.2, 0.3, 0.2), place(across, y + 0.85, deep), FLAME, M.Neon)
	end
	local function bed(place: Place, across: number, width: number, blanket: Color3)
		block("Bed", Vector3.new(width, 1.2, 5), place(across, 0.8, 9.2), wood.color, wood.material, true)
		block("Blanket", Vector3.new(width + 0.1, 0.7, 3.4), place(across, 1.45, 8.35), blanket, M.Fabric, true)
		block("Pillow", Vector3.new(width - 0.8, 0.5, 1.2), place(across, 1.6, 10.9), PAPER, M.Fabric)
		block("HeadBoard", Vector3.new(width, 3.2, 0.35), place(across, 1.6, 11.6), wood.color, wood.material, true)
	end
	local function rug(place: Place, width: number, depth: number, color: Color3)
		block("Rug", Vector3.new(width, 0.1, depth), place(0, 0.13, 5), color:Lerp(NIGHT, 0.2), M.Fabric)
	end
	local ROOMS: { [string]: (Place) -> () } = {
		["1 -1"] = function(place) -- living room
			rug(place, 8, 5, rgb(70, 92, 84))
			local sofa = rgb(118, 48, 62)
			block("Sofa", Vector3.new(5, 1.3, 2), place(-2.6, 0.75, 9), sofa, M.Fabric, true)
			block("SofaBack", Vector3.new(5, 2.6, 0.7), place(-2.6, 1.3, 10.2), sofa, M.Fabric, true)
			block("Fireplace", Vector3.new(4.4, 4.2, 1.2), place(4, 2.1, 11), rgb(104, 88, 86), M.Brick, true)
			block("FireHole", Vector3.new(2.4, 2, 0.2), place(4, 1.2, 10.35), rgb(18, 14, 16))
			block("Fire", Vector3.new(1.5, 0.8, 0.2), place(4, 0.7, 10.26), rgb(255, 120, 40), M.Neon)
			block("Mantel", Vector3.new(5, 0.35, 1.6), place(4, 4.3, 10.9), wood.color, wood.material)
		end,
		["1 1"] = function(place) -- library
			rug(place, 7, 4.6, rgb(78, 62, 108))
			shelf(place, -4, 11, 5, if isInside then 7 else 3.4, "LibraryShelf")
			shelf(place, 0.9, 11, 4, if isInside then 7 else 3.4, "LibraryShelf")
			addTable(place, 0, 7.6, 3, 1.8)
			candle(place, 0.8, 2.65, 7.6)
			block("OpenBook", Vector3.new(1.1, 0.1, 0.8), place(-0.5, 2.7, 7.6), PAPER)
		end,
		["2 -1"] = function(place) -- kitchen
			block("Counter", Vector3.new(8, 2.8, 1.8), place(-2.4, 1.4, 10.8), rgb(120, 130, 128), nil, true)
			block("CounterTop", Vector3.new(8.2, 0.3, 2), place(-2.4, 2.9, 10.8), rgb(196, 196, 190), M.Marble)
			block("Stove", Vector3.new(2, 0.14, 1.5), place(-0.6, 3.1, 10.8), DARK, M.Metal)
			disc("Pot", 1.1, 0.9, place(-0.6, 3.6, 10.8), IRON, M.Metal)
			addTable(place, 0, 7.4, 3.2, 2)
			disc("Plate", 1, 0.1, place(-0.6, 2.72, 7.4), rgb(226, 228, 230))
		end,
		["2 1"] = function(place) -- dining room
			rug(place, 9, 5, rgb(110, 60, 44))
			addTable(place, 0, 8.4, 6.4, 2.4)
			for index = -1, 1 do
				candle(place, index * 1.8, 2.65, 8.4)
				block("Chair", Vector3.new(1.3, 0.3, 1.3), place(index * 2, 1.5, 10.5), wood.color, wood.material, true)
				block("ChairBack", Vector3.new(1.3, 2, 0.25), place(index * 2, 2.5, 11.1), wood.color, wood.material)
			end
		end,
		["3 -1"] = function(place) -- nursery
			rug(place, 6, 4.6, rgb(150, 108, 140))
			bed(place, 4.6, 3, rgb(120, 150, 190))
			for index, color in { RED, GOLD, rgb(70, 130, 214) } do
				block("ToyBlock", Vector3.one * 0.9, place(-1.6 + index * 0.95, 0.55, 10.6) * CFrame.Angles(0, index, 0), color:Lerp(NIGHT, 0.2))
			end
			block("ToyBlock", Vector3.one * 0.9, place(0.2, 1.45, 10.6) * CFrame.Angles(0, 0.5, 0), rgb(98, 176, 84):Lerp(NIGHT, 0.2))
			shelf(place, -4.2, 11, 3, 2.6, "ToyShelf")
		end,
		["3 1"] = function(place) -- bedroom
			rug(place, 7, 4.6, rgb(60, 74, 110))
			bed(place, -3.4, 4.4, rgb(96, 40, 60))
			block("Nightstand", Vector3.new(1.5, 2, 1.5), place(0.2, 1, 10.8), wood.color, wood.material, true)
			candle(place, 0.2, 2, 10.8)
		end,
		["4 -1"] = function(place) -- study
			rug(place, 7, 4.6, rgb(54, 84, 72))
			addTable(place, 0.4, 9.4, 4.4, 2)
			block("Typewriter", Vector3.new(1.2, 0.6, 1), place(0.4, 2.95, 9.4), DARK, M.Metal)
			candle(place, -1.2, 2.65, 9.4)
			block("DeskChair", Vector3.new(1.5, 1.7, 1.4), place(0.4, 0.85, 11), rgb(84, 48, 40), M.Fabric, true)
		end,
		["4 1"] = function(place) -- boiler room
			disc("Boiler", 3.4, 5, place(-3.6, 2.5, 9.8), rgb(128, 84, 60), M.CorrodedMetal, true)
			for _, y in { 1, 4 } do
				disc("BoilerBand", 3.6, 0.3, place(-3.6, y, 9.8), IRON, M.Metal)
			end
			block("BoilerFire", Vector3.new(1.2, 0.8, 0.2), place(-3.6, 1.9, 8.06), rgb(255, 120, 40), M.Neon)
			block("Pipe", Vector3.new(7, 0.5, 0.5), place(1.4, if isInside then 6.4 else 2.2, 11.3), IRON, M.Metal)
			block("Crate", Vector3.new(2, 2, 2), place(1, 1, 10.4), wood.color, M.WoodPlanks, true)
			block("Crate", Vector3.new(1.5, 1.5, 1.5), place(1.2, 2.75, 10.5) * CFrame.Angles(0, 0.4, 0), wood.color, M.WoodPlanks)
		end,
	}
	for section = 1, sections do
		for _, row in { -1, 1 } do
			local middle = HorrorPlan.GetMiddle(section)
			-- Turned so -Z of each piece faces the hall, whichever side it's on.
			ROOMS[`{section} {row}`](function(across: number, y: number, deep: number): CFrame
				return at(middle + across, y, row * (HALL_Z + deep)) * CFrame.Angles(0, if row == 1 then 0 else math.pi, 0)
			end)
		end
	end

	---- The exit
	local door = Instance.new("Model")
	door.Name = "ExitDoor"
	target = door
	local doorTall = if isInside then DOOR_HEIGHT else 3
	local hinge = block("Hinge", Vector3.new(0.3, doorTall, 0.3), at(endX, doorTall / 2, -DOOR_HALF), DARK, M.Metal)
	door.PrimaryPart = hinge
	block("Door", Vector3.new(0.5, doorTall, DOOR_HALF * 2), at(endX, doorTall / 2, 0), rgb(96, 56, 44), M.WoodPlanks, true)
	for index = 1, HorrorPlan.GetKeyCount(picks) do
		block("Lock", Vector3.new(0.7, 0.5, 0.55), at(endX, doorTall * index / (HorrorPlan.GetKeyCount(picks) + 1), DOOR_HALF - 0.8), GOLD, M.Metal)
	end
	target = parent
	door.Parent = parent
	world.exitDoor = door
	local signY = if isInside then DOOR_HEIGHT + 0.9 else 3.6
	world.exitLight = block("ExitLight", Vector3.new(0.3, 0.9, 2.6), at(endX - 0.5, signY, 0), RED, M.Neon)

	---- Keys
	for _, spot in HorrorWorld.GetUsualKeySpots(picks) do
		local key = Instance.new("Model")
		key.Name = "Key"
		target = key
		local place = base * getKeyFrame(spot)
		local stem = block("KeyStem", Vector3.new(0.22, 1.4, 0.22), place, GOLD, M.Neon)
		key.PrimaryPart = stem
		for _, side in { -1, 1 } do
			block("KeyRing", Vector3.new(0.2, 0.8, 0.22), place * CFrame.new(side * 0.32, 1, 0), GOLD, M.Neon)
			block("KeyRing", Vector3.new(0.84, 0.2, 0.22), place * CFrame.new(0, 1 + side * 0.34, 0), GOLD, M.Neon)
		end
		block("KeyTooth", Vector3.new(0.5, 0.2, 0.22), place * CFrame.new(0.3, -0.6, 0), GOLD, M.Neon)
		block("KeyTooth", Vector3.new(0.38, 0.2, 0.22), place * CFrame.new(0.26, -0.25, 0), GOLD, M.Neon)
		if has("glowing_keys") then
			block("KeyBeam", Vector3.new(0.7, if isInside then 6 else 9, 0.7), place * CFrame.new(0, if isInside then 2 else 3.4, 0), GOLD, M.Neon, false, 0.72)
		end
		target = parent
		key.Parent = parent
		table.insert(world.keys, key)
	end

	---- Updates
	if has("the_lurker") then
		world.lurker = HorrorFigures.BuildLurker(parent, at(HorrorPlan.GetMiddle(2) + 5, 0, 0) * CFrame.Angles(0, math.pi / 2, 0))
	end
	for _, closet in world.closets do
		local side = math.sign(closet.Z)
		local tall = if isInside then 7.6 else 3.6
		local color = wood.color:Lerp(rgb(92, 62, 44), 0.5)
		for _, x in { -1, 1 } do
			block("ClosetSide", Vector3.new(0.3, tall, 3.4), at(closet.X + x * 1.9, tall / 2, closet.Z), color, wood.material, true)
			-- The doors stand open.
			block("ClosetDoor", Vector3.new(0.2, tall - 0.4, 1.7), at(closet.X + x * 2.35, tall / 2, closet.Z - side * 2.45) * CFrame.Angles(0, x * side * 0.5, 0), color, wood.material)
		end
		block("ClosetBack", Vector3.new(3.8, tall, 0.2), at(closet.X, tall / 2, closet.Z + side * 1.6), color, wood.material, true)
		if isInside then
			block("ClosetTop", Vector3.new(4.2, 0.3, 3.6), at(closet.X, tall, closet.Z), color, wood.material)
		end
		for index, shirt in { rgb(120, 60, 66), rgb(66, 86, 120), rgb(92, 104, 74) } do
			block("Coat", Vector3.new(0.5, tall * 0.42, 0.9), at(closet.X - 1.2 + (index - 1) * 1.2, tall * 0.66, closet.Z + side), shirt, M.Fabric)
		end
	end
	if has("haunted_portrait") then
		local y, tall = if isInside then 4.6 else 1.5, if isInside then 4 else 2.3
		local frame = base * world.portrait * CFrame.new(0, y, 0)
		block("PortraitFrame", Vector3.new(tall * 0.85, tall + 0.5, 0.2), frame, GOLD:Lerp(DARK, 0.35), M.Metal)
		block("PortraitCanvas", Vector3.new(tall * 0.68, tall, 0.1), frame * CFrame.new(0, 0, -0.1), rgb(58, 44, 66))
		local ghost = HorrorFigures.BuildGhost(parent, base * world.portrait * CFrame.new(0, y - tall * 0.68, 0))
		-- Flat against the canvas until it jumps out.
		ghost:ScaleTo(tall * 0.2)
		ghost:PivotTo(base * world.portrait * CFrame.new(0, y - tall * 0.56, 0.02))
		world.ghost = ghost
	end
	if has("thunderstorm") then
		if not isInside then
			for index, x in { 4, endX - 8, endX + 8 } do
				for lump = -1, 1 do
					ball(Vector3.new(6, 3, 4), at(x + lump * 3, 12 + (lump % 2) * 1.2, -20), rgb(70, 74, 92))
				end
				local here = at(x, 10.5, -19.5)
				for bend = 0, 2 do
					block("Bolt", Vector3.new(0.45, 3, 0.3), here * CFrame.new((bend % 2) * 1.1 - 0.5, -bend * 2.3, 0) * CFrame.Angles(0, 0, if bend % 2 == 0 then -0.5 else 0.5), rgb(255, 240, 130), M.Neon)
				end
			end
		end
		for _, spot in { Vector3.new(4.5, 0, -6), Vector3.new(3.2, 0, 6), Vector3.new(endX + 4, 0, -5), Vector3.new(endX + 8, 0, 6) } do
			disc("Puddle", 3.4, 0.12, at(spot.X, 0.02, spot.Z), rgb(96, 120, 160), M.Glass)
		end
	end
	if has("creepy_doll") then
		world.doll = HorrorFigures.BuildDoll(parent, base * HorrorWorld.GetDollFrame(world.dollSpot))
	end
	if has("fuse_box") then
		local spot = world.fuseSpot
		local y = if isInside then 4 else 2
		world.fuseBox = block("FuseBox", Vector3.new(0.7, 2.8, 2.2), at(endX - 0.7, y, spot.Z), rgb(112, 122, 128), M.Metal)
		block("FuseDoor", Vector3.new(0.2, 2.6, 2), at(endX - 1.1, y, spot.Z + 1.8) * CFrame.Angles(0, 0.6, 0), rgb(134, 144, 150), M.Metal)
		for index = -1, 1 do
			block("Fuse", Vector3.new(0.3, 1, 0.35), at(endX - 1.1, y - 0.4, spot.Z + index * 0.6), rgb(232, 178, 66), M.Metal)
		end
		world.fuseLight = block("FuseLight", Vector3.new(0.3, 0.5, 1.6), at(endX - 1.1, y + 0.9, spot.Z), RED, M.Neon)
	end
	if has("secret_room") then
		local x0, x1 = endX + 0.3, endX + SECRET_LENGTH
		local z0, z1 = SECRET_Z - 4.5, SECRET_Z + 4.5
		local high = if isInside then HEIGHT else CUT_CROSS
		block("SecretFloor", Vector3.new(x1 - x0, 0.24, z1 - z0), at((x0 + x1) / 2, 0, SECRET_Z), rgb(92, 76, 104), M.Cobblestone, true)
		wallAlong(false, x1, z0, z1, {}, high, paint(3, 0.5))
		wallAlong(true, z0, x0, x1, {}, if isInside then HEIGHT else 3.6, paint(3, 0.5))
		wallAlong(true, z1, x0, x1, {}, if isInside then HEIGHT else 1, paint(3, 0.5))
		if isInside then
			block("SecretCeiling", Vector3.new(x1 - x0 + 0.6, 0.5, z1 - z0 + 0.6), at((x0 + x1) / 2, HEIGHT + 0.25, SECRET_Z), paint(3, 0.6), nil, true)
		end
		local chest = world.treasureSpot
		block("Chest", Vector3.new(1.8, 1.4, 3), at(chest.X + 1, 0.8, chest.Z), rgb(132, 82, 44), M.WoodPlanks, true)
		block("ChestBand", Vector3.new(1.9, 1.5, 0.3), at(chest.X + 1, 0.8, chest.Z), GOLD, M.Metal)
		block("ChestLid", Vector3.new(0.4, 1.6, 3), at(chest.X + 1.9, 2.1, chest.Z) * CFrame.Angles(0, 0, -0.3), rgb(132, 82, 44), M.WoodPlanks)
		for index = 0, 5 do
			ball(Vector3.one * 0.75, at(chest.X + 0.7 + (index % 2) * 0.6, 1.65, chest.Z - 1 + (index // 2)), if index % 3 == 1 then rgb(226, 60, 90) else GOLD, M.Neon)
		end
		if isInside then
			local glow = Instance.new("PointLight")
			glow.Color = GOLD
			glow.Range = 12
			glow.Brightness = 1.2
			glow.Parent = block("TreasureGlow", Vector3.one * 0.2, at(chest.X, 3, chest.Z), GOLD, nil, false, 1)
		end
		local case = Instance.new("Model")
		case.Name = "Bookcase"
		target = case
		case.PrimaryPart = block("CaseRoot", Vector3.one * 0.2, at(world.bookcaseSpot.X, 0.1, world.bookcaseSpot.Z), DARK, nil, false, 1)
		shelf(function(across: number, y: number, deep: number): CFrame
			return base * CFrame.new(world.bookcaseSpot + Vector3.new(0, y, 0)) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(across, 0, deep) * CFrame.Angles(0, math.pi, 0)
		end, 0, 0, 4.4, if isInside then 7.2 else 3.2, "SecretShelf")
		block("RedBook", Vector3.new(0.5, 1, 0.3), at(world.bookcaseSpot.X - 0.85, if isInside then 3.9 else 2.2, world.bookcaseSpot.Z), RED, M.Neon)
		target = parent
		case.Parent = parent
		world.bookcase = case
		if not isInside then
			case:PivotTo(base * HorrorWorld.GetBookcaseFrame(world, 1)) -- open, so the treasure shows
		end
	end

	-- Extras the owner can switch on
	if has("nightmare_mode") then
		for _, pane in world.windows do
			pane.Color = rgb(170, 30, 40)
		end
	end
	return world
end

-- It starts out looking into the middle of its room.
function HorrorWorld.GetDollFrame(spot: Vector3): CFrame
	local cell = HorrorPlan.GetCell(spot, 4)
	return CFrame.lookAlong(spot, if cell then HorrorPlan.GetSpot(cell) - spot else Vector3.zAxis)
end

-- `open` is 0 to 1.
function HorrorWorld.GetBookcaseFrame(world: World, open: number): CFrame
	return CFrame.new(world.bookcaseSpot + Vector3.new(0, 0.1, 4.3 * open))
end

-- Swings the exit door out on its hinge. `open` is 0 to 1.
function HorrorWorld.SetExitOpen(world: World, place: CFrame, open: number, isWalkable: boolean)
	local hinge = world.exitDoor.PrimaryPart :: BasePart
	world.exitDoor:PivotTo(place * CFrame.new(world.endX, hinge.Size.Y / 2, -DOOR_HALF) * CFrame.Angles(0, open * 1.75, 0))
	for _, part in world.exitDoor:GetChildren() do
		if part.Name == "Door" and part:IsA("BasePart") then
			part.CanCollide = isWalkable and open == 0
		end
	end
	world.exitLight.Color = if open > 0 then GREEN else RED
end

function HorrorWorld.SetLamp(lamp: Lamp, share: number)
	lamp.part.Color = HorrorWorld.LAMP_OFF:Lerp(lamp.color, math.clamp(share, 0, 1))
	lamp.part.Material = if share > 0.05 then M.Neon else M.SmoothPlastic
	if lamp.light then
		lamp.light.Brightness = 0.8 * share
	end
end

return HorrorWorld
