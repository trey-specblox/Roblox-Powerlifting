--!strict
--[[
	WhatsNext
	Client / UI

	What this player should do next, in one goal: the ladder to State, then the next State meet. UI/QuestTracker writes it in
	the quest list's place while no quest is on it. OFF until the user says yes (Shared/Config/WhatsNextConfig).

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
local MeetLevelConfig = require(Shared:WaitForChild("Config"):WaitForChild("MeetLevelConfig"))
local TutorialConfig = require(Shared:WaitForChild("Config"):WaitForChild("TutorialConfig"))
local WhatsNextConfig = require(Shared:WaitForChild("Config"):WaitForChild("WhatsNextConfig"))
local LocalMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalMeetRemotes"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))

local WhatsNext = {}

-- `share`: how far along it is, 0 to 1 (nil: no bar).
export type Goal = { goal: string, how: string, share: number? }

local lobby: LocalMeetRemotes.LobbyState? = nil
local openMeets: (() -> ())? = nil
local started = false

-- Meet/LocalMeetController: what a press on the line does (opens MEETS).
function WhatsNext.setOpen(open: () -> ())
	openMeets = open
end

function WhatsNext.press()
	if openMeets then
		openMeets()
	end
end

-- The goal to show now, or nil: during the first day, in the opening dream, in a meet or its room there is none.
function WhatsNext.goal(): Goal?
	local player = Players.LocalPlayer
	local ladder = lobby and lobby.ladder
	if not WhatsNextConfig.on("WhatsNext") or ladder == nil or player:GetAttribute(TutorialConfig.StepAttribute) ~= nil
		or player:GetAttribute(TutorialConfig.DreamAttribute) ~= nil or player:GetAttribute("LoadingScreen") == true
		or player:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil or player:GetAttribute(LocalRoomConfig.InRoomAttribute) ~= nil then
		return nil
	end
	if not ladder.qualified then
		local left = math.max(1, ladder.target - ladder.points)
		return {
			goal = string.format("%d more point%s to lift at STATE", left, if left == 1 then "" else "s"),
			how = string.format(if UIStyle.isTouchOnly() then "LOCAL MEET: %d TO %d POINTS" else "LOCAL MEET: +%d ALONE, UP TO +%d WITH PLAYERS", MeetLevelConfig.ladderPointsFor("Local", nil),
				MeetLevelConfig.ladderPointsFor("Local", 1)),
			share = math.clamp(ladder.points / ladder.target, 0, 1),
		}
	end
	for _, meet in ipairs((lobby :: LocalMeetRemotes.LobbyState).meets) do
		if meet.state then
			local left = meet.nextStartAt - Workspace:GetServerTimeNow()
			return {
				goal = "You are in! Lift at STATE",
				how = if meet.running or left <= 0 then "LIFTING NOW: COME AND WATCH" else "NEXT STATE MEET IN " .. KitchenConfig.clockText(left),
			}
		end
	end
	return nil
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
	end)
	for _, name in ipairs({ LocalMeetConfig.VenueAttribute, LocalRoomConfig.InRoomAttribute, TutorialConfig.StepAttribute, TutorialConfig.DreamAttribute, "LoadingScreen" }) do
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
