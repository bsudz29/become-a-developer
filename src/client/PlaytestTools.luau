--!strict

-- What every playable game type shares. PlaytestController starts and ends a playtest;
-- each game type's run module handles its own rules.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Placements = require(ReplicatedStorage.Shared.Placements)
local Themes = require(ReplicatedStorage.Shared.Themes)
local Types = require(ReplicatedStorage.Shared.Types)

export type Playtest = {
	folder: Folder, -- everything made for this playtest goes in here
	picks: GameTypes.Picks, -- with the extras that are on
	layout: Placements.Layout,
	theme: Themes.Theme,
	pcTiers: Types.PcTiers,
	origin: CFrame,
	character: Model,
	root: BasePart,
	humanoid: Humanoid,
	walkSpeed: number,
	isEventOn: () -> boolean, -- whether the owner's timed event is running
}
export type Run = {
	restart: (isRace: boolean) -> (),
	step: (number) -> (string, boolean), -- returns the status text and whether the game is beaten
	getPlatformZ: (() -> number)?, -- how far the sliding platform has drifted, for the crowd riding it
}

local PlaytestTools = {}

function PlaytestTools.MoveTo(playtest: Playtest, target: CFrame)
	playtest.root.AssemblyLinearVelocity = Vector3.zero
	playtest.root.AssemblyAngularVelocity = Vector3.zero
	playtest.character:PivotTo(target)
end

-- Stands the player on `spot`, in the game's own space, looking along it.
function PlaytestTools.SendTo(playtest: Playtest, spot: Vector3)
	local standing = playtest.humanoid.HipHeight + playtest.root.Size.Y / 2 + 0.5
	local position = playtest.origin * (spot + Vector3.new(0, standing, 0))
	local forward = playtest.origin.XVector
	PlaytestTools.MoveTo(playtest, CFrame.lookAlong(position, forward))
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CFrame = CFrame.lookAt(position - forward * 12 + Vector3.new(0, 6, 0), position + forward * 6)
	end
end

-- Returns the player's position in the game's own space, and how high their feet are.
function PlaytestTools.GetPosition(playtest: Playtest): (Vector3, number)
	local position = playtest.origin:PointToObjectSpace(playtest.root.Position)
	return position, position.Y - playtest.root.Size.Y / 2 - playtest.humanoid.HipHeight
end

function PlaytestTools.Celebrate(playtest: Playtest, position: Vector3)
	local attachment = Instance.new("Part")
	attachment.Name = "Confetti"
	attachment.Anchored = true
	attachment.CanCollide = false
	attachment.CanQuery = false
	attachment.Transparency = 1
	attachment.Size = Vector3.new(6, 1, 6)
	attachment.Position = position + Vector3.new(0, 6, 0)
	attachment.Parent = playtest.folder
	for _, color in { Color3.fromRGB(245, 204, 68), Color3.fromRGB(82, 174, 104), Color3.fromRGB(64, 156, 255) } do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(color)
		emitter.Size = NumberSequence.new(0.3)
		emitter.Lifetime = NumberRange.new(1.2, 2)
		emitter.Speed = NumberRange.new(4, 9)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, -12, 0)
		emitter.Rate = 0
		emitter.Parent = attachment
		emitter:Emit(18)
	end
	task.delay(2.5, function()
		attachment:Destroy()
	end)
end

return PlaytestTools
