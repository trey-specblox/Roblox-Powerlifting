--!strict
--[[
	LavaForge
	Client / World

	The Lava set's cutscene (LavaForgeConfig, GAME_DESIGN §40.3; the user's own scene, 2026-11-19 and 2026-12-23). The crate
	has just pulled your lifter in (UI/CrateBurst), and:

		TUNNEL   you fall backwards down a burning throat of rock, toward a light
		LEDGE    you land, scared, and look about; lightning makes you duck. The camera comes round from your face to over
		         your shoulder, and the volcano is there. It rumbles, everything goes still, and it erupts
		SCARED   your face: you back away, trip, and crawl from it with an arm up (user 2026-12-23: "show the user that
		         its a scary place or add more emotion")
		RIDE     the camera rides on the lava, out of the crater and down the mountain, straight at a tiny you. A giant's
		         feet slam down in between
		BLOCK    from low behind you: he stops it with his hands and it splits round the two of you. It dies away, he turns:
		         "Stay safe, kid."
		FORGE    close on his hands: lava out of the pool, a rock off the heap, a blow, another blow
		REVEAL   black and silent; then the last blow, and the piece hangs there glowing
		YOURS    it slams onto you, and the light pulls you out backwards (thrown out of the crate: UI/CrateBurst again)

	The same scene for every piece of the set: only what he forges is different (play's `slot`).

	Eight shots (SHOTS), each ONE long smooth move; a cut only where something hits or where two pictures match. Your lifter
	is in the middle of every shot they are in. Everything here is a copy only this player sees, 3,500 studs over the map.
	Display only: the piece was saved by the server before this starts. Whatever goes wrong, the player gets their screen,
	light and camera back.

	Every move is worked out from one clock (`t`). It runs on an evened-out frame time, so a slow frame never makes the
	picture jump, and leans gently onto the sound track. In Studio only, the Workspace attribute LavaForgeHold holds the
	clock at that second, to look at one moment.

	PERFORMANCE: about 110,000 triangles (the lava's one mesh, 20 times, and World/LavaWorld), two figures and a few hundred
	particles for 30 seconds, on the opener's screen only. All destroyed after.
]]

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local LavaForgeConfig = require(ConfigFolder:WaitForChild("LavaForgeConfig"))
local GearSkinConfig = require(ConfigFolder:WaitForChild("GearSkinConfig"))
local ArmReach = require(script.Parent:WaitForChild("ArmReach"))
local LavaWorld = require(script.Parent:WaitForChild("LavaWorld"))
local SceneFigure = require(script.Parent:WaitForChild("SceneFigure"))
local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))

local LavaForge = {}

local T = LavaForgeConfig.Times
local COLOURS = LavaForgeConfig.Colours
local S = LavaForgeConfig.Giant.scale
local HOLD = "LavaForgeHold"
-- How much of their brightness the lamps give, and the one on the giant. The place's light style is Soft, where a lamp lights
-- everything near it flat, and a script cannot change the style: the main light gives the shapes (Studio 2026-12-23).
local LAMPS, GIANT_LAMP = 0.12, 0.35
local SOUND_WAIT = 2 -- (the longest the dark lasts for a sound still on its way)
local DARK_SECONDS = 0.5
local CAMERA_NAME = "LavaForgeCamera"
local NO_SMOOTH = "CinemaSmoothOff"
local V, rad = Vector3.new, math.rad
-- (the forge's rocks were placed for a giant four times a lifter's size)
local G = S / 4
-- A smaller head than a lifter's own: the shoulders and arms are what is big about him (user 2026-12-23: "big buff guy, not
-- guy with large head").
local GIANT_HEAD = 0.74
local GIANT_AT = V(0, 0, -LavaForgeConfig.Giant.ahead)
-- How far he turns to face you, and where the lava pool and the rocks lie, seen from him then (ahead, and out to his sides).
local TURNED = 152
local FORGE_AHEAD, FORGE_OUT = 8.5, 10.6 * G
-- The tunnel, out of sight over the scene.
local TUNNEL = V(0, 1500, 0)
local TUNNEL_LONG = 300
local BAR = 0.085 -- (the film bars: this much of the screen, top and bottom)
local LIGHT_COLOUR = Color3.fromRGB(255, 176, 84)
local FRESH = Color3.fromRGB(255, 190, 62) -- (the forged piece's fire until it is yours)

-- The surge: how many of its one mesh, how far apart, and where he stops it (along LavaForgeConfig.Run).
local SURGES, SURGE_GAP = 17, 30

-- Which of the giant's own pieces each slot's forged piece is copied from, and where on the lifter it lands (above the hips).
local PIECES = {
	Belt = { "MuscleBelt" },
	KneeSleeves = { "LeftKneeSleeve", "RightKneeSleeve" },
	KneeWraps = { "LeftKneeSleeve", "RightKneeSleeve" },
	WristWraps = { "LeftWristWrap", "RightWristWrap" },
	Singlet = { "MuscleSinglet" },
} :: { [string]: { string } }
local LANDS = { Belt = 0.1, KneeSleeves = -1.9, KneeWraps = -1.9, WristWraps = -0.2, Singlet = 0.4 } :: { [string]: number }

local function ease(from: number, to: number, t: number): number
	local u = math.clamp((t - from) / math.max(to - from, 1e-3), 0, 1)
	return u * u * u * (u * (u * 6 - 15) + 10)
end

local function make(className: string, props: { [string]: any }): any
	local made = Instance.new(className)
	for key, value in pairs(props) do
		if key ~= "Parent" then
			(made :: any)[key] = value
		end
	end
	made.Parent = props.Parent
	return made
end

-- A smooth curve through `keys` (each { second, value, value ... }) at `t`: it never stops at a key, and is already moving at
-- the first and still moving at the last.
local function along(keys: { { any } }, t: number, k: number): any
	local i = 1
	while i < #keys - 1 and t > keys[i + 1][1] do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local before, after = keys[i - 1], keys[i + 2]
	local span = b[1] - a[1]
	local u = math.clamp((t - a[1]) / span, 0, 1)
	local p1, p2 = a[k], b[k]
	local m1 = if before then (p2 - before[k]) * (span / (b[1] - before[1])) else (p2 - p1)
	local m2 = if after then (after[k] - p1) * (span / (after[1] - a[1])) else (p2 - p1)
	local u2, u3 = u * u, u * u * u
	return p1 * (2 * u3 - 3 * u2 + 1) + m1 * (u3 - 2 * u2 + u) + p2 * (3 * u2 - 2 * u3) + m2 * (u3 - u2)
end

-- The way the lava runs, as points and how far along each is.
local RUN = LavaForgeConfig.Run
local FAR = { 0 }
for i = 2, #RUN do
	FAR[i] = FAR[i - 1] + (RUN[i] - RUN[i - 1]).Magnitude
end
local STOP = FAR[#RUN]
local ROAD: { { any } } = {}
for i, point in ipairs(RUN) do
	ROAD[i] = { FAR[i], point }
end

-- Where a mass of lava `far` along is, which way it goes, and how big it is. Past him it goes off to `side` and down.
local function surgeAt(far: number, side: number): (Vector3, Vector3, number)
	if far <= STOP then
		local at = along(ROAD, far, 2)
		local ahead = along(ROAD, math.min(far + 6, STOP), 2) - along(ROAD, math.max(far - 6, 0), 2)
		return at, ahead, 0.55 + 0.33 * ease(60, STOP - 60, far)
	end
	local past = far - STOP
	local out = ease(0, 62, past)
	local at = RUN[#RUN] + V(side * 43 * out, 3 * math.sin(math.min(past / 40, 1) * math.pi) - 26 * ease(56, 150, past), past * (0.12 + 0.6 * out))
	return at, V(side * (1 - out) * 1.3, 0, 0.5 + out), 0.88 - 0.26 * out
end

-- ---------------------------------------------------------------- the light and sky
local LIGHT = {
	ClockTime = 0, GeographicLatitude = 0, Brightness = 6, ExposureCompensation = 0.35, Ambient = Color3.fromRGB(90, 78, 99),
	OutdoorAmbient = Color3.fromRGB(102, 85, 112), FogEnd = 100000, GlobalShadows = true,
	EnvironmentDiffuseScale = 0.2, EnvironmentSpecularScale = 0.2, ColorShift_Top = Color3.new(0, 0, 0), ColorShift_Bottom = Color3.new(0, 0, 0),
} :: { [string]: any }

-- `glow.exposure` = how bright the picture is, `glow.tilt` = how far the main light leans over, both read each frame.
local function changeLight(glow: { exposure: number, tilt: number }): () -> ()
	local was: { [string]: any } = {}
	local away: { Instance } = {}
	local ours: { Instance } = {}
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Sky") or child:IsA("Atmosphere") or child:IsA("ColorCorrectionEffect") or child:IsA("SunRaysEffect")
			or child:IsA("DepthOfFieldEffect") then
			table.insert(away, child)
			child.Parent = nil
		end
	end
	table.insert(ours, make("Sky", { Name = "LavaForgeSky", StarCount = 0, CelestialBodiesShown = false, Parent = Lighting }))
	table.insert(ours, make("Atmosphere", { Name = "LavaForgeAir", Density = 0.27, Offset = 0.2, Color = COLOURS.Haze,
		Decay = Color3.fromRGB(60, 22, 40), Glare = 0, Haze = 1.2, Parent = Lighting }))
	table.insert(ours, make("ColorCorrectionEffect", { Name = "LavaForgeGrade", Contrast = 0.08, Saturation = 0.08,
		TintColor = Color3.fromRGB(255, 240, 228), Parent = Lighting }))
	for key in pairs(LIGHT) do
		was[key] = (Lighting :: any)[key]
	end
	-- (each frame: the place's own day clock may write over it)
	local hold = RunService.PreRender:Connect(function()
		for key, value in pairs(LIGHT) do
			(Lighting :: any)[key] = value
		end
		Lighting.ExposureCompensation = glow.exposure
		Lighting.GeographicLatitude = glow.tilt
	end)
	return function()
		hold:Disconnect()
		for _, one in ipairs(ours) do
			one:Destroy()
		end
		for key, value in pairs(was) do
			(Lighting :: any)[key] = value
		end
		for _, one in ipairs(away) do
			one.Parent = Lighting
		end
	end
end

-- Whether the scene can play here now (its models are uploaded and the giant is made).
function LavaForge.ready(): boolean
	local giant = ReplicatedStorage:FindFirstChild(LavaForgeConfig.GiantName)
	return ReplicatedStorage:FindFirstChild(LavaForgeConfig.ModelsName) ~= nil and giant ~= nil and giant:IsA("Model")
		and giant:FindFirstChild("HumanoidRootPart") ~= nil and giant:FindFirstChild("MuscleBelt", true) ~= nil and SceneFigure.isDressed(giant)
end

-- Fetches the sounds, the models and the lava's picture, so the scene never sits in the dark waiting for them (a first
-- opening waited 12 s, Studio 2026-12-23). Called as a Legendary's crate starts to open, once the crate's own animation is
-- here (they share one queue); the first call only. Never yields.
local fetched = false
function LavaForge.fetch()
	local models = ReplicatedStorage:FindFirstChild(LavaForgeConfig.ModelsName)
	if fetched or models == nil then
		return
	end
	fetched = true
	-- (a silent Sound in the game loads by itself, out of that queue; it stays, so its track does)
	for _, id in ipairs({ LavaForgeConfig.CrateTrack, LavaForgeConfig.Track, LavaForgeConfig.OutTrack }) do
		if id ~= "" then
			make("Sound", { Name = "LavaForgeEarly", SoundId = id, Volume = 0, Parent = game:GetService("SoundService") })
		end
	end
	local wanted: { Instance } = { models }
	local giant = ReplicatedStorage:FindFirstChild(LavaForgeConfig.GiantName) -- (may still be dressing)
	local lava = giant and giant:FindFirstChild(GearSkinConfig.AppearanceName, true)
	if lava then
		table.insert(wanted, lava)
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(wanted)
		end)
	end)
end

-- Whether this character really wears a Lava piece in `slot` now, and can be seen in it.
function LavaForge.wears(character: Model, slot: string): boolean
	local part = character:FindFirstChild((PIECES[slot] or PIECES.Belt)[1], true)
	return part ~= nil and CollectionService:HasTag(part, GearSkinConfig.Tag) and SceneFigure.isDressed(character)
end

-- ---------------------------------------------------------------- the shots
-- Each: when it starts, and where the camera is at `t`: its eye, what it looks at, its lens, how far it is rolled over.

-- Where the falling lifter is in the tunnel.
local function fallen(t: number): Vector3
	local u = math.clamp(t / T.Arrive, 0, 1.1)
	return TUNNEL + V(1.6 * math.sin(t * 2.1), 0.9 * math.sin(t * 1.6 + 1), -18 - 238 * (0.4 * u + 0.6 * u * u))
end

-- The ride: how far behind the lava's front the camera is, how high over it, and its lens.
local RIDE = {
	{ 12.2, 52, 32, 62 },
	{ 13.1, 80, 34, 64 },
	{ 14.2, 72, 27, 60 },
	{ 15.1, 42, 20, 44 },
	{ 15.65, 27, 17, 36 },
} :: { { any } }
local BEHIND = {
	{ 15.65, V(6.2, 1.4, 9.6), V(-4.5, 12.5, -27), 64 },
	{ 16.7, V(6.0, 1.7, 10.8), V(-4.5, 13, -27), 64 },
	{ 19.3, V(3.2, 3.4, 13.2), V(-2.5, 13, -26), 61 },
	-- (from a little to the right as he turns: from the middle the volcano's smoke sits on his head like a hat)
	{ 21.1, V(5.0, 5.0, 12.4), V(-0.5, 15, -25), 54 },
	{ 22.3, V(6.6, 5.9, 11.0), V(0.4, 16.5, -25), 47 },
	{ 24.1, V(7.0, 6.2, 10.2), V(0.6, 16.8, -25), 44 },
} :: { { any } }
-- (seen from him, turned to you: right, up, and minus ahead)
local HANDS = {
	{ 24.1, V(-9, 17, -21), V(4, 7.5, -8), 52 },
	{ 25.1, V(-7, 17, -20), V(1.2, 11.5, -9), 50 },
	{ 26, V(-5, 16.5, -18), V(0, 14, -9), 48 },
	{ 27.95, V(-2.6, 15.8, -14.5), V(0, 14, -9), 44 },
} :: { { any } }

-- `giant` = his frame on the ground, turned; `piece` = where the forged piece is; `hero` = where your lifter's middle is, and
-- `back` = how far they have backed away.
type Seen = { giant: CFrame, piece: Vector3, hero: Vector3, back: number }

local SHOTS: { { from: number, view: (t: number, seen: Seen) -> (Vector3, Vector3, number, number) } } = {
	{ from = 0, view = function(t: number)
		local at = fallen(t)
		local eye = V(0, at.Y * 0.5 + TUNNEL.Y * 0.5, at.Z) + V(-0.8, 1.6, 8.2 + 2.6 * ease(0.8, T.Arrive, t))
		return eye, at + V(0, 0.4, 0), 62 + 8 * ease(0.6, T.Arrive, t), 11 * math.sin(t * 1.7 - 0.6)
	end },
	{ from = T.Arrive, view = function(t: number)
		local round = ease(T.Feet + 0.5, T.Hush - 0.4, t)
		local back = ease(T.Erupt, T.Scared + 1, t)
		local turn = rad(150 - 137 * round)
		local out = V(math.sin(turn), 0, math.cos(turn))
		local eye = out * (8.0 - 0.8 * ease(T.Arrive, T.Feet + 1.6, t) + 4.6 * round + 1.6 * back) + V(0, 1.9 + 3.4 * round, 0)
		return eye, -out * (6 * round) + V(0, 2.9 + 6.0 * round + 1.4 * back, 0), 54 + 4 * round + 9 * back, 0
	end },
	{ from = T.Scared, view = function(t: number, seen: Seen)
		-- (low in front of you, closing in as you go down)
		local near, down = ease(T.Scared - 0.6, T.Ride + 0.5, t), ease(T.Trip - 0.3, T.Down + 0.3, t)
		return V(-2.0 + 0.5 * near, 3.0 - 1.4 * down, -6.0 + 0.7 * near + 0.75 * seen.back), V(0, 3.75 - 1.55 * down, seen.back), 48, 0
	end },
	{ from = T.Ride, view = function(t: number)
		local front = along(LavaForgeConfig.Front :: any, t, 2)
		local eye = along(ROAD, math.max(0, front - along(RIDE, t, 2)), 2) + V(0, along(RIDE, t, 3), 0)
		-- (from the lava tearing down ahead to where it is going: you, and then who lands there)
		local ahead = along(ROAD, math.min(front + 15, STOP), 2)
		local at = ahead:Lerp(V(0, 5 + 7 * ease(T.Boot - 0.5, T.Boot + 0.1, t), 0), 0.5 + 0.5 * ease(T.Ride + 0.6, T.Boot - 0.3, t))
		return eye, at, along(RIDE, t, 4), 5 * math.sin((t - T.Ride) * 1.5) * (1 - ease(T.Boot - 0.8, T.Boot, t))
	end },
	{ from = T.Block, view = function(t: number)
		return along(BEHIND, t, 2), along(BEHIND, t, 3), along(BEHIND, t, 4), 0
	end },
	{ from = T.Forge, view = function(t: number, seen: Seen)
		return seen.giant * along(HANDS, t, 2), seen.giant * along(HANDS, t, 3), along(HANDS, t, 4), 0
	end },
	{ from = T.Reveal, view = function(t: number, seen: Seen)
		local u = (t - T.Reveal) / (T.Give - T.Reveal)
		local turn = rad(26 - 46 * (u * (1.35 - 0.35 * u)))
		local way = seen.giant:VectorToWorldSpace(V(math.sin(turn), 0, -math.cos(turn)))
		-- (a little from above, closing in: the hands it lies on, and who holds it, are always in the picture)
		return seen.piece + way * (20 - 3.2 * u) + V(0, 3.6 - 1.8 * u, 0), seen.piece + V(0, 0.6, 0), 42, 0
	end },
	{ from = T.Give, view = function(t: number, seen: Seen)
		local gone = math.max(0, seen.hero.Z)
		local near = ease(T.Give, T.Pull, t)
		return V(-1.5 + 0.5 * near, 3.3, -7.8 + 0.8 * near + gone * 0.72), V(0, 2.9 + seen.hero.Y * 0.8, gone), 52 + gone * 0.45, 0
	end },
}

-- Your lifter's own part: what they do (blended over standing), and what their face does, from each second on.
local POSES = {
	-- (ducked, arms over the head)
	Duck = SceneFigure.pose({ ["*Shoulder"] = { 128, 0, 8 }, ["*Elbow"] = { 104 }, Waist = { -16 }, Neck = { -18 } }),
	-- (rooted: hands half up in front, leaning away)
	Frozen = SceneFigure.pose({ ["*Shoulder"] = { 48, 0, 16 }, ["*Elbow"] = { 74 }, Waist = { 9 }, Neck = { 6 } }),
	-- (arms thrown out as the feet go)
	Falling = SceneFigure.pose({ ["*Shoulder"] = { 84, 0, 58 }, ["*Elbow"] = { 16 }, Waist = { 14 }, Neck = { -6 } }),
	-- (on the floor, leaning back on both hands)
	Sit = SceneFigure.pose({ Root = { 0 }, LeftHip = { 88, 0, -9 }, LeftKnee = { -84 }, LeftAnkle = { 6 }, RightHip = { 74, 0, 12 }, RightKnee = { -38 }, RightAnkle = { -6 },
		["*Shoulder"] = { -46, 0, 24 }, ["*Elbow"] = { 10 }, ["*Wrist"] = { 40 }, Waist = { -4 }, Neck = { -4 } }),
	Shield = SceneFigure.pose({ RightShoulder = { 104, 0, -6 }, RightElbow = { 86 }, RightWrist = { 0 } }),
	-- (both hands on the new piece, looking down at it)
	Touch = SceneFigure.pose({ ["*Shoulder"] = { 26, 0, 4 }, ["*Elbow"] = { 82, 0, 0 }, Neck = { -24 }, Waist = { -4 } }),
	Fist = SceneFigure.pose({ RightShoulder = { 166, 0, 14 }, RightElbow = { 22 }, LeftShoulder = { 24, 0, -16 }, LeftElbow = { 96 }, Neck = { 14 }, Waist = { 5 } }),
}
local FACES = { { 0, "scream" }, { T.Feet, "wince" }, { T.Feet + 0.7, "worried" }, { T.Thunder, "wince" }, { T.Thunder + 0.6, "worried" }, { T.Erupt, "gasp" },
	{ T.Trip - 0.1, "scream" }, { T.Down, "wince" }, { T.Down + 0.3, "scream" }, { T.Boot, "wince" }, { T.Hit + 1.6, "worried" }, { T.Dies, "gasp" }, { T.Line + 0.9, "calm" },
	{ T.Give, "gasp" }, { T.On, "wince" }, { T.On + 0.45, "joy" }, { T.Pull, "scream" } } :: { { any } }

--[[
	Plays the scene. `character` = the player's own lifter; `slot` = the piece's slot. `dressed()` = the character once it
	wears the new piece, or nil while it doesn't (asked for from the reveal on). `started()` = called once the lifter has
	been copied, so their real clothes may change. `from` = the light that
	fills the screen now, which goes dark (nil: the game is on it, and fades to black). Yields until the screen is full of the
	last light; the caller then calls the function it returns, once its own picture is ready behind it, to fade that light away.
]]
function LavaForge.play(character: Model, slot: string, dressed: () -> Model?, started: (() -> ())?, from: Color3?): () -> ()
	local gui = make("ScreenGui", { Name = "LavaForge", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 60,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	local cover = make("Frame", { Name = "Cover", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0,
		ZIndex = 5, Parent = gui })
	UIStyle.toTheGlass(cover)
	if from then
		cover.BackgroundColor3 = from
	else
		cover.BackgroundTransparency = 1
	end
	TweenService:Create(cover, TweenInfo.new(DARK_SECONDS), { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0 }):Play()
	for _, top in ipairs({ true, false }) do
		-- (160 past the edge: a phone's safe area starts below the top of the glass)
		make("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0.5, if top then 0 else 1), Position = UDim2.new(0.5, 0, if top then 0 else 1, if top then -160 else 160),
			Size = UDim2.new(1.2, 0, BAR, 160), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 3, Parent = gui })
	end
	local function words(name: string, y: number, height: number, colour: Color3): TextLabel
		local label = make("TextLabel", { Name = name, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, y), Size = UDim2.fromScale(0.9, height), FontFace = UIStyle.heading(), TextScaled = true,
			TextColor3 = colour, Text = "", TextTransparency = 1, ZIndex = 4, Parent = gui })
		make("UIStroke", { Color = Color3.fromRGB(24, 8, 4), Thickness = 3, Transparency = 1, Parent = label })
		return label
	end
	local line = words("Line", 0.85, 0.07, Color3.new(1, 1, 1))
	local word = words("Word", 0.19, 0.13, Color3.fromRGB(255, 190, 70))
	line.Text = LavaForgeConfig.Line
	local function showWords(label: TextLabel, seen: number)
		label.TextTransparency = 1 - seen
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = 1 - seen
		end
	end

	local folder = make("Folder", { Name = "LavaForge", Parent = Workspace })
	local camera = Workspace.CurrentCamera
	local place = CFrame.new(LavaForgeConfig.Place)
	local lightBack: (() -> ())? = nil
	local stepping: RBXScriptConnection? = nil
	local wasSmooth, wasLens = camera:GetAttribute(NO_SMOOTH), camera.FieldOfView
	local function cleanUp()
		RunService:UnbindFromRenderStep(CAMERA_NAME)
		if stepping then
			stepping:Disconnect()
		end
		if lightBack then
			lightBack()
			lightBack = nil
		end
		local soft = camera:FindFirstChild("LavaForgeSoft")
		if soft then
			soft:Destroy()
		end
		folder:Destroy()
		camera.FieldOfView = wasLens
		camera:SetAttribute(NO_SMOOTH, wasSmooth)
	end

	local ok, problem = pcall(function()
		local quietFrom = os.clock()
		task.wait(DARK_SECONDS)
		local glow = { exposure = 0.3, tilt = 0 }
		lightBack = changeLight(glow) -- (behind the black: it is right before anything is seen)
		local track: Sound? = if LavaForgeConfig.Track ~= "" then make("Sound", { Name = "Track", SoundId = LavaForgeConfig.Track, Volume = 1, Parent = gui })
			else nil
		local models = ReplicatedStorage:FindFirstChild(LavaForgeConfig.ModelsName) :: Instance
		local function model(name: string, at: Vector3, material: Enum.Material, colour: Color3): MeshPart
			local part = (models:FindFirstChild(name) :: MeshPart):Clone()
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			part.Material, part.Color = material, colour
			part.CFrame = place * CFrame.new(at)
			part.Parent = folder
			return part
		end
		-- (the surge and the tunnel wear the very lava the giant's gear is made of, a copy of that glowing picture: the same mesh
		--  layout, art/scripts/build_lava_forge_01.py)
		local lava = (ReplicatedStorage:FindFirstChild(LavaForgeConfig.GiantName) :: Instance):FindFirstChild(GearSkinConfig.AppearanceName, true)
		local function molten(part: MeshPart, strength: number): MeshPart
			if lava then
				part.Material, part.Color = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1)
				local look = lava:Clone() :: any
				look.EmissiveStrength = strength
				look.Parent = part
			end
			return part
		end
		local function block(name: string, size: Vector3, at: CFrame, props: { [string]: any }?): Part
			local part = make("Part", { Name = name, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
				Size = size, CFrame = place * at })
			for key, value in pairs(props or {}) do
				(part :: any)[key] = value
			end
			part.Parent = folder
			return part
		end
		local centres = LavaForgeConfig.Centres
		model("Volcano_Rock", centres.Volcano_Rock, Enum.Material.Basalt, COLOURS.Painted)
		local rivers = model("Volcano_Lava", centres.Volcano_Lava, Enum.Material.Neon, COLOURS.River)
		model("Ledge_Columns", centres.Ledge_Columns, Enum.Material.Basalt, COLOURS.Painted)
		model("Ridge_Far", centres.Ridge_Far, Enum.Material.Basalt, COLOURS.Painted)
		-- (the cliff the ledge stands out from, seen when the camera looks back at you)
		local cliff = model("Ledge_Columns", V(0, 0, 138), Enum.Material.Basalt, COLOURS.Painted)
		cliff.Size *= 2.3
		cliff.CFrame = place * CFrame.new(0, 26 - cliff.Size.Y / 2, 138) * CFrame.Angles(0, 0.5, 0)
		local moveWorld = LavaWorld.build({ folder = folder, place = place, models = models, molten = molten })
		-- The sky: smoke over a red horizon, on walls all the way round.
		for turn = 0, 11 do
			local far = block("Sky", V(520, 1200, 1), CFrame.new(0, 0, -100) * CFrame.Angles(0, turn * rad(30), 0) * CFrame.new(0, 540, -940) * CFrame.Angles(0, math.pi, 0),
				{ Transparency = 1 })
			local picture = make("SurfaceGui", { Name = "Smoke", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
				CanvasSize = Vector2.new(200, 480), LightInfluence = 0, Brightness = 1.8, MaxDistance = 0, Parent = far })
			local air = make("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), Parent = picture })
			make("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 13, 30)),
				ColorSequenceKeypoint.new(0.42, Color3.fromRGB(44, 25, 56)), ColorSequenceKeypoint.new(0.68, Color3.fromRGB(104, 36, 58)),
				ColorSequenceKeypoint.new(0.86, Color3.fromRGB(206, 78, 52)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 152, 84)) }), Parent = air })
		end
		-- The tunnel, and the light at its end.
		local tunnel = molten(model("Tunnel_Rock", TUNNEL + V(0, 0, -TUNNEL_LONG / 2), Enum.Material.Basalt, COLOURS.Ledge), 2.2)
		local exit = block("Exit", V(46, 46, 2), CFrame.new(TUNNEL + V(0, 0, -TUNNEL_LONG + 4)), { Material = Enum.Material.Neon, Color = LIGHT_COLOUR })
		-- The way back out: a light behind you at the end.
		local way = block("WayOut", V(1, 1, 1), CFrame.new(0, 9, 44), { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 206, 140), Transparency = 1 })

		-- The surge, and the jet it falls out of.
		local surge, jet = {}, {}
		local surgeSize = Vector3.one
		for i = 1, SURGES + 3 do
			local part = molten(model("Surge_Lava", V(0, -300, 0), Enum.Material.CrackedLava, COLOURS.Lava), 3)
			surgeSize = part.Size
			if i <= SURGES then
				table.insert(surge, { part = part, side = if i % 2 == 0 then 1 else -1, spin = i * 2.4 })
			else
				table.insert(jet, part)
			end
		end
		-- What it leaves on the ledge in front of him: a hollow rock with lava still in it, and loose rock.
		local bowl = model("Boulder_Rock", V(0, -200, 0), Enum.Material.Basalt, COLOURS.Rock)
		bowl.Size *= V(3.6, 3.4, 3.6) * G
		local pool = model("Boulder_Rock", V(0, -200, 0), Enum.Material.Neon, COLOURS.River)
		pool.Size *= V(2.5, 1.5, 2.5) * G
		local heap = model("Boulder_Rock", V(0, -200, 0), Enum.Material.Basalt, COLOURS.Rock)
		heap.Size *= V(3.2, 2.6, 3.4) * G
		local blob = model("Boulder_Rock", V(0, -200, 0), Enum.Material.Neon, COLOURS.Lava)
		blob.Size *= 1.5 * G
		local rock = model("Boulder_Rock", V(0, -200, 0), Enum.Material.Basalt, COLOURS.Rock)
		rock.Size *= 1.7 * G
		local bombs = {}
		for i = 1, 12 do
			local bomb = model("Boulder_Rock", V(0, -200, 0), if i % 3 == 0 then Enum.Material.Neon else Enum.Material.Basalt,
				if i % 3 == 0 then COLOURS.Lava else COLOURS.Rock)
			bomb.Size *= 4 + i % 4 * 2
			local a0 = make("Attachment", { Position = V(0, bomb.Size.Y * 0.3, 0), Parent = bomb })
			local a1 = make("Attachment", { Position = V(0, -bomb.Size.Y * 0.3, 0), Parent = bomb })
			make("Trail", { Attachment0 = a0, Attachment1 = a1, Lifetime = 0.9, LightEmission = 1, Color = ColorSequence.new(COLOURS.Lava,
				Color3.fromRGB(90, 24, 10)), Transparency = NumberSequence.new(0.2, 1), Parent = bomb })
			local angle = (i - 6.5) / 5
			table.insert(bombs, { part = bomb, side = math.sin(angle) * 250, up = 120 + i * 37 % 70, near = 90 + i * 53 % 190, late = i * 0.13 % 0.9 })
		end

		-- The two figures.
		-- (just spawned or just changed, a lifter is out of sight for a moment: never copied half dressed)
		local giantFrom = ReplicatedStorage:FindFirstChild(LavaForgeConfig.GiantName) :: Model
		SceneFigure.waitDressed({ character }, 4)
		local hero = SceneFigure.copy(character, 1, folder)
		SceneFigure.show(hero.model) -- (the real one may be hidden: the crate has just swallowed it)
		if started then
			started()
		end
		local heroRoot, heroHip = SceneFigure.rootHeight(hero), SceneFigure.hipHeight(hero)
		-- (the same lifter in the new piece, made ready out of sight, so the change never shows an unfinished one)
		local heroAfter: SceneFigure.Figure? = nil
		local asked = false
		local giant = SceneFigure.copy(giantFrom, S, folder, GIANT_HEAD)
		local giantRoot = SceneFigure.rootHeight(giant)
		giant.root.CFrame = place * CFrame.new(0, 400, 0)
		local giantLooks: { any } = {} -- (what he wears himself: it goes dark behind the new piece)
		for _, part in ipairs(giant.model:GetDescendants()) do
			if part:IsA("BasePart") and CollectionService:HasTag(part, GearSkinConfig.Tag) then
				local look = part:FindFirstChildOfClass("SurfaceAppearance")
				if look then
					look.EmissiveStrength = 1.5
					table.insert(giantLooks, look)
					CollectionService:RemoveTag(part, GearSkinConfig.Tag) -- (GearGlow lets it breathe: here the scene lights it)
				end
			end
		end

		-- The forged piece: a copy of the giant's own, laid flat over his hands, then shrunk to the lifter.
		local forged = make("Model", { Name = "Forged" })
		for _, name in ipairs(PIECES[slot] or PIECES.Belt) do
			local worn = giant.model:FindFirstChild(name, true)
			if worn and worn:IsA("BasePart") then
				local copy = worn:Clone()
				for _, d in ipairs(copy:GetDescendants()) do
					if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") then
						d:Destroy()
					end
				end
				copy.Anchored = true
				copy.Parent = forged
			end
		end
		local parts = forged:GetChildren()
		if #parts == 2 then
			for i, part in ipairs(parts) do
				(part :: BasePart).CFrame = CFrame.new((i - 1.5) * (part :: BasePart).Size.X * 1.25, 0, 0)
			end
		elseif parts[1] then
			(parts[1] :: BasePart).CFrame = CFrame.new()
		end
		forged.WorldPivot = CFrame.new()
		local widest = 0.1
		local looks: { any } = {}
		-- (fresh from the forge: solid gold at first, then a thin gold edge until it is yours. He wears the same lava, and the new
		-- piece was lost in front of his own, user 2026-12-30: "its too anti clamatic". The lava's picture is red whatever its tint)
		local fresh: Highlight = make("Highlight", { Name = "Fresh", Adornee = forged, DepthMode = Enum.HighlightDepthMode.Occluded, FillColor = FRESH,
			OutlineColor = Color3.fromRGB(255, 226, 130), FillTransparency = 1, OutlineTransparency = 1, Parent = forged })
		for _, part in ipairs(parts) do
			widest = math.max(widest, (part :: BasePart).Size.X, (part :: BasePart).Size.Y)
			local look = part:FindFirstChildOfClass("SurfaceAppearance")
			if look then
				table.insert(looks, look)
			end
		end
		-- (never so big that it hides him or his hands: no wider than 5.6 studs, 8.5 the flat belt, and no taller than 4, the singlet 6.4)
		local tallest = (parts[1] :: BasePart).Size.Y
		local forgedSize = math.min(1, (if slot == "Belt" then 8.5 else 5.6) / widest, (if slot == "Singlet" then 6.4 else 4) / tallest)
		-- HE HOLDS IT (user 2026-12-30: "for some reason has the belt floating"): it lies on his two open palms, which are under its
		-- two sides. `carry` = how far out each hand is, `lift` = from the middle of a hand to the middle of the piece.
		local carry, lift = 0.55 * S, 0.75 * S
		do
			local first, second = parts[1] :: BasePart?, parts[2] :: BasePart?
			local palmPart = giant.model:FindFirstChild("RightHand")
			local thick = if palmPart and palmPart:IsA("BasePart") then math.min(palmPart.Size.X, palmPart.Size.Y, palmPart.Size.Z) / 2 else 0.15 * S
			if first then
				carry = if second then 0.625 * first.Size.X * forgedSize elseif slot == "Singlet" then first.Size.X * forgedSize * 0.25 else first.Size.X * forgedSize * 0.44
				lift = thick + first.Size.Y * forgedSize / 2 - 0.04 * S
			end
		end

		-- Sparks, splashes, embers, smoke.
		local function emitter(at: Vector3, props: { [string]: any }): ParticleEmitter
			local spot = block("Spot", props.Box or V(1, 1, 1), CFrame.new(at), { Transparency = 1 })
			props.Box = nil
			local e: ParticleEmitter = make("ParticleEmitter", { Texture = "rbxasset://textures/particles/sparkles_main.dds", LightEmission = 1, Enabled = false,
				Color = ColorSequence.new(Color3.fromRGB(255, 200, 90), Color3.fromRGB(255, 70, 10)) })
			for key, value in pairs(props) do
				(e :: any)[key] = value
			end
			e.Parent = spot
			return e
		end
		local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
		local embers = emitter(V(0, -4, -14), { Box = V(70, 1, 60), Rate = 34, Lifetime = NumberRange.new(3, 6), Speed = NumberRange.new(3, 7),
			Size = NumberSequence.new(0.22, 0), SpreadAngle = Vector2.new(30, 30), EmissionDirection = Enum.NormalId.Top })
		-- (they rush past as you fall)
		local rushing = emitter(TUNNEL + V(0, 0, -90), { Box = V(22, 22, 2), Rate = 130, Lifetime = NumberRange.new(0.7, 1.1), Speed = NumberRange.new(60, 130),
			Size = NumberSequence.new(0.5, 0.1), SpreadAngle = Vector2.new(2, 2), EmissionDirection = Enum.NormalId.Back,
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(2.4) })
		local fountain = emitter(V(0, 182, -428), { Box = V(40, 4, 40), Rate = 110, Lifetime = NumberRange.new(2, 3.4), Speed = NumberRange.new(110, 200),
			Size = NumberSequence.new(16, 3), SpreadAngle = Vector2.new(26, 26), Acceleration = V(0, -60, 0) })
		-- (the front of the surge throws sparks ahead of it)
		local spray = emitter(V(0, -300, 0), { Box = V(34, 10, 8), Rate = 120, Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(14, 40),
			Size = NumberSequence.new(1.6, 0.2), SpreadAngle = Vector2.new(50, 50), Acceleration = V(0, -50, 0), EmissionDirection = Enum.NormalId.Top })
		local splashes = {}
		for _, side in ipairs({ -1, 1 }) do
			table.insert(splashes, emitter(V(side * 9, 15, -30), { Box = V(6, 22, 2), Rate = 170, Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(28, 56),
				Size = NumberSequence.new(1.7, 0.2), SpreadAngle = Vector2.new(24, 40), Acceleration = V(0, -60, 0),
				EmissionDirection = if side < 0 then Enum.NormalId.Left else Enum.NormalId.Right }))
		end
		local dust = emitter(V(0, 0.5, -24), { Box = V(12, 1, 10), Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(24, 46), Size = NumberSequence.new(4, 10),
			Texture = SMOKE, LightEmission = 0.1, Color = ColorSequence.new(Color3.fromRGB(120, 92, 82)),
			Transparency = NumberSequence.new(0.35, 1), SpreadAngle = Vector2.new(180, 4), Drag = 3 })
		local puff = emitter(V(0, 0.3, 0), { Box = V(2, 0.4, 2), Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(6, 13), Size = NumberSequence.new(1, 2.8),
			Texture = SMOKE, LightEmission = 0.1, Color = ColorSequence.new(Color3.fromRGB(120, 92, 82)),
			Transparency = NumberSequence.new(0.45, 1), SpreadAngle = Vector2.new(180, 6), Drag = 3 })
		local sparks = emitter(V(0, 12, -14), { Lifetime = NumberRange.new(0.4, 1.1), Speed = NumberRange.new(18, 46), Size = NumberSequence.new(0.7, 0),
			SpreadAngle = Vector2.new(180, 180), Acceleration = V(0, -40, 0) })
		-- (round your waist as it lands)
		local burst = emitter(V(0, 3, 0), { Box = V(1.5, 1, 1.5), Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(9, 22), Size = NumberSequence.new(0.5, 0),
			SpreadAngle = Vector2.new(180, 25), Drag = 2, Acceleration = V(0, 6, 0) })

		-- Lights: the lava's glow ahead, a soft one behind the camera so the lifter can be read, and the forge's own.
		local function light(at: Vector3, colour: Color3, brightness: number, range: number): (Part, PointLight)
			local spot = block("LightSpot", V(1, 1, 1), CFrame.new(at), { Transparency = 1 })
			return spot, make("PointLight", { Color = colour, Brightness = brightness * LAMPS, Range = range, Shadows = false, Parent = spot })
		end
		light(V(-7, 12, 14), Color3.fromRGB(255, 226, 205), 1.5, 44)
		local _, heat = light(V(0, 10, -40), COLOURS.Glow, 2.5, 60)
		local fallSpot = light(TUNNEL, COLOURS.Glow, 3, 34)
		-- (two that run in front of the surge)
		local surgeSpots, surgeLights = {}, {}
		for _, side in ipairs({ -1, 1 }) do
			local spot, shine = light(V(0, -300, 0), COLOURS.Glow, 0, 60)
			table.insert(surgeSpots, { spot = spot, side = side })
			table.insert(surgeLights, shine)
		end
		local forgeSpot, forgeLight = light(V(0, 12, -13), COLOURS.Glow, 0, 40)
		-- (only the piece is sharp while he holds it up)
		local soft = make("DepthOfFieldEffect", { Name = "LavaForgeSoft", FarIntensity = 0, NearIntensity = 0, FocusDistance = 17, InFocusRadius = 8, Parent = camera })

		-- (its sound is on its way since the crate: a slow connection gets the picture first, and the sound joins in)
		local soundBy = os.clock() + SOUND_WAIT
		while track and not track.IsLoaded and os.clock() < soundBy do
			task.wait()
		end

		-- What happens once, on its moment.
		local shake, flash = 0, 0
		local wearing = false
		local events = {
			{ 0, function()
				rushing.Enabled = true
				if track then
					track:Play()
				end
			end },
			{ T.Arrive, function()
				rushing.Enabled = false
				embers.Enabled = true
			end },
			{ T.Feet, function()
				puff:Emit(26)
				shake = 0.35
			end },
			{ T.Hush, function()
				embers.TimeScale = 0.15 -- (the air itself stops)
			end },
			{ T.Erupt, function()
				embers.TimeScale = 1
				fountain.Enabled, spray.Enabled = true, true
				fountain:Emit(60)
				shake, flash = 0.9, 1
			end },
			{ T.Down, function()
				(puff.Parent :: BasePart).CFrame = place * CFrame.new(0, 0.3, 2)
				puff:Emit(20)
				shake = 0.4
			end },
			{ T.Ride + 0.2, function()
				fountain.Enabled = false -- (behind the camera from here)
			end },
			{ T.Boot, function()
				dust:Emit(90)
				shake = 1
			end },
			{ T.Hit, function()
				shake = 1.1
				;(sparks.Parent :: BasePart).CFrame = place * CFrame.new(0, 17, -31)
				sparks:Emit(120)
				for _, e in ipairs(splashes) do
					e.Enabled = true
				end
			end },
			{ T.Dies, function()
				spray.Enabled, fountain.Enabled = false, false
				for _, e in ipairs(splashes) do
					e.Enabled = false
				end
			end },
			{ T.GrabAt, function()
				sparks:Emit(40)
			end },
		} :: { { any } }
		for i, at in ipairs(T.Smashes) do
			table.insert(events, { at, function()
				sparks:Emit(80 + 40 * i)
				shake, flash = 0.35 + 0.15 * i, 1
			end })
		end
		table.insert(events, { T.Reveal, function()
			forged.Parent = folder
			SceneFigure.openHands(giant, true)
			sparks:Emit(140)
			shake = 0.5
		end })
		table.insert(events, { T.On, function()
			local after = heroAfter
			if after then
				after.root.CFrame = hero.root.CFrame
				hero.model:Destroy()
				hero = after
			end
			forged.Parent = nil
			burst:Emit(90)
			shake, flash = 0.5, 1
			wearing = true
		end })
		local nextEvent = 1

		-- The clock starts after the dark, and never before the figures' clothes can be drawn.
		while os.clock() - quietFrom < 0.9 + DARK_SECONDS do
			task.wait()
		end
		camera:SetAttribute(NO_SMOOTH, true)
		local t = 0
		local beat = 1 / 60 -- (the frame time, evened out)
		local joined = false -- (whether the sound has been heard yet)
		local handAt: { [string]: Vector3 } = { Left = Vector3.zero, Right = Vector3.zero }
		local seen: Seen = { giant = CFrame.identity, piece = Vector3.zero, hero = Vector3.zero, back = 0 }
		local nowhere = place * CFrame.new(0, -300, 0)

		-- (after the figures' joints are read, before the frame is drawn)
		stepping = RunService.PreSimulation:Connect(function(dt: number)
			local held = if RunService:IsStudio() then Workspace:GetAttribute(HOLD) else nil
			if typeof(held) == "number" then
				t = held
			else
				beat += (math.min(dt, 1 / 15) - beat) * 0.12
				t += beat
				if track and track.IsPlaying and track.TimePosition > 0 then
					if not joined then
						joined = true
						if t - track.TimePosition > 0.3 then
							track.TimePosition = t
						end
					end
					t += math.clamp(track.TimePosition - t, -0.3, 0.3) * 0.02
				end
			end
			while events[nextEvent] and t >= events[nextEvent][1] do
				events[nextEvent][2]()
				nextEvent += 1
			end
			shake = math.max(0, shake - dt * 1.7)
			flash = math.max(0, flash - dt * 3)
			local breath = math.sin(t * 2.1)
			if t > T.Reveal and heroAfter == nil and not asked then
				local worn = dressed()
				if worn then
					asked = true
					local made, copy = pcall(SceneFigure.copy, worn, 1, folder)
					if made then
						SceneFigure.show(copy.model)
						copy.root.CFrame = place * CFrame.new(0, 3, 90)
						heroAfter = copy
					end
				end
			end

			-- your lifter: falling, landing, looking, an arm up against the heat, looking up at him, then pulled out backwards
			local set, legs = SceneFigure.set, SceneFigure.legs
			if t < T.Arrive then
				local at = fallen(t)
				hero.root.CFrame = place * CFrame.new(at) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(rad(28 + 8 * math.sin(t * 2.3)), 0, rad(16 * math.sin(t * 1.9)))
				legs(hero, 0, 0, 0)
				for i, side in ipairs({ "Left", "Right" }) do
					local out = if side == "Right" then 1 else -1
					set(hero, side .. "Hip", 58 + 14 * math.sin(t * 4 + i * 2), 0, out * 8)
					set(hero, side .. "Knee", -42 - 16 * math.sin(t * 4.4 + i))
					set(hero, side .. "Shoulder", 104 + 14 * math.sin(t * 5 + i * 1.7), 0, out * 30)
					set(hero, side .. "Elbow", 22 + 10 * math.sin(t * 4.7 + i))
				end
				set(hero, "Waist", 12)
				set(hero, "Neck", 12)
			else
				local drop = math.clamp((T.Feet - t) / (T.Feet - T.Arrive), 0, 1)
				local soak = if t >= T.Feet then ease(T.Feet - 0.3, T.Feet + 0.05, t) * (1 - ease(T.Feet + 0.45, T.Feet + 1.7, t)) else 0.35 * (1 - drop)
				-- (how frightened: it shows in every breath and a shiver)
				local fear = ease(T.Feet, T.Feet + 1, t) * (1 - 0.8 * ease(T.Dies, T.TurnOver, t))
				local shiver = fear * math.sin(t * 41) * (0.5 + 0.5 * math.sin(t * 3.1))
				local gasps = math.sin(t * (2.1 + 3.4 * fear))
				-- looking about: one way, the other, then at the mountain
				local about = 46 * ease(T.Feet + 1.0, T.Feet + 1.5, t) - 92 * ease(T.Thunder + 0.7, T.Thunder + 1.2, t) + 46 * ease(T.Rumble + 0.7, T.Rumble + 1.4, t)
				local duck = ease(T.Thunder, T.Thunder + 0.12, t) * (1 - ease(T.Thunder + 0.35, T.Thunder + 0.9, t))
				local flinch = ease(T.Erupt, T.Erupt + 0.12, t) * (1 - 0.5 * ease(T.Erupt + 0.3, T.Erupt + 0.9, t))
				-- backing away, the trip, down, crawling; and up again once it is over
				local frozen = math.max(flinch, ease(T.Scared - 0.6, T.Scared, t)) * (if t < T.Block then 1 else 0)
				local step = math.clamp((t - (T.Scared + 0.45)) / (T.Down - T.Scared - 0.45), 0, 1)
				local walking = math.sin(step * math.pi) * (if t < T.Down then 1 else 0)
				local falling = ease(T.Trip, T.Trip + 0.2, t) * (1 - ease(T.Down - 0.1, T.Down + 0.15, t))
				local dropping = math.clamp((t - T.Trip) / (T.Down - T.Trip), 0, 1)
				local rise = ease(T.Dies + 0.7, T.TurnOver + 0.1, t)
				local sit = dropping * dropping * (1 - ease(T.Dies + 0.7, T.TurnFrom + 0.7, t))
				local crawl = ease(T.Down + 0.15, T.Ride + 0.1, t)
				local shield = ease(T.Down + 0.2, T.Down + 0.5, t) * (1 - ease(T.Hit + 1.5, T.Hit + 2.3, t))
				local rising = 4 * rise * (1 - rise) -- (up through a deep crouch)
				local up = math.max(0.75 * ease(T.Rumble + 0.6, T.Hush - 0.4, t) * (if t < T.Scared then 1 else 0), ease(T.Dies, T.Line, t) * (if t < T.Reveal then 1 else 0))
				local nod = math.sin(math.clamp((t - T.Line - 1.3) / 0.7, 0, 1) * math.pi)
				-- it comes at them, hits, and is theirs
				local take = ease(T.Give, T.On - 0.1, t) * (1 - ease(T.On, T.On + 0.2, t))
				local touch = ease(T.On + 0.3, T.On + 0.6, t) * (1 - ease(T.On + 1.0, T.On + 1.25, t))
				local fist = ease(T.On + 0.95, T.On + 1.2, t) * (1 - ease(T.Pull, T.Pull + 0.15, t))
				local pulled = math.clamp((t - T.Pull) / (T.Out - T.Pull), 0, 1.2)
				local gone = pulled * pulled
				local jolt = if wearing then math.exp(-(t - T.On) * 5) * math.sin(math.min((t - T.On) * 9, math.pi)) else 0
				local blow = if t >= T.Hit then math.exp(-(t - T.Hit) * 3) * math.sin((t - T.Hit) * 9) else 0
				seen.back = if t >= T.Reveal then 0 else 1.9 * step + 0.7 * crawl
				local bump = if t >= T.Down then 0.16 * math.abs(math.sin((t - T.Down) * 11)) * math.exp(-(t - T.Down) * 6) else 0
				hero.root.CFrame = place * CFrame.new(0, heroRoot - (heroHip - 0.62) * sit + bump + 30 * drop * (0.35 + 0.65 * drop) + 8 * gone, seen.back + 36 * gone + 0.35 * jolt)
					* CFrame.Angles(rad(34 * ease(0, 0.6, pulled) + 22 * sit + 3 * blow * sit + 9 * falling), 0, 0)
				legs(hero, 0.62 * soak + 0.5 * duck + 0.16 * frozen + 0.55 * rising * (1 - sit) + 0.1 * jolt + 0.2 * math.min(1, pulled * 3), 0,
					26 * soak + 20 * duck - 4 * frozen + 20 * rising * (1 - sit) + 12 * jolt)
				set(hero, "Waist", (1.2 + fear) * gasps * 0.8 + 4 * up - 12 * soak - 10 * jolt, 0.8 * shiver)
				set(hero, "Neck", 14 * up + 12 * soak - 12 * nod, about * (1 - 0.7 * duck) + shiver)
				for _, side in ipairs({ "Left", "Right" }) do
					local out = if side == "Right" then 1 else -1
					-- (elbows in, hands held near the chest while afraid)
					set(hero, side .. "Shoulder", 6 + 14 * fear + 26 * take + 2 * gasps + 24 * soak + 88 * math.min(1, pulled * 2.5) + 1.5 * shiver, 0,
						out * (10 - 4 * fear + 14 * take + 34 * soak + 60 * drop + 26 * jolt))
					set(hero, side .. "Elbow", 12 + 46 * fear * (1 - soak) + 34 * take + 20 * soak + 2 * shiver)
					set(hero, side .. "Wrist", 0)
					-- (small quick steps backwards)
					if walking > 0 then
						local swing = math.sin(step * math.pi * 5 + (if out > 0 then math.pi else 0))
						SceneFigure.blend(hero, { [side .. "Hip"] = { 12 + 24 * swing }, [side .. "Knee"] = { -22 - 20 * math.max(0, swing) } }, walking * 0.9)
					end
				end
				SceneFigure.blend(hero, POSES.Duck, duck)
				SceneFigure.blend(hero, POSES.Frozen, frozen * 0.9)
				SceneFigure.blend(hero, POSES.Falling, falling)
				SceneFigure.blend(hero, POSES.Sit, sit)
				-- (heels and hands pushing the floor away)
				if sit > 0.9 and t < T.Boot then
					local push = 14 * math.sin((t - T.Down) * 10) * crawl * (1 - ease(T.Ride, T.Ride + 0.4, t))
					set(hero, "LeftHip", 88 + push * 0.5, 0, -9)
					set(hero, "LeftKnee", -84 + push)
					set(hero, "RightHip", 74 - push * 0.5, 0, 12)
					set(hero, "RightKnee", -46 - push)
				end
				SceneFigure.blend(hero, POSES.Shield, shield)
				SceneFigure.blend(hero, POSES.Touch, touch)
				SceneFigure.blend(hero, POSES.Fist, fist)
			end
			local mood = 1
			while FACES[mood + 1] and t >= FACES[mood + 1][1] do
				mood += 1
			end
			SceneFigure.face(hero, FACES[math.max(1, mood - 1)][2], FACES[mood][2], ease(0, 0.18, t - FACES[mood][1]))
			seen.hero = (place:Inverse() * hero.root.CFrame).Position - V(0, heroRoot, 0)

			-- the giant: drops, takes it on his hands, turns, kneels, forges
			local fall = math.clamp((T.Boot - t) / 0.5, 0, 1)
			local pushed = 2.6 * ease(T.Hit - 0.05, T.Hit + 0.5, t) + 0.5 * math.sin(t * 7) * ease(T.Hit, T.Hit + 0.4, t) * (1 - ease(T.Dies - 0.6, T.Dies, t)) * 0.3
			local ground = CFrame.new(GIANT_AT + V(0, 0, pushed))
			local facing = TURNED * ease(T.TurnFrom, T.TurnOver, t)
			giant.root.CFrame = place * ground * CFrame.new(0, giantRoot + (if t < T.Boot - 0.5 then 400 else 70 * fall * fall), 0) * CFrame.Angles(0, -rad(facing), 0)
			seen.giant = place * CFrame.new(GIANT_AT + V(0, 0, 2.6)) * CFrame.Angles(0, -rad(TURNED), 0)
			local landed = if t >= T.Boot then math.exp(-(t - T.Boot) * 3.6) else 0.45
			local brace = ease(T.Boot + 0.1, T.Hit - 0.15, t) * (1 - ease(T.Dies + 0.2, T.TurnFrom + 0.4, t))
			local strain = brace * ease(T.Hit, T.Hit + 0.3, t)
			local kneel = ease(T.TurnOver - 0.7, T.Line + 0.2, t)
			local reach = ease(T.Forge - 0.7, T.GrabAt, t) * (1 - ease(T.GrabAt + 0.1, T.LiftOver, t))
			legs(giant, 0.62 * landed + 0.24 * brace + 0.05 * strain, kneel, 20 * landed + 7 * brace + 7 * kneel + 12 * reach)
			set(giant, "Waist", -10 * reach - 5 * kneel + 0.8 * breath + 1.2 * strain * math.sin(t * 19), 0)
			local toYou = ease(T.TurnFrom, T.TurnOver, t) * (1 - ease(T.Forge - 0.3, T.Forge, t))
			set(giant, "Neck", 12 * brace - 20 * kneel * (1 - reach * 0.4), -(180 - TURNED) * toYou)

			local frame = giant.root.CFrame
			local chest = ArmReach.chest(giant.root, giant.joints)
			local middle = if chest then chest.Position else frame.Position
			local ahead, right = frame.LookVector, frame.RightVector
			local hold = middle + ahead * 1.95 * S - Vector3.yAxis * 0.35 * S
			local forging = ease(T.Forge - 0.8, T.Forge - 0.2, t)
			local apart = 1.5
			local blows = { T.Smashes[1], T.Smashes[2], T.Reveal }
			for _, at in ipairs(blows) do
				-- (a slow wind-up, a fast blow, a small rebound)
				if t < at then
					apart = 1.5 - 1.22 * math.clamp((t - (at - 0.16)) / 0.16, 0, 1) ^ 2
					break
				end
				apart = 0.28 + 1.22 * ease(at + 0.06, at + 0.42, t)
			end
			local present = if t >= T.Reveal then 1 else 0
			-- (and he raises it to you, slowly)
			local offered = (-0.35 + 0.3 * ease(T.Reveal + 0.2, T.Give, t)) * S
			for _, side in ipairs({ "Right", "Left" }) do
				local out = if side == "Right" then 1 else -1
				local x = right * out
				set(giant, side .. "Shoulder", 10 + 30 * landed, 0, out * (12 + 30 * landed))
				set(giant, side .. "Elbow", 22)
				set(giant, side .. "Wrist", 0)
				if brace > 0.001 then
					-- (both palms flat against it, wide, at shoulder height)
					local tremble = 0.03 * strain * math.sin(t * 23 + out)
					ArmReach.place(giant.root, giant.joints, side, middle + ahead * (1.75 - 0.3 * strain + tremble) * S + x * 1.45 * S + Vector3.yAxis * 0.75 * S,
						x * 1.1 - Vector3.yAxis * 0.5, Vector3.yAxis + x * 0.35, ahead, brace)
				end
				if forging > 0.001 then
					local grab = seen.giant * V(out * FORGE_OUT, if out > 0 then 5.6 * G else 4.8 * G, -FORGE_AHEAD)
					local work = hold + x * apart * S
					local open = hold + x * carry + Vector3.yAxis * offered
					local spot = work:Lerp(grab, reach):Lerp(open, present)
					local fingers = (ahead + Vector3.yAxis * 0.35):Lerp(-Vector3.yAxis + ahead, reach):Lerp(ahead + Vector3.yAxis * 0.1, present)
					local palm = (-x):Lerp(-Vector3.yAxis, reach * 0.6):Lerp(Vector3.yAxis - x * 0.2, present)
					ArmReach.place(giant.root, giant.joints, side, spot, x * 1.1 - Vector3.yAxis * 0.8, fingers, palm, forging)
					handAt[side] = spot - x * 0.32 * S * (1 - present)
				end
			end

			-- the lava and the rock in his hands, squeezed smaller with each blow
			local struck = (if t >= T.Smashes[1] then 1 else 0) + (if t >= T.Smashes[2] then 1 else 0)
			if t >= T.GrabAt and t < T.Reveal then
				blob.CFrame = CFrame.new(handAt.Right) * CFrame.Angles(t * 0.6, t, 0)
				rock.CFrame = CFrame.new(handAt.Left) * CFrame.Angles(0, -t * 0.4, 0.4)
				rock.Color = COLOURS.Rock:Lerp(COLOURS.Lava, struck / 3)
			else
				blob.CFrame, rock.CFrame = nowhere, nowhere
			end

			-- the forged piece: on his open hands, white-hot and cooling; then down out of the air onto you
			seen.piece = place:PointToObjectSpace(hold + Vector3.yAxis * (offered + lift))
			if forged.Parent then
				if t < T.Give then
					forged:ScaleTo(forgedSize)
					forged:PivotTo(place * CFrame.new(seen.piece) * CFrame.Angles(0, -rad(TURNED) + math.pi, 0))
				else
					local fly = math.clamp((t - T.Give) / (T.On - T.Give), 0, 1)
					fly = fly * fly * (1.6 - 0.6 * fly)
					forged:ScaleTo(1.12 / S * (1 + 0.5 * (1 - fly)))
					forged:PivotTo(place * CFrame.new(V(0.6, 11.5, -2.6):Lerp(V(0, heroRoot + (LANDS[slot] or 0), 0), fly)) * CFrame.Angles(0, math.pi * (1 + 2 * (1 - fly)), 0))
				end
				local mine = ease(T.On - 0.1, T.On + 0.5, t)
				fresh.FillTransparency = if t < T.Reveal then 1 else math.max(mine, 0.05 + 0.75 * ease(T.Reveal + 0.35, T.Reveal + 1.6, t) + 0.04 * math.sin(t * 5))
				fresh.OutlineTransparency = if t < T.Reveal then 1 else mine
				for _, look in ipairs(looks) do
					look.EmissiveStrength = 3.4 + 0.5 * math.sin(t * 5) + 5 * (1 - ease(T.Reveal, T.Reveal + 1.2, t)) + 2 * ease(T.Give, T.On, t)
				end
			end
			local dimmed = ease(T.Reveal, T.Reveal + 0.7, t) * (1 - ease(T.Give - 0.15, T.Give, t))
			for _, look in ipairs(giantLooks) do
				look.EmissiveStrength = 1.5 - 1.38 * dimmed
			end
			-- (before he comes, it is the eruption's light on your face)
			local onFace = ease(T.Erupt, T.Scared + 0.4, t) * (if t < T.Block then 1 else 0)
			forgeSpot.CFrame = if t < T.Block then place * CFrame.new(-1.5, 6, -9) elseif t >= T.Give then place * CFrame.new(0, 4, -5) else CFrame.new(hold)
			forgeLight.Brightness = GIANT_LAMP * (if t >= T.Give then 0.7 + 3 * flash elseif t > T.Forge then (1.5 + 5 * flash + (if t >= T.GrabAt then 1 else 0)) * (1 - 0.72 * dimmed) else onFace * (0.7 + 0.2 * math.sin(t * 9)))
			if t > T.Forge then
				(sparks.Parent :: BasePart).CFrame = CFrame.new(if t < T.GrabAt + 0.3 then handAt.Right else hold)
			end
			local focus = if t >= T.Reveal and t < T.Give then 1 else 0
			soft.FarIntensity = 0.55 * focus

			-- the surge: out of the crater, down the mountain, at him, round him, and away
			local front = along(LavaForgeConfig.Front :: any, t, 2)
			local dying = ease(T.Dies - 0.3, T.Dies + 1.7, t)
			for i, one in ipairs(surge) do
				local far = front - (i - 1) * SURGE_GAP
				if t < T.Erupt or t > T.Forge or far <= 0 or far > STOP + 190 then
					one.part.CFrame = nowhere
				else
					local at, toward, big = surgeAt(far, one.side)
					local swell = 1 + 0.07 * math.sin(t * 3 + one.spin)
					one.part.Size = surgeSize * V(big * swell, big * (2.02 - swell) * (1 - 0.5 * dying) * (1 + 0.55 * math.max(0, 1 - math.abs(far - STOP) / 60)), big)
					one.part.CFrame = place * CFrame.lookAt(at - V(0, 34 * dying, 0), at - V(0, 34 * dying, 0) - toward)
						* CFrame.Angles(rad(9 * math.sin(t * 2.3 + one.spin)), rad(180 + 16 * math.sin(one.spin * 3)), rad(8 * math.sin(t * 1.9 + one.spin * 2)))
				end
			end
			local lead = if t >= T.Erupt and t < T.Dies then surgeAt(math.min(front, STOP), 1) else V(0, -300, 0)
			;(spray.Parent :: BasePart).CFrame = place * CFrame.new(lead + V(0, 10, 8))
			for i, one in ipairs(surgeSpots) do
				one.spot.CFrame = place * CFrame.new(lead + V(one.side * 22, 16, 26))
				surgeLights[i].Brightness = 2.2 * LAMPS * (1 - dying)
			end
			-- (the jet it comes out of: three masses stretched up out of the crater, standing as long as it erupts)
			local tall = (1 - math.exp(-math.max(0, t - T.Erupt) * 2.6)) * (1 - dying)
			for i, part in ipairs(jet) do
				if tall > 0.01 then
					local wide = (1.15 - 0.27 * i) * (0.4 + 0.6 * tall) * (1 + 0.08 * math.sin(t * 7 + i * 2))
					part.Size = surgeSize * V(wide, 2.4 * tall + 0.1, wide)
					part.CFrame = place * CFrame.new(3 * math.sin(t * 3 + i), 172 + (i - 0.6) * 62 * tall, -430) * CFrame.Angles(0, t * (0.5 + 0.3 * i) + i, 0)
				else
					part.CFrame = nowhere
				end
			end
			if t >= T.Forge then
				bowl.CFrame = seen.giant * CFrame.new(FORGE_OUT, 2.4 * G, -FORGE_AHEAD) * CFrame.Angles(0, 0.7, 0)
				pool.CFrame = seen.giant * CFrame.new(FORGE_OUT, 4.6 * G, -FORGE_AHEAD) * CFrame.Angles(0, 1.9, 0)
				heap.CFrame = seen.giant * CFrame.new(-FORGE_OUT, 1.8 * G, -FORGE_AHEAD) * CFrame.Angles(0, 2.1, 0)
			end

			-- the land, and the volcano
			moveWorld(t, ease(T.Erupt, T.Erupt + 0.6, t) * (1 - dying))
			local burning = ease(T.Erupt, T.Erupt + 0.4, t)
			local stirring = ease(T.Rumble, T.Hush, t) * (if t < T.Hush then 1 else 0.3)
			rivers.Color = COLOURS.River:Lerp(COLOURS.Lava, 0.5 * burning + (0.2 * burning + 0.3 * stirring) * math.sin(t * 6))
			heat.Brightness = LAMPS * (2.0 + 2.2 * stirring + 3 * burning * (1 - dying) + 4 * ease(T.Boot, T.Hit, t) * (1 - dying))
			glow.exposure = 0.3 + 0.12 * stirring - 0.22 * ease(T.Hush, T.Hush + 0.15, t) * (1 - burning) + 0.12 * burning * (1 - dying) + 0.5 * flash
				- 0.3 * (if t >= T.Reveal and t < T.Give then 1 else 0) - 0.55 * dimmed
			for _, bomb in ipairs(bombs) do
				local b = t - T.Erupt - bomb.late
				if b > 0 and b < 5 then
					bomb.part.CFrame = place * CFrame.new(bomb.side * b / 3.4, 178 + bomb.up * b - 52 * b * b, -432 + bomb.near * b / 3) * CFrame.Angles(b * 2, b * 3, 0)
				else
					bomb.part.CFrame = nowhere
				end
			end
			-- the tunnel's light comes nearer; the way out opens behind you
			fallSpot.CFrame = place * CFrame.new(fallen(t) + V(0, 4, 5))
			;(rushing.Parent :: BasePart).CFrame = place * CFrame.new(fallen(t) + V(0, 0, -70))
			tunnel.Transparency, exit.Transparency = if t < T.Arrive then 0 else 1, if t < T.Arrive then 0 else 1
			local opened = ease(T.Pull - 0.25, T.Out - 0.1, t)
			way.Transparency = if opened > 0 then 0 else 1
			way.Size = Vector3.one * (0.5 + 34 * opened)

			-- the words
			showWords(line, ease(T.Line, T.Line + 0.2, t) * (1 - ease(T.Forge - 0.25, T.Forge, t)))
			local n = if t >= T.Reveal + 0.45 then 3 else struck
			if n > 0 and t < T.Give and not (t >= T.Dark and t < T.Reveal + 0.45) then
				word.Text = LavaForgeConfig.Words[n] or ""
				local since = t - (if n == 3 then T.Reveal + 0.45 else T.Smashes[n])
				word.Size = UDim2.fromScale(0.9, 0.13 * (1 + 0.35 * math.exp(-since * 11)))
				showWords(word, math.min(1, since * 12) * (1 - ease(T.Give - 0.35, T.Give, t)))
			else
				showWords(word, 0)
			end

			-- the cover: up from black; the tunnel's light; the black before the last blow; the last light
			local light_, dark = 0, 0
			if t < T.Arrive - 0.35 then
				dark = 1 - ease(0, T.FadeUp, t)
			elseif t < T.Arrive + 0.5 then
				light_ = if t < T.Arrive then ease(T.Arrive - 0.3, T.Arrive - 0.03, t) else 1 - ease(T.Arrive, T.Arrive + 0.45, t)
			elseif t >= T.Dark and t < T.Reveal then
				dark = ease(T.Dark, T.Dark + 0.07, t)
			elseif t >= T.Reveal and t < T.Reveal + 0.6 then
				light_ = 1 - ease(T.Reveal - 0.1, T.Reveal + 0.55, t)
			else
				light_ = ease(T.Out - 0.32, T.Out - 0.03, t)
			end
			cover.BackgroundColor3 = if dark > 0 then Color3.new(0, 0, 0) else LIGHT_COLOUR
			cover.BackgroundTransparency = 1 - math.max(light_, dark)
		end)

		RunService:BindToRenderStep(CAMERA_NAME, Enum.RenderPriority.Camera.Value + 3, function()
			local shot = SHOTS[1]
			for _, one in ipairs(SHOTS) do
				if t >= one.from then
					shot = one
				end
			end
			local eye, at, lens, roll = shot.view(t, seen)
			if shot.from == T.Forge then -- (that one is worked out in the world)
				eye, at = place:PointToObjectSpace(eye), place:PointToObjectSpace(at)
			end
			-- (a hit is a soft heave of the whole picture, never a rattle)
			local s = shake * shake * 0.9
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = place * CFrame.lookAt(eye, at) * CFrame.Angles(rad(s * math.noise(t * 7, 1.5)), rad(s * math.noise(t * 7, 5.5)), rad(roll + s * math.noise(t * 6, 9.5)))
			camera.Focus = place * CFrame.new(at)
			-- (the main light comes from behind the camera, whichever way it looks: whoever is in the picture has their front lit)
			glow.tilt = 78 * ease(0, 0.8, -camera.CFrame.LookVector.Z)
			Lighting.GeographicLatitude = glow.tilt
			camera.FieldOfView = lens
		end)
		while t < T.Out do
			task.wait()
		end
	end)
	cleanUp()
	if not ok then
		gui:Destroy()
		error(problem)
	end
	cover.BackgroundColor3 = LIGHT_COLOUR
	cover.BackgroundTransparency = 0
	for _, child in ipairs(gui:GetChildren()) do
		if child:IsA("GuiObject") and child ~= cover then
			child:Destroy()
		end
	end
	return function()
		task.spawn(function()
			local from_ = os.clock()
			while os.clock() - from_ < 0.6 and cover.Parent do
				cover.BackgroundTransparency = ease(0, 0.6, os.clock() - from_)
				task.wait()
			end
			cover.BackgroundTransparency = 1
			task.wait(2) -- (the last sound rings out)
			gui:Destroy()
		end)
	end
end

return LavaForge
