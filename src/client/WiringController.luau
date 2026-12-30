--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

type PortTarget = {
	attachment: Attachment,
	deviceId: string,
	portId: string,
	portType: Types.PortType,
}

local WiringController = {}

local localPlayer = Players.LocalPlayer
local initialized = false
local currentSnapshot: Types.PlotSnapshot? = nil

local activeStartPort: PortTarget? = nil
local previewFolder: Folder? = nil
local previewSegments: { Part } = {}
local previewJoints: { Part } = {}
local previewPlug: Part? = nil
local renderConn: RBXScriptConnection? = nil
local portMarkers: { [Attachment]: BillboardGui } = {}
local PREVIEW_SEGMENTS = 12

local function makePortKey(deviceId: string, portId: string): string
	return `{deviceId}:{portId}`
end

local function isPortOccupied(deviceId: string, portId: string): (boolean, boolean)
	if not currentSnapshot then
		return false, false
	end
	local key = makePortKey(deviceId, portId)
	for _, conn in currentSnapshot.connections do
		local keyA = makePortKey(conn.a.deviceId, conn.a.portId)
		local keyB = makePortKey(conn.b.deviceId, conn.b.portId)
		if keyA == key or keyB == key then
			return true, conn.locked
		end
	end
	return false, false
end

local function getPortTarget(attachment: Attachment): PortTarget?
	local ownerId = attachment:GetAttribute(Config.ATTR_OWNER_USER_ID)
	if ownerId ~= localPlayer.UserId then
		return nil
	end
	local deviceId = attachment:GetAttribute(Config.ATTR_DEVICE_ID)
	local portId = attachment:GetAttribute(Config.ATTR_PORT_ID)
	local portType = attachment:GetAttribute(Config.ATTR_PORT_TYPE)
	if typeof(deviceId) ~= "string" or typeof(portId) ~= "string" then
		return nil
	end
	if portType ~= "Power" and portType ~= "Ethernet" then
		return nil
	end
	return {
		attachment = attachment,
		deviceId = deviceId,
		portId = portId,
		portType = portType :: Types.PortType,
	}
end

local function getOrCreateMarker(attachment: Attachment, portType: Types.PortType): BillboardGui
	local existing = portMarkers[attachment]
	if existing and existing.Parent then
		return existing
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "PortMarker"
	gui.Size = UDim2.fromOffset(14, 14)
	gui.AlwaysOnTop = false
	gui.MaxDistance = Config.PORT_INTERACT_DISTANCE
	gui.Adornee = attachment

	local dot = Instance.new("TextLabel")
	dot.Name = "Dot"
	dot.Size = UDim2.fromScale(1, 1)
	dot.BackgroundColor3 = Config.CABLE_COLORS[portType]
	dot.BackgroundTransparency = 0.25
	dot.BorderSizePixel = 0
	dot.Font = Enum.Font.SourceSansBold
	dot.Text = if portType == "Power" then "P" else "E"
	dot.TextColor3 = Color3.fromRGB(16, 18, 24)
	dot.TextSize = 10
	dot.Parent = gui

	local corner = Instance.new("UICorner")
	-- Distinguish shapes as well as color: rounded square for Power, circle for Ethernet
	corner.CornerRadius = if portType == "Power" then UDim.new(0, 3) else UDim.new(1, 0)
	corner.Parent = dot

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.fromRGB(30, 32, 36)
	stroke.Parent = dot

	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	portMarkers[attachment] = gui
	return gui
end

local function updatePortHighlights()
	for attachment, gui in portMarkers do
		if not attachment.Parent then
			gui:Destroy()
			portMarkers[attachment] = nil
		end
	end

	for _, instance in CollectionService:GetTagged(Config.PORT_TAG) do
		if not instance:IsA("Attachment") then
			continue
		end
		local target = getPortTarget(instance)
		if not target then
			local old = portMarkers[instance]
			if old then
				old:Destroy()
				portMarkers[instance] = nil
			end
			continue
		end

		local gui = getOrCreateMarker(instance, target.portType)
		local dot = gui:FindFirstChild("Dot")
		if dot and dot:IsA("TextLabel") then
			local occupied = isPortOccupied(target.deviceId, target.portId)
			if activeStartPort then
				if activeStartPort.attachment == instance then
					dot.BackgroundColor3 = Color3.new(1, 1, 1)
					gui.Size = UDim2.fromOffset(22, 22)
				elseif activeStartPort.portType == target.portType and not occupied then
					dot.BackgroundColor3 = Config.HIGHLIGHT_COMPATIBLE_COLOR
					gui.Size = UDim2.fromOffset(22, 22)
				else
					dot.BackgroundColor3 = Config.HIGHLIGHT_OCCUPIED_COLOR
					gui.Size = UDim2.fromOffset(14, 14)
				end
			else
				dot.BackgroundColor3 = Config.CABLE_COLORS[target.portType]
				gui.Size = if occupied then UDim2.fromOffset(16, 16) else UDim2.fromOffset(20, 20)
			end
		end
	end
end

local function findNearestPortToRay(screenPos: Vector2): PortTarget?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end

	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local bestTarget: PortTarget? = nil
	local bestScore = 1.6 -- studs from pointer ray

	for _, instance in CollectionService:GetTagged(Config.PORT_TAG) do
		if not instance:IsA("Attachment") then
			continue
		end
		local target = getPortTarget(instance)
		if not target then
			continue
		end

		local worldPos = instance.WorldPosition
		local camDist = (worldPos - camera.CFrame.Position).Magnitude
		if camDist > Config.PORT_INTERACT_DISTANCE + 12 then
			continue
		end

		local toPoint = worldPos - ray.Origin
		local projection = toPoint:Dot(ray.Direction)
		if projection <= 0 then
			continue
		end

		local closestPoint = ray.Origin + ray.Direction * projection
		local distToRay = (worldPos - closestPoint).Magnitude
		if distToRay < bestScore then
			bestScore = distToRay
			bestTarget = target
		end
	end

	return bestTarget
end

local function getPointerWorldPoint(screenPos: Vector2, fallbackPos: Vector3): Vector3
	local camera = Workspace.CurrentCamera
	if not camera then
		return fallbackPos
	end
	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	if localPlayer.Character then
		params.FilterDescendantsInstances = { localPlayer.Character }
	end
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 40, params)
	if hit then
		return hit.Position
	end
	return ray.Origin + ray.Direction * math.min(12, (fallbackPos - camera.CFrame.Position).Magnitude)
end

local function ensurePreviewObjects()
	if previewFolder and previewFolder.Parent then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "LocalWirePreview"
	folder.Parent = Workspace
	previewFolder = folder
	table.clear(previewSegments)
	table.clear(previewJoints)

	for i = 1, PREVIEW_SEGMENTS do
		local seg = Instance.new("Part")
		seg.Name = `PreviewSeg_{i}`
		seg.Shape = Enum.PartType.Cylinder
		seg.Anchored = true
		seg.CanCollide = false
		seg.CanQuery = false
		seg.CanTouch = false
		seg.Transparency = 0
		seg.Material = Enum.Material.Rubber
		seg.Size = Vector3.new(0.2, 0.12, 0.12)
		seg.Parent = folder
		table.insert(previewSegments, seg)

		if i < PREVIEW_SEGMENTS then
			local joint = Instance.new("Part")
			joint.Name = `PreviewJoint_{i}`
			joint.Shape = Enum.PartType.Ball
			joint.Anchored = true
			joint.CanCollide = false
			joint.CanQuery = false
			joint.CanTouch = false
			joint.Transparency = 0
			joint.Material = Enum.Material.Rubber
			joint.Size = Vector3.new(0.12, 0.12, 0.12)
			joint.Parent = folder
			table.insert(previewJoints, joint)
		end
	end

	local plug = Instance.new("Part")
	plug.Name = "PreviewPlug"
	plug.Anchored = true
	plug.CanCollide = false
	plug.CanQuery = false
	plug.CanTouch = false
	plug.Transparency = 0
	plug.Material = Enum.Material.SmoothPlastic
	plug.Size = Vector3.new(0.2, 0.18, 0.3)
	plug.Parent = folder
	previewPlug = plug
end

local function setPreviewVisible(visible: boolean)
	local t = if visible then 0 else 1
	for _, seg in previewSegments do
		seg.Transparency = t
	end
	for _, joint in previewJoints do
		joint.Transparency = t
	end
	if previewPlug then
		previewPlug.Transparency = t
	end
end

local function stopDragging()
	activeStartPort = nil
	setPreviewVisible(false)
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	updatePortHighlights()
end

local function startDragging(port: PortTarget)
	ensurePreviewObjects()
	activeStartPort = port

	local diameter = if port.portType == "Power" then 0.16 else 0.11
	local jacketColor = if port.portType == "Power"
		then Color3.fromRGB(186, 142, 42)
		else Color3.fromRGB(38, 108, 198)
	for _, seg in previewSegments do
		seg.Color = jacketColor
	end
	for _, joint in previewJoints do
		joint.Color = jacketColor
		joint.Size = Vector3.new(diameter, diameter, diameter)
	end
	if previewPlug then
		previewPlug.Size = if port.portType == "Power"
			then Vector3.new(0.24, 0.24, 0.32)
			else Vector3.new(0.18, 0.16, 0.28)
		previewPlug.Color = if port.portType == "Power"
			then Color3.fromRGB(38, 40, 44)
			else Color3.fromRGB(48, 96, 168)
	end
	setPreviewVisible(true)

	if renderConn then
		renderConn:Disconnect()
	end
	renderConn = RunService.RenderStepped:Connect(function()
		local startPort = activeStartPort
		if not startPort or not startPort.attachment.Parent then
			stopDragging()
			return
		end

		local pointerPos = UserInputService:GetMouseLocation()
		local snapTarget = findNearestPortToRay(pointerPos)
		local p0 = startPort.attachment.WorldPosition
		local p1 = if snapTarget and snapTarget.portType == startPort.portType and snapTarget.attachment ~= startPort.attachment
			then snapTarget.attachment.WorldPosition
			else getPointerWorldPoint(pointerPos, p0)

		local span = (p1 - p0).Magnitude
		local sag = math.clamp(span * 0.2, 0.25, 1.8)
		local points: { Vector3 } = {}
		for i = 0, PREVIEW_SEGMENTS do
			local u = i / PREVIEW_SEGMENTS
			local pt = p0:Lerp(p1, u)
			table.insert(points, Vector3.new(pt.X, pt.Y - 4 * u * (1 - u) * sag, pt.Z))
		end

		for i = 1, PREVIEW_SEGMENTS do
			local a = points[i]
			local b = points[i + 1]
			local delta = b - a
			local seg = previewSegments[i]
			if delta.Magnitude > 0.005 then
				local dir = delta.Unit
				local up = if math.abs(dir.Y) > 0.95 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
				local zAxis = dir:Cross(up).Unit
				local yAxis = zAxis:Cross(dir).Unit
				seg.Size = Vector3.new(delta.Magnitude, diameter, diameter)
				seg.CFrame = CFrame.fromMatrix((a + b) * 0.5, dir, yAxis, zAxis)
			end
			if i < PREVIEW_SEGMENTS then
				previewJoints[i].Position = b
			end
		end

		if previewPlug then
			local endDir = points[#points] - points[#points - 1]
			local safeDir = if endDir.Magnitude > 0.001 then endDir.Unit else Vector3.new(0, 0, -1)
			previewPlug.CFrame = CFrame.lookAt(p1, p1 + safeDir)
		end
	end)

	updatePortHighlights()
end

local function handlePointerActivate(screenPos: Vector2)
	if
		localPlayer:GetAttribute("InLayoutEditMode") == true
		or localPlayer:GetAttribute("IsCarryingHardware") == true
	then
		return
	end
	local clickedPort = findNearestPortToRay(screenPos)
	local startPort = activeStartPort

	if not startPort then
		if not clickedPort then
			return
		end
		local occupied, locked = isPortOccupied(clickedPort.deviceId, clickedPort.portId)
		if occupied then
			if not locked then
				Remotes.Get().DisconnectCable:FireServer(clickedPort.deviceId, clickedPort.portId)
			end
			return
		end
		startDragging(clickedPort)
		return
	end

	if not clickedPort or clickedPort.attachment == startPort.attachment then
		stopDragging()
		return
	end

	if clickedPort.portType == startPort.portType then
		local occupied = isPortOccupied(clickedPort.deviceId, clickedPort.portId)
		if not occupied then
			Remotes.Get().ConnectCable:FireServer(
				startPort.deviceId,
				startPort.portId,
				clickedPort.deviceId,
				clickedPort.portId
			)
		end
	end
	stopDragging()
end

function WiringController.GetSnapshot(): Types.PlotSnapshot?
	return currentSnapshot
end

function WiringController.Init()
	if initialized then
		return
	end
	initialized = true

	local remotes = Remotes.Get()
	remotes.PlotStateUpdated.OnClientEvent:Connect(function(snapshot: Types.PlotSnapshot)
		currentSnapshot = snapshot
		updatePortHighlights()
		print(
			`[WiringController] Plot '{snapshot.plotId}' updated: `
				.. `{snapshot.onlineServers} online server(s), {snapshot.totalCapacity} NPC slot(s)`
		)
	end)

	task.spawn(function()
		local initial = remotes.GetPlotState:InvokeServer()
		if initial then
			currentSnapshot = initial :: Types.PlotSnapshot
			updatePortHighlights()
		end
	end)

	CollectionService:GetInstanceAddedSignal(Config.PORT_TAG):Connect(function()
		updatePortHighlights()
	end)
	CollectionService:GetInstanceRemovedSignal(Config.PORT_TAG):Connect(function()
		updatePortHighlights()
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			handlePointerActivate(UserInputService:GetMouseLocation())
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.Escape then
			if activeStartPort then
				stopDragging()
			end
		end
	end)

	UserInputService.TouchTapInWorld:Connect(function(touchPosition: Vector2, processedByUI: boolean)
		if processedByUI then
			return
		end
		handlePointerActivate(touchPosition)
	end)

	updatePortHighlights()
end

return WiringController
