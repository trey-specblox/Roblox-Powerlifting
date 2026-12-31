--!strict
--[[
	SetThemeConfig
	Shared / Config

	The gear sets' THEMES (user 2026-12-25: "If a set has a theme song, lets just keep the theme song playing because it going off
	and on is weird and annoying"): one piece of music from the first second of the set's walk-out to the end of its way off,
	over the lift, the celebration and a miss (client Meet/SetTheme). The scenes' own sound tracks hold no music.
	Keyed by the set's person (`from` in EntranceConfig, CelebrationConfig.SetList, StationAnimationConfig.SetFails).

	Made by art/scripts/make_set_themes.py, which prints `loopFrom` and `loopTo`: it plays from 0, and from `loopTo` goes back to
	`loopFrom`. A set that is not here keeps the music in its scenes' tracks.
]]

export type Theme = { id: string, loopFrom: number, loopTo: number }

local SetThemeConfig = {}

SetThemeConfig.Themes = {
	Wukong = { id = "rbxassetid://116900451295586", loopFrom = 6.648, loopTo = 24.830 },
	Senpu = { id = "rbxassetid://108707215716225", loopFrom = 7.774, loopTo = 19.780 },
	Ryo = { id = "rbxassetid://107582639677306", loopFrom = 3.240, loopTo = 16.820 },
	Brunhild = { id = "rbxassetid://111107943903698", loopFrom = 4.580, loopTo = 22.770 },
} :: { [string]: Theme }

-- How loud: yours, another lifter's, and the share of it that is left while the bar is being lifted (the commands and the
-- minigame are heard over it; it never stops).
SetThemeConfig.Volume = 0.5
SetThemeConfig.OthersShare = 0.55
SetThemeConfig.LiftShare = 0.9
-- At a gym rack: fainter, and gone a few racks away, so nobody else's workout is drowned in it.
SetThemeConfig.InGymShare = 0.55
SetThemeConfig.InGymOthersShare = 0.3
SetThemeConfig.InGymNear, SetThemeConfig.InGymFar = 14, 55
SetThemeConfig.ChangeSeconds = 1.2
SetThemeConfig.FadeOutSeconds = 1.4
-- After something was bought (server PurchaseShow) it plays on over the card that says what they got, and goes slowly
-- (user 2026-12-30: "have the sound fade go slower because the sound just stops way too soon").
SetThemeConfig.BoughtHoldSeconds = 2
SetThemeConfig.BoughtFadeSeconds = 7

-- Where in the theme it is, `since` seconds after it began.
function SetThemeConfig.at(theme: Theme, since: number): number
	if since < theme.loopTo then
		return math.max(0, since)
	end
	return theme.loopFrom + (since - theme.loopTo) % (theme.loopTo - theme.loopFrom)
end

return SetThemeConfig
