--!strict

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local SaveData = require(script.Parent.SaveData)

type Transform = (any) -> any
type Update = (userId: number, transform: Transform) -> any
export type LoadStatus = "Loaded" | "Locked" | "Error" | "Invalid"
export type WriteStatus = "Saved" | "Lost" | "Error"
export type Store = {
	Acquire: (userId: number, sessionId: string) -> (LoadStatus, SaveData.Profile?, number?),
	Write: (userId: number, sessionId: string, profile: SaveData.Profile, release: boolean) -> (WriteStatus, number?),
	IsTemporary: (userId: number) -> boolean,
}

local ProfileStore = {}
local LEASE_SECONDS = 150

function ProfileStore.New(update: Update, now: () -> number, temporary: boolean?): Store
	local function acquire(userId: number, sessionId: string): (LoadStatus, SaveData.Profile?, number?)
		local status: LoadStatus = "Error"
		local ok, result = pcall(update, userId, function(current: any)
			local profile: SaveData.Profile
			if current == nil then
				profile = SaveData.New()
			else
				if typeof(current) ~= "table" or typeof(current.leaseUntil) ~= "number" then
					status = "Invalid"
					return nil
				end
				if current.sessionId ~= sessionId and current.leaseUntil > now() then
					status = "Locked"
					return nil
				end
				local decoded = SaveData.Read(current.profile)
				if not decoded then
					status = "Invalid"
					return nil
				end
				profile = decoded
			end
			return { profile = profile, sessionId = sessionId, leaseUntil = now() + LEASE_SECONDS }
		end)
		if not ok then
			warn(`[ProfileStore] Load failed for User_{userId}: {result}`)
			return "Error", nil, nil
		end
		if not result then
			return status, nil, nil
		end
		return "Loaded", SaveData.Read(result.profile), result.leaseUntil
	end

	local function write(
		userId: number,
		sessionId: string,
		profile: SaveData.Profile,
		release: boolean
	): (WriteStatus, number?)
		local ok, result = pcall(update, userId, function(current: any)
			if typeof(current) ~= "table" or current.sessionId ~= sessionId then
				return nil
			end
			return {
				profile = profile,
				sessionId = if release then nil else sessionId,
				leaseUntil = if release then 0 else now() + LEASE_SECONDS,
			}
		end)
		if not ok then
			warn(`[ProfileStore] Save failed for User_{userId}: {result}`)
			return "Error", nil
		end
		if not result then
			return "Lost", nil
		end
		return "Saved", result.leaseUntil
	end

	return {
		Acquire = acquire,
		Write = write,
		IsTemporary = function()
			return temporary == true
		end,
	}
end

local function openMemoryStore(startingCash: number?): Store
	local records: { [number]: any } = {}
	return ProfileStore.New(function(userId, transform)
		if startingCash and records[userId] == nil then
			local profile = SaveData.New()
			profile.cash = math.max(0, math.floor(startingCash))
			records[userId] = { profile = profile, leaseUntil = 0 }
		end
		local nextValue = transform(records[userId])
		if nextValue ~= nil then
			records[userId] = nextValue
		end
		return nextValue
	end, os.time, true)
end

local function openDataStore(dataStore: GlobalDataStore): Store
	return ProfileStore.New(function(userId, transform)
		local result = dataStore:UpdateAsync(`User_{userId}`, function(current, keyInfo)
			local nextValue = transform(current)
			if nextValue == nil then
				return nil
			end
			return nextValue, { userId }, if keyInfo then keyInfo:GetMetadata() else nil
		end)
		return result
	end, os.time)
end

function ProfileStore.Open(): Store
	if not RunService:IsStudio() then
		return openDataStore(DataStoreService:GetDataStore("PlayerProgress"))
	end

	-- Test mode: a fresh plot with this much cash, and real Studio saves stay untouched.
	local testCash = Workspace:GetAttribute(Config.ATTR_STUDIO_TEST_CASH)
	if typeof(testCash) == "number" then
		warn(`[ProfileStore] Test mode is on: temporary progress starting with ${testCash}. Clear Workspace.{Config.ATTR_STUDIO_TEST_CASH} to use saved progress.`)
		return openMemoryStore(testCash)
	end

	local memory = openMemoryStore()
	if game.GameId == 0 then
		warn("[ProfileStore] This unpublished Studio place has temporary progress for this Play session.")
		return memory
	end

	-- Studio progress can persist across Play sessions in a test experience with API access.
	local studioDataStore = DataStoreService:GetDataStore("PlayerProgressStudio")
	local selected: Store? = nil
	local probing = false
	local function selectStore(userId: number): Store
		if userId <= 0 then
			-- Simulated players have shared placeholder IDs.
			return memory
		end
		if not selected and not probing then
			probing = true
			local ok, result = pcall(function()
				return studioDataStore:GetAsync("StudioAccessProbe")
			end)
			local accessDenied = not ok and string.find(string.lower(tostring(result)), "studio access to apis is not allowed", 1, true) ~= nil
			if accessDenied then
				warn("[ProfileStore] Studio API access is disabled. Progress will reset when Play stops. Use a private test experience with Studio API access for durable saves.")
				selected = memory
			else
				-- Transient service errors go through normal load retries, so an outage never starts a fresh profile.
				selected = openDataStore(studioDataStore)
			end
		end
		while not selected do
			task.wait()
		end
		return selected
	end

	return {
		Acquire = function(userId, sessionId)
			return selectStore(userId).Acquire(userId, sessionId)
		end,
		Write = function(userId, sessionId, profile, release)
			return selectStore(userId).Write(userId, sessionId, profile, release)
		end,
		IsTemporary = function(userId)
			return selectStore(userId).IsTemporary(userId)
		end,
	}
end

return ProfileStore
