--!strict

-- Draws a game's cover at any size: the game as it was when the cover was taken, with its badge.
-- Keep the picture 16 by 9, so everything that was in the shot stays in it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Covers = require(ReplicatedStorage.Shared.Covers)
local GameToggles = require(ReplicatedStorage.Shared.GameToggles)
local HorrorPlan = require(ReplicatedStorage.Shared.HorrorPlan)
local HorrorWorld = require(ReplicatedStorage.Shared.HorrorWorld)
local ObbyCourse = require(ReplicatedStorage.Shared.ObbyCourse)
local SimulatorWorld = require(ReplicatedStorage.Shared.SimulatorWorld)
local Themes = require(ReplicatedStorage.Shared.Themes)
local TycoonWorld = require(ReplicatedStorage.Shared.TycoonWorld)
local GameGraphics = require(script.Parent.GameGraphics)
local Paper = require(script.Parent.Paper)
local RunnerRig = require(script.Parent.RunnerRig)
local StagePictures = require(script.Parent.StagePictures)
local TycoonBelt = require(script.Parent.TycoonBelt)

export type Picture = {
	viewport: ViewportFrame,
	show: (gameType: string, cover: Covers.Cover) -> (),
}

local CoverPicture = {}

local function buildWorld(world: WorldModel, gameType: string, cover: Covers.Cover, theme: Themes.Theme)
	local everything = GameToggles.AddTo(cover.picks, cover.toggles)
	local spot: Vector3
	if gameType == "obby" then
		ObbyCourse.Build(world, everything, cover.layout, theme)
		spot = ObbyCourse.STAGE_SPOTS[2]
	elseif gameType == "tycoon" then
		TycoonBelt.Fill(world, TycoonWorld.Build(world, everything, cover.layout, theme))
		spot = TycoonWorld.SPAWN_SPOT
	elseif gameType == "horror" then
		HorrorWorld.Build(world, everything, cover.layout, theme)
		spot = HorrorPlan.GetSpot({ section = 1, row = 0 })
	else
		SimulatorWorld.Build(world, everything, cover.layout, theme)
		spot = SimulatorWorld.SPAWN_SPOT
	end
	GameGraphics.Dress(world, theme, cover.gpuTier)
	RunnerRig.Pose(RunnerRig.Build(world), CFrame.new(spot), math.rad(28), false)
end

function CoverPicture.Build(parent: Instance): Picture
	local viewport = StagePictures.MakeViewport(parent)
	viewport.Name = "CoverPicture"
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local camera = viewport.CurrentCamera :: Camera
	camera.FieldOfView = Covers.VIEW_ANGLE

	-- Sized by the picture, so the badge stays readable on a small one.
	local sticker = Instance.new("Frame")
	sticker.Name = "Badge"
	sticker.BorderSizePixel = 0
	sticker.Position = UDim2.fromScale(0.04, 0.09)
	sticker.Rotation = -6
	sticker.Size = UDim2.fromScale(0.36, 0.2)
	sticker.Visible = false
	sticker.Parent = viewport
	Paper.Border(sticker, Color3.new(1, 1, 1), 2)
	local text = Paper.Label(sticker, "", Paper.MARKER, 20, Color3.new(1, 1, 1))
	text.Position = UDim2.fromScale(0.07, 0.1)
	text.Size = UDim2.fromScale(0.86, 0.8)
	text.TextScaled = true
	text.TextXAlignment = Enum.TextXAlignment.Center

	local shownWorld = ""
	return {
		viewport = viewport,
		show = function(gameType: string, cover: Covers.Cover)
			local key = Covers.GetWorldKey(gameType, cover)
			if key ~= shownWorld then
				shownWorld = key
				world:ClearAllChildren()
				local theme = Themes.Get(cover.theme)
				StagePictures.SetTheme(viewport, theme, gameType)
				buildWorld(world, gameType, cover, theme)
			end
			camera.CFrame = Covers.GetCamera(cover.framing)
			local badge = Covers.GetBadge(gameType, cover.badge)
			sticker.Visible = badge ~= nil
			if badge then
				sticker.BackgroundColor3 = badge.color
				text.Text = badge.text
			end
		end,
	}
end

return CoverPicture
