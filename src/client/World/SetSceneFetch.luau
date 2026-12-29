--!strict
--[[
	SetSceneFetch
	Client / World

	Downloads the models of a gear set's own scenes (server Economy/SetSceneProps) as soon as a player near you wears that set,
	so they are on this computer before the scene that needs them. A model is otherwise only downloaded once it is drawn, and
	some are on screen for less than two seconds: the first time you missed a bench as the Golden King there was no mountain to
	be seen (user 2026-12-28: "for bench when you fail with sun wukong u cant see the boulder").

		SetSceneFetch.near(skin, figure)   a piece in this skin (GearSkinConfig.Skins) is worn by this figure, near the camera

	PERFORMANCE: each set once a session, in the background, and only for sets that real players near you wear.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SetSceneFetch = {}

local FOLDER = "SetSceneProps"
local WAIT_SECONDS = 60
-- Skin -> the scene models its set uses (names in server Economy/SetSceneProps).
local MODELS = {
	Ferry = { "GlassOar", "BoundOar", "Lantern", "FerryToken", "ReedsOne", "ReedsTwo" },
	Drum = { "BigBeater", "DrumStick", "RopeDrum", "Cymbal", "GreatDrum", "SoundHoop" },
	Ryo = { "InkOne", "InkTwo", "InkShroud", "NightDome", "NightCut", "ShadowBlade" },
	Senpu = { "GaleBall", "GaleDome", "GaleCoil", "FloorWhirl", "GaleHair" },
	KingArmour = { "KingCloud", "KingStaff", "MonkeyFire", "KingGiant", "KingMountain", "MountainRocks", "FloorSlabs", "KingAura", "KingRing", "CloudCurl" },
	RoseQueen = { "QueenShield", "QueenGate", "QueenFlames", "QueenStone", "QueenStrap", "QueenLash", "QueenBloom", "QueenPlume" },
} :: { [string]: { string } }

local fetched: { [string]: boolean } = {}

function SetSceneFetch.near(skin: any, figure: Model)
	if typeof(skin) ~= "string" or fetched[skin] then
		return
	end
	local names = MODELS[skin]
	if names == nil or Players:GetPlayerFromCharacter(figure) == nil then
		return
	end
	fetched[skin] = true
	task.spawn(function()
		local props = ReplicatedStorage:WaitForChild(FOLDER, WAIT_SECONDS)
		local wanted: { Instance } = {}
		for _, name in ipairs(names) do
			local model = props and props:WaitForChild(name, WAIT_SECONDS)
			if model then
				table.insert(wanted, model)
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(wanted)
		end)
	end)
end

return SetSceneFetch
