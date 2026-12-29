--!strict
--[[
	FirstMeetHelp
	Server / Meet

	A new player's very first meet (the first day's, alone with computer lifters): after a miss, the next try at that lift is
	easier, as in the dream (World/TutorialDream). Without it three missed squats meant BOMBED OUT, and six more lifts that
	counted for nothing (overnight play test 2026-12-29). Only at weights up to their Competition Number: over it a lift stays
	hard for everybody. Switch: LocalMeetConfig.FirstMeetHelp.On (on since the user's yes, 2026-12-29).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local ModifierFolder = Shared:WaitForChild("Modifiers")
local ModifierChannel = require(ModifierFolder:WaitForChild("ModifierChannel"))
local ModifierSet = require(ModifierFolder:WaitForChild("ModifierSet"))

local FirstMeetHelp = {}

-- `history`: their tries at this lift so far. nil: no help.
function FirstMeetHelp.after(first: boolean?, history: { { result: string } }, weightKg: number, cn: number?): ModifierSet.ModifierSet?
	local Help = LocalMeetConfig.FirstMeetHelp
	local on = Help.On or (RunService:IsStudio() and Workspace:GetAttribute("StudioFirstMeetHelp") == true)
	if not on or first ~= true or cn == nil or weightKg > cn + 1e-6 then
		return nil
	end
	local misses = 0
	for _, try in ipairs(history) do
		misses += if try.result == "NoLift" then 1 else 0
	end
	local step = Help.AfterMisses[math.min(misses, #Help.AfterMisses)]
	if step == nil then
		return nil
	end
	local set = ModifierSet.create()
	ModifierSet.add(set, { channel = ModifierChannel.BaseDifficulty, operation = "Multiply", value = step.difficulty, source = "FirstMeet" })
	ModifierSet.add(set, { channel = ModifierChannel.EffectiveTechnique, operation = "Add", value = step.technique, source = "FirstMeet" })
	return set
end

return FirstMeetHelp
