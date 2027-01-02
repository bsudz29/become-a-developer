--!strict

-- What every playable game type shares. PlaytestController starts and ends a playtest;
-- each game type's run module handles its own rules.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Placements = require(ReplicatedStorage.Shared.Placements)
local Themes = require(ReplicatedStorage.Shared.Themes)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)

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
	stop: (() -> ())?, -- puts back anything outside the playtest's folder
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

-- Big text above a part. Returns its label.
function PlaytestTools.MakeSign(parent: BasePart, height: number, width: number): TextLabel
	local sign = Instance.new("BillboardGui")
	sign.LightInfluence = 0
	sign.MaxDistance = 90
	sign.Size = UDim2.fromScale(width, 2.4)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Paper.MARKER
	label.Size = UDim2.fromScale(1, 1)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.TextStrokeTransparency = 0.2
	label.Parent = sign
	-- Straight up from the part's middle, however the part is turned.
	local spot = Instance.new("Attachment")
	spot.Parent = parent
	spot.WorldPosition = parent.Position + Vector3.new(0, height, 0)
	sign.Parent = spot
	return label
end

-- Text that floats up from a spot in the game and fades.
function PlaytestTools.Popup(playtest: Playtest, text: string, position: Vector3, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Size = Vector3.one * 0.2
	anchor.Transparency = 1
	anchor.CFrame = playtest.origin * CFrame.new(position)
	anchor.Parent = playtest.folder
	local label = PlaytestTools.MakeSign(anchor, 0, 5)
	label.Text = text
	label.TextColor3 = color
	local info = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(anchor, info, { CFrame = anchor.CFrame * CFrame.new(0, 3.5, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(0.9, function()
		anchor:Destroy()
	end)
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
