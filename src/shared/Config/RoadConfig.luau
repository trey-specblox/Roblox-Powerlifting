--!strict
--[[
	RoadConfig
	Shared / Config

	THE ROAD TO NATIONALS: the words of the one picture of what a player works for (client UI/RoadCard) and of the line on the right
	that says where they are on it (UI/WhatsNext).

	Why (user, 2027-01-01): "there is a deadspace when players are finished the tutorial ... they should want to do meets but dont
	understand what they are working for".

	Every number is read from the configs that rule the game (MeetLevelConfig, CoinConfig, StateArenaConfig): nothing is set here.
]]

local CoinConfig = require(script.Parent:WaitForChild("CoinConfig"))
local MeetLevelConfig = require(script.Parent:WaitForChild("MeetLevelConfig"))
local MeetPickerConfig = require(script.Parent:WaitForChild("MeetPickerConfig"))
local StateArenaConfig = require(script.Parent:WaitForChild("StateArenaConfig"))

local RoadConfig = {}

export type StopId = "Local" | "State" | "Nationals"
export type Stop = {
	id: StopId,
	name: string,
	picture: string,
	task: string, -- what to do there
	count: string?, -- what its bar counts ("STATE POINTS"); nil: no bar
	prize: string?, -- in the bar's place
	pays: string, -- what finishing one meet there pays
}

-- What finishing a meet at a level pays.
local function finishCoins(level: string): string
	return CoinConfig.format(CoinConfig.LocalMeet.FinishBonus * MeetLevelConfig.Levels[level].potMultiplier)
end

local TOP = MeetLevelConfig.Nationals.TopPlaces

RoadConfig.Stops = {
	{ id = "Local", name = "LOCAL MEETS", picture = MeetPickerConfig.Art.LocalRegional, task = "Finish meets to earn State points",
		count = "STATE POINTS", pays = finishCoins("Local") .. " COINS A MEET" },
	{ id = "State", name = "STATE", picture = MeetPickerConfig.Art.State, task = string.format("Finish in the top %d", TOP),
		count = string.format("TOP %d FINISHES", TOP), pays = finishCoins("State") .. " COINS A MEET" },
	{ id = "Nationals", name = "NATIONALS", picture = MeetPickerConfig.Art.Nationals, task = "Win your weight class",
		prize = "TITLE: " .. string.upper(MeetLevelConfig.Titles.NationalsChampion), pays = finishCoins("Nationals") .. " COINS A MEET" },
} :: { Stop }

RoadConfig.Words = {
	Title = "ROAD TO NATIONALS",
	Why = "Meets are where your stats go up the most.",
	Here = "YOU ARE HERE",
	Done = "DONE",
	-- The next step, by where they are.
	NextLocal = string.format("NEXT: finish a Local meet for +%d State point. Win against other players for +%d.",
		MeetLevelConfig.ladderPointsFor("Local", nil), MeetLevelConfig.ladderPointsFor("Local", 1)),
	NextState = string.format("NEXT: lift at State. %%s It needs %d qualified lifters.", StateArenaConfig.MinimumLifters),
	StateIn = "It starts in %s.",
	StateNow = "One is on right now.",
	NextNationals = "NEXT: you earned your spot! Join the Nationals queue.",
	GoLocal = "GO TO LOCAL MEETS",
	GoState = "GO TO STATE",
	GoNationals = "JOIN THE QUEUE",
	CantGo = "You can't go there right now.",
	-- The line on the right.
	LineLocal = "%d / %d STATE POINTS",
	Qualified = "QUALIFIED FOR STATE",
	NewsState = "YOU QUALIFIED FOR STATE!",
	NewsNationals = "YOU EARNED A NATIONALS SPOT!",
	-- (the MEET button in a meet's hall, Meet/MeetsTab)
	NextMeet = "NEXT MEET",
	LineState = string.format("TOP %d AT STATE  %%d / %%d", TOP),
	LineNationals = "LIFT AT NATIONALS",
	HowLocal = "FINISH A MEET TO EARN POINTS",
	HowNationals = "YOU EARNED YOUR SPOT: JOIN THE QUEUE",
}

return RoadConfig
