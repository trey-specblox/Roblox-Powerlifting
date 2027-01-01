--!strict
--[[
	FirstMeetLesson
	Client / Meet

	A NEW PLAYER'S FIRST MEET EXPLAINED (user 2026-12-26: "make sure the lifters first meet is alone so you can explain these
	records, and bonuses and stuff", "not expaining any of these panels"). The server runs that meet with nobody else in it and no
	clock (LocalMeetService, Meet.first; its state says `firstMeet`). Here the Gym Owner goes through what is on the screen with
	UI/CoachLesson, page by page:

		the first choice     the nine attempts, the weight, the three suggestions, what a make or a miss does, LOCK IT IN
		the second           the three lights
		the end              what a meet pays, and gym records

	Once each. A lift that starts ends a page still open; it is told again at the next choice. Whoever leaves before the end's
	pages hears them outside (UI/Tutorial asks for tellEnd; user 2026-12-28: "i just exited a meet and it skipped pass important
	steps").
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))

local UIFolder = script.Parent.Parent:WaitForChild("UI")
local CoachLesson = require(UIFolder:WaitForChild("CoachLesson"))
local RankMoment = require(UIFolder:WaitForChild("RankMoment"))
local MeetResultsCard = require(script.Parent:WaitForChild("MeetResultsCard"))

local FirstMeetLesson = {}

local SCREEN = "LocalMeet"
-- The panel springs in first; the end's cards get this long to come out from behind the awards.
local PANEL_SECONDS, END_WAIT = 0.8, 90

local told: { [string]: boolean } = {}
local turn = 0
local waiting: string? = nil

local function shown(name: string): boolean
	local gui = Players.LocalPlayer.PlayerGui:FindFirstChild(SCREEN)
	local part: Instance? = gui and gui:FindFirstChild(name, true)
	if gui == nil or not gui:IsA("ScreenGui") or not gui.Enabled or part == nil then
		return false
	end
	while part and part ~= gui do
		if part:IsA("GuiObject") and not part.Visible then
			return false
		end
		part = part.Parent
	end
	return true
end

local function inHall(): boolean
	return Players.LocalPlayer:GetAttribute(LocalMeetConfig.HallAttribute) ~= nil
end

local function play(lesson: string)
	told[lesson] = true
	CoachLesson.play(TutorialConfig.Lessons[lesson], nil, nil, nil, function()
		told[lesson] = nil
	end)
end

-- What a meet pays, stats and records: now, unless it has been told.
function FirstMeetLesson.tellEnd()
	if not told.MeetDone then
		play("MeetDone")
	end
end

-- Tells `lesson` once `panel` has been on the screen for a moment.
local function tell(lesson: string, panel: string, most: number)
	-- (the server sends a phase again whenever something in it changes)
	if told[lesson] or waiting == lesson then
		return
	end
	waiting = lesson
	turn += 1
	local mine = turn
	task.spawn(function()
		local calm, waited = 0, 0
		while calm < PANEL_SECONDS and waited < most do
			local dt = task.wait(0.1)
			waited += dt
			calm = if shown(panel) and not RankMoment.showing() then calm + dt else 0
			if mine ~= turn or not inHall() then
				break
			end
		end
		if mine ~= turn then
			return
		end
		waiting = nil
		if calm >= PANEL_SECONDS and not told[lesson] then
			play(lesson)
		end
	end)
end

function FirstMeetLesson.onState(state: any)
	if typeof(state) ~= "table" or state.firstMeet ~= true then
		return
	end
	if state.phase == "WeighIn" then
		table.clear(told)
	elseif state.phase == "Choose" then
		if not told.MeetChoose then
			tell("MeetChoose", "ChoosePanel", 20)
		elseif state.attemptNumber > 1 then
			tell("MeetLights", "ChoosePanel", 20)
		end
	elseif state.phase == "Done" then
		-- (what a meet pays, once its own card has been read: one thing at a time)
		if not told.MeetDone and waiting ~= "MeetDone" then
			waiting = "MeetDone"
			turn += 1
			local mine, till = turn, os.clock() + END_WAIT
			task.spawn(function()
				while mine == turn and inHall() and os.clock() < till and not MeetResultsCard.wasRead() do
					task.wait(0.2)
				end
				if mine == turn then
					waiting = nil
					if MeetResultsCard.wasRead() and inHall() then
						FirstMeetLesson.tellEnd()
					end
				end
			end)
		end
	else
		turn += 1
		waiting = nil
		CoachLesson.close()
	end
end

return FirstMeetLesson
