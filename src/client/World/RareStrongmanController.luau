--!strict
--[[
	RareStrongmanController
	Client / World

	The rare strongman on this screen (GAME_DESIGN §45; server RareStrongman.luau):

	- When he arrives, the news line at the top says so with a GO button (the beach in front of his rig); the server sends it
	  to owners of the STRONGMAN ALERT pass only (to everyone while it isn't sold yet).
	- Hold E at him (he is busy with the Hercules Hold) and the NPC talk opens (CoachDialogue, the one the coaches use;
	  E prompts and side menus step aside): "Can't you see I'm busy?" -> you: "What's your secret?" -> "Check my bag...
	  I'll sell you my secret." -> his duffel bag opens (DuffelShop). With his flasks gone he says so first (TITAN FUEL is still in
	  the bag). His lines
	  are ElevenLabs recordings, strained mid-hold (user's pick); words show as they play.

	Display only: what he has and what anything costs comes from the server.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RareStrongmanConfig = require(Shared:WaitForChild("Config"):WaitForChild("RareStrongmanConfig"))
local TutorialConfig = require(Shared:WaitForChild("Config"):WaitForChild("TutorialConfig"))
local RareStrongmanRemotes = require(Shared:WaitForChild("World"):WaitForChild("RareStrongmanRemotes"))

local ClientRoot = script.Parent.Parent
local UIFolder = ClientRoot:WaitForChild("UI")
local CoachDialogue = require(UIFolder:WaitForChild("CoachDialogue"))
local DuffelShop = require(UIFolder:WaitForChild("DuffelShop"))
local MenuKeys = require(UIFolder:WaitForChild("MenuKeys"))
local GymRecordAnnouncer = require(ClientRoot:WaitForChild("Meet"):WaitForChild("GymRecordAnnouncer"))
local PlayerSettings = require(script.Parent:WaitForChild("PlayerSettings"))

local RareStrongmanController = {}

local Lines = RareStrongmanConfig.Lines
local voice: Sound
local talking = false
local latest = 0 -- (counts the messages that he is here: only the newest is shown)

local function speak(key: string)
	local id = (RareStrongmanConfig.Voice :: any)[key]
	if typeof(id) == "string" and id ~= "" then
		voice:Stop()
		voice.SoundId = id
		voice:Play()
	end
end

local function talk(prompt: ProximityPrompt)
	local converse = CoachDialogue.converse
	local figure = prompt:FindFirstAncestorOfClass("Model")
	if converse == nil or figure == nil or talking or DuffelShop.isOpen() then
		return
	end
	local remotes = RareStrongmanRemotes.waitOnClient(ReplicatedStorage)
	local ok, bag = pcall(function()
		return remotes.getBag:InvokeServer()
	end)
	if not ok or typeof(bag) ~= "table" then
		return -- (he has just gone)
	end
	talking = true
	local wantsBag = false
	converse(figure, RareStrongmanConfig.DisplayName, function(say, ask)
		speak("busy")
		say(Lines.busy)
		local answer = ask({ { text = Lines.ask, value = "secret" }, { text = Lines.leave, value = "leave" } })
		if answer ~= "secret" then
			return
		end
		if bag.stock < 1 then
			speak("soldOut")
			say(Lines.soldOut)
			task.wait(2.2)
		else
			speak("bag")
			say(Lines.bag)
			task.wait(1.6)
		end
		wantsBag = true
	end)
	talking = false
	if wantsBag then
		DuffelShop.open()
	end
end

function RareStrongmanController.start()
	local remotes = RareStrongmanRemotes.waitOnClient(ReplicatedStorage)
	voice = Instance.new("Sound")
	voice.Name = "StrongmanVoice"
	PlayerSettings.put(voice, "Voices")
	voice.Volume = 1
	voice.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	DuffelShop.start()
	remotes.arrived.OnClientEvent:Connect(function(news: any)
		if typeof(news) ~= "table" then
			return
		end
		-- Whoever joins while he is here hears it too (user 2026-12-28), once they can see it and use GO: not under the loading
		-- screen or Daily Rewards, not in the dream, not in a meet. It waits for that, and is dropped if he leaves first.
		latest += 1
		local mine = latest
		task.spawn(function()
			local me = Players.LocalPlayer
			while MenuKeys.screenBusy() or MenuKeys.menuOpen() or MenuKeys.isInMeet() or me:GetAttribute(TutorialConfig.DreamAttribute) ~= nil do
				task.wait(0.5)
			end
			task.wait(1)
			local left = (if typeof(news.leavesAt) == "number" then news.leavesAt else 0) - Workspace:GetServerTimeNow()
			if mine ~= latest or left < 20 then
				return
			end
			local minutes = math.max(1, math.ceil(left / 60 - 0.2))
			GymRecordAnnouncer.withButton(string.format(
				"<font color=\"#FACE24\">%s</font> is on the beach for %d more minute%s! His flasks give up to +50%% stats from racks and meets.",
				RareStrongmanConfig.DisplayName, minutes, if minutes == 1 then "" else "s"), 14, "StrongmanBeach", "GO")
		end)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who == Players.LocalPlayer and prompt.Name == "StrongmanTalk" then
			task.spawn(talk, prompt)
		end
	end)
end

return RareStrongmanController
