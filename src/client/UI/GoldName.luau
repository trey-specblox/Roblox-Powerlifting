--!strict
--[[
	GoldName
	Client / UI

	Anyone who bought something (a pass, premium or Titan Fuel) has a GOLD NAME for everybody: over their head (RankNameTags) and in
	the chat (user 2026-12-30: "give them the feeling that buying stuff makes them different"). It gives nothing else. The server
	sets the attribute (PassService, StoreService) and nothing about it is saved: Roblox is asked who owns what.
]]

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local GoldName = {}

GoldName.Attribute = "GoldName"
GoldName.Colour = Color3.fromRGB(255, 208, 46)

function GoldName.has(player: Player): boolean
	return player:GetAttribute(GoldName.Attribute) == true
end

function GoldName.start()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
		local source = message.TextSource
		local player = source and Players:GetPlayerByUserId(source.UserId)
		if player == nil or not GoldName.has(player) or message.PrefixText == "" then
			return nil
		end
		local look = Instance.new("TextChatMessageProperties")
		look.PrefixText = string.format('<font color="#%s"><b>%s</b></font>', GoldName.Colour:ToHex(), message.PrefixText)
		return look
	end
end

return GoldName
