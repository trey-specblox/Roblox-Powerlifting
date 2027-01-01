--!strict
--[[
	WhatsNext
	Client / UI

	THE ROAD TO NATIONALS, where this player is on it: State points first, then top places at State, then Nationals. UI/QuestTracker
	writes it on the right, above the quests. A press opens the whole road in one picture (UI/RoadCard), and the first day ends with
	that picture (UI/Tutorial, WhatsNext.openRoad). (Shared/Config/WhatsNextConfig turns the line off.)

	Why (play test 2026-12-29): after the first day, after the daily reward and after a meet nothing on the screen said what to do
	next, and a player who only stands at the racks hardly gets anywhere (103 kg after 30 days against 415 kg with a meet a day).

	Display only: the numbers are the server's own answer to the MEETS picker (LocalMeetRemotes.LobbyState). Nothing is sent but the
	question itself, once on joining and once after each meet.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KitchenConfig = require(Shared:WaitForChild("Config"):WaitForChild("KitchenConfig"))
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local LocalRoomConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalRoomConfig"))
local MockMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("MockMeetConfig"))
local RoadConfig = require(Shared:WaitForChild("Config"):WaitForChild("RoadConfig"))
local TeleportRemotes = require(Shared:WaitForChild("World"):WaitForChild("TeleportRemotes"))
local TutorialConfig = require(Shared:WaitForChild("Config"):WaitForChild("TutorialConfig"))
local WhatsNextConfig = require(Shared:WaitForChild("Config"):WaitForChild("WhatsNextConfig"))
local LocalMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalMeetRemotes"))
local ArrivalView = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("ArrivalView"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local RankMoment = require(script.Parent:WaitForChild("RankMoment"))
local RoadCard = require(script.Parent:WaitForChild("RoadCard"))

local W = RoadConfig.Words

local WhatsNext = {}

-- `share`: how far along it is, 0 to 1 (nil: no bar).
-- `stop` and `have`: where on the road, and how many of what it counts (a rise is shown).
export type Goal = { goal: string, how: string, share: number?, stop: string, have: number }

local lobby: LocalMeetRemotes.LobbyState? = nil
local openMeets: ((at: string?) -> ())? = nil
local started = false

-- Meet/LocalMeetController: what a press on the line does (opens MEETS).
function WhatsNext.setOpen(open: (at: string?) -> ())
	openMeets = open
end

-- How long until this server's next State meet (nil: no State hall here; 0: one is on).
local function stateIn(): number?
	for _, meet in ipairs(if lobby then lobby.meets else {}) do
		if meet.state then
			return if meet.running then 0 else math.max(0, meet.nextStartAt - Workspace:GetServerTimeNow())
		end
	end
	return nil
end

-- Which stop of the road they are at.
local function stop(ladder: any, nationals: any): RoadConfig.StopId
	return if nationals and nationals.qualified then "Nationals" elseif ladder.qualified then "State" else "Local"
end

-- The whole road in one picture. `said`: the Gym Owner's words, when he is the one who shows it.
-- `said`: somebody's words under the title. `news`: a stop has just been reached (the title says it).
function WhatsNext.openRoad(said: string?, news: string?)
	local ladder = lobby and lobby.ladder
	if ladder == nil then
		if said == nil and openMeets then
			openMeets() -- (the save is still being read)
		end
		return
	end
	local nationals = (lobby :: LocalMeetRemotes.LobbyState).nationals
	local at = stop(ladder, nationals)
	local function trip(place: string): () -> string?
		return function(): string?
			local ok, went, message = pcall(function()
				return ArrivalView.ask(TeleportRemotes.waitForClient(ReplicatedStorage), place)
			end)
			return if ok and went == true then nil elseif ok and typeof(message) == "string" then message else W.CantGo
		end
	end
	local counts: { [string]: { have: number, need: number } } = { Local = { have = ladder.points, need = ladder.target } }
	if nationals then
		counts.State = { have = nationals.placings, need = nationals.target }
	end
	RoadCard.open({
		at = at,
		counts = counts,
		next = function(): string
			if at == "Local" then
				return W.NextLocal
			elseif at == "State" then
				local left = stateIn()
				return string.format(W.NextState, if left == nil then "" elseif left <= 0 then W.StateNow else string.format(W.StateIn, KitchenConfig.clockText(left)))
			end
			return W.NextNationals
		end,
		button = if at == "Local" then W.GoLocal elseif at == "State" then W.GoState else W.GoNationals,
		go = if at == "Local" then trip("LocalMeet") elseif at == "State" then trip("StateArena") else function(): string?
			if openMeets then
				task.defer(openMeets, "Nationals")
			end
			return nil
		end,
	}, said, news)
end

-- A STOP REACHED (user 2027-01-01): the biggest step on the road was one line among the meet's results. Once the player is
-- out of the meet and nothing else is on the screen, the road opens by itself with it ticked off.
local reached: string? = nil
local lastStop: { at: RoadConfig.StopId, class: string }? = nil
local function free(): boolean
	local player = Players.LocalPlayer
	return WhatsNext.goal() ~= nil and not MenuKeys.screenBusy() and not MenuKeys.menuOpen() and not MenuKeys.isInMeet() and not RankMoment.waiting()
		and not RankMoment.showing() and not RoadCard.isOpen() and player.PlayerGui:FindFirstChild("TitleUnlocked") == nil
end
local function lookForNews(fresh: LocalMeetRemotes.LobbyState)
	local ladder = fresh.ladder
	if ladder == nil then
		return
	end
	local at, before = stop(ladder, fresh.nationals), lastStop
	lastStop = { at = at, class = ladder.classKey }
	-- (another weight class is another road: no news)
	if before == nil or before.class ~= ladder.classKey or before.at == at then
		return
	end
	local words = if at == "State" and before.at == "Local" then W.NewsState elseif at == "Nationals" then W.NewsNationals else nil
	local waiting = reached ~= nil
	reached = words
	if words == nil or waiting then
		return
	end
	task.spawn(function()
		local calm = 0
		while reached and calm < 3 do
			task.wait(0.5)
			calm = if free() then calm + 1 else 0
		end
		local now = reached
		reached = nil
		if now then
			WhatsNext.openRoad(nil, now)
		end
	end)
end

function WhatsNext.press()
	WhatsNext.openRoad()
end

-- The goal to show now, or nil: during the first day, in the opening dream, in a meet or its room there is none.
function WhatsNext.goal(): Goal?
	local player = Players.LocalPlayer
	local ladder = lobby and lobby.ladder
	if not WhatsNextConfig.on("WhatsNext") or ladder == nil or player:GetAttribute(TutorialConfig.StepAttribute) ~= nil
		or player:GetAttribute(TutorialConfig.DreamAttribute) ~= nil or player:GetAttribute("LoadingScreen") == true
		or player:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil or player:GetAttribute(LocalRoomConfig.InRoomAttribute) ~= nil
		or player:GetAttribute(MockMeetConfig.SlotAttribute) ~= nil then
		return nil
	end
	local nationals = (lobby :: LocalMeetRemotes.LobbyState).nationals
	local at = stop(ladder, nationals)
	if at == "Local" then
		return { goal = string.format(W.LineLocal, ladder.points, ladder.target), how = W.HowLocal, stop = at, have = ladder.points, share = math.clamp(ladder.points / ladder.target, 0, 1) }
	elseif at == "Nationals" then
		return { goal = W.LineNationals, how = W.HowNationals, stop = at, have = 0 }
	end
	local left = stateIn()
	local have, need = if nationals then nationals.placings else 0, if nationals then nationals.target else 10
	return {
		goal = string.format(W.LineState, have, need),
		how = if left == nil then "" elseif left <= 0 then "STATE IS ON NOW: COME AND WATCH" else "NEXT STATE MEET IN " .. KitchenConfig.clockText(left),
		stop = at,
		have = have,
		share = math.clamp(have / math.max(need, 1), 0, 1),
	}
end

-- `changed` is called when the numbers have.
function WhatsNext.start(changed: () -> ())
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remotes = LocalMeetRemotes.waitForClient(ReplicatedStorage)
	remotes.lobby.OnClientEvent:Connect(function(fresh: LocalMeetRemotes.LobbyState)
		lobby = fresh
		changed()
		lookForNews(fresh)
	end)
	for _, name in ipairs({ LocalMeetConfig.VenueAttribute, LocalRoomConfig.InRoomAttribute, MockMeetConfig.SlotAttribute, TutorialConfig.StepAttribute, TutorialConfig.DreamAttribute, "LoadingScreen" }) do
		player:GetAttributeChangedSignal(name):Connect(changed)
	end
	-- (after a meet, or on another place: the points have moved)
	player:GetAttributeChangedSignal(LocalMeetConfig.VenueAttribute):Connect(function()
		if player:GetAttribute(LocalMeetConfig.VenueAttribute) == nil then
			remotes.lobbyRequest:FireServer()
		end
	end)
	-- (the server answers without a ladder until this player's save has been read)
	for _ = 1, 20 do
		remotes.lobbyRequest:FireServer()
		task.wait(3)
		if lobby and lobby.ladder then
			break
		end
	end
end

return WhatsNext
