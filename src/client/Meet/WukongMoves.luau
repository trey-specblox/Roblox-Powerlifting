--!strict
--[[
	WukongMoves
	Client / Meet

	The celebration THE KING WAKES of the Golden King set (References/Sun Wukong Study.md): ONE shout (user 2026-12-25: "just
	have it where he does his final yell, then instant transmissions out").

		the breath   wide and low, arms crossed; the floor trembles, small stones lift; the camera comes in on the face
		the yell     the arms fling open: gold fire, cracks, slabs of floor in the air, the hair goes white, the ring, and the
		             golden king stands behind them. They raise a fist, and so does he
		after        the slabs drop, he fades; WukongLeaves.CloudLeave takes them from there, two fingers already on the way up

	PERFORMANCE: see WukongKit; at most one full bright flash a second.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))
local WukongKit = require(script.Parent:WaitForChild("WukongKit"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix
local during = SenpuKit.during

-- In seconds (5.2 in all: CelebrationConfig TheKingWakes; art/scripts/make_wukong_sound.py)
local BREATH, YELL, RAISE, DROPS, SOFT = 0.55, 1.55, 3.00, 4.35, 4.80
local HANG, WAIST, DOWN, AHEAD = WukongKit.HANG, WukongKit.WAIST, WukongKit.DOWN, WukongKit.AHEAD

local WukongMoves = {}

-- How far the great one reaches behind his middle, and his chest before it, at size 1 (measured: SetSceneProps' KingGiant).
local KING_BACK, KING_CHEST = 2.95, 1.9

-- How far behind the lifter the first real wall or screen stands (people, racks and the unseen fences don't count); nil = none near.
local function wallBehind(base: CFrame, size: number, skip: { Instance }): number?
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, skip
	local from = base * CFrame.new(0, 6 * size, 0)
	for _ = 1, 24 do
		local hit = Workspace:Blockcast(from, V(7 * size, 9 * size, 0.4), base:VectorToWorldSpace(V(0, 0, 34)), params)
		if hit == nil then
			return nil
		end
		local by = hit.Instance.Size
		if math.max(by.X, by.Z) >= 8 and by.Y >= 5 and string.find(hit.Instance.Name, "Fence") == nil then
			return hit.Distance - 0.6
		end
		params:AddToFilter(hit.Instance)
	end
	return nil
end

local function TheKingWakes(context: any): any
	local figure: Model, body, base: CFrame, folder: Folder = context.figure, context.body, context.base, context.folder
	local k: number = context.size
	local own = Players.LocalPlayer.Character == figure
	local head0 = figure:FindFirstChild("Head") :: BasePart?
	local face = { face = head0 and head0:FindFirstChildOfClass("FaceControls") } :: any
	local once = SenpuKit.onces()
	local aura, bolts = WukongKit.aura(context), WukongKit.bolts(folder, figure)
	local slabs = WukongKit.slabs(context)
	local rock, count = WukongKit.rocks(context)
	local giant = WukongKit.giant(context)
	local ring, ring2 = WukongKit.wave(context), WukongKit.wave(context)
	local cracks = ShadowKit.cracks(folder, k * 1.5, 5)
	local dust, bursts = SenpuKit.dust(folder, k), ShadowKit.bursts(folder, k)
	local look, lookOff = WukongKit.look()
	-- (whoever wears The White Mane has it on already: it lies down first)
	local wears = figure:FindFirstChild("MonkeyFire_Hair", true) ~= nil
	local mane, maneOff = WukongKit.mane(context)
	local lampAt = Tools.spot(folder, "KingLight")
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = Color3.fromRGB(255, 196, 96), 30, 0, false
	lamp.Parent = lampAt

	-- Rocks: where each hangs round him, and how it flies at the end
	local dice = Random.new(8)
	local rocks = {}
	for i = 1, count do
		local a = i / count * math.pi * 2 + dice:NextNumber(-0.25, 0.25)
		rocks[i] = { a = a, far = dice:NextNumber(3.6, 7.0), high = dice:NextNumber(1.6, 8.5), size = dice:NextNumber(0.16, 0.42), late = dice:NextNumber(0, 0.5), turn = dice:NextNumber(-2, 2) }
	end

	local CROSSED, UPWARD = V(-0.92, 0.02, -1.22), V(-0.75, 0.65, 0.05)
	local OPEN, OUTWARD = V(1.35, -0.55, 0.15), V(0.9, -0.45, -0.1)
	local function arms(crossed: Vector3, wind: { any }, high: { any }): { { any } }
		return {
			{ 0, HANG, DOWN }, { 0.22, V(0.75, -0.9, -0.9), V(0.2, -0.4, -1) }, { BREATH, V(-0.85, 0.05, -1.30) + crossed, UPWARD }, { YELL - 0.10, CROSSED + crossed, UPWARD },
			{ YELL + 0.14, OPEN, OUTWARD }, { RAISE - 0.40, OPEN, OUTWARD }, { RAISE - 0.12, wind[1], wind[2] }, { RAISE + 0.14, high[1], high[2] }, { DROPS, high[1], high[2] }, { SOFT, HANG, DOWN },
		}
	end
	local RIGHT = arms(Vector3.zero, { V(0.85, -0.25, -0.55), V(0.3, 0.6, -0.4) }, { V(0.22, 2.35, -0.30), V(0, 1, -0.05) })
	-- (the left forearm in front of the right one, not through it; its fist goes to the waist)
	local LEFT = arms(V(0.05, -0.10, -0.36), { WAIST, AHEAD }, { WAIST, AHEAD })

	-- How big the king can stand here: under this roof, before this wall
	local great, behind = 2.1 * k, 8.5 * k
	do
		local params = RaycastParams.new()
		params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { figure, folder }
		local roof = Workspace:Raycast(base * V(0, 6 * k, 3 * k), UP * 40, params)
		if roof then
			great = math.clamp((roof.Position.Y - base.Y) / 11.2, 1.25 * k, great)
		end
		-- (whole, before the wall: his back and mane stood in the stage's wall at Nationals, user 2026-12-26 "the big monster
		-- thing behind u is behind the wall, and gets covered". He comes nearer first, and is smaller only where that is not enough)
		local room = wallBehind(base, great, { figure, folder })
		if room then
			great = math.clamp((room - 1.0 * k) / (KING_BACK + KING_CHEST), 1.25 * k, great)
			behind = math.min(behind, room - KING_BACK * great)
		end
	end

	local function floats(t: number): number
		return 1.25 * k * ease(YELL, YELL + 0.7, t) * (1 - ease(DROPS, DROPS + 0.34, t) ^ 1.6)
	end

	local function step(t: number, dt: number, _: number)
		local shout = during(YELL - 0.05, YELL + 0.08, 3.75, 4.15, t)
		local wide = ease(0, 0.45, t) * (1 - ease(DROPS + 0.1, SOFT + 0.15, t))
		local gather = during(0.20, BREATH + 0.2, YELL - 0.02, YELL + 0.10, t)
		local open = during(YELL, YELL + 0.16, DROPS, SOFT, t)
		local out = ease(YELL, YELL + 0.5, t)
		local shiver = 0.024 * shout + 0.006 * gather
		local shake = shiver * k * math.sin(t * 83)
		-- The body --------------------------------------------------------------------------------------------------
		body:hips(V(shake, (-0.62 * wide - 0.24 * gather + 0.20 * open) * k, 0), 10 * wide + 14 * gather - 12 * open, 0, 0)
		body:spine(V(-6 * wide - 10 * gather + 15 * open + 5 * shout, 0, 0), V(6 * wide + 22 * shout * (1 - 0.4 * ease(RAISE, RAISE + 0.3, t)) - 5 * gather, 0, 0))
		body:stand(body.hipOut * mix(1.25, 2.15, wide), 0, mix(10, 24, wide))
		WukongKit.arm(body, "Right", RIGHT, t, shiver * 1.6)
		WukongKit.arm(body, "Left", LEFT, t, shiver * 1.6)
		local fists = t > 0.15 and t < SOFT - 0.15
		body:shape("Left", if fists then "Fist" else nil)
		body:shape("Right", if fists then "Fist" else nil)
		SenpuKit.lift(body, floats(t))
		if shout > 0.05 then
			SceneFigure.face(face, "grit", "scream", shout)
		elseif t < YELL then
			SceneFigure.face(face, "proud", "grit", ease(0, 0.4, t))
		else
			SceneFigure.face(face, "grit", "proud", ease(DROPS, SOFT, t))
		end

		-- The fire: a jump and a settle -----------------------------------------------------------------------------------
		local leap = if t < YELL then 0 else 0.45 * math.exp(-(t - YELL) * 3.2)
		-- (lower again after it: the king is behind it)
		local tall = 1.14 * ease(YELL - 0.02, YELL + 0.10, t) * (1 + leap) * (1 - 0.35 * ease(YELL + 0.3, YELL + 0.9, t))
		local gone = 1 - ease(DROPS + 0.1, SOFT + 0.2, t)
		aura(base + UP * (floats(t) * 0.8), (0.72 + 0.34 * tall) * k, tall * k, ease(YELL - 0.02, YELL + 0.08, t) * gone, t)
		bolts(open)
		lampAt.CFrame = base * CFrame.new(0, 4.5 * k + floats(t), -2.4 * k)
		lamp.Brightness = (3.8 * ease(YELL, YELL + 0.1, t) + 2 * leap) * gone
		-- The hair: white and up with the yell
		local up = ease(YELL - 0.03, YELL + 0.16, t) * (1 - ease(DROPS + 0.15, SOFT + 0.2, t))
		mane(if wears then mix(0.12, 1, up) else up, t)

		-- The floor -------------------------------------------------------------------------------------------------------
		cracks(base.Position, clamp01((t - YELL) / 0.4), ease(YELL, YELL + 0.08, t) * (1 - ease(DROPS + 0.2, 5.15, t)))
		slabs(t, ease(YELL, YELL + 0.05, t), function(i, far)
			local drop = 1 - clamp01((t - DROPS - 0.02 * i) / 0.30) ^ 2
			if far < 1.1 * k then
				return 0.10 * k * ease(YELL, YELL + 0.3, t) * drop -- (the ones under his feet stay)
			end
			return (2.0 + 0.22 * (i % 4) + 0.55 * (i % 3)) * k * ease(YELL + 0.02 * i, YELL + 0.7 + 0.03 * i, t) * drop
		end)
		for i, one in ipairs(rocks) do
			local rise = ease(0.35 + one.late, 1.6 + one.late, t)
			local fall = clamp01((t - DROPS - 0.1 * one.late) / 0.5) ^ 2
			local a = one.a + t * 0.16
			local far = mix(one.far, one.far * 1.7 + 1.5, out)
			local high = mix(0.1, one.high * mix(0.40, 1.25, out), rise) * (1 - fall) + 0.12
			rock(i, base * CFrame.new(math.cos(a) * far * k, (high + 0.12 * math.sin(t * 2 + i)) * k, math.sin(a) * far * k) * CFrame.Angles(t * one.turn, t * one.turn * 0.7, i), one.size * k * mix(1, 1.6, out),
				ease(0.25 + one.late, 0.5 + one.late, t) * (1 - ease(4.75, 5.1, t)))
		end
		once("yell", t >= YELL, function()
			dust(base.Position, 105)
			bursts.splash(base.Position, 60)
			SceneCamera.shake(2.65, 1.4, base.Position)
		end)
		once("raise", t >= RAISE + 0.08, function()
			SceneCamera.shake(1.4, 0.7, base.Position)
		end)
		once("drops", t >= DROPS + 0.30, function()
			dust(base.Position, 26)
			SceneCamera.shake(1.2, 0.5, base.Position)
		end)
		SceneCamera.rumble(0.10 * gather + 0.5 * shout, base.Position)
		local function wave(set: (Vector3, number, number) -> (), at: number, far: number)
			local a = clamp01((t - at) / 0.8)
			set(base.Position + UP * 0.1, mix(1.5, far, 1 - (1 - a) ^ 3) * k, if t >= at and a < 1 then 1 - ease(0.3, 1, a) else 0)
		end
		wave(ring, YELL, 15)
		wave(ring2, if t < RAISE then YELL + 0.22 else RAISE + 0.1, 11)

		-- The king behind them ----------------------------------------------------------------------------------------------
		local there = ease(YELL + 0.02, YELL + 0.55, t) * (1 - ease(DROPS - 0.05, SOFT + 0.1, t))
		local flung, raised = ease(YELL + 0.12, YELL + 0.6, t), ease(RAISE - 0.02, RAISE + 0.36, t)
		local size = great * mix(0.72, 1, ease(YELL, YELL + 0.7, t)) * (1 + 0.10 * ease(DROPS - 0.05, SOFT, t))
		giant(base * CFrame.new(0, -0.6 * k + 0.10 * k * math.sin(t * 1.7), behind), size, 0.78 * there,
			{ up = mix(mix(10, 24, flung), 168, raised), out = mix(mix(4, 42, flung), 6, raised), bend = mix(mix(70, 30, flung), 14, raised) },
			{ up = mix(mix(10, 24, flung), 18, raised), out = mix(mix(4, 42, flung), 16, raised), bend = mix(mix(70, 30, flung), 88, raised) },
			mix(-14, 12, flung) * (1 - 0.4 * raised))
		if own then
			look(0.80 * gather + 0.35 * open, 0.5 * ease(YELL, YELL + 0.1, t) * (1 - ease(DROPS, SOFT + 0.2, t)))
		end
	end

	-- One camera, always before him: slowly in on his face; with the yell it is thrown back until the great one is in the picture,
	-- and it comes back to him for the way off. The great one is taken from where nothing stands in the way (a rack, by the gym's watch spot).
	local wideTurn, wideFar = 0, 22
	if own then
		local places = {}
		for i, turn in ipairs({ 0, 22, -22, 38, -38, 54, -54 }) do
			places[i] = V(math.sin(math.rad(turn)) * 22, 2.2, -math.cos(math.rad(turn)) * 22)
		end
		local best, room = WukongKit.bestEye(base, base.Position + UP * 4 * k, k, places, { figure, folder })
		wideTurn, wideFar = math.deg(math.atan2(best.X, -best.Z)), math.max(22 * room, 13)
	end
	local greatHigh = 11.6 * great
	local wideLens = math.clamp(math.deg(2 * math.atan(greatHigh * 0.56 / (wideFar * k))), 44, 82)
	local function view(t: number): (Vector3, Vector3, number)
		local function round(turn: number, far: number, high: number, aim: number, lens: number, back: number?): (Vector3, Vector3, number)
			local a = math.rad(turn)
			return base * V(math.sin(a) * far * k, high * k, -math.cos(a) * far * k), base * V(0, aim * k, (back or 0) * k), lens
		end
		if t < YELL - 0.02 then
			local n = ease(0, YELL, t)
			local top = if head0 then base:PointToObjectSpace(head0.Position) else V(0, 4 * k, -k)
			return base * V(mix(3.4, 1.4, n) * k, top.Y - mix(0.2, 0.9, n) * k, top.Z - mix(10.6, 6.6, n) * k), base * V(top.X * 0.5, top.Y - mix(1.3, 0.35, n) * k, top.Z), 46
		end
		local n, in_ = ease(YELL - 0.02, YELL + 0.8, t), ease(DROPS - 0.25, 5.2, t)
		return round(mix(wideTurn + mix(4, -4, ease(YELL, DROPS, t)), 8, in_), mix(mix(12, wideFar, n), 13, in_), mix(mix(2.2, 1.8, n), 3.2, in_), mix(mix(5, greatHigh / k * 0.47, n), 3.7, in_),
			mix(mix(54, wideLens, n), 50, in_), mix(1.5, 0, in_))
	end

	local function clean()
		maneOff()
		lookOff()
		SceneFigure.face(face, "calm", "calm", 0)
	end
	return { step = step, view = view, clean = clean }
end

WukongMoves.TheKingWakes = TheKingWakes

return WukongMoves
