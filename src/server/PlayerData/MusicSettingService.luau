--!strict
--[[
	MusicSettingService
	Server / PlayerData

	Keeps the player's music on/off choice with their save (MusicConfig, client World/MusicPlayer). The client may only say on
	or off, a few times a minute; the attribute tells it what was kept.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MusicConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MusicConfig"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local MusicSettingService = {}

local GAP_SECONDS = 0.25
local lastAt: { [Player]: number } = {}

local function show(player: Player)
	if PlayerDataService.waitForData(player, 60) ~= nil then
		player:SetAttribute(MusicConfig.OffAttribute, PlayerDataService.isMusicOff(player))
	end
end

function MusicSettingService.start()
	local remote = Instance.new("RemoteEvent")
	remote.Name = MusicConfig.RemoteName
	remote.OnServerEvent:Connect(function(player: Player, off: unknown)
		local now = os.clock()
		if typeof(off) ~= "boolean" or now - (lastAt[player] or 0) < GAP_SECONDS then
			return
		end
		lastAt[player] = now
		if PlayerDataService.setMusicOff(player, off) then
			player:SetAttribute(MusicConfig.OffAttribute, off)
		end
	end)
	remote.Parent = ReplicatedStorage
	Players.PlayerAdded:Connect(show)
	Players.PlayerRemoving:Connect(function(player)
		lastAt[player] = nil
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(show, player)
	end
end

return MusicSettingService
