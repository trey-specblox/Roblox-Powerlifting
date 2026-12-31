--!strict
--[[
	SettingsService
	Server / PlayerData

	Keeps the SETTINGS page's switches with the player's save (SettingsConfig, client UI/SettingsMenu). The client may only say
	on or off for a switch on the list, a few times a second; the attributes tell it what was kept. MUSIC has its own
	(MusicSettingService). Nothing here changes what a player owns or earns.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("SettingsConfig"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local SettingsService = {}

local GAP_SECONDS = 0.15 -- for each switch
local lastAt: { [Player]: { [string]: number } } = {}

local function show(player: Player)
	if PlayerDataService.waitForData(player, 60) == nil then
		return
	end
	local off = PlayerDataService.settingsOff(player)
	for _, setting in ipairs(SettingsConfig.List) do
		if SettingsConfig.isKept(setting.id) then
			player:SetAttribute(SettingsConfig.attribute(setting.id), off[setting.id] == true)
		end
	end
end

function SettingsService.start()
	local remote = Instance.new("RemoteEvent")
	remote.Name = SettingsConfig.RemoteName
	remote.OnServerEvent:Connect(function(player: Player, id: unknown, off: unknown)
		if typeof(id) ~= "string" or typeof(off) ~= "boolean" or not SettingsConfig.isKept(id) then
			return
		end
		local key = id
		local now = os.clock()
		local mine = lastAt[player] or {}
		lastAt[player] = mine
		if now - (mine[key] or -math.huge) < GAP_SECONDS then
			return
		end
		mine[key] = now
		if PlayerDataService.setSettingOff(player, key, off) then
			player:SetAttribute(SettingsConfig.attribute(key), off)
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

return SettingsService
