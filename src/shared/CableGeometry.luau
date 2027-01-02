--!strict

local Workspace = game:GetService("Workspace")

local CableRoute = require(script.Parent.CableRoute)
local Types = require(script.Parent.Types)

local CableGeometry = {}

CableGeometry.MAX_SEGMENTS = 48
CableGeometry.PLUG_LENGTH = 0.42

local MAX_GUIDES = 3
local GUIDE_STEPS = 4
local EXIT_LENGTH = 0.3 -- how far a rerouted cable runs straight out of its plug before it turns

function CableGeometry.GetDiameter(portType: Types.PortType): number
	return if portType == "Power" then 0.095 else 0.062
end

function CableGeometry.GetJacketColor(portType: Types.PortType): Color3
	return if portType == "Power" then Color3.fromRGB(26, 27, 30) else Color3.fromRGB(40, 132, 214)
end

function CableGeometry.GetSocketFrame(attachment: Attachment): CFrame
	local position = attachment.WorldPosition
	local host = attachment:FindFirstAncestorWhichIsA("BasePart")
	if not host then
		return attachment.WorldCFrame
	end

	-- Some existing ports have the default attachment rotation. Use the nearest chassis face.
	local localPosition = host.CFrame:PointToObjectSpace(position)
	local halfSize = host.Size * 0.5
	local x = math.abs(halfSize.X - math.abs(localPosition.X))
	local y = math.abs(halfSize.Y - math.abs(localPosition.Y))
	local z = math.abs(halfSize.Z - math.abs(localPosition.Z))
	local normal = if x <= y and x <= z then Vector3.xAxis * (if localPosition.X >= 0 then 1 else -1)
		elseif y <= z then Vector3.yAxis * (if localPosition.Y >= 0 then 1 else -1)
		else Vector3.zAxis * (if localPosition.Z >= 0 then 1 else -1)
	local direction = host.CFrame:VectorToWorldSpace(normal)
	-- A port turned to face out of its machine knows the exact angle, even on a round or slanted one.
	local facing = attachment.WorldCFrame.LookVector
	if facing:Dot(direction) > 0.7 then
		direction = facing
	end
	return CFrame.lookAlong(position, direction, if math.abs(direction.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
end

function CableGeometry.GetSurfaceParams(plot: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { plot }
	params.RespectCanCollide = true
	return params
end

-- Ports can carry CableGuide1, CableGuide2, ... attributes (positions in the host part's space).
-- The cable passes through them in order, so it can go around the machine it is plugged into.
local function getLead(socket: CFrame, attachment: Attachment?): ({ Vector3 }, Vector3)
	local tip = socket.Position + socket.LookVector * CableGeometry.PLUG_LENGTH
	local host = if attachment then attachment:FindFirstAncestorWhichIsA("BasePart") else nil
	local stops = { tip }
	while attachment and host do
		local guide = attachment:GetAttribute(`CableGuide{#stops}`)
		if typeof(guide) ~= "Vector3" or #stops > MAX_GUIDES then
			break
		end
		table.insert(stops, host.CFrame:PointToWorldSpace(guide))
	end
	if #stops == 1 then
		return stops, socket.LookVector
	end

	-- Catmull-Rom curve through every stop, leaving the plug straight.
	local points = { tip }
	for i = 1, #stops - 1 do
		local before = if i == 1 then tip - socket.LookVector * 0.4 else stops[i - 1]
		local a, b = stops[i], stops[i + 1]
		local after = stops[i + 2] or b + (b - a) * 0.5
		for step = 1, GUIDE_STEPS do
			local t = step / GUIDE_STEPS
			table.insert(points, 0.5 * (2 * a + (b - before) * t + (2 * before - 5 * a + 4 * b - after) * t ^ 2
				+ (3 * a - before - 3 * b + after) * t ^ 3))
		end
	end
	return points, (points[#points] - points[#points - 1]).Unit
end

-- Also returns true if the cable had to go around something.
function CableGeometry.GetPoints(
	startSocket: CFrame,
	endPosition: Vector3,
	endSocket: CFrame?,
	diameter: number,
	surfaceParams: RaycastParams?,
	startAttachment: Attachment?,
	endAttachment: Attachment?
): ({ Vector3 }, boolean)
	local startLead, startDirection = getLead(startSocket, startAttachment)
	local endLead: { Vector3 } = { endPosition }
	local endDirection = Vector3.zero
	if endSocket then
		endLead, endDirection = getLead(endSocket, endAttachment)
	end
	local start = startLead[#startLead]
	local finish = endLead[#endLead]
	local span = (finish - start).Magnitude
	local horizontalSpan = Vector3.new(finish.X - start.X, 0, finish.Z - start.Z).Magnitude
	local sag = math.min(horizontalSpan * 0.14, 3)
	local handle = math.clamp(span * 0.25, 0.2, 1.5)
	local controlA = start + startDirection * handle
	local controlB = if endSocket then finish + endDirection * handle else finish:Lerp(start, 0.2)
	local count = math.clamp(math.ceil(span * 1.5), 8, CableGeometry.MAX_SEGMENTS - (#startLead - 1) - (#endLead - 1))
	local clearance = diameter * 0.5 + 0.02
	local middle = { start }
	for i = 1, count - 1 do
		local t = i / count
		local u = 1 - t
		local baseline = start * (u ^ 3) + controlA * (3 * u * u * t) + controlB * (3 * u * t * t) + finish * (t ^ 3)
		local droop = sag * (4 * t * u) ^ 2
		local height = baseline.Y - droop
		if surfaceParams then
			local origin = baseline + Vector3.yAxis * clearance
			local hit = Workspace:Raycast(origin, -Vector3.yAxis * (droop + 2 * clearance), surfaceParams)
			if hit and hit.Normal.Y > 0.35 then
				height = math.max(height, hit.Position.Y + clearance)
			end
		end
		table.insert(middle, Vector3.new(baseline.X, height, baseline.Z))
	end
	table.insert(middle, finish)

	local isRerouted = false
	if surfaceParams and CableRoute.IsBlocked(middle, surfaceParams) then
		local function getExit(from: Vector3, direction: Vector3): Vector3
			local exit = from + direction * EXIT_LENGTH
			return if CableRoute.IsBlocked({ from, exit }, surfaceParams) then from else exit
		end
		local route = CableRoute.Find(getExit(start, startDirection), getExit(finish, endDirection), diameter * 0.5, surfaceParams)
		if route then
			middle = route
			isRerouted = true
		end
	end

	local points = startLead
	for _, point in middle do
		if (point - points[#points]).Magnitude > 0.001 then
			table.insert(points, point)
		end
	end
	for i = #endLead, 1, -1 do
		if (endLead[i] - points[#points]).Magnitude > 0.001 then
			table.insert(points, endLead[i])
		end
	end
	return points, isRerouted
end

function CableGeometry.PositionSegment(segment: Part, a: Vector3, b: Vector3, diameter: number): boolean
	local delta = b - a
	local length = delta.Magnitude
	if length < 0.005 then
		return false
	end

	-- A Roblox cylinder runs along its local X axis.
	local direction = delta / length
	local up = if math.abs(direction.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local zAxis = direction:Cross(up).Unit
	segment.Size = Vector3.new(length, diameter, diameter)
	segment.CFrame = CFrame.fromMatrix((a + b) * 0.5, direction, zAxis:Cross(direction), zAxis)
	return true
end

return CableGeometry
