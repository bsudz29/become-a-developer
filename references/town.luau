-- Builds the town from map.json: island, main road, plaza, 8 plots, furniture store, and junkyard.
-- Studio Edit-mode command script, not a Rojo script. Rerunning it replaces workspace.Town, the PlotSpawns markers, and the terrain.
-- It leaves workspace.HardwareStore alone. World x = map.json x - 165, world z = map.json y - 132, adjusted for shorter walks.
local V, C, A, rad, M = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Enum.Material
local rng = Random.new(11)
local function H(s) return Color3.fromHex(s) end
local old = workspace:FindFirstChild("Town") if old then old:Destroy() end
local Town = Instance.new("Model") Town.Name = "Town" Town.Parent = workspace
local G = Town
local function group(n, p) local g = Instance.new("Model") g.Name = n g.Parent = p or Town G = g return g end
local function part(n, sz, cf, col, mat, o)
	local p = Instance.new("Part") p.Name = n p.Anchored = true p.CanTouch = false p.TopSurface = 0 p.BottomSurface = 0
	p.Size = sz p.CFrame = typeof(cf) == "Vector3" and C(cf) or cf p.Color = H(col) p.Material = mat or M.SmoothPlastic
	if o then for k, v in o do p[k] = v end end
	p.Parent = G return p
end
local deco = { CanCollide = false, CanQuery = false, CastShadow = false }
local soft = { CanCollide = false, CanQuery = false }
local function cyl(n, d, h, cf, col, mat, o) local p = part(n, V(h, d, d), (typeof(cf) == "Vector3" and C(cf) or cf) * A(0, 0, rad(90)), col, mat, o) p.Shape = Enum.PartType.Cylinder return p end
local function ball(n, sz, pos, col, mat, o) local p = part(n, sz, pos, col, mat, o or soft) local m = Instance.new("SpecialMesh") m.MeshType = Enum.MeshType.Sphere m.Parent = p return p end
local function text(p, face, str, col, font)
	local g = Instance.new("SurfaceGui") g.Face = face g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud g.PixelsPerStud = 40 g.LightInfluence = 1 g.MaxDistance = 400 g.Parent = p
	local t = Instance.new("TextLabel") t.BackgroundTransparency = 1 t.Position = UDim2.fromScale(.05, .1) t.Size = UDim2.fromScale(.9, .8) t.Text = str t.TextColor3 = H(col) t.Font = font or Enum.Font.GothamBlack t.TextScaled = true t.Parent = g
	return t
end
local FRONT, BACK = Enum.NormalId.Front, Enum.NormalId.Back -- -Z and +Z
local ROAD, X0, X1 = 41, -150, 212 -- road center line and its ends

---- terrain
local T = workspace.Terrain
T:Clear()
T:FillBlock(C(30, -14, 20), V(1800, 16, 1800), M.Water)
local lo, hi = V(-280, -24, -216), V(340, 44, 256)
local hills = { { -190, -95, 60, 26 }, { -95, -112, 52, 17 }, { 120, -118, 60, 24 }, { 235, -80, 58, 28 }, { 250, 130, 52, 20 }, { -185, 140, 54, 18 }, { 35, -150, 44, 22 } }
local function height(x, z)
	local d = ((math.abs(x - 31) / 262) ^ 2.6 + (math.abs(z - 18) / 190) ^ 2.6) ^ (1 / 2.6) + math.noise(x / 60, z / 60, 3) * .06
	local h = -.6
	if d > .8 then h -= ((d - .8) / .2) ^ 1.4 * 9 end
	for _, q in hills do local r = math.sqrt((x - q[1]) ^ 2 + (z - q[2]) ^ 2) / q[3] if r < 1 then h += q[4] * (math.cos(r * math.pi) + 1) / 2 end end
	return h
end
local size = (hi - lo) / 4
local mats, occ = table.create(size.X), table.create(size.X)
for i = 1, size.X do mats[i], occ[i] = {}, {}
	for j = 1, size.Y do mats[i][j], occ[i][j] = table.create(size.Z, M.Air), table.create(size.Z, 0) end
	for k = 1, size.Z do
		local x, z = lo.X + i * 4 - 2, lo.Z + k * 4 - 2
		local h = height(x, z)
		local lawn = x > -196 and x < 258 and z > -100 and z < 126 -- no tall blades, which would poke through the paving
		for j = 1, size.Y do
			local y = lo.Y + (j - 1) * 4
			local o = math.clamp((h - y - 2) / 4, 0, 1) -- Roblox draws the surface at the cell's center plus its occupancy
			if o > 0 then mats[i][j][k] = if h < -2.2 then M.Sand elseif y < -8 then M.Ground elseif lawn then M.LeafyGrass else M.Grass occ[i][j][k] = o
			elseif y < -6 then mats[i][j][k] = M.Water occ[i][j][k] = 1 end
		end
	end
end
T:WriteVoxels(Region3.new(lo, hi), 4, mats, occ)
T:SetMaterialColor(M.Grass, H("6f9f4c")) T:SetMaterialColor(M.LeafyGrass, H("6f9f4c")) T:SetMaterialColor(M.Sand, H("dcc894")) T:SetMaterialColor(M.Ground, H("7a6248"))
T.WaterColor = H("2f8fb8") T.WaterTransparency = .55 T.WaterReflectance = .3 T.WaterWaveSize = .12 T.WaterWaveSpeed = 8
if not T:FindFirstChildOfClass("Clouds") then local c = Instance.new("Clouds") c.Cover = .55 c.Density = .6 c.Parent = T end

---- shared pieces
local GREENS = { "4f8a3c", "5a9743", "649f48", "578f45" }
local function tree(x, z, k)
	k = k or 1 local y = height(x, z) - .4 if y < -2.5 then return end
	local g, back = Instance.new("Model"), G g.Name = "Tree" g.Parent = back G = g
	local h = 7.5 * k local spin = rng:NextNumber(0, 6.28)
	cyl("Trunk", 1.5 * k, h, V(x, y + h / 2, z), "6d4d34", M.Wood) cyl("Root", 2.3 * k, 1 * k, V(x, y + .5 * k, z), "634530", M.Wood, soft)
	for i = 0, 2 do local a = spin + i * 2.1 part("Branch", V(.6, 3.6, .6) * k, C(x, y + h * .82, z) * A(0, a, 0) * C(1.1 * k, 0, 0) * A(0, 0, -.7), "6d4d34", M.Wood, soft) end
	for i = 0, 5 do local a = spin + i * 1.257 local r = i == 5 and 0 or 2.7 * k local s = (i == 5 and 8 or rng:NextNumber(5.4, 7)) * k
		ball("Leaves", V(s, s * .8, s), V(x + math.cos(a) * r, y + h + (i == 5 and 3.2 * k or rng:NextNumber(.2, 1.6) * k), z + math.sin(a) * r), GREENS[rng:NextInteger(1, 4)], M.Grass) end
	G = back
end
local function pine(x, z, k)
	local y = height(x, z) - .4 if y < -2.5 then return end
	local g, back = Instance.new("Model"), G g.Name = "Pine" g.Parent = back G = g
	cyl("Trunk", 1.3 * k, 5 * k, V(x, y + 2.5 * k, z), "5c4130", M.Wood)
	for i = 0, 4 do cyl("Needles", (9 - i * 1.75) * k, 1.5 * k, C(x, y + (4 + i * 2.3) * k, z) * A(0, i, 0), i % 2 == 0 and "3b6b3c" or "437544", M.Grass, soft) cyl("Needles", (7.4 - i * 1.6) * k, 1.1 * k, V(x, y + (5.2 + i * 2.3) * k, z), "4a7f4a", M.Grass, soft) end
	G = back
end
local function bush(x, z) for i = -1, 1 do local s = rng:NextNumber(2.4, 3.2) ball("Bush", V(s, s * .85, s), V(x + i * 1.5, .3, z + rng:NextNumber(-.4, .4)), GREENS[rng:NextInteger(1, 4)], M.Grass) end end
local function flowers(x, z, w) for i = 1, 7 do local fx, fz = x + rng:NextNumber(-w, w), z + rng:NextNumber(-w, w) part("Stem", V(.1, .8, .1), V(fx, .9, fz), "4f8a3c", nil, deco) ball("Flower", V(.5, .4, .5), V(fx, 1.35, fz), ({ "f4c542", "ea6a5a", "f3f0e6", "b48ae0" })[rng:NextInteger(1, 4)], nil, deco) end end
local function planter(x, z, d) cyl("Planter", d, 1.7, V(x, .4, z), "9d978b", M.Concrete) cyl("PlanterRim", d + .5, .3, V(x, 1.2, z), "b4aea2", M.Concrete) cyl("Soil", d - .8, .1, V(x, 1.38, z), "5b4433", M.Ground, deco) end
local function bench(x, z, ang)
	local cf = C(x, 0, z) * A(0, rad(ang or 0), 0)
	for i = 0, 2 do part("Slat", V(6.4, .2, .5), cf * C(0, 1.75, i * .6 - .6), "8f6440", M.WoodPlanks) end
	for i = 0, 1 do part("BackSlat", V(6.4, .5, .18), cf * C(0, 2.5 + i * .7, 1 + i * .12), "8f6440", M.WoodPlanks) end
	for _, s in { -1, 1 } do part("Leg", V(.3, 1.6, 1.7), cf * C(s * 2.6, .85, 0), "2f353c", M.Metal) part("BackLeg", V(.3, 1.8, .3), cf * C(s * 2.6, 2.5, 1.25), "2f353c", M.Metal) end
end

---- main road
group("MainRoad")
local mid, len = (X0 + X1) / 2, X1 - X0
part("Asphalt", V(len, 2, 26), V(mid, -.85, ROAD), "4b4e54", M.Asphalt)
for _, x in { X0, X1 } do cyl("TurningCircle", 50, 2, V(x, -.86, ROAD), "4b4e54", M.Asphalt) cyl("CircleCurb", 18, 1.4, V(x, -.1, ROAD), "c9c6be", M.Concrete) cyl("CircleGrass", 17, 1.5, V(x, -.08, ROAD), "6f9f4c", M.Grass) end
for x = X0 + 16, X1 - 16, 12 do if math.abs(x) > 9 and math.abs(x - 31) > 9 then part("LaneMark", V(6, .04, .5), V(x, .17, ROAD), "e8c65a", nil, deco) end end
local paths = { [-1] = { 0 }, [1] = { 31 } }
for _, s in { -1, 1 } do
	part("Sidewalk", V(len - 26, 2, 7), V(mid, -.65, ROAD + s * 16.7), "bdbab2", M.Concrete)
	part("Curb", V(len - 26, 2, .5), V(mid, -.6, ROAD + s * 13.1), "d6d3cb", M.Concrete)
	for x = X0 + 18, X1 - 18, 6 do part("Joint", V(.1, .02, 6.6), V(x, .355, ROAD + s * 16.8), "98958d", nil, deco) end
	for x = X0 + 26, X1 - 26, 24 do part("EdgeLine", V(20, .04, .25), V(x, .17, ROAD + s * 12), "e6e4de", nil, deco) end
end
for _, x in { 0, 31 } do for k = -5, 5 do part("Crosswalk", V(8, .05, 1.2), V(x, .18, ROAD + k * 2.2), "ecebe6", nil, deco) end end
group("StreetLights")
for i, x in { -134, -85, -34, 16, 64, 97, 147, 197 } do for _, s in { -1, 1 } do
	local z, a = ROAD + s * 19.2, s > 0 and 0 or 180 local cf = C(x + (s > 0 and (x == 16 and -8 or 6) or 0), .3, z) * A(0, rad(a), 0)
	cyl("Base", 1.3, .8, cf * C(0, .3, 0), "2b3036", M.Metal) part("Pole", V(.42, 11, .42), cf * C(0, 5.8, 0), "343a42", M.Metal) part("Arm", V(.3, .3, 4.4), cf * C(0, 11.2, -2), "343a42", M.Metal, soft) part("Brace", V(.2, .2, 2.4), cf * C(0, 10.4, -.95) * A(rad(-42), 0, 0), "343a42", M.Metal, soft)
	part("Lamp", V(.9, .3, 1.9), cf * C(0, 11.1, -4), "2b3036", M.Metal, soft) part("Bulb", V(.7, .1, 1.6), cf * C(0, 10.92, -4), "fff0cf", M.SmoothPlastic, deco)
end end

---- plaza, wrapped around the hardware store's own circuit board
group("Plaza")
part("Paving", V(122, 2, 28.6), V(31, -.92, 6.7), "b9b2a4", M.Pavement) part("Paving", V(66, 2, 28), V(60, -.92, -21.3), "b9b2a4", M.Pavement) part("StorePad", V(56, 1.4, 34), V(0, -.72, -24), "9d978b", M.Concrete) cyl("StorePad", 58, 1.4, V(0, -.71, -62), "9d978b", M.Concrete)
part("StoreWalk", V(14, .1, 28), V(0, .11, 6.4), "2a2f3a", M.Slate) part("WalkGlow", V(.3, .14, 28), V(-6.9, .12, 6.4), "5fd0bb", M.Neon, deco) part("WalkGlow", V(.3, .14, 28), V(6.9, .12, 6.4), "f0a94a", M.Neon, deco)
for _, q in { { -20, 12 }, { 31, -4 }, { 33, -26 }, { 90, -26 }, { 87, 13 } } do planter(q[1], q[2], 8) tree(q[1], q[2], .72) flowers(q[1], q[2], 2.6) end
for _, q in { { 20, 16, 0 }, { 42, 16, 0 }, { 58, 16, 0 }, { 74, 16, 0 }, { -22, -2, 90 }, { 91, -6, -90 } } do bench(q[1], q[2], q[3]) end
for _, q in { { 50, 16 }, { -14, 16 } } do cyl("Bin", 1.8, 2.6, V(q[1], 1.4, q[2]), "3f6b52", M.Metal) cyl("BinLid", 2, .3, V(q[1], 2.8, q[2]), "2b3036", M.Metal) end

---- plots, numbered by distance from the plaza because players get the lowest free number
local spots = { { -60, -10, 1 }, { -44, 92, -1 }, { 122, -10, 1 }, { 106, 92, -1 }, { -110, -10, 1 }, { -94, 92, -1 }, { 172, -10, 1 }, { 156, 92, -1 } }
local markers = workspace:FindFirstChild("PlotSpawns") or Instance.new("Folder") markers.Name = "PlotSpawns" markers.Parent = workspace markers:ClearAllChildren()
local lots = group("Lots")
for i, q in spots do
	local x, z, s = q[1], q[2], q[3]
	local m = Instance.new("Part") m.Name = "Plot" .. i m.Size = V(1, 1, 1) m.Anchored = true m.CanCollide = false m.CanQuery = false m.CanTouch = false m.Transparency = 1 m.CFrame = CFrame.lookAt(V(x, .5, z), V(x, .5, ROAD)) m.Parent = markers
	local lot = group("Lot" .. i, lots) local cf = CFrame.lookAt(V(x, 0, z), V(x, 0, ROAD)) -- front is -Z
	local gap = math.abs(ROAD - z) - 20.2
	part("Yard", V(44, 2, 44), cf * C(0, -1, 0), "8d7a5c", M.Ground)
	part("Path", V(12, 2, gap - 14), cf * C(0, -.9, -(gap + 14) / 2), "a7a196", M.Concrete)
	local function rail(a, b) local n = math.round((b - a).Magnitude / 7.3) for k = 0, n do local p = a:Lerp(b, k / n) part("Post", V(.45, 3.2, .45), cf * C(p + V(0, 1.6, 0)), "7d5a3c", M.Wood) part("PostCap", V(.6, .15, .6), cf * C(p + V(0, 3.25, 0)), "6a4b32", M.Wood, deco) end for _, y in { 1, 2.3 } do local p = (a + b) / 2 part("Rail", V(.18, .5, (b - a).Magnitude), cf * CFrame.lookAt(p + V(0, y, 0), b + V(0, y, 0)), "8a6544", M.WoodPlanks) end end
	rail(V(-21.7, 0, -21.7), V(-21.7, 0, 21.7)) rail(V(21.7, 0, -21.7), V(21.7, 0, 21.7)) rail(V(-21.7, 0, 21.7), V(21.7, 0, 21.7)) rail(V(-21.7, 0, -21.7), V(-9, 0, -21.7)) rail(V(9, 0, -21.7), V(21.7, 0, -21.7))
	local mb = cf * C(8, 0, -gap + 1.6) part("MailPost", V(.35, 3.2, .35), mb * C(0, 1.5, 0), "7d5a3c", M.Wood) part("Mailbox", V(1.1, .8, 1.9), mb * C(0, 3.3, 0), "b8402f", M.Metal) cyl("MailboxTop", 1.1, 1.9, mb * C(0, 3.7, 0) * A(rad(90), 0, 0), "b8402f", M.Metal) part("MailDoor", V(.9, .8, .06), mb * C(0, 3.35, -.97), "8f2f23", M.Metal, deco) part("MailFlag", V(.08, .8, .3), mb * C(.62, 4, .3), "f0c24a", nil, deco)
	for _, sx in { -1, 1 } do local b = (cf * C(sx * 15, 0, -24.5)).Position bush(b.X, b.Z) end
	for _, sx in { -1, 1 } do local b = (cf * C(sx * 17, 0, 28)).Position tree(b.X + rng:NextNumber(-3, 3), b.Z, rng:NextNumber(.95, 1.25)) end
end

---- furniture store: a flat-pack warehouse whose entrance is a giant opened cardboard box
local fs = group("FurnitureStore")
local fx, fz = 63, -56 local GREEN, DARK, CREAM, BOX = "347a59", "24513c", "f4ead2", "e2b47e"
local O = C(fx, 0, fz) -- front is +Z
part("Slab", V(58, 1.6, 40), O * C(0, -.7, 1), "9d978b", M.Concrete)
part("BackWall", V(54, 19, .8), O * C(0, 9.5, -16), GREEN, M.Metal) for _, s in { -1, 1 } do part("SideWall", V(.8, 19, 32), O * C(s * 27, 9.5, 0), GREEN, M.Metal) end
part("UpperFront", V(54, 9, .8), O * C(0, 14.5, 16), GREEN, M.Metal) part("Roof", V(54, .6, 32), O * C(0, 18.6, 0), "3a4148", M.Concrete)
for _, q in { { V(55, 1, .6), C(0, 19.2, 16.3) }, { V(55, 1, .6), C(0, 19.2, -16.3) }, { V(.6, 1, 32), C(27.4, 19.2, 0) }, { V(.6, 1, 32), C(-27.4, 19.2, 0) } } do part("Parapet", q[1], O * q[2], DARK, M.Metal) end
for x = -26, 26, 2 do if math.abs(x) > 8.6 then part("Rib", V(.22, 8.8, .16), O * C(x, 14.5, 16.46), DARK, M.Metal, deco) end end
for z = -14, 14, 2 do for _, s in { -1, 1 } do part("Rib", V(.16, 18.4, .22), O * C(s * 27.46, 9.4, z), DARK, M.Metal, deco) end end
part("InnerWall", V(53, 10, .4), O * C(0, 5, 7), "e6dcc6") part("ShowFloor", V(53, .3, 9), O * C(0, .25, 11.5), "a77d55", M.WoodPlanks) part("ShowCeiling", V(53, .4, 9), O * C(0, 10, 11.5), "efe8d8")
for _, s in { -1, 1 } do -- showroom windows
	part("WindowBase", V(17.4, 1, .8), O * C(s * 18, .7, 16), DARK, M.Metal) part("Glass", V(17, 8.8, .15), O * C(s * 18, 5.6, 16), "cfe6ea", M.Glass, { Transparency = .72 }) for i = -1, 1 do part("Mullion", V(.3, 8.8, .5), O * C(s * 18 + i * 8.5, 5.6, 16), DARK, M.Metal) end
	part("Awning", V(18, .25, 4), O * C(s * 18, 10.6, 18) * A(rad(14), 0, 0), "e0a43c", M.Fabric) for i = -4, 4, 2 do part("AwningStripe", V(1.6, .27, 4.02), O * C(s * 18 + i * 1.9, 10.61, 18) * A(rad(14), 0, 0), CREAM, M.Fabric, deco) end
	for i = -1, 1 do cyl("DownLight", .8, .15, O * C(s * 18 + i * 5, 9.75, 11.5), "fff2d6", M.Neon, deco) end
	local l = Instance.new("PointLight") l.Color = H("ffdca8") l.Range = 16 l.Brightness = 1.2 l.Parent = part("Light", V(.2, .2, .2), O * C(s * 18, 9, 11.5), "ffffff", nil, { Transparency = 1, CanCollide = false, CanQuery = false })
end
do -- left window: living room; right window: a developer's desk
	local L = O * C(-18, .4, 11) part("Rug", V(11, .06, 6), L * C(0, .05, 1), "d98a5b", M.Fabric, deco)
	part("SofaBase", V(7, 1.2, 2.8), L * C(-1, .9, -1.6), "4c7f93", M.Fabric) part("SofaBack", V(7, 2.2, .8), L * C(-1, 2, -2.8), "43717f", M.Fabric) for _, s in { -1, 1 } do part("SofaArm", V(.8, 1.9, 2.8), L * C(-1 + s * 3.6, 1.2, -1.6), "43717f", M.Fabric) part("Cushion", V(1.4, 1.4, .5), L * C(-1 + s * 2, 2.1, -2) * A(rad(-15), 0, rad(s * 8)), s > 0 and "e8c35c" or CREAM, M.Fabric) end
	cyl("Table", 2.6, .2, L * C(-1, 1.5, 2), "c89f6d", M.Wood) cyl("TableLeg", .3, 1.3, L * C(-1, .8, 2), "2f353c", M.Metal) cyl("LampPole", .15, 5.4, L * C(5.4, 2.8, -1.8), "2f353c", M.Metal) cyl("LampShade", 1.8, 1.4, L * C(5.4, 5.8, -1.8), "ffe5b0", M.Fabric) part("Picture", V(3.2, 2.2, .1), L * C(-1, 5.8, -3.7), "e0a43c") part("PictureArt", V(1.4, 1.2, .12), L * C(-1.4, 5.6, -3.68), "2f6b4f")
	local R = O * C(18, .4, 11) part("Rug", V(10, .06, 6), R * C(0, .05, .5), "7ba088", M.Fabric, deco)
	part("DeskTop", V(6.4, .22, 2.6), R * C(0, 2.9, -2), "c89f6d", M.Wood) for _, s in { -1, 1 } do part("DeskLeg", V(.25, 2.8, 2.3), R * C(s * 2.9, 1.45, -2), "2f353c", M.Metal) end part("Monitor", V(2.8, 1.7, .15), R * C(0, 4.3, -2.6), "1d2127") part("MonitorStand", V(.3, .7, .3), R * C(0, 3.3, -2.6), "1d2127") part("Screen", V(2.6, 1.5, .02), R * C(0, 4.3, -2.51), "7ec8e8", M.SmoothPlastic, deco) part("Keyboard", V(1.7, .1, .6), R * C(0, 3.06, -1.5), "e8e6e0")
	cyl("ChairSeat", 1.8, .4, R * C(.3, 1.8, .8), "b8402f", M.Fabric) part("ChairBack", V(1.7, 2.2, .35), R * C(.3, 3.1, 1.6) * A(rad(8), 0, 0), "b8402f", M.Fabric) cyl("ChairPole", .25, 1.4, R * C(.3, .95, .8), "2f353c", M.Metal) cyl("ChairFoot", 1.9, .15, R * C(.3, .25, .8), "2f353c", M.Metal)
	for i = 0, 3 do part("Shelf", V(3, .18, 1.2), R * C(6, 1 + i * 1.7, -2.8), "c89f6d", M.Wood) end for _, s in { -1, 1 } do part("ShelfSide", V(.18, 6.4, 1.2), R * C(6 + s * 1.5, 3.2, -2.8), "c89f6d", M.Wood) end for i = 0, 2 do for b = 0, 3 do part("Book", V(.25, .9 + (b % 2) * .2, .8), R * C(5 + b * .32 + i * .25, 1.6 + i * 1.7, -2.8), ({ "b8402f", "e0a43c", "4c7f93", "2f6b4f" })[(b + i) % 4 + 1]) end end
	cyl("Pot", 1.3, 1.2, R * C(-5.6, .7, -2), CREAM) for i = 0, 6 do part("Leaf", V(.12, 2.8, .7), R * C(-5.6, 2.4, -2) * A(0, i * .9, rad(24)) * C(0, .3, 0), "4f8a3c", nil, deco) end
end
do -- the cardboard box entrance
	local B = O * C(0, 0, 19.5) local W, Ht, D = 17, 15, 9
	part("BoxSide", V(.5, Ht, D), B * C(-W / 2, Ht / 2, 0), BOX, M.Cardboard) part("BoxSide", V(.5, Ht, D), B * C(W / 2, Ht / 2, 0), BOX, M.Cardboard)
	part("BoxFront", V(W, 5.4, .5), B * C(0, Ht - 2.7, D / 2 - .25), BOX, M.Cardboard) for _, s in { -1, 1 } do part("BoxFront", V(3.4, Ht - 5.4, .5), B * C(s * (W / 2 - 1.7), (Ht - 5.4) / 2, D / 2 - .25), BOX, M.Cardboard) end part("BoxBack", V(W, Ht - 10, .5), B * C(0, 10 + (Ht - 10) / 2, -D / 2 + 1.4), BOX, M.Cardboard)
	part("BoxLid", V(W, .3, D), B * C(0, Ht - 1.4, 0), "a87d50", M.Cardboard)
	part("Flap", V(W, .35, 5), B * C(0, Ht + .7, D / 2 + 2.1) * A(rad(-20), 0, 0), "cda274", M.Cardboard) part("Flap", V(W, .35, 5), B * C(0, Ht + 1.9, -D / 2 - 1.2) * A(rad(52), 0, 0), "cda274", M.Cardboard) for _, s in { -1, 1 } do part("Flap", V(5, .35, D), B * C(s * (W / 2 + 1.9), Ht + 1.2, 0) * A(0, 0, rad(s * 32)), "cda274", M.Cardboard) end
	for _, s in { -1, 1 } do part("DoorGlass", V(4.8, 9.2, .15), B * C(s * 2.5, 4.8, -D / 2 + 1.6), "cfe6ea", M.Glass, { Transparency = .55 }) part("DoorFrame", V(.25, 9.4, .4), B * C(s * 5, 4.8, -D / 2 + 1.6), DARK, M.Metal) part("DoorHandle", V(.15, 1.8, .3), B * C(s * .5, 4.6, -D / 2 + 1.9), "c9ced3", M.Metal, deco) part("DoorFill", V(3, 10, .5), B * C(s * 6.7, 5, -D / 2 + 1.5), CREAM) end part("DoorTop", V(10.4, .5, .5), B * C(0, 9.6, -D / 2 + 1.6), DARK, M.Metal)
	local sign = part("Sign", V(15, 3.6, .2), B * C(0, Ht - 2.6, D / 2 + .1), BOX, M.Cardboard, { CanCollide = false }) text(sign, BACK, "FLÄTT PAK", DARK, Enum.Font.GothamBlack)
	local a = part("Label", V(2.6, 2.6, .06), B * C(-W / 2 + 1.7, 6.6, D / 2 + .04), CREAM, nil, deco) text(a, BACK, "↑↑", "3b2a1c") local b = part("Label", V(2.6, 1.7, .06), B * C(W / 2 - 1.7, 6.8, D / 2 + .04), CREAM, nil, deco) text(b, BACK, "SOME\nASSEMBLY\nREQUIRED", "3b2a1c")
	part("TapeStrip", V(1.8, .06, D), B * C(0, Ht - 1.2, 0), "e3cfa6", nil, deco) part("Mat", V(9, .1, 4), B * C(0, .16, 1), "3b4048", M.Fabric, deco)
	local soon = part("ComingSoon", V(6.4, 2, .2), B * C(0, 5.6, -D / 2 + 1.95) * A(0, 0, rad(-4)), "e0a43c", M.WoodPlanks, { CanCollide = false }) text(soon, BACK, "OPENING SOON", "3b2a1c")
end
do -- wall signs, flat packs, trolleys, flags
	for sx, str in { [-1] = "FURNITURE", [1] = "HOME & OFFICE" } do local f = part("FrontSign", V(15, 3.4, .3), O * C(sx * 19.2, 14.8, 16.7), CREAM, nil, { CanCollide = false }) text(f, BACK, str, DARK) end
	local w = part("WallSign", V(.2, 6, 18), O * C(-27.6, 12, 2), DARK, M.Metal, { CanCollide = false }) text(w, Enum.NormalId.Left, "FLÄTT PAK", CREAM) local e = part("WallSign", V(.2, 6, 18), O * C(27.6, 12, 2), DARK, M.Metal, { CanCollide = false }) text(e, Enum.NormalId.Right, "FLÄTT PAK", CREAM)
	for i = 0, 3 do part("FlatPack", V(6 - i * .4, .6, 3.4), O * C(-24, .5 + i * .62, 22) * A(0, rad(i * 7 - 8), 0), i % 2 == 0 and BOX or "b0855a", M.Cardboard) end part("FlatPack", V(.6, 6.5, 3.4), O * C(-19.2, 3.2, 20.4) * A(0, rad(10), rad(-9)), BOX, M.Cardboard)
	for i = 0, 3 do local t = O * C(19 + i * 1.5, 0, 23) part("CartBase", V(1.2, .15, 3.4), t * C(0, .75, 0), "c9ced3", M.Metal) part("CartHandle", V(1.2, .15, .15), t * C(0, 3.4, 1.8), "2f6b4f", M.Metal) for _, s in { -1, 1 } do part("CartBar", V(.12, 2.7, .12), t * C(s * .5, 2.1, 1.7), "c9ced3", M.Metal, soft) for _, z in { -1.3, 1.3 } do cyl("Wheel", .5, .15, t * C(s * .5, .4, z) * A(0, 0, rad(90)), "23272d", nil, deco) end end end
	for i, c in { GREEN, "e0a43c", CREAM } do local f = O * C(28 + i * 2.2 - 1, 0, 27) cyl("FlagPole", .3, 17, f * C(0, 8.4, 0), "c9ced3", M.Metal) part("Flag", V(1.7, 6, .08), f * C(1, 13.4, 0), c, M.Fabric, soft) end
end

---- junkyard
local jy = group("Junkyard") local J = C(31, 0, 93) -- front is -Z
part("Dirt", V(46, 2, 34), J * C(0, -.98, 0), "7f6a50", M.Ground) part("Path", V(13, 2, 15.6), J * C(0, -.94, -24.4), "7f6a50", M.Ground)
local RUST = { "8f5b40", "77706a", "5f787c", "a06f48", "6d5a4d" }
local function sheet(cf) local h = rng:NextNumber(7, 9) local c = RUST[rng:NextInteger(1, 5)] local w = cf * C(0, h / 2 - .2, 0) * A(0, 0, rng:NextNumber(-.035, .035)) part("Sheet", V(4.3, h, .25), w, c, M.CorrodedMetal) for i = -2, 2 do part("Ridge", V(.28, h, .2), w * C(i * .85, 0, -.18), c, M.CorrodedMetal, deco) end end
for k = 0, 10 do sheet(J * C(-21 + k * 4.2, 0, 17)) end for _, s in { -1, 1 } do for k = 0, 7 do sheet(J * C(s * 23, 0, -14.7 + k * 4.2) * A(0, rad(90), 0)) end for k = 0, 2 do sheet(J * C(s * (20.8 - k * 4.2), 0, -17)) end cyl("GatePost", 1.3, 15, J * C(s * 8.4, 7.3, -17), "6b4d3a", M.CorrodedMetal) end
local js = part("Sign", V(20, 4, .5), J * C(0, 13.6, -17.3) * A(0, 0, rad(-3)), "a8834f", M.WoodPlanks) text(js, FRONT, "JUNKYARD", "3b2418", Enum.Font.PermanentMarker) local js2 = part("ComingSoon", V(8, 1.7, .3), J * C(3, 10.9, -17.4) * A(0, 0, rad(4)), "d9cba6", M.WoodPlanks) text(js2, FRONT, "opening soon", "7a2f22", Enum.Font.PermanentMarker)
local function tilt(p, a) return J * C(p) * A(rng:NextNumber(-a, a), rng:NextNumber(0, 6.28), rng:NextNumber(-a, a)) end
local function pcCase(cf, k) local c = ({ "cdbf9f", "3d4249", "98938a", "a8a392" })[rng:NextInteger(1, 4)] part("Case", V(1.9, 4, 3.8) * k, cf, c, M.Metal) part("Face", V(1.7, 3.8, .1) * k, cf * C(0, 0, -1.93 * k), "b3a98f") part("Drive", V(1.4, .42, .08) * k, cf * C(0, 1.4 * k, -1.99 * k), "2b2e33", nil, deco) part("Drive", V(1.4, .42, .08) * k, cf * C(0, .85 * k, -1.99 * k), "d8ceb4", nil, deco) part("Power", V(.35, .35, .1) * k, cf * C(.4 * k, -.4 * k, -1.99 * k), "4fae5c", nil, deco) for i = 0, 3 do part("Vent", V(1.1, .08, .08) * k, cf * C(0, (-1 - i * .2) * k, -1.99 * k), "5d5748", nil, deco) end end
local function crt(cf) part("Shell", V(3.8, 3.2, 1.2), cf, "c9bd9e") part("ShellBack", V(2.8, 2.4, 2), cf * C(0, 0, 1.5), "b8ac8d") part("Tube", V(3.1, 2.4, .1), cf * C(0, .15, -.6), "26383c", M.Glass, { Reflectance = .15 }) part("Knob", V(.25, .25, .1), cf * C(1.4, -1.35, -.62), "4b463a", nil, deco) end
local function board(cf) part("Board", V(3.2, .12, 2.6), cf, "24664a") for i = 1, 5 do part("Chip", V(.6, .18, .5), cf * C(rng:NextNumber(-1.2, 1.2), .14, rng:NextNumber(-.9, .9)), "1f2328", nil, deco) end part("Slot", V(2, .2, .15), cf * C(0, .15, -1.05), "d8d2c0", nil, deco) end
local function fan(cf) cyl("FanRing", 2.4, .6, cf, "2b3036", M.Metal) cyl("FanHub", .8, .7, cf, "8f949b") for i = 0, 6 do part("Blade", V(.5, .08, 1), cf * A(0, i * .9, 0) * C(0, .33, .75) * A(0, 0, .3), "8f949b", nil, deco) end end
for _, h in { { -13, 7, 9.5, 8 }, { 13, 7, 9.5, 10 }, { -15.5, -8, 5.5, 4 } } do
	ball("Mound", V(h[3] * 1.7, h[4] * 1.25, h[3] * 1.6), (J * C(h[1], 0, h[2])).Position, "6d5a45", M.Ground, {})
	for i = 1, 30 do local a, r = i * 2.4, math.sqrt(i / 30) local p = V(h[1] + math.cos(a) * r * h[3] * .85, math.max(.7, h[4] * .66 * (1 - r ^ 2.2) + .7), h[2] + math.sin(a) * r * h[3] * .78) local k = i % 6 if k == 0 or k == 3 then crt(tilt(p, .5)) elseif k == 1 then board(tilt(p + V(0, .3, 0), .5)) elseif k == 5 then fan(tilt(p + V(0, .3, 0), .9)) else pcCase(tilt(p, .8), rng:NextNumber(.8, 1.1)) end end
end
do -- magnet crane, sorting table
	local K = J * C(1, 0, 11) part("CraneBase", V(5, 1.4, 5), K * C(0, .6, 0), "4a4f56", M.Metal) for _, a in { -1, 1 } do for _, b in { -1, 1 } do part("Mast", V(.4, 19, .4), K * C(a * .9, 10.6, b * .9), "d39a33", M.Metal) end end for i = 0, 8 do for _, s in { -1, 1 } do part("Lattice", V(.2, 2.7, .2), K * C(0, 2.4 + i * 2, s * .9) * A(0, 0, rad(i % 2 == 0 and 42 or -42)), "d39a33", M.Metal, deco) part("Lattice", V(.2, 2.7, .2), K * C(s * .9, 2.4 + i * 2, 0) * A(rad(i % 2 == 0 and 42 or -42), 0, 0), "d39a33", M.Metal, deco) end end
	part("Cab", V(3.2, 3, 3.2), K * C(0, 21, 0), "d39a33", M.Metal) part("CabGlass", V(2.6, 1.6, .1), K * C(0, 21.3, -1.62), "9fc4cc", M.Glass, deco) local Q = K * C(0, 22.8, 0) * A(0, rad(28), 0) for _, y in { 0, 1.4 } do part("Boom", V(20, .35, .35), Q * C(-10, y, 0), "d39a33", M.Metal) end for i = 0, 8 do part("BoomLattice", V(.2, 2.3, .2), Q * C(-2 - i * 2, .7, 0) * A(0, 0, rad(i % 2 == 0 and 50 or -50)), "d39a33", M.Metal, deco) end part("Counterweight", V(4, 2.4, 2.4), Q * C(3.4, .6, 0), "4a4f56", M.Concrete)
	part("Cable", V(.14, 7.5, .14), Q * C(-18.5, -3.7, 0), "23272d", nil, deco) cyl("Magnet", 4.4, 1.3, Q * C(-18.5, -8, 0), "5b626b", M.Metal) cyl("MagnetFace", 4, .2, Q * C(-18.5, -8.7, 0), "a5402f", M.Metal, deco) pcCase(Q * C(-18.5, -10.2, 0) * A(0, .6, rad(86)), 1)
	local t = J * C(6, 0, -9) part("TableTop", V(9, .35, 3.2), t * C(0, 2.8, 0), "8a6544", M.WoodPlanks) for _, a in { -4, 4 } do for _, b in { -1.2, 1.2 } do part("TableLeg", V(.35, 2.7, .35), t * C(a, 1.35, b), "6a4b32", M.Wood) end end crt(t * C(-2.4, 4.6, 0) * A(0, .3, 0)) board(t * C(1, 3.05, .3)) fan(t * C(3.3, 3.3, -.2))
	for _, q in { { 18, -13 }, { 16.4, -10.6 }, { -8, 14 } } do cyl("Barrel", 2.6, 3.6, J * C(q[1], 1.8, q[2]), RUST[rng:NextInteger(1, 5)], M.CorrodedMetal) for _, y in { .7, 1.9, 3.1 } do cyl("Hoop", 2.75, .16, J * C(q[1], y, q[2]), "5a4a40", M.Metal, deco) end end for i = 0, 2 do cyl("Tire", 3, .9, J * C(-6.6, .45 + i * .9, -13.4), "24272b") cyl("TireHole", 1.5, .92, J * C(-6.6, .46 + i * .9, -13.4), "15171a", nil, deco) end
end

---- greenery
group("Trees")
local function clear(x, z) if math.abs(z - ROAD) < 28 and x > X0 - 32 and x < X1 + 32 then return false end for _, q in spots do if math.abs(x - q[1]) < 27 and math.abs(z - q[2]) < 33 then return false end end if x > -36 and x < 102 and z < 30 and z > -98 then return false end return not (math.abs(x - 31) < 30 and math.abs(z - 93) < 26) end
local placed = {}
for _ = 1, 1500 do if #placed >= 120 then break end
	local x, z = rng:NextNumber(-225, 285), rng:NextNumber(-160, 195) local far = math.abs(x - 31) > 175 or z < -45 or z > 122
	if clear(x, z) and height(x, z) > -1.6 and (far or rng:NextNumber() < .35) then local ok = true for _, p in placed do if (p - V(x, 0, z)).Magnitude < 11 then ok = false break end end if ok then table.insert(placed, V(x, 0, z)) if height(x, z) > 6 then pine(x, z, rng:NextNumber(1, 1.7)) else tree(x, z, rng:NextNumber(.95, 1.6)) end end end
end

---- spawn and the old floor
local sp = workspace:FindFirstChildOfClass("SpawnLocation") if sp then sp.CFrame = C(31, -.3, 8) sp.Transparency = 1 sp.CanCollide = false for _, d in sp:GetChildren() do if d:IsA("Decal") then d.Transparency = 1 end end end
local bp = workspace:FindFirstChild("Baseplate") if bp then bp.Parent = game.ServerStorage:FindFirstChild("RetiredArt") or game.ServerStorage end
local n = 0 for _, d in Town:GetDescendants() do if d:IsA("BasePart") then n += 1 end end
return "town parts " .. n .. ", trees " .. #placed .. ", plots " .. #markers:GetChildren()
