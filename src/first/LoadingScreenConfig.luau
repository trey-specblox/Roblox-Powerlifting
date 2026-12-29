--!strict
--[[
	LoadingScreenConfig
	ReplicatedFirst

	What the loading screen shows. It sits beside the script in ReplicatedFirst because the rest of the game (Shared, UI)
	has not arrived yet when the screen starts, so nothing here may require another module.

	The pictures are the game's six thumbnails (user 2026-12-26), so players see they are in the right game.
	TIPS: only things that are true in the game now; the Index (Shared/Config/IndexConfig) says the same in full. When one
	changes there, change it here. Short: they must fit one line. No keys: a phone shows them too.
]]

local LoadingScreenConfig = {}

LoadingScreenConfig.Pictures = {
	"rbxassetid://88880487106717", -- Sun Wukong on his cloud
	"rbxassetid://79931448359075", -- the mirror
	"rbxassetid://83082289374845", -- the bench
	"rbxassetid://118097363731948", -- your own chalked hands
	"rbxassetid://94366991356446", -- the squat
	"rbxassetid://132965606568963", -- the roar
}

-- The bar that turns the wait into a loop, like a loading circle (user 2026-12-26: "the bar keeps adding reds, n then resets
-- back to no reds ... no noises ... smooth, not choppy"): the empty bar and one plate for each side, cut from one picture
-- (art/scripts/render_loading_loop_01.py, which prints these numbers). The screen slides the plates itself, every frame.
LoadingScreenConfig.Bar = {
	Image = "rbxassetid://104148165610964",
	Size = Vector2.new(1024, 200), -- the bar: the picture's top half
	-- `at`: a plate's corner on the bar when it stands innermost; `hub`: where its face towards us meets the bar.
	Left = { from = Vector2.new(8, 200), size = Vector2.new(61, 200), at = Vector2.new(155, 0), hub = 191.4 },
	Right = { from = Vector2.new(81, 200), size = Vector2.new(61, 200), at = Vector2.new(808, 0), hub = 844.3 },
	Step = 11.96, -- from one plate to the next
	Pairs = 8,
	-- Seconds: from one pair to the next, a pair's own slide, the full bar's rest, then the same coming off, the empty bar's rest.
	On = 0.26,
	Slide = 0.7,
	Full = 0.35,
	Off = 0.07,
	SlideOff = 0.45,
	Empty = 0.15,
	Travel = 190, -- how far out a plate appears and goes
}

LoadingScreenConfig.Tips = {
	"Go to a free rack to train. Your lifter keeps going while you stay there.",
	"At a meet you get three tries at each lift. Your best ones make your total.",
	"Start with a weight you know you can make. Save the big one for last.",
	"Every lift ends with one timing check. Press once when it says NOW!",
	"Squat: keep the marker inside your white bar until the meter is full.",
	"Bench: when it says HOLD, press and keep holding.",
	"Deadlift: keep typing. The bar sinks when you stop.",
	"Meets raise your Squat, Bench and Deadlift Number the most.",
	"A miss never lowers your numbers. Try again.",
	"Squats grow your legs. Bench grows your chest. Deadlifts grow your back.",
	"Your first meet total gives you a rank, and every rank gives a free gear crate.",
	"The Boss at W Chews gives you one free spin every day.",
	"Never been to a meet? Try a Mock Meet first. It's only practice.",
	"Press COACH on your stats page to see what a coach gives you.",
	"Pick a weight class at a rack. Your weight moves there while you train.",
}

LoadingScreenConfig.Words = {
	Title = "POWERLIFTING",
	Subtitle = "ROAD TO ELITE",
	Download = "OPENING THE GYM",
	Lifter = "GETTING YOUR LIFTER READY",
	World = "GETTING EVERYBODY READY",
	Skip = "PLAY NOW",
}

LoadingScreenConfig.PictureSeconds = 6
LoadingScreenConfig.LeastSeconds = 3.5 -- on a quick join the screen still stays this long: one picture, one tip
LoadingScreenConfig.SkipAfter = 50 -- a very slow join: PLAY NOW appears (15 until 2026-12-28: it let people in to half-made bodies)
LoadingScreenConfig.WorldMostSeconds = 45 -- so long everybody else near them is waited for (client World/MuscleWearGate)
LoadingScreenConfig.DreamMostSeconds = 90 -- while a new player's dream is being set up (server World/TutorialDream)
LoadingScreenConfig.MostSeconds = 90 -- never longer, whatever is missing

return LoadingScreenConfig
