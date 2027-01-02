--!strict

-- The Play Now signs outside studios: what visitors can play there, their thumbs-ups, and their tips.
-- Visits run on the visitor's own client and never touch the owner's playtest, updates, or Launch Hype.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameTypes = require(ReplicatedStorage.Shared.GameTypes)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local EconomyService = require(script.Parent.EconomyService)
local HostingService = require(script.Parent.HostingService)
local KioskSign = require(script.Parent.KioskSign)
local PlotService = require(script.Parent.PlotService)
local TextFilter = require(script.Parent.TextFilter)

type Sign = { model: Model, plot: Model, key: string, revision: number }

local RECHECK_SECONDS = 60 -- before asking again about a title that couldn't be checked

local KioskService = {}

local signs: { [Player]: Sign } = {}
local titles: { [Player]: { [string]: string } } = {} -- as typed -> filtered
local checkedAt: { [Player]: { [string]: number } } = {}
local visited: { [Player]: { [string]: boolean } } = {} -- the games each visitor has played here
local lastTip: { [Player]: { id: number, at: number } } = {}
local initialized = false

-- Shows the game type's own name until the title has been checked.
local function getTitle(owner: Player, title: string, gameType: string): string
	local safe = GameTypes.Get(gameType).defaultTitle
	local known, checked = titles[owner], checkedAt[owner]
	if title == safe or not known or not checked then
		return safe
	elseif known[title] then
		return known[title]
	end
	local now = os.clock()
	if not checked[title] or now - checked[title] > RECHECK_SECONDS then
		checked[title] = now
		task.spawn(function()
			local filtered = TextFilter.ForEveryone(title, owner.UserId)
			if filtered then
				known[title] = filtered -- the next hosting tick redraws the sign
			end
		end)
	end
	return safe
end

local function getGames(owner: Player, visitorId: number): ({ Types.KioskGame }, number)
	local games, selectedId = HostingService.GetPublicGames(owner, visitorId)
	for _, each in games do
		each.title = getTitle(owner, each.title, each.gameType)
	end
	return games, selectedId
end

local function removeSign(owner: Player)
	local sign = signs[owner]
	if sign then
		signs[owner] = nil
		sign.model:Destroy()
	end
end

-- Puts up the sign, takes it down, or tells clients to redraw it. Clients ask for what's on it themselves.
local function refresh(owner: Player)
	local plot = PlotService.GetPlot(owner)
	local games, selectedId = getGames(owner, 0)
	if not plot or not titles[owner] or #games == 0 then
		removeSign(owner)
		return
	end
	local sign = signs[owner]
	if sign and sign.plot ~= plot.model then
		removeSign(owner) -- the studio was replaced by a rebirth
		sign = nil
	end
	local key = HttpService:JSONEncode({ games = games, selectedId = selectedId })
	if sign and sign.key == key then
		return
	end
	if not sign then
		sign = { model = KioskSign.New(plot), plot = plot.model, key = key, revision = 0 }
		signs[owner] = sign
	end
	sign.key = key
	sign.revision += 1
	sign.model:SetAttribute(Config.ATTR_KIOSK_REVISION, sign.revision)
	if not sign.model.Parent then
		CollectionService:AddTag(sign.model, Config.KIOSK_TAG)
		sign.model.Parent = plot.model
	end
end

local function getOwner(ownerUserId: any): Player?
	if typeof(ownerUserId) ~= "number" then
		return nil
	end
	local owner = Players:GetPlayerByUserId(ownerUserId)
	return if owner and signs[owner] then owner else nil
end

local function getVisitKey(owner: Player, gameId: number): string
	return `{owner.UserId}/{gameId}`
end

local function handleGetKiosk(player: Player, ownerUserId: any): Types.Kiosk?
	local owner = getOwner(ownerUserId)
	if not owner then
		return nil
	end
	local games, selectedId = getGames(owner, player.UserId)
	return { ownerName = owner.DisplayName, games = games, selectedId = selectedId }
end

local function handleStartVisit(player: Player, ownerUserId: any, gameId: any): Types.VisitResult
	local owner, visits = getOwner(ownerUserId), visited[player]
	if not owner or not visits then
		return { ok = false, error = "That game isn't live anymore." }
	elseif owner == player then
		return { ok = false, error = "Play your own game from your PC." }
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not (root and root:IsA("BasePart")) or (root.Position - signs[owner].model:GetPivot().Position).Magnitude > Config.STORE_INTERACT_DISTANCE then
		return { ok = false, error = "Move closer to the sign." }
	end
	local visit = HostingService.GetVisit(owner, gameId, player.UserId)
	if visit.ok and visit.game then
		visit.game.title = getTitle(owner, visit.game.title, visit.game.gameType)
		local key = getVisitKey(owner, gameId)
		if not visits[key] then
			visits[key] = true
			HostingService.CountVisitor(owner, gameId)
		end
	end
	return visit
end

-- Likes and tips are for games the player has tried. Returns the owner, or why not.
local function checkVisitor(player: Player, ownerUserId: any, gameId: any): (Player?, string)
	local owner, visits = getOwner(ownerUserId), visited[player]
	if not owner or not visits then
		return nil, "That studio just closed."
	elseif typeof(gameId) ~= "number" or owner == player or not visits[getVisitKey(owner, gameId)] then
		return nil, "Play the game first."
	end
	return owner, ""
end

local function handleSetLike(player: Player, ownerUserId: any, gameId: any, isLiked: any): Types.LikeResult
	local owner, problem = checkVisitor(player, ownerUserId, gameId)
	if not owner then
		return { ok = false, error = problem }
	elseif typeof(isLiked) ~= "boolean" then
		return { ok = false, error = "Action failed." }
	end
	return HostingService.SetLike(owner, gameId, player.UserId, isLiked)
end

-- `tipId` goes up with each tip in a session. Sending the same one again, after a lost reply, doesn't pay twice.
-- Nothing here yields, so the cash leaves one player and reaches the other together.
local function handleSendTip(player: Player, tipId: any, ownerUserId: any, gameId: any, amount: any): Types.ActionResult
	if typeof(tipId) ~= "number" or tipId % 1 ~= 0 or tipId < 1 or not table.find(Config.TIP_AMOUNTS, amount) then
		return { ok = false, error = "That tip didn't work. Try again." }
	end
	local last, now = lastTip[player], os.clock()
	if last and tipId <= last.id then
		return { ok = true }
	end
	local owner, problem = checkVisitor(player, ownerUserId, gameId)
	if not owner then
		return { ok = false, error = problem }
	end
	local visit = HostingService.GetVisit(owner, gameId, player.UserId)
	if not visit.ok then
		return { ok = false, error = visit.error }
	elseif last and now - last.at < Config.TIP_WAIT_SECONDS then
		return { ok = false, error = "Wait a few seconds before tipping again." }
	elseif not EconomyService.TrySpend(player, amount) then
		return { ok = false, error = "You don't have enough cash." }
	end
	EconomyService.AddCash(owner, amount)
	lastTip[player] = { id = tipId, at = now }
	Remotes.Get().KioskNotice:FireClient(owner, player.DisplayName, amount)
	return { ok = true }
end

-- Call before the player's games load, so the first refresh can put up their sign.
function KioskService.StartPlayer(player: Player)
	titles[player] = {}
	checkedAt[player] = {}
	visited[player] = {}
end

function KioskService.StopPlayer(player: Player)
	removeSign(player)
	titles[player] = nil
	checkedAt[player] = nil
	visited[player] = nil
	lastTip[player] = nil
end

function KioskService.Init()
	if initialized then
		return
	end
	initialized = true
	local remotes = Remotes.Get()
	remotes.GetKiosk.OnServerInvoke = handleGetKiosk
	remotes.StartVisit.OnServerInvoke = handleStartVisit
	remotes.SetLike.OnServerInvoke = handleSetLike
	remotes.SendTip.OnServerInvoke = handleSendTip
	HostingService.OnChanged(refresh)
end

return KioskService
