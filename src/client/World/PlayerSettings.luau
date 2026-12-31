--!strict
--[[
	PlayerSettings
	Client / World

	What the player turned off on the SETTINGS page (SettingsConfig, UI/SettingsMenu), for everything that asks: isOff(id), and
	put(sound, id), which makes a sound go quiet while its switch is off. One SoundGroup for each switch, its volume 1 or 0: a
	song that is already playing stops being heard at once and is back in its right place when it is turned on again.
	A sound the server makes carries SettingsConfig.soundTag and is put in its group here.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SettingsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("SettingsConfig"))

local PlayerSettings = {}

local groups: { [string]: SoundGroup } = {}

function PlayerSettings.isOff(id: string): boolean
	return Players.LocalPlayer:GetAttribute(SettingsConfig.attribute(id)) == true
end

-- The group of the sounds of this switch. A SoundGroup of its own may go inside it (the coaches' voices).
function PlayerSettings.group(id: string): SoundGroup
	local known = groups[id]
	if known then
		return known
	end
	local group = Instance.new("SoundGroup")
	group.Name = "Setting" .. id
	groups[id] = group
	local function set()
		group.Volume = if PlayerSettings.isOff(id) then 0 else 1
	end
	Players.LocalPlayer:GetAttributeChangedSignal(SettingsConfig.attribute(id)):Connect(set)
	set()
	group.Parent = SoundService
	return group
end

function PlayerSettings.put(sound: Sound, id: string)
	sound.SoundGroup = PlayerSettings.group(id)
end

-- Sounds the server made: tagged ones go in their group as they arrive.
for _, setting in ipairs(SettingsConfig.List) do
	local tag = SettingsConfig.soundTag(setting.id)
	local function take(instance: Instance)
		if instance:IsA("Sound") then
			PlayerSettings.put(instance, setting.id)
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(take)
	for _, instance in ipairs(CollectionService:GetTagged(tag)) do
		take(instance)
	end
end

return PlayerSettings
