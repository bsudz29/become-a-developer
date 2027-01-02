--!strict

-- The framed covers on studio walls. KioskController calls Update for each nearby studio, because the frames show
-- the same games as that studio's Play Now sign.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Covers = require(ReplicatedStorage.Shared.Covers)
local Types = require(ReplicatedStorage.Shared.Types)
local Visits = require(ReplicatedStorage.Shared.Visits)
local CoverPicture = require(script.Parent.CoverPicture)
local Paper = require(script.Parent.Paper)

type Face = {
	gui: SurfaceGui,
	picture: CoverPicture.Picture,
	title: TextLabel,
	visits: TextLabel,
	kiosk: Types.Kiosk?, -- what it last drew
}

local PIXELS_PER_STUD = 60
local MARGIN = 0.2 -- studs around the picture
local SHOW_DISTANCE = 60
local HIDE_DISTANCE = 75

local WallCovers = {}

local faces: { [BasePart]: Face } = {}

local function build(display: BasePart): Face
	local gui = Instance.new("SurfaceGui")
	gui.Name = "WallCover"
	gui.Adornee = display
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0.2
	gui.MaxDistance = SHOW_DISTANCE
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.ResetOnSpawn = false
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local edge = MARGIN * PIXELS_PER_STUD
	local width = display.Size.X * PIXELS_PER_STUD - edge * 2
	local height = width * 9 / 16
	local picture = CoverPicture.Build(gui)
	picture.viewport.Position = UDim2.fromOffset(edge, edge)
	picture.viewport.Size = UDim2.fromOffset(width, height)
	-- The caption fills what's left below the picture.
	local function addLabel(name: string, x: number, share: number, color: Color3, alignment: Enum.TextXAlignment): TextLabel
		local label = Paper.Label(gui, "", Enum.Font.ArimoBold, math.min(24, math.floor(width / 11)), color)
		label.Name = name
		label.Position = UDim2.fromOffset(edge + width * x, edge + height)
		label.Size = UDim2.new(0, width * share, 1, -(edge + height))
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.TextXAlignment = alignment
		return label
	end
	local face: Face = {
		gui = gui,
		picture = picture,
		title = addLabel("Title", 0, 0.5, Color3.fromRGB(240, 240, 236), Enum.TextXAlignment.Left),
		visits = addLabel("Visits", 0.52, 0.48, Color3.fromRGB(240, 196, 84), Enum.TextXAlignment.Right),
		kiosk = nil,
	}
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") -- 3D pictures don't draw on a screen kept in the Workspace
	return face
end

local function remove(display: BasePart)
	local face = faces[display]
	if face then
		faces[display] = nil
		face.gui:Destroy()
	end
end

-- Call often. Builds at most one picture a call, so walking up to a studio never stalls.
function WallCovers.Update(eye: Vector3, kiosks: { [Instance]: Types.Kiosk })
	local hasBuilt = false
	for _, display in CollectionService:GetTagged(Config.COVER_DISPLAY_TAG) do
		if not display:IsA("BasePart") then
			continue
		end
		local kiosk: Types.Kiosk?, plot: Instance? = nil, nil
		for owned, each in kiosks do
			if display:IsDescendantOf(owned) then
				kiosk, plot = each, owned
			end
		end
		local slot = display:GetAttribute(Config.ATTR_SLOT)
		local shownGame = if kiosk and typeof(slot) == "number" then kiosk.games[slot] else nil
		local face = faces[display]
		local distance = (display.Position - eye).Magnitude
		if not kiosk or not plot or not shownGame or distance > (if face then HIDE_DISTANCE else SHOW_DISTANCE) then
			remove(display)
			continue
		end
		if (not face or face.kiosk ~= kiosk) and not hasBuilt then
			hasBuilt = true
			local current = face or build(display)
			faces[display] = current
			current.kiosk = kiosk
			current.picture.show(shownGame.gameType, Covers.GetPicture(shownGame, shownGame.gpuTier))
			current.title.Text = shownGame.title
			face = current
		end
		if face then
			local counts = plot:GetAttribute(Config.ATTR_GAME_VISITS)
			local count = if typeof(counts) == "string" then string.split(counts, ";")[slot :: number] else nil
			face.visits.Text = if count then Visits.Describe(count) else ""
		end
	end
	for display in faces do
		if not display:IsDescendantOf(workspace) then
			remove(display)
		end
	end
end

return WallCovers
