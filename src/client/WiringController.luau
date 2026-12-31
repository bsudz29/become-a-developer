--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CableGeometry = require(ReplicatedStorage.Shared.CableGeometry)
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
local occupiedPorts: { [string]: boolean } = {}

local activeStartPort: PortTarget? = nil
local mouseDragStart: { port: PortTarget, position: Vector2 }? = nil
local lastTouchPosition: Vector2? = nil
local requestSequence = 0
local pendingRequest: number? = nil
local previewFolder: Folder? = nil
local previewSegments: { Part } = {}
local previewJoints: { Part } = {}
local previewPlug: Part? = nil
local renderConn: RBXScriptConnection? = nil
local portMarkers: { [Attachment]: BillboardGui } = {}

local function makePortKey(deviceId: string, portId: string): string
	return `{deviceId}:{portId}`
end

local function isPortOccupied(deviceId: string, portId: string): (boolean, boolean)
	local locked = occupiedPorts[makePortKey(deviceId, portId)]
	return locked ~= nil, locked == true
end

local function isSamePort(a: PortTarget, b: PortTarget): boolean
	return a.deviceId == b.deviceId and a.portId == b.portId
end

local function canConnect(startPort: PortTarget, target: PortTarget): boolean
	return startPort.deviceId ~= target.deviceId
		and startPort.portType == target.portType
		and not isPortOccupied(target.deviceId, target.portId)
end

local function getPortTarget(attachment: Attachment): PortTarget?
	if not attachment:IsDescendantOf(Workspace) then
		return nil
	end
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
	gui.AlwaysOnTop = true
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
		if not attachment:IsDescendantOf(Workspace) or not CollectionService:HasTag(attachment, Config.PORT_TAG) then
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
			local startPort = activeStartPort
			if startPort then
				if isSamePort(startPort, target) then
					startPort.attachment = instance
					dot.BackgroundColor3 = Color3.new(1, 1, 1)
					gui.Size = UDim2.fromOffset(22, 22)
					gui.Enabled = true
				elseif canConnect(startPort, target) then
					dot.BackgroundColor3 = Config.HIGHLIGHT_COMPATIBLE_COLOR
					gui.Size = UDim2.fromOffset(24, 24)
					gui.Enabled = true
				else
					gui.Enabled = false
				end
			else
				dot.BackgroundColor3 = if occupied then Config.HIGHLIGHT_OCCUPIED_COLOR else Config.CABLE_COLORS[target.portType]
				gui.Size = if occupied then UDim2.fromOffset(16, 16) else UDim2.fromOffset(20, 20)
				gui.Enabled = true
			end
		end
	end
end

local function findPortAtPointer(screenPos: Vector2, startPort: PortTarget?): PortTarget?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end

	local bestTarget: PortTarget? = nil
	local radius = if lastTouchPosition then 34 else 24
	local bestScore = math.huge

	for _, instance in CollectionService:GetTagged(Config.PORT_TAG) do
		if not instance:IsA("Attachment") then
			continue
		end
		local target = getPortTarget(instance)
		if not target then
			continue
		end

		if startPort and not canConnect(startPort, target) and not isSamePort(startPort, target) then
			continue
		end
		local worldPos = instance.WorldPosition
		local camDist = (worldPos - camera.CFrame.Position).Magnitude
		if camDist > Config.PORT_INTERACT_DISTANCE then
			continue
		end

		local point, onScreen = camera:WorldToViewportPoint(worldPos)
		if not onScreen then
			continue
		end

		local distance = (Vector2.new(point.X, point.Y) - screenPos).Magnitude
		local score = distance + camDist * 0.02
		if distance <= radius and score < bestScore then
			bestScore = score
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
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * (Config.PORT_INTERACT_DISTANCE + 12), params)
	if hit then
		return hit.Position + hit.Normal * 0.1
	end
	return ray.Origin + ray.Direction * math.clamp((fallbackPos - camera.CFrame.Position).Magnitude, 4, 18)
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

	for i = 1, CableGeometry.MAX_SEGMENTS do
		local seg = Instance.new("Part")
		seg.Name = `PreviewSeg_{i}`
		seg.Shape = Enum.PartType.Cylinder
		seg.Anchored = true
		seg.CanCollide = false
		seg.CanQuery = false
		seg.CanTouch = false
		seg.Transparency = 1
		seg.CastShadow = false
		seg.Material = Enum.Material.Rubber
		seg.Size = Vector3.new(0.2, 0.12, 0.12)
		seg.Parent = folder
		table.insert(previewSegments, seg)

		if i < CableGeometry.MAX_SEGMENTS then
			local joint = Instance.new("Part")
			joint.Name = `PreviewJoint_{i}`
			joint.Shape = Enum.PartType.Ball
			joint.Anchored = true
			joint.CanCollide = false
			joint.CanQuery = false
			joint.CanTouch = false
			joint.Transparency = 1
			joint.CastShadow = false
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
	plug.Transparency = 1
	plug.CastShadow = false
	plug.Material = Enum.Material.SmoothPlastic
	plug.Size = Vector3.new(0.2, 0.18, 0.3)
	plug.Parent = folder
	previewPlug = plug
end

local function hidePreview()
	for _, seg in previewSegments do
		seg.Transparency = 1
	end
	for _, joint in previewJoints do
		joint.Transparency = 1
	end
	if previewPlug then
		previewPlug.Transparency = 1
	end
end

local function stopDragging()
	activeStartPort = nil
	mouseDragStart = nil
	pendingRequest = nil
	hidePreview()
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	updatePortHighlights()
end

local function startDragging(port: PortTarget)
	ensurePreviewObjects()
	activeStartPort = port

	local diameter = CableGeometry.GetDiameter(port.portType)
	local jacketColor = CableGeometry.GetJacketColor(port.portType)
	local sourceFrame = CableGeometry.GetSocketFrame(port.attachment)
	local surfaceParams: RaycastParams? = nil
	local ancestor = port.attachment.Parent
	while ancestor do
		if ancestor:IsA("Model") and ancestor:GetAttribute(Config.ATTR_PLOT_ID) ~= nil then
			surfaceParams = CableGeometry.GetSurfaceParams(ancestor)
			break
		end
		ancestor = ancestor.Parent
	end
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

	local elapsed = math.huge
	renderConn = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed < 1 / 30 then
			return
		end
		elapsed = 0
		if port.attachment:IsDescendantOf(Workspace) then
			sourceFrame = CableGeometry.GetSocketFrame(port.attachment)
		end
		local pointerPos = lastTouchPosition or UserInputService:GetMouseLocation()
		local snapTarget = findPortAtPointer(pointerPos, port)
		local targetFrame = if snapTarget and not isSamePort(port, snapTarget)
			then CableGeometry.GetSocketFrame(snapTarget.attachment)
			else nil
		local endpoint = if targetFrame then targetFrame.Position else getPointerWorldPoint(pointerPos, sourceFrame.Position)
		local points = CableGeometry.GetPoints(
			sourceFrame,
			endpoint,
			targetFrame,
			diameter,
			surfaceParams,
			port.attachment,
			if targetFrame and snapTarget then snapTarget.attachment else nil
		)

		for i, segment in previewSegments do
			local a = points[i]
			local b = points[i + 1]
			local joint = previewJoints[i]
			segment.Transparency = if b and CableGeometry.PositionSegment(segment, a, b, diameter) then 0 else 1
			if joint then
				local showJoint = i + 1 < #points
				joint.Transparency = if showJoint then 0 else 1
				if showJoint then
					joint.Position = b
				end
			end
		end

		if previewPlug then
			if targetFrame then
				previewPlug.CFrame = targetFrame * CFrame.new(0, 0, -0.14)
			else
				local endDir = points[#points] - points[#points - 1]
				local dir = if endDir.Magnitude > 0.001 then endDir.Unit else sourceFrame.LookVector
				previewPlug.CFrame = CFrame.lookAlong(endpoint, dir, if math.abs(dir.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
			end
			previewPlug.Transparency = 0
		end
	end)

	updatePortHighlights()
end

local function isPlacementActive(): boolean
	return localPlayer:GetAttribute("InLayoutEditMode") == true
		or localPlayer:GetAttribute("IsCarryingHardware") == true
end

local function showWiringMessage(message: string)
	pcall(function()
		StarterGui:SetCore("SendNotification", { Title = "Wiring", Text = message, Duration = 3 })
	end)
end

local function requestConnection(startPort: PortTarget, target: PortTarget)
	requestSequence += 1
	local requestId = requestSequence
	pendingRequest = requestId
	Remotes.Get().ConnectCable:FireServer(startPort.deviceId, startPort.portId, target.deviceId, target.portId, requestId)
	task.delay(5, function()
		if pendingRequest == requestId then
			pendingRequest = nil
			showWiringMessage("The connection timed out. Check the ports and try again.")
		end
	end)
end

local function handlePointerActivate(screenPos: Vector2): PortTarget?
	if not currentSnapshot or isPlacementActive() or pendingRequest then
		return nil
	end
	local startPort = activeStartPort
	local clickedPort = findPortAtPointer(screenPos, startPort)
	if not clickedPort then
		return nil
	end

	if not startPort then
		local occupied, locked = isPortOccupied(clickedPort.deviceId, clickedPort.portId)
		if occupied then
			if not locked then
				Remotes.Get().DisconnectCable:FireServer(clickedPort.deviceId, clickedPort.portId)
			else
				showWiringMessage("This cable is locked in place.")
			end
			return nil
		end
		startDragging(clickedPort)
		return clickedPort
	end

	if isSamePort(startPort, clickedPort) then
		stopDragging()
	else
		requestConnection(startPort, clickedPort)
	end
	return nil
end

local function applySnapshot(snapshot: Types.PlotSnapshot)
	currentSnapshot = snapshot
	table.clear(occupiedPorts)
	for _, cable in snapshot.connections do
		occupiedPorts[makePortKey(cable.a.deviceId, cable.a.portId)] = cable.locked
		occupiedPorts[makePortKey(cable.b.deviceId, cable.b.portId)] = cable.locked
	end
	if activeStartPort and not pendingRequest and isPortOccupied(activeStartPort.deviceId, activeStartPort.portId) then
		stopDragging()
	else
		updatePortHighlights()
	end
end

function WiringController.GetSnapshot(): Types.PlotSnapshot?
	return currentSnapshot
end

function WiringController.Init()
	if initialized then
		return
	end
	initialized = true
	localPlayer:GetAttributeChangedSignal(Config.ATTR_REBIRTH_LEVEL):Connect(stopDragging)
	for _, attribute in { "InLayoutEditMode", "IsCarryingHardware" } do
		localPlayer:GetAttributeChangedSignal(attribute):Connect(function()
			if activeStartPort and isPlacementActive() then
				stopDragging()
			end
		end)
	end

	local remotes = Remotes.Get()
	remotes.PlotStateUpdated.OnClientEvent:Connect(applySnapshot)
	remotes.ConnectCable.OnClientEvent:Connect(function(requestId: number, result: Types.ActionResult)
		if pendingRequest ~= requestId then
			return
		end
		pendingRequest = nil
		local startPort = activeStartPort
		if result.ok or (startPort and isPortOccupied(startPort.deviceId, startPort.portId)) then
			stopDragging()
		end
		if not result.ok then
			showWiringMessage(result.error or "Could not connect those ports.")
		end
	end)

	task.spawn(function()
		local initial = remotes.GetPlotState:InvokeServer()
		if initial and not currentSnapshot then
			applySnapshot(initial :: Types.PlotSnapshot)
		end
	end)

	CollectionService:GetInstanceAddedSignal(Config.PORT_TAG):Connect(function()
		task.defer(updatePortHighlights)
	end)
	CollectionService:GetInstanceRemovedSignal(Config.PORT_TAG):Connect(function()
		updatePortHighlights()
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if input.KeyCode == Enum.KeyCode.Escape and activeStartPort then
			stopDragging()
			return
		end
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			lastTouchPosition = nil
			local position = UserInputService:GetMouseLocation()
			local source = handlePointerActivate(position)
			mouseDragStart = if source then { port = source, position = position } else nil
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject, gameProcessed: boolean)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local drag = mouseDragStart
		mouseDragStart = nil
		local position = UserInputService:GetMouseLocation()
		if drag and drag.port == activeStartPort and not gameProcessed and not isPlacementActive()
			and (position - drag.position).Magnitude >= 8
		then
			local target = findPortAtPointer(position, drag.port)
			if target and not isSamePort(drag.port, target) then
				requestConnection(drag.port, target)
			end
		end
	end)

	UserInputService.TouchTapInWorld:Connect(function(touchPosition: Vector2, processedByUI: boolean)
		if processedByUI then
			return
		end
		lastTouchPosition = touchPosition
		handlePointerActivate(touchPosition)
	end)

	updatePortHighlights()
end

return WiringController
