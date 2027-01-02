--!strict

-- Who each player has hired. HostingService checks the PC before calling Hire.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Buildings = require(ReplicatedStorage.Shared.Buildings)
local Team = require(ReplicatedStorage.Shared.Team)
local Types = require(ReplicatedStorage.Shared.Types)
local EconomyService = require(script.Parent.EconomyService)

local TeamService = {}

local rosterByUserId: { [number]: Team.Roster } = {}

function TeamService.Get(player: Player): Team.Roster
	return rosterByUserId[player.UserId] or {}
end

-- Asking for someone already hired is fine and costs nothing, so a lost reply can't charge twice.
function TeamService.Hire(player: Player, roleId: any): Types.ActionResult
	local roster = rosterByUserId[player.UserId]
	if not roster then
		return { ok = false, error = "Wait for your plot to load." }
	end
	local role = Team.Get(roleId)
	if not role then
		return { ok = false, error = "Nobody does that job." }
	end
	if Buildings.GetLevel(player) < role.unlockLevel then
		return { ok = false, error = `The {role.name} needs {Buildings.Get(role.unlockLevel).title}.` }
	end
	if Team.Has(roster, role.id) then
		return { ok = true }
	end
	if not EconomyService.TrySpend(player, role.price) then
		return { ok = false, error = `Not enough cash (${role.price} needed).` }
	end
	table.insert(roster, role.id)
	return { ok = true }
end

function TeamService.StartPlayer(player: Player, roster: Team.Roster)
	rosterByUserId[player.UserId] = table.clone(roster)
end

function TeamService.StopPlayer(player: Player)
	rosterByUserId[player.UserId] = nil
end

return TeamService
