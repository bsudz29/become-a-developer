--!strict

-- Choosing where an update goes. The camera looks at the player's own floating game with its free spots glowing:
-- one tap shows the update there, and a second confirms it. Nothing is charged until the caller asks the server.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GameToggles = require(ReplicatedStorage.Shared.GameToggles)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local HorrorPlan = require(ReplicatedStorage.Shared.HorrorPlan)
local HorrorWorld = require(ReplicatedStorage.Shared.HorrorWorld)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local Placements = require(ReplicatedStorage.Shared.Placements)
local SimulatorWorld = require(ReplicatedStorage.Shared.SimulatorWorld)
local Themes = require(ReplicatedStorage.Shared.Themes)
local TycoonWorld = require(ReplicatedStorage.Shared.TycoonWorld)
local Types = require(ReplicatedStorage.Shared.Types)
local GameGraphics = require(script.Parent.GameGraphics)
local Paper = require(script.Parent.Paper)
local ThemeSky = require(script.Parent.ThemeSky)

type Marker = {
	spot: Placements.Spot,
	parts: { Part }, -- the label sits on the first
	outlines: { SelectionBox },
	label: TextLabel,
}
type Session = {
	featureId: string,
	snapshot: Types.HostingSnapshot,
	origin: CFrame,
	folder: Folder,
	world: Folder,
	markers: { Marker },
	chosen: Placements.Spot?,
	stepWorld: (number) -> (),
	connections: { RBXScriptConnection },
	root: BasePart,
	onDone: (spotId: string?, goBack: boolean) -> (),
	cameraType: Enum.CameraType,
	cameraCFrame: CFrame,
	promptsWereEnabled: boolean,
}

local CAMERA_BINDING = "SpotPickerCamera"
local FREE = Color3.fromRGB(70, 214, 104)
local CHOSEN = Color3.fromRGB(255, 214, 64)
local TAP_REACH = 64 -- pixels a tap can miss a spot by
local CARD_SPACE = 210 -- pixels the top bar, the card, and the farthest sign need
local ZONES: { [string]: number } = { beach_zone = 2, lava_zone = 3 }
-- How big each small update's glowing spot is.
local SPOT_SIZES: { [string]: Vector3 } = {
	laser_bar = Vector3.new(4, 0.3, 7),
	spinner_hazard = Vector3.new(6, 0.3, 6.4),
	speed_pad = Vector3.new(3.2, 0.3, 5),
	golden_sell_pad = Vector3.new(7.5, 0.3, 7.5),
	brick_upgrader = Vector3.new(2, 4.6, 5.6),
	golden_statue = Vector3.new(4, 0.3, 3.6),
	haunted_portrait = Vector3.new(2.6, 2.6, 0.8),
	creepy_doll = Vector3.new(2.6, 0.3, 2.6),
}

local SpotPicker = {}

local localPlayer = Players.LocalPlayer
local session: Session? = nil
local gui: ScreenGui
local titleLabel: TextLabel
local noteLabel: TextLabel
local confirmButton: TextButton

local function close(spotId: string?, goBack: boolean)
	local current = session
	if not current then
		return
	end
	session = nil
	RunService:UnbindFromRenderStep(CAMERA_BINDING)
	for _, connection in current.connections do
		connection:Disconnect()
	end
	for _, marker in current.markers do
		marker.label:Destroy()
	end
	current.folder:Destroy()
	ThemeSky.Restore()
	gui.Enabled = false
	current.root.Anchored = false
	ProximityPromptService.Enabled = current.promptsWereEnabled
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CFrame = current.cameraCFrame
		camera.CameraType = current.cameraType
	end
	current.onDone(spotId, goBack)
end

-- Builds the game as it is now, or with the update in the chosen spot.
local function showWorld(current: Session)
	current.world:ClearAllChildren()
	local snapshot, chosen = current.snapshot, current.chosen
	local picks, layout = table.clone(snapshot.picks), table.clone(snapshot.layout)
	if chosen then
		table.insert(picks, current.featureId)
		layout[current.featureId] = chosen.id
	end
	picks = GameToggles.AddTo(picks, snapshot.toggles)
	local theme = Themes.Get(snapshot.theme)
	local course: ObbyCourse.Course? = nil
	if snapshot.gameType == "obby" then
		course = ObbyCourse.Build(current.world, picks, layout, theme, current.origin)
	elseif snapshot.gameType == "tycoon" then
		TycoonWorld.Build(current.world, picks, layout, theme, current.origin)
	elseif snapshot.gameType == "horror" then
		HorrorWorld.Build(current.world, picks, layout, theme, current.origin)
	else
		SimulatorWorld.Build(current.world, picks, layout, theme, current.origin)
	end
	local stepGraphics = GameGraphics.Dress(current.world, theme, snapshot.pcTiers.gpu, current.origin)
	local laser, spinner = if course then course.laser else nil, if course then course.spinner else nil
	local laserHome, spinnerHome = if laser then laser.CFrame else nil, if spinner then spinner.CFrame else nil
	local sweep = Placements.Get(layout, "laser_bar").sweep or 2
	local clock = 0
	current.stepWorld = function(dt: number)
		clock += dt
		stepGraphics(dt)
		if laser and laserHome then
			laser.CFrame = laserHome * CFrame.new(math.sin(clock * 1.4) * sweep, 0, 0)
		end
		if spinner and spinnerHome then
			spinner.CFrame = spinnerHome * CFrame.Angles(0, clock * 2.2, 0)
		end
	end
end

local function getZoneFrame(snapshot: Types.HostingSnapshot, featureId: string, spotId: string): CFrame
	local layout = table.clone(snapshot.layout)
	layout[featureId] = spotId
	return SimulatorWorld.GetZoneFrame(layout, ZONES[featureId])
end

local function addMarker(current: Session, spot: Placements.Spot)
	local parts: { Part }, outlines: { SelectionBox } = {}, {}
	local function add(size: Vector3, place: CFrame)
		local part = Instance.new("Part")
		part.Name = "Spot"
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CastShadow = false
		part.Color = FREE
		part.Material = Enum.Material.Neon
		part.Size = size
		part.CFrame = current.origin * place
		part.Parent = current.folder
		local outline = Instance.new("SelectionBox")
		outline.Adornee = part
		outline.Parent = part
		table.insert(parts, part)
		table.insert(outlines, outline)
	end
	if ZONES[current.featureId] then
		local frame = getZoneFrame(current.snapshot, current.featureId, spot.id)
		local length, bridge = SimulatorWorld.ZONE_LENGTH, SimulatorWorld.BRIDGE_LENGTH
		add(Vector3.new(length, 1.6, SimulatorWorld.HALF_DEPTH * 2), frame * CFrame.new(length / 2, -0.8, 0))
		add(Vector3.new(bridge, 0.6, 7), frame * CFrame.new(-bridge / 2, -0.32, 0))
	else
		add(SPOT_SIZES[current.featureId], CFrame.new(spot.position + Vector3.new(0, SPOT_SIZES[current.featureId].Y / 2 + 0.15, 0)))
	end

	local label = Instance.new("TextLabel")
	label.Name = "SpotSign"
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.BackgroundColor3 = Paper.CARD
	label.BorderSizePixel = 0
	label.Font = Paper.HAND
	label.Size = UDim2.fromOffset(132, 26)
	label.Text = spot.name
	label.TextColor3 = Paper.INK
	label.TextSize = 19
	label.Visible = false -- until it has a place
	label.Parent = gui
	table.insert(current.markers, { spot = spot, parts = parts, outlines = outlines, label = label })
end

-- Just above the middle of the spot.
local function getSignPoint(marker: Marker): Vector3
	local part = marker.parts[1]
	return part.Position + Vector3.new(0, part.Size.Y / 2 + 1.5, 0)
end

-- The spot under a point on the screen, or the closest one just beside it.
local function findMarker(current: Session, point: Vector2): Marker?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local owners: { [Instance]: Marker } = {}
	local parts: { Instance } = {}
	for _, marker in current.markers do
		for _, part in marker.parts do
			owners[part] = marker
			table.insert(parts, part)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = parts
	local ray = camera:ViewportPointToRay(point.X, point.Y)
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
	if hit then
		return owners[hit.Instance]
	end
	local best: Marker?, bestDistance = nil, TAP_REACH
	for _, marker in current.markers do
		local onScreen = camera:WorldToViewportPoint(getSignPoint(marker))
		local distance = (Vector2.new(onScreen.X, onScreen.Y) - point).Magnitude
		if onScreen.Z > 0 and distance < bestDistance then
			best, bestDistance = marker, distance
		end
	end
	return best
end

local function refreshCard(current: Session)
	local feature = GameTypes.GetFeature(current.featureId)
	local name = if feature then feature.name else "update"
	local chosen = current.chosen
	titleLabel.Text = if chosen then `{name}: {chosen.name}` else `Where does the {name} go?`
	noteLabel.Text = if chosen then "Like it there? You can still pick another spot." else "Tap a glowing spot to see it there."
	confirmButton.Text = `Build it, {Paper.Money(current.snapshot.updateCost)}`
	confirmButton.Active = chosen ~= nil
	confirmButton.AutoButtonColor = chosen ~= nil
	confirmButton.BackgroundTransparency = if chosen then 0 else 0.55
	confirmButton.TextTransparency = if chosen then 0 else 0.35
end

local function choose(current: Session, marker: Marker)
	if current.chosen == marker.spot then
		return
	end
	current.chosen = marker.spot
	showWorld(current)
	refreshCard(current)
end

-- What has to fit on screen, in the game's own space.
local function getViewPoints(current: Session): { Vector3 }
	local points: { Vector3 } = {}
	local picks = current.snapshot.picks
	if current.snapshot.gameType == "obby" then
		local finishX, finishY = ObbyCourse.GetFinish(picks, current.snapshot.layout)
		for _, z in { -4, 4 } do
			table.insert(points, Vector3.new(0, -2, z))
			table.insert(points, Vector3.new(ObbyCourse.FINISH_X1, -2, z))
			table.insert(points, Vector3.new(finishX + 4, finishY + 6, z))
		end
		return points
	end
	if current.snapshot.gameType == "tycoon" then
		for _, x in { 2, TycoonWorld.LENGTH - 2 } do
			table.insert(points, Vector3.new(x, 0, TycoonWorld.HALF_DEPTH))
			table.insert(points, Vector3.new(x, 7, -TycoonWorld.HALF_DEPTH))
		end
		return points
	end
	if current.snapshot.gameType == "horror" then
		for _, x in { 2, HorrorPlan.GetEnd(HorrorPlan.GetSections(picks)) + 4 } do
			table.insert(points, Vector3.new(x, 0, HorrorPlan.HALF_DEPTH))
			table.insert(points, Vector3.new(x, 4, -HorrorPlan.HALF_DEPTH))
		end
		return points
	end
	local function addIsland(frame: CFrame)
		for _, x in { 0, SimulatorWorld.ZONE_LENGTH } do
			for _, z in { -SimulatorWorld.HALF_DEPTH, SimulatorWorld.HALF_DEPTH } do
				table.insert(points, frame * Vector3.new(x, 0, z))
			end
		end
	end
	addIsland(CFrame.identity)
	if ZONES[current.featureId] then
		if GameTypes.HasFeature(picks, "beach_zone") then
			addIsland(SimulatorWorld.GetZoneFrame(current.snapshot.layout, 2))
		end
		for _, marker in current.markers do
			addIsland(getZoneFrame(current.snapshot, current.featureId, marker.spot.id))
		end
	end
	return points
end

-- The closest view that fits every point below the card.
local function getView(current: Session, points: { Vector3 }, screen: Vector2, fieldOfView: number): CFrame
	local tilt = if ZONES[current.featureId] then -0.95 elseif current.snapshot.gameType == "obby" then -0.5
		elseif current.snapshot.gameType == "horror" then -0.95 else -0.75
	-- Zones are seen from behind the first island, so the left side is on the left.
	local yaw = if ZONES[current.featureId] then -math.pi / 2 elseif current.snapshot.gameType == "obby" then -0.18 else 0
	local turn = CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, 0)
	local tall = math.tan(math.rad(fieldOfView) / 2)
	local sides = tall * screen.X / screen.Y * 0.9
	local above = tall * (1 - 2 * math.min(0.45, CARD_SPACE / screen.Y))
	local below = tall * 0.9

	-- At each distance, the camera can slide left and right or up and down as long as every point stays in.
	local function fit(distance: number): (boolean, number, number)
		local lowX, highX, lowY, highY = -math.huge, math.huge, -math.huge, math.huge
		for _, point in points do
			local seen = turn:VectorToObjectSpace(point)
			local depth = distance - seen.Z
			if depth < 1 then
				return false, 0, 0
			end
			lowX, highX = math.max(lowX, seen.X - depth * sides), math.min(highX, seen.X + depth * sides)
			lowY, highY = math.max(lowY, seen.Y - depth * above), math.min(highY, seen.Y + depth * below)
		end
		return lowX <= highX and lowY <= highY, (lowX + highX) / 2, (lowY + highY) / 2
	end
	local near, far = 0, 1000
	for _ = 1, 24 do
		local middle = (near + far) / 2
		if fit(middle) then
			far = middle
		else
			near = middle
		end
	end
	local _, x, y = fit(far)
	return current.origin * turn * CFrame.new(x, y, far)
end

function SpotPicker.IsOpen(): boolean
	return session ~= nil
end

-- Ends picking without going back to the PC, such as when the player moves.
function SpotPicker.Cancel()
	close(nil, false)
end

-- Calls `onDone` once with the chosen spot, or nil. `goBack` is false if something else ended it.
-- Returns false if it can't open right now.
function SpotPicker.Open(
	snapshot: Types.HostingSnapshot,
	featureId: string,
	origin: CFrame,
	onDone: (spotId: string?, goBack: boolean) -> ()
): boolean
	local camera = Workspace.CurrentCamera
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if session or not camera or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return false
	end

	local folder = Instance.new("Folder")
	folder.Name = "SpotPicker"
	folder.Parent = Workspace
	local world = Instance.new("Folder")
	world.Name = "World"
	world.Parent = folder
	local current: Session = {
		featureId = featureId,
		snapshot = snapshot,
		origin = origin,
		folder = folder,
		world = world,
		markers = {},
		chosen = nil,
		stepWorld = function() end,
		connections = {},
		root = root,
		onDone = onDone,
		cameraType = camera.CameraType,
		cameraCFrame = camera.CFrame,
		promptsWereEnabled = ProximityPromptService.Enabled,
	}
	session = current
	ProximityPromptService.Enabled = false
	root.Anchored = true -- the player stays at the PC while the camera is away
	ThemeSky.Apply(Themes.Get(snapshot.theme), snapshot.pcTiers.gpu)
	showWorld(current)
	for _, spot in Placements.GetFree(snapshot.picks, snapshot.layout, featureId) do
		addMarker(current, spot)
	end
	refreshCard(current)
	gui.Enabled = true

	table.insert(current.connections, humanoid.Died:Connect(SpotPicker.Cancel))
	table.insert(current.connections, localPlayer.CharacterRemoving:Connect(SpotPicker.Cancel))

	local points = getViewPoints(current)
	local clock = 0
	RunService:BindToRenderStep(CAMERA_BINDING, Enum.RenderPriority.Last.Value, function(dt: number)
		clock += dt
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = getView(current, points, camera.ViewportSize, camera.FieldOfView)
		current.stepWorld(dt)
		local hovered = if UserInputService:GetLastInputType() == Enum.UserInputType.Touch
			then nil
			else findMarker(current, UserInputService:GetMouseLocation())
		local inset = GuiService:GetGuiInset()
		local pulse = 0.55 + math.sin(clock * 3.5) * 0.15
		for _, marker in current.markers do
			local isChosen = marker.spot == current.chosen
			for _, part in marker.parts do
				part.Transparency = if isChosen then 1 elseif marker == hovered then 0.25 else pulse
			end
			for _, outline in marker.outlines do
				outline.Color3 = if isChosen then CHOSEN else FREE
				outline.LineThickness = if isChosen or marker == hovered then 0.12 else 0.06
			end
			local place = camera:WorldToViewportPoint(getSignPoint(marker))
			marker.label.Position = UDim2.fromOffset(place.X - inset.X, place.Y - inset.Y)
			marker.label.Visible = place.Z > 0
			marker.label.BackgroundColor3 = if isChosen then Paper.STICKY else Paper.CARD
		end
	end)
	return true
end

function SpotPicker.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "SpotPickerUI"
	gui.DisplayOrder = 6
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- Catches every tap while picking, so cables and furniture never react. Modal frees the cursor.
	local catcher = Instance.new("TextButton")
	catcher.Name = "TapCatcher"
	catcher.AutoButtonColor = false
	catcher.BackgroundTransparency = 1
	catcher.Modal = true
	catcher.Size = UDim2.fromScale(1, 1)
	catcher.Text = ""
	catcher.Activated:Connect(function(input: InputObject)
		local current = session
		if current then
			local inset = GuiService:GetGuiInset()
			local marker = findMarker(current, Vector2.new(input.Position.X, input.Position.Y) + inset)
			if marker then
				choose(current, marker)
			end
		end
	end)
	catcher.Parent = gui

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Active = true
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 14)
	card.Size = UDim2.fromOffset(340, 112)
	card.ZIndex = 2
	Paper.StylePanel(card, Paper.CARD)
	Paper.Tape(card, UDim2.fromScale(0.5, 0), 1.5, 90)
	card.Parent = gui

	titleLabel = Paper.Label(card, "", Paper.MARKER, 18, Paper.INK)
	titleLabel.Position = UDim2.fromOffset(10, 10)
	titleLabel.Size = UDim2.new(1, -20, 0, 22)
	titleLabel.TextXAlignment = Enum.TextXAlignment.Center
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	noteLabel = Paper.Label(card, "", Paper.HAND, 18, Paper.MUTED)
	noteLabel.Position = UDim2.fromOffset(10, 33)
	noteLabel.Size = UDim2.new(1, -20, 0, 22)
	noteLabel.TextXAlignment = Enum.TextXAlignment.Center

	confirmButton = Paper.Button(card, "ConfirmButton", "", 18, Paper.GREEN_TAG)
	confirmButton.Position = UDim2.fromOffset(10, 62)
	confirmButton.Size = UDim2.new(0.62, -14, 0, 40)
	confirmButton.Activated:Connect(function()
		local current = session
		if current and current.chosen then
			close(current.chosen.id, true)
		end
	end)
	local cancelButton = Paper.Button(card, "CancelButton", "Cancel", 18, Paper.OFF_TAG)
	cancelButton.Position = UDim2.new(0.62, 4, 0, 62)
	cancelButton.Size = UDim2.new(0.38, -14, 0, 40)
	cancelButton.Activated:Connect(function()
		close(nil, true)
	end)

	gui.Parent = localPlayer:WaitForChild("PlayerGui")
end

return SpotPicker
