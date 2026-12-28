--!strict
--[[
	GameFunnels
	Server / World

	Tells Roblox's Creator Dashboard how players get on (user 2026-12-27: "Can you build my funnels for me as well?"):

		FUNNELS (Analytics > Funnel; FunnelConfig has the steps)
			First meets   once per player: joined, trained, first meet, another meet
			Meet          every meet: started, first attempt, squats, bench, finished
			Crate shop    opened the shop, bought a crate, opened it
			Battle pass   opened it, looked at premium, pressed the price, bought it
			(the tutorial's own funnel, "Onboarding", is TutorialService's)
		COINS (Analytics > Economy): every coin in and out, by what it was for
		LIFTS (Analytics > Custom, "MeetLift"): each meet attempt, good or missed, by lift and by the part it was missed at
		INVITES (Custom, "InvitePressed")

	Roblox counts players, playtime, coming back the next day and Robux by itself: nothing here repeats those.

	THE SERVER SEES THE STEPS where they really happen. Three can only be seen on the player's own screen (opening the pass,
	looking at premium, pressing INVITE): those come by a remote, are checked against a list, and change nothing in the game.

	NOTHING IS SENT FROM STUDIO (Roblox's rule): there each step is printed instead. No names or messages are ever sent.

	PERFORMANCE: a few small messages per player per minute at most. Roblox allows 120 a minute per server plus 20 per
	player; a step already reached is not sent again.
]]

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FunnelConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("FunnelConfig"))
local ServerFolder = script.Parent.Parent
local PlayerDataService = require(ServerFolder:WaitForChild("PlayerData"):WaitForChild("PlayerDataService"))
local TrainingStationService = require(ServerFolder:WaitForChild("Training"):WaitForChild("TrainingStationService"))

local GameFunnels = {}

local STUDIO = RunService:IsStudio()
local SCREEN_STEP_GAP_SECONDS = 0.5
-- The pass opened again within this long is the same look at it.
local SAME_LOOK_SECONDS = 60

type Run = { session: string, reached: { [number]: boolean }, at: number }

local started = false
-- Each player's run through each funnel now.
local runs: { [Player]: { [string]: Run } } = {}
local lastScreenStep: { [Player]: number } = {}
-- Whether the meet a player is in is not their first one.
local anotherMeet: { [Player]: boolean } = {}

local function send(what: string, ...: any)
	if STUDIO then
		local parts = {}
		for _, part in ipairs({ ... }) do
			table.insert(parts, if typeof(part) == "Instance" then part.Name elseif typeof(part) == "table" then HttpService:JSONEncode(part) else tostring(part))
		end
		print("[GameFunnels] (not sent from Studio) " .. what .. ": " .. table.concat(parts, " | "))
		return
	end
	local arguments = table.pack(...)
	task.spawn(function()
		local ok, problem = pcall(function()
			(AnalyticsService :: any)[what](AnalyticsService, table.unpack(arguments, 1, arguments.n))
		end)
		if not ok then
			warn(string.format("[GameFunnels] %s: %s", what, tostring(problem)))
		end
	end)
end

local function fields(first: string?, second: string?, third: string?): { [string]: string }?
	if first == nil then
		return nil
	end
	local Keys = Enum.AnalyticsCustomFieldKeys
	local made: { [string]: string } = { [Keys.CustomField01.Name] = first }
	if second then
		made[Keys.CustomField02.Name] = second
	end
	if third then
		made[Keys.CustomField03.Name] = third
	end
	return made
end

local function custom(player: Player, event: string, first: string?, second: string?, third: string?)
	send("LogCustomEvent", player, event, 1, fields(first, second, third))
end

-- The player got to this step. A step is sent once a run; `extra` (field texts) counts only on a run's first step.
local function reach(player: Player, id: string, step: number, extra: { [string]: string }?)
	local mine = runs[player]
	local run = mine and mine[id]
	local funnel = FunnelConfig.Funnels[id]
	if run == nil or run.reached[step] or (funnel.inOrder and step > 1 and not run.reached[step - 1]) then
		return
	end
	run.reached[step] = true
	send("LogFunnelStepEvent", player, funnel.name, run.session, step, funnel.steps[step], extra)
end

-- A new run, from its first step. `session` stays the same over play sessions for a funnel done once per player.
local function begin(player: Player, id: string, session: string?, extra: { [string]: string }?)
	if player.Parent == nil then
		return
	end
	local mine = runs[player] or {}
	runs[player] = mine
	mine[id] = { session = session or HttpService:GenerateGUID(false), reached = {}, at = os.clock() }
	reach(player, id, 1, extra)
end

local function hasFinishedAMeet(player: Player): boolean
	local data: any = PlayerDataService.getData(player)
	return data ~= nil and typeof(data.ranks) == "table" and typeof(data.ranks.bestPoints) == "number" and data.ranks.bestPoints > 0
end

--------------------------------------------------------------------------------
-- MEETS (LocalMeetService: Local, Regional, State and Nationals)
--------------------------------------------------------------------------------

-- The weigh-in of a meet this player lifts in.
function GameFunnels.meetStarted(player: Player, level: string)
	anotherMeet[player] = hasFinishedAMeet(player)
	begin(player, "Meet", nil, fields("Level - " .. level, if anotherMeet[player] then "Meet - Not the first" else "Meet - First"))
	reach(player, "FirstMeets", if anotherMeet[player] then 5 else 3)
end

-- An attempt with a verdict. `part` is where a miss happened (1 = the lift's first minigame).
function GameFunnels.lifted(player: Player, level: string, lift: string, attempt: number, good: boolean, part: number)
	reach(player, "Meet", 2)
	if attempt >= 3 then
		if lift == "Squat" then
			reach(player, "Meet", 3)
		elseif lift == "Bench" then
			reach(player, "Meet", 4)
		end
	end
	custom(player, "MeetLift", "Lift - " .. lift, if good then "Result - Good lift" else string.format("Result - Missed at part %d", part),
		"Level - " .. level)
end

-- The meet is over and they lifted to the end of it (with a total or without).
function GameFunnels.meetFinished(player: Player)
	reach(player, "Meet", 5)
	reach(player, "FirstMeets", if anotherMeet[player] then 6 else 4)
end

--------------------------------------------------------------------------------
-- THE SHOP AND THE PASS
--------------------------------------------------------------------------------

function GameFunnels.shopOpened(player: Player)
	begin(player, "Shop")
end

function GameFunnels.crateBought(player: Player)
	reach(player, "Shop", 2)
end

function GameFunnels.crateOpened(player: Player)
	reach(player, "Shop", 3)
end

-- Roblox's buying window is up.
function GameFunnels.passPriced(player: Player)
	reach(player, "Pass", 3)
end

function GameFunnels.passBought(player: Player)
	reach(player, "Pass", 4)
end

--------------------------------------------------------------------------------
-- COINS
--------------------------------------------------------------------------------

local Kinds = Enum.AnalyticsEconomyTransactionType
-- The start of a coin change's reason -> Roblox's kind, and what the dashboard calls it (never a player's name).
local COINS: { { starts: string, kind: string?, item: string } } = {
	{ starts = "Admin", kind = nil, item = "" },
	{ starts = "Studio", kind = nil, item = "" },
	{ starts = "Dev coins", kind = nil, item = "" },
	{ starts = "First day", kind = Kinds.Onboarding.Name, item = "First day" },
	{ starts = "Daily reward", kind = Kinds.TimedReward.Name, item = "Daily reward" },
	{ starts = "Playtime reward", kind = Kinds.TimedReward.Name, item = "Playtime reward" },
	{ starts = "Finished with a total", kind = Kinds.Gameplay.Name, item = "Meet: finished" },
	{ starts = "9/9", kind = Kinds.Gameplay.Name, item = "Meet: 9 of 9" },
	{ starts = "Over the limit", kind = Kinds.Gameplay.Name, item = "Meet: over the limit" },
	{ starts = "Gym record", kind = Kinds.Gameplay.Name, item = "Meet: gym record" },
	{ starts = "Own gym record", kind = Kinds.Gameplay.Name, item = "Meet: gym record" },
	{ starts = "cheered", kind = Kinds.Gameplay.Name, item = "Meet: cheering" },
	{ starts = "Gym job", kind = Kinds.Gameplay.Name, item = "Gym job" },
	{ starts = "Set quest", kind = Kinds.Gameplay.Name, item = "Set quest" },
	{ starts = "Rank up", kind = Kinds.Gameplay.Name, item = "Rank up" },
	{ starts = "Battle pass", kind = Kinds.Gameplay.Name, item = "Battle pass" },
	{ starts = "Last season", kind = Kinds.Gameplay.Name, item = "Battle pass" },
	{ starts = "Season crate", kind = Kinds.Gameplay.Name, item = "Season crate" },
	{ starts = "Scrapped gear", kind = Kinds.Shop.Name, item = "Scrapped gear" },
	{ starts = "Gear crate", kind = Kinds.Shop.Name, item = "Gear crate" },
	{ starts = "Steaks", kind = Kinds.Shop.Name, item = "Steaks" },
	{ starts = "Meet meals", kind = Kinds.Shop.Name, item = "Meet meals" },
	{ starts = "Stat Gain Boosters", kind = Kinds.Shop.Name, item = "Stat Gain Boosters" },
	{ starts = "Coach", kind = Kinds.Shop.Name, item = "Coach" },
	{ starts = "Celebration spin", kind = Kinds.Shop.Name, item = "Celebration spin" },
	{ starts = "Walk-out spin", kind = Kinds.Shop.Name, item = "Walk-out spin" },
}

local function coinsMoved(player: Player, change: number, balance: number, reason: string)
	if change == 0 or player.Parent == nil then
		return
	end
	local kind: string?, item = Kinds.Gameplay.Name, "Other"
	if string.find(reason, "^%d+%a+ place$") then
		item = "Meet: top 3"
	elseif string.find(reason, " spin$") and not string.find(reason, "^Celebration") and not string.find(reason, "^Walk") then
		kind, item = Kinds.Shop.Name, "Other spins"
	else
		for _, entry in ipairs(COINS) do
			if string.sub(reason, 1, #entry.starts) == entry.starts then
				kind, item = entry.kind, entry.item
				break
			end
		end
	end
	if kind == nil then
		return -- (an admin's or a test's coins are not the game's)
	end
	local Flow = Enum.AnalyticsEconomyFlowType
	send("LogEconomyEvent", player, if change > 0 then Flow.Source else Flow.Sink, "Coins", math.abs(change), balance, kind, item)
end

--------------------------------------------------------------------------------

local function onScreenStep(player: Player, step: unknown)
	local now = os.clock()
	if typeof(step) ~= "string" or now - (lastScreenStep[player] or -math.huge) < SCREEN_STEP_GAP_SECONDS then
		return
	end
	lastScreenStep[player] = now
	local Steps = FunnelConfig.ScreenSteps
	if step == Steps.PassOpened then
		local run = runs[player] and runs[player].Pass
		if run == nil or now - run.at > SAME_LOOK_SECONDS then
			begin(player, "Pass")
		end
	elseif step == Steps.PremiumLooked then
		reach(player, "Pass", 2)
	elseif step == Steps.InvitePressed then
		custom(player, "InvitePressed")
	end
end

local function joined(player: Player)
	if PlayerDataService.waitForData(player, 60) == nil then
		return
	end
	begin(player, "FirstMeets", tostring(player.UserId))
	if hasFinishedAMeet(player) then
		reach(player, "FirstMeets", 4)
	end
end

function GameFunnels.start()
	if started then
		return
	end
	started = true
	local remote = Instance.new("RemoteEvent")
	remote.Name = FunnelConfig.RemoteName
	remote.Parent = ReplicatedStorage
	remote.OnServerEvent:Connect(onScreenStep)

	PlayerDataService.onCoinsChanged(coinsMoved)
	TrainingStationService.setOnGain(function(player: Player)
		reach(player, "FirstMeets", 2)
	end)

	Players.PlayerAdded:Connect(joined)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(joined, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		runs[player], lastScreenStep[player], anotherMeet[player] = nil, nil, nil
	end)
end

return GameFunnels
