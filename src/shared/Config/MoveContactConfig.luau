--!strict
--[[
	MoveContactConfig
	Shared / Config

	THE MOVES THAT PUT THE HANDS ON THE LIFTER'S OWN HEAD, and when (seconds into the animation). MoveContact (server)
	uses it to set the hands on the head as it really is, hair and hats included.

	By move (its MuscleMoveAnimations name), each stretch it holds the head for. The hands start to leave the animation at
	`from`, are on the head from `full` to `hold`, and are the animation's again at `out`; `side` = that hand only. The
	times are the move's own keys (art/scripts/celebration_animations.py; the same stretches as muscle_hand_direction.py
	CORRECTED). Looks only.
]]

local MoveContactConfig = {}

export type Contact = { from: number, full: number, hold: number, out: number, side: string? }

MoveContactConfig.Moves = {
	Celebrate_MissHandsOnHead = { { from = 0.1, full = 0.45, hold = 2.35, out = 2.65 } },
	Celebrate_ReliefRoar = { { from = 1.9, full = 2.25, hold = 3.2, out = 3.5 } },
	Celebrate_LightsArmsWideHeadHands = { { from = 2.35, full = 2.75, hold = 3.3, out = 3.6 } },
	Celebrate_HeadClampRoar = { { from = 2.35, full = 2.7, hold = 4.0, out = 4.35 } },
	Celebrate_RecordJumpRoar = { { from = 3.25, full = 3.6, hold = 4.45, out = 4.75 } },
	-- (one hand first, then both; near the end the right hand once more while the left arm is thrown out)
	Celebrate_DisbeliefPrayer = {
		{ from = 0.7, full = 1.0, hold = 1.5, out = 1.8, side = "Right" },
		{ from = 1.1, full = 1.45, hold = 1.5, out = 1.8, side = "Left" },
		{ from = 5.6, full = 5.95, hold = 6.05, out = 6.35, side = "Right" },
	},
} :: { [string]: { Contact } }

return MoveContactConfig
