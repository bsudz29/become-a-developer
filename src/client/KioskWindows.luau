--!strict

-- The windows around a visit: choosing a game when a studio has several, then a like and a tip afterward.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Covers = require(ReplicatedStorage.Shared.Covers)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Types = require(ReplicatedStorage.Shared.Types)
local CoverPicture = require(script.Parent.CoverPicture)
local KioskFace = require(script.Parent.KioskFace)
local Paper = require(script.Parent.Paper)

export type AfterActions = {
	setLike: (isLiked: boolean) -> Types.LikeResult,
	tip: (amount: number) -> Types.ActionResult,
	getCash: () -> number,
}
export type Windows = {
	pick: (kiosk: Types.Kiosk, onPick: (gameId: number) -> ()) -> (),
	after: (ownerName: string, played: Types.KioskGame, actions: AfterActions) -> (),
	notice: (text: string) -> (),
	close: () -> (),
}

local TILE_WIDTH = 200
local NOTICE_SECONDS = 5

local KioskWindows = {}

local function place(object: GuiObject, x: number, y: number, width: number, height: number)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(width, height)
end

local function centered(parent: Instance, text: string, font: Enum.Font, size: number, color: Color3, y: number, width: number, height: number): TextLabel
	local label = Paper.Label(parent, text, font, size, color)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	place(label, 16, y, width - 32, height)
	return label
end

function KioskWindows.Build(playerGui: Instance): Windows
	local gui = Instance.new("ScreenGui")
	gui.Name = "KioskUI"
	gui.DisplayOrder = 5
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	local card: Frame? = nil
	local noticeCount = 0

	local function close()
		if card then
			card:Destroy()
			card = nil
		end
	end

	-- One window at a time, shrunk to fit small screens.
	local function open(width: number, height: number): Frame
		close()
		local frame = Instance.new("Frame")
		frame.Name = "Card"
		frame.Active = true
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromOffset(width, height)
		Paper.StylePanel(frame, Paper.CARD)
		Paper.Tape(frame, UDim2.fromScale(0.5, 0), 1.5, 90)
		local camera = Workspace.CurrentCamera
		local screen = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local scale = Instance.new("UIScale")
		scale.Scale = math.min(1, (screen.X - 20) / width, (screen.Y - 70) / height)
		scale.Parent = frame
		frame.Parent = gui
		card = frame
		return frame
	end

	local function pick(kiosk: Types.Kiosk, onPick: (gameId: number) -> ())
		local width = math.max(2, #kiosk.games) * (TILE_WIDTH + 14) + 18
		local frame = open(width, 288)
		local heading = Paper.Label(frame, `{kiosk.ownerName}'s games`, Paper.MARKER, 24, Paper.INK)
		heading.TextTruncate = Enum.TextTruncate.AtEnd
		place(heading, 16, 12, width - 80, 34)
		local closeButton = Paper.Button(frame, "CloseButton", "X", 20, Paper.RED_TAG)
		place(closeButton, width - 54, 10, 42, 38)
		closeButton.Activated:Connect(close)
		for index, each in kiosk.games do
			local x = 16 + (index - 1) * (TILE_WIDTH + 14)
			local picture = CoverPicture.Build(frame)
			place(picture.viewport, x, 58, TILE_WIDTH, TILE_WIDTH * 9 / 16)
			picture.show(each.gameType, Covers.GetPicture(each, each.gpuTier))
			local title = Paper.Label(frame, each.title, Paper.MARKER, 18, Paper.INK)
			title.TextTruncate = Enum.TextTruncate.AtEnd
			place(title, x, 176, TILE_WIDTH, 24)
			local detail = Paper.Label(frame, `{GameTypes.Get(each.gameType).name}  •  {KioskFace.Likes(each.likes)}`, Paper.HAND, 18, Paper.MUTED)
			place(detail, x, 200, TILE_WIDTH, 22)
			local play = Paper.Button(frame, `Play{index}`, "Play", 20, Paper.GREEN_TAG)
			place(play, x, 230, TILE_WIDTH, 42)
			play.Activated:Connect(function()
				close()
				onPick(each.id)
			end)
		end
	end

	local function after(ownerName: string, played: Types.KioskGame, actions: AfterActions)
		local width = 400
		local frame = open(width, 262)
		centered(frame, `Did you like {played.title}?`, Paper.MARKER, 21, Paper.INK, 16, width, 30)
		local isLiked, likes, isBusy = played.isLiked, played.likes, false
		local status = centered(frame, "", Paper.HAND, 19, Paper.MUTED, 192, width, 24)
		status.Name = "Status"
		local tipLabel = centered(frame, `Leave {ownerName} a tip`, Paper.HAND, 20, Paper.INK, 110, width, 24)

		local like = Paper.Button(frame, "LikeButton", "", 20, Paper.BLUE)
		place(like, 90, 54, width - 180, 44)
		local function showLike()
			like.Text = if isLiked then `Liked  (+{likes})` else `Thumbs up  (+{likes})`
			like.BackgroundColor3 = if isLiked then Paper.GREEN_TAG else Paper.BLUE
		end
		showLike()

		-- Ignores presses while the server is answering.
		local function ask(send: () -> string, color: Color3?)
			if isBusy then
				return
			end
			isBusy = true
			local ok, text = pcall(send)
			isBusy = false
			if frame.Parent then
				status.Text = if ok then text else "No answer. Try again."
				status.TextColor3 = if ok and color then color else Paper.MUTED
			end
		end
		like.Activated:Connect(function()
			ask(function(): string
				local result = actions.setLike(not isLiked)
				if not result.ok then
					return result.error or "That didn't work."
				end
				isLiked, likes = not isLiked, result.likes or likes
				showLike()
				return if isLiked then "Thanks! Press it again to take it back." else "Like removed."
			end)
		end)

		local tipButtons: { TextButton } = {}
		local confirm = Paper.Button(frame, "ConfirmTip", "", 19, Paper.GREEN_TAG)
		place(confirm, 16, 138, 236, 44)
		local cancel = Paper.Button(frame, "CancelTip", "Not now", 19, Paper.OFF_TAG)
		place(cancel, 264, 138, 120, 44)
		local asking: number? = nil
		local function showTips()
			for _, button in tipButtons do
				button.Visible = asking == nil
			end
			confirm.Visible = asking ~= nil
			cancel.Visible = asking ~= nil
			tipLabel.Text = if asking then `Give {ownerName} {Paper.Money(asking)} of your cash?` else `Leave {ownerName} a tip`
		end
		local amounts = Config.TIP_AMOUNTS
		local buttonWidth = (width - 32 - (#amounts - 1) * 10) / #amounts
		for index, amount in amounts do
			local button = Paper.Button(frame, `Tip{amount}`, Paper.Money(amount), 20, Paper.GREEN_TAG)
			place(button, 16 + (index - 1) * (buttonWidth + 10), 138, buttonWidth, 44)
			table.insert(tipButtons, button)
			button.Activated:Connect(function()
				if isBusy then
					return
				elseif actions.getCash() < amount then
					status.Text = "You don't have enough cash."
					return
				end
				asking = amount
				confirm.Text = `Yes, tip {Paper.Money(amount)}`
				status.Text = ""
				showTips()
			end)
		end
		cancel.Activated:Connect(function()
			if not isBusy then
				asking = nil
				showTips()
			end
		end)
		confirm.Activated:Connect(function()
			local amount = asking
			if not amount then
				return
			end
			-- Stays on this question if there's no answer, so trying again can't pay twice.
			ask(function(): string
				local result = actions.tip(amount)
				asking = nil
				showTips()
				return if result.ok then `You tipped {ownerName} {Paper.Money(amount)}!` else result.error or "That didn't work."
			end, Paper.GREEN)
		end)
		showTips()

		local done = Paper.Button(frame, "DoneButton", "Done", 19, Paper.RED_TAG)
		place(done, 140, 218, width - 280, 34)
		done.Activated:Connect(close)
	end

	local function notice(text: string)
		noticeCount += 1
		local number = noticeCount
		local old = gui:FindFirstChild("Notice")
		if old then
			old:Destroy()
		end
		local strip = Paper.Label(gui, text, Paper.HAND, 21, Paper.INK)
		strip.Name = "Notice"
		strip.AnchorPoint = Vector2.new(0.5, 0)
		strip.AutomaticSize = Enum.AutomaticSize.X
		strip.Position = UDim2.new(0.5, 0, 0, 16)
		strip.Size = UDim2.fromOffset(0, 42)
		Paper.StylePanel(strip, Paper.STICKY)
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 16)
		padding.PaddingRight = UDim.new(0, 16)
		padding.Parent = strip
		task.delay(NOTICE_SECONDS, function()
			if noticeCount == number then
				strip:Destroy()
			end
		end)
	end

	return { pick = pick, after = after, notice = notice, close = close }
end

return KioskWindows
