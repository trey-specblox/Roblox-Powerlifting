--!strict
--[[
	MusicConfig
	Shared / Config

	THE GAME'S MUSIC (user 2026-12-26: "we definitely need more music", "You make it now"): instrumental songs made with
	ElevenLabs and turned into loops by art/scripts/make_game_music.py (art/sounds/music). Which song plays where, how loud, and
	when it steps back; client World/MusicPlayer plays them. Swap a song by changing its id here.
]]

local MusicConfig = {}

-- `volume`: evened out by ear and measurement against the others.
export type Song = { id: string, seconds: number, volume: number? }
MusicConfig.Songs = {
	-- (chill, user 2026-12-26: "I also dont like the gym music change that, to something chill": our own two songs slowed down with
	-- a big soft room round them, art/scripts/make_gym_chill.py. The hard ones before them, trap 123613712648806 and phonk
	-- 139456040186146, play nowhere now.)
	GymChill = { id = "rbxassetid://110612193594314", seconds = 103.85 },
	GymNight = { id = "rbxassetid://95903012302351", seconds = 74.42 },
	PlazaFunk = { id = "rbxassetid://87106693918848", seconds = 83.08 },
	-- (it has a whole crowd to be heard over: about 0.37)
	MeetRock = { id = "rbxassetid://134025420348393", seconds = 60, volume = 1.7 },
	WChewsLofi = { id = "rbxassetid://114766719081975", seconds = 65.49 },
	-- (2026-12-27, for the rotation: whole songs, never looped)
	GymLofi = { id = "rbxassetid://86900656566541", seconds = 79.0 },
	GymDusk = { id = "rbxassetid://111458952482891", seconds = 77.2 },
	PlazaSun = { id = "rbxassetid://115926293430082", seconds = 79.9 },
	MeetStomp = { id = "rbxassetid://103509855695294", seconds = 76.5, volume = 1.7 },
	MeetDrive = { id = "rbxassetid://118494718762823", seconds = 77.9, volume = 1.7 },
	-- (2027-01-01: State's and Nationals' own)
	StateBrass = { id = "rbxassetid://135073588585063", seconds = 161.85, volume = 1.7 },
	StateRush = { id = "rbxassetid://119080446227980", seconds = 179.7, volume = 1.7 },
	NationalsTitan = { id = "rbxassetid://138281495145210", seconds = 173.7, volume = 1.7 },
	NationalsCrown = { id = "rbxassetid://89645145702708", seconds = 129.1, volume = 1.7 },
} :: { [string]: Song }

-- What plays where: a rotation (user 2026-12-26: "add more songs just so its not the same song playing over and over and we can
-- just have a rotation"). Each song once through, blending into the next; a place carries on with its next song when the player
-- comes back to it, and the first one after joining is any of them.
MusicConfig.Places = {
	Gym = { "GymLofi", "GymChill", "GymDusk", "GymNight" },
	Plaza = { "PlazaFunk", "PlazaSun", "GymDusk" },
	WChews = { "WChewsLofi", "GymLofi" },
	Meet = { "MeetRock", "MeetStomp", "MeetDrive" },
	-- (user 2027-01-01: "I don't think state and nations has their own area song")
	State = { "StateBrass", "StateRush" },
	Nationals = { "NationalsTitan", "NationalsCrown" },
} :: { [string]: { string } }

-- The gym's rooms, between these corners; anywhere else on the campus is the plaza.
MusicConfig.GymLow, MusicConfig.GymHigh = Vector3.new(-125, -10, -36), Vector3.new(125, 60, 106)
-- W Chews' hall: within so far of its middle.
MusicConfig.WChewsStuds = 700

-- State's stadium and the Nationals hall: within so far of their middles.
MusicConfig.BigHallStuds = 1500

-- Under the sounds and the voices, never over them; but never silence either: a meet has its music before, during and after
-- every lift (user 2026-12-26: "why would it be just silence while the lifter lifts ... it cant just be a silence anytime").
MusicConfig.Volume = 0.22
-- On the player (their own screen only) while a scene plays music of its own (client Meet/ShowMoves): the Scene share.
MusicConfig.OwnMusicAttribute = "SceneMusic"
-- The same while a dance with a song (EmoteConfig `looped`) is on near them, or on their spin card: one song at a time.
MusicConfig.DanceMusicAttribute = "DanceMusic"
MusicConfig.Shares = {
	Meet = 1,
	Talk = 0.4, -- somebody is speaking to the player
	Turn = 1, -- their turn at a meet, a lift: all of it
	Scene = 0, -- a set's own theme, the treadmill's music game, the suit's film: they bring their own music
}
-- (`cross`: also how long before its end a song starts to blend into the next)
MusicConfig.FadeSeconds = { up = 2.2, down = 0.7, cross = 2.6 }

-- The on/off button beside the coins, and its picture (the user's icon kit).
MusicConfig.Icon = "rbxassetid://110163202273411"
MusicConfig.RemoteName = "MusicSetting"
-- On the Player, by the server, once their save is in: whether they turned it off.
MusicConfig.OffAttribute = "MusicOff"

return MusicConfig
