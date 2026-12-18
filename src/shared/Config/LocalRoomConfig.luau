--!strict
--[[
	LocalRoomConfig
	Shared / Config

	The Local & Regional meet ROOM (GAME_DESIGN §46, user 2026-12-11): where players join a Local or Regional meet.
	Five join ZONES side by side (Meet 1-5), each with 8 seats on two rows of benches and a screen over it (how full,
	the start timer, who is seated with the HOST tag, the meet's rewards).

		- Standing in a zone counts the player in (user 2026-12-17: nobody is sat down any more); the first one in is the HOST.
		- The host can START at any time (alone too: computer lifters fill the meet), KICK a player and INVITE friends;
		  there is no player-limit setting.
		- If the host never starts, the zone starts by itself StartSeconds after its first player sat down.
		- At the start the players in it go into a free meet hall, and the zone RESETS at once for the next players.
		- Each round a zone may turn REGIONAL (MeetLevelConfig.roll, about 1 in 4): its floor turns gold and its screen
		  says so.
]]

local LocalRoomConfig = {}

-- Where the room stands: far from the campus and from every hall (the halls are 1400 apart along -X from
-- (-4000, 1000, 0); State is at (0, 1000, 4000), Nationals at (0, 1000, -4000)).
LocalRoomConfig.Origin = Vector3.new(-4000, 1000, 2400)

LocalRoomConfig.ZoneCount = 5
LocalRoomConfig.SeatsPerZone = 8

-- A zone starts by itself this long after its first player sat down (user 2026-12-11: 60 s).
LocalRoomConfig.StartSeconds = 60
LocalRoomConfig.StudioStartSeconds = 25

-- After leaving a zone (LEAVE or walking out) a player is not counted in again for this long, so standing on
-- the floor does not sit them straight back down; a KICKED player is kept out of THAT zone for longer.
LocalRoomConfig.RejoinSeconds = 4
LocalRoomConfig.KickedSeconds = 60

-- How often the server looks for players walking onto a zone floor (seconds).
LocalRoomConfig.CheckSeconds = 0.25

-- Seconds between two button presses (START, KICK, LEAVE) of one player.
LocalRoomConfig.PressSeconds = 0.6

-- The player attribute set while a player is in the room (the client shows the zone panel and the room's HUD).
LocalRoomConfig.InRoomAttribute = "LocalRoom"
-- The player attribute holding the zone a player is seated in (absent when not seated).
LocalRoomConfig.ZoneAttribute = "LocalRoomZone"

-- The colours of a zone's floor and its screen's accent: Local blue, Regional gold, State red.
LocalRoomConfig.LocalColour = Color3.fromRGB(70, 120, 230)
LocalRoomConfig.RegionalColour = Color3.fromRGB(250, 196, 40)
LocalRoomConfig.StateColour = Color3.fromRGB(214, 44, 56)

--[[
	THE STATE JOIN ZONE (GAME_DESIGN §46, user 2026-12-17: "It should be in the State stadium", a whole different
	building from the Local room): ONE zone of 40 seats on the State arena's floor in front of the main stand, there
	between meets (StateArenaVenue). Sitting down signs a qualified player up for the next State meet (LocalMeetService's
	State list: ladder points, sign-ups close before the start, no computer lifters); getting up takes the name off. No
	host, START or KICK: the meet starts on the State timer.
]]
-- Seated players are stood up this long before the State meet starts, so the start can place them as lifters (a seat
-- holds its sitter in place). They stay signed up.
LocalRoomConfig.StateReleaseSeconds = 3

return LocalRoomConfig
