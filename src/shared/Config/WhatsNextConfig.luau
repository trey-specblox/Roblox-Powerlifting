--!strict
--[[
	WhatsNextConfig
	Shared / Config

	Two small lines that were recommended by the play test of 2026-12-29 and are built, but OFF until the user says yes:

		WhatsNext   the quest list's place (UI/QuestTracker) never stands empty: with no quest on it, it says what opens next
		            ("WHAT'S NEXT / 9 more points to lift at STATE", a bar, how to get them; a press opens MEETS)
		CookTimer   while the chef cooks, a chip beside the boosts (UI/BoostBar) says how long it still takes

	In Studio the Workspace attribute StudioWhatsNext = true turns both on for one test, whatever stands here.
]]

local RunService = game:GetService("RunService")

local WhatsNextConfig = {
	WhatsNext = true,
	CookTimer = false,
}

function WhatsNextConfig.on(line: "WhatsNext" | "CookTimer"): boolean
	return WhatsNextConfig[line] or (RunService:IsStudio() and workspace:GetAttribute("StudioWhatsNext") == true)
end

return WhatsNextConfig
