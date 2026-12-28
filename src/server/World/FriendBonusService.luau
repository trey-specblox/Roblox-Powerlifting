--!strict
--[[
	FriendBonusService
	Server / World

	Who has a Roblox friend in this server now (FriendBonusConfig): it writes the count on the player as an attribute, which
	the meet's pay reads (PlayerDataService.meetCoinFactor) and the INVITE button shows. Roblox is asked once for each pair
	of players when the second one joins; the answer is never the client's.

	PERFORMANCE: one small question to Roblox per other player when somebody joins. Nothing runs in between.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FriendBonusConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("FriendBonusConfig"))

local FriendBonusService = {}

local TRIES = 3
local TRY_AGAIN_SECONDS = 4

local started = false
-- Each player's friends in this server.
local friendsOf: { [Player]: { [Player]: boolean } } = {}

local function show(player: Player)
	local mine = friendsOf[player]
	if mine == nil or player.Parent == nil then
		return
	end
	local count = 0
	local name: string? = nil
	for friend in pairs(mine) do
		count += 1
		name = name or friend.DisplayName
	end
	player:SetAttribute(FriendBonusConfig.NameAttribute, name)
	player:SetAttribute(FriendBonusConfig.Attribute, count)
end

local function areFriends(one: Player, other: Player): boolean
	for try = 1, TRIES do
		local ok, answer = pcall(function()
			return one:IsFriendsWithAsync(other.UserId)
		end)
		if ok then
			return answer == true
		end
		if try < TRIES then
			task.wait(TRY_AGAIN_SECONDS)
		end
	end
	return false
end

local function joined(player: Player)
	if friendsOf[player] then
		return
	end
	friendsOf[player] = {}
	show(player)
	for other in pairs(table.clone(friendsOf)) do
		if other ~= player then
			task.spawn(function()
				if areFriends(player, other) and friendsOf[player] and friendsOf[other] then
					friendsOf[player][other] = true
					friendsOf[other][player] = true
					show(player)
					show(other)
				end
			end)
		end
	end
end

function FriendBonusService.start()
	if started then
		return
	end
	started = true
	Players.PlayerAdded:Connect(joined)
	for _, player in ipairs(Players:GetPlayers()) do
		joined(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		friendsOf[player] = nil
		for other, theirs in pairs(friendsOf) do
			if theirs[player] then
				theirs[player] = nil
				show(other)
			end
		end
	end)
	-- STUDIO TEST ONLY: workspace StudioFriendHere = a name is a friend here for everyone (nil: they left).
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("StudioFriendHere"):Connect(function()
			local name = Workspace:GetAttribute("StudioFriendHere")
			for player in pairs(friendsOf) do
				player:SetAttribute(FriendBonusConfig.NameAttribute, name)
				player:SetAttribute(FriendBonusConfig.Attribute, if name then 1 else 0)
			end
		end)
	end
end

return FriendBonusService
