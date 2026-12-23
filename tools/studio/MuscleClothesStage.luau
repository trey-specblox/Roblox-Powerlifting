--[[
	MuscleClothesStage  (Studio PLAY TEST, run on the SERVER; a test tool, not game code, not synced by Rojo)

	WHAT IT DOES: builds a TEST STAGE 300 studs above the first player: jointed dummies of the real muscle bodies
	(player classes and the four coach bodies), dressed by the real MuscleWear, to look at clothes on many builds at
	once and to count skin through cloth in any pose. Everything it makes is in Workspace.ZZ_ClothesStage inside the
	running play test: nothing is saved, nothing of the game's own is changed (it sets the player's ReplicationFocus
	so the stage streams in; that ends with the play test).

	WHY A PLAY TEST: in Edit mode a preview does not bend cloth by its bones, and a stopped Edit script once left
	AssetService:CreateEditableMeshAsync hanging until Studio was restarted (2026-12-22). In a play test the real
	client draws the cloth (helper joints and all) and the ray check takes about 2 s a body.

	HOW TO USE (each line a separate server call, after pasting this file once; it leaves _G.Stage):
	  local S = _G.Stage
	  S.row = S.build({ { 59, 0 }, { 120, 1 }, "CoachSumo" }, 4.8)    -- { kg, level 0..1 } or a coach's name
	  print(S.dress(S.row[1], want))                                   -- want = a MuscleWear.Want
	  S.poseNamed(S.row[1], "squat")                                   -- rest idle walk squat curl armsup deadlift bench hold
	  print(S.poke(S.row[1], 0.08))                                    -- skin through cloth, as posed
	  S.dress(S.row[1], S.wants.tee)                                   -- ready outfits: tee teeJog long tank gym meet
	  S.tintSkin(S.player.Character); print(S.freeze("Squat", 0.5))    -- the REAL character, held at half a squat clip
	  S.clear()
	On the CLIENT, hold a camera on it with a RenderStepped loop that sets CameraType Scriptable, CFrame and Focus
	(the capture tool's own camera arguments are ignored in a play test), take the picture, then set it back to Custom.

	READING THE COUNT: a cell is a ray that met skin first with cloth within `depth` (0.08) behind it. Open edges
	(neck above a collar, shin above a shoe) and one body part resting on another's cloth (arm on the shirt, calf on
	the back of the thigh) count too: look at the picture before calling a number a fault. The game's own shorts and
	knee sleeves give 44 to 885 cells in the same hand-made walk, squat and deadlift poses (2026-12-22).
]]
local Players = game:GetService("Players")
local AS = game:GetService("AssetService")
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local economy = game:GetService("ServerScriptService"):FindFirstChild("Server") and game:GetService("ServerScriptService").Server:FindFirstChild("Economy")
if not (economy and economy:FindFirstChild("MuscleBody") and economy:FindFirstChild("MuscleWear")) then
	return "[MuscleClothesStage] FAILED: MuscleBody / MuscleWear not found. Nothing was done."
end
local player = Players:GetPlayers()[1]
if not (player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")) then
	return "[MuscleClothesStage] FAILED: no player character yet. Nothing was done."
end
local CC = require(RS.Shared.Config.ClothesConfig)
local CBC = require(RS.Shared.Config.CoachBodyConfig)
local MB = require(economy.MuscleBody)
local MW = require(economy.MuscleWear)

local S = {}
_G.Stage = S
S.SKIN = Color3.fromRGB(150, 98, 66)
S.player = player
local root = player.Character.HumanoidRootPart.Position
S.base = Vector3.new(root.X, 300, root.Z)

local CHAIN = {
	{ "Waist", "LowerTorso", "UpperTorso" },
	{ "LeftHip", "LowerTorso", "LeftUpperLeg" }, { "RightHip", "LowerTorso", "RightUpperLeg" },
	{ "LeftKnee", "LeftUpperLeg", "LeftLowerLeg" }, { "RightKnee", "RightUpperLeg", "RightLowerLeg" },
	{ "LeftAnkle", "LeftLowerLeg", "LeftFoot" }, { "RightAnkle", "RightLowerLeg", "RightFoot" },
	{ "LeftShoulder", "UpperTorso", "LeftUpperArm" }, { "RightShoulder", "UpperTorso", "RightUpperArm" },
	{ "LeftElbow", "LeftUpperArm", "LeftLowerArm" }, { "RightElbow", "RightUpperArm", "RightLowerArm" },
	{ "LeftWrist", "LeftLowerArm", "LeftHand" }, { "RightWrist", "RightLowerArm", "RightHand" },
}

function S.folder(): Folder
	local f = workspace:FindFirstChild("ZZ_ClothesStage")
	if not f then
		f = Instance.new("Folder")
		f.Name = "ZZ_ClothesStage"
		f.Parent = workspace
	end
	return f
end

function S.clear()
	local f = workspace:FindFirstChild("ZZ_ClothesStage")
	if f then
		f:Destroy()
	end
end

function S.templates(spec)
	if type(spec) == "string" then
		return MB.coachTemplates(spec)
	end
	return MB.templatesFor(spec[2], spec[2], spec[2], spec[1])
end

-- A jointed dummy: the hips anchored, every other piece on a Motor6D, so cloth bends by its bones as on a character.
function S.dummy(spec, at: Vector3, yaw: number?)
	local t = S.templates(spec)
	if not t then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = if type(spec) == "string" then spec else (spec[1] .. "kg_" .. spec[2])
	local origin = CFrame.new(at) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	for _, piece in ipairs(t.body:GetChildren()) do
		if piece:IsA("MeshPart") and t.rest[piece.Name] then
			local c = piece:Clone()
			for _, d in ipairs(c:GetChildren()) do
				d:Destroy()
			end
			c.Anchored = piece.Name == "LowerTorso"
			c.CanCollide, c.CanQuery, c.CanTouch, c.Massless = false, false, false, true
			c.Color = S.SKIN
			c.CFrame = origin * t.rest[piece.Name]
			c.Parent = m
		end
	end
	for _, link in ipairs(CHAIN) do
		local j = t.joints[link[1]]
		local a, b = m:FindFirstChild(link[2]), m:FindFirstChild(link[3])
		if j and a and b then
			local motor = Instance.new("Motor6D")
			motor.Name = link[1]
			motor.Part0, motor.Part1 = a, b
			motor.C0 = CFrame.new(j.inParent)
			motor.C1 = CFrame.new(j.inChild)
			motor.Parent = b
		end
	end
	local neck = t.rest.UpperTorso.Position + t.neckMark
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	local hs = if type(spec) == "string" then 1.25 else MB.headScale(spec[1])
	head.Size = Vector3.one * 1.2 * hs
	head.CanCollide, head.Massless = false, true
	head.Color = S.SKIN
	head.Material = Enum.Material.SmoothPlastic
	head.CFrame = origin * CFrame.new(neck + Vector3.new(0, 0.6 * hs, 0))
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = m.UpperTorso, head
	w.Parent = head
	head.Parent = m
	if type(spec) == "string" then
		local cs = CBC.Bodies[spec]
		m:SetAttribute(CC.MuscleStatsAttribute, cs.levels)
		m:SetAttribute(CC.MuscleClassAttribute, cs.classKg)
		m:SetAttribute(CBC.Attribute, spec)
	else
		m:SetAttribute(CC.MuscleStatsAttribute, Vector3.new(spec[2], spec[2], spec[2]))
		m:SetAttribute(CC.MuscleClassAttribute, spec[1])
	end
	m:SetAttribute("Origin", origin)
	m.Parent = S.folder()
	return m, t
end

-- The stage: a floor, a wall, the player's streaming focus, and a row of dummies `gap` studs apart (the first on the
-- viewer's left for a camera in front of them, at -Z).
function S.build(specs, gap: number?)
	S.clear()
	gap = gap or 4.8
	S.specs = specs
	local f = S.folder()
	local width = #specs * (gap :: number) + 30
	local floor = Instance.new("Part")
	floor.Name, floor.Anchored, floor.Size = "Floor", true, Vector3.new(width, 1, 60)
	floor.Position = S.base + Vector3.new(0, -0.5, 0)
	floor.Color, floor.Material = Color3.fromRGB(90, 92, 98), Enum.Material.SmoothPlastic
	floor.Parent = f
	local wall = Instance.new("Part")
	wall.Name, wall.Anchored, wall.Size = "Wall", true, Vector3.new(width, 40, 1)
	wall.Position = S.base + Vector3.new(0, 10, 10)
	wall.Color, wall.Material = Color3.fromRGB(120, 125, 135), Enum.Material.SmoothPlastic
	wall.Parent = f
	player.ReplicationFocus = floor
	local row = {}
	for i, spec in ipairs(specs) do
		local at = S.base + Vector3.new(((#specs + 1) / 2 - i) * (gap :: number), 0, 0)
		local ok, m = pcall(S.dummy, spec, at, 0)
		row[i] = if ok then m else nil
		task.wait()
	end
	S.row = row
	return row
end

function S.shade(main: Color3): Color3
	local g = main.R * 0.3 + main.G * 0.59 + main.B * 0.11
	return if g < 0.25 then main:Lerp(Color3.new(1, 1, 1), 0.16) else main:Lerp(Color3.new(0, 0, 0), 0.28)
end

function S.dress(m: Model, want): string
	local t = os.clock()
	local ok, res = pcall(MW.dress, m, want)
	local names = {}
	local f = m:FindFirstChild("Outfit")
	if f then
		for _, d in ipairs(f:GetChildren()) do
			table.insert(names, d.Name)
		end
	end
	return string.format("%s: %s %s %.1fs [%s]", m.Name, tostring(ok), tostring(res), os.clock() - t, table.concat(names, ","))
end

function S.templatesOf(m: Model)
	local coach = m:GetAttribute(CBC.Attribute)
	if typeof(coach) == "string" then
		return MB.coachTemplates(coach)
	end
	local lv = m:GetAttribute(CC.MuscleStatsAttribute)
	return MB.templatesFor(lv.X, lv.Y, lv.Z, m:GetAttribute(CC.MuscleClassAttribute))
end

-- Pose: joint name -> CFrame (a turn); `rootMove` moves the hips; `yaw` turns the whole dummy (degrees).
function S.pose(m: Model, turns, rootMove: CFrame?, yaw: number?)
	local t = S.templatesOf(m)
	if yaw then
		m:SetAttribute("Origin", CFrame.new((m:GetAttribute("Origin") :: CFrame).Position) * CFrame.Angles(0, math.rad(yaw), 0))
	end
	for _, link in ipairs(CHAIN) do
		local motor = m[link[3]]:FindFirstChild(link[1])
		if motor then
			motor.C0 = CFrame.new(t.joints[link[1]].inParent) * (turns[link[1]] or CFrame.identity)
		end
	end
	m.LowerTorso.CFrame = (m:GetAttribute("Origin") :: CFrame) * (rootMove or CFrame.identity) * t.rest.LowerTorso
end

local r = math.rad
local function X(a) return CFrame.Angles(r(a), 0, 0) end
local function Y(a) return CFrame.Angles(0, r(a), 0) end
local function Z(a) return CFrame.Angles(0, 0, r(a)) end
-- (hand-made, harsher than the game's clips. Hip / shoulder / elbow: + about X = forward; knee: - about X = bent;
--  waist: - about X = leaning forward)
S.POSES = {
	rest = {},
	idle = { Waist = Y(13) * X(-6), LeftHip = X(10), RightHip = X(-4), LeftKnee = X(-22), RightKnee = X(-10), LeftShoulder = X(8) * Z(-6), RightShoulder = X(-6) * Z(6), LeftElbow = X(18), RightElbow = X(14) },
	walk = { Waist = Y(-8) * X(-5), LeftHip = X(38), RightHip = X(-26), LeftKnee = X(-28), RightKnee = X(-48), LeftAnkle = X(10), RightAnkle = X(-18), LeftShoulder = X(-32), RightShoulder = X(34), LeftElbow = X(25), RightElbow = X(40) },
	squat = { Waist = X(-18), LeftHip = X(112) * Z(-14), RightHip = X(112) * Z(14), LeftKnee = X(-122), RightKnee = X(-122), LeftAnkle = X(24), RightAnkle = X(24), LeftShoulder = X(-35) * Z(-55), RightShoulder = X(-35) * Z(55), LeftElbow = X(125), RightElbow = X(125) },
	armsup = { LeftShoulder = X(165), RightShoulder = X(165), LeftElbow = X(10), RightElbow = X(10), Waist = X(4) },
	curl = { LeftElbow = X(135), RightElbow = X(135), LeftShoulder = X(15), RightShoulder = X(15) },
	deadlift = { Waist = X(-22), LeftHip = X(78), RightHip = X(78), LeftKnee = X(-62), RightKnee = X(-62), LeftAnkle = X(14), RightAnkle = X(14), LeftShoulder = X(48), RightShoulder = X(48) },
	bench = { LeftShoulder = X(80) * Z(-35), RightShoulder = X(80) * Z(35), LeftElbow = X(95), RightElbow = X(95), LeftHip = X(40), RightHip = X(40), LeftKnee = X(-95), RightKnee = X(-95) },
	-- (arms out and forward, elbows bent: shows the shoulder tops and the sleeve seam from above)
	hold = { LeftShoulder = CFrame.Angles(r(-40), 0, r(-70)), RightShoulder = CFrame.Angles(r(-40), 0, r(70)), LeftElbow = X(120), RightElbow = X(120) },
	-- (arms straight out to the sides: the sleeve lifted clear of the shirt's shoulder and of a strap)
	tpose = { LeftShoulder = Z(-80), RightShoulder = Z(80) },
	-- (a hard twist and a deep lean at the waist: the shorts' band against a shirt's hem. The twist found specks of the
	--  band through the hem of a top drawn in to the waist, 2026-12-22)
	twist = { Waist = Y(25) * X(-8), LeftShoulder = X(20), RightShoulder = X(-20) },
	bend = { Waist = X(-22), LeftShoulder = X(30), RightShoulder = X(30) },
}

function S.poseNamed(m: Model, name: string, yaw: number?)
	local h = ((m:GetAttribute(CC.MuscleClassAttribute) :: number) / 59) ^ 0.3
	local rootMove = nil
	if name == "squat" then
		rootMove = CFrame.new(0, -1.25 * h, 0.35) * X(-20)
	elseif name == "deadlift" then
		rootMove = CFrame.new(0, -0.45 * h, 0.3) * X(-40)
	end
	S.pose(m, S.POSES[name], rootMove, yaw)
end

-- Helper joints turned on the server as each client turns them every frame (client MuscleGearJoints): for the ray check.
function S.turnHelpers(m: Model)
	for _, bone in ipairs(CS:GetTagged("MuscleGearHelper")) do
		if bone:IsDescendantOf(m) then
			local home, of = bone.Parent, m:FindFirstChild(bone:GetAttribute("MuscleGearHalfOf") or "")
			if home and of then
				local at = bone:GetAttribute("_at") or bone.CFrame.Position
				bone:SetAttribute("_at", at)
				local turn = home.CFrame:ToObjectSpace(of.CFrame).Rotation
				local share = bone:GetAttribute("MuscleGearTurnShare")
				local half = CFrame.identity:Lerp(turn, if typeof(share) == "number" then share else 0.5)
				local push, range = bone:GetAttribute("MuscleGearPush"), bone:GetAttribute("MuscleGearPushRange")
				if typeof(push) == "Vector3" and typeof(range) == "Vector2" and range.Y > range.X then
					local _, angle = turn:ToAxisAngle()
					local out = math.clamp((math.abs(angle) - range.X) / (range.Y - range.X), 0, 1)
					bone.CFrame = CFrame.new(at) * half * CFrame.new(push * out)
				else
					bone.CFrame = CFrame.new(at) * half
				end
			end
		end
	end
end

local SKIN_PIECES = { UpperTorso = 1, LowerTorso = 1, LeftUpperArm = 1, RightUpperArm = 1, LeftLowerArm = 1, RightLowerArm = 1,
	LeftHand = 1, RightHand = 1, LeftUpperLeg = 1, RightUpperLeg = 1, LeftLowerLeg = 1, RightLowerLeg = 1, LeftFoot = 1, RightFoot = 1 }

-- SKIN THROUGH CLOTH on model `m` (a stage dummy or a real character) as posed. Rays from 26 sides; a cell = skin met
-- first with cloth within `depth` behind it. Every EditableMesh is destroyed whatever happens. `only`: count only
-- cells whose "cloth <- skin" name contains this text.
function S.poke(m: Model, step: number?, depth: number?, only: string?): string
	step, depth = step or 0.1, depth or 0.08
	local made = {}
	local ok, result = pcall(function()
		S.turnHelpers(m)
		task.wait(0.2)
		local boneByName = {}
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("Bone") then
				boneByName[d.Name] = d
			end
		end
		local parts = {}
		-- (only the body's own pieces and the clothes folder: an avatar's accessories cannot be read back)
		local list = {}
		for _, p in ipairs(m:GetChildren()) do
			if p:IsA("MeshPart") and SKIN_PIECES[p.Name] then
				table.insert(list, p)
			end
		end
		local clothes = m:FindFirstChild("Outfit")
		for _, p in ipairs(if clothes then clothes:GetChildren() else {}) do
			if p:IsA("MeshPart") and p.Transparency < 0.5 then
				table.insert(list, p)
			end
		end
		for _, p in ipairs(list) do
			do
				local em = AS:CreateEditableMeshAsync(p.MeshContent)
				table.insert(made, em)
				local skin = p.Parent == m
				local bones = em:GetBones()
				local entry
				if not skin and #bones > 0 then
					local M = {}
					for _, b in ipairs(bones) do
						local inst = boneByName[em:GetBoneName(b)]
						M[b] = if inst then inst.TransformedWorldCFrame * em:GetBoneCFrame(b):Inverse() else p.CFrame
					end
					for _, v in ipairs(em:GetVertices()) do
						local lp = em:GetPosition(v)
						local bs, ws = em:GetVertexBones(v), em:GetVertexBoneWeights(v)
						local w, tot = Vector3.zero, 0
						for k, b in ipairs(bs) do
							w += (M[b] * lp) * ws[k]
							tot += ws[k]
						end
						em:SetPosition(v, if tot < 1e-6 then p.CFrame * lp else w / tot)
					end
					entry = { p = p, em = em, world = true, skin = false }
				else
					entry = { p = p, em = em, g = p.Size / p.MeshSize, skin = skin }
				end
				local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
				for _, v in ipairs(em:GetVertices()) do
					local q = em:GetPosition(v)
					if not entry.world then
						q = p.CFrame:PointToWorldSpace(q * entry.g)
					end
					lo, hi = lo:Min(q), hi:Max(q)
				end
				entry.c, entry.r = (lo + hi) / 2, (hi - lo).Magnitude / 2 + 0.05
				table.insert(parts, entry)
			end
		end
		local function first(o, d, onlyCloth)
			local best, bd, bp = nil, math.huge, nil
			local du = d.Unit
			for _, P in ipairs(parts) do
				if not onlyCloth or not P.skin then
					local oc = P.c - o
					if (oc - du * oc:Dot(du)).Magnitude <= P.r then
						local ol, dl
						if P.world then
							ol, dl = o, d
						else
							ol = P.p.CFrame:PointToObjectSpace(o) / P.g
							dl = P.p.CFrame:VectorToObjectSpace(d) / P.g
						end
						local face, hit = P.em:RaycastLocal(ol, dl)
						if face then
							local vs = P.em:GetFaceVertices(face)
							local a, b, cc = P.em:GetPosition(vs[1]), P.em:GetPosition(vs[2]), P.em:GetPosition(vs[3])
							if (b - a):Cross(cc - a):Dot(dl) < 0 then
								local w = if P.world then hit else P.p.CFrame:PointToWorldSpace(hit * P.g)
								local dist = (w - o).Magnitude
								if dist < bd then
									best, bd, bp = P, dist, w
								end
							end
						end
					end
				end
			end
			return best, bp
		end
		local LT = m.LowerTorso.CFrame
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, P in ipairs(parts) do
			lo, hi = lo:Min(P.c - Vector3.one * P.r), hi:Max(P.c + Vector3.one * P.r)
		end
		local centre, reach = (lo + hi) / 2, (hi - lo).Magnitude / 2
		local tally, total, deepest, where = {}, 0, {}, {}
		local views = {}
		for a = 0, 315, 45 do
			table.insert(views, (LT.Rotation * CFrame.Angles(0, r(a), 0)).LookVector)
			table.insert(views, (LT.Rotation * CFrame.Angles(0, r(a), 0) * CFrame.Angles(r(40), 0, 0)).LookVector)
			table.insert(views, (LT.Rotation * CFrame.Angles(0, r(a), 0) * CFrame.Angles(r(-40), 0, 0)).LookVector)
		end
		table.insert(views, Vector3.yAxis)
		table.insert(views, -Vector3.yAxis)
		local budget = os.clock()
		for _, d in ipairs(views) do
			local u = d:Cross(Vector3.yAxis)
			u = if u.Magnitude < 1e-3 then Vector3.xAxis else u.Unit
			local w = u:Cross(d).Unit
			for j = -reach, reach, step :: number do
				for i = -reach, reach, step :: number do
					local o = centre + u * i + w * j - d * (reach + 2)
					local P, hit = first(o, d * (2 * reach + 4), false)
					if P and P.skin then
						local C, chit = first(hit - d * 0.001, d * (depth :: number), true)
						if C then
							local key = C.p.Name .. " <- " .. P.p.Name
							if only == nil or string.find(key, only, 1, true) then
								tally[key] = (tally[key] or 0) + 1
								total += 1
								deepest[key] = math.max(deepest[key] or 0, (chit - hit).Magnitude)
								where[key] = (where[key] or Vector3.zero) + LT:PointToObjectSpace(hit)
							end
						end
					end
				end
				if os.clock() - budget > 0.02 then
					task.wait()
					budget = os.clock()
				end
			end
		end
		local list = {}
		for k, n in pairs(tally) do
			table.insert(list, { k = k, n = n })
		end
		table.sort(list, function(a, b)
			return a.n > b.n
		end)
		local lines = { string.format("%s: %d cells", m.Name, total) }
		for i = 1, math.min(9, #list) do
			local k = list[i].k
			local at = where[k] / list[i].n
			table.insert(lines, string.format("   %s: %d (deepest %.3f, at hips x%.2f y%.2f z%.2f)", k, list[i].n, deepest[k], at.X, at.Y, at.Z))
		end
		return table.concat(lines, "\n")
	end)
	for _, em in ipairs(made) do
		pcall(function()
			em:Destroy()
		end)
	end
	return if ok then result else ("poke failed: " .. tostring(result))
end

-- Triangles of each clothes piece on `m`.
function S.triangles(m: Model): string
	local f = m:FindFirstChild("Outfit")
	if not f then
		return m.Name .. ": no clothes"
	end
	local parts, total = {}, 0
	for _, p in ipairs(f:GetChildren()) do
		if p:IsA("MeshPart") then
			local em = AS:CreateEditableMeshAsync(p.MeshContent)
			local n = #em:GetFaces()
			em:Destroy()
			total += n
			table.insert(parts, p.Name .. "=" .. n)
		end
	end
	return m.Name .. ": " .. total .. " | " .. table.concat(parts, " ")
end

-- The REAL character held still at a point of one of the game's own lift clips ("Squat", "Bench", "Deadlift";
-- frac 0..1 of the clip), or standing when lift is nil. It anchors the character and stops its Animate script:
-- that lasts until the play test ends.
function S.freeze(lift: string?, frac: number?): string
	local c = player.Character
	c.HumanoidRootPart.Anchored = true
	local animator = c:FindFirstChildOfClass("Humanoid"):FindFirstChildOfClass("Animator")
	local animate = c:FindFirstChild("Animate")
	if animate then
		animate.Disabled = true
	end
	for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
		t:Stop(0)
	end
	if lift == nil then
		task.wait(0.3)
		return "standing"
	end
	local MLA = require(RS.Shared.Config.MuscleLiftAnimations)
	local id = MLA.repFor(c, lift)
	if not id then
		return "no clip for " .. lift
	end
	local a = Instance.new("Animation")
	a.AnimationId = id
	local track = animator:LoadAnimation(a)
	track.Priority = Enum.AnimationPriority.Action4
	track:Play(0)
	for _ = 1, 60 do
		if track.Length > 0 then
			break
		end
		task.wait(0.1)
	end
	track:AdjustSpeed(0)
	track.TimePosition = track.Length * (frac or 0.5)
	task.wait(0.6)
	return string.format("%s %.0f%% of %.1fs", lift, (frac or 0.5) * 100, track.Length)
end

-- A test skin colour on the real character (a white avatar hides skin showing through white cloth). Server side,
-- this play test only. Parts under cloth keep the cloth's colour: their skin colour is the MuscleWearSkin attribute.
function S.tintSkin(c: Model)
	for _, n in ipairs({ "Head", "UpperTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand",
		"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" }) do
		local part = c:FindFirstChild(n)
		if part then
			if part:GetAttribute("MuscleWearSkin") ~= nil then
				part:SetAttribute("MuscleWearSkin", S.SKIN)
			else
				part.Color = S.SKIN
			end
		end
	end
	local hands = c:FindFirstChild("HandShapes")
	if hands then
		for _, d in ipairs(hands:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Color = S.SKIN
			end
		end
	end
end

-- Ready-made outfits (MuscleWear.Want) in the colours the check pictures of 2026-12-22 used.
do
	local navy, red, grey = Color3.fromRGB(28, 40, 78), Color3.fromRGB(196, 36, 36), Color3.fromRGB(128, 131, 138)
	local black, white, sole = Color3.fromRGB(24, 24, 27), Color3.fromRGB(232, 232, 228), Color3.fromRGB(236, 234, 228)
	local belt = { Outer = black, Lining = red, Stitch = white, Lever = Color3.fromRGB(150, 152, 158) }
	local knees = { kind = "sleeve", colours = { Body = black, Stripes = red, Patch = white } }
	local wrists = { Body = black, Stripes = red, Tail = white }
	local function shoes(c: Color3)
		return { Upper = c, Trim = S.shade(c), Sole = sole }
	end
	local function top(style: string, c: Color3)
		return { style = style, main = c, trim = S.shade(c) }
	end
	S.wants = {
		-- (no shirt: the bare body beside a dressed one shows what the cloth adds; a singlet alone shows its straps)
		none = { cut = "shorts", main = black, panel = black, piping = S.shade(black), shoes = shoes(white) },
		singlet = { cut = "singlet", main = red, panel = black, piping = black, shoes = shoes(black) },
		tee = { cut = "shorts", main = black, panel = black, piping = S.shade(black), top = top("Tee", grey), shoes = shoes(white) },
		teeJog = { cut = "joggers", main = navy, panel = navy, piping = S.shade(navy), top = top("Tee", grey), shoes = shoes(white) },
		long = { cut = "joggers", main = navy, panel = navy, piping = S.shade(navy), top = top("LongSleeve", red), shoes = shoes(white) },
		tank = { cut = "joggers", main = navy, panel = navy, piping = S.shade(navy), top = top("Tank", red), shoes = shoes(black) },
		gym = { cut = "shorts", main = black, panel = black, piping = S.shade(black), top = top("Tee", grey), shoes = shoes(white),
			belt = belt, knees = knees, wrists = wrists },
		meet = { cut = "singlet", main = red, panel = black, piping = black, top = top("Tee", white), shoes = shoes(black),
			belt = belt, knees = knees, wrists = wrists },
	}
end

return "[MuscleClothesStage] ready at " .. tostring(S.base) .. " (use _G.Stage)"
