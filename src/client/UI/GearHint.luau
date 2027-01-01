--!strict
--[[
	GearHint
	Client / UI

	The first time a player has CoinConfig.GearHint.Coins (user 2027-01-01: "add like a coach voice line pop up thing telling the
	lifters 'hey I see you have a lot of coins why don't you go to the sbd shop and purchase more gear'"): the Gym Owner says so,
	once ever, on his own page (CoachLesson). GO SHOP takes them there, the X leaves it. The server says when (ShopService).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CoinConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoinConfig"))
local TutorialConfig = require(Shared:WaitForChild("Config"):WaitForChild("TutorialConfig"))
local TeleportRemotes = require(Shared:WaitForChild("World"):WaitForChild("TeleportRemotes"))
local CalmMoment = require(script.Parent:WaitForChild("CalmMoment"))
local CoachLesson = require(script.Parent:WaitForChild("CoachLesson"))
local GymRecordAnnouncer = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("GymRecordAnnouncer"))
local ArrivalView = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("ArrivalView"))

local GearHint = {}

local function toShop()
	local ok, went, message = pcall(ArrivalView.ask, TeleportRemotes.waitForClient(ReplicatedStorage), "Shop")
	if ok and not went and typeof(message) == "string" then
		GymRecordAnnouncer.note(message)
	end
end

function GearHint.start()
	local player = Players.LocalPlayer
	local hint = CoinConfig.GearHint
	local told = false
	local function tell()
		if told or player:GetAttribute(hint.Attribute) ~= true then
			return
		end
		told = true
		CoachLesson.prepare() -- (his face loads while it waits)
		CalmMoment.wait(hint.Seconds)
		CoachLesson.play(TutorialConfig.Lessons.GearHint, toShop)
	end
	player:GetAttributeChangedSignal(hint.Attribute):Connect(tell)
	tell()
end

return GearHint
