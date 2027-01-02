--!strict

-- The "What's hot" panel on both PCs: today's skin, what it pays, and how long it lasts.
-- Small screens get a one-line version.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Team = require(ReplicatedStorage.Shared.Team)
local Themes = require(ReplicatedStorage.Shared.Themes)
local Trending = require(ReplicatedStorage.Shared.Trending)
local Types = require(ReplicatedStorage.Shared.Types)
local Paper = require(script.Parent.Paper)
local StagePictures = require(script.Parent.StagePictures)

export type Style = {
	font: Enum.Font, -- the skin's name and bonus
	bodyFont: Enum.Font,
	ink: Color3,
	muted: Color3,
	good: Color3,
	bodySize: number,
}
export type Panel = {
	setCompact: (boolean) -> (),
	render: (Types.HostingSnapshot?) -> (),
}

local TrendPanel = {}

-- One line about what's hot, for places without room for the panel.
function TrendPanel.GetLine(percent: number): string
	local hot, secondsLeft = Trending.Get()
	return `What's hot: {Themes.Get(hot).name}, +{percent}% cash ({Paper.Countdown(secondsLeft)} left)`
end

-- Fills `parent`, starting `top` pixels down.
function TrendPanel.Build(parent: GuiObject, top: number, style: Style): Panel
	local full = Instance.new("Frame")
	full.Name = "Full"
	full.BackgroundTransparency = 1
	full.Position = UDim2.fromOffset(0, top)
	full.Size = UDim2.new(1, 0, 1, -top)
	full.Parent = parent
	local picture = StagePictures.MakeViewport(full)
	picture.Position = UDim2.fromOffset(10, 0)
	picture.Size = UDim2.new(1, -20, 0, 96)

	local function addLabel(y: number, height: number, font: Enum.Font, size: number, color: Color3): TextLabel
		local label = Paper.Label(full, "", font, size, color)
		label.Position = UDim2.fromOffset(12, y)
		label.Size = UDim2.new(1, -20, 0, height)
		label.TextWrapped = true
		label.TextYAlignment = Enum.TextYAlignment.Top
		return label
	end
	local nameLabel = addLabel(102, 26, style.font, 22, style.ink)
	local bonusLabel = addLabel(128, 22, style.font, 18, style.good)
	local statusLabel = addLabel(152, 44, style.bodyFont, style.bodySize, style.ink)
	local timeLabel = addLabel(198, 24, style.bodyFont, style.bodySize, style.muted)

	local line = Paper.Label(parent, "", style.bodyFont, 16, style.ink)
	line.Name = "Line"
	line.Position = UDim2.fromOffset(8, 0)
	line.Size = UDim2.new(1, -12, 1, 0)
	line.TextTruncate = Enum.TextTruncate.AtEnd
	line.Visible = false

	local shown = ""
	return {
		setCompact = function(compact: boolean)
			full.Visible = not compact
			line.Visible = compact
		end,
		render = function(snapshot: Types.HostingSnapshot?)
			local hot, secondsLeft = Trending.Get()
			local gameType = if snapshot then snapshot.gameType else GameTypes.DEFAULT
			local percent = Team.GetTrendPercent(if snapshot then snapshot.team else {})
			local isPublished = snapshot ~= nil and snapshot.hasPublishedGame
			local isEarning = isPublished and snapshot ~= nil and snapshot.theme == hot
			local key = `{hot}/{gameType}`
			if key ~= shown then
				shown = key
				StagePictures.ShowSkin(picture, gameType, hot)
			end
			nameLabel.Text = Themes.Get(hot).name
			bonusLabel.Text = `+{percent}% cash`
			statusLabel.Text = if isEarning then "Your game is earning it!"
				elseif isPublished then "Switch your game's skin to earn it."
				else "Publish with this skin to earn it."
			statusLabel.TextColor3 = if isEarning then style.good else style.ink
			timeLabel.Text = `next in {Paper.Countdown(secondsLeft)}`
			line.Text = if isEarning then `Hot skin on: +{percent}% cash, {Paper.Countdown(secondsLeft)} left` else TrendPanel.GetLine(percent)
			line.TextColor3 = if isEarning then style.good else style.ink
		end,
	}
end

return TrendPanel
