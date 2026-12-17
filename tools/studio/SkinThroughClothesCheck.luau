--[[
	SkinThroughClothesCheck  (Studio, play test, run on the SERVER, READ-ONLY)

	WHAT IT DOES: finds skin poking through clothes and gear on the first player's character, exactly, without pictures.
	Rays from 8 sides around the body: where the first thing a ray meets is skin and a garment lies just behind it
	(within _G.POKE_D studs, default 0.08), the skin pokes through the cloth there. Prints the count per garment and body
	piece ("MuscleSinglet <- UpperTorso: 12"). Spots right at a hem or cuff edge count too: look at the picture before
	calling them faults (2026-12-17: thigh and calf spots at the singlet's leg hems and the knee sleeves' tops were edges).
	Changes nothing. Pose and dress the body first. Settings: _G.POKE_STEP (grid, studs), _G.POKE_D.
	Reference (2026-12-17, untrained 120 kg, full meet kit): 0 through the singlet's torso and the belt standing, walking,
	squat and deadlift.
]]
local AS = game:GetService("AssetService")
local c = game.Players:GetPlayers()[1].Character
local R15 = { Head=1, UpperTorso=1, LowerTorso=1, LeftUpperArm=1, RightUpperArm=1, LeftLowerArm=1, RightLowerArm=1,
	LeftHand=1, RightHand=1, LeftUpperLeg=1, RightUpperLeg=1, LeftLowerLeg=1, RightLowerLeg=1, LeftFoot=1, RightFoot=1 }
local STEP, PD = _G.POKE_STEP or 0.035, _G.POKE_D or 0.08
local parts = {}
for _, p in ipairs(c:GetDescendants()) do
	if p:IsA("MeshPart") and p.Transparency < 0.5 and p.Name ~= "HumanoidRootPart" and p.Parent.Name ~= "HandShapes" then
		local ok, em = pcall(function() return AS:CreateEditableMeshAsync(p.MeshContent) end)
		if ok and em then table.insert(parts, { p = p, em = em, g = p.Size / p.MeshSize, skin = R15[p.Name] ~= nil and p.Parent == c }) end
	end
end
local function first(o, d, onlyCloth)
	local best, bd, bp = nil, math.huge, nil
	for _, P in ipairs(parts) do
		if not onlyCloth or not P.skin then
			local ol = P.p.CFrame:PointToObjectSpace(o) / P.g
			local dl = P.p.CFrame:VectorToObjectSpace(d) / P.g
			local face, hit = P.em:RaycastLocal(ol, dl)
			if face then
				local vs = P.em:GetFaceVertices(face)
				local a, b, cc = P.em:GetPosition(vs[1]), P.em:GetPosition(vs[2]), P.em:GetPosition(vs[3])
				if (b - a):Cross(cc - a):Dot(dl) < 0 then
					local w = P.p.CFrame:PointToWorldSpace(hit * P.g)
					local dist = (w - o).Magnitude
					if dist < bd then best, bd, bp = P, dist, w end
				end
			end
		end
	end
	return best, bp
end
local LT = c.LowerTorso.CFrame
local centre = LT.Position + Vector3.new(0, 0.3, 0)
local tally, total = {}, 0
local views = {}
for a = 0, 315, 45 do table.insert(views, (LT * CFrame.Angles(0, math.rad(a), 0)).LookVector) end
for _, d in ipairs(views) do
	local u = d:Cross(Vector3.yAxis).Unit; local w = u:Cross(d).Unit
	for j = -2.6, 2.4, STEP do
		for i = -1.8, 1.8, STEP do
			local o = centre + u * i + w * j - d * 8
			local P, hit = first(o, d * 16, false)
			if P and P.skin then
				local C, chit = first(hit - d * 0.001, d * PD, true)
				if C then
					local key = C.p.Name .. " <- " .. P.p.Name
					tally[key] = (tally[key] or 0) + 1; total += 1
				end
			end
		end
		task.wait()
	end
end
for _, P in ipairs(parts) do P.em:Destroy() end
local lines = { string.format("skin through clothes: %d cells", total) }
local list = {}
for k, n in pairs(tally) do table.insert(list, { k = k, n = n }) end
table.sort(list, function(a, b) return a.n > b.n end)
for i = 1, math.min(10, #list) do table.insert(lines, string.format("  %s: %d", list[i].k, list[i].n)) end
return table.concat(lines, "\n")
