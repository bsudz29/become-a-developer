--!strict

local Workspace = game:GetService("Workspace")

local Types = require(script.Parent.Types)

local CableGeometry = {}

CableGeometry.MAX_SEGMENTS = 48
CableGeometry.PLUG_LENGTH = 0.42

function CableGeometry.GetDiameter(portType: Types.PortType): number
	return if portType == "Power" then 0.16 else 0.11
end

function CableGeometry.GetJacketColor(portType: Types.PortType): Color3
	return if portType == "Power" then Color3.fromRGB(186, 142, 42) else Color3.fromRGB(38, 108, 198)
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
	return CFrame.lookAlong(position, direction, if math.abs(direction.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
end

function CableGeometry.GetSurfaceParams(plot: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { plot }
	params.RespectCanCollide = true
	return params
end

function CableGeometry.GetPoints(
	startSocket: CFrame,
	endPosition: Vector3,
	endSocket: CFrame?,
	diameter: number,
	surfaceParams: RaycastParams?
): { Vector3 }
	local start = startSocket.Position + startSocket.LookVector * CableGeometry.PLUG_LENGTH
	local finish = if endSocket then endSocket.Position + endSocket.LookVector * CableGeometry.PLUG_LENGTH else endPosition
	local span = (finish - start).Magnitude
	local horizontalSpan = Vector3.new(finish.X - start.X, 0, finish.Z - start.Z).Magnitude
	local sag = math.min(horizontalSpan * 0.14, 3)
	local handle = math.clamp(span * 0.25, 0.2, 1.5)
	local controlA = start + startSocket.LookVector * handle
	local controlB = if endSocket then finish + endSocket.LookVector * handle else finish:Lerp(start, 0.2)
	local count = math.clamp(math.ceil(span * 1.5), 8, CableGeometry.MAX_SEGMENTS)
	local clearance = diameter * 0.5 + 0.02
	local points: { Vector3 } = table.create(count + 1)
	points[1] = start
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
		points[i + 1] = Vector3.new(baseline.X, height, baseline.Z)
	end
	points[count + 1] = finish
	return points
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
