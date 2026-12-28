--!strict
--[[
	FriendBonusConfig
	Shared / Config

	Lifting together pays (user 2026-12-27, "a small bonus for playing together", GAME_DESIGN §53): while a Roblox friend is
	in the same server, every meet pays this much more coins. Coins only: training gains and strength are never touched.

	The server alone decides who is a friend and what is paid (World/FriendBonusService); the player attribute is its answer,
	for the INVITE button (client UI/InviteFriends).
]]

local FriendBonusConfig = {}

-- 0.1 = 10% more coins from a meet. The same with one friend here or five.
FriendBonusConfig.CoinShare = 0.1
-- How many friends are in this server now (a player attribute, set by the server).
FriendBonusConfig.Attribute = "FriendsHere"
-- Their first friend's name, for the message when one arrives.
FriendBonusConfig.NameAttribute = "FriendHereName"

function FriendBonusConfig.percentText(): string
	return string.format("+%d%%", math.floor(FriendBonusConfig.CoinShare * 100 + 0.5))
end

-- What a meet's coins are multiplied by for this player right now.
function FriendBonusConfig.factor(player: Player): number
	local here = player:GetAttribute(FriendBonusConfig.Attribute)
	return if typeof(here) == "number" and here > 0 then 1 + FriendBonusConfig.CoinShare else 1
end

return FriendBonusConfig
