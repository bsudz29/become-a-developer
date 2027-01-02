--!strict

-- What's drawn on a studio's Play Now sign: the cover of the game on its PC, its title, and its likes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Covers = require(ReplicatedStorage.Shared.Covers)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Types = require(ReplicatedStorage.Shared.Types)
local CoverPicture = require(script.Parent.CoverPicture)
local Paper = require(script.Parent.Paper)

export type Face = { show: (kiosk: Types.Kiosk) -> (), destroy: () -> () }

local PIXELS_PER_STUD = 60

local KioskFace = {}

function KioskFace.New(board: BasePart, playerGui: Instance): Face
	local gui = Instance.new("SurfaceGui")
	gui.Name = "KioskFace"
	gui.Adornee = board
	gui.ResetOnSpawn = false
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.MaxDistance = 110
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local size = Vector2.new(board.Size.X, board.Size.Y) * PIXELS_PER_STUD

	local heading = Paper.Label(gui, "PLAY NOW", Paper.MARKER, 34, Paper.STICKY)
	heading.Name = "Heading"
	heading.Position = UDim2.fromOffset(0, 4)
	heading.Size = UDim2.new(1, 0, 0, 40)
	heading.TextXAlignment = Enum.TextXAlignment.Center

	-- A photo of the game pinned to the wood, with a strip to write on.
	local width = size.X - 44
	local pictureHeight = (width - 20) * 9 / 16
	local photo = Paper.Sheet(gui, "Photo", Paper.PHOTO, -1)
	photo.holder.Position = UDim2.fromOffset(22, 46)
	photo.holder.Size = UDim2.fromOffset(width, size.Y - 58)
	Paper.Pin(photo.sheet, UDim2.new(0.5, 0, 0, 2))
	local picture = CoverPicture.Build(photo.sheet)
	picture.viewport.Position = UDim2.fromOffset(10, 10)
	picture.viewport.Size = UDim2.fromOffset(width - 20, pictureHeight)
	local title = Paper.Label(photo.sheet, "", Paper.MARKER, 24, Paper.INK)
	title.Name = "Title"
	title.Position = UDim2.fromOffset(12, 12 + pictureHeight)
	title.Size = UDim2.new(1, -24, 0, 28)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	local detail = Paper.Label(photo.sheet, "", Paper.HAND, 20, Paper.MUTED)
	detail.Name = "Detail"
	detail.Position = UDim2.fromOffset(12, 39 + pictureHeight)
	detail.Size = UDim2.new(1, -24, 0, 22)
	detail.TextTruncate = Enum.TextTruncate.AtEnd
	gui.Parent = playerGui -- 3D pictures don't draw on a screen kept in the Workspace

	return {
		show = function(kiosk: Types.Kiosk)
			for _, each in kiosk.games do
				if each.id == kiosk.selectedId then
					picture.show(each.gameType, Covers.GetPicture(each, each.gpuTier))
					title.Text = each.title
					local others = #kiosk.games - 1
					detail.Text = `{GameTypes.Get(each.gameType).name}  •  {KioskFace.Likes(each.likes)}`
						.. (if others > 0 then `  •  {others} more` else "")
				end
			end
		end,
		destroy = function()
			gui:Destroy()
		end,
	}
end

function KioskFace.Likes(count: number): string
	return if count == 1 then "1 like" else `{count} likes`
end

return KioskFace
