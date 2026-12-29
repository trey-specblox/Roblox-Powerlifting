--!strict
--[[
	SantaFactory
	Client / World

	The Winter Crate's cutscene (SantaFactoryConfig, GAME_DESIGN §35.2; user 2026-12-27: "the cutscene pans to like a north
	pole and goes inside a huge Christmas factory where you can see the Christmas gear be manufactured", with Santa "a jolly
	happy man"). The crate has just pulled your lifter in (UI/CrateBurst), and:

		NORTH POLE  the snow clears: night, an aurora, and a huge factory with you walking up to it. The camera comes down out
		            of the sky to behind you, the doors swing open on a golden hall, and it goes in with you, up under the roof
		THE LINE    along the belt with you: the press stamps velvet into singlets (you jump), sleeves get their stripes, the
		            hammer finishes the belts
		SANTA       a giant of a lifter at the end of it. Yours drops off the belt into his box, the lid goes on, he laughs:
		            "You've been lifting ALL year! This one's YOURS!" and kneels to hold it out to you
		THE BOX     the lid flies off, light, and it floats up out of the box
		YOURS       it lands on you (gear), or thuds down in front of you on a loaded bar (plates, a bar). The elves go wild, and
		            the light pulls you out backwards (thrown out of the crate: UI/CrateBurst again)

	The same scene for every Christmas thing: only what comes off the belt is different (play's `prize`).

	Built the same way as World/LavaForge: five shots (SHOTS), each ONE long smooth move; everything here is a copy only this
	player sees, 3,500 studs over the map; every move worked out from one clock (`t`) that leans gently onto the sound track.
	Display only: it was saved by the server before this starts. Whatever goes wrong, the player gets their screen, light and
	camera back. In Studio only, the Workspace attribute SantaFactoryHold holds the clock at that second.

	PERFORMANCE: the place is World/SantaWorld; two figures and some hundred particles, on the opener's screen only. All
	destroyed after.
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
local Config = require(ConfigFolder:WaitForChild("SantaFactoryConfig"))
local GearSkinConfig = require(ConfigFolder:WaitForChild("GearSkinConfig"))
local PlateDesignConfig = require(ConfigFolder:WaitForChild("PlateDesignConfig"))
local BarLoad = require(Shared:WaitForChild("Training"):WaitForChild("BarLoad"))
local GearStats = require(Shared:WaitForChild("Economy"):WaitForChild("GearStats"))
local ArmReach = require(script.Parent:WaitForChild("ArmReach"))
local SantaWorld = require(script.Parent:WaitForChild("SantaWorld"))
local SceneFigure = require(script.Parent:WaitForChild("SceneFigure"))
local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))

local SantaFactory = {}

-- What is in the crate: a piece of gear, plates or a bar (UI/LegendaryReveal's prize).
export type Prize = { pieceId: string?, piece: GearStats.Piece?, design: PlateDesignConfig.Design? }

local T, OFFS = Config.Times, Config.Offs
local S = Config.Santa.scale
local HOLD = "SantaFactoryHold"
local SOUND_WAIT, DESIGN_WAIT = 2, 6
local DARK_SECONDS = 0.4
local CAMERA_NAME = "SantaFactoryCamera"
local NO_SMOOTH = "CinemaSmoothOff"
local V, rad = Vector3.new, math.rad
local rgb = Color3.fromRGB
local SANTA_HEAD = 0.9
-- Where Santa stands, where you stand before him, where he holds the box out, and where its bar lands.
local SANTA_AT, YOU_AT = V(1.5, 0, -211.5), V(-2, 0, -199)
local GIVE_AT, BAR_AT = V(-1.7, 2.2, -204.6), V(-2, 0, -202.4)
local BAR = 0.085
local SNOW_WHITE, LAST_LIGHT = rgb(232, 242, 255), rgb(255, 232, 186)

-- Which of Santa's own pieces each slot's is copied from, and where on you it lands (above the hips).
local PIECES = {
	Belt = { "MuscleBelt" },
	KneeSleeves = { "LeftKneeSleeve", "RightKneeSleeve" },
	WristWraps = { "LeftWristWrap", "RightWristWrap" },
	Singlet = { "MuscleSinglet" },
} :: { [string]: { string } }
local LANDS = { Belt = 0.1, KneeSleeves = -1.9, WristWraps = -0.2, Singlet = 0.4, Accessory = 3.15 } :: { [string]: number }
local HAT = Config.Santa.hat .. "_"

local function ease(from: number, to: number, t: number): number
	local u = math.clamp((t - from) / math.max(to - from, 1e-3), 0, 1)
	return u * u * u * (u * (u * 6 - 15) + 10)
end

-- The same, for a walk: up to speed, steady, and slowing down at the end.
local function go(from: number, to: number, t: number): number
	local u = math.clamp((t - from) / (to - from), 0, 1)
	local a = 0.18
	local e = 2 * a * (1 - a)
	return if u < a then u * u / e elseif u > 1 - a then 1 - (1 - u) ^ 2 / e else (u - a / 2) / (1 - a)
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

-- A smooth curve through `keys` (each { second, value, value ... }) at `t` (World/LavaForge's).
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

local function slotOf(prize: Prize): string?
	return if prize.design then prize.design.slot elseif prize.piece then prize.piece.slot else nil
end

-- ---------------------------------------------------------------- the light and sky
-- Outside (moonlight on snow) and inside (warm lamps); each frame is somewhere between them.
local NIGHT = { Brightness = 4.2, Ambient = rgb(104, 118, 160), OutdoorAmbient = rgb(118, 134, 178), exposure = 0.35 }
local WARMTH = { Brightness = 5, Ambient = rgb(196, 170, 150), OutdoorAmbient = rgb(196, 170, 150), exposure = 0.6 }
type Glow = { inside: number, exposure: number, tilt: number }

local function changeLight(glow: Glow): () -> ()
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
	local steady = { ClockTime = 0, FogEnd = 100000, GlobalShadows = true, EnvironmentDiffuseScale = 0.2, EnvironmentSpecularScale = 0.3,
		ColorShift_Top = Color3.new(), ColorShift_Bottom = Color3.new() } :: { [string]: any }
	table.insert(ours, make("Sky", { Name = "SantaFactorySky", StarCount = 0, CelestialBodiesShown = false, Parent = Lighting }))
	local grade = make("ColorCorrectionEffect", { Name = "SantaFactoryGrade", Contrast = 0.1, Saturation = 0.1, Parent = Lighting })
	table.insert(ours, grade)
	for _, key in ipairs({ "Brightness", "Ambient", "OutdoorAmbient", "ExposureCompensation", "GeographicLatitude" }) do
		was[key] = (Lighting :: any)[key]
	end
	for key in pairs(steady) do
		was[key] = (Lighting :: any)[key]
	end
	-- (each frame: the place's own day clock may write over it)
	local hold = RunService.PreRender:Connect(function()
		for key, value in pairs(steady) do
			(Lighting :: any)[key] = value
		end
		local u = glow.inside
		Lighting.Brightness = NIGHT.Brightness + (WARMTH.Brightness - NIGHT.Brightness) * u
		Lighting.Ambient, Lighting.OutdoorAmbient = NIGHT.Ambient:Lerp(WARMTH.Ambient, u), NIGHT.OutdoorAmbient:Lerp(WARMTH.OutdoorAmbient, u)
		Lighting.ExposureCompensation = NIGHT.exposure + (WARMTH.exposure - NIGHT.exposure) * u + glow.exposure
		Lighting.GeographicLatitude = glow.tilt
		grade.TintColor = rgb(222, 232, 255):Lerp(rgb(255, 246, 234), u)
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

-- Whether the scene can play here now (its models are uploaded and Santa is made and dressed).
function SantaFactory.ready(): boolean
	local santa = ReplicatedStorage:FindFirstChild(Config.SantaName)
	return ReplicatedStorage:FindFirstChild(Config.ModelsName) ~= nil and santa ~= nil and santa:IsA("Model")
		and santa:FindFirstChild("HumanoidRootPart") ~= nil and santa:FindFirstChild("MuscleBelt", true) ~= nil and SceneFigure.isDressed(santa)
end

-- The crate's own two sound tracks for this scene.
function SantaFactory.crateTracks(): { In: string, Out: string }?
	return if SantaFactory.ready() then { In = Config.CrateTrack, Out = Config.OutTrack } else nil
end

-- Fetches the sounds and the models as the crate starts to open; the first call only. Never yields.
local fetched = false
function SantaFactory.fetch()
	local models = ReplicatedStorage:FindFirstChild(Config.ModelsName)
	if fetched or models == nil then
		return
	end
	fetched = true
	for _, id in ipairs({ Config.CrateTrack, Config.Track, Config.OutTrack }) do
		make("Sound", { Name = "SantaFactoryEarly", SoundId = id, Volume = 0, Parent = game:GetService("SoundService") })
	end
	local wanted: { Instance } = { models }
	local santa = ReplicatedStorage:FindFirstChild(Config.SantaName)
	if santa then
		table.insert(wanted, santa)
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(wanted)
		end)
	end)
end

-- Whether this character really wears the prize now, and can be seen in it.
function SantaFactory.wears(character: Model, prize: Prize): boolean
	local slot = slotOf(prize)
	if slot == nil or not SceneFigure.isDressed(character) then
		return false
	end
	if slot == "Accessory" then
		for _, d in ipairs(character:GetDescendants()) do
			if string.sub(d.Name, 1, #HAT) == HAT then
				return true
			end
		end
		return false
	end
	local part = character:FindFirstChild((PIECES[slot] or PIECES.Belt)[1], true)
	return part ~= nil and CollectionService:HasTag(part, GearSkinConfig.Tag)
end

-- ---------------------------------------------------------------- the shots
-- Where you are, second by second.
local function heroAt(t: number): Vector3
	if t >= T.Santa then
		return YOU_AT + V(0, 0, 10 * (1 - go(T.Santa - 0.6, T.Santa + 1.5, t)))
	end
	-- (up to the doors; then in, soon at a steady 8.1 a second: the machines are placed on that)
	local since = math.max(0, t - T.In)
	local run = if since < 1 then since * since / 2 else since - 0.5
	return V(-2.5 * ease(T.In + 1, T.In + 4, t), 0, -56 - 26 * go(1.7, T.Doors + 0.3, t) - 8.1 * run)
end

-- Out of the sky to behind you, in through the doors, and up under the roof.
local COMING = {
	{ 0, V(66, 74, 34), V(4, 44, -95), 60 },
	{ 1.8, V(52, 58, 14), V(3, 42, -95), 61 },
	{ 4.0, V(18, 21, -40), V(1, 28, -96), 64 },
	{ 5.9, V(3.4, 3.6, -68.5), V(0, 15.5, -96), 68 },
	{ 7.8, V(2.4, 4.0, -70), V(0, 14.5, -104), 68 },
	{ 10.0, V(0.6, 7.6, -77), V(0.6, 10, -140), 68 },
	{ 13.2, V(-4.6, 16.5, -91), V(3.0, 8.6, -170), 66 },
} :: { { any } }
local LINE = {
	{ 13.2, V(1.6, 6.4, -143), V(2.8, 4.2, -122), 54 },
	{ 14.7, V(0.6, 5.4, -149.5), V(3.2, 4.4, -132), 52 },
	{ 16.1, V(-4.6, 5.0, -162), V(0.6, 4.2, -143), 52 },
	{ 17.5, V(-0.4, 5.0, -178), V(3.0, 4.4, -159), 50 },
	{ 19.2, V(-1.6, 5.0, -192), V(2.8, 4.3, -174), 48 },
	{ 20.6, V(-2.4, 4.8, -198.5), V(2.0, 4.0, -183), 48 },
} :: { { any } }
local MEETING = {
	{ 20.6, V(-9.4, 5.4, -181), V(3.6, 5.8, -209), 50 },
	{ 22.3, V(-9.0, 5.0, -181.6), V(2.6, 8.0, -210), 52 },
	{ 23.6, V(-8.6, 4.6, -182.2), V(1.0, 10.6, -211), 54 },
	{ 25.4, V(-9.6, 4.4, -183.2), V(0.6, 10.4, -211), 53 },
	{ 27.3, V(-13.4, 4.8, -186.6), V(-0.4, 7.4, -207.5), 50 },
	{ 28.95, V(-15.4, 5.0, -189.4), V(-0.8, 7.0, -206.5), 48 },
} :: { { any } }

-- (`wide` = how much further off the last shot is for a loaded bar, `tall` = how tall you are)
type Seen = { hero: Vector3, wide: number, tall: number }
local SHOTS: { { from: number, view: (t: number, seen: Seen) -> (Vector3, Vector3, number) } } = {
	{ from = 0, view = function(t: number)
		return along(COMING, t, 2), along(COMING, t, 3), along(COMING, t, 4)
	end },
	{ from = T.Line, view = function(t: number)
		-- (ahead of you, going backwards: you on one side and on the other the press, the striper's mouth, the hammer)
		return along(LINE, t, 2), along(LINE, t, 3), along(LINE, t, 4)
	end },
	{ from = T.Santa, view = function(t: number)
		return along(MEETING, t, 2), along(MEETING, t, 3), along(MEETING, t, 4)
	end },
	{ from = T.Box, view = function(t: number, seen: Seen)
		local u = ease(T.Box - 0.7, T.Yours + 0.7, t)
		local up = ease(T.Pop + 0.2, T.Pop + 1.6, t)
		return V(-23.5 + 3.4 * u, 5.4 + 0.6 * u, -200.6 - 2.6 * u), V(-0.8, 6.3 + 0.5 * up, -205.4), 45
	end },
	{ from = T.Yours, view = function(t: number, seen: Seen)
		local near = ease(T.Yours - 0.6, T.Pull, t)
		local gone = math.max(0, seen.hero.Z - YOU_AT.Z)
		local away = V(-3.6, 0, -8.8 + 0.8 * near) * seen.wide * (seen.tall / 5.6)
		return YOU_AT + away + V(0, 0.62 * seen.tall + 0.7 * (seen.wide - 1), gone * 0.6), YOU_AT + V(0, 0.56 * seen.tall + seen.hero.Y * 0.8, gone - 1.2 * (seen.wide - 1)), 50 + gone * 0.4
	end },
}

local POSES = {
	Duck = SceneFigure.pose({ ["*Shoulder"] = { 74, 0, 12 }, ["*Elbow"] = { 100 }, Waist = { -12 }, Neck = { -10 } }),
	-- (both arms straight up)
	Joy = SceneFigure.pose({ ["*Shoulder"] = { 164, 0, 18 }, ["*Elbow"] = { 16 }, Waist = { 5 }, Neck = { 16 } }),
	-- (hands held out toward the box)
	Reach = SceneFigure.pose({ ["*Shoulder"] = { 58, 0, 6 }, ["*Elbow"] = { 40 }, Waist = { -3 } }),
	Touch = SceneFigure.pose({ ["*Shoulder"] = { 26, 0, 4 }, ["*Elbow"] = { 82, 0, 0 }, Neck = { -24 }, Waist = { -4 } }),
	Flex = SceneFigure.pose({ ["*Shoulder"] = { 84, 0, 76 }, ["*Elbow"] = { 122 }, Waist = { 6 }, Neck = { 8 } }),
}
local FACES = { { 0, "wince" }, { 1.3, "awe" }, { T.Light, "gasp" }, { T.Light + 0.7, "awe" }, { T.In + 0.6, "joy" }, { T.Line + 0.4, "awe" }, { T.Press - 0.03, "wince" },
	{ T.Press + 0.55, "joy" }, { T.Hammer + 0.4, "awe" }, { T.Bow, "joy" }, { T.Give + 0.8, "awe" }, { T.Pop, "gasp" }, { T.Pop + 0.8, "joy" }, { T.On - 0.05, "wince" },
	{ T.On + 0.4, "joy" }, { T.Pull, "scream" } } :: { { any } }

--[[
	Plays the scene. `character` = the player's own lifter; `prize` = what they got. `dressed()` = the character once it wears
	it, or nil while it doesn't (always, for plates and bars). `started()` = called once the lifter has been copied, so their
	real clothes may change. `from` = the light that fills the screen now (nil: the game is on it). Yields until the screen is
	full of the last light; the caller then calls the function it returns, once its own picture is ready behind it, to fade
	that light away.
]]
function SantaFactory.play(character: Model, prize: Prize, dressed: () -> Model?, started: (() -> ())?, from: Color3?): () -> ()
	local gui = make("ScreenGui", { Name = "SantaFactory", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 60,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	local cover = make("Frame", { Name = "Cover", Size = UDim2.fromScale(1, 1), BackgroundColor3 = from or SNOW_WHITE, BorderSizePixel = 0,
		BackgroundTransparency = if from then 0 else 1, ZIndex = 5, Parent = gui })
	UIStyle.toTheGlass(cover)
	TweenService:Create(cover, TweenInfo.new(DARK_SECONDS), { BackgroundColor3 = SNOW_WHITE, BackgroundTransparency = 0 }):Play()
	for _, top in ipairs({ true, false }) do
		-- (160 past the edge: a phone's safe area starts below the top of the glass)
		make("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0.5, if top then 0 else 1), Position = UDim2.new(0.5, 0, if top then 0 else 1, if top then -160 else 160),
			Size = UDim2.new(1.2, 0, BAR, 160), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 3, Parent = gui })
	end
	local line = make("TextLabel", { Name = "Line", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.85),
		Size = UDim2.fromScale(0.9, 0.07), FontFace = UIStyle.heading(), TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "", TextTransparency = 1,
		ZIndex = 4, Parent = gui })
	local edge = make("UIStroke", { Color = rgb(70, 8, 14), Thickness = 3, Transparency = 1, Parent = line })

	local folder = make("Folder", { Name = "SantaFactory", Parent = Workspace })
	local camera = Workspace.CurrentCamera
	local place = CFrame.new(Config.Place)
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
		folder:Destroy()
		camera.FieldOfView = wasLens
		camera:SetAttribute(NO_SMOOTH, wasSmooth)
	end

	local ok, problem = pcall(function()
		local quietFrom = os.clock()
		task.wait(DARK_SECONDS)
		local glow: Glow = { inside = 0, exposure = 0, tilt = 0 }
		lightBack = changeLight(glow)
		local track: Sound = make("Sound", { Name = "Track", SoundId = Config.Track, Volume = 1, Parent = gui })
		local models = ReplicatedStorage:FindFirstChild(Config.ModelsName) :: Instance
		local santaFrom = ReplicatedStorage:FindFirstChild(Config.SantaName) :: Model
		local nowhere = place * CFrame.new(0, -900, 0)
		local slot = slotOf(prize)
		local design = if prize.design and prize.design.kind ~= "Gear" then prize.design else nil

		-- (just spawned or just changed, a lifter is out of sight for a moment: never copied half dressed; and plates or a bar
		--  the server has only just been asked for)
		local ready = ReplicatedStorage:FindFirstChild(PlateDesignConfig.ReadyFolder)
		local function designModel(): Instance?
			ready = ready or ReplicatedStorage:FindFirstChild(PlateDesignConfig.ReadyFolder)
			return if design and ready then ready:FindFirstChild((if design.kind == "Bar" then "Bar_" else "Plates_") .. design.id) else nil
		end
		local by = os.clock() + 8
		while os.clock() < by and not (SceneFigure.isDressed(character) and SceneFigure.isDressed(santaFrom)
			and (design == nil or designModel() ~= nil or os.clock() > by - 8 + DESIGN_WAIT)) do
			task.wait(0.1)
		end

		-- A model of these parts, laid side by side if there are two, `wide` studs across.
		local function gathered(parts: { BasePart }, wide: number, together: boolean?): Model
			local made = make("Model", { Name = "Piece" })
			local widest = 0.1
			for i, part in ipairs(parts) do
				local copy = part:Clone()
				for _, d in ipairs(copy:GetDescendants()) do
					if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") then
						d:Destroy()
					end
				end
				copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.CastShadow, copy.Transparency = true, false, false, false, false, 0
				copy.LocalTransparencyModifier = 0
				if together then
					copy.CFrame = parts[1].CFrame:ToObjectSpace(part.CFrame)
				else
					copy.CFrame = CFrame.new(if #parts == 2 then (i - 1.5) * part.Size.X * 1.25 else 0, 0, 0)
				end
				widest = math.max(widest, (if #parts == 2 and not together then 2.25 else 1) * part.Size.X, part.Size.Y, part.Size.Z)
				copy.Parent = made
			end
			made.WorldPivot = CFrame.identity
			made:ScaleTo(wide / widest)
			return made
		end
		local function piece(of: string, wide: number, plain: Color3?): Model
			local parts: { BasePart } = {}
			for _, name in ipairs(PIECES[of] or {}) do
				local worn = santaFrom:FindFirstChild(name, true)
				if worn and worn:IsA("BasePart") then
					table.insert(parts, worn)
				end
			end
			local made = gathered(parts, wide)
			if plain then
				for _, part in ipairs(made:GetChildren()) do
					if part:IsA("MeshPart") then
						local look = part:FindFirstChildOfClass("SurfaceAppearance")
						if look then
							look:Destroy()
						end
						part.TextureID, part.Material, part.Color = "", Enum.Material.Fabric, plain
					end
				end
			end
			return made
		end
		local function prizeModel(wide: number): Model
			if design then
				local from_ = designModel()
				local part = from_ and from_:FindFirstChild(if design.kind == "Bar" then "BarSkin" else "Plate_25")
				if part and part:IsA("BasePart") then
					return gathered({ part }, if design.kind == "Bar" then wide * 1.7 else wide)
				end
				return gathered({ models:FindFirstChild("Gift_Red") :: BasePart }, wide)
			elseif slot == "Accessory" then
				local parts: { BasePart } = {}
				for _, d in ipairs(santaFrom:GetDescendants()) do
					if d:IsA("BasePart") and string.sub(d.Name, 1, #HAT) == HAT then
						table.insert(parts, d)
					end
				end
				return gathered(parts, wide, true)
			end
			return piece(slot or "Belt", wide)
		end
		local moveWorld = SantaWorld.build({ folder = folder, place = place, models = models, piece = piece, prize = prizeModel })

		-- You, and Santa.
		SceneFigure.waitDressed({ character }, 4)
		local hero = SceneFigure.copy(character, 1, folder)
		SceneFigure.show(hero.model) -- (the real one may be hidden: the crate has just swallowed it)
		if started then
			started()
		end
		local heroRoot = SceneFigure.rootHeight(hero)
		local heroAfter: SceneFigure.Figure? = nil
		local asked = false
		local santa = SceneFigure.copy(santaFrom, S, folder, SANTA_HEAD)
		local santaRoot = SceneFigure.rootHeight(santa)
		santa.root.CFrame = nowhere
		SceneFigure.openHands(santa, true)
		local fromHead = santaFrom:FindFirstChild("Head") :: BasePart
		-- (his humanoid scales what he wears on his head a second time: his hat is a copy of its own, like his beard, and both
		--  are set on his head every frame)
		local headScale = S * SANTA_HEAD
		local hat: { { part: BasePart, offset: CFrame } } = {}
		for _, d in ipairs(santa.model:GetDescendants()) do
			if d:IsA("BasePart") and string.sub(d.Name, 1, #HAT) == HAT then
				d:Destroy()
			end
		end
		for _, d in ipairs(santaFrom:GetDescendants()) do
			if d:IsA("BasePart") and string.sub(d.Name, 1, #HAT) == HAT then
				local part = d:Clone()
				part:ClearAllChildren()
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = true, false, false, false, 0
				part.Size = d.Size * headScale
				part.CFrame = nowhere
				part.Parent = folder
				if string.find(d.Name, "Fur") or string.find(d.Name, "Pom") then
					part.Color = Color3.new(1, 1, 1)
				end
				local off = fromHead.CFrame:ToObjectSpace(d.CFrame)
				table.insert(hat, { part = part, offset = CFrame.new(off.Position * headScale) * off.Rotation })
			end
		end
		local function model(name: string, scale: number, material: Enum.Material?): MeshPart
			local part = (models:FindFirstChild(name) :: MeshPart):Clone()
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			part.Material = material or Enum.Material.SmoothPlastic
			part.Color = Color3.new(1, 1, 1) -- (its colours are painted on: the default grey would darken them)
			part.Size *= scale
			part.CFrame = nowhere
			part.Parent = folder
			return part
		end
		local beardScale = headScale * fromHead.Size.X / 1.2
		local beard = model("Santa_Beard", beardScale)
		local box, lid = model("Box_Base", 1), model("Box_Lid", 1)

		-- What was in the box, big; and for plates or a bar, the loaded bar that lands in front of you.
		local floating = prizeModel(if design and design.kind == nil then 2.4 else 2.7)
		floating.Parent = folder
		local asMade = floating:GetScale() -- (1 = the size it is worn at)
		local loaded: { { part: BasePart, offset: CFrame } } = {}
		local plain = models:FindFirstChild(Config.BarName)
		local own = designModel()
		if design and plain and own then
			local shaft = plain:FindFirstChild("Bar_Shaft") :: BasePart
			local function add(source: Instance?, offset: CFrame, size: Vector3?)
				if source and source:IsA("BasePart") then
					local part = source:Clone()
					part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = true, false, false, false, 0
					part.Size = size or part.Size
					part.CFrame = nowhere
					part.Parent = folder
					table.insert(loaded, { part = part, offset = offset })
				end
			end
			if design.kind == "Bar" then
				add(own:FindFirstChild("BarSkin"), CFrame.new(0, own:GetAttribute("Rise") or 0, 0))
			else
				for _, name in ipairs({ "Bar_Shaft", "Bar_Sleeves", "Bar_EndCaps", "Bar_EndCapLogos" }) do
					local part = plain:FindFirstChild(name)
					if part and part:IsA("BasePart") then
						add(part, shaft.CFrame:ToObjectSpace(part.CFrame))
					end
				end
			end
			local plates = if design.kind == "Bar" then plain else own
			local middle = (if design.kind == "Bar" then shaft else plates:FindFirstChild("Plate_25")) :: BasePart
			for _, side in ipairs({ 1, -1 }) do
				local x = BarLoad.SleeveStart
				local turn = if side == 1 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
				for i = 1, 3 do
					local plate = BarLoad.Plates[if i < 3 then 1 else 3]
					local source = plates:FindFirstChild(plate.part)
					if source and source:IsA("BasePart") then
						add(source, CFrame.new(side * (x + plate.thickness / 2), 0, 0) * turn, V(plate.thickness, source.Size.Y, source.Size.Y))
						x += plate.thickness
					end
				end
				local collar = plates:FindFirstChild("Collar_Lock")
				if collar and collar:IsA("BasePart") then
					add(collar, CFrame.new(side * (x + collar.Size.X / 2), middle.CFrame:ToObjectSpace(collar.CFrame).Y, 0) * turn)
				end
			end
		end

		local function spotted(at: Vector3, box_: Vector3, props: { [string]: any }): (Part, ParticleEmitter)
			local spot = make("Part", { Name = "Spot", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1,
				Size = box_, CFrame = place * CFrame.new(at), Parent = folder })
			local e: ParticleEmitter = make("ParticleEmitter", { Texture = "rbxasset://textures/particles/sparkles_main.dds", LightEmission = 1, LightInfluence = 0,
				Enabled = false, Color = ColorSequence.new(rgb(255, 240, 190), rgb(255, 190, 80)) })
			for key, value in pairs(props) do
				(e :: any)[key] = value
			end
			e.Parent = spot
			return spot, e
		end
		local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
		-- (snow kicked up by your feet, and thrown off you when it lands)
		local kickSpot, kick = spotted(V(0, 0.3, -56), V(1.4, 0.2, 1.4), { Texture = SMOKE, LightEmission = 0.4, Rate = 26, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(2, 5),
			Size = NumberSequence.new(0.35, 1.1), Color = ColorSequence.new(rgb(236, 244, 255)), Transparency = NumberSequence.new(0.5, 1), SpreadAngle = Vector2.new(60, 60), Drag = 3 })
		local _, landed = spotted(YOU_AT + V(0, 2.6, 0), V(2, 3.4, 2), { Texture = SMOKE, LightEmission = 0.5, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(9, 20),
			Size = NumberSequence.new(0.8, 2.6), Color = ColorSequence.new(rgb(240, 247, 255)), Transparency = NumberSequence.new(0.35, 1), SpreadAngle = Vector2.new(180, 40), Drag = 4 })
		local boxSpot, gold = spotted(GIVE_AT + V(0, 2.4, 0), V(3, 0.5, 3), { Rate = 90, Lifetime = NumberRange.new(0.7, 1.5), Speed = NumberRange.new(5, 14), Size = NumberSequence.new(0.5, 0),
			SpreadAngle = Vector2.new(26, 26) })
		local trailSpot, trail = spotted(V(0, 4, 0), V(1.8, 1.4, 1.8), { Rate = 34, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(0.5, 2.5), Size = NumberSequence.new(0.34, 0),
			SpreadAngle = Vector2.new(180, 180) })
		local _, party = spotted(YOU_AT + V(0, 9, 2), V(22, 1, 14), { Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(2, 6), LightEmission = 0.4, Size = NumberSequence.new(0.26, 0.14),
			SpreadAngle = Vector2.new(60, 60), Acceleration = V(0, -5, 0), EmissionDirection = Enum.NormalId.Bottom,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 90, 90)), ColorSequenceKeypoint.new(0.5, rgb(255, 226, 140)), ColorSequenceKeypoint.new(1, rgb(120, 230, 150)) }) })
		local lamp = make("PointLight", { Color = rgb(255, 214, 130), Brightness = 0, Range = 26, Shadows = false, Parent = boxSpot })
		-- The light in the open box, and the way out behind you.
		local beam = make("Part", { Name = "Beam", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon,
			Color = rgb(255, 232, 170), Size = V(3.5, 0.2, 3.5), CFrame = nowhere, Parent = folder })
		local way = make("Part", { Name = "WayOut", Shape = Enum.PartType.Ball, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Material = Enum.Material.Neon, Color = LAST_LIGHT, Transparency = 1, Size = Vector3.one, CFrame = place * CFrame.new(YOU_AT + V(0, 9, 44)), Parent = folder })

		local soundBy = os.clock() + SOUND_WAIT
		while not track.IsLoaded and os.clock() < soundBy do
			task.wait()
		end

		-- What happens once, on its moment.
		local shake, flash = 0, 0
		local wearing = false
		local events = {
			{ 0, function()
				track:Play()
			end },
			{ 1.7, function()
				kick.Enabled = true
			end },
			{ T.In + 1.6, function()
				kick.Enabled = false
			end },
			{ T.Press, function()
				shake = 0.4
			end },
			{ T.Hammer, function()
				shake = 0.2
			end },
			{ T.Pop, function()
				gold.Enabled, trail.Enabled = true, true
				gold:Emit(70)
				flash, shake = 0.6, 0.3
			end },
			{ T.Yours, function()
				gold.Enabled = false
			end },
			{ T.On, function()
				local after = heroAfter
				if after then
					after.root.CFrame = hero.root.CFrame
					hero.model:Destroy()
					hero = after
				end
				if slot then
					floating.Parent = nil
					landed:Emit(60)
				else
					(landed.Parent :: BasePart).Size = V(8, 0.6, 2)
					;(landed.Parent :: BasePart).CFrame = place * CFrame.new(BAR_AT + V(0, 0.4, 0))
					landed:Emit(80)
				end
				trail.Enabled = false
				shake, flash = if slot then 0.4 else 0.75, 0.7
				wearing = true
			end },
			{ T.On + 0.15, function()
				party:Emit(150)
			end },
		} :: { { any } }
		local nextEvent = 1

		while os.clock() - quietFrom < 0.5 + DARK_SECONDS do
			task.wait()
		end
		camera:SetAttribute(NO_SMOOTH, true)
		local t = 0
		local beat = 1 / 60
		local joined = false
		local stride = 0
		local seen: Seen = { hero = heroAt(0), wide = if design then 1.34 else 1,
			tall = heroRoot + (hero.model:FindFirstChild("Head") :: BasePart).Position.Y - hero.root.Position.Y + 0.7 }

		stepping = RunService.PreSimulation:Connect(function(dt: number)
			local held = if RunService:IsStudio() then Workspace:GetAttribute(HOLD) else nil
			if typeof(held) == "number" then
				t = held
			else
				beat += (math.min(dt, 1 / 15) - beat) * 0.12
				t += beat
				if track.IsPlaying and track.TimePosition > 0 then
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
			flash = math.max(0, flash - dt * 2)
			if slot and t > T.Santa and heroAfter == nil and not asked then
				local worn = dressed()
				if worn then
					asked = true
					local made, copy = pcall(SceneFigure.copy, worn, 1, folder)
					if made then
						SceneFigure.show(copy.model)
						copy.root.CFrame = place * CFrame.new(YOU_AT + V(0, 3, 70))
						heroAfter = copy
					end
				end
			end
			moveWorld(t)

			-- ---- you
			local set, legs = SceneFigure.set, SceneFigure.legs
			local at = heroAt(t)
			local speed = if t >= T.Santa and t < T.Santa + 0.06 then 6 else (heroAt(t + 0.03) - heroAt(t - 0.03)).Magnitude / 0.06
			local walking = math.clamp(speed / 5, 0, 1)
			local jog = math.clamp((speed - 6.4) / 2, 0, 1)
			stride = at.Z * 2 * math.pi / (5.0 + 0.9 * jog)
			local breath = math.sin(t * 2.4)
			local getUp = 1 - ease(0.7, 1.7, t)
			local up = ease(1.0, 2.2, t) * (1 - 0.35 * ease(T.In, T.In + 1, t)) * (1 - ease(T.Line - 0.4, T.Line + 0.4, t))
			-- (looking about on the way in, then at each machine as you pass it: they are on your right)
			local about = 24 * ease(T.In + 1.6, T.In + 2.3, t) - 62 * ease(T.In + 3.2, T.In + 4.0, t) + 28 * ease(T.Press + 0.9, T.Press + 1.5, t)
				- 26 * ease(T.Stripe - 0.8, T.Stripe - 0.2, t) + 24 * ease(T.Stripe + 0.7, T.Stripe + 1.2, t) - 22 * ease(T.Hammer - 0.5, T.Hammer, t)
				+ (58 - 24) * ease(T.Santa - 0.1, T.Santa, t)
			local duck = ease(T.Press - 0.04, T.Press + 0.1, t) * (1 - ease(T.Press + 0.3, T.Press + 0.8, t))
			local jump = ease(T.Pop, T.Pop + 0.12, t) * (1 - ease(T.Pop + 0.3, T.Pop + 0.9, t))
			local high = ease(T.Santa + 0.6, T.Santa + 1.6, t) * (1 - 0.55 * ease(T.Give, T.Give + 1.2, t)) * (1 - ease(T.Box - 0.1, T.Box, t))
				+ 0.9 * ease(T.Pop + 0.3, T.Pop + 1.4, t) * (1 - ease(T.On - 0.1, T.On + 0.1, t))
			local reach = ease(T.Give + 0.7, T.Give + 1.6, t) * (1 - ease(T.Pop, T.Pop + 0.2, t))
			local joy = ease(T.Pop + 0.9, T.Pop + 1.4, t) * (1 - ease(T.On - 0.45, T.On - 0.1, t))
			local touch = if slot then ease(T.On + 0.25, T.On + 0.55, t) * (1 - ease(T.On + 0.9, T.On + 1.15, t)) else 0
			local flex = ease(T.On + (if slot then 0.95 else 0.4), T.On + (if slot then 1.25 else 0.8), t) * (1 - ease(T.Pull, T.Pull + 0.15, t))
			local pulled = math.clamp((t - T.Pull) / (T.Out - T.Pull), 0, 1.2)
			local gone = pulled * pulled
			local jolt = if wearing then math.exp(-(t - T.On) * 5) * math.sin(math.min((t - T.On) * 9, math.pi)) else 0
			-- (happy little jumps while it floats up, and once it is yours)
			local hops = 0.55 * math.abs(math.sin((t - T.Pop - 0.9) * 6.6)) * joy
			local bob = walking * (0.05 + 0.1 * jog) * (1 - math.cos(stride * 2)) - 0.1 * walking
			hero.root.CFrame = place * CFrame.new(at + V(0, heroRoot + bob + hops + 8 * gone, 36 * gone + 0.35 * jolt))
				* CFrame.Angles(rad(34 * ease(0, 0.6, pulled) - (3 + 5 * jog) * walking), 0, 0)
			legs(hero, 0.55 * getUp + 0.3 * duck + 0.18 * jump + 0.12 * jolt + 0.2 * math.min(1, pulled * 3), 0, 26 * getUp + 14 * duck + 10 * jolt - 6 * jump)
			set(hero, "Waist", 1.4 * breath - 8 * getUp - 6 * jolt + 3 * high, 7 * walking * math.sin(stride))
			set(hero, "Neck", 20 * up + 13 * high - 10 * getUp - 4 * jolt + 6 * joy, about * (1 - 0.6 * duck) - 7 * walking * math.sin(stride))
			for _, side in ipairs({ "Left", "Right" }) do
				local out = if side == "Right" then 1 else -1
				local swing = math.sin(stride + (if out > 0 then math.pi else 0))
				local lift = math.max(0, math.cos(stride + (if out > 0 then math.pi else 0)))
				if walking > 0 then
					SceneFigure.blend(hero, { [side .. "Hip"] = { 8 + 5 * jog + (23 + 9 * jog) * swing }, [side .. "Knee"] = { -9 - (38 + 26 * jog) * lift - 6 * math.max(0, swing) },
						[side .. "Ankle"] = { 4 + 10 * lift - 5 * swing } }, walking)
				end
				set(hero, side .. "Shoulder", 7 - (18 + 10 * jog) * swing * walking + 2 * breath * (1 - walking) + 24 * getUp + 30 * jump + 88 * math.min(1, pulled * 2.5), 0,
					out * (10 - 3 * walking + 16 * getUp + 22 * jump + 26 * jolt))
				set(hero, side .. "Elbow", 14 + (14 + 44 * jog) * walking + 26 * getUp + 22 * jump)
				set(hero, side .. "Wrist", 0)
			end
			SceneFigure.blend(hero, POSES.Duck, duck)
			SceneFigure.blend(hero, POSES.Reach, reach)
			SceneFigure.blend(hero, POSES.Joy, joy)
			SceneFigure.blend(hero, POSES.Touch, touch)
			SceneFigure.blend(hero, POSES.Flex, flex)
			local mood = 1
			while FACES[mood + 1] and t >= FACES[mood + 1][1] do
				mood += 1
			end
			SceneFigure.face(hero, FACES[math.max(1, mood - 1)][2], FACES[mood][2], ease(0, 0.18, t - FACES[mood][1]))
			seen.hero = (place:Inverse() * hero.root.CFrame).Position - V(0, heroRoot, 0)
			kickSpot.CFrame = place * CFrame.new(at + V(0, 0.2, 0.4))

			-- ---- Santa: kneeling at the end of the belt with the box; up, laughing; down again to hold it out to you
			if t < T.Doors then
				santa.root.CFrame, beard.CFrame, box.CFrame, lid.CFrame = nowhere, nowhere, nowhere, nowhere
				floating:PivotTo(nowhere)
				return
			end
			local turn = ease(T.Lid + 0.3, T.Laugh + 0.5, t)
			local stand = ease(T.Lid + 0.25, T.Laugh + 0.4, t) * (1 - ease(T.Give, T.Give + 1.2, t)) + (if t >= T.Yours then 1 else 0) -- (behind the camera by then)
			local kneel = 1 - stand
			local target = (SantaWorld.BeltEnd * V(1, 0, 1) + V(0, 0, -2)):Lerp(YOU_AT, turn)
			-- (each HO shakes him, and he rocks back with it; then with the words)
			local laugh = 0
			for i, second in ipairs({ 0.3, 0.85, 1.2, 4.8, 5.25 }) do
				local since = t - T.Laugh - second
				laugh += if since > 0 then math.exp(-since * 7) * math.sin(math.min(since * 14, math.pi)) * (if i < 4 then 1 else 0.6) else 0
			end
			local talking = ease(T.Laugh, T.Laugh + 0.3, t) * (1 - ease(T.Give, T.Give + 0.5, t))
			local shaking = 0.5 + 0.5 * math.sin(t * 1.7)
			santa.root.CFrame = place * CFrame.lookAt(SANTA_AT, V(target.X, 0, target.Z)) * CFrame.new(0, santaRoot + 0.22 * laugh, if t >= T.Yours then 9 else 0)
			local lean = (1 - stand) * (16 + 6 * ease(T.Give, T.Give + 1.2, t))
			legs(santa, 0.07 * laugh, kneel, 0.4 * lean + 3 * laugh)
			set(santa, "Waist", -lean + 7 * talking + 5 * laugh + 0.8 * math.sin(t * 2), 3 * math.sin(t * 1.1) * talking)
			set(santa, "Neck", -8 * kneel - 10 * talking + 9 * laugh, 5 * math.sin(t * 1.3) * talking, (3 * shaking - 1.5) * talking)
			local chest = ArmReach.chest(santa.root, santa.joints)
			local headAt = ArmReach.head(santa.root, santa.joints)
			if headAt then
				beard.CFrame = headAt * CFrame.Angles(0, math.pi, 0) * CFrame.new(OFFS.Santa_Beard * beardScale)
				for _, one in ipairs(hat) do
					one.part.CFrame = headAt * one.offset
				end
			end
			local frame = santa.root.CFrame
			local ahead, right = frame.LookVector, frame.RightVector
			local yaw = frame.Rotation
			local middle = if chest then chest.Position else frame.Position
			local onFloor = place * (V(SantaWorld.BeltEnd.X, 0.15, SantaWorld.BeltEnd.Z - 2.7))
			local atChest = middle + ahead * 1.75 * S - Vector3.yAxis * (0.95 * S + 1.3)
			local held_ = onFloor:Lerp(atChest, ease(T.Lid + 0.2, T.Laugh + 0.5, t)):Lerp(place * GIVE_AT, ease(T.Give, T.Give + 1.3, t)):Lerp(atChest, if t >= T.Yours then 1 else 0)
			local shiver = if t > T.Pop - 0.75 and t < T.Pop then 0.05 * math.sin(t * 60) * ease(T.Pop - 0.75, T.Pop - 0.1, t) else 0
			local boxAt = CFrame.new(held_ + right * shiver) * yaw
			box.CFrame = boxAt * CFrame.new(OFFS.Box_Base)

			local open = t - T.Pop
			local lidAt
			if open > 0 then
				lidAt = place * CFrame.new(GIVE_AT + V(5.5 * open, 2.5 + 24 * open - 17 * open * open, -2.5 * open)) * yaw * CFrame.Angles(open * 5, 0, open * 3.4)
			else
				local off = 1 - ease(T.Lid - 0.32, T.Lid, t)
				lidAt = boxAt * CFrame.new(-2.2 * off, 2.45 + 2.9 * off + 0.12 * math.max(0, shiver * 20), 0) * CFrame.Angles(0, 0, rad(14 * off))
			end
			lid.CFrame = if open > 1.7 then nowhere else lidAt * CFrame.new(OFFS.Box_Lid)
			-- (one hand on each side of the box; the left one brings the lid, and pats the bow down)
			local pat = ease(T.Bow - 0.3, T.Bow - 0.03, t) * (1 - ease(T.Bow + 0.06, T.Bow + 0.4, t))
			local onLid = 1 - ease(T.Lid + 0.02, T.Lid + 0.3, t)
			for _, side in ipairs({ "Right", "Left" }) do
				local out = if side == "Right" then 1 else -1
				local x = right * out
				set(santa, side .. "Shoulder", 20, 0, out * 14)
				set(santa, side .. "Elbow", 40)
				set(santa, side .. "Wrist", 0)
				local spot = (boxAt * CFrame.new(out * 2.5, 1.1, 0)).Position
				local palm, fingers = -x, ahead - Vector3.yAxis * 0.25
				if side == "Left" then
					spot = spot:Lerp((lidAt * CFrame.new(-2.6, 0.4, 0)).Position, onLid):Lerp((boxAt * CFrame.new(-0.4, 5.1 - 0.5 * pat, 0)).Position, pat)
					palm = palm:Lerp(-Vector3.yAxis + x * 0.01, pat)
				end
				ArmReach.place(santa.root, santa.joints, side, spot, x * 1.1 - Vector3.yAxis * 0.6, fingers, palm, 1)
			end

			-- ---- yours: off the belt into the box, up out of it again, and onto you
			local dropped = math.clamp((t - T.Drop) / 0.34, 0, 1)
			if t < T.Drop or (t >= T.Lid and t < T.Pop) then
				floating:PivotTo(nowhere)
			elseif t < T.Lid then
				local fromBelt = place * (SantaWorld.BeltEnd + V(0, 0.9, 0))
				local spot = fromBelt:Lerp(held_ + V(0, 1.3, 0), dropped) + V(0, 2.2 * dropped * (1 - dropped), 0)
				floating:PivotTo(CFrame.new(spot) * CFrame.Angles(-1.2 * dropped, 0, 0))
			elseif t < T.Yours or floating.Parent then
				local rise = ease(T.Pop, T.Pop + 1.7, t)
				local spot = (GIVE_AT + V(0, 1.3, 0)):Lerp(if design and design.kind == "Bar" then V(-3.4, 9.2, -201.6) else V(-4.2, 7.5, -202.2), rise) + V(0, 0.14 * math.sin(t * 2.2) * rise, 0)
				-- (a plate shows you its face, a bar its whole length)
				local shown = if design and design.kind == nil then 22 elseif design and design.kind == "Bar" then 80 else 64
				local face = CFrame.Angles(0, rad(shown) + (1 - rise) * 7 + 0.35 * math.sin(t * 0.9), 0)
				if t < T.Yours then
					floating:ScaleTo(asMade * (1 + 0.4 * rise))
				else
					-- (seen from in front of you now: it comes down out of the air)
					local fly = math.clamp((t - T.Yours - 0.72) / (T.On - T.Yours - 0.72), 0, 1)
					fly = fly * fly * (1.5 - 0.5 * fly)
					spot = (YOU_AT + V(0, 7.2 + 0.1 * math.sin(t * 2.2), -1.6)):Lerp(YOU_AT + V(0, heroRoot + (LANDS[slot or ""] or 0), 0), fly)
					face = CFrame.Angles(0, math.pi * 2 * (1 - fly) + 0.2, 0)
					if slot then
						floating:ScaleTo(asMade + (1.1 - asMade) * fly)
					elseif design and fly > 0.02 then
						spot = V(0, -900, 0) -- (from here it is the loaded bar that comes down)
					end
				end
				floating:PivotTo(place * CFrame.new(spot) * face)
				trailSpot.CFrame = place * CFrame.new(spot)
			end
			if loaded[1] then
				local fall = math.clamp((t - T.On + 0.62) / 0.62, 0, 1)
				local since = math.max(0, t - T.On)
				local bounce = 0.32 * math.abs(math.sin(since * 9)) * math.exp(-since * 5.5)
				local bar = if fall <= 0 then nowhere else place * CFrame.new(BAR_AT + V(0, 1 + 15 * (1 - fall * fall) + bounce, 0)) * CFrame.Angles(0.8 * (1 - fall), 0, 0)
				for _, one in ipairs(loaded) do
					one.part.CFrame = bar * one.offset
				end
			end

			-- the light in the box, and out of it
			local lit = ease(T.Pop - 0.02, T.Pop + 0.15, t) * (1 - ease(T.Yours - 0.5, T.Yours + 0.2, t))
			beam.CFrame = if lit > 0.01 then boxAt * CFrame.new(0, 1.6, 0) else nowhere
			boxSpot.CFrame = CFrame.new(boxAt.Position + V(0, 2.4, 0))
			lamp.Brightness = 0.14 * lit + 0.3 * flash
			local opened = ease(T.Pull - 0.25, T.Out - 0.1, t)
			way.Transparency = if opened > 0 then 0 else 1
			way.Size = Vector3.one * (0.5 + 34 * opened)

			glow.inside = ease(T.Open, T.In + 1.6, t)
			glow.exposure = 0.25 * ease(T.Light - 0.1, T.Light + 0.3, t) * (1 - ease(T.Light + 0.4, T.Light + 2.2, t)) + 0.35 * flash

			-- his words
			local said, since = "", 0
			for _, one in ipairs(Config.Words) do
				if t >= one[1] then
					said, since = one[2], t - one[1]
				end
			end
			if said ~= "" then
				line.Text = said
			end
			local show = if said ~= "" then math.min(1, since * 8) else math.max(0, 1 - since * 4)
			if t < Config.Words[1][1] then
				show = 0
			end
			line.TextTransparency, edge.Transparency = 1 - show, 1 - show
		end)

		RunService:BindToRenderStep(CAMERA_NAME, Enum.RenderPriority.Camera.Value + 3, function()
			local shot = SHOTS[1]
			for _, one in ipairs(SHOTS) do
				if t >= one.from then
					shot = one
				end
			end
			local eye, at, lens = shot.view(t, seen)
			local s = shake * shake * 0.9
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = place * CFrame.lookAt(eye, at) * CFrame.Angles(rad(s * math.noise(t * 7, 1.5)), rad(s * math.noise(t * 7, 5.5)), rad(s * math.noise(t * 6, 9.5)))
			camera.Focus = place * CFrame.new(at)
			-- (the main light comes from behind the camera, so whoever is in the picture has their front lit)
			glow.tilt = 78 * ease(0, 0.8, -camera.CFrame.LookVector.Z)
			Lighting.GeographicLatitude = glow.tilt
			camera.FieldOfView = lens
			-- the cover: out of the white at first, into the last light at the end
			local white, last = 1 - ease(0.1, 1.5, t), ease(T.Out - 0.32, T.Out - 0.03, t)
			cover.BackgroundColor3 = if last > 0 then LAST_LIGHT else SNOW_WHITE
			cover.BackgroundTransparency = 1 - math.max(white, last)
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
	cover.BackgroundColor3 = LAST_LIGHT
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

return SantaFactory
