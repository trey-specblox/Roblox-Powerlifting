--!strict
--[[
	SenpuFail
	Client / Meet

	The miss ONE MORE TIME of the Gold Gale set, over the first part of the usual missed lift: the gold that was coming off them
	gutters and goes out as the bar wins, and as it leaves the hands they go up in smoke like one of their own copies. The copies
	who spot go with them. Out of the smoke in front of the bar they come staggering, and SenpuLeaves.GaleRage takes it from there
	in the same shot: down on the knees, the fist, the scream. (User 2026-12-25: "for the naruto he does a awkward walk back then
	does his failure animation, lets not have any awkward moments": there is no walk any more.)

	The server stands them at ActedOut while the smoke is up (StationAnimationConfig.Crush, `plays`). Its attribute ActedFail
	says which lift, when the bar leaves the hands and how long this part is.
]]

local Players = game:GetService("Players")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Puff = require(WorldFolder:WaitForChild("Puff"))
local StageClear = require(WorldFolder:WaitForChild("StageClear"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local SenpuLeaves = require(script.Parent:WaitForChild("SenpuLeaves"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))

local V = Vector3.new
local ease, mix = Tools.ease, Tools.mix
local UP = Vector3.yAxis

local SenpuFail = {}

local function GaleFail(context: any): any
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local own = Players.LocalPlayer.Character == figure
	local head = figure:FindFirstChild("Head") :: BasePart?
	local face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any
	local lift, releaseText, lengthText = string.match(tostring(figure:GetAttribute("ActedFail")), "^(%a+),([%d%.]+),([%d%.]+)")
	local release: number = tonumber(releaseText) or 1.4
	local length: number = tonumber(lengthText) or 2.35
	local lying = lift == "Bench"
	local base: CFrame = context.base
	if lying then
		-- (on their back: the way their feet point)
		local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart
		local feet = -root.CFrame.UpVector
		base = CFrame.lookAlong(base.Position, if V(feet.X, 0, feet.Z).Magnitude > 0.2 then V(feet.X, 0, feet.Z).Unit else -Vector3.zAxis)
	end
	local once = SenpuKit.onces()
	local flames = SenpuKit.flames(folder, figure, k)
	local look, lookOff = SenpuKit.look()
	local lampAt = Tools.spot(folder, "GoldLamp")
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = Color3.fromRGB(255, 160, 60), 14 * k, 0, false
	lamp.Parent = lampAt

	-- (whoever spots already are the copies: they go up in smoke with the lifter)
	local crew = SenpuKit.crew(figure)
	local told = figure:GetAttribute("ActedOut")
	local out: CFrame = if typeof(told) == "CFrame" then told else base
	local GONE = release + 0.06
	local BACK = release + 0.42
	local hider = ShadowKit.hider(figure)
	local tails, tailsRest = SenpuKit.tails(figure)
	local from, fromLens = SceneCamera.shown()
	local eyeNow, aimNow, lensNow = from.Position, from.Position + from.LookVector * 14, fromLens
	local aimFrom = from.Position + from.LookVector * math.max(6, (base.Position + UP * 3 * k - from.Position):Dot(from.LookVector))
	local giveBack: ((number, number?) -> ())? = nil
	local screensBack: (() -> ())? = nil
	local rackBack: (() -> ())? = nil
	local side = if own then SenpuLeaves.rageSide(out, k, { figure, folder, crew.folder }) else 1

	local scene: any = {}
	local function step(t: number, _: number, _: number)
		local moved = (body:floor().Position - base.Position).Magnitude > 1.5 or typeof(told) ~= "CFrame"
		-- The gold gutters and goes out
		local gutter = ease(release * 0.35, release, t)
		local flicker = if math.noise(t * 11, 3.3) > (gutter - 0.55) then 1 else 0.12
		local gold = ease(0, 0.3, t) * flicker * (1 - gutter) * (if t < release then 1 else 0)
		flames(gold)
		-- (and the cloak's own aura with it: out until the exit lights it again, client World/GearGlow)
		figure:SetAttribute("AuraOutUntil", if t >= release then os.clock() + 2 elseif flicker < 1 then os.clock() + 0.12 else 0)
		lamp.Brightness = 2.4 * gold
		lampAt.CFrame = CFrame.new(body.root.Position)
		if own then
			look(0.55 * ease(release - 0.1, release + 0.4, t), 0.25 * gold)
			if giveBack == nil then
				screensBack = StageClear.screens("MeetCinema")
				giveBack = SceneCamera.take(function()
					return eyeNow, aimNow, lensNow
				end)
			end
			-- one shot: round to the front as it goes wrong, and in on where they come out
			local eye, aim = SenpuLeaves.rageView(out, k, side)
			-- (a slow push while the bar is still up; the rest under the smoke, or it went right over their head)
			local n = ease(GONE, BACK + 0.35, t)
			local watched = base.Position + UP * 3.2 * k
			eyeNow = from.Position:Lerp(watched, 0.10 * ease(0, GONE, t)):Lerp(eye, n)
			aimNow = aimFrom:Lerp(watched, ease(0, release * 0.6, t)):Lerp(aim, n)
			lensNow = mix(fromLens, SenpuLeaves.RageLens, n)
		end

		once("smoke", t >= GONE, function()
			local chest = body:chest().Position
			Puff.burst(chest, 9.5 * k, 0.9)
			Puff.burst(base.Position + UP * 1.6 * k, 8 * k, 0)
			-- (the rack stands between where they come out and the camera)
			if own then
				rackBack = StageClear.rack(body.root)
			end
			SceneCamera.shake(1.0, 0.6, base.Position)
		end)
		for i = 1, 3 do
			once("burst" .. i, t >= GONE + 0.05 * i, function()
				SenpuKit.handBack(crew, i, if i == 1 then 0.6 else 0)
			end)
		end
		if t < GONE + 0.05 and not (moved and typeof(told) == "CFrame") then
			scene.over = true
			SceneFigure.face(face, "calm", "grit", ease(0, 0.35, t))
			return
		end
		if t < BACK or not moved then
			hider.hide(false)
			return
		end
		-- Out of the smoke in front of the bar, the knees going already
		scene.over = false
		hider.unhide()
		local floor: CFrame = body:floor()
		once("there", true, function()
			Puff.burst(floor.Position + UP * 3 * k, 8 * k, 0.7)
			SceneCamera.shake(0.4, 0.3, floor.Position)
		end)
		tails(t, 0.2)
		SenpuLeaves.stagger(body, floor, t - BACK)
		SceneFigure.face(face, "grit", "worried", 1)
	end

	local function clean()
		lookOff()
		tailsRest()
		hider.unhide()
		for i = 1, 3 do
			SenpuKit.handBack(crew, i, 0)
		end
		SenpuKit.act(crew)
		-- (slowly, and the menus not yet: GaleRage takes both over from here)
		if giveBack then
			giveBack(0.8, 0.6)
		end
		local screens, rack = screensBack, rackBack
		StageClear.later(function()
			if screens then
				screens()
			end
			if rack then
				rack()
			end
		end)
		SceneFigure.face(face, "calm", "calm", 0)
	end
	scene.step, scene.clean, scene.over, scene.fadeOut = step, clean, true, 0.35
	scene.view = function()
		return eyeNow, aimNow
	end
	return scene
end

SenpuFail.GaleFail = GaleFail

return SenpuFail
