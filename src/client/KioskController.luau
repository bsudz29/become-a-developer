--!strict

-- Draws nearby Play Now signs and runs visits to other players' games.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Visits = require(ReplicatedStorage.Shared.Visits)
local KioskFace = require(script.Parent.KioskFace)
local KioskWindows = require(script.Parent.KioskWindows)
local Paper = require(script.Parent.Paper)
local PlaytestController = require(script.Parent.PlaytestController)
local WallCovers = require(script.Parent.WallCovers)

type Entry = { face: KioskFace.Face, prompt: ProximityPrompt?, revision: number, kiosk: Types.Kiosk? }

local SHOW_DISTANCE = 110
local CHECK_SECONDS = 0.5
local PROMPT_DISTANCE = 9
local WINDOW_DISTANCE = 20 -- walking this far from the sign closes the game list

local KioskController = {}

local localPlayer = Players.LocalPlayer
local entries: { [Model]: Entry } = {}
local windows: KioskWindows.Windows? = nil
local openSign: Model? = nil
local isStarting = false
local nextTipId = 1
local initialized = false

local function notify(text: string)
	if windows then
		windows.notice(text)
	end
end

local function getCash(): number
	local stats = localPlayer:FindFirstChild("leaderstats")
	local cash = if stats then stats:FindFirstChild("Cash") else nil
	return if cash and cash:IsA("IntValue") then cash.Value else 0
end

local function showAfter(ownerUserId: number, ownerName: string, played: Types.KioskGame)
	if not windows then
		return
	end
	windows.after(ownerName, played, {
		setLike = function(isLiked: boolean): Types.LikeResult
			return Remotes.Get().SetLike:InvokeServer(ownerUserId, played.id, isLiked)
		end,
		tip = function(amount: number): Types.ActionResult
			-- An error here means no answer came back. The tip may have gone through, so the number stays the same.
			local result: Types.ActionResult = Remotes.Get().SendTip:InvokeServer(nextTipId, ownerUserId, played.id, amount)
			nextTipId += 1
			return result
		end,
		getCash = getCash,
	})
end

local function visit(sign: Model, kiosk: Types.Kiosk, gameId: number)
	local plot, ownerUserId = sign.Parent, sign:GetAttribute(Config.ATTR_OWNER_USER_ID)
	if isStarting or PlaytestController.IsPlaying() or not plot or not plot:IsA("Model") or typeof(ownerUserId) ~= "number" then
		return
	end
	isStarting = true
	openSign = nil
	local ok, result = pcall(function(): Types.VisitResult
		return Remotes.Get().StartVisit:InvokeServer(ownerUserId, gameId)
	end)
	isStarting = false
	local played = if ok then result.game else nil
	if not ok or not result.ok or not played or not result.pcTiers then
		notify(if ok and result.error then result.error else "That game didn't load. Try again.")
		return
	end
	local started, problem = PlaytestController.Start(played, result.pcTiers, {
		plot = plot,
		ownerName = kiosk.ownerName,
		activePlayers = result.activePlayers or 0,
		eventEndsAt = os.clock() + (result.eventSecondsLeft or 0),
		onEnd = function(isClosed: boolean)
			if isClosed then
				notify(`{kiosk.ownerName}'s studio closed or moved.`)
			else
				showAfter(ownerUserId, kiosk.ownerName, played)
			end
		end,
	})
	if not started and problem then
		notify(problem)
	end
end

local function useSign(sign: Model)
	local entry = entries[sign]
	local kiosk = if entry then entry.kiosk else nil
	if not kiosk or not windows or PlaytestController.IsPlaying() then
		return
	elseif #kiosk.games == 1 then
		windows.close()
		visit(sign, kiosk, kiosk.games[1].id)
		return
	end
	openSign = sign
	windows.pick(kiosk, function(gameId: number)
		visit(sign, kiosk, gameId)
	end)
end

local function addPrompt(sign: Model, board: BasePart): ProximityPrompt?
	if sign:GetAttribute(Config.ATTR_OWNER_USER_ID) == localPlayer.UserId then
		return nil -- owners play from their PC, where it counts
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Enabled = false -- until there's something to play
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = board
	prompt.Triggered:Connect(function()
		useSign(sign)
	end)
	return prompt
end

local function remove(sign: Model)
	local entry = entries[sign]
	if entry then
		entries[sign] = nil
		entry.face.destroy()
		if entry.prompt then
			entry.prompt:Destroy()
		end
	end
	if openSign == sign and windows then
		openSign = nil
		windows.close()
	end
end

local function update(sign: Model, board: BasePart)
	local entry = entries[sign]
	if not entry then
		entry = { face = KioskFace.New(board, localPlayer:WaitForChild("PlayerGui")), prompt = addPrompt(sign, board), revision = -1 }
		entries[sign] = entry
	end
	local revision = sign:GetAttribute(Config.ATTR_KIOSK_REVISION)
	if typeof(revision) ~= "number" or revision == entry.revision then
		return
	end
	local ok, kiosk = pcall(function(): Types.Kiosk?
		return Remotes.Get().GetKiosk:InvokeServer(sign:GetAttribute(Config.ATTR_OWNER_USER_ID))
	end)
	if not ok or not kiosk or entries[sign] ~= entry then
		return
	end
	entry.revision = revision
	entry.kiosk = kiosk
	entry.face.show(kiosk)
	if entry.prompt then
		entry.prompt.ObjectText = `Made by {kiosk.ownerName}`
		entry.prompt.ActionText = if #kiosk.games == 1 then `Play {kiosk.games[1].title}` else `Choose from {#kiosk.games} games`
		entry.prompt.Enabled = true
	end
end

local function checkAll()
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for _, sign in CollectionService:GetTagged(Config.KIOSK_TAG) do
		local board = sign:FindFirstChild("Board")
		if sign:IsA("Model") and board and board:IsA("BasePart") then
			if (board.Position - eye).Magnitude < SHOW_DISTANCE then
				update(sign, board)
			else
				remove(sign)
			end
		end
	end
	for sign in entries do
		if not sign:IsDescendantOf(Workspace) then
			remove(sign)
		end
	end
	local kiosks: { [Instance]: Types.Kiosk } = {} -- by plot
	for sign, entry in entries do
		if sign.Parent and entry.kiosk then
			kiosks[sign.Parent] = entry.kiosk
		end
	end
	WallCovers.Update(eye, kiosks)
	local sign = openSign
	local character = localPlayer.Character
	if sign and windows and (not character or (character:GetPivot().Position - sign:GetPivot().Position).Magnitude > WINDOW_DISTANCE) then
		openSign = nil
		windows.close()
	end
end

function KioskController.Init()
	if initialized then
		return
	end
	initialized = true
	windows = KioskWindows.Build(localPlayer:WaitForChild("PlayerGui"))
	Remotes.Get().KioskNotice.OnClientEvent:Connect(function(name: string, amount: number)
		notify(`{name} tipped you {Paper.Money(amount)}!`)
	end)
	Remotes.Get().PlaqueEarned.OnClientEvent:Connect(function(milestone: number)
		notify(`{Visits.Format(milestone)} visits! There's a new plaque on your wall.`)
	end)
	task.spawn(function()
		while true do
			checkAll()
			task.wait(CHECK_SECONDS)
		end
	end)
end

return KioskController
