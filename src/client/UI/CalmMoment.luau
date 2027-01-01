--!strict
--[[
	CalmMoment
	Client / UI

	Something said ONCE EVER must be seen. CalmMoment.wait() comes back when nothing else has the screen: no menu, cutscene, lift,
	card of something bought, rank moment or coach's page, not during the first day, and not where the meets are (a note with a GO
	button called players away from their first meet, 2027-01-01). One at a time: the next one waits until the last has had its time.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local LocalRoomConfig = require(Config:WaitForChild("LocalRoomConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))
local CoachLesson = require(script.Parent:WaitForChild("CoachLesson"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local PurchaseCard = require(script.Parent:WaitForChild("PurchaseCard"))
local RankMoment = require(script.Parent:WaitForChild("RankMoment"))

local CalmMoment = {}

local LOOK_SECONDS = 0.5
local LOOKS = 3 -- (in a row)
local takenUntil = 0

local function covered(): boolean
	local player = Players.LocalPlayer
	return os.clock() < takenUntil or MenuKeys.menuOpen() or MenuKeys.screenBusy() or MenuKeys.isOnTurn() or MenuKeys.isLifting()
		or PurchaseCard.isOpen() or CoachLesson.isOpen() or RankMoment.showing() or RankMoment.heldBack()
		or player:GetAttribute(TutorialConfig.StepAttribute) ~= nil or player:GetAttribute(TutorialConfig.TipAttribute) ~= nil
		or player:GetAttribute(TutorialConfig.OfferAttribute) ~= nil or player:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil
		or player:GetAttribute(LocalRoomConfig.InRoomAttribute) ~= nil
end

-- Yields until the screen is free, and takes it for `seconds`.
function CalmMoment.wait(seconds: number)
	local clear = 0
	while clear < LOOKS do
		clear = if covered() then 0 else clear + 1
		task.wait(LOOK_SECONDS)
	end
	takenUntil = os.clock() + seconds
end

return CalmMoment
