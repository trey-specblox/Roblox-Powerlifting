--!strict
--[[
	KitchenConfig
	Shared / Config

	Steaks and the Kitchen (GAME_DESIGN §40.7, user 2026-11-19):

		- put up to MaxSteaksPerCook steaks in the cooker; they cook into one meal (more steaks = a bigger meal, a
		  bigger boost, capped at MaxBoostPercent)
		- THE COOK TIMER (user 2026-11-23, GAME_DESIGN §41.5): the player picks how long it cooks (CookHours, 30 min to
		  24 h); that is how long the boost lasts once eaten. A 24-hour cook costs PricePerSteak a steak; a shorter one
		  costs less, on the square-root curve (cost), so longer cooks are the better deal per hour
		- it cooks while you're away, even offline; one cook at a time; coins only, never Robux
		- eating the meal boosts TRAINING gains (strength and technique) by boostPercent(steaks) for its hours

	Shared so the cooker's menu shows exactly the numbers the server uses.
]]

local WChewsLayout = require(script.Parent:WaitForChild("WChewsLayout"))

local KitchenConfig = {}

-- Coins per steak for a 24-hour cook (user's pick: 25; every coin number times 10 on 2026-12-24, CoinConfig).
KitchenConfig.PricePerSteak = 250
-- (Before the cook timer, each steak added this many seconds of cooking. Kept for reference; unused.)
KitchenConfig.SecondsPerSteak = 10
-- The longest cook, and so the longest boost (user 2026-11-23: "24 hours"). The boost bars drain over this.
KitchenConfig.BoostHours = 24
-- The cook lengths the chef offers, in hours (user 2026-11-23: a timer up to 24 hours). The boost lasts as long.
-- A cook skip is never sold for a pan that is done in less than this (seconds): it would be money for nothing.
KitchenConfig.SkipLeastSeconds = 60
KitchenConfig.CookHours = { 0.5, 1, 2, 4, 6, 12, 24 } :: { number }
-- THE CAP (user 2026-11-23, §41.5: "a heavy grinder is a issue"): no boost goes past this, which 250 of a kind reach.
KitchenConfig.MaxBoostPercent = 150
-- Past the cap a cook adds nothing, so the cooker takes no more than this.
KitchenConfig.MaxSteaksPerCook = 250

--[[
	MEET MEALS (GAME_DESIGN §40.7, user 2026-11-23, picked from Claude's options): the MEET gain boost. A chicken, rice
	and broccoli plate; eating it raises the strength every meet you finish gives, for BoostHours (24, as steaks).
	Double a steak's price and cooking time per meal ("Meets are the biggest strength source"), the same % table.
	ONE cook at a time: the cooker holds steaks OR meals (the user's pick), so a cook has a kind. Since 2026-11-23 the
	cook timer and the +150% cap apply to meals too (§41.5).
]]
KitchenConfig.PricePerMeal = 500
-- (Before the cook timer, each meal added this many seconds. Unused.)
KitchenConfig.SecondsPerMeal = 20

-- Whether `hours` is one of the cook lengths the chef offers.
function KitchenConfig.isCookHours(hours: any): boolean
	if typeof(hours) ~= "number" then
		return false
	end
	for _, offered in ipairs(KitchenConfig.CookHours) do
		if hours == offered then
			return true
		end
	end
	return false
end

-- "30M", "2H", "24H": a cook length on a button.
function KitchenConfig.hoursText(hours: number): string
	return if hours < 1 then string.format("%dM", math.floor(hours * 60 + 0.5)) else string.format("%dH", hours)
end

-- Whether `kind` is something the cooker cooks.
function KitchenConfig.isKind(kind: any): boolean
	return kind == "Steak" or kind == "Meal"
end

--[[
	THE PAN HALL (GAME_DESIGN §40.7, user 2026-11-19): every player in the server gets a pan zone (one per player, up to
	PanZones), a giant pan with a giant clock behind it; their cook shows as ONE big steak in it, sized by the number of
	steaks ("hugee like a person size, maby multiple person size"). The hall is off the map like the meet venues (an
	entrance building in the front square comes with the building); HallOrigin places it, so the map design can move it.
	Zones face -Z (toward the hall's entrance) in rows of ZoneColumns.
]]
KitchenConfig.HallOrigin = CFrame.new(4000, 1000, 0)
-- Where the chef stands (in the hall's space): at the front, between the entrance and the first row of pans, facing the
-- entrance (-Z). The meat grinder stands in front of him to his left, its spout toward the hall's middle line (+X), so
-- the meat mound grows out in the open in front of him (2026-11-21, chef scene: beside him with the spout toward the
-- entrance, the meat he held up hit its hopper when he turned to the pans, which are all behind him, +Z). From his spot
-- the grinder is then always behind him when he faces any pan, and the biggest mound (22 studs) still stops short of him.
--
-- W CHEWS, FLOOR PLAN 02 (user 2026-11-21: "enter in the middle ... straight across you'll see the kitchen and the
-- process"; art/previews/WChews_FloorPlan_02.png). The plan's numbers live in WChewsLayout (generated from
-- art/scripts/wchews_layout.py) in PLAN space: x across (+x = the walking-in player's right), y front to back, z up.
-- planSpot turns a plan point into the hall's space: (-x, z, y) (measured: that is where a Blender point lands).
-- `turn`: degrees anticlockwise seen from above; 0 = facing the entrance (-Z).
function KitchenConfig.planSpot(x: number, y: number, z: number?, turn: number?): CFrame
	return CFrame.new(-x, z or 0, y) * CFrame.Angles(0, math.rad(turn or 0), 0)
end
-- The chef stands behind his service counter on the centre line, facing the entrance (-Z). The grinder stands straight
-- behind him in the kitchen, its outlet toward the entrance, pouring into the meat display bay.
KitchenConfig.ChefSpot = KitchenConfig.planSpot(WChewsLayout.Chef.X, WChewsLayout.Chef.Y)
KitchenConfig.GrinderSpot = KitchenConfig.planSpot(WChewsLayout.Grinder.X, WChewsLayout.Grinder.Y)
-- The grinder model (about 9.7 studs tall at scale 1) is scaled up so it reads from the doors and a cow fits its tub.
KitchenConfig.GrinderScale = WChewsLayout.GrinderScale
-- The chef scene (KitchenScene): a bag for cooks under CowFrom steaks, a cow from there, and more cows from
-- ExtraCowsFrom (one more each time the count doubles, up to MaxCows).
KitchenConfig.CowFrom = 100
KitchenConfig.ExtraCowsFrom = 1000
KitchenConfig.MaxCows = 4
-- The chef's moves in the chef scene (art/scripts/chef_animations.py). They play on the cooking player's own copy of
-- the chef (KitchenScene).
KitchenConfig.ChefAnimations = {
	ButtonPress = "rbxassetid://111057903603358", -- 1.6 s: looks down, lifts his open right hand, slaps the palm on the button
	Walk = "rbxassetid://507777826", -- Roblox's own R15 walk (as the computer lifters'), made for 9 studs a second
}
-- The scoop / carry / throw scene's moves (2026-11-21, replaced the same day by the W Chews scene): kept, not loaded.
KitchenConfig.ChefAnimationsUnused = {
	ScoopLift = "rbxassetid://117821048478188",
	Hold = "rbxassetid://78128363970640",
	Throw = "rbxassetid://128406849556919",
}
KitchenConfig.ChefWalkSpeed = 7 -- studs per second
-- The meet meal scene's first moves (art/scripts/chef_animations.py, uploaded 2026-11-23): he carried the live hen and
-- two bags up steps to the bay. REPLACED the same day by the dispenser on the bay (user: "Instead of the chef dropping
-- the chicken in and pouring the stuff, lets add a dispenser"): kept, not loaded.
KitchenConfig.ChefMealAnimationsUnused = {
	HoldSides = "rbxassetid://133699732098453", -- loop, arms and head: the hen held by its sides at the chest
	HoldBag = "rbxassetid://123643498924785", -- loop, arms and head: a bag held by its sides
	DropIn = "rbxassetid://129648130016237", -- 1.9 s: over the glass, the hands open
	Pour = "rbxassetid://136127363507436", -- 3.0 s: over the glass, tipped and shaken empty, let go
}
KitchenConfig.ChefMealTimes = { DropLength = 1.9, DropRelease = 0.95, PourLength = 3.0, PourStart = 0.85, PourEnd = 2.2,
	BagRelease = 2.45 }
-- Chef_ButtonPress: its length, when the palm lands (seconds in), and where his right hand is then, from his root:
-- HandAhead in front of him, HandRight to his right, 0.28 below the root, 2.72 above the floor (measured in Studio on
-- the Fat build, 2026-11-21). The scene stands him so the button is under it; the button panel's scale (0.6, in
-- art/scripts/wchews_layout.py) puts the button's top 2.5 above the floor, under his palm.
KitchenConfig.ChefPress = { Seconds = 1.6, Press = 0.62, HandAhead = 2.23, HandRight = 0.57 }
-- The meat in the tube: how many lumps, how big, how far apart in time, and how long the run from the bay to the pan
-- takes (the path's length / 150 studs a second, kept between these).
-- (12 lumps 0.2 s apart since 2026-11-22, so the pile on the pan is seen stacking up; it was 7, 0.14 s apart)
KitchenConfig.TubeLumps = 12
KitchenConfig.TubeLumpSize = 2.6
KitchenConfig.TubeLumpGap = 0.2
KitchenConfig.TubeMinSeconds = 2.4
KitchenConfig.TubeMaxSeconds = 3.6

-- The Kitchen's sounds (ElevenLabs, art/sounds/elevenlabs_shouts.json; user's go-ahead 2026-11-20).
KitchenConfig.Sounds = {
	Sizzle = "rbxassetid://140335319453723", -- a seamless loop on cooking pans
	Grinder = "rbxassetid://99489705613915",
	CowMoo = "rbxassetid://116016869694788",
	BagThud = "rbxassetid://74704226139703",
	MeatLand = "rbxassetid://114323852821853",
	Eat = "rbxassetid://119322748175840",
	ChefLine = "rbxassetid://110659636124322", -- "Alright, I'll handle this for you!"
	ChefWelcome = "rbxassetid://117853087157699", -- "Hey, welcome into W Chews!" (said "Double-u Chews"; the restaurant)
	-- The W Chews scene's machine sounds (user 2026-11-21: "Make the sound new sound affects").
	Button = "rbxassetid://88662812930499", -- 0.31 s: the chef's palm on the start button, one clunk
	Buzzer = "rbxassetid://91215560990283", -- 1.18 s: the machine's start buzzer, right after the clunk (played quietly)
	Chute = "rbxassetid://100812110878986", -- 1.11 s: the bag or cow rumbling down the ceiling chute (the thud follows)
	Tube = "rbxassetid://138689375274677", -- 3.17 s: the meat drawn up the funnel and rushing along the tube
	Plop = "rbxassetid://84379172787367", -- 0.33 s: ONE lump landing on the pan (played for every lump after the first)
	-- The press and the falling meat (user 2026-11-22: "Yes, make them").
	PressSlam = "rbxassetid://87798820489434", -- 0.47 s: the giant press hitting the pile, loudest at its very start
	PressLift = "rbxassetid://98224797412593", -- 0.99 s: the press peeling off the raw steak
	MeatFall = "rbxassetid://100771838890313", -- 0.52 s: ONE chunk of raw meat slapping into the grinder's tub
	-- The back room (KitchenBackDoor, LuckMenu; ElevenLabs, art/sounds/elevenlabs_shouts.json).
	DoorOpen = "rbxassetid://121455606325815", -- 0.74 s: the EMPLOYEES ONLY door swinging open
	DoorClose = "rbxassetid://127854702933697", -- 0.57 s: it shutting
	WheelTick = "rbxassetid://91380274954058", -- 0.075 s: ONE peg passing the wheel's pointer
	WheelWin = "rbxassetid://120346069633995", -- 0.99 s: a good result on the wheel, and a game won
	WheelLow = "rbxassetid://79573852180728", -- 1.08 s: the 0.8x, and a game lost
	ClocheLift = "rbxassetid://139106599155906", -- 0.41 s: a dish cover lifted off the table
	ClocheSlide = "rbxassetid://101796474199152", -- 0.56 s: a dish cover sliding across the felt
	BossMoo = "rbxassetid://127288719238376", -- 1.42 s: the boss's greeting
}

-- What drops into the grinder for a cook of `steaks`: "Meat" (raw chunks; user 2026-11-22: a bag was too much for a
-- little meat) or "Cow", and how many.
function KitchenConfig.sceneDrops(steaks: number): (string, number)
	if steaks < KitchenConfig.CowFrom then
		return "Meat", math.clamp(4 + steaks // 6, 4, 12)
	end
	local cows, need = 1, KitchenConfig.ExtraCowsFrom
	while steaks >= need and cows < KitchenConfig.MaxCows do
		cows += 1
		need *= 2
	end
	return "Cow", cows
end

-- The chef scene's beats, in seconds (about 30 s since 2026-11-22: fewer shots held longer, the pile, the press, the
-- cooking and the cow's own shot; the press's and the cooking's beats are in KitchenScene).
KitchenConfig.DropSeconds = 1.3 -- a chunk of meat or a cow falling into the hopper
KitchenConfig.DropGap = 0.45 -- between cows
KitchenConfig.ChunkGap = 0.14 -- between chunks of meat
KitchenConfig.GrindSeconds = 3.2 -- the grinder churning, the meat mound growing (the chef walks over meanwhile)
KitchenConfig.HoldSeconds = 2.4 -- the meat held up high while he says his line
KitchenConfig.CarrySpeed = 5.5 -- studs a second, carrying the meat back to his spot (a little slower than his walk)
KitchenConfig.FlightSeconds = 1.8 -- the meat flying to the pan
KitchenConfig.LandingSeconds = 2.5 -- the landing, steam and the steak in the pan
-- The entrance house. Campus master plan v4 (2026-12-03, user: "Approve plan v4"; CampusConfig.Ring): on the ring round
-- the Community Center's park, west, its front (steps at x -235) facing the park's middle (+X); the model's middle is
-- 22 behind its front. (Plan v2: (-132.5, 0, -73) facing -Z; plan v1: (-160, 0, -136) facing +X; before that
-- (17, 0, -105) facing the gym.)
-- (Since 2026-12-07 this is only where the building is put together, at its approved size, before it is scaled up and
-- brought forward to EntranceFront below, front at x -200.)
KitchenConfig.EntranceOrigin = CFrame.lookAt(Vector3.new(-257, 0, -215), Vector3.new(-256, 0, -215))
--[[
	THE BIGGER BUILDING (2026-12-07, user: "Have every building fit in their designated triangle area ... i just want the
	buildings to be big like the plaza or gym"; CampusConfig.Districts' WChews row). The whole outside (the building's
	model, its hidden collision blocks, the door's Enter point, the spot Leave puts you on and the floating name) is the
	approved model scaled evenly by EntranceScale about its front-middle on the ground, then moved so that point is
	EntranceFrontRadius from the ring's middle along EntranceAngle, still facing the middle. Same models: no new
	triangles. About 136 wide, 73 deep, 46 high (was 80 x 43 x 27). The hall inside (HallOrigin) is not touched.
]]
KitchenConfig.EntranceScale = 1.7
KitchenConfig.EntranceRingCentre = Vector3.new(0, 0, -215) -- (CampusConfig.Ring.centre: the Community Center's middle)
KitchenConfig.EntranceAngle = -90 -- degrees round the ring from +Z turning toward +X (CampusConfig.Districts): west
KitchenConfig.EntranceFrontRadius = 200 -- the front-most point (the front steps) from the ring's middle (was 235)
local entranceOut = Vector3.new(math.sin(math.rad(KitchenConfig.EntranceAngle)), 0,
	math.cos(math.rad(KitchenConfig.EntranceAngle)))
local entranceFrontAt = KitchenConfig.EntranceRingCentre + entranceOut * KitchenConfig.EntranceFrontRadius
-- The building's front-middle on the ground (about (-200, 0, -215)); its LookVector points out of its front (+X).
KitchenConfig.EntranceFront = CFrame.lookAt(entranceFrontAt, entranceFrontAt - entranceOut)
-- The floating name over the roof (and each player's cook timer over it, KitchenSignTimer): seen from this far (studs).
-- (260 at the old size, scaled with the building.)
KitchenConfig.SignMaxDistance = math.floor(260 * KitchenConfig.EntranceScale + 0.5)
-- The hall shell's placement (its bounds' bottom middle, in the hall's space) and its exit door (hall space).
-- (WChewsHall_02's bounds, the same as 01's: plan x -287..287, y -112..339, z -1..37.)
KitchenConfig.HallShellAt = KitchenConfig.planSpot(0, 113.5, -1)
KitchenConfig.ExitSpot = KitchenConfig.planSpot(0, -107, 3)
-- The tag on the arrival spot (the Teleport menu's KITCHEN stop).
KitchenConfig.ArriveTag = "KitchenArrive"
-- Where a lifter arrives in the hall (in the hall's space), facing the chef.
-- (just inside the glass doors, looking down the carpet at the chef, the display bay and the grinder)
KitchenConfig.ArriveSpot = KitchenConfig.planSpot(0, -100, 3, 180)
KitchenConfig.PanZones = 40
KitchenConfig.ZoneColumns = 8
-- Studs between zone centres, across and front to back.
-- (Across: the pan is about 45 studs with its handle, so 52 keeps each handle out of the next zone; Studio 2026-11-19.)
KitchenConfig.ZonePitch = Vector2.new(52, 48)
-- The centre of pan zone `index` (1..PanZones) on the hall's floor, in the hall's space: plan 02 has 20 pans each side
-- of the grinder station (WChewsLayout.PanColumns x PanRows), filled front row first, from the player's left.
function KitchenConfig.zoneSpot(index: number): CFrame
	local columns = WChewsLayout.PanColumns
	local column = (index - 1) % #columns
	local row = (index - 1) // #columns
	return KitchenConfig.planSpot(columns[column + 1], WChewsLayout.PanRows[row + 1])
end
-- The pan (KitchenPan_01 GiantPan, about 12.7 studs across at scale 1) and the clock behind it are scaled up.
KitchenConfig.PanScale = 2.2
KitchenConfig.ClockScale = 1.4
-- How far the scaled pan sinks into the hall floor (studs), so its rim is about chest height and the steak shows: at
-- full height the rim would be about 10 studs up, over everyone's head. Only the top of the burner stand shows.
KitchenConfig.PanSink = 4.5
-- The pan's floor above the ground at scale 1, and the clock post's distance behind the pan's centre (Blender units).
KitchenConfig.PanFloorHeight = 3.2
KitchenConfig.ClockBehind = 8.0

--[[
	How long the big steak is (studs) for a cook of `steaks`: about a person long (5 studs) for one steak, about five
	people (28 studs) at 500, still growing past that, but never past MaxSteakLength (bigger than the pan on purpose:
	huge cooks spill over).
]]
KitchenConfig.MaxSteakLength = 44
function KitchenConfig.steakLength(steaks: number): number
	if typeof(steaks) ~= "number" or steaks ~= steaks or steaks < 1 then
		return 0
	end
	return math.min(5 * steaks ^ 0.28, KitchenConfig.MaxSteakLength)
end

-- RoomProps / the Kitchen building tags the cooker's spot; KitchenService puts the "Cook" prompt there.
KitchenConfig.CookerSpotTag = "KitchenCookerSpot"
-- The tag the client looks for on the cooker's prompt.
KitchenConfig.PromptTag = "KitchenCookerPrompt"

--[[
	§25's table (user): steaks in one cook -> training boost in percent. Between two rows the boost rises in a straight
	line; past the last row it keeps rising more slowly, as the table's last rows do (a power curve through the last
	row). CAPPED at MaxBoostPercent since 2026-11-23 (§41.5); steakPercent itself still follows the table past it.
]]
KitchenConfig.Table = {
	{ 1, 1 },
	{ 2, 2 },
	{ 5, 5 },
	{ 10, 10 },
	{ 25, 24 },
	{ 50, 45 },
	{ 100, 80 },
	{ 250, 150 },
	{ 500, 250 },
} :: { { number } }
local PAST_TABLE_POWER = math.log(250 / 80) / math.log(500 / 100)

-- The training boost in percent that a meal of `steaks` steaks gives (0 for none).
function KitchenConfig.steakPercent(steaks: number): number
	if typeof(steaks) ~= "number" or steaks ~= steaks or steaks < 1 then
		return 0
	end
	local rows = KitchenConfig.Table
	for index = 2, #rows do
		local low, high = rows[index - 1], rows[index]
		if steaks <= high[1] then
			local share = (steaks - low[1]) / (high[1] - low[1])
			return low[2] + (high[2] - low[2]) * math.max(share, 0)
		end
	end
	local last = rows[#rows]
	return last[2] * (steaks / last[1]) ^ PAST_TABLE_POWER
end

--[[
	Coins for `count` of a kind (steaks when `kind` is nil) cooked for `hours` (nil = 24): the 24-hour price x the
	square root of (hours / 24), so 2 h costs 29%, 6 h 50%, 12 h 71% (user 2026-11-23, §41.5: "Current is good").
	Never below 1 coin.
]]
function KitchenConfig.cost(steaks: number, kind: string?, hours: number?): number
	local full = steaks * (if kind == "Meal" then KitchenConfig.PricePerMeal else KitchenConfig.PricePerSteak)
	local share = math.sqrt(math.clamp((hours or KitchenConfig.BoostHours) / KitchenConfig.BoostHours, 0, 1))
	return math.max(1, math.floor(full * share + 0.5))
end

-- Cooking seconds: the cook timer itself (nil = 24 hours). The boost lasts as long once eaten.
function KitchenConfig.cookSeconds(_steaks: number, _kind: string?, hours: number?): number
	return math.floor((hours or KitchenConfig.BoostHours) * 3600)
end

-- The boost in percent a cook of `count` gives: the same table for steaks (training) and meals (meets), capped.
function KitchenConfig.boostPercent(count: number, _kind: string?): number
	return math.min(KitchenConfig.steakPercent(count), KitchenConfig.MaxBoostPercent)
end

-- Whether `steaks` is a steak count a cook accepts: a whole number from 1 to MaxSteaksPerCook.
function KitchenConfig.isSteakCount(steaks: any): boolean
	return typeof(steaks) == "number" and steaks == math.floor(steaks) and steaks >= 1
		and steaks <= KitchenConfig.MaxSteaksPerCook
end

-- "+80%" / "+12.5%".
function KitchenConfig.percentText(percent: number): string
	if math.abs(percent - math.floor(percent + 0.5)) < 0.05 then
		return string.format("+%d%%", math.floor(percent + 0.5))
	end
	return string.format("+%.1f%%", percent)
end

-- "1:23:45" or "4:05".
function KitchenConfig.clockText(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local hours = seconds // 3600
	local minutes = (seconds % 3600) // 60
	if hours > 0 then
		return string.format("%d:%02d:%02d", hours, minutes, seconds % 60)
	end
	return string.format("%d:%02d", minutes, seconds % 60)
end

assert(KitchenConfig.PricePerSteak >= 1 and KitchenConfig.PricePerSteak == math.floor(KitchenConfig.PricePerSteak),
	"[KitchenConfig] PricePerSteak must be a whole number of coins")
assert(KitchenConfig.SecondsPerSteak > 0 and KitchenConfig.BoostHours > 0, "[KitchenConfig] times must be above zero")
assert(KitchenConfig.PricePerMeal >= 1 and KitchenConfig.PricePerMeal == math.floor(KitchenConfig.PricePerMeal)
	and KitchenConfig.SecondsPerMeal > 0, "[KitchenConfig] meals need a whole coin price and a cooking time")
for index = 2, #KitchenConfig.Table do
	assert(KitchenConfig.Table[index][1] > KitchenConfig.Table[index - 1][1]
		and KitchenConfig.Table[index][2] > KitchenConfig.Table[index - 1][2], "[KitchenConfig] Table must rise")
end

return KitchenConfig
