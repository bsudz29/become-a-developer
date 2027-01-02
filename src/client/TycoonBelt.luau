--!strict

-- The bricks in a tycoon: droppers drop them, the belt carries them, the upgrader doubles them, and the collector
-- pays for them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TycoonWorld = require(ReplicatedStorage.Shared.TycoonWorld)
local makePart = require(ReplicatedStorage.Shared.MakePart)

type Brick = { part: Part, x: number, y: number, z: number, fall: number, value: number }
export type Belt = {
	-- Moves everything and returns what reached the collector. `isBought` says which machines are running.
	step: (dt: number, isBought: (id: string) -> boolean, dropperSpeed: number) -> number,
	clear: () -> (),
}

local SPEED = 6
local FAST_SPEED = 10
local FAST_DROPPERS = 1.4
local GRAVITY = 30
local MOST_BRICKS = 45
local BRICK_SIZE = Vector3.new(1.1, 0.8, 1.1)
local GEM_SIZE = Vector3.new(0.9, 1.1, 0.9)
local UPGRADED = Color3.fromRGB(64, 200, 240)
local UPGRADED_GEM = Color3.fromRGB(255, 120, 232)

local TycoonBelt = {}

-- `place` turns a spot in the game into one in the world, for games that are moved or shrunk.
function TycoonBelt.New(parent: Instance, world: TycoonWorld.World, place: (CFrame) -> CFrame, scale: number?): Belt
	local size = scale or 1
	local folder = Instance.new("Folder")
	folder.Name = "Bricks"
	folder.Parent = parent
	local bricks: { Brick } = {}
	local waits: { [string]: number } = {}
	local dropped = 0

	local function drop(dropper: TycoonWorld.Dropper)
		dropped += 1
		local part = makePart(
			folder,
			"Brick",
			(if dropper.isGem then GEM_SIZE else BRICK_SIZE) * size,
			CFrame.identity,
			dropper.color,
			if dropper.isGem then Enum.Material.Neon else nil
		)
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		table.insert(bricks, {
			part = part,
			x = dropper.x,
			y = 3.8,
			z = TycoonWorld.BELT_Z + ((dropped * 0.618) % 1 - 0.5) * 1.2, -- spread across the belt
			fall = 0,
			value = dropper.value,
		})
	end

	return {
		step = function(dt: number, isBought: (string) -> boolean, dropperSpeed: number): number
			local isFast = world.hasFastBelt and isBought("fast_belt")
			local speed = if isFast then FAST_SPEED else SPEED
			local rate = dropperSpeed * (if isFast then FAST_DROPPERS else 1)
			for _, dropper in world.droppers do
				if isBought(dropper.id) then
					local wait = (waits[dropper.id] or 0) - dt * rate
					if wait <= 0 then
						wait = math.max(0, wait + dropper.interval)
						if #bricks < MOST_BRICKS then
							drop(dropper)
						end
					end
					waits[dropper.id] = wait
				end
			end

			local upgraderX = if isBought("brick_upgrader") then world.upgraderX else nil
			local collected = 0
			for index = #bricks, 1, -1 do
				local brick = bricks[index]
				local rest = TycoonWorld.BELT_TOP + brick.part.Size.Y / size / 2
				if brick.y > rest then
					brick.fall += GRAVITY * dt
					brick.y = math.max(rest, brick.y - brick.fall * dt)
				else
					local before = brick.x
					brick.x -= speed * dt
					if upgraderX and before >= upgraderX and brick.x < upgraderX then
						brick.value *= 2
						brick.part.Color = if brick.part.Material == Enum.Material.Neon then UPGRADED_GEM else UPGRADED
					end
				end
				if brick.x <= TycoonWorld.BELT_X0 - 0.4 then
					collected += brick.value
					brick.part:Destroy()
					table.remove(bricks, index)
				else
					brick.part.CFrame = place(CFrame.new(brick.x, brick.y, brick.z))
				end
			end
			return collected
		end,
		clear = function()
			for _, brick in bricks do
				brick.part:Destroy()
			end
			table.clear(bricks)
			table.clear(waits)
		end,
	}
end

-- A belt with bricks already on it, for pictures that don't move.
function TycoonBelt.Fill(parent: Instance, world: TycoonWorld.World)
	local belt = TycoonBelt.New(parent, world, function(place: CFrame): CFrame
		return place
	end)
	for _ = 1, 60 do
		belt.step(0.1, function()
			return true
		end, 1)
	end
end

return TycoonBelt
