--!strict

-- Racks hold servers off the floor. A rack's model has an Attachment for each slot, with a RackSlot number, at the
-- middle of the shelf the server stands on. A server in a rack uses the rack's power and network, so it has no cables.

local Config = require(script.Parent.Config)

local Racks = {}

function Racks.IsRack(model: Instance): boolean
	return model:IsA("Model") and model:GetAttribute(Config.ATTR_DEVICE_TYPE) == "Rack"
end

-- From the bottom up.
function Racks.GetSlots(rack: Model): { Attachment }
	local slots: { Attachment } = {}
	for _, descendant in rack:GetDescendants() do
		if descendant:IsA("Attachment") and typeof(descendant:GetAttribute(Config.ATTR_RACK_SLOT)) == "number" then
			table.insert(slots, descendant)
		end
	end
	table.sort(slots, function(a, b)
		return a:GetAttribute(Config.ATTR_RACK_SLOT) < b:GetAttribute(Config.ATTR_RACK_SLOT)
	end)
	return slots
end

function Racks.Find(plot: Model, rackId: any): Model?
	for _, child in plot:GetChildren() do
		if typeof(rackId) == "string" and Racks.IsRack(child) and child:GetAttribute(Config.ATTR_DEVICE_ID) == rackId then
			return child :: Model
		end
	end
	return nil
end

function Racks.GetContents(plot: Model, rackId: string): { Model }
	local contents: { Model } = {}
	for _, child in plot:GetChildren() do
		if child:IsA("Model") and child:GetAttribute(Config.ATTR_RACK_ID) == rackId then
			table.insert(contents, child)
		end
	end
	return contents
end

-- The free slot closest to a height, or the lowest one without a height. `moving` doesn't count as being in the way.
function Racks.GetFreeSlot(plot: Model, rack: Model, height: number?, moving: Model?): Attachment?
	local taken: { [any]: boolean } = {}
	for _, model in Racks.GetContents(plot, rack:GetAttribute(Config.ATTR_DEVICE_ID) :: string) do
		if model ~= moving then
			taken[model:GetAttribute(Config.ATTR_RACK_SLOT)] = true
		end
	end
	local best: Attachment? = nil
	local bestDistance = math.huge
	for index, slot in Racks.GetSlots(rack) do
		local distance = if height then math.abs(slot.WorldPosition.Y + 0.45 - height) else index
		if not taken[slot:GetAttribute(Config.ATTR_RACK_SLOT)] and distance < bestDistance then
			best, bestDistance = slot, distance
		end
	end
	return best
end

return Racks
