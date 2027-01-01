--!strict
--[[
	MeetPickerConfig
	Shared / Config

	The MEET picker (GAME_DESIGN §46, user 2026-12-11): the full-screen "choose a meet" screen the big MEET button opens,
	laid out like the user's reference (References/Meet Joining UI/Picker_layout_reference.webp): a section per meet level,
	each with a title and a one-line subtitle, a progress card on the left and a big art card on the right; the meets that
	come after release (Worlds, Sheffield) as two locked half cards at the bottom.

	The card art is the user's own pictures (References/Meet Joining UI; the user has the lifters' permission), uploaded
	2026-12-11 as images owned by the game's group: files and ids in art/ui/meetpicker/meet_picker_cards.json.
]]

local MeetPickerConfig = {}

MeetPickerConfig.Art = {
	LocalRegional = "rbxassetid://104240645650340",
	State = "rbxassetid://112723338598071",
	Nationals = "rbxassetid://99608057221333",
	Worlds = "rbxassetid://97176538321534",
	Sheffield = "rbxassetid://83973467591314",
}

-- The words on the screen (few words, big type: References/UI Study.md).
MeetPickerConfig.Title = "MEETS"
-- (short: the longer line ran under Roblox's own buttons on phones and small windows, play test 2026-12-29)
MeetPickerConfig.Subtitle = "Raises your Competition Number the most!"

export type Section = {
	id: string,
	title: string,
	subtitle: string,
}

MeetPickerConfig.Sections = {
	{ id = "LocalRegional", title = "Local & Regional", subtitle = "Start here! Finish meets to earn State points. A yellow zone is a Regional: x2." },
	{ id = "State", title = "State Championship", subtitle = "Players only, 2 to 40 lifters. Finish in the top 3 to earn your way to Nationals." },
	{ id = "Nationals", title = "Nationals", subtitle = "Win your weight class: National Champion! Queue up and keep training." },
	{ id = "Later", title = "Coming after release", subtitle = "The world stage." },
} :: { Section }

-- Seconds between two presses of a card (the server checks everything again).
MeetPickerConfig.PressCooldownSeconds = 1

return MeetPickerConfig
