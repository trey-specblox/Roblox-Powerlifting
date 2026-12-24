--!strict
--[[
	CoachRoomsConfig
	Shared / Config

	Which upstairs rooms the coaches turn up in and what they do there (user 2026-12-23: "all coaches shoudnt be just
	standing in one room, they are going to be like in a random room doing something some type of animation").

	  - UpstairsRooms (furniture) puts one point per room, tagged QuestConfig.CoachSpotTag with a "Room" attribute;
	  - QuestService gives every new server a random room for each of the three lift coaches (the gym owner keeps his
	    office, the COACHES room) and writes who is where on the board outside the COACHES room;
	  - CoachActivities (client) moves them: the room's `activity`.

	More rooms or more characters: add a room here with an activity, and its point in UpstairsRooms.
]]

local CoachRoomsConfig = {}

-- clipboard: carries it. fists: the hands are closed (posing); otherwise they are open.
export type Room = { label: string, activity: string, clipboard: boolean?, fists: boolean? }

CoachRoomsConfig.Rooms = {
	Classroom = { label = "Classroom", activity = "Teach", clipboard = true },
	MediaRoom = { label = "Media Room", activity = "Film", fists = true },
	Lounge = { label = "Lounge", activity = "Relax" },
	TrophyRoom = { label = "Trophy Room", activity = "Admire" },
	WarmUp = { label = "Warm-up Room", activity = "Squats" },
	Coach = { label = "Coaches' office", activity = "Plan", clipboard = true },
} :: { [string]: Room }

-- On a figure: what it is doing (the client moves every figure with this tag).
CoachRoomsConfig.ActivityTag = "CoachActivity"
CoachRoomsConfig.ActivityAttribute = "Activity"

-- The board outside the COACHES room that says where everybody is.
CoachRoomsConfig.BoardTag = "CoachWhereabouts"

-- A seated figure's bent joints carry how they are when it stands (a CFrame, on the attachment: MeetFigures), so the
-- talk portrait, a copy of the coach, stands up.
CoachRoomsConfig.StandingAttribute = "StandingCFrame"
-- The spot in the world a figure's hands work on: a counter, a towel, a calf (GymPeople).
CoachRoomsConfig.WorkAttribute = "Work"

return CoachRoomsConfig
