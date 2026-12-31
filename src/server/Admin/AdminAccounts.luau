--!strict
--[[
	AdminAccounts
	Server / Admin

	Whose account runs the game: the list AdminService checks, on its own so that anything may ask without needing AdminService.

		isListed(userId)      may use the admin panel
		isUnofficial(userId)  everything of theirs is saved as for anybody, but it isn't OFFICIAL (user 2026-12-31: "make my stats
		                      save, just don't let me be on any official record ... leaderboard ... or qualify for something or
		                      have the world record"): they never stand on a board or a record, get no champion number, and
		                      earn no State ladder points, Nationals placings or Worlds spot (those are emptied on every join:
		                      PlayerDataService; the admin panel's own meets need none).
		                      (In Studio only with the workspace attribute StudioUnofficial = true, to test it.)
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AdminAccounts = {}

local USER_IDS: { [number]: boolean } = {
	[127085964] = true, -- treylicious1
}

function AdminAccounts.isListed(userId: number): boolean
	return USER_IDS[userId] == true
end

function AdminAccounts.isUnofficial(userId: number): boolean
	return USER_IDS[userId] == true and (not RunService:IsStudio() or Workspace:GetAttribute("StudioUnofficial") == true)
end

return AdminAccounts
