--!strict
--[[
	QueenCarry
	Client / Meet

	What becomes of the stone after the celebration (Meet/QueenMoves; user 2026-12-25: "the spotters shoudnt disappear, they
	should like try to walk it out"). The four men have it on their hands, down on their haunches. The scene is over and the
	lifter walks off; the men are not done yet:

		up     they get it off their knees again
		out    off the platform with it, in short heaves, the way with the most room; halfway it nearly gets away from them
		down   they can't go on: it drops, and falls into rose petals
		back   they get their breath, and the platform's own men run back to where they stood. There each real one takes over from
		       his copy, on the spot. The fourth (borrowed) stays down on the floor until nobody looks

	All of it is something that goes on BEHIND the lifter (user 2026-12-25: "now its too focused, it should be like a background
	thing"): no camera of its own, no shaking picture, quiet, and rather toward the back of the hall than past the judges.

	Called off at once when the next lifter is at this rack, or another such scene begins here.
	PERFORMANCE: four posed men for about fifteen seconds, on the screens of players near.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local MeetSpotterAnimator = require(script.Parent:WaitForChild("MeetSpotterAnimator"))
local QueenKit = require(script.Parent:WaitForChild("QueenKit"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local SetSoundConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CelebrationConfig")) :: any

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix

local HOLD = "ActedHold" -- (Studio only: the scenes' clock, held; client Meet/ActedMoves)
local FAR, NEAR = 9, 1.5 -- how far they get with it, in studs, if there is room; and at least
local SPEED = 2.0 -- studs a second
local RISES, GOES = 0.35, 1.15 -- seconds after the scene: up off their haunches, and on their way
local BREATH, HOME_SPEED, ONE_BY_ONE = 0.7, 8.5, 0.16

local QueenCarry = {}

export type Post = { dir: Vector3, ring: number }
export type Load = {
	base: CFrame, -- the lifter's floor
	k: number,
	men: { QueenKit.Bearer },
	posts: { Vector3 }, -- where each stands from the stone (world, flat, unit)
	ring: number, -- how far (studs)
	centre: Vector3, -- the stone's middle now
	turned: CFrame,
	radius: number,
	stone: (CFrame, Vector3, number) -> (),
	side: Vector3, -- away from the lifter
	seconds: number, -- the scene's length
	rack: Instance?,
	figure: Model,
	folder: Instance,
	handBack: (QueenKit.Bearer) -> (),
	back: () -> (),
}

-- From looking along `a` to looking along `b`, round the short way (a plain blend of two opposite ways flips over in one frame).
local function turnTo(a: Vector3, b: Vector3, share: number): Vector3
	local angle = math.atan2(a:Cross(b).Y, a:Dot(b))
	return CFrame.Angles(0, angle * share, 0):VectorToWorldSpace(a)
end

-- The way with the most room for a ring of men `wide` across half: its direction and how far it goes.
local function wayOut(load: Load, wide: number): (Vector3, number, (Vector3) -> number)
	local from = V(load.centre.X, load.base.Y, load.centre.Z)
	local skip = { load.figure, load.folder } :: { Instance }
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, skip
	local spotters = SenpuKit.spottersNear(load.base.Position, 45, load.rack) :: { any }
	table.insert(spotters, load.figure)
	for _, man in ipairs(load.men) do
		table.insert(spotters, man.model) -- (they are not in their own way)
	end
	local room = SceneCamera.people(spotters)
	local things = QueenKit.thingsAbout(load.rack, from, 45)
	local best, bestWay, bestFar = -math.huge, load.side, 0
	for turn = 0, 345, 15 do
		local way = CFrame.Angles(0, math.rad(turn), 0) * load.side
		local far = 0
		local across = way:Cross(UP)
		while far < FAR do
			local at = from + way * (far + 0.5)
			local free = room(at) > wide - 0.4 -- (the lifter left out: they are walking off themself)
			for _, thing in ipairs(things) do
				-- (what they stand close to already is no hindrance as long as they are leaving it)
				local away = QueenKit.edgeAway(thing, at)
				free = free and (away > wide - 0.3 or away > QueenKit.edgeAway(thing, at - way * 0.5) + 0.05)
			end
			if not free then
				break
			end
			far += 0.5
		end
		for _, edge in ipairs({ -0.8, 0, 0.8 }) do
			local start = from + across * edge * wide + UP * 3
			for _ = 1, 6 do
				local hit = Workspace:Raycast(start, way * (far + wide), params)
				if hit == nil then
					break
				elseif hit.Instance.Transparency < 0.9 then
					far = math.min(far, math.max(hit.Distance - wide, 0))
					break
				end
				params:AddToFilter(hit.Instance)
			end
		end
		-- (behind her, and away from her)
		local score = far + 1.5 * way:Dot(load.side) + 3.0 * way:Dot(-load.base.LookVector)
		if score > best then
			best, bestWay, bestFar = score, way, far
		end
	end
	return bestWay, bestFar, function(spot: Vector3): number
		local least = room(spot) - 1
		for _, thing in ipairs(things) do
			least = math.min(least, QueenKit.edgeAway(thing, spot) - 1.2)
		end
		return least
	end
end

local function voice(at: Instance, id: string, volume: number): Sound
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume = id, volume
	sound.RollOffMode, sound.RollOffMinDistance, sound.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, SetSoundConfig.SoundNear, SetSoundConfig.SoundFar
	sound.Parent = at
	return sound
end

-- Takes the men and the stone over from the scene. Looks after itself from here on.
function QueenCarry.start(load: Load)
	local k, R = load.k, load.radius * load.k
	local folder = load.folder
	local men = load.men
	local dust = SenpuKit.dust(folder, k)
	local petalAt = Tools.spot(folder, "Petals", V(3.4, 3.4, 3.4) * k)
	local petals = QueenKit.petals(petalAt, k)
	local soundAt = Tools.spot(folder, "StoneSound")
	local strain = voice(soundAt, QueenKit.StoneStrain, 0.35)
	local thud = voice(soundAt, QueenKit.StoneDrop, 0.5)
	local once = SenpuKit.onces()

	local ring = load.ring
	local way, far, free = wayOut(load, ring + 0.9 * k)
	far = math.clamp(far, NEAR * k, FAR * k)
	local floorY = load.base.Y
	local from = V(load.centre.X, floorY, load.centre.Z)
	local walks = far / (SPEED * k)
	local STOPS = GOES + walks
	local DROPS = STOPS + 0.45
	local FREE = DROPS + 0.20
	local LEAVES = FREE + BREATH

	-- how far they have come: heave after heave, never quite standing still
	local function goneAt(a: number): number
		local u = clamp01((a - GOES) / walks)
		local eased = u + math.sin(u * math.pi * 2 * math.max(math.round(walks / 1.1), 2)) / (math.pi * 2 * math.max(math.round(walks / 1.1), 2)) * 0.75
		return far * clamp01(eased)
	end
	-- it nearly gets away from them, once, a little past halfway
	local slipAt = GOES + walks * 0.58
	local function stoneAt(a: number): (Vector3, CFrame)
		local gone = goneAt(a)
		local up = mix(load.centre.Y - floorY, 3.35 * k, ease(RISES, GOES + 0.1, a))
		local slip = SenpuKit.during(slipAt - 0.25, slipAt, slipAt + 0.10, slipAt + 0.60, a)
		local moving = ease(GOES - 0.2, GOES + 0.4, a) * (1 - ease(STOPS - 0.3, STOPS + 0.2, a))
		local sway = math.sin(gone / k * 2.6)
		local drop = clamp01((a - DROPS) / 0.22)
		local low = R * 0.93
		up = mix(up - 0.55 * k * slip - 0.35 * k * ease(STOPS, DROPS, a), low, drop * drop)
		local where = from + way * gone + V(0, up + 0.06 * k * math.abs(sway) * moving, 0)
		local axis = way:Cross(UP)
		return where, CFrame.fromAxisAngle(axis, -math.rad(16) * slip + math.rad(3) * sway * moving) * load.turned
	end

	local hideSoon = 0
	local began: number? = nil
	local link: RBXScriptConnection
	local finished = false
	local finish: () -> ()
	local home: { [number]: CFrame } = {} -- (where each man's real one stands)
	local gave: { [number]: boolean } = {}
	local steps: { [string]: { spot: Vector3, lift: number } } = {}
	local trail: { [number]: number } = {}
	local bends: { [number]: Vector3 } = {}
	local hunched: { [number]: { [any]: CFrame } } = {}

	local function poseCarry(i: number, man: QueenKit.Bearer, a: number)
		local b, mk = man.body, man.body.tall
		local dir = load.posts[i]
		local gone = goneAt(a)
		local rises = ease(RISES, GOES, a)
		local loose = ease(DROPS, FREE + 0.25, a) -- (it is on the floor: he lets go, and hangs over his knees)
		local out = mix(mix(ring, 2.85 * k, rises), 3.55 * k, loose)
		local slip = SenpuKit.during(slipAt - 0.25, slipAt, slipAt + 0.15, slipAt + 0.6, a)
		local spot = from + way * gone + dir * out
		local floor = CFrame.lookAlong(V(spot.X, floorY, spot.Z), -dir)
		QueenKit.place(man, floor)
		local shake = 0.03 * math.sin(a * 49 + i * 2) * (1 - loose)
		local pant = loose * (0.5 + 0.5 * math.sin(a * 7.5 + i))
		b:hips(V(shake, mix(mix(-1.87, -0.80, rises) - 0.45 * slip, -0.42, loose) - 0.05 * pant, mix(mix(0, 0.30, rises), 0.15, loose)) * mk, mix(mix(4, 24, rises) + 8 * slip, 40, loose), 0, 0)
		b:spine(V(mix(-6 * rises, -12, loose) - 3 * pant, 0, 4 * math.sin(a * 5 + i) * rises * (1 - loose)), V(mix(mix(-22, 14, rises) - 10 * slip, -4, loose) + 5 * pant, 0, 0))
		for s, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			local spread = V(o * b.hipOut * mix(1.9, 1.35, rises), 0, mix(-0.2, 0.45 * o, rises) * mk)
			local cycle = gone / (1.3 * k) + s * 0.5 + i * 0.25
			local n = math.floor(cycle)
			local u = cycle - n
			local moving = ease(GOES - 0.1, GOES + 0.5, a) * (1 - ease(STOPS - 0.5, STOPS, a))
			local planted = mix(gone, (n + ease(0.30, 1, u) - s * 0.5 - i * 0.25) * 1.3 * k + 0.3 * k, moving)
			local place = from + way * planted + dir * out
			local settle = math.sin(math.pi * clamp01((a - RISES - 0.25 * (s - 1)) / 0.35)) + math.sin(math.pi * clamp01((a - FREE - 0.22 * (s - 1)) / 0.4))
			local lift = (0.26 * math.sin(math.pi * clamp01((u - 0.30) / 0.70)) * moving + 0.2 * settle) * mk
			b:foot(which, CFrame.lookAlong(V(place.X, floorY, place.Z), -dir) * spread, lift, 14, mix(mix(24, 22, rises), 0, loose))
		end
		local chest: CFrame = b:chest()
		local middle = stoneAt(math.min(a, DROPS + 0.06))
		for _, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			b:shape(which, nil)
			local low = mix(-0.72, -0.62, rises)
			local c = (dir * math.sqrt(1 - low * low) + floor.RightVector * 0.26 * o + UP * low).Unit
			local grip = middle + c * (R * 0.955 + 0.08 * k)
			local knee = floor * V(o * b.hipOut * 1.55, 2.25 * mk, -0.80 * mk)
			local f = (floor.LookVector * mix(-0.35, 0.62, rises) + UP * mix(0.6, 0.78, rises) + floor.RightVector * o * 0.4 * (1 - rises)):Lerp(chest:VectorToWorldSpace(V(o * 0.1, -0.8, -0.5)), loose).Unit
			local palm = (-c):Lerp(-UP + floor.LookVector * -0.4, loose)
			palm -= f * palm:Dot(f)
			b:hand(which, grip:Lerp(knee, loose), chest:VectorToWorldSpace(V(o, -0.5 + 0.4 * loose, 0.35)), f, if palm.Magnitude > 0.05 then palm.Unit else chest.LookVector, 1)
		end
		SceneFigure.face(man.face, "grit", "scream", math.max(slip, 0.35 * math.abs(math.sin(a * 4 + i)) * (1 - loose), 0.5 * pant))
	end

	-- Back to where his real one stands, and there they change places on the spot
	local function poseHome(i: number, man: QueenKit.Bearer, a: number, dt: number)
		local b, mk = man.body, man.body.tall
		local start = from + way * far + load.posts[i] * 3.55 * k
		start = V(start.X, floorY, start.Z)
		local spotter = man.spotter
		if spotter == nil then
			-- (borrowed: he sits down where he is, and stays there)
			local down = ease(LEAVES + ONE_BY_ONE * i - 0.35, LEAVES + ONE_BY_ONE * i + 0.75, a)
			local floor = CFrame.lookAlong(start, -load.posts[i])
			QueenKit.place(man, floor)
			local pant = 0.5 + 0.5 * math.sin(a * 6)
			b:hips(V(0, mix(-0.42, -(b.hip / mk) + 0.62, down), mix(0.15, 1.0, down)) * mk, mix(40, -14, down), 0, 0)
			b:spine(V(mix(-12, 10, down) - 3 * pant, 0, 0), V(mix(-4, 12, down) + 5 * pant, 0, 0))
			for _, which in ipairs({ "Left", "Right" }) do
				local o = if which == "Right" then 1 else -1
				b:foot(which, floor * V(o * b.hipOut * mix(1.35, 1.6, down), 0, mix(0.45 * o, -1.15, down) * mk), 0, 14, 0)
				local chest: CFrame = b:chest()
				local knee = floor * V(o * b.hipOut * 1.55, 2.25 * mk, -0.80 * mk)
				local behind = floor * V(o * (b.shoulderOut + 0.35 * mk), 0.12 * mk, 2.35 * mk)
				b:hand(which, knee:Lerp(behind, down), chest:VectorToWorldSpace(V(o, 0, 0.6)), chest:VectorToWorldSpace(V(o * 0.1, -0.8, -0.5)):Lerp(-floor.LookVector + floor.RightVector * o * 0.5, down).Unit, (-UP + floor.LookVector * 0.02).Unit, 1)
			end
			SceneFigure.face(man.face, "scream", "grit", 1 - pant)
			return
		end
		if gave[i] then
			return
		end
		local root, feet = MeetSpotterAnimator.standing(spotter)
		local real = if root then CFrame.lookAlong(V(root.X, feet, root.Z), (root.LookVector * V(1, 0, 1)).Unit) else (home[i] or CFrame.lookAlong(start, -load.posts[i]))
		home[i] = real
		local wayHome = (real.Position - start) * V(1, 0, 1)
		-- (round whoever sits or stands in the way: chosen once, the smallest bow that keeps clear of them)
		local bend = bends[i]
		if bend == nil then
			local across = if wayHome.Magnitude > 0.1 then wayHome.Unit:Cross(UP) else load.side
			local best = -math.huge
			for size = -5, 5, 0.5 do
				local bow = across * size
				local clear = 1.2
				for part = 0.05, 0.9, 0.05 do
					clear = math.min(clear, free(start:Lerp(real.Position, part) + bow * 4 * part * (1 - part)))
				end
				local score = clear * 4 - math.abs(size) * 0.5
				if score > best then
					best, bend = score, bow
				end
			end
			bend = bend or V(0, 0, 0)
			bends[i] = bend
		end
		assert(bend)
		local late = LEAVES + ONE_BY_ONE * i
		local time = math.max(wayHome.Magnitude / (HOME_SPEED * k), 0.6)
		local u = clamp01((a - late) / time)
		local s = u * u * (3 - 2 * u) * 0.4 + u * 0.6
		local spot = start:Lerp(real.Position, s) + bend * 4 * s * (1 - s)
		local ahead = wayHome + bend * 4 * (1 - 2 * s)
		local turnIn, turnOut = ease(late - 0.35, late + 0.05, a), ease(late + time - 0.15, late + time + 0.40, a)
		local look = turnTo(turnTo(-load.posts[i], if ahead.Magnitude > 0.1 then ahead.Unit else real.LookVector, turnIn), real.LookVector, turnOut)
		local floor = CFrame.lookAlong(V(spot.X, mix(floorY, real.Y, s), spot.Z), if look.Magnitude > 0.05 then look.Unit else real.LookVector)
		QueenKit.place(man, floor)
		local fast = 0.62 * ease(late - 0.1, late + 0.25, a) * (1 - ease(late + time - 0.25, late + time + 0.1, a))
		trail[i] = (trail[i] or 0) + dt * HOME_SPEED * 0.72 / SenpuKit.StridePerCycle / 0.62 * fast
		SenpuKit.run(b, floor, trail[i], fast, false)
		local tired = 1 - ease(late - 0.35, late + 0.1, a)
		b.joints.Waist.Transform *= CFrame.Angles(math.rad(-22 * tired), 0, 0)
		for _, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			SenpuKit.hang(b, which, math.sin(trail[i] * math.pi * 2) * o * 0.9 * fast * mk, 1)
		end
		SceneFigure.face(man.face, "calm", "grit", 1 - turnOut)
		if a > late + time + 0.42 then
			gave[i] = true
			load.handBack(man)
		end
	end

	local rackAsked = 0
	local function nextIsHere(): boolean
		if os.clock() < rackAsked then
			return false
		end
		rackAsked = os.clock() + 0.5
		for _, one in ipairs(Workspace:QueryDescendants("#MeetRack")) do
			if one:IsA("ObjectValue") and load.rack ~= nil and one.Value == load.rack and one.Parent ~= load.figure then
				return true
			end
		end
		return false
	end

	local last = 0
	link = RunService.PreSimulation:Connect(function(dt: number)
		local held = if RunService:IsStudio() then Workspace:GetAttribute(HOLD) else nil
		began = began or os.clock()
		local a = if typeof(held) == "number" then math.max(held - load.seconds, 0) else os.clock() - (began :: number)
		local passed = math.clamp(a - last, 0, 0.1)
		last = a
		local ok, problem = pcall(function()
			local middle, turned = stoneAt(a)
			local gone = ease(FREE + 0.05, FREE + 0.35, a)
			load.stone(CFrame.new(middle) * turned, V(1, 1, 1) * k * (1 - 0.15 * gone), 1 - gone)
			soundAt.CFrame = CFrame.new(middle)
			for i, man in ipairs(men) do
				local turns = LEAVES - 0.35 + ONE_BY_ONE * i
				if gave[i] then
					continue
				end
				if a < turns then
					poseCarry(i, man, a)
				else
					local bent = hunched[i]
					if bent == nil then
						poseCarry(i, man, turns)
						bent = {}
						for _, joint in pairs(man.body.joints) do
							bent[joint] = joint.Transform
						end
						hunched[i] = bent
					end
					poseHome(i, man, a, passed)
					-- (he straightens up, out of how he hung there)
					local up = ease(turns, turns + 0.5, a)
					if up < 1 and not gave[i] then
						for joint, was in pairs(bent) do
							joint.Transform = was:Lerp(joint.Transform, up)
						end
					end
				end
			end
			once("strain", a >= RISES, function()
				strain:Play()
			end)
			once("slip", a >= slipAt, function()
				dust(V(middle.X, floorY, middle.Z), 10)
			end)
			once("drop", a >= DROPS + 0.20, function()
				strain:Stop()
				thud:Play()
				dust(V(middle.X, floorY, middle.Z), 25)
				petalAt.CFrame = CFrame.new(middle)
				petals:Emit(45)
			end)
			-- the borrowed one goes when nobody looks
			local others = true
			for i, man in ipairs(men) do
				others = others and (gave[i] == true or man.spotter == nil)
			end
			if others and a > LEAVES + 1.2 then
				hideSoon += passed
				local camera = Workspace.CurrentCamera
				local seen = false
				for _, man in ipairs(men) do
					if man.spotter == nil and not gave[i] and camera then
						local at = man.body.root.Position
						local _, on = camera:WorldToViewportPoint(at)
						seen = seen or (on and (camera.CFrame.Position - at).Magnitude < 90)
					end
				end
				if not seen or hideSoon > 25 then
					finish()
				end
			end
		end)
		if not ok then
			warn("[QueenCarry] stopped: " .. tostring(problem))
			finish()
		elseif not finished and (load.rack == nil or load.rack.Parent == nil and load.rack ~= nil or nextIsHere()) and a > LEAVES + 6 then
			finish()
		elseif not finished and a > GOES and nextIsHere() then
			finish()
		end
	end)
	finish = function()
		if finished then
			return
		end
		finished = true
		link:Disconnect()
		load.back()
		QueenKit.free(finish)
		folder:Destroy()
	end
	-- (she takes one of them with her, the borrowed one: Meet/QueenLeaves)
	QueenKit.busy(load.base.Position, finish, function(): QueenKit.Bearer?
		for i = #men, 1, -1 do
			if men[i].spotter == nil and not gave[i] then
				gave[i] = true
				men[i].lent = true
				return men[i]
			end
		end
		return nil
	end)
end

return QueenCarry
