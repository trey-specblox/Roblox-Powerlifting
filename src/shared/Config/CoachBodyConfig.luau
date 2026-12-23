--!strict
--[[
	CoachBodyConfig
	Shared / Config

	THE COACHES ON MUSCLE BODIES, EACH ON HIS OWN SKELETON (user 2026-12-11: "Change the coach bodies, Why are they all
	the same height? you can go against the player character rules and give them their own unique body"; the Gym
	Owner's build B approved: "B, with the belly"). CHARACTER_ART_DIRECTION.md section 14 has the pictures and the why.

	Each coach is the live muscle body at a weight class and lift levels (MuscleBody.templatesFor), given his OWN lengths
	from his approved concept sheet: the legs scaled about the hips, the torso about the hips, the arms about the
	shoulders, each with its own width; the feet and hands keep their own proportions; then the whole coach scaled
	(MuscleBody.coachTemplates). Heights are studs from the floor. Widths are against the class body as it was before the
	classes grew on 2026-12-11 (MuscleBody takes that growth back out, so the coaches keep the sizes the user saw).

	`wear`: his approved outfit (CoachLookConfig, user 2026-12-01) as MuscleWear draws it on this body (2026-12-22, job 3):
	the plain shirt (tee / tank / long sleeve), shorts or joggers, sneakers and his gear, in his approved colours. Not
	drawn yet: the CENTRAL chest prints, the Gym Owner's watch, Squatavious's white socks, Benchamin's towel and elbow
	sleeves, Sumo's zip, stopwatch and lanyard.
]]

export type Spec = {
	classKg: number,
	levels: Vector3, -- squat, deadlift, bench (0..1): his muscle and, low, his fat
	hip: number, -- the hip joints' height
	neck: number, -- the neck's height
	wrist: number, -- the wrists' height, arms hanging
	torsoWidth: number,
	torsoDepth: number,
	waistWidth: number?, -- the lower torso's own width and depth (the waist and hips), if not the torso's
	legWidth: number,
	armWidth: number,
	handSize: number,
	handTuck: number?, -- the hand moved this far up into the end of the forearm (studs; a shorter-looking arm)
	fat: number?, -- this much fat (0..1) whatever his levels say: a fuller body with all his muscle
	straightSides: number?, -- the torso as wide as this share of its widest from chest to hips: no waist groove
	legEase: number?, -- the singlet's legs this much looser (studs): a short round thigh stays covered under the hem
	beltClear: number?, -- his belt's inner face this far off his body (studs; players: 0.045 over a singlet)
	scale: number, -- the whole coach, after all the above
	wear: { cut: string, main: Color3, panel: Color3, piping: Color3, belt: { [string]: Color3 }?,
		top: { style: string, main: Color3, trim: Color3 }?, shoes: { [string]: Color3 }?,
		knees: { kind: string, colours: { [string]: Color3 } }?, wrists: { [string]: Color3 }? },
}

local BLACK = Color3.fromRGB(24, 24, 27)
local WHITE = Color3.fromRGB(240, 240, 240)
local RED = Color3.fromRGB(205, 30, 36)
local SOLE = Color3.fromRGB(30, 30, 34)

local CoachBodyConfig = {}

-- Turned on: the coaches stand on these bodies wherever they appear (MeetFigures.build). Off: their cartoon bodies.
CoachBodyConfig.Enabled = true

CoachBodyConfig.Bodies = {
	-- "a really muscular short midget": very short, extremely muscular, huge traps and quads
	CoachSquatavious = {
		classKg = 120, levels = Vector3.new(1, 1, 1),
		hip = 1.30, neck = 3.20, wrist = 1.75,
		torsoWidth = 1.08, torsoDepth = 1.05, legWidth = 1.12, armWidth = 1.0, handSize = 1.0, scale = 1,
		-- yellow tank, black shorts with white piping, lever belt, knee sleeves, wrist wraps
		wear = { cut = "shorts", main = BLACK, panel = BLACK, piping = WHITE,
			top = { style = "Tank", main = Color3.fromRGB(250, 206, 36), trim = Color3.fromRGB(250, 206, 36) },
			belt = { Outer = BLACK, Lining = RED, Stitch = WHITE, Lever = Color3.fromRGB(175, 178, 184) },
			knees = { kind = "sleeve", colours = { Body = BLACK } },
			wrists = { Body = BLACK, Stripes = RED, Tail = BLACK },
			shoes = { Upper = BLACK, Sole = SOLE, Trim = Color3.fromRGB(36, 36, 40), Lace = Color3.fromRGB(36, 36, 40) } },
	},
	-- "a muscular guy with less muscular legs": a huge upper body on thin, lean legs
	CoachBenchamin = {
		classKg = 105, levels = Vector3.new(0.25, 0.85, 1),
		hip = 2.60, neck = 5.15, wrist = 3.10,
		torsoWidth = 1.05, torsoDepth = 1.0, legWidth = 0.74, armWidth = 1.05, handSize = 1.05, scale = 1,
		-- red tank, black shorts with a white waistband, wrist wraps, black shoes on white soles
		wear = { cut = "shorts", main = BLACK, panel = BLACK, piping = WHITE,
			top = { style = "Tank", main = Color3.fromRGB(226, 46, 56), trim = Color3.fromRGB(226, 46, 56) },
			wrists = { Body = BLACK, Stripes = RED, Tail = BLACK },
			shoes = { Upper = BLACK, Sole = WHITE, Trim = BLACK, Lace = BLACK } },
	},
	-- the user's own coach: heavy and extremely buff, huge round shoulders and arms, a deep chest, a firm belly low and
	-- forward, a long thick torso on shorter thick legs (build B, 2026-12-11)
	CoachOwner = {
		classKg = 120, levels = Vector3.new(0.22, 0.28, 0.32),
		hip = 2.45, neck = 5.80, wrist = 3.30,
		torsoWidth = 1.32, torsoDepth = 1.24, legWidth = 1.14, armWidth = 1.36, handSize = 1.12, scale = 1.13,
		-- fitted black tee, black shorts, black shoes with red laces
		wear = { cut = "shorts", main = Color3.fromRGB(26, 26, 30), panel = Color3.fromRGB(26, 26, 30),
			piping = Color3.fromRGB(40, 40, 44),
			top = { style = "Tee", main = Color3.fromRGB(26, 26, 30), trim = Color3.fromRGB(40, 40, 44) },
			shoes = { Upper = BLACK, Sole = SOLE, Trim = BLACK, Lace = RED } },
	},
	-- "a skinnier/leaner guy with a really short torso long legs and long arms": the tallest, lanky
	CoachSumo = {
		classKg = 66, levels = Vector3.new(0.6, 0.9, 0.4),
		hip = 4.30, neck = 6.25, wrist = 3.70,
		torsoWidth = 0.92, torsoDepth = 0.90, legWidth = 0.82, armWidth = 0.85, handSize = 0.85, scale = 1.07,
		-- blue track jacket (a long sleeve with white cuffs and collar), black joggers, black shoes
		wear = { cut = "joggers", main = BLACK, panel = BLACK, piping = WHITE,
			top = { style = "LongSleeve", main = Color3.fromRGB(40, 110, 230), trim = WHITE },
			shoes = { Upper = BLACK, Sole = SOLE, Trim = BLACK, Lace = WHITE } },
	},
} :: { [string]: Spec }

-- The character attribute naming the coach a muscle body was made for (MuscleWear reads it to fit his own body).
CoachBodyConfig.Attribute = "CoachMuscleBody"

return CoachBodyConfig
