--!strict
--[[
	GoldName
	Client / UI

	Anyone who bought something (a pass, premium or Titan Fuel) has a GOLD NAME for everybody: over their head (RankNameTags) and in
	the chat (user 2026-12-30: "give them the feeling that buying stuff makes them different"). It gives nothing else. The server
	sets the attribute (PassService, StoreService) and nothing about it is saved: Roblox is asked who owns what.

	They choose whether to wear it (user 2026-12-30: "where do we equipt gold name you didnt even add that to the customization"): RANKS >
	TITLES, SETTINGS, and the card after buying (UI/PurchaseCard) are the same switch, SettingsConfig "GoldName", which is saved.

		GoldName.owns(player)   they bought something      GoldName.has(player)   and wear it: draw their name gold
		GoldName.wear(on)       this player's own choice
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local SettingsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("SettingsConfig"))

local GoldName = {}

local SWITCH = "GoldName"

GoldName.Attribute = "GoldName"
GoldName.Colour = Color3.fromRGB(255, 208, 46)

-- (true while it is switched off)
GoldName.OffAttribute = SettingsConfig.attribute(SWITCH)

function GoldName.owns(player: Player): boolean
	return player:GetAttribute(GoldName.Attribute) == true
end

function GoldName.has(player: Player): boolean
	return GoldName.owns(player) and player:GetAttribute(GoldName.OffAttribute) ~= true
end

function GoldName.wear(on: boolean)
	Players.LocalPlayer:SetAttribute(GoldName.OffAttribute, not on) -- (at once; the server's own answer follows)
	local remote = ReplicatedStorage:FindFirstChild(SettingsConfig.RemoteName)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(SWITCH, not on)
	end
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
