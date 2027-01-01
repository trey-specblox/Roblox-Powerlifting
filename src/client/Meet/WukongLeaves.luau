--!strict
--[[
	WukongLeaves
	Client / Meet

	How a lifter with ONE LEAP leaves the platform (EntranceConfig.Leaves; References/Sun Wukong Study.md):

		CloudLeave  after a good lift: two fingers to the brow, and they are gone in one curl of cloud. The same moment they
		            stand at the waiting spot, the fingers still up, and grin (user 2026-12-25: "instant transmissions out")
		KingRage    after a miss, out of the broken mountain (the scream was WukongFail's): arms folded, three stamps, and with
		            each a flat spotter springs up; a curl of cloud shuts on them. At the waiting spot the foot is still tapping
		CloudRack   the bar back in the rack in two snaps of cloud

	The server puts the body at the waiting spot while it is out of sight. Black over that moment for the lifter's own player.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local StageClear = require(WorldFolder:WaitForChild("StageClear"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))
local SpotterSquash = require(script.Parent:WaitForChild("SpotterSquash"))
local WukongFail = require(script.Parent:WaitForChild("WukongFail"))
local WukongKit = require(script.Parent:WaitForChild("WukongKit"))
local StationAnimationConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("StationAnimationConfig"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix
local during = SenpuKit.during
local HANG, WAIST, DOWN, AHEAD = WukongKit.HANG, WukongKit.WAIST, WukongKit.DOWN, WukongKit.AHEAD

local WukongLeaves = {}

-- What both exits have in common: gone at `gone`, there again at the waiting spot from `back`.
-- (`stays`: "all" = the rack and the spotters are part of the picture, "spotters" = only they are)
local function common(context: any, gone: number, back: number, stays: string?)
	local figure: Model = context.figure
	local own = figure == Players.LocalPlayer.Character
	local head = figure:FindFirstChild("Head") :: BasePart?
	local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart?
	local m = {
		body = context.body, k = context.size :: number, own = own, figure = figure, folder = context.folder, start = context.base :: CFrame,
		face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any, once = SenpuKit.onces(),
		dust = SenpuKit.dust(context.folder, context.size), hider = ShadowKit.hider(figure), eye = context.base.Position, aim = context.base.Position, lens = nil :: number?,
	}
	local giveBack: ((number) -> ())? = nil
	local cleared: { () -> () } = if own and root then { if stays == "all" then function() end else StageClear.rack(root, nil, stays == "spotters"), StageClear.screens() } else {}
	local function putBack()
		for _, undo in ipairs(cleared) do
			undo()
		end
		table.clear(cleared)
	end
	function m.film(lens: number)
		if own then
			giveBack = SceneCamera.take(function()
				return m.eye, m.aim, m.lens or lens
			end)
		end
	end
	function m.where(t: number, base: CFrame): string
		local held = typeof(Workspace:GetAttribute("ActedHold")) == "number"
		local moved = (base.Position - m.start.Position).Magnitude > 1.5 or (held and t > back - 0.2)
		if own then
			SceneCamera.black(ease(gone + 0.05, gone + 0.28, t) * (1 - ease(if moved then back - 0.15 else 98, if moved then back + 0.20 else 99, t)))
		end
		if t < gone then
			return "here"
		end
		if not moved or t < back then
			m.hider.hide(false)
			if moved then
				putBack()
			end
			return "away"
		end
		m.hider.unhide()
		return "home"
	end
	-- the camera at the waiting spot: the free place of these four, found once they are there
	local homeEye: Vector3?, homeRoom = nil, 1
	function m.home(base: CFrame, near: number)
		if (base.Position - m.start.Position).Magnitude > 1.5 and homeEye == nil then
			homeEye, homeRoom = WukongKit.bestEye(base, base.Position + UP * 4 * m.k, m.k, { V(-8.6, 5.4, -7.4), V(8.6, 5.4, -7.4), V(-4.5, 5.6, -9.5), V(4.5, 5.6, -9.5), V(-10, 5, -2), V(10, 5, -2) }, { figure, m.folder })
		end
		local eye = homeEye or V(-8.6, 5.4, -7.4)
		local chest = base.Position + UP * 4 * m.k
		m.eye = chest:Lerp(base * (eye * m.k * mix(1, 0.76, near)), homeRoom)
	end
	-- the hands on the hips, laughing (`u`), from wherever `from` had them
	function m.akimbo(base: CFrame, u: number, t: number, folded: boolean?)
		local body, k = m.body, m.k
		local chest: CFrame = body:chest()
		for _, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			local hung = chest * V(o * (body.shoulderOut + 0.42 * k), -1.72 * k, -0.30 * k)
			local to, fingers, palm
			if folded then
				-- (arms folded: the right forearm over the left)
				to = chest * V(-o * 0.42 * k, (if o > 0 then 0.02 else -0.16) * k, (if o > 0 then -1.42 else -1.16) * k)
				fingers, palm = chest:VectorToWorldSpace(V(-o, 0.12, 0.1)), chest:VectorToWorldSpace(V(0, -0.15, 1))
			else
				to = base * V(o * (body.hipOut + 0.62 * k), body.hip + 0.55 * k, -0.12 * k)
				fingers, palm = base:VectorToWorldSpace(V(-o * 0.55, -0.35, -0.7)), base:VectorToWorldSpace(V(-o * 0.6, -0.5, 0.3))
			end
			body:hand(which, hung:Lerp(to, u), chest:VectorToWorldSpace(V(o, -0.4, 0.4)), (-UP):Lerp(fingers, u).Unit, chest:VectorToWorldSpace(V(-o, 0, 0.05)):Lerp(palm, u).Unit, 1)
			body:shape(which, nil)
		end
	end
	function m.finish(step: (number, number, number) -> ()): any
		return { step = step, view = function()
			return m.eye, m.aim
		end, clean = function()
			putBack()
			m.hider.unhide()
			if giveBack then
				giveBack(0.5)
			end
			if own then
				SceneCamera.black(0)
			end
			SceneFigure.face(m.face, "calm", "calm", 0)
		end, over = false, fadeOut = 0.35 }
	end
	return m
end

function WukongLeaves.CloudLeave(context: any): any
	local BROW, GONE, BACK = 0.30, 0.68, 1.15
	local m = common(context, GONE, BACK)
	local body, k: number, start: CFrame = m.body, m.k, m.start
	local place, room = WukongKit.bestEye(start, start.Position + UP * 4 * k, k, { V(1.8, 3.2, -12.8), V(-1.8, 3.2, -12.8), V(5, 3.2, -11.5), V(-5, 3.2, -11.5), V(3, 5, -12) }, { m.figure, m.folder })
	m.film(50 + 26 * (1 - room))

	-- Standing easy, the right hand's fingers to the brow (`u`), the left hand on the hip
	local function pose(base: CFrame, u: number, t: number)
		body:hips(V(0, -0.05 * k, 0), 2, 0, 0)
		body:spine(V(3, 6 * u, 0), V(4 - 9 * u, -8 * u, 3 * u))
		body:stand(body.hipOut * 1.35, 0, 12)
		local chest: CFrame, head: CFrame = body:chest(), body:head()
		local hung = chest * V(body.shoulderOut + 0.42 * k, -1.72 * k, -0.30 * k)
		local brow = head * V(0.34 * k, 0.16 * k, -0.86 * k)
		-- (up in front of the chest, never through it)
		local way = hung:Lerp(brow, u) + chest.LookVector * 0.9 * k * math.sin(math.pi * u)
		body:hand("Right", way, chest:VectorToWorldSpace(V(1, -0.5, 0.1)), (-UP):Lerp(head:VectorToWorldSpace(V(-0.62, 0.78, 0.05)), u).Unit,
			chest:VectorToWorldSpace(V(-1, 0, 0.05)):Lerp(head:VectorToWorldSpace(V(-0.15, 0, 1)), u).Unit, 1)
		body:shape("Right", if u > 0.45 then "Point" else nil)
		WukongKit.arm(body, "Left", { { 0, HANG, DOWN }, { 0.4, HANG, DOWN } }, t)
	end

	local function step(t: number, _: number, _: number)
		local where = m.where(t, body:floor())
		if where == "here" then
			pose(start, ease(0, BROW, t), t)
			SceneFigure.face(m.face, "proud", "calm", ease(0.1, BROW, t))
			m.once("snap", t >= GONE - 0.13, function()
				WukongKit.snap(start, k, false, 0)
				SceneCamera.shake(0.8, 0.35, start.Position)
			end)
			m.eye = (start.Position + UP * 4 * k):Lerp(start * (place * k), room)
			m.aim = start.Position + UP * 3.7 * k
			return
		end
		if t < GONE + 0.28 then
			return -- (the camera moves once it is dark)
		end
		local base: CFrame = body:floor()
		m.home(base, 0.4 * ease(BACK, 2.2, t))
		m.aim = base * V(0, 4.3 * k, 0)
		if where == "away" then
			return
		end
		m.once("home", true, function()
			WukongKit.snap(base, k, true, 0)
			SceneCamera.shake(0.5, 0.3, base.Position)
		end)
		pose(base, 1 - ease(BACK + 0.30, BACK + 0.70, t), t)
		SceneFigure.face(m.face, "calm", "joy", ease(BACK + 0.15, BACK + 0.45, t))
	end
	return m.finish(step)
end

function WukongLeaves.KingRage(context: any): any
	local GONE, BACK = 2.10, 2.65
	local FOLDS, CALMS = 0.20, 3.45
	local STAMPS = { 0.85, 1.25, 1.65 }
	-- (the picture WukongFail ended on: this goes on from it)
	local from, fromLens = SceneCamera.shown()
	-- (another set's miss had its camera somewhere else: with the rack there it went right through the bar)
	local m = common(context, GONE, BACK, if WukongFail.justOver(context.figure) then "all" else "spotters")
	local body, k: number, start: CFrame = m.body, m.k, m.start
	local place, room = WukongKit.bestEye(start, start.Position + UP * 4 * k, k, WukongFail.Close, { m.figure, m.folder })
	local lens = 56 + 26 * (1 - room)
	local far = (from.Position - (start.Position + UP * 4 * k)).Magnitude
	local goesOn = far < 24 * k
	local aimFrom = from.Position + from.LookVector * far
	m.film(lens)

	local function step(t: number, _: number, _: number)
		local where = m.where(t, body:floor())
		if where == "away" then
			-- (once it is dark: the picture swung round over the cloud)
			if t >= GONE + 0.28 then
				local base: CFrame = body:floor()
				m.home(base, 0)
				m.aim = base * V(0, 4.0 * k, 0)
			end
			return
		end
		if where == "home" then
			-- arms folded, chin up, one foot tapping
			local base: CFrame = body:floor()
			local tap = math.abs(math.sin(t * 9))
			local calm = ease(CALMS, CALMS + 0.35, t)
			body:hips(V(0.10 * k, -0.04 * k, 0), 0, 0, 2)
			body:spine(V(5, 0, 0), V(7 - 7 * calm, 26 * (1 - calm), 0))
			body:foot("Left", base * V(-body.hipOut * 1.35, 0, 0), 0, 12, 0)
			body:foot("Right", base * V(body.hipOut * 1.45, 0, -0.35 * k), 0.10 * k * tap * (1 - calm), 18, -12 * tap * (1 - calm))
			m.akimbo(base, 1 - calm, t, true)
			SceneFigure.face(m.face, "grit", "calm", calm)
			m.once("home", true, function()
				WukongKit.snap(base, k, true, 0.7)
				SceneCamera.shake(0.6, 0.35, base.Position)
			end)
			m.home(base, 0.5 * ease(BACK, 3.8, t))
			m.aim = base * V(0, 4.0 * k, 0)
			return
		end
		-- The sulk: arms folded, chin away, and the same foot down three times; each one brings a spotter back up
		local fold = ease(FOLDS, FOLDS + 0.35, t)
		local up, stampNow = 0, 0
		for i, at in ipairs(STAMPS) do
			up = math.max(up, during(at - 0.24, at - 0.09, at - 0.07, at, t))
			stampNow += if t >= at then math.exp(-(t - at) * 14) else 0
			m.once("stamp" .. i, t >= at, function()
				m.dust(start.Position, 12)
				SceneCamera.shake(0.75, 0.3, start.Position)
				SpotterSquash.pop(1)
			end)
		end
		body:hips(V(-0.10 * k * up, (-0.05 - 0.12 * stampNow) * k, 0), 0, 0, -3 * up)
		body:spine(V(5 * fold, 0, 0), V(8 * fold - 10 * stampNow, 14 * fold, 0))
		body:foot("Left", start * V(-body.hipOut * 1.35, 0, 0), 0, 14, 0)
		body:foot("Right", start * V(body.hipOut * 1.35, 0, -0.30 * k * up), 1.05 * k * up, 12, 0)
		m.akimbo(start, fold, t, true)
		SceneFigure.face(m.face, "calm", "grit", 1)
		m.once("snap", t >= GONE - 0.14, function()
			WukongKit.snap(start, k, false, 0.8)
			SceneCamera.shake(0.7, 0.35, start.Position)
		end)
		local chest = start.Position + UP * 3.9 * k
		local eye = chest:Lerp(start * (place * k * 1.04), room)
		local aim = start.Position + UP * WukongFail.CloseAim * k
		local on = if goesOn then ease(0, 0.8, t) else 1
		m.eye, m.aim = from.Position:Lerp(eye, on), aimFrom:Lerp(aim, on)
		m.lens = mix(fromLens, lens, on)
	end
	return m.finish(step)
end

-- The bar back in the rack, and out from under it (StationAnimationConfig.QuickReracks): their own animation goes on underneath.
function WukongLeaves.CloudRack(context: any): any
	local body, figure = context.body, context.figure
	local k: number = context.size
	local way = StationAnimationConfig.QuickReracks.LeapIn[tostring(figure:GetAttribute("ActedRack"))]
	local steps = if way then way.steps else {}
	local hips = figure:FindFirstChild("LowerTorso") :: BasePart?
	local hider = ShadowKit.hider(figure)
	local once = SenpuKit.onces()
	local function step(t: number, _: number, _: number)
		local base: CFrame = body:floor()
		local here = if hips then hips.Position else base.Position + UP * 3 * k
		local floor = CFrame.new(V(here.X, base.Y, here.Z)) * base.Rotation
		local gone, withBar = false, false
		for i, one in ipairs(steps) do
			local on = one.off + StationAnimationConfig.QuickGapSeconds
			if t >= one.off + 0.10 and t < on then
				gone, withBar = true, one.bar == true
			end
			once("off" .. i, t >= one.off, function()
				WukongKit.snap(floor, k, false, 0.8, if one.bar then 1.25 else 1)
			end)
			once("on" .. i, t >= on, function()
				WukongKit.snap(floor, k, true, 0, if one.bar then 1.25 else 1)
				SceneCamera.shake(if one.bar then 1.0 else 0.5, 0.5, here)
			end)
		end
		if gone then
			hider.hide(withBar)
		else
			hider.unhide()
		end
	end
	return { step = step, view = function()
		return body:floor().Position + UP * 5, body:floor().Position
	end, clean = hider.unhide, over = true, fadeOut = 0.1 }
end

return WukongLeaves
