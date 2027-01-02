--!strict

-- What a better GPU adds to a game, in its skin's colors. Each tier keeps everything from the one before:
-- 1 adds detail to the platforms and islands, 2 adds scenery and lights, and 3 adds glow, sparkles, and shine.
-- It all stays off the path, so hazards and pickups look the same at every tier. ThemeSky does the sun and bloom.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local makePart = require(ReplicatedStorage.Shared.MakePart)
local Themes = require(ReplicatedStorage.Shared.Themes)

type Floater = { part: BasePart, home: CFrame, height: number, speed: number, turn: number, phase: number }

-- Everything the player walks on, from ObbyCourse, SimulatorWorld, and TycoonWorld.
local SURFACES: { [string]: boolean } = {
	SpawnPlat = true, MidPlat = true, FinishPlat = true, Step1 = true, Step2 = true, Step3 = true,
	UpperDeck = true, CrownIsland = true, Ground = true,
}
local SHINE = 0.1
local ISLAND_SPACING = 26
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local GameGraphics = {}

-- Classic has no edging color. Its sliding platform is gold, which would look like coins.
local function getAccent(theme: Themes.Theme): Color3
	return if theme.detail then theme.detail.color else theme.platforms[5] or theme.trim
end

-- Returns a function that moves the floating pieces. Give `origin` for a game players stand in,
-- which gets scenery on both sides and real lights. Pictures can't show those.
function GameGraphics.Dress(parent: Instance, theme: Themes.Theme, tier: number, origin: CFrame?): (number) -> ()
	if tier <= 0 then
		return function() end
	end
	local base = origin or CFrame.identity
	local random = Random.new(11) -- the same scenery every time
	local accent = getAccent(theme)
	local floaters: { Floater } = {}
	local clock = 0
	local folder = Instance.new("Folder")
	folder.Name = "Graphics"

	local function add(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
		local part = makePart(folder, name, size, cframe, color, material)
		part.CanQuery = false
		part.CanTouch = false
		return part
	end
	local function addBall(size: Vector3, cframe: CFrame, color: Color3)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = add("Ball", size, cframe, color)
	end
	local function addFloater(part: BasePart, height: number, speed: number, turn: number)
		table.insert(floaters, { part = part, home = part.CFrame, height = height, speed = speed, turn = turn, phase = random:NextNumber(0, 6) })
	end

	-- Layers of rock that narrow toward the bottom.
	local function addRock(top: CFrame, width: number, depth: number, layers: number)
		for layer = 1, layers do
			local share = 1 - layer * 0.24
			add(
				"Rock",
				Vector3.new(width * share, 1.3, depth * share),
				top * CFrame.new(random:NextNumber(-0.3, 0.3), -1.3 * layer + 0.65, 0),
				theme.dirt.color:Lerp(BLACK, layer * 0.1),
				theme.dirt.material
			)
		end
	end
	local function addIsland(position: Vector3, size: number)
		local top = base * CFrame.new(position) * CFrame.Angles(0, random:NextNumber(0, 6), 0)
		local ground = theme.zones[1]
		add("Island", Vector3.new(9, 1.2, 8) * size, top * CFrame.new(0, -0.6 * size, 0), ground.color, ground.material)
		addRock(top * CFrame.new(0, -1.2 * size, 0), 9 * size, 8 * size, 3)
		for _, spot in { Vector3.new(-2, 0, -1), Vector3.new(2, 0, 1.4) } do
			local tall = size * random:NextNumber(0.8, 1.2)
			local foot = top * CFrame.new(spot * size)
			add("Trunk", Vector3.new(0.7, 2.6, 0.7) * tall, foot * CFrame.new(0, 1.3 * tall, 0), theme.wood.color, theme.wood.material)
			addBall(Vector3.new(3.6, 3.2, 3.6) * tall, foot * CFrame.new(0, 3.8 * tall, 0), theme.leaves[1])
			addBall(Vector3.new(2.4, 2.1, 2.4) * tall, foot * CFrame.new(0.5, 5.1 * tall, 0), theme.leaves[2])
		end
	end

	local surfaces: { Part }, bridges: { Part } = {}, {}
	for _, child in parent:GetChildren() do
		if child:IsA("Part") and SURFACES[child.Name] then
			table.insert(surfaces, child)
		elseif child:IsA("Part") and child.Name == "Bridge" then
			table.insert(bridges, child)
		end
	end
	-- Whether something this wide would be over or under any of these, seen from above.
	local function overlaps(parts: { Part }, position: Vector3, radius: number): boolean
		for _, part in parts do
			local offset = part.CFrame:PointToObjectSpace(position)
			if math.abs(offset.X) < part.Size.X / 2 + radius and math.abs(offset.Z) < part.Size.Z / 2 + radius then
				return true
			end
		end
		return false
	end
	-- Islands can go beside the first one, where the scenery would be.
	local function addSceneryIsland(position: Vector3, size: number)
		local place = base * position
		if not overlaps(surfaces, place, size * 6) and not overlaps(bridges, place, size * 6) then
			addIsland(position, size)
		end
	end
	local length, highest = 0, 0
	for _, surface in surfaces do
		local size = surface.Size
		local top = surface.CFrame * CFrame.new(0, size.Y / 2, 0)
		local place = base:ToObjectSpace(top).Position
		local isIsland = surface.Name == "Ground"
		length = math.max(length, place.X + size.X / 2)
		highest = math.max(highest, place.Y)

		if isIsland then
			-- Tufts along the edges, away from the coins.
			for _, side in { -1, 1 } do
				for index = 1, 9 do
					local x = -size.X / 2 + (index - random:NextNumber(0.2, 0.8)) * size.X / 9
					local tuft = top * CFrame.new(x, 0.3, side * (size.Z / 2 - random:NextNumber(0.5, 1.1)))
					for blade = -1, if overlaps(bridges, tuft.Position, 1.2) then -2 else 1 do
						add("Tuft", Vector3.new(0.2, 0.9, 0.3), tuft * CFrame.Angles(0, blade, blade * 0.4), theme.leaves[if blade == 0 then 2 else 1])
					end
				end
			end
			addRock(top * CFrame.new(0, -4, 0), size.X - 3, size.Z - 3, 3)
		else
			add("Base", Vector3.new(size.X - 0.8, 0.5, size.Z - 0.8), top * CFrame.new(0, -size.Y - 0.25, 0), surface.Color:Lerp(BLACK, 0.35), surface.Material)
			addRock(top * CFrame.new(0, -size.Y - 0.5, 0), size.X, size.Z, 2)
			if surface.Name ~= "SpawnPlat" then
				-- Paving down the middle, a shade lighter and darker than the platform.
				local tiles = math.max(2, math.round(size.X / 2))
				local width = (size.X - 1.2) / tiles
				for index = 1, tiles do
					local x = -size.X / 2 + 0.6 + (index - 0.5) * width
					local shade = if index % 2 == 0 then surface.Color:Lerp(WHITE, 0.14) else surface.Color:Lerp(BLACK, 0.07)
					add("Tile", Vector3.new(width - 0.12, 0.05, size.Z - 1.6), top * CFrame.new(x, 0, 0), shade, surface.Material)
				end
			end
			for _, side in { -1, 1 } do
				add("Band", Vector3.new(size.X + 0.06, 0.22, 0.1), top * CFrame.new(0, -0.6, side * size.Z / 2), accent)
			end
		end

		if tier >= 2 then
			for _, side in { -1, 1 } do
				local lamp = add("Lamp", Vector3.new(0.5, 0.5, 0.5), top * CFrame.new(side * (size.X / 2 - 0.4), -size.Y - 0.5, size.Z / 2 + 0.1), accent:Lerp(WHITE, 0.15), Enum.Material.Neon)
				if origin then
					local light = Instance.new("PointLight")
					light.Color = accent:Lerp(WHITE, 0.5)
					light.Range = 14
					light.Brightness = 0.6
					light.Shadows = false
					light.Parent = lamp
				end
			end
		end
		if tier >= 3 then
			surface.Reflectance = math.max(surface.Reflectance, SHINE)
		end
	end

	if tier >= 2 then
		for x = 0, length + 10, ISLAND_SPACING do
			addSceneryIsland(Vector3.new(x + random:NextNumber(-4, 4), random:NextNumber(-7, highest - 1), -random:NextNumber(30, 38)), random:NextNumber(1, 1.6))
			if origin then
				addSceneryIsland(Vector3.new(x + 10 + random:NextNumber(-4, 4), random:NextNumber(-7, highest - 1), random:NextNumber(30, 40)), random:NextNumber(1, 1.6))
			end
		end
	end
	if tier >= 3 then
		-- Slow crystals in the distance, and sparkles above the course.
		for x = 4, length, 13 do
			for _, side in if origin then { -1, 1 } else { -1 } do
				local place = base * CFrame.new(x + random:NextNumber(-3, 3), random:NextNumber(2, 7) + highest * 0.6, side * random:NextNumber(18, 23))
				if overlaps(surfaces, place.Position, 2) or overlaps(bridges, place.Position, 2) then
					continue
				end
				local crystal = add("Crystal", Vector3.new(0.9, 2, 0.9), place * CFrame.Angles(0.4, 0, 0.3), accent, if origin then Enum.Material.Glass else Enum.Material.Neon)
				addFloater(crystal, 0.8, 0.9, 0.7)
			end
		end
		if origin then
			local air = add("Sparkles", Vector3.new(length, 10 + highest, 26), base * CFrame.new(length / 2, 5 + highest / 2, 0), WHITE)
			air.Transparency = 1
			local emitter = Instance.new("ParticleEmitter")
			emitter.Color = ColorSequence.new(accent:Lerp(WHITE, 0.5))
			emitter.LightEmission = 0.8
			emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.22), NumberSequenceKeypoint.new(1, 0) })
			emitter.Lifetime = NumberRange.new(2, 4)
			emitter.Speed = NumberRange.new(0.2, 0.8)
			emitter.SpreadAngle = Vector2.new(180, 180)
			emitter.Rate = math.min(50, length * 0.5)
			emitter.Parent = air
		else
			for x = 2, length, 5 do
				local sparkle = add("Sparkle", Vector3.one * 0.28, CFrame.new(x, random:NextNumber(3, 8) + highest * 0.5, -random:NextNumber(5, 12)) * CFrame.Angles(0.8, 0, 0.8), accent:Lerp(WHITE, 0.6), Enum.Material.Neon)
				addFloater(sparkle, 0.6, 1.6, 2)
			end
		end
	end
	folder.Parent = parent

	return function(dt: number)
		clock += dt
		for _, floater in floaters do
			floater.part.CFrame = floater.home
				* CFrame.new(0, math.sin(clock * floater.speed + floater.phase) * floater.height, 0)
				* CFrame.Angles(0, clock * floater.turn, 0)
		end
	end
end

return GameGraphics
