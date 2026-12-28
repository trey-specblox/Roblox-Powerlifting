--!strict
--[[
	CoachRoomsConfig
	Shared / Config

	Which upstairs rooms the coaches turn up in and what they do there (user 2026-12-23: "all coaches shoudnt be just
	standing in one room, they are going to be like in a random room doing something some type of animation").

	  - UpstairsRooms (furniture) puts one point per room, tagged QuestConfig.CoachSpotTag with a "Room" attribute;
	  - QuestService gives every new server a random room for each of the three lift coaches (the gym owner keeps his
	    office on the ground floor) and writes who is where on the board outside the COACHES room;
	  - CoachActivities (client) moves them: the room's `activity`.

	More rooms or more characters: add a room here with an activity, and its point in UpstairsRooms.
]]

local CoachRoomsConfig = {}

-- clipboard: carries it. fists: the hands are closed (posing); otherwise they are open. holds: what is in a hand
-- (GymPeopleConfig.Hold, put there by GymPeople.hold). The activities: client CoachRoomMoves, CoachActivities.
export type Room = { label: string, activity: string, clipboard: boolean?, fists: boolean?, holds: { any }? }

local QUARTER = math.rad(90)

CoachRoomsConfig.Rooms = {
	Classroom = { label = "Classroom", activity = "Teach", clipboard = true,
		holds = { { hand = "Right", item = "ChalkStick", scale = 1, at = CFrame.new(-0.12, -0.44, -0.08) } } },
	MediaRoom = { label = "Media Room", activity = "Film", fists = true },
	Lounge = { label = "Lounge", activity = "Relax",
		holds = { { hand = "Left", item = "Popcorn", scale = 1.05, at = CFrame.new(0.52, -0.12, -0.05) * CFrame.Angles(-QUARTER, 0, 0) } } },
	TrophyRoom = { label = "Trophy Room", activity = "Polish",
		holds = { { hand = "Right", item = "PolishCloth", scale = 0.9, at = CFrame.new(-0.2, -0.16, 0) * CFrame.Angles(0, 0, QUARTER) } } },
	WarmUp = { label = "Warm-up Room", activity = "Squats" },
	Coach = { label = "Coaches' room", activity = "Plan", clipboard = true,
		holds = { { hand = "Right", item = "Marker", scale = 1, at = CFrame.new(-0.12, -0.44, -0.08) * CFrame.Angles(QUARTER * 2, 0, 0) } } },
	-- (the gym owner's own, off the main hall: never one of the random rooms)
	Office = { label = "Office", activity = "FeetUp",
		holds = { { hand = "Right", item = "Mug", colourway = 1, size = Vector3.new(0.95, 0.8, 0.7), at = CFrame.new(-0.2, -0.08, -0.02) * CFrame.Angles(-QUARTER, 0, 0), shape = "Grip" } } },
} :: { [string]: Room }

-- On a figure: what it is doing (the client moves every figure with this tag).
CoachRoomsConfig.ActivityTag = "CoachActivity"
CoachRoomsConfig.ActivityAttribute = "Activity"

-- The Lounge's TV: each player's screen plays the replays on it (client MeetReplayTV).
CoachRoomsConfig.ReplayTag = "MeetReplayTV"

-- The board outside the COACHES room that says where everybody is.
CoachRoomsConfig.BoardTag = "CoachWhereabouts"

-- A seated figure's bent joints carry how they are when it stands (a CFrame, on the attachment: MeetFigures), so the
-- talk portrait, a copy of the coach, stands up.
CoachRoomsConfig.StandingAttribute = "StandingCFrame"
-- The spot in the world a figure's hands work on: a counter, a towel, a calf (GymPeople).
CoachRoomsConfig.WorkAttribute = "Work"
-- On a spot: how high the shoulders must be for the work there (a short coach stands on a crate: QuestService).
CoachRoomsConfig.ShoulderAttribute = "ShoulderAt"

-- What the work sounds like (art/sounds/rooms, ElevenLabs).
CoachRoomsConfig.Sounds = {
	Chalk = "rbxassetid://109707507334129",
	Marker = "rbxassetid://91307488803835",
	Shutter = "rbxassetid://110972449085248",
	Popcorn = "rbxassetid://127344866981459",
	Polish = "rbxassetid://133638298300168",
}

return CoachRoomsConfig
