--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CableGeometry = require(ReplicatedStorage.Shared.CableGeometry)
local CablePlugs = require(ReplicatedStorage.Shared.CablePlugs)
local CableRope = require(ReplicatedStorage.Shared.CableRope)
local CableRoute = require(ReplicatedStorage.Shared.CableRoute)
local Config = require(ReplicatedStorage.Shared.Config)
local Racks = require(ReplicatedStorage.Shared.Racks)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local PlotService = require(script.Parent.PlotService)
local SaveData = require(script.Parent.SaveData)

type DeviceRecord = {
	deviceId: string,
	deviceType: Types.DeviceType,
	model: Model,
	isPowerSource: boolean,
	slotCapacity: number,
	bootProblem: string?, -- why an assembled machine cannot run; nil means it can boot
	ports: { [string]: PortRecord },
}

type PortRecord = {
	deviceId: string,
	portId: string,
	portType: Types.PortType,
	attachment: Attachment,
	occupiedByConnectionId: string?,
}

type CableVisual = {
	folder: Folder,
	points: { Vector3 },
}

type PlotWiringState = {
	plot: PlotService.PlotRecord,
	devices: { [string]: DeviceRecord },
	connections: { [string]: Types.CableConnection },
	cableVisuals: { [string]: CableVisual },
	cablesFolder: Folder,
	surfaceParams: RaycastParams,
	lastSnapshot: Types.PlotSnapshot?,
}

type StateChangedCallback = (player: Player, snapshot: Types.PlotSnapshot) -> ()

local WiringService = {}

local statesByUserId: { [number]: PlotWiringState } = {}
local stateChangedCallbacks: { StateChangedCallback } = {}
local nextConnectionSeq = 0
local initialized = false

local function isValidPortType(value: any): boolean
	return value == "Power" or value == "Ethernet"
end

local function isValidDeviceType(value: any): boolean
	return value == "Computer"
		or value == "Battery"
		or value == "Potato"
		or value == "Server"
		or value == "Switch"
		or value == "Outlet"
		or value == "Rack"
		or value == "Shelf"
end

local CABLE_MOVE_MARGIN = 0.6 -- cables this close to equipment are laid again when it moves away
local SETTLE_STEPS = 110 -- how long a new cable falls before it is shown

local function makePortKey(deviceId: string, portId: string): string
	return `{deviceId}:{portId}`
end

local function parsePortKey(key: string): (string?, string?)
	local sep = string.find(key, ":", 1, true)
	if not sep then
		return nil, nil
	end
	local deviceId = string.sub(key, 1, sep - 1)
	local portId = string.sub(key, sep + 1)
	if deviceId == "" or portId == "" then
		return nil, nil
	end
	return deviceId, portId
end

local function findDeviceModelForAttachment(attachment: Attachment, plotModel: Model): Model?
	local current: Instance? = attachment.Parent
	while current and current ~= plotModel do
		if current:IsA("Model") then
			if
				CollectionService:HasTag(current, Config.DEVICE_TAG)
				or current:GetAttribute(Config.ATTR_DEVICE_TYPE) ~= nil
				or current:GetAttribute(Config.ATTR_DEVICE_ID) ~= nil
			then
				return current
			end
		end
		current = current.Parent
	end

	-- Fallback: nearest Model inside the plot
	current = attachment.Parent
	while current and current ~= plotModel do
		if current:IsA("Model") then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function resolveDeviceType(model: Model): Types.DeviceType?
	local attr = model:GetAttribute(Config.ATTR_DEVICE_TYPE)
	if typeof(attr) == "string" and isValidDeviceType(attr) then
		return attr :: Types.DeviceType
	end
	if isValidDeviceType(model.Name) then
		return model.Name :: Types.DeviceType
	end
	return nil
end

local function registerDevice(state: PlotWiringState, model: Model): DeviceRecord?
	local existingId = model:GetAttribute(Config.ATTR_DEVICE_ID)
	local deviceId: string
	if typeof(existingId) == "string" and existingId ~= "" then
		deviceId = existingId
	else
		deviceId = model.Name
		model:SetAttribute(Config.ATTR_DEVICE_ID, deviceId)
	end

	local existing = state.devices[deviceId]
	if existing then
		return existing
	end

	local deviceType = resolveDeviceType(model)
	if not deviceType then
		warn(`[WiringService] Device '{model:GetFullName()}' is missing a valid DeviceType attribute.`)
		return nil
	end

	local powerAttr = model:GetAttribute(Config.ATTR_IS_POWER_SOURCE)
	local isPowerSource = if typeof(powerAttr) == "boolean"
		then powerAttr
		else Config.DEFAULT_POWER_SOURCES[deviceType] == true

	local slotAttr = model:GetAttribute(Config.ATTR_SLOT_CAPACITY)
	local slotCapacity = if typeof(slotAttr) == "number"
		then math.max(0, math.floor(slotAttr))
		elseif deviceType == "Server" then Config.DEFAULT_SERVER_SLOTS
		else 0

	model:SetAttribute(Config.ATTR_OWNER_USER_ID, state.plot.ownerUserId)

	local record: DeviceRecord = {
		deviceId = deviceId,
		deviceType = deviceType,
		model = model,
		isPowerSource = isPowerSource,
		slotCapacity = slotCapacity,
		ports = {},
	}
	state.devices[deviceId] = record
	return record
end

local function buildCableVisual(state: PlotWiringState, conn: Types.CableConnection, attA: Attachment, attB: Attachment)
	local cableFolder = Instance.new("Folder")
	cableFolder.Name = conn.id
	local socketA = CableGeometry.GetSocketFrame(attA)
	local socketB = CableGeometry.GetSocketFrame(attB)
	local diameter = CableGeometry.GetDiameter(conn.portType)
	local jacketColor = CableGeometry.GetJacketColor(conn.portType)
	local rope = CableRope.New(socketA, socketB, diameter, state.surfaceParams, attA, attB)
	CableRope.Step(rope, socketA, socketB, SETTLE_STEPS)
	CableRope.Finish(rope)
	local points = CableRope.GetPoints(rope)

	for i = 1, #points - 1 do
		local segment = Instance.new("Part")
		segment.Name = `Seg_{i}`
		segment.Shape = Enum.PartType.Cylinder
		segment.Anchored = true
		segment.CanCollide = false
		segment.CanQuery = false
		segment.CanTouch = false
		segment.Material = Enum.Material.SmoothPlastic
		segment.Color = jacketColor
		if CableGeometry.PositionSegment(segment, points[i], points[i + 1], diameter) then
			segment.Parent = cableFolder
		else
			segment:Destroy()
		end
	end

	for name, socket in { PlugA = { socketA, attA }, PlugB = { socketB, attB } } :: { [string]: { any } } do
		local plug = CablePlugs.Create(conn.portType, socket[2])
		plug.Name = name
		plug:PivotTo(socket[1])
		plug.Parent = cableFolder
	end
	cableFolder.Parent = state.cablesFolder

	state.cableVisuals[conn.id] = {
		folder = cableFolder,
		points = points,
	}
end

local function destroyCableVisual(state: PlotWiringState, connectionId: string)
	local visual = state.cableVisuals[connectionId]
	if not visual then
		return
	end
	visual.folder:Destroy()
	state.cableVisuals[connectionId] = nil
end

local function isNearBox(points: { Vector3 }, frame: CFrame, size: Vector3): boolean
	local half = size * 0.5 + Vector3.one * CABLE_MOVE_MARGIN
	for _, point in points do
		local offset = frame:PointToObjectSpace(point):Abs()
		if offset.X < half.X and offset.Y < half.Y and offset.Z < half.Z then
			return true
		end
	end
	return false
end

local function recomputeAndBroadcast(state: PlotWiringState)
	-- Build adjacency lists separated by port type
	local powerAdj: { [string]: { string } } = {}
	local ethAdj: { [string]: { string } } = {}

	for deviceId in state.devices do
		powerAdj[deviceId] = {}
		ethAdj[deviceId] = {}
	end

	for _, conn in state.connections do
		if state.devices[conn.a.deviceId] and state.devices[conn.b.deviceId] then
			if conn.portType == "Power" then
				table.insert(powerAdj[conn.a.deviceId], conn.b.deviceId)
				table.insert(powerAdj[conn.b.deviceId], conn.a.deviceId)
			elseif conn.portType == "Ethernet" then
				table.insert(ethAdj[conn.a.deviceId], conn.b.deviceId)
				table.insert(ethAdj[conn.b.deviceId], conn.a.deviceId)
			end
		end
	end

	-- A server in a rack shares the rack's power and network without cables.
	for deviceId, device in state.devices do
		local rackId = device.model:GetAttribute(Config.ATTR_RACK_ID)
		local rack = if typeof(rackId) == "string" then state.devices[rackId] else nil
		if rack and rack.deviceType == "Rack" then
			for _, adjacency in { powerAdj, ethAdj } do
				table.insert(adjacency[deviceId], rackId)
				table.insert(adjacency[rackId], deviceId)
			end
		end
	end

	-- Pass 1: Power BFS from every power source
	local hasPower: { [string]: boolean } = {}
	local powerQueue: { string } = {}
	for deviceId, device in state.devices do
		if device.isPowerSource then
			hasPower[deviceId] = true
			table.insert(powerQueue, deviceId)
		end
	end

	local head = 1
	while head <= #powerQueue do
		local current = powerQueue[head]
		head += 1
		for _, neighbor in powerAdj[current] do
			if not hasPower[neighbor] then
				hasPower[neighbor] = true
				table.insert(powerQueue, neighbor)
			end
		end
	end

	-- Pass 2: Network BFS from powered Computers, traversing only powered devices
	local hasNetwork: { [string]: boolean } = {}
	local netQueue: { string } = {}
	for deviceId, device in state.devices do
		if device.deviceType == "Computer" and hasPower[deviceId] then
			hasNetwork[deviceId] = true
			table.insert(netQueue, deviceId)
		end
	end

	head = 1
	while head <= #netQueue do
		local current = netQueue[head]
		head += 1
		for _, neighbor in ethAdj[current] do
			if hasPower[neighbor] and not hasNetwork[neighbor] then
				hasNetwork[neighbor] = true
				table.insert(netQueue, neighbor)
			end
		end
	end

	-- Compute unique online server capacity and push attributes to Studio Models
	local countedServers: { [string]: boolean } = {}
	local totalCapacity = 0
	local onlineServers = 0
	local deviceStatuses: { [string]: Types.DeviceStatus } = {}

	for deviceId, device in state.devices do
		local powered = hasPower[deviceId] == true
		local networked = hasNetwork[deviceId] == true
		local isOnline = if device.deviceType == "Server"
			then (powered and networked and device.bootProblem == nil)
			elseif device.deviceType == "Rack" then powered and networked
			elseif device.deviceType == "Computer" then powered
			else powered

		local reason: string
		local needsNetwork = device.deviceType == "Server" or device.deviceType == "Rack"
		if not powered and not networked and needsNetwork then
			reason = "No Power & No Network"
		elseif not powered then
			reason = "No Power"
		elseif needsNetwork and not networked then
			reason = "No Network"
		elseif device.bootProblem then
			reason = device.bootProblem
		else
			reason = "Online"
		end

		if device.deviceType == "Server" and isOnline and not countedServers[deviceId] then
			countedServers[deviceId] = true
			onlineServers += 1
			totalCapacity += device.slotCapacity
		end

		device.model:SetAttribute(Config.ATTR_HAS_POWER, powered)
		device.model:SetAttribute(Config.ATTR_HAS_NETWORK, networked)
		device.model:SetAttribute(Config.ATTR_IS_ONLINE, isOnline)
		device.model:SetAttribute(Config.ATTR_STATUS_REASON, reason)

		deviceStatuses[deviceId] = {
			deviceId = deviceId,
			deviceType = device.deviceType,
			hasPower = powered,
			hasNetwork = networked,
			isOnline = isOnline,
			statusReason = reason,
			slotCapacity = device.slotCapacity,
		}
	end

	local connectionsCopy: { [string]: Types.CableConnection } = {}
	for id, conn in state.connections do
		connectionsCopy[id] = {
			id = conn.id,
			portType = conn.portType,
			a = { deviceId = conn.a.deviceId, portId = conn.a.portId },
			b = { deviceId = conn.b.deviceId, portId = conn.b.portId },
			locked = conn.locked,
		}
	end

	local snapshot: Types.PlotSnapshot = {
		plotId = state.plot.plotId,
		ownerUserId = state.plot.ownerUserId,
		totalCapacity = totalCapacity,
		onlineServers = onlineServers,
		devices = deviceStatuses,
		connections = connectionsCopy,
	}

	state.lastSnapshot = snapshot

	local ownerPlayer = Players:GetPlayerByUserId(state.plot.ownerUserId)
	if ownerPlayer then
		Remotes.Get().PlotStateUpdated:FireClient(ownerPlayer, snapshot)
		for _, callback in stateChangedCallbacks do
			task.spawn(callback, ownerPlayer, snapshot)
		end
	end
end

local function createConnectionInternal(
	state: PlotWiringState,
	portA: PortRecord,
	portB: PortRecord,
	locked: boolean
): Types.ActionResult
	if portA == portB then
		return { ok = false, error = "Cannot connect a port to itself." }
	end
	if portA.portType ~= portB.portType then
		return { ok = false, error = `Incompatible ports ({portA.portType} vs {portB.portType}).` }
	end
	if portA.occupiedByConnectionId ~= nil or portB.occupiedByConnectionId ~= nil then
		return { ok = false, error = "One of those ports is already occupied." }
	end

	local plotModel = state.plot.model
	if not portA.attachment:IsDescendantOf(plotModel) or not portB.attachment:IsDescendantOf(plotModel) then
		return { ok = false, error = "One of those ports is no longer on your plot." }
	end

	nextConnectionSeq += 1
	local connectionId = `cable_{nextConnectionSeq}`

	local conn: Types.CableConnection = {
		id = connectionId,
		portType = portA.portType,
		a = { deviceId = portA.deviceId, portId = portA.portId },
		b = { deviceId = portB.deviceId, portId = portB.portId },
		locked = locked,
	}

	buildCableVisual(state, conn, portA.attachment, portB.attachment)
	portA.occupiedByConnectionId = connectionId
	portB.occupiedByConnectionId = connectionId
	state.connections[connectionId] = conn

	return { ok = true }
end

local function disconnectInternal(state: PlotWiringState, connectionId: string, allowLocked: boolean): Types.ActionResult
	local conn = state.connections[connectionId]
	if not conn then
		return { ok = false, error = "Connection not found." }
	end
	if conn.locked and not allowLocked then
		return { ok = false, error = "That pre-wired cable cannot be unplugged." }
	end

	local devA = state.devices[conn.a.deviceId]
	local devB = state.devices[conn.b.deviceId]
	if devA and devA.ports[conn.a.portId] then
		devA.ports[conn.a.portId].occupiedByConnectionId = nil
	end
	if devB and devB.ports[conn.b.portId] then
		devB.ports[conn.b.portId].occupiedByConnectionId = nil
	end

	state.connections[connectionId] = nil
	destroyCableVisual(state, connectionId)
	return { ok = true }
end

local function scanPlotDevicesAndPorts(state: PlotWiringState, useDefaultCables: boolean)
	local plotModel = state.plot.model
	-- Servers in racks have no ports in use, so the scan below would miss them.
	for _, child in plotModel:GetChildren() do
		if child:IsA("Model") and child:GetAttribute(Config.ATTR_RACK_ID) then
			registerDevice(state, child)
		end
	end

	local prewireTargets: { { port: PortRecord, targetKey: string, locked: boolean } } = {}

	for _, descendant in plotModel:GetDescendants() do
		if descendant:IsA("Attachment") and CollectionService:HasTag(descendant, Config.PORT_TAG) then
			local deviceModel = findDeviceModelForAttachment(descendant, plotModel)
			if not deviceModel then
				continue
			end

			local device = registerDevice(state, deviceModel)
			if not device then
				continue
			end

			local portIdAttr = descendant:GetAttribute(Config.ATTR_PORT_ID)
			local portTypeAttr = descendant:GetAttribute(Config.ATTR_PORT_TYPE)
			local portId = if typeof(portIdAttr) == "string" and portIdAttr ~= "" then portIdAttr else descendant.Name
			if typeof(portTypeAttr) ~= "string" or not isValidPortType(portTypeAttr) then
				warn(`[WiringService] Port '{descendant:GetFullName()}' is missing a valid PortType attribute.`)
				continue
			end

			descendant:SetAttribute(Config.ATTR_DEVICE_ID, device.deviceId)
			descendant:SetAttribute(Config.ATTR_PORT_ID, portId)
			descendant:SetAttribute(Config.ATTR_OWNER_USER_ID, state.plot.ownerUserId)

			local port: PortRecord = {
				deviceId = device.deviceId,
				portId = portId,
				portType = portTypeAttr :: Types.PortType,
				attachment = descendant,
				occupiedByConnectionId = nil,
			}
			device.ports[portId] = port

			local prewiredTo = descendant:GetAttribute(Config.ATTR_PREWIRED_TO)
			local locked = descendant:GetAttribute(Config.ATTR_PREWIRED_LOCKED) == true
			if typeof(prewiredTo) == "string" and prewiredTo ~= "" and (locked or useDefaultCables) then
				table.insert(prewireTargets, {
					port = port,
					targetKey = prewiredTo,
					locked = locked,
				})
			end
		end
	end

	-- Apply pre-wired starter connections (e.g. potato -> PC, battery -> server)
	local handledPairs: { [string]: boolean } = {}
	for _, entry in prewireTargets do
		local targetDeviceId, targetPortId = parsePortKey(entry.targetKey)
		if not targetDeviceId or not targetPortId then
			warn(`[WiringService] Invalid PrewiredTo value '{entry.targetKey}' on {entry.port.attachment:GetFullName()}.`)
			continue
		end

		local targetDevice = state.devices[targetDeviceId]
		local targetPort = if targetDevice then targetDevice.ports[targetPortId] else nil
		if not targetPort then
			warn(`[WiringService] PrewiredTo target '{entry.targetKey}' not found in plot '{state.plot.plotId}'.`)
			continue
		end

		local keyA = makePortKey(entry.port.deviceId, entry.port.portId)
		local keyB = makePortKey(targetPort.deviceId, targetPort.portId)
		local pairKey = if keyA < keyB then `{keyA}|{keyB}` else `{keyB}|{keyA}`
		if handledPairs[pairKey] then
			continue
		end
		handledPairs[pairKey] = true

		createConnectionInternal(state, entry.port, targetPort, entry.locked)
	end
end

function WiringService.StartPlot(plot: PlotService.PlotRecord, savedCables: { SaveData.Cable }?)
	local cablesFolder = Instance.new("Folder")
	cablesFolder.Name = Config.CABLES_FOLDER_NAME
	cablesFolder.Parent = plot.model

	local state: PlotWiringState = {
		plot = plot,
		devices = {},
		connections = {},
		cableVisuals = {},
		cablesFolder = cablesFolder,
		surfaceParams = CableGeometry.GetSurfaceParams(plot.model),
		lastSnapshot = nil,
	}

	statesByUserId[plot.ownerUserId] = state
	scanPlotDevicesAndPorts(state, savedCables == nil)
	if savedCables then
		for _, cable in savedCables do
			local deviceA = state.devices[cable.a.deviceId]
			local deviceB = state.devices[cable.b.deviceId]
			local portA = if deviceA then deviceA.ports[cable.a.portId] else nil
			local portB = if deviceB then deviceB.ports[cable.b.portId] else nil
			if portA and portB then
				createConnectionInternal(state, portA, portB, false)
			end
		end
	end
	recomputeAndBroadcast(state)
end

function WiringService.StopPlayer(player: Player)
	statesByUserId[player.UserId] = nil
end

function WiringService.GetSaveCables(player: Player): { SaveData.Cable }
	local cables: { SaveData.Cable } = {}
	local state = statesByUserId[player.UserId]
	if state then
		for _, connection in state.connections do
			if not connection.locked then
				table.insert(cables, {
					a = { deviceId = connection.a.deviceId, portId = connection.a.portId },
					b = { deviceId = connection.b.deviceId, portId = connection.b.portId },
				})
			end
		end
	end
	return cables
end

local function getPortFromState(state: PlotWiringState, deviceId: any, portId: any): PortRecord?
	if typeof(deviceId) ~= "string" or typeof(portId) ~= "string" then
		return nil
	end
	local device = state.devices[deviceId]
	if not device then
		return nil
	end
	return device.ports[portId]
end

local function connectPorts(player: Player, deviceA: any, portAId: any, deviceB: any, portBId: any): Types.ActionResult
	local state = statesByUserId[player.UserId]
	if not state then
		return { ok = false, error = "Your plot is still loading." }
	end

	local portA = getPortFromState(state, deviceA, portAId)
	local portB = getPortFromState(state, deviceB, portBId)
	if not portA or not portB then
		return { ok = false, error = "One of those ports is no longer available." }
	end
	if portA.deviceId == portB.deviceId then
		return { ok = false, error = "Choose a port on another device." }
	end

	local result = createConnectionInternal(state, portA, portB, false)
	if result.ok then
		recomputeAndBroadcast(state)
	end
	return result
end

local function handleDisconnectRequest(player: Player, deviceId: any, portId: any)
	local state = statesByUserId[player.UserId]
	if not state then
		return
	end

	local port = getPortFromState(state, deviceId, portId)
	if not port or not port.occupiedByConnectionId then
		return
	end

	local result = disconnectInternal(state, port.occupiedByConnectionId, false)
	if result.ok then
		recomputeAndBroadcast(state)
	else
		warn(`[WiringService] Rejected disconnect from {player.Name}: {result.error}`)
	end
end

function WiringService.RegisterDevice(player: Player, model: Model)
	local state = statesByUserId[player.UserId]
	if not state then
		return
	end

	local device = registerDevice(state, model)
	if not device then
		return
	end

	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Attachment") and CollectionService:HasTag(descendant, Config.PORT_TAG) then
			local portIdAttr = descendant:GetAttribute(Config.ATTR_PORT_ID)
			local portTypeAttr = descendant:GetAttribute(Config.ATTR_PORT_TYPE)
			local portId = if typeof(portIdAttr) == "string" and portIdAttr ~= "" then portIdAttr else descendant.Name
			if typeof(portTypeAttr) ~= "string" or not isValidPortType(portTypeAttr) then
				warn(`[WiringService] Port '{descendant:GetFullName()}' is missing a valid PortType attribute.`)
				continue
			end

			descendant:SetAttribute(Config.ATTR_DEVICE_ID, device.deviceId)
			descendant:SetAttribute(Config.ATTR_PORT_ID, portId)
			descendant:SetAttribute(Config.ATTR_OWNER_USER_ID, state.plot.ownerUserId)

			device.ports[portId] = {
				deviceId = device.deviceId,
				portId = portId,
				portType = portTypeAttr :: Types.PortType,
				attachment = descendant,
				occupiedByConnectionId = nil,
			}
		end
	end

	recomputeAndBroadcast(state)
end

-- Call after equipment goes into a rack or onto a shelf, or comes out. Its cables must already be disconnected.
function WiringService.RefreshRacked(player: Player, model: Model)
	local isRacked = Racks.SharesCables(model)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Attachment") and descendant:GetAttribute(Config.ATTR_PORT_TYPE) then
			if isRacked then
				CollectionService:RemoveTag(descendant, Config.PORT_TAG)
			else
				CollectionService:AddTag(descendant, Config.PORT_TAG)
			end
		end
	end
	local state = statesByUserId[player.UserId]
	local deviceId = model:GetAttribute(Config.ATTR_DEVICE_ID)
	local device = if state and typeof(deviceId) == "string" then state.devices[deviceId] else nil
	if device then
		table.clear(device.ports)
		WiringService.RegisterDevice(player, model)
	end
end

-- Updates a server when its parts or power switch change, without touching its cables.
function WiringService.SetServerState(player: Player, deviceId: string, slotCapacity: number, bootProblem: string?): boolean
	local state = statesByUserId[player.UserId]
	local device = if state then state.devices[deviceId] else nil
	if not state or not device or device.deviceType ~= "Server" then
		return false
	end
	local capacity = math.max(0, math.floor(slotCapacity))
	if device.slotCapacity == capacity and device.bootProblem == bootProblem then
		return true
	end
	device.slotCapacity = capacity
	device.bootProblem = bootProblem
	device.model:SetAttribute(Config.ATTR_SLOT_CAPACITY, capacity)
	recomputeAndBroadcast(state)
	return true
end

function WiringService.DisconnectDeviceCables(player: Player, deviceId: string): number
	local state = statesByUserId[player.UserId]
	if not state then
		return 0
	end
	local device = state.devices[deviceId]
	if not device then
		return 0
	end

	local removed = 0
	for _, port in device.ports do
		if port.occupiedByConnectionId then
			local result = disconnectInternal(state, port.occupiedByConnectionId, false)
			if result.ok then
				removed += 1
			end
		end
	end

	if removed > 0 then
		recomputeAndBroadcast(state)
	end
	return removed
end

-- Lays cables again after equipment is placed or moved: any that now run through it,
-- and any that were resting on or going around the spot it left.
function WiringService.RefreshCables(player: Player, oldFrame: CFrame?, oldSize: Vector3?)
	local state = statesByUserId[player.UserId]
	if not state then
		return
	end
	for id, conn in state.connections do
		local visual = state.cableVisuals[id]
		local portA = getPortFromState(state, conn.a.deviceId, conn.a.portId)
		local portB = getPortFromState(state, conn.b.deviceId, conn.b.portId)
		if not visual or not portA or not portB then
			continue
		end
		if (oldFrame and oldSize and isNearBox(visual.points, oldFrame, oldSize))
			or CableRoute.IsBlocked(visual.points, state.surfaceParams) then
			destroyCableVisual(state, id)
			buildCableVisual(state, conn, portA.attachment, portB.attachment)
		end
	end
end

function WiringService.RemoveDevice(player: Player, deviceId: string)
	local state = statesByUserId[player.UserId]
	if not state then
		return
	end
	local device = state.devices[deviceId]
	if not device then
		return
	end

	for _, port in device.ports do
		if port.occupiedByConnectionId then
			disconnectInternal(state, port.occupiedByConnectionId, true)
		end
	end

	state.devices[deviceId] = nil
	recomputeAndBroadcast(state)
end

function WiringService.OnStateChanged(callback: StateChangedCallback)
	table.insert(stateChangedCallbacks, callback)
	for userId, state in statesByUserId do
		if state.lastSnapshot then
			local ownerPlayer = Players:GetPlayerByUserId(userId)
			if ownerPlayer then
				task.spawn(callback, ownerPlayer, state.lastSnapshot)
			end
		end
	end
end

function WiringService.GetSnapshot(player: Player): Types.PlotSnapshot?
	local state = statesByUserId[player.UserId]
	return if state then state.lastSnapshot else nil
end

function WiringService.Init()
	if initialized then
		return
	end
	initialized = true

	local remotes = Remotes.Get()
	remotes.ConnectCable.OnServerEvent:Connect(function(player, deviceA, portAId, deviceB, portBId, requestId)
		local result = connectPorts(player, deviceA, portAId, deviceB, portBId)
		if typeof(requestId) == "number" then
			remotes.ConnectCable:FireClient(player, requestId, result)
		end
	end)
	remotes.DisconnectCable.OnServerEvent:Connect(handleDisconnectRequest)
	remotes.GetPlotState.OnServerInvoke = function(player: Player): Types.PlotSnapshot?
		return WiringService.GetSnapshot(player)
	end
end

return WiringService
