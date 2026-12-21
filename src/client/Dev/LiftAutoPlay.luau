--!strict
--[[
	LiftAutoPlay
	Client / Dev

	STUDIO TEST ONLY. While the workspace attribute StudioAutoPlay is true, it plays the bench's mash and the deadlift's
	typing like a player would, so a Studio test can show the meet lift's effects (LiftJuice) without a person at the
	keyboard: Studio's test tools can't mash the ring or type into the typing game's hidden text box.

		mash    presses about 11 times a second for 1.6 s, then rests 1.2 s (the ring slips: the grind shows)
		typing  types the shown letter every ~0.16 s, about one in five a wrong one, with a short stop now and then

	Does nothing outside Studio. It only calls the same input functions the real controls call; the server still
	replays and judges everything (and StudioForcePhaseResult decides the result in tests).
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Lifting = script.Parent.Parent:WaitForChild("Lifting")
local PowerUI = require(Lifting:WaitForChild("PowerUI"))
local TypingUI = require(Lifting:WaitForChild("TypingUI"))

local LiftAutoPlay = {}

local ATTRIBUTE = "StudioAutoPlay"

local function step()
	if PowerUI.isRunning() then
		if os.clock() % 2.8 < 1.6 then
			PowerUI.registerPress()
			task.wait(0.045)
			PowerUI.registerRelease()
			task.wait(0.045)
		else
			task.wait(0.1)
		end
	elseif TypingUI.isRunning() then
		local token = TypingUI.nextToken()
		if token then
			if math.random() < 0.2 then
				TypingUI.registerToken(if token == "Q" then "Z" else "Q")
			else
				TypingUI.registerToken(token)
			end
		end
		task.wait(if os.clock() % 3 > 2.4 then 0.6 else 0.16)
	else
		task.wait(0.1)
	end
end

function LiftAutoPlay.start()
	if not RunService:IsStudio() then
		return
	end
	task.spawn(function()
		while true do
			if Workspace:GetAttribute(ATTRIBUTE) == true then
				step()
			else
				task.wait(0.5)
			end
		end
	end)
end

return LiftAutoPlay
