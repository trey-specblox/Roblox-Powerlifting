--!strict
--[[
	LocalMeetVenue
	Server / Meet

	The Local meet's venue (GAME_DESIGN.md §29.10 "The Local meet", step 3, and
	"Venue redesign and awards ceremony", user 2026-10-29), built once when the
	server starts, far from the gym (LocalMeetConfig.Origin), and its ENTRANCE
	BUILDING outside the gym (MeetHall), whose doors take a player in. Every
	prop is a Blender model: LocalMeet_01 (light boxes, seating, podium, plate
	trees, entrance building), LocalMeet_02 (barricades, referee chairs,
	platform signs, the awards backdrop), MockMeet_01 (platform, boards, banner,
	desk), the gym's competition rack, sofas, planters, water cooler, light
	fittings and steel beams. The shell is plain dark walls under one PITCHED
	ceiling on steel rafters (user: no flat roofs), the ridge running front to
	back.

	The building, in its own frame (X across, Z deep from the doors at -Z to
	the far end at +Z, Y up; 0,0,0 = the floor under the hall's middle):
		LOBBY      by the doors: where a player arrives, the SIGN-UP desk right
		           at the doors, the exit; a wide opening into the meet hall and,
		           on the right, the corridor to the warm-up room
		MEET HALL  the stands against the walls (raised, low step toward the
		           middle), an open standing floor for spectators, a row of
		           metal barricades, then the 8 platforms in a row along the back
		           wall: each with a number sign on a post, three referee chairs
		           in front (head referee in the middle, furthest forward), the
		           referees' light box at its front right corner, its big
		           screen on the back wall (LifterDisplay: who is lifting
		           there) and a stage light above
		WARM-UP    behind the hall's back wall, with a doorway beside every
		           platform: 8 working racks (LocalMeetWarmUp: practice lifts), plate
		           trees, and a hangout corner with sofas
		CORRIDOR   along the hall's right side, lobby to warm-up room

	Anyone can walk in and watch. While a meet runs, each used platform gets
	three referees seated on its chairs and the lifter's coach (MeetFigures);
	the lamps light white or red after each lift (setLights). After the meet,
	showAwards(true) takes away every platform's rack, chairs and light box and
	puts up the AWARDS STAGE in their place: the 1-2-3 podium in front of the
	LOCAL CENTRAL MEET backdrop. It only builds and draws; the meet is
	LocalMeetService's job.

	PERFORMANCE: about 30 barricades share one mesh; the stands, chairs and
	signs repeat a few meshes. Lights: 8 stage lights and about 23 ceiling
	panels, as many as the old hall.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local CampusConfig = require(ConfigFolder:WaitForChild("CampusConfig"))
local LocalMeetConfig = require(ConfigFolder:WaitForChild("LocalMeetConfig"))
local MeetConfig = require(ConfigFolder:WaitForChild("MeetConfig"))
local StarterGymConfig = require(ConfigFolder:WaitForChild("StarterGymConfig"))

local ServerFolder = script.Parent.Parent
local WorldFolder = ServerFolder:WaitForChild("World")
local BuildParts = require(WorldFolder:WaitForChild("BuildParts"))
local RoomProps = require(WorldFolder:WaitForChild("RoomProps"))
local StyledScreen = require(WorldFolder:WaitForChild("StyledScreen"))
local MeetBannerArt = require(WorldFolder:WaitForChild("MeetBannerArt"))
local MockMeetArena = require(script.Parent:WaitForChild("MockMeetArena"))
local MeetFigures = require(script.Parent:WaitForChild("MeetFigures"))
local LifterDisplay = require(script.Parent:WaitForChild("LifterDisplay"))
local StationVisuals = require(ServerFolder:WaitForChild("Training"):WaitForChild("StationVisuals"))
local StationLayout = require(ServerFolder:WaitForChild("Training"):WaitForChild("StationLayout"))

local LocalMeetVenue = {}

local MODEL_NAME = "LocalMeetVenue"
local ENTRANCE_NAME = "LocalMeetEntrance"
local WALL = 1
-- The pitched ceiling: the side walls are EAVE high, the ridge (front to back, over the building's middle) RIDGE.
local EAVE = 30
local RIDGE = 46
-- Where the walls stand (inner faces), front to back: the doors, lobby | hall, hall | warm-up, the far end.
local Z_FRONT = -96
local Z_LOBBY = -70
local Z_BACK = 40
local Z_END = 80
local CORRIDOR_W = 12
local OPENING_H = 12 -- the doorway height of the openings in the inner walls
local HALL_OPENING = 12 -- half the width of the opening from the lobby into the hall
local DOORWAY = 3 -- half the width of the doorways from the warm-up room to the platforms
-- The platforms.
local PLATFORM_SIZE = 16
local PLATFORM_HEIGHT = 0.6
local PLATFORM_Z = 26 -- the platforms' middles
local PLATFORM_FRONT = PLATFORM_Z - PLATFORM_SIZE / 2
-- The invisible fence round every meet platform (platformGear): its walls' height and thickness.
local PLATFORM_FENCE_HEIGHT = 14
local PLATFORM_FENCE_THICK = 1
-- The lift spot is this far behind the platform's middle (the rack's open side): StationLayout's exitZ.
local LIFT_SPOT_BEHIND = 6.2
local BOARD_SCALE = 0.5 -- small wall boards: MockMeet_01's attempt board at half size (14 x 6)
-- The platforms' big screens (user 2026-10-29: "make the TVs bigger and more visible"): the board at 0.8 (about
-- 22 x 9.6, nearly the platform spacing), its middle this high, clear of the doorways under it.
local DISPLAY_SCALE = 0.8
local DISPLAY_Y = 18.5
-- The barricade row between the spectators and the platforms (LocalMeet_02's Barricade is 7 wide).
local BARRIER_Z = 6
local BARRICADE_W = 7
-- The referee chairs: side referees either side of the platform's front, the head referee in the middle in front.
--[[
	The three referee chairs (user 2026-11-01, GAME_DESIGN §37.5: "One left,
	one middle, one right" round the lifter): the side referees beside the
	platform level with the lift spot, facing in; the head referee in front,
	facing the platform. x, z of the chair and the way it faces.
]]
-- The rack faces the entrance (+Z), so the lifter works on its +Z side: the lift spot (where they stand up
-- straight before and after) behind the rack's floor bar, and the side referees level with the lift.
local LIFT_Z = PLATFORM_Z + LIFT_SPOT_BEHIND
local SIDE_REF_Z = PLATFORM_Z + 3.5
local REF_SEATS = {
	{ at = Vector2.new(-(PLATFORM_SIZE / 2 + 2), SIDE_REF_Z), toward = Vector3.xAxis },
	{ at = Vector2.new(0, PLATFORM_FRONT - 5), toward = Vector3.zAxis },
	{ at = Vector2.new(PLATFORM_SIZE / 2 + 2, SIDE_REF_Z), toward = -Vector3.xAxis },
}
--[[
	THE SPOTTERS (GAME_DESIGN §37.5, user 2026-11-02): three on the platform for
	squat and bench, none for deadlift. Each player's screen moves them
	(client MeetSpotterAnimator): they follow the bar and the lifter. Here only
	where each rests when nobody is lifting, rack-local (x, z on the floor; the
	lifter works on the rack's -z side, facing +z), and the point it faces. The
	side spotters' rest is by the racked bar's ends (the client hovers them
	there anyway); the back spotter waits beside the walk-in line for squat,
	clear of the rack, and on the rack's spotter deck behind the bench.
]]
local SPOTTER_ROLES = { "Left", "Right", "Back" }
local SPOTTER_REST: { [string]: { [string]: { at: Vector2, look: Vector2 } } } = {
	Squat = {
		Left = { at = Vector2.new(-6.6, -0.3), look = Vector2.new(0, -0.3) },
		Right = { at = Vector2.new(6.6, -0.3), look = Vector2.new(0, -0.3) },
		Back = { at = Vector2.new(-4.8, -4.8), look = Vector2.new(-4.8, 0) },
	},
	Bench = {
		Left = { at = Vector2.new(-6.6, -0.3), look = Vector2.new(0, -0.3) },
		Right = { at = Vector2.new(6.6, -0.3), look = Vector2.new(0, -0.3) },
		Back = { at = Vector2.new(0, 1.15), look = Vector2.new(0, -0.3) },
	},
}
-- The tag the client finds spotters by, and the attributes it reads.
local SPOTTER_TAG = "MeetSpotter"
-- On the rack: the server time until which the spotters stand clear of a celebrating lifter (clearSpotters).
local SPOTTERS_CLEAR_ATTRIBUTE = "SpottersClearUntil"
-- On the rack: what the spotters make way for ("StateWalkOut", or nil for a celebration), so they pick spots out of
-- that moment's camera shots.
local SPOTTERS_MODE_ATTRIBUTE = "SpottersClearMode"

-- Where a lifter waits between attempts: just inside the warm-up room, behind the doorway next to their platform.
local WAIT_BEHIND_WALL = 5
local COACH_FROM_DOORWAY = 4.5
-- The coach's line through a doorway, this far to the side of the lifter's, and how far round the lifter they go at the chalk stand.
-- (0: the middle of the doorway. The gym owner is 6.46 studs wide with his arms, Studio 2026-12-20, and a doorway is
-- 6 wide, so a line beside the lifter's put an arm and shoulder through the frame. He walks it a second after the
-- lifter, never beside them.)
local COACH_LINE_ASIDE = 0
-- Where the coach watches the lift: this far to the side of the platform's middle (the screen's left), this far
-- in front of the back wall.
-- (user 2026-12-20: "the gym owner will literally phase through the wall ... have half his body go through the wall and
-- walk". He walked along the wall 0.8 studs from it, sideways, with his 3.23-stud half-width toward it. Measured
-- 2026-12-20, the coaches' figures: gym owner 3.23 half-width, 1.55 in front of his middle and 1.44 behind; squat coach
-- 2.31 half-width, 2.07 behind. So he walks out of the doorway straight to 3.6 off the wall and stays on that line:
-- walking along it and turning on his spot (his corners reach 3.58 from his middle) never touch the wall, and his
-- front stays 0.85 behind the platform's back edge.)
-- ASIDE: 5.5 keeps him clear of the widest lifter (2.16 half-width) at the walk-in corner on the platform's middle, and
-- of a neighbouring platform's coach in its own doorway 12 studs away. (3.5: from the squat camera the lifter's own
-- body hid him, Studio 2026-12-02; 4.5 until 2026-12-20.)
local COACH_WATCH_ASIDE = 5.5
local COACH_WATCH_OFF_WALL = 3.6
local COACH_ROUND_LIFTER = 4
local CHAIR_SEAT_TOP = 1.84
-- The stands (LocalMeet_01's Bleachers: 24 wide, 12 deep, four steps of 1.5).
local SEAT_W, SEAT_D, SEAT_STEP_H, SEAT_STEPS = 24, 12, 1.5, 4
-- The crowd on a section of stands (Crowd_01): a prop's pivot is the bottom centre of its bounds, and build_crowd_01.py
-- prints where those are from the section's own centre: 0.08 up and 0.362 toward the front.
local CROWD_OFFSET = CFrame.new(0, 0.08, -0.362)
local CROWD_COLOURWAYS = 4
-- The warm-up room's racks, in a row along its far wall, facing the hall.
local WARMUP_RACK_Z = 66
-- The entrance building. It is built facing -Z at a staging spot (ENTRANCE_X, ENTRANCE_FRONT_Z: its blocks are boxes
-- along the map's axes there), scaled up evenly round its front wall's middle by ENTRANCE_SCALE, then the whole
-- finished model is turned round the middle of its FRONT-MOST point (the landing's front edge) onto ENTRANCE_FRONT,
-- facing ENTRANCE_FACING. Campus plan 2026-12-07 (CampusConfig.Districts "LocalMeet"; LocalMeetConfig.Entrance*): on
-- the ring round the Community Center's park, east, facing the park's middle, its landing 190 from the middle.
-- (Plan v4, 2026-12-03: unscaled, its front wall's middle at 235, 0, -215; plan v2: x 170..234, z -95..-37 facing -Z;
-- plan v1: x 148..212, z -168..-110; before that beside the gym.)
local ENTRANCE_FRONT_Z = -82.8
local ENTRANCE_X = 202
local ENTRANCE_ANGLE = math.rad(LocalMeetConfig.EntranceAngleDegrees)
local ENTRANCE_OUT = Vector3.new(math.sin(ENTRANCE_ANGLE), 0, math.cos(ENTRANCE_ANGLE)) -- from the ring's middle outward
local ENTRANCE_FRONT = CampusConfig.Ring.centre * Vector3.new(1, 0, 1) + ENTRANCE_OUT * LocalMeetConfig.EntranceFrontStuds
local ENTRANCE_FACING = -ENTRANCE_OUT
local ENTRANCE_SCALE = LocalMeetConfig.EntranceScale

local looks = StarterGymConfig.Looks
local STAGE_LIGHT_BRIGHTNESS = 2.6
local LAMP_OFF = Color3.fromRGB(46, 48, 54)
local LAMP_WHITE = Color3.fromRGB(255, 252, 245)
local LAMP_RED = Color3.fromRGB(230, 36, 40)
local SIGN_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)

export type OwnPlace = { waitSpot: CFrame, coachSpot: Vector3, leave: CFrame? }
export type Platform = {
	index: number,
	-- The waiting place as built, before LocalMeetVenue.gather moved it (Local halls only).
	ownPlace: OwnPlace?,
	-- Where the lifter stands up straight before and after a lift: on the platform at the rack's open side (it
	-- faces the entrance), facing the rack. The lift itself starts at MeetLiftAnimation.approachFor.
	liftSpot: CFrame,
	-- Where the lifter waits between attempts (GAME_DESIGN §37.5): in the warm-up room just behind the doorway
	-- next to their platform, facing it.
	waitSpot: CFrame,
	-- The walk out from waitSpot (through the doorway, behind the platform to its middle), without either end.
	walkOut: { Vector3 },
	-- (Local meet halls only) the middle of the platform's top and its front edge on the floor, facing the crowd: the
	-- end-of-meet walk to the podium starts on the platform and steps off its front (MeetEndScene, user 2026-11-25).
	platformTop: CFrame?,
	frontFloor: Vector3?,
	-- (State and Nationals) the end-of-meet walk goes straight up to the line for the podium from behind it (MeetEndScene).
	straightToLine: boolean?,
	-- The LEAVE sign's prompt point beside waitSpot (Local meet halls only; LocalMeetService gives it a hold-to-leave
	-- prompt that only this platform's lifter sees).
	leavePoint: BasePart?,
	-- Where the walk style starts on the way out (user 2026-11-11): the doorway here, the banner at State.
	styleFrom: Vector3?,
	-- The competition rack (StationVisuals shows it for the lift: no bench for squat and deadlift).
	rack: Model?,
	-- The staff's name tags and the coach's bubble, moved into the lifter's own screen (staffFor).
	privateTags: { BillboardGui },
	-- The big screen over the platform: who is lifting there.
	display: LifterDisplay.Handle,
	-- The referee light box's three lamps (empty when the model did not load).
	lamps: { BasePart },
	-- The three referee chairs: a point on each seat under the referee's hips, facing the platform.
	refSeats: { CFrame },
	-- The stage light hung over the platform (stageLight), if it was made.
	stageLight: SurfaceLight?,
	-- Where the coach waits between turns, near the chalk stand, off the lifter's way (GAME_DESIGN §37.5).
	coachSpot: Vector3,
	-- Where they stop to watch the lift, having followed the lifter out; behind or in front of the lifter while they chalk up (floor
	-- points, facing).
	coachDoorSpot: CFrame,
	-- Where a computer lifter's coach stands all meet, off their own way in and out (nil: coachDoorSpot).
	coachStandSpot: CFrame?,
	-- After the lift the coach walks back AHEAD of the lifter, at once (Nationals: he watches from the lifter's own way back);
	-- nil: he follows once they have gone past.
	coachLeadsBack: boolean?,
	-- Before a lift he talks to them through (all but squat) he waits in front of the chalk stand already (LocalMeetService
	-- coachFollowBack); nil: he walks round to it once they are there.
	coachWaitsInFront: boolean?,
	-- The coach's own line through the doorway or round the banner, beside the lifter's: first point on the waiting side.
	coachWay: { Vector3 },
	-- On the way to behind or in front of the lifter at the chalk stand, a point to go round them by (nil: the straight line is clear).
	coachBackVia: Vector3?,
	coachFrontVia: Vector3?,
	coachBackSpot: CFrame,
	coachFrontSpot: CFrame,
	-- The chalk stand (floor point, its front to the room), the middle of the group round it, the way into the room.
	chalkStandSpot: CFrame,
	chalkCentre: Vector3,
	chalkOut: Vector3,
	-- The rack, chairs and light box: taken away while the awards stage stands.
	gear: Folder,
	-- The referees and coach while a meet runs (cleared after it).
	staff: Folder,
	coachLine: TextLabel?,
	-- The head referee's speech bubble: the commands. And the head referee (the middle chair), while a meet runs.
	headRefLine: TextLabel?,
	headRef: Model?,
	-- The three spotters while a meet runs (left, right, back; GAME_DESIGN §37.5), and which lift they stand for.
	-- Off the platform (no parent) for deadlift.
	spotters: { Model },
	spotterLift: string?,
	-- At a meet with turns (the State meet): where the gear goes back to after the awards, the seats on its benches, and its caller's
	-- speech bubble and figure.
	gearHome: Instance?,
	seats: { Seat }?,
	-- Where the seats stand in a row (the Nationals hall): a walk to or from a seat goes by the point this far out in
	-- front of where its lifter stands up, so nobody walks through the knees of the lifters sitting beside. Nil: straight.
	seatLane: number?,
	-- For a seat in a row BEHIND another row (the State arena's second row): the floor points of the way from its own
	-- lane (the aisle between the rows) round the end of the row in front and onto that row's lane, where every walk
	-- off the benches goes on from. The way back to the seat is the same, backward. Nil or no entry: the seat's own lane
	-- is the front one.
	seatAround: { [Seat]: { Vector3 } }?,
	callerLine: TextLabel?,
	caller: Model?,
	-- The State meet's lifting order board behind the rack (heading, then one line per lifter coming up), when it has one.
	orderBoard: ((heading: string, lines: { string }) -> ())?,
	-- Nationals (GAME_DESIGN §39): the spot right behind the curtain where the lifter waits, after chalking up, until they
	-- click to step out (the walkOut starts from there).
	curtainSpot: CFrame?,
	-- Nationals: the head referee's way from in front of their chair, round the stage, to the curtain's split (its stage
	-- side, then its lifters' side): the lift-off's judge walks it (NationalsScenes).
	judgeWay: { Vector3 }?,
	-- Nationals: where the head referee stands as the opening's announcer (a floor point between the chair and the
	-- stands, facing the stands), the way there round the chair, and the spotlight on that spot (off until then).
	announceSpot: CFrame?,
	announceWay: { Vector3 }?,
	announceLight: SpotLight?,
}

-- One point of a camera fly-through: where the camera is and what it looks at.
export type TourPoint = { eye: Vector3, look: Vector3 }

export type Venue = {
	model: Model,
	-- Where a player arrives from the gym: just inside the doors, facing the hall.
	arrival: CFrame,
	-- Where a lifter goes after the meet: the spectators' floor, facing the platforms.
	lobbySpot: CFrame,
	lobbyRows: number?, -- how many rows deep lifters stand there (nil: as many as it takes)
	platforms: { Platform },
	-- The invisible points carrying the sign-up and exit prompts.
	signUpPoint: BasePart,
	exitPoint: BasePart,
	scoreboard: StyledScreen.Handle?,
	-- The boards that show the next meet's level (GAME_DESIGN §35.8): the banner, the sign-up desk's monitor, and
	-- the awards backdrop's title.
	banner: StyledScreen.Handle?,
	deskScreen: StyledScreen.Handle?,
	backdropTitle: BasePart?,
	-- The awards stage (podium and backdrop); in the venue only while showAwards is on.
	awards: Model,
	-- Where 1st, 2nd and 3rd stand on the podium (empty when the model did not load).
	podiumSpots: { CFrame },
	-- The warm-up room's working racks.
	warmUpRacks: { WarmUpRack },
	-- Nationals: the opening's camera tour of the hall, ending in front of platform `platformIndex`'s announcer, and the
	-- announcer's welcome over the hall's speakers (NationalsScenes).
	tour: ((platformIndex: number) -> { TourPoint })?,
	announcerVoice: Sound?,
}

-- A warm-up rack: where its lifter stands (in front of it, facing the hall) and the point carrying its prompt.
export type WarmUpRack = {
	index: number,
	-- The rack itself: a lift here plays on it (LocalMeetWarmUp, MeetLiftAnimation).
	rack: Model?,
	liftSpot: CFrame,
	point: BasePart,
	-- Where they end up on stepping off; a couple of steps forward of liftSpot when nil.
	stepOffSpot: CFrame?,
}

-- The halls built so far, and the folder they stand in (MeetSoundConfig's background finds them through it).
local venues: { [number]: Venue } = {}
local function hallsFolder(): Folder
	local existing = Workspace:FindFirstChild(MODEL_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = MODEL_NAME
	made.Parent = Workspace
	return made
end

local function platformX(index: number): number
	return (index - (LocalMeetConfig.MaxLifters + 1) / 2) * LocalMeetConfig.PlatformSpacingStuds
end

-- The hall's half width (its left wall at -hx, its right wall at hx; the corridor beyond that).
local function halfWidth(): number
	return LocalMeetConfig.MaxLifters * LocalMeetConfig.PlatformSpacingStuds / 2 + 8
end

-- Big heavy italic writing on a sign's screen in the game's style: `title` in white, `sub` (if any) in yellow
-- under it, on deep navy.
-- (`awards`: the small word stands over the title and the sign's lower part stays empty, because the winner's floating "#1"
-- is seen against it: with a tall hat it covered the word AWARDS, Studio 2026-12-28)
local function writeSign(part: BasePart, out: Vector3, title: string, sub: string?, pixelsPerStud: number, awards: boolean?)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Writing"
	gui.Face = StyledScreen.faceToward(part, out)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud
	gui.LightInfluence = 0
	gui.Brightness = 1.5
	gui.Parent = part
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BorderSizePixel = 0
	back.BackgroundColor3 = StyledScreen.Colours.navyDeep
	back.Parent = gui
	local function label(name: string, text: string, y: number, height: number, colour: Color3)
		local item = Instance.new("TextLabel")
		item.Name = name
		item.BackgroundTransparency = 1
		item.Position = UDim2.fromScale(0.05, y)
		item.Size = UDim2.fromScale(0.9, height)
		item.Text = text
		item.TextColor3 = colour
		item.TextScaled = true
		item.FontFace = SIGN_FONT
		item.Parent = back
	end
	if sub and awards then
		label("Sub", sub, 0.07, 0.18, StyledScreen.Colours.yellow)
		label("Title", title, 0.27, 0.4, StyledScreen.Colours.white)
	elseif sub then
		label("Title", title, 0.06, 0.62, StyledScreen.Colours.white)
		label("Sub", sub, 0.72, 0.2, StyledScreen.Colours.yellow)
	else
		label("Title", title, 0.12, 0.76, StyledScreen.Colours.white)
	end
end
-- Shared with StateArenaVenue, whose signs use the same style.
LocalMeetVenue.writeSign = writeSign

--[[
	What the awards stage takes away from a platform (the rack, the referees' chairs and their light box), for the platform whose
	floor middle is `platformCentre`. The rack's open side faces +Z, where the lifter walks in. Returns the gear, its lamps and the
	referees' seats, or nil and the reason. Shared with the State arena.
]]
function LocalMeetVenue.platformGear(parent: Instance, platformCentre: Vector3, index: number): (Folder?, { BasePart }, { CFrame }, string?)
	local gear = Instance.new("Folder")
	gear.Name = "Gear_" .. index
	gear.Parent = parent
	-- Turned round: its open front faces the entrance at the back (user 2026-11-01: "with the rack facing the
	-- entrance"), so the lifter walks straight in to the bar, facing the head referee through the rack.
	local placed, problem = MockMeetArena.placeRack(gear, platformCentre + Vector3.new(0, PLATFORM_HEIGHT, 0), math.pi)
	if not placed then
		return nil, {}, {}, problem
	end
	-- No rack on a meet's deadlift (rackFor), so the bar lies in the platform's middle (StationLayout.deadliftZ).
	local platformRack = gear:FindFirstChild("CompetitionRack")
	if platformRack then
		CollectionService:AddTag(platformRack, "MeetPlatform") -- (CheerConfig.PlatformTag: its own sound zone)
		platformRack:SetAttribute("DeadliftAtCentre", true)
	end
	--[[
		(user 2026-11-27: "Players can step onto the platform. Make sure players cant do that, they can only be on the side,
		and behind the platform to kinda spectate") an invisible fence just outside the platform's edge, too high to jump:
		nobody walks onto it. The lifter, coach, spotters and computer lifters are walked by script (anchored), so it never
		stops them; raycasts (cameras, scene spots) pass through it. In the gear: it goes with the rack for the awards.
	]]
	local fenceHalf = PLATFORM_SIZE / 2 + PLATFORM_FENCE_THICK / 2
	local fenceLength = PLATFORM_SIZE + 2 * PLATFORM_FENCE_THICK
	for _, side in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
		local alongX = side[1] == 0
		local wall = Instance.new("Part")
		wall.Name = "PlatformFence"
		wall.Anchored = true
		wall.CanCollide = true
		wall.CanQuery = false
		wall.CanTouch = false
		wall.CastShadow = false
		wall.Transparency = 1
		wall.Size = if alongX then Vector3.new(fenceLength, PLATFORM_FENCE_HEIGHT, PLATFORM_FENCE_THICK)
			else Vector3.new(PLATFORM_FENCE_THICK, PLATFORM_FENCE_HEIGHT, fenceLength)
		wall.CFrame = CFrame.new(platformCentre + Vector3.new(side[1] * fenceHalf, PLATFORM_FENCE_HEIGHT / 2, side[2] * fenceHalf))
		wall.Parent = gear
	end
	local function prop(name: string, item: string, at: Vector3, toward: Vector3): Model?
		local copy = RoomProps.propCopy(item, 1)
		if copy then
			copy.Name = name
			copy:PivotTo(CFrame.lookAt(at, at + toward))
			copy.Parent = gear
		end
		return copy
	end
	-- The referees' light box at the platform's front right corner, facing the spectators.
	local half = PLATFORM_SIZE / 2
	local lamps: { BasePart } = {}
	local lights = prop("RefLights_" .. index, "RefLights", platformCentre + Vector3.new(half + 2.5, 0, -half + 1), -Vector3.zAxis)
	if lights then
		for lamp = 1, 3 do
			local part = lights:FindFirstChild("RefLights_Lamp" .. lamp, true)
			if part and part:IsA("BasePart") then
				table.insert(lamps, part)
			end
		end
	end
	-- The three referee chairs round the lifter (left, middle, right); a seated referee's hips sit a little behind
	-- the seat's middle.
	local refSeats: { CFrame } = {}
	for seat, spot in ipairs(REF_SEATS) do
		local at = platformCentre + Vector3.new(spot.at.X, 0, spot.at.Y - PLATFORM_Z)
		prop(string.format("RefChair_%d_%d", index, seat), "RefChair", at, spot.toward)
		local hips = at + Vector3.new(0, CHAIR_SEAT_TOP, 0) - spot.toward * 0.45
		table.insert(refSeats, CFrame.lookAt(hips, hips + spot.toward))
	end
	return gear, lamps, refSeats, nil
end

--[[
	The awards stage, kept out of the venue until the end (showAwards): the 1-2-3 podium in front of the platforms and the backdrop
	behind it, `middle` being the floor point level with the platforms' middles. Facing -Z. Returns the stage, the backdrop's title
	and where 1st, 2nd and 3rd stand. Shared with the State arena.
]]
function LocalMeetVenue.awardsStage(middle: Vector3): (Model, BasePart?, { CFrame })
	local awards = Instance.new("Model")
	awards.Name = "AwardsStage"
	local function prop(name: string, item: string, at: Vector3): Model?
		local copy = RoomProps.propCopy(item, 1)
		if copy then
			copy.Name = name
			copy:PivotTo(CFrame.lookAt(at, at - Vector3.zAxis))
			copy.Parent = awards
		end
		return copy
	end
	local half = PLATFORM_SIZE / 2
	local backdrop = prop("AwardsBackdrop", "AwardsBackdrop", middle + Vector3.new(0, PLATFORM_HEIGHT, -half + 2))
	local backdropTitle: BasePart? = nil
	if backdrop then
		-- (rays pass through decor: the end scene finds this wall by its tag, AwardsWall)
		local wall = backdrop:FindFirstChild("AwardsBackdrop_Panel", true)
		if wall then
			game:GetService("CollectionService"):AddTag(wall, "AwardsWall")
		end
		local title = backdrop:FindFirstChild("AwardsBackdrop_Title", true) :: BasePart?
		backdropTitle = title
		if title then
			writeSign(title, -Vector3.zAxis, "LOCAL CENTRAL MEET", "AWARDS", 30, true)
		end
		local lenses = backdrop:FindFirstChild("AwardsBackdrop_Lenses", true) :: BasePart?
		if lenses then
			BuildParts.surfaceLight(lenses, StyledScreen.faceToward(lenses, -Vector3.yAxis), 24, 2, 80)
		end
	end
	local podiumSpots: { CFrame } = {}
	local podium = prop("AwardPodium", "AwardPodium", middle + Vector3.new(0, 0, -half - 3.5))
	if podium then
		CollectionService:AddTag(podium, "AwardPodium") -- (client MedalScene hides the nearest behind its burst)
		for _, top in ipairs({ "AwardPodium_Gold", "AwardPodium_Silver", "AwardPodium_Bronze" }) do
			local part = podium:FindFirstChild(top, true)
			if part and part:IsA("BasePart") then
				local surface = part.Position + Vector3.new(0, part.Size.Y / 2, 0)
				local solid = BuildParts.box(awards, top .. "_Solid", Vector3.new(surface.X - 2.5, middle.Y, surface.Z - 2.5),
					Vector3.new(surface.X + 2.5, surface.Y, surface.Z + 2.5), looks.Glass)
				solid.Transparency = 1
				solid.CastShadow = false
				table.insert(podiumSpots, CFrame.lookAt(surface, surface - Vector3.zAxis))
			end
		end
	end
	return awards, backdropTitle, podiumSpots
end

-- Builds hall `hallIndex` once and returns it (later calls return the same one), or nil and the reason.
function LocalMeetVenue.build(hallIndex: number): (Venue?, string?)
	local known = venues[hallIndex]
	if known then
		return known, nil
	end
	local centre = LocalMeetConfig.hallOrigin(hallIndex)
	local hx = halfWidth()
	local xLeft, xRight = -hx, hx + CORRIDOR_W
	local cx = (xLeft + xRight) / 2 -- under the ridge
	local span = (xRight - xLeft) / 2 + WALL -- from the ridge to a side wall's outer face
	local rise = RIDGE - EAVE

	local model = Instance.new("Model")
	model.Name = "Hall_" .. hallIndex

	local function box(parent: Instance, name: string, low: Vector3, high: Vector3, look: StarterGymConfig.Look): BasePart
		return BuildParts.box(parent, name, centre + low, centre + high, look)
	end
	local function decor(name: string, low: Vector3, high: Vector3, look: StarterGymConfig.Look): BasePart
		return BuildParts.decor(box(model, name, low, high, look))
	end
	-- A solid box nobody sees: it stops players walking through a 3D prop (props are decor).
	local function hide(part: BasePart): BasePart
		part.Transparency = 1
		part.CastShadow = false
		return part
	end
	local function solid(name: string, low: Vector3, high: Vector3, parent: Instance?): BasePart
		return hide(box(parent or model, name, low, high, looks.Glass))
	end
	local function solidAt(name: string, size: Vector3, at: CFrame, parent: Instance?): BasePart
		return hide(BuildParts.placed(parent or model, name, size, at, looks.Glass))
	end
	-- A frame at a point of the building (local), facing `toward` (a direction in the building's frame).
	local function facing(at: Vector3, toward: Vector3): CFrame
		local world = centre + at
		return CFrame.lookAt(world, world + toward)
	end
	local function prop(parent: Instance, name: string, item: string, at: CFrame?, colourway: number?): Model?
		local copy = RoomProps.propCopy(item, colourway or 1)
		if copy then
			copy.Name = name
			if at then
				copy:PivotTo(at)
			end
			copy.Parent = parent
		end
		return copy
	end
	-- An invisible, non-solid point that carries a prompt, at a point of the building (local, like box()).
	local function point(name: string, at: Vector3): BasePart
		local part = box(model, name, at - Vector3.new(1, 0, 1), at + Vector3.new(1, 4, 1), looks.Glass)
		part.Transparency = 1
		part.CanCollide = false
		part.CanQuery = false
		part.CastShadow = false
		return part
	end
	local function shine(part: BasePart, range: number, brightness: number, angle: number)
		BuildParts.surfaceLight(part, StyledScreen.faceToward(part, -Vector3.yAxis), range, brightness, angle)
	end
	-- The ceiling's height above the floor at x (the ridge over the middle, the eaves at the side walls).
	local function ceilingAt(x: number): number
		return RIDGE - math.abs(x - cx) / (span - WALL) * rise
	end
	-- MockMeet_01's board (or banner) hung on a wall at `scale`; returns its screen (a dark panel if the model is
	-- missing).
	local function hangBoard(name: string, item: string, piece: string, scale: number, wallPoint: Vector3, out: Vector3,
		screenAt: Vector3): BasePart
		local frame = prop(model, name, item)
		local screen = frame and frame:FindFirstChild(piece, true) :: BasePart?
		local part: BasePart
		if frame and screen then
			if scale ~= 1 then
				frame:ScaleTo(scale)
			end
			MockMeetArena.hangOnWall(frame, screen, centre + wallPoint, out, centre + screenAt)
			part = screen
		else
			if frame then
				frame:Destroy()
			end
			local across = out:Cross(Vector3.yAxis).Unit
			local size = across * 7 + Vector3.yAxis * 3
			local low, high = screenAt - size, screenAt + size
			part = decor(name, Vector3.new(math.min(low.X, high.X), low.Y, math.min(low.Z, high.Z)) + out * 0.06,
				Vector3.new(math.max(low.X, high.X), high.Y, math.max(low.Z, high.Z)) + out * 0.4, looks.Gadget)
		end
		return part
	end
	-- A hung board with writing in the game's style.
	local function wallBoard(name: string, item: string, piece: string, scale: number, wallPoint: Vector3, out: Vector3,
		screenAt: Vector3, title: string, lines: { string }, mark: string, pixelsPerStud: number): StyledScreen.Handle?
		local part = hangBoard(name, item, piece, scale, wallPoint, out, screenAt)
		return StyledScreen.build(part, StyledScreen.faceToward(part, out), title, lines, mark, pixelsPerStud)
	end

	-- ---------------------------------------------------------------- the shell
	-- A SPORTS CENTRE hall like the Local meet room (user 2026-12-12: "remake the actual meet room thing according to our
	-- room, with the stands warmup area meet racks etc."): a pale maple floor, greige painted-brick walls and gables, a
	-- white corrugated roof deck (the project's Poly Haven / ambientCG materials), royal blue padding round the outer
	-- walls; the stands, platforms, racks, boards and warm-up room are as before. MeetHallDetail_01 adds the windows,
	-- ducts, strip lights and CENTRAL lettering (below).
	local hallWall: StarterGymConfig.Look = { material = looks.HallWallBrick.material, variant = looks.HallWallBrick.variant,
		color = Color3.fromRGB(214, 210, 196) }
	local hallFloor: StarterGymConfig.Look = { material = looks.MassageFloor.material, variant = looks.MassageFloor.variant,
		color = Color3.fromRGB(255, 232, 196) }
	box(model, "Floor", Vector3.new(xLeft - WALL, -WALL, Z_FRONT - WALL), Vector3.new(xRight + WALL, 0, Z_END + WALL),
		hallFloor)
	box(model, "Wall_Left", Vector3.new(xLeft - WALL, 0, Z_FRONT), Vector3.new(xLeft, EAVE, Z_END), hallWall)
	box(model, "Wall_Right", Vector3.new(xRight, 0, Z_FRONT), Vector3.new(xRight + WALL, EAVE, Z_END), hallWall)
	-- The hall's right wall, between it and the corridor, up into the sloping ceiling.
	box(model, "Wall_Corridor", Vector3.new(hx, 0, Z_LOBBY), Vector3.new(hx + WALL, ceilingAt(hx) + WALL, Z_BACK), hallWall)

	-- A cross wall (inner face at z, `out` = the side its inner face looks at) with openings { x0, x1 } of
	-- OPENING_H, and its gable: two wedges from the eaves up to the ridge.
	local function crossWall(name: string, z: number, out: number, openings: { { number } })
		local z0, z1 = if out > 0 then z - WALL else z, if out > 0 then z else z + WALL
		local x = xLeft - WALL
		for index, gap in ipairs(openings) do
			box(model, string.format("%s_%d", name, index), Vector3.new(x, 0, z0), Vector3.new(gap[1], EAVE, z1), hallWall)
			box(model, string.format("%s_Over%d", name, index), Vector3.new(gap[1], OPENING_H, z0), Vector3.new(gap[2], EAVE, z1),
				hallWall)
			x = gap[2]
		end
		box(model, name .. "_End", Vector3.new(x, 0, z0), Vector3.new(xRight + WALL, EAVE, z1), hallWall)
		for _, side in ipairs({ -1, 1 }) do
			-- A WedgePart rises toward its +Z; turned a quarter so it rises toward the ridge.
			local wedge = BuildParts.placed(model, string.format("%s_Gable%d", name, side), Vector3.new(WALL, rise, span),
				CFrame.new(centre + Vector3.new(cx + side * span / 2, EAVE + rise / 2, (z0 + z1) / 2))
					* CFrame.Angles(0, -side * math.pi / 2, 0), hallWall, "WedgePart")
			wedge.CastShadow = false
		end
	end
	crossWall("Wall_Front", Z_FRONT, 1, {})
	crossWall("Wall_Lobby", Z_LOBBY, 1, { { -HALL_OPENING, HALL_OPENING }, { hx + WALL, xRight } })
	local doorways: { { number } } = {}
	for index = 1, LocalMeetConfig.MaxLifters - 1 do
		local x = (platformX(index) + platformX(index + 1)) / 2
		table.insert(doorways, { x - DOORWAY, x + DOORWAY })
	end
	table.insert(doorways, { hx + WALL, xRight })
	crossWall("Wall_Back", Z_BACK, -1, doorways)
	crossWall("Wall_End", Z_END, -1, {})

	-- The pitched ceiling: two slabs from the side walls up to the ridge.
	local length = math.sqrt(span * span + rise * rise)
	local tilt = math.atan2(rise, span)
	for _, side in ipairs({ -1, 1 }) do
		BuildParts.placed(model, "Ceiling_" .. (if side < 0 then "Left" else "Right"),
			Vector3.new(length + 2, WALL, Z_END - Z_FRONT + 2 * WALL + 2),
			CFrame.new(centre + Vector3.new(cx + side * span / 2, EAVE + rise / 2 + WALL / 2, (Z_FRONT + Z_END) / 2))
				* CFrame.Angles(0, 0, -side * tilt), looks.HallRoof)
	end
	-- Royal blue wall padding round the outer walls, 4.5 high (the room's look; the front wall's exit stays clear).
	local padding: StarterGymConfig.Look = { material = Enum.Material.Fabric, color = Color3.fromRGB(28, 84, 196) }
	decor("Padding_FrontL", Vector3.new(xLeft, 0, Z_FRONT), Vector3.new(-5.5, 4.5, Z_FRONT + 0.3), padding)
	decor("Padding_FrontR", Vector3.new(5.5, 0, Z_FRONT), Vector3.new(xRight, 4.5, Z_FRONT + 0.3), padding)
	decor("Padding_End", Vector3.new(xLeft, 0, Z_END - 0.3), Vector3.new(xRight, 4.5, Z_END), padding)
	decor("Padding_Left", Vector3.new(xLeft, 0, Z_FRONT), Vector3.new(xLeft + 0.3, 4.5, Z_END), padding)
	decor("Padding_Right", Vector3.new(xRight - 0.3, 0, Z_FRONT), Vector3.new(xRight, 4.5, Z_END), padding)

	-- Steel rafters under the ceiling, the gym's I-beam stretched (Steel_01), and a ridge beam front to back.
	local function beam(name: string, from: Vector3, to: Vector3, size: number)
		local copy = RoomProps.propCopy("SteelBeam", 1, Vector3.new(size, size, (to - from).Magnitude))
		if copy then
			copy.Name = name
			-- (white-painted steel, as the Local meet room and the user's sports-centre photo)
			for _, piece in ipairs(copy:GetDescendants()) do
				if piece:IsA("BasePart") then
					piece.Color = Color3.fromRGB(236, 238, 240)
					piece.Material = Enum.Material.Metal
				end
			end
			local mid = centre + (from + to) / 2
			copy:PivotTo(CFrame.lookAt(mid, mid + (to - from)) * CFrame.new(0, -size / 2, 0))
			copy.Parent = model
		end
	end
	for z = Z_FRONT + 10, Z_END - 10, 24 do
		for _, x in ipairs({ xLeft, xRight }) do
			beam(string.format("Rafter_%d_%d", x, z), Vector3.new(x, EAVE - 1.2, z), Vector3.new(cx, RIDGE - 1.2, z), 1.4)
		end
	end
	beam("RidgeBeam", Vector3.new(cx, RIDGE - 1.4, Z_FRONT), Vector3.new(cx, RIDGE - 1.4, Z_END), 1.6)

	-- ---------------------------------------------------------------- the platforms
	local half = PLATFORM_SIZE / 2
	local platforms: { Platform } = {}
	for index = 1, LocalMeetConfig.MaxLifters do
		local x = platformX(index)
		if not prop(model, "Platform_" .. index, "MeetPlatform", CFrame.new(centre + Vector3.new(x, 0, PLATFORM_Z))) then
			box(model, "Platform_" .. index .. "_Top", Vector3.new(x - half, 0, PLATFORM_Z - half),
				Vector3.new(x + half, PLATFORM_HEIGHT, PLATFORM_Z + half), looks.Wood)
		end
		solid("Platform_" .. index .. "_Solid", Vector3.new(x - half - 0.3, 0, PLATFORM_Z - half - 0.3),
			Vector3.new(x + half + 0.3, PLATFORM_HEIGHT, PLATFORM_Z + half + 0.3))

		-- The gear the awards stage replaces: the rack, the referee chairs and the light box.
		local gear, lamps, refSeats, problem = LocalMeetVenue.platformGear(model, centre + Vector3.new(x, 0, PLATFORM_Z), index)
		if gear == nil then
			model:Destroy()
			return nil, problem
		end

		-- The platform's big screen on the back wall above it (MockMeet_01's attempt board, scaled up): the lifter
		-- on the platform, their numbers and fun facts (LifterDisplay).
		local screen = hangBoard("PlatformBoard_" .. index, "MeetBoard", "MeetBoard_Screen", DISPLAY_SCALE,
			Vector3.new(0, 0, Z_BACK - 0.06), -Vector3.zAxis, Vector3.new(x, DISPLAY_Y, Z_BACK))
		local display = LifterDisplay.build(screen, -Vector3.zAxis, index, MeetConfig.LiftOrder)

		-- The number sign on its post at the platform's back left corner, facing the spectators.
		local sign = prop(model, "PlatformSign_" .. index, "PlatformSign",
			facing(Vector3.new(x - half - 2.5, 0, PLATFORM_Z + 4), -Vector3.zAxis))
		local signScreen = sign and sign:FindFirstChild("PlatformSign_Screen", true) :: BasePart?
		if signScreen then
			writeSign(signScreen, -Vector3.zAxis, "PLATFORM " .. index, nil, 40)
		end

		-- One stage light over each platform, hung from the ceiling.
		local lightY = ceilingAt(x) - 2
		local lightAt = centre + Vector3.new(x, lightY - 0.425, PLATFORM_Z - 0.43)
		local can = RoomProps.fitting(model, "StageLight_" .. index, "StageLight", "Lens",
			CFrame.lookAt(lightAt, lightAt - Vector3.yAxis, Vector3.zAxis))
			or decor("StageLight_" .. index, Vector3.new(x - 1, lightY - 1, PLATFORM_Z - 1), Vector3.new(x + 1, lightY,
				PLATFORM_Z + 1), looks.GlowWhite)
		shine(can, 50, STAGE_LIGHT_BRIGHTNESS, 60)

		local staff = Instance.new("Folder")
		staff.Name = "Staff_" .. index
		staff.Parent = model
		-- The walk out (GAME_DESIGN §37.5): the lifter waits in the warm-up room behind the doorway on the platform's
		-- right (the last platform: its left), comes through it past the coach, steps onto the platform's back
		-- corner, round the rack, to the lift spot. Two platforms share a doorway: their waiting spots stand apart.
		local side = if index < LocalMeetConfig.MaxLifters then 1 else -1
		local doorX = x + side * LocalMeetConfig.PlatformSpacingStuds / 2
		local liftAt = centre + Vector3.new(x, PLATFORM_HEIGHT, LIFT_Z)
		local waitAt = centre + Vector3.new(doorX - side * 1.5, 0, Z_BACK + WAIT_BEHIND_WALL)
		-- Through the doorway, along behind the platform to its middle, then straight in to the bar (the rack faces
		-- the entrance, user 2026-11-01): onto the platform square across its back edge. The last stretch, to the
		-- lift's own spot at the rack, is MeetLiftAnimation.approachFor.
		local chalk = LocalMeetConfig.Chalk
		local walkOut = {
			centre + Vector3.new(doorX, 0, Z_BACK + 1),
			centre + Vector3.new(doorX, 0, Z_BACK - 3),
			centre + Vector3.new(x, 0, Z_BACK - 3),
		}
		-- THE LEAVE SIGN (user 2026-11-24: "Add back a way to leave local regional meets ... make it where u can walk
		-- around to a leave sign"): on the warm-up room's wall beside the lifter's waiting spot, on their own side of the
		-- doorway, in reach of the waiting spot, with a hold-to-leave prompt under it. Holding, not tapping: the phone's
		-- LEAVE button was taken away because a stray tap withdrew lifters (2026-11-18). The board is ~8.6 studs wide:
		-- its middle 8 studs from the doorway's centre leaves its edge 0.7 clear of the opening (user 2026-11-24: "It's
		-- sticking out the walk way"; at 5 studs it hung 2.3 studs over the doorway).
		local leaveX = doorX - side * (DOORWAY + 5)
		wallBoard("LeaveBoard_" .. index, "MeetBoard", "MeetBoard_Screen", 0.3, Vector3.new(leaveX, 0, Z_BACK + WALL + 0.06),
			Vector3.zAxis, Vector3.new(leaveX, 7, Z_BACK + WALL), "LEAVE", { "Hold to leave the meet" }, "bar", 30)
		-- (its middle at head height under the sign: at the floor the lifter's own body hid the prompt from the camera)
		local leavePoint = point("LeavePoint_" .. index, Vector3.new(leaveX, 3, Z_BACK + WALL + 1.5))
		local sharesDoorway = index == LocalMeetConfig.MaxLifters - 1
		-- A place to watch from by the back wall, `way` (1 or -1, along X) to the side of the platform's middle.
		local function watchSpot(way: number): CFrame
			return CFrame.lookAt(centre + Vector3.new(x + way * COACH_WATCH_ASIDE, 0, Z_BACK - COACH_WATCH_OFF_WALL),
				Vector3.new(liftAt.X, centre.Y, liftAt.Z))
		end
		-- (the deadlift's shot from the side that shows him on the screen's left too: MeetLiftMoment.shotAtBar)
		local rackHere = gear:FindFirstChild("CompetitionRack")
		if rackHere then
			rackHere:SetAttribute("CoachOnLeft", not sharesDoorway)
		end
		table.insert(platforms, {
			index = index,
			leavePoint = leavePoint,
			-- Facing the rack (and through it the head referee).
			liftSpot = CFrame.lookAt(liftAt, liftAt - Vector3.zAxis),
			-- Facing their chalk stand (further from the doorway, along the wall).
			waitSpot = CFrame.lookAt(waitAt, waitAt - Vector3.xAxis * side),
			walkOut = walkOut,
			platformTop = CFrame.lookAt(centre + Vector3.new(x, PLATFORM_HEIGHT, PLATFORM_Z),
				centre + Vector3.new(x, PLATFORM_HEIGHT, PLATFORM_Z - 1)),
			frontFloor = centre + Vector3.new(x, 0, PLATFORM_FRONT),
			styleFrom = walkOut[1],
			rack = gear:FindFirstChild("CompetitionRack") :: Model?,
			privateTags = {},
			display = display,
			lamps = lamps,
			refSeats = refSeats,
			stageLight = can:FindFirstChildOfClass("SurfaceLight"),
			-- All of the coach's places are on the far side of the doorway from the lifter's route (user 2026-11-07: never inside them).
			-- Between turns, in the warm-up room.
			coachSpot = centre + Vector3.new(doorX + side * COACH_FROM_DOORWAY, 0, Z_BACK + WAIT_BEHIND_WALL + 1.5),
			-- Watching the lift (user 2026-12-02: "when coach's spectate, they cannot be seen"; by the doorway, 16 studs to
			-- the side, he stood in the dark behind the spotters, only his name tag showing; then "coaches CANNOT be right
			-- there on the platform the coach should be watching behind the lifter on the wall"): against the back wall
			-- BEHIND the lifter, where the lift camera sees him over their shoulder.
			-- ON THE SCREEN'S LEFT (user 2026-12-20, circling the gap in front of the doorway in a picture of a squat: "Where i
			-- circled thats where the coach should be"; he stood on the right, behind the rack's upright): +X, for every
			-- platform. For all but the last that is in front of the doorway: he comes out after the lifter has passed, and
			-- goes back in AHEAD of them (coachLeadsBack), so he is never in their way.
			-- (The last but one platform shares its doorway with the last, whose lifter would walk into him: the other side.)
			coachDoorSpot = watchSpot(if sharesDoorway then -1 else 1),
			coachLeadsBack = not sharesDoorway and side > 0,
			coachStandSpot = watchSpot(-side),
			coachWaitsInFront = true,
			coachWay = {
				centre + Vector3.new(doorX + side * COACH_LINE_ASIDE, 0, Z_BACK + 1),
				-- (straight out to his watching line before he turns along the wall: COACH_WATCH_OFF_WALL)
				centre + Vector3.new(doorX + side * COACH_LINE_ASIDE, 0, Z_BACK - COACH_WATCH_OFF_WALL),
			},
			coachBackVia = nil,
			coachFrontVia = waitAt + Vector3.new(0, 0, COACH_ROUND_LIFTER),
			coachBackSpot = CFrame.lookAt(waitAt + Vector3.xAxis * side * chalk.CoachBehindStuds, waitAt),
			coachFrontSpot = CFrame.lookAt(waitAt - Vector3.xAxis * side * chalk.CoachFrontAheadStuds
				- Vector3.zAxis * chalk.CoachFrontSideStuds, waitAt),
			chalkStandSpot = CFrame.lookAt(waitAt - Vector3.xAxis * side * chalk.StandAheadStuds,
				waitAt - Vector3.xAxis * side * chalk.StandAheadStuds + Vector3.zAxis),
			chalkCentre = waitAt - Vector3.xAxis * side * 0.2 + Vector3.new(0, 2.8, 0),
			chalkOut = Vector3.zAxis,
			gear = gear,
			staff = staff,
			coachLine = nil,
			headRefLine = nil,
			spotters = {},
			spotterLift = nil,
		})
	end

	-- The barricades across the hall, banners toward the spectators, on one hidden solid wall.
	local count = math.floor(2 * hx / BARRICADE_W)
	local firstX = -(count - 1) * BARRICADE_W / 2
	for k = 0, count - 1 do
		prop(model, "Barricade_" .. (k + 1), "Barricade", facing(Vector3.new(firstX + k * BARRICADE_W, 0, BARRIER_Z), -Vector3.zAxis))
	end
	-- As high as the walls: nobody jumps onto the barricades or over them.
	solid("Barricades_Solid", Vector3.new(-hx, 0, BARRIER_Z - 0.4), Vector3.new(hx, EAVE, BARRIER_Z + 0.4))
	-- The doorways from the warm-up room are for lifters only, whom the server walks through (LocalMeetService
	-- walkLifter). Anyone walking there themselves stops at the wall line, off the platforms.
	for index, doorway in ipairs(doorways) do
		if index < #doorways then -- the last opening is the corridor from the lobby, open to everyone
			solid("Doorway_" .. index .. "_Closed", Vector3.new(doorway[1], 0, Z_BACK - 0.5), Vector3.new(doorway[2], OPENING_H, Z_BACK + 0.5))
		end
	end

	-- ---------------------------------------------------------------- the stands, against the walls
	-- One section of stands, its low front step toward `toward`, on hidden solid steps.
	local stands = 0
	local function standsAt(at: Vector3, toward: Vector3)
		stands += 1
		local frame = facing(at, toward)
		prop(model, "Stands_" .. stands, "Bleachers", frame)
		-- The fake spectators (user 2026-11-05), a different seating and colourway from section to section.
		local crowd = prop(model, "Crowd_" .. stands, if stands % 2 == 1 then "CrowdA" else "CrowdB",
			frame * CROWD_OFFSET, (stands - 1) % CROWD_COLOURWAYS + 1)
		if crowd then
			for _, part in ipairs(crowd:GetDescendants()) do
				if part:IsA("BasePart") then
					part.CastShadow = false
				end
			end
		end
		local depth = SEAT_D / SEAT_STEPS
		for step = 0, SEAT_STEPS - 1 do
			local height = (step + 1) * SEAT_STEP_H
			solidAt(string.format("Stands_%d_Step%d", stands, step), Vector3.new(SEAT_W, height, SEAT_D - step * depth),
				frame * CFrame.new(0, height / 2, step * depth / 2))
		end
	end
	-- Along the lobby wall either side of the opening, facing the platforms.
	for _, x in ipairs({ -84, -60, -36, 36, 60, 84 }) do
		standsAt(Vector3.new(x, 0, Z_LOBBY + SEAT_D / 2), Vector3.zAxis)
	end
	-- Along both side walls, facing the middle.
	for _, z in ipairs({ -40, -14 }) do
		standsAt(Vector3.new(-hx + SEAT_D / 2, 0, z), Vector3.xAxis)
		standsAt(Vector3.new(hx - SEAT_D / 2, 0, z), -Vector3.xAxis)
	end

	-- The scoreboard on the left wall over the stands, facing the hall, and the venue's banner on the right wall.
	local scoreboard = wallBoard("Scoreboard", "MeetBoard", "MeetBoard_Screen", 1, Vector3.new(-hx + 0.06, 0, 0),
		Vector3.xAxis, Vector3.new(-hx, 18, -27), "LOCAL MEET", { "Join a zone in the meet room", "Your meet runs in this hall" }, "star", 30)
	local banner = wallBoard("Banner", "MeetBanner", "MeetBanner_Cloth", 1, Vector3.new(hx, 0, 0), -Vector3.xAxis,
		Vector3.new(hx, 16, -27), "LOCAL MEET", { "Everyone lifts together", "Most points win" }, "dots", 30)

	-- ---------------------------------------------------------------- the lobby
	-- The sign-up desk right by the doors, facing whoever walks in: MockMeet_01's desk with its monitor.
	local deskX, deskZ = -16, Z_FRONT + 12
	local desk = prop(model, "SignUpDesk", "MeetDesk", facing(Vector3.new(deskX, 0, deskZ), -Vector3.zAxis))
	local deskScreen: StyledScreen.Handle? = nil
	if desk then
		solid("SignUpDesk_Solid", Vector3.new(deskX - 5.25, 0, deskZ - 1.15), Vector3.new(deskX + 5.25, 3.3, deskZ + 1.15))
		local monitor = desk:FindFirstChild("MeetDesk_MonitorScreen", true) :: BasePart?
		if monitor then
			deskScreen = StyledScreen.build(monitor, StyledScreen.faceToward(monitor, Vector3.zAxis), "SIGN-UP",
				{ "Local meet desk", "Join in the meet room" }, "bar", 120)
		end
	else
		box(model, "SignUpDesk", Vector3.new(deskX - 5, 0, deskZ - 1), Vector3.new(deskX + 5, 3.2, deskZ + 1), looks.FrontCharcoal)
	end
	local signUpPoint = point("SignUpPoint", Vector3.new(deskX, 0, deskZ - 4))
	wallBoard("SignUpBoard", "MeetBoard", "MeetBoard_Screen", BOARD_SCALE, Vector3.new(xLeft + 0.06, 0, 0), Vector3.xAxis,
		Vector3.new(xLeft, 9, deskZ - 2), "HOW TO LIFT", { "Join a zone in the meet room", "Your meet runs in a hall" }, "bar", 30)

	-- The way out: a dark doorway in the front wall with a board over it, and the exit prompt in front of it.
	-- (0.05 proud of the red stripe it crosses: the hall is long, and from its far end a thinner step can shimmer.)
	decor("ExitDoorway", Vector3.new(-5, 0, Z_FRONT), Vector3.new(5, 10, Z_FRONT + 0.11), looks.FrontCharcoal)
	-- (Twice the size it was, user 2026-11-18: "make the exit sign in the back bigger"; on a phone it is the only way out.)
	wallBoard("ExitBoard", "MeetBoard", "MeetBoard_Screen", 0.7, Vector3.new(0, 0, Z_FRONT + 0.06), Vector3.zAxis,
		Vector3.new(0, 16, Z_FRONT), "EXIT", { "Back to the gym" }, "bar", 30)
	local exitPoint = point("ExitPoint", Vector3.new(0, 0, Z_FRONT + 2))
	-- Boards over the openings: into the hall, and down the corridor to the warm-up room.
	wallBoard("HallBoard", "MeetBoard", "MeetBoard_Screen", 0.35, Vector3.new(0, 0, Z_LOBBY - WALL - 0.06), -Vector3.zAxis,
		Vector3.new(0, 16, Z_LOBBY - WALL), "MEET HALL", { "Come in and watch" }, "star", 30)
	wallBoard("WarmUpBoard", "MeetBoard", "MeetBoard_Screen", 0.35, Vector3.new(0, 0, Z_LOBBY - WALL - 0.06), -Vector3.zAxis,
		Vector3.new(hx + CORRIDOR_W / 2, 16, Z_LOBBY - WALL), "WARM-UP ROOM", { "Down the corridor" }, "bar", 30)

	-- ---------------------------------------------------------------- the warm-up room
	-- A rack opposite every platform's doorway row, along the far wall, with a plate tree between each pair. Each
	-- working rack (LocalMeetWarmUp) has a spot in front of it facing the hall, like a platform's, and a point
	-- there for its prompt.
	local warmUpRacks: { WarmUpRack } = {}
	for index = 1, LocalMeetConfig.MaxLifters do
		local x = platformX(index)
		local holder = Instance.new("Folder")
		holder.Name = "WarmUpRack_" .. index
		holder.Parent = model
		local placed = MockMeetArena.placeRack(holder, centre + Vector3.new(x, 0, WARMUP_RACK_Z))
		if placed then
			local spotAt = centre + Vector3.new(x, 0, WARMUP_RACK_Z - LocalMeetConfig.WarmUp.LiftSpotInFrontStuds)
			local warmUpRack = holder:FindFirstChild("CompetitionRack") :: Model?
			if warmUpRack then
				StationVisuals.show(warmUpRack, nil)
			end
			table.insert(warmUpRacks, {
				-- Numbered across all the halls: one LocalMeetWarmUp serves every rack.
				index = (hallIndex - 1) * LocalMeetConfig.MaxLifters + #warmUpRacks + 1,
				rack = warmUpRack,
				liftSpot = CFrame.lookAt(spotAt, spotAt - Vector3.zAxis),
				point = point("WarmUpPoint_" .. index, spotAt - centre),
			})
		else
			warn("[LocalMeetVenue] warm-up rack " .. index .. " could not be built")
		end
		if index % 2 == 0 then
			local treeX = x - LocalMeetConfig.PlatformSpacingStuds / 2
			prop(model, "PlateTree_" .. index // 2, "PlateTree", facing(Vector3.new(treeX, 0, WARMUP_RACK_Z + 4), -Vector3.zAxis))
			solid("PlateTree_" .. index // 2 .. "_Solid", Vector3.new(treeX - 1.2, 0, WARMUP_RACK_Z + 2.8),
				Vector3.new(treeX + 1.2, 5, WARMUP_RACK_Z + 5.2))
		end
	end
	-- The hangout corner where the corridor comes in: two sofas facing each other, a water cooler, plants.
	local loungeX = hx + CORRIDOR_W / 2 - 4
	for k, spot in ipairs({ { z = 54, toward = Vector3.zAxis }, { z = 66, toward = -Vector3.zAxis } }) do
		prop(model, "Sofa_" .. k, "Sofa", facing(Vector3.new(loungeX, 0, spot.z), spot.toward), k)
		solid("Sofa_" .. k .. "_Solid", Vector3.new(loungeX - 3, 0, spot.z - 1.3), Vector3.new(loungeX + 3, 1.86, spot.z + 1.3))
	end
	prop(model, "WaterCooler", "WaterCooler", facing(Vector3.new(xRight - 1.2, 0, 60), -Vector3.xAxis))
	solid("WaterCooler_Solid", Vector3.new(xRight - 2.2, 0, 59), Vector3.new(xRight, 4, 61))
	for k, spot in ipairs({ Vector3.new(xRight - 2, 0, 46), Vector3.new(xRight - 2, 0, Z_END - 2), Vector3.new(hx - 6, 0, Z_END - 2) }) do
		prop(model, "Planter_" .. k, "Planter", CFrame.new(centre + spot), k)
	end
	wallBoard("WarmUpBanner", "MeetBanner", "MeetBanner_Cloth", 1, Vector3.new(0, 0, Z_END), -Vector3.zAxis,
		Vector3.new(0, 16, Z_END), "WARM-UP ROOM", { "Practise your lifts: hold E at a rack", "Nothing is saved here" }, "dots", 30)

	-- ---------------------------------------------------------------- the lights
	-- Ceiling panels: dim over the spectators and the lobby (the platforms carry the bright light), brighter in
	-- the warm-up room and the corridor.
	local function panels(zs: { number }, xs: { number }, brightness: number)
		for _, z in ipairs(zs) do
			for _, x in ipairs(xs) do
				local y = ceilingAt(x) - 0.12
				local name = string.format("CeilingLight_%d_%d", x, z)
				local panel = RoomProps.fitting(model, name, "CeilingPanel", "Diffuser", CFrame.new(centre + Vector3.new(x, y, z)),
					Vector3.new(6, 0.12, 6)) or decor(name, Vector3.new(x - 3, y - 0.2, z - 3), Vector3.new(x + 3, y, z + 3), looks.GlowWhite)
				shine(panel, 50, brightness, 110)
			end
		end
	end
	panels({ -50, -20 }, { -84, -42, 0, 42, 84 }, 1.4)
	panels({ (Z_FRONT + Z_LOBBY) / 2 }, { -80, -40, 0, 40, 80 }, 2.4)
	panels({ 50, 70 }, { -78, -26, 26, 78 }, 3)
	panels({ -40, 10 }, { hx + CORRIDOR_W / 2 }, 1.6)
	-- The sports-centre detail (MeetHallDetail_01, art/scripts/build_meet_hall_detail_01.py; one mesh set for every hall):
	-- clerestory windows, two spiral ducts, LED strip lights, CENTRAL logo pads and the big CENTRAL over the screens.
	local detail = RoomProps.propCopy("MeetHallDetail", 1)
	if detail then
		local paint: { [string]: StarterGymConfig.Look } = {
			WindowGlow = { material = Enum.Material.Neon, color = Color3.fromRGB(196, 220, 240) },
			WindowFrames = { material = Enum.Material.Metal, color = Color3.fromRGB(236, 238, 240) },
			Ducts = { material = Enum.Material.Metal, color = Color3.fromRGB(244, 244, 242) },
			DuctHangers = { material = Enum.Material.Metal, color = Color3.fromRGB(236, 238, 240) },
			LampHousings = { material = Enum.Material.Metal, color = Color3.fromRGB(236, 238, 240) },
			LampGlow = { material = Enum.Material.Neon, color = Color3.fromRGB(255, 250, 240) },
			LogoPads = { material = Enum.Material.Fabric, color = Color3.fromRGB(20, 22, 26) },
			Letters = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(28, 84, 196) },
		}
		detail.Name = "SportsCentreDetail"
		-- (its box: x -103.9..115.9, depth -95..79, from the floor up: the pivot is the box's bottom middle)
		detail:PivotTo(CFrame.new(centre + Vector3.new(6, 0, -8)))
		for _, piece in ipairs(detail:GetDescendants()) do
			if piece:IsA("BasePart") then
				local look = paint[string.sub(piece.Name, #"MeetHallDetail_" + 1)]
				if look then
					piece.Material = look.material
					piece.Color = look.color
				end
				piece.CanCollide = false
				piece.CanTouch = false
				piece.CanQuery = false
				piece.CastShadow = false
			end
		end
		detail.Parent = model
	end

	-- ---------------------------------------------------------------- the awards stage (kept out until the end)
	-- The 1-2-3 podium in front of platforms 4 and 5, the LOCAL CENTRAL MEET backdrop behind it standing on their
	-- front edges.
	local awards, backdropTitle, podiumSpots = LocalMeetVenue.awardsStage(centre + Vector3.new(0, 0, PLATFORM_Z))

	model.PrimaryPart = model:FindFirstChild("Floor") :: BasePart
	model.Parent = hallsFolder()

	local arrivalAt = centre + Vector3.new(6, 0, Z_FRONT + 6)
	local lobbyAt = centre + Vector3.new(0, 0, -12)
	local built: Venue = {
		model = model,
		arrival = CFrame.lookAt(arrivalAt, arrivalAt + Vector3.zAxis),
		lobbySpot = CFrame.lookAt(lobbyAt, lobbyAt + Vector3.zAxis),
		platforms = platforms,
		signUpPoint = signUpPoint,
		exitPoint = exitPoint,
		scoreboard = scoreboard,
		banner = banner,
		deskScreen = deskScreen,
		backdropTitle = backdropTitle,
		awards = awards,
		podiumSpots = podiumSpots,
		warmUpRacks = warmUpRacks,
	}
	venues[hallIndex] = built
	return built, nil
end

-- MeetHall_03's numbers (art/scripts/build_meet_hall_02.py): the hall 60 wide, 44 deep, its walls 22 and the ridge
-- 33 high; the porch 24 wide, 11 high; the doors' glass 6.25 in front of the hall's front wall.
local HALL2_W, HALL2_D, HALL2_EAVE, HALL2_RIDGE = 60, 44, 22, 33
local PORCH2_W, PORCH2_H, DOORS_TO_FRONT = 24, 11, 6.25

-- The entrance building's floating sign: LOCAL MEET and every meet's timer (LocalMeetService writes them).
local entranceSign: StyledScreen.FloatingHandle? = nil

--[[
	Builds the venue's ENTRANCE BUILDING outside the gym (MeetHall_03's MeetHallBig: a
	pitched gable roof and an entrance porch, user 2026-11-18: "expand the model/shell"),
	on hidden solid blocks, with its floating sign, and returns the invisible point in
	front of its doors (tagged LocalMeetConfig.EntranceTag), or nil when the model did
	not load. The whole outside is scaled up evenly by LocalMeetConfig.EntranceScale
	(campus plan 2026-12-07) and stands with its front-most point (the landing)
	LocalMeetConfig.EntranceFrontStuds from the campus ring's middle, facing it.
]]
--[[
	THE SPORTS CENTRE (GAME_DESIGN §46, user 2026-12-12 with a photo of a real sports centre's front, "for the outside
	building"): the Local meet building is a long brick sports centre with a metal-clad entrance bay. The brick walls and
	the low-pitched roof are textured parts (Poly Haven red_brick_03, the corrugated deck); LocalMeetHouse_01
	(art/scripts/build_local_meet_house_01.py) adds the bay's cladding and gable, the blue CENTRAL / SPORTS CENTRE /
	LOCAL & REGIONAL MEETS letters, the windows, the glass double doors, the canopy on its columns, the trims and the
	landing. Built in its own frame (front toward -Z, the brick front at z = 0, the landing's edge at z = -16), then turned
	onto the ring like the old building. nil when the model is not uploaded yet: the old hall is used then.
]]
local HOUSE_W, HOUSE_D, HOUSE_EAVE, HOUSE_RIDGE = 65, 96, 28, 36
local HOUSE_BAY_W, HOUSE_BAY_OUT, HOUSE_BAY_EAVE, HOUSE_BAY_RIDGE = 22, 7, 44, 52
local HOUSE_FRONT_MOST = -16

local function buildSportsCentre(): BasePart?
	local house = RoomProps.propCopy("LocalMeetHouse", 1)
	if house == nil then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = ENTRANCE_NAME
	local brick = looks.ExteriorBrick
	local function part(name: string, size: Vector3, at: CFrame, look: StarterGymConfig.Look): BasePart
		return BuildParts.placed(model, name, size, at, look)
	end
	-- the brick body and the bay's brick (its front below the canopy, where the doors are)
	part("Body", Vector3.new(2 * HOUSE_W, HOUSE_EAVE, HOUSE_D), CFrame.new(0, HOUSE_EAVE / 2, HOUSE_D / 2), brick)
	part("Bay", Vector3.new(2 * HOUSE_BAY_W, HOUSE_BAY_EAVE, HOUSE_BAY_OUT), CFrame.new(0, HOUSE_BAY_EAVE / 2, -HOUSE_BAY_OUT / 2), brick)
	-- the main roof: two low slopes, the ridge along the building over its middle
	local half = HOUSE_D / 2
	local rise = HOUSE_RIDGE - HOUSE_EAVE
	local slope = math.atan2(rise, half)
	local length = math.sqrt(half * half + rise * rise) + 1.5
	for k, sign in ipairs({ -1, 1 }) do
		local z = half + sign * half / 2
		local roof = part("Roof_" .. k, Vector3.new(2 * HOUSE_W + 2, 0.6, length),
			CFrame.new(0, HOUSE_EAVE + rise / 2 + 0.3, z) * CFrame.Angles(sign * slope, 0, 0), looks.HallRoof)
		roof.CastShadow = true
	end
	-- the detail model on top: its pivot is its box's bottom middle (x 0, z from -16 to 96.4)
	house.Name = "SportsCentre"
	house:PivotTo(CFrame.new(0, 0, (HOUSE_FRONT_MOST + 96.4) / 2))
	local paint: { [string]: StarterGymConfig.Look } = {
		Cladding = { material = Enum.Material.Metal, color = Color3.fromRGB(196, 200, 204) },
		BayRoof = looks.HallRoof,
		BayBack = brick,
		Letters = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(32, 86, 200) },
		Glass = { material = Enum.Material.Glass, color = Color3.fromRGB(120, 150, 170), transparency = 0.3 },
		Frames = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(240, 240, 236) },
		Canopy = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(232, 224, 198) },
		Columns = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(240, 240, 236) },
		Trims = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(240, 240, 236) },
		Landing = { material = Enum.Material.Concrete, color = Color3.fromRGB(190, 188, 182) },
	}
	for _, piece in ipairs(house:GetDescendants()) do
		if piece:IsA("BasePart") then
			local look = paint[string.sub(piece.Name, #"LocalMeetHouse_" + 1)]
			if look then
				piece.Material = look.material
				piece.MaterialVariant = look.variant or ""
				piece.Color = look.color
				piece.Transparency = look.transparency or 0
			end
			piece.CanCollide = false
			piece.CanTouch = false
		end
	end
	house.Parent = model
	-- hidden solids: the landing (walkable) and the canopy's columns stay walk-through (decor)
	local landing = part("Landing_Solid", Vector3.new(2 * HOUSE_W - 4, 0.3, -HOUSE_FRONT_MOST),
		CFrame.new(0, 0.15, HOUSE_FRONT_MOST / 2), looks.Glass)
	landing.Transparency = 1
	landing.CastShadow = false
	-- the name and the meets' timers floating over the middle of the roof (as the old building)
	local signScale = LocalMeetConfig.EntranceSignScale
	-- (high enough that the timers stacked under the name clear the entrance bay's roof, Studio 2026-12-12)
	entranceSign = StyledScreen.floatAbove(model, Vector3.new(0, 0, HOUSE_D / 2), HOUSE_BAY_RIDGE + 18, "LOCAL MEET",
		{ "Meets against other players" }, "star", 56 * signScale, 34 * signScale, 14 * signScale, 1200)
	-- the prompt's point in front of the glass doors (player-sized)
	local doorPoint = BuildParts.box(model, "DoorPoint", Vector3.new(-1.5, 0.3, -HOUSE_BAY_OUT - 4),
		Vector3.new(1.5, 4.3, -HOUSE_BAY_OUT - 1), looks.Glass)
	doorPoint.Transparency = 1
	doorPoint.CanCollide = false
	doorPoint.CanQuery = false
	doorPoint.CastShadow = false
	doorPoint:AddTag(LocalMeetConfig.EntranceTag)
	-- onto the ring: the landing's front edge on ENTRANCE_FRONT, facing the ring's middle
	local facing = ENTRANCE_FACING.Unit
	model.WorldPivot = CFrame.new(0, 0, HOUSE_FRONT_MOST)
	model:PivotTo(CFrame.new(ENTRANCE_FRONT) * CFrame.Angles(0, math.atan2(-facing.X, -facing.Z), 0))
	model.Parent = Workspace
	return doorPoint
end

function LocalMeetVenue.buildEntrance(): BasePart?
	local existing = Workspace:FindFirstChild(ENTRANCE_NAME)
	if existing then
		return existing:FindFirstChild("DoorPoint") :: BasePart?
	end
	local sportsCentre = buildSportsCentre()
	if sportsCentre then
		return sportsCentre
	end
	local hall = RoomProps.propCopy("MeetHallBig", 1)
	if hall == nil then
		warn("[LocalMeetVenue] the entrance building's model did not load")
		return nil
	end
	local model = Instance.new("Model")
	model.Name = ENTRANCE_NAME
	hall.Name = "MeetHall"
	hall.Parent = model
	-- Place it facing -Z at the staging spot, then slide it so its front wall sits at ENTRANCE_FRONT_Z.
	hall:PivotTo(CFrame.new(ENTRANCE_X, 0, ENTRANCE_FRONT_Z))
	local doors = hall:FindFirstChild("MeetHallBig_Doors", true) :: BasePart?
	if doors == nil then
		model:Destroy()
		warn("[LocalMeetVenue] the entrance building's model is missing its doors")
		return nil
	end
	hall:PivotTo(hall:GetPivot() + Vector3.new(0, 0, ENTRANCE_FRONT_Z - (doors.Position.Z + DOORS_TO_FRONT)))
	local doorZ = doors.Position.Z
	local frontZ = doorZ + DOORS_TO_FRONT

	-- Hidden solids: the hall (with its gable as a block up to the ridge's middle), and the porch.
	local function solid(name: string, low: Vector3, high: Vector3)
		local part = BuildParts.box(model, name, low, high, looks.Glass)
		part.Transparency = 1
		part.CastShadow = false
	end
	solid("Hall_Solid", Vector3.new(ENTRANCE_X - HALL2_W / 2, 0, frontZ),
		Vector3.new(ENTRANCE_X + HALL2_W / 2, (HALL2_EAVE + HALL2_RIDGE) / 2, frontZ + HALL2_D))
	solid("Porch_Solid", Vector3.new(ENTRANCE_X - PORCH2_W / 2, 0, doorZ + 0.1),
		Vector3.new(ENTRANCE_X + PORCH2_W / 2, PORCH2_H, frontZ))
	solid("Landing_Solid", Vector3.new(ENTRANCE_X - PORCH2_W / 2 - 1.5, 0, doorZ - 6),
		Vector3.new(ENTRANCE_X + PORCH2_W / 2 + 1.5, 0.3, doorZ + 0.1))

	-- Scale the hall and its blocks up evenly round the front wall's middle on the ground (2026-12-07, user: "i just want
	-- the buildings to be big like the plaza or gym"). Same meshes, so no new triangles. Only the hall and its blocks:
	-- the sign and the door point are made after, at their own (player) sizes, so nothing needs scaling back.
	model.WorldPivot = CFrame.new(ENTRANCE_X, 0, frontZ)
	model:ScaleTo(ENTRANCE_SCALE)
	local scale = ENTRANCE_SCALE
	doorZ = doors.Position.Z -- (the doors moved out with the scaling; the front wall stayed at frontZ)
	local landingTop = 0.3 * scale
	-- The front-most point (the landing's front edge, or anything of the model further out), from the scaled model's
	-- box (its pivot has no turn, so the box lies along the map's axes here).
	local box, boxSize = model:GetBoundingBox()
	local frontMostZ = box.Position.Z - boxSize.Z / 2

	-- The sign: LOCAL MEET and every meet's timer stacked under it, as big floating text high over the MIDDLE of the
	-- building, in the game's style (user 2026-11-18: "put it higher and put it in the middle, and put the timers for
	-- the meets like nationals ... make the meet timer stack up"). LocalMeetService writes the timers every second.
	-- Over the scaled roof's ridge; its own size from LocalMeetConfig.EntranceSignScale.
	local signScale = LocalMeetConfig.EntranceSignScale
	entranceSign = StyledScreen.floatAbove(model, Vector3.new(ENTRANCE_X, 0, frontZ + HALL2_D * scale / 2),
		(HALL2_RIDGE + 1) * scale, "LOCAL MEET", { "Meets against other players" }, "star", 56 * signScale, 34 * signScale,
		14 * signScale, 1200)

	-- The point in front of the doors that carries the "Go to the Local Meet" prompt: player-sized (the prompt's reach
	-- and LocalMeetService's distance check are in player studs), standing on the scaled landing just before the doors.
	local doorPoint = BuildParts.box(model, "DoorPoint", Vector3.new(ENTRANCE_X - 1.5, landingTop, doorZ - 4),
		Vector3.new(ENTRANCE_X + 1.5, landingTop + 4, doorZ - 1), looks.Glass)
	doorPoint.Transparency = 1
	doorPoint.CanCollide = false
	doorPoint.CanQuery = false
	doorPoint.CastShadow = false
	doorPoint:AddTag(LocalMeetConfig.EntranceTag)
	-- Turn the whole building (hall, blocks, sign, door point) round the middle of its front-most point onto its spot.
	local facing = ENTRANCE_FACING.Unit
	model.WorldPivot = CFrame.new(ENTRANCE_X, 0, frontMostZ)
	model:PivotTo(CFrame.new(ENTRANCE_FRONT) * CFrame.Angles(0, math.atan2(-facing.X, -facing.Z), 0))
	model.Parent = Workspace
	return doorPoint
end

-- The entrance building's floating sign's lines (each meet's timer), with their colours (nil: the default).
function LocalMeetVenue.setEntranceLines(lines: { string }, colours: { Color3 }?)
	local sign = entranceSign
	if sign then
		sign.setLines(lines, colours)
	end
end

-- The lobby spot spread out a little for lifter `index`, so lifters leaving the platforms do not stack.
function LocalMeetVenue.lobbySpotFor(v: Venue, index: number): CFrame
	local row = (index - 1) // 4
	if v.lobbyRows then
		row %= v.lobbyRows
	end
	return v.lobbySpot * CFrame.new(((index - 1) % 4 - 1.5) * 4, 0, -row * 3)
end

-- Shows who is lifting on a platform on its big screen, or nil for an open platform.
function LocalMeetVenue.showLifter(platform: Platform, card: LifterDisplay.Card?)
	platform.display.show(card)
end

-- Rewrites the scoreboard.
function LocalMeetVenue.setScoreboard(v: Venue, title: string, lines: { string })
	local board = v.scoreboard
	if board then
		board.setTag(title)
		board.setLines(lines)
	end
end

--[[
	Shows the next meet's level (GAME_DESIGN §35.8) on the banner, the sign-up
	desk's monitor and the awards backdrop: `label` is "LOCAL MEET",
	"REGIONAL MEET" or "STATE MEET", `perks` a line or two about what it pays,
	`hallIndex` which of the five meets this hall is.
]]
function LocalMeetVenue.setLevel(v: Venue, label: string, perks: { string }, hallIndex: number)
	if v.banner then
		v.banner.setTag(string.format("MEET %d  ·  %s", hallIndex, label))
		v.banner.setLines(perks)
		-- THE MEET'S BANNER PICTURE (user 2026-12-09 "Yes, put them up"; GAME_DESIGN §44.9): the hall banner shows the
		-- next meet's approved Roville banner (Local, Regional or State), switching with the level; its written board
		-- underneath is kept but hidden (the scoreboard and the sign-up desk still say the meet number and its pay).
		local gui = v.banner.gui
		local cloth = (gui.Adornee or gui.Parent) :: Instance?
		if cloth and cloth:IsA("BasePart") then
			gui.Enabled = false
			MeetBannerArt.show(cloth, gui.Face, MeetBannerArt.keyForLabel(label))
		end
	end
	if v.deskScreen then
		v.deskScreen.setTag(if label == "LOCAL MEET" then "MEET " .. hallIndex else label)
		v.deskScreen.setLines(perks)
	end
	local title = v.backdropTitle
	if title then
		local old = title:FindFirstChild("Writing")
		if old then
			old:Destroy()
		end
		writeSign(title, -Vector3.zAxis, string.gsub(label, " MEET$", "") .. " CENTRAL MEET", "AWARDS", 30, true)
	end
end

-- Lights a platform's referee lamps: { "White" | "Red", ... } (three), or nil to switch them off.
function LocalMeetVenue.setLights(platform: Platform, lights: { string }?)
	for index, lamp in ipairs(platform.lamps) do
		local light = lights and lights[index]
		lamp.Material = if light then Enum.Material.Neon else Enum.Material.SmoothPlastic
		lamp.Color = if light == "White" then LAMP_WHITE elseif light == "Red" then LAMP_RED else LAMP_OFF
	end
end

-- Sets the platform's stage light to `scale` x its normal brightness (LocalMeetConfig.StakesBuild; 1 = normal).
function LocalMeetVenue.setStageLight(platform: Platform, scale: number)
	local light = platform.stageLight
	if light then
		light.Brightness = STAGE_LIGHT_BRIGHTNESS * scale
	end
end

--[[
	The awards (user 2026-10-29): on, every platform's rack, referee chairs and
	light box go away (and the referees with their chairs) and the awards stage
	(podium and LOCAL CENTRAL MEET backdrop) stands in their place; off puts the
	platforms back.
]]
function LocalMeetVenue.showAwards(v: Venue, on: boolean)
	for _, platform in ipairs(v.platforms) do
		platform.gear.Parent = if on then nil else (platform.gearHome or v.model)
		if on then
			for _, figure in ipairs(platform.staff:GetChildren()) do
				if figure.Name == "Referee" then
					figure:Destroy()
				end
			end
			-- (kept out of sight when they clap at the medals: MedalWatchers; clearStaff takes them away after the meet)
			local kept = LocalMeetConfig.medalMomentOn()
			for _, spotter in ipairs(platform.spotters) do
				if kept then
					spotter.Parent = nil
				else
					spotter:Destroy()
				end
			end
			if not kept then
				table.clear(platform.spotters)
			end
		end
	end
	v.awards.Parent = if on then v.model else nil
end

--[[
	PLAYERS WHO LIFT TOGETHER WAIT TOGETHER (user 2026-12-28: "im playing with 2 people in a local meet and they are placed farther
	from me"). The platforms are 24 studs apart, and so were the places in the warm-up room behind them. With more than one real
	lifter their places move toward the second one's, 12 apart, chalk stand, coach and LEAVE prompt with them; the first faces the
	others. Nobody walks more than 18 studs further to their own doorway. Before the platforms are staffed; `count` = the real
	lifters (on platforms 1 to `count`), 1 or 0 puts every place back.
]]
local GATHER = { 12, 0, -12, -18, -18, -18, -18, 0 }
function LocalMeetVenue.gather(v: Venue, count: number)
	local chalk = LocalMeetConfig.Chalk
	for index, platform in ipairs(v.platforms) do
		local own = platform.ownPlace
		if own == nil then
			own = { waitSpot = platform.waitSpot, coachSpot = platform.coachSpot, leave = platform.leavePoint and platform.leavePoint.CFrame }
			platform.ownPlace = own
		end
		local place = own :: OwnPlace
		local shift = if count > 1 and index <= count then GATHER[index] or 0 else 0
		-- the way they face: as built, or toward the others for one who moved to the right
		local facing = if shift > 0 then Vector3.xAxis else place.waitSpot.LookVector
		local at = place.waitSpot.Position + Vector3.xAxis * shift
		platform.waitSpot = CFrame.lookAt(at, at + facing)
		-- (behind them, and further into the room than the next lifter's coach stands in front of his)
		platform.coachSpot = if shift == 0 then place.coachSpot else at - facing * (COACH_FROM_DOORWAY + 1) + Vector3.zAxis * 3.5
		platform.coachFrontVia = at + Vector3.new(0, 0, COACH_ROUND_LIFTER)
		platform.coachBackSpot = CFrame.lookAt(at - facing * chalk.CoachBehindStuds, at)
		platform.coachFrontSpot = CFrame.lookAt(at + facing * chalk.CoachFrontAheadStuds - Vector3.zAxis * chalk.CoachFrontSideStuds, at)
		local stand = at + facing * chalk.StandAheadStuds
		platform.chalkStandSpot = CFrame.lookAt(stand, stand + Vector3.zAxis)
		platform.chalkCentre = at + facing * 0.2 + Vector3.new(0, 2.8, 0)
		if platform.leavePoint and place.leave then
			-- (the LEAVE board on the wall nearest to where they wait now: the next platform's, for the first lifter)
			local nextOne = v.platforms[index + 1]
			local theirs = nextOne and (if nextOne.ownPlace then nextOne.ownPlace.leave else nextOne.leavePoint and nextOne.leavePoint.CFrame)
			platform.leavePoint.CFrame = if shift > 0 and theirs then theirs else place.leave
		end
	end
end

-- Seats three referees on the platform's chairs and puts the lifter's coach at its front left corner.
function LocalMeetVenue.staffPlatform(platform: Platform)
	LocalMeetVenue.clearStaff(platform)
	local liftAt = platform.liftSpot.Position
	for index, seat in ipairs(platform.refSeats) do
		local hips = seat.Position
		local line, figure = MeetFigures.build(platform.staff, "Referee", Vector3.new(hips.X, hips.Y - CHAIR_SEAT_TOP, hips.Z),
			liftAt, hips.Y, { person = index })
		-- The head referee (the middle chair) gives the commands (refereeSays).
		if index == 2 then
			platform.headRefLine = line
			platform.headRef = figure
		end
	end
	platform.coachLine = MeetFigures.build(platform.staff, "Coach", platform.coachSpot, liftAt)
	-- Their chalk stand in the warm-up room (one mesh reused; decor, and only on platforms in use).
	local stand = RoomProps.propCopy("MeetChalkStand", 1)
	if stand then
		stand.Name = "ChalkStand"
		stand:PivotTo(platform.chalkStandSpot)
		stand.Parent = platform.staff
	end
	-- The three spotters, each a different skin tone; rackFor stands them for the lift.
	local skins = LocalMeetConfig.ComputerLifters.SkinColours
	for index = 1, #SPOTTER_ROLES do
		local skin = skins[(platform.index + index * 2) % #skins + 1]
		local spotter = MeetFigures.buildSpotter(platform.staff, skin, liftAt - Vector3.zAxis * 0.01, liftAt, index)
		if spotter then
			spotter:SetAttribute("Role", SPOTTER_ROLES[index])
			local rack = platform.rack
			if rack and StationLayout.of(rack) then
				local link = Instance.new("ObjectValue")
				link.Name = "SpotterRack"
				link.Value = rack
				link.Parent = spotter
				spotter:SetAttribute("SpotterFloor", StationLayout.floorFrame(rack))
			end
			CollectionService:AddTag(spotter, SPOTTER_TAG)
			table.insert(platform.spotters, spotter)
		end
	end
	platform.spotterLift = nil
end

--[[
	Makes the platform's staff UI PRIVATE (user 2026-11-01: "I as the lifter
	should be the only one to see the UI of the referree and coach, and what
	the coach is saying"): the referees' and coach's name tags and the coach's
	speech bubble move into `player`'s own PlayerGui (still floating over their
	heads), so only that lifter sees them. With no player (a computer lifter)
	they are removed: nobody sees them, and that coach says nothing.
]]
function LocalMeetVenue.staffFor(platform: Platform, player: Player?)
	local gui = player and player:FindFirstChildOfClass("PlayerGui")
	-- A rack several lifters share: its tags move on to whoever is lifting.
	if gui then
		for _, billboard in ipairs(platform.privateTags) do
			billboard.Parent = gui
		end
	end
	for _, billboard in ipairs(platform.staff:GetDescendants()) do
		if billboard:IsA("BillboardGui") then
			if gui then
				billboard.ResetOnSpawn = false
				billboard.Parent = gui
				table.insert(platform.privateTags, billboard)
			else
				billboard:Destroy()
			end
		end
	end
	if gui == nil then
		platform.coachLine = nil
		platform.headRefLine = nil
	end
end

-- Removes a platform's referees and coach (and their tags moved into a lifter's screen).
function LocalMeetVenue.clearStaff(platform: Platform)
	for _, billboard in ipairs(platform.privateTags) do
		billboard:Destroy()
	end
	table.clear(platform.privateTags)
	platform.staff:ClearAllChildren()
	for _, spotter in ipairs(platform.spotters) do
		spotter:Destroy()
	end
	table.clear(platform.spotters)
	platform.coachLine = nil
	platform.headRefLine = nil
	platform.headRef = nil
end

-- What the head referee says ("SQUAT!", "RACK!", GAME_DESIGN §37.5); nil hides it. Only the lifter sees it.
function LocalMeetVenue.refereeSays(platform: Platform, line: string?)
	MeetFigures.say(platform.headRefLine, line)
end

--[[
	Shows the platform's rack for `lift` like a gym training rack (GAME_DESIGN
	§37.5, StationVisuals): no bench for squat, the J-cups at the lift's height,
	the bar where the lift starts. Deadlift: no rack at all, only the bar on the
	floor. Nil: the free look.
	`character`: whose lift it is. A muscle body's hooks are set to ITS height (StationVisuals.hookRaise), as in training.
]]
function LocalMeetVenue.rackFor(platform: Platform, lift: string?, character: Model?)
	local rack = platform.rack
	if rack and rack.Parent then
		StationVisuals.show(rack, lift, true, character)
	end
	LocalMeetVenue.standSpotters(platform, lift)
end

-- The platform's bar loaded for the attempt coming up (BarLoad).
function LocalMeetVenue.loadBar(platform: Platform, kg: number)
	local rack = platform.rack
	if rack and rack.Parent then
		StationVisuals.loadBar(rack, kg)
	end
end

--[[
	The platform's spotters for `lift` (GAME_DESIGN §37.5): on the platform for
	squat and bench, at their rest spots (the rack carries the lift as
	SpotterLift for the client); off it for deadlift or no lift ("No spotters
	on deadlift").
]]
function LocalMeetVenue.standSpotters(platform: Platform, lift: string?)
	platform.spotterLift = lift
	local rack = platform.rack
	local rest = if lift then SPOTTER_REST[lift] else nil
	if rack then
		rack:SetAttribute("SpotterLift", if rest then lift else nil)
		rack:SetAttribute(SPOTTERS_CLEAR_ATTRIBUTE, nil)
		rack:SetAttribute(SPOTTERS_MODE_ATTRIBUTE, nil)
	end
	for _, spotter in ipairs(platform.spotters) do
		local role = spotter:GetAttribute("Role")
		local spot = if rest and typeof(role) == "string" then rest[role] else nil
		if spot and rack and rack.Parent and StationLayout.of(rack) then
			local floor = StationLayout.floorFrame(rack)
			spotter.Parent = platform.staff
			MeetFigures.moveSpotter(spotter, floor:PointToWorldSpace(Vector3.new(spot.at.X, 0, spot.at.Y)),
				floor:PointToWorldSpace(Vector3.new(spot.look.X, 0, spot.look.Y)))
			spotter:SetAttribute("RestAt", Vector3.new(spot.at.X, 0, spot.at.Y))
			spotter:SetAttribute("RestLook", Vector3.new(spot.look.X, 0, spot.look.Y))
		else
			spotter.Parent = nil
		end
	end
end

--[[
	The platform's spotters make way (user 2026-11-11: "Make sure the spotters cant get in the way of the celebrations
	... Make them move farther away"; 2026-11-12: "make sure any spotters or loaders are not in the way of entrances or
	celebrations"): for the next `seconds` they walk off, round the rack, to spots out of that moment's camera shots
	(client MeetSpotterAnimator), then come back to their places. `mode` "StateWalkOut": the State walk-out's shots (its
	own spots); nil: a celebration. A later call extends it; releaseSpotters or setting the spotters for the next lift
	(standSpotters) ends it.
]]
function LocalMeetVenue.clearSpotters(platform: Platform, seconds: number, mode: string?)
	local rack = platform.rack
	if rack == nil or not rack.Parent then
		return
	end
	local untilNow = Workspace:GetServerTimeNow() + math.max(0, seconds)
	local current = rack:GetAttribute(SPOTTERS_CLEAR_ATTRIBUTE)
	if typeof(current) ~= "number" or current < untilNow then
		rack:SetAttribute(SPOTTERS_CLEAR_ATTRIBUTE, untilNow)
	end
	rack:SetAttribute(SPOTTERS_MODE_ATTRIBUTE, mode)
end

-- The spotters come back to their places now (the lifter is at the bar: the lift needs them).
function LocalMeetVenue.releaseSpotters(platform: Platform)
	local rack = platform.rack
	if rack == nil then
		return
	end
	rack:SetAttribute(SPOTTERS_CLEAR_ATTRIBUTE, nil)
	rack:SetAttribute(SPOTTERS_MODE_ATTRIBUTE, nil)
end

-- The platform's coach, while a meet runs and they have one.
function LocalMeetVenue.coachFigure(platform: Platform): Model?
	local coach = platform.staff:FindFirstChild("Coach")
	return if coach and coach:IsA("Model") then coach else nil
end

-- What the platform's coach says; nil hides it.
function LocalMeetVenue.coachSays(platform: Platform, line: string?)
	MeetFigures.say(platform.coachLine, line)
end

return LocalMeetVenue
