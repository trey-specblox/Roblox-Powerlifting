--[[
	SkinHoleCheck  (Studio, play test, run on the SERVER, READ-ONLY)

	WHAT IT DOES: finds see-through holes and slivers sticking out on the first player's body, exactly, without
	pictures (a pale skin under bright light hides them; user 2026-12-16). It loads every body piece's real mesh
	(EditableMesh, not the box collision) and shoots a grid of rays (every 0.035 studs) at the body from 8 sides and from
	below. Roblox draws each face from one side only, so a ray only counts as stopped by a face turned towards it.
	  - SKIN HOLE: a ray that gets through while skin is hit close by (0.25 studs) on all four sides, between pieces that
	    should be joined (torso-hips, hips-thighs, arm chain, leg chain, the crotch). Gaps between two separate limbs,
	    or an arm and the body, are counted apart as normal gaps. A spot joined (sky cell by sky cell) to the open air
	    round the body is never a hole: that is the open slit between a hanging arm and the body, which once showed
	    as "armpit holes" (2026-12-16; checked with an armpit hit map: open at the bottom). _G.HOLE_OPEN = true
	    counts those slits again.
	  - SPIKES: torso skin only 1-2 cells thin with sky on both sides: a sliver sticking out of the outline.
	  - "faces hit back": rays whose first face points away (inside-out or folded skin): should stay low.
	Changes nothing. Pose the body first (for example freeze an animation frame); test scripts used
	D:/ClaudeScratch/studio_bridge/holes.luau with the same code.
	Settings (optional, before running): _G.HOLE_STEP (grid, studs), _G.HOLE_R (studs), _G.HOLE_ALL = true to count
	clothes and gear meshes too, _G.HOLE_LIST / _G.SPIKE_LIST (how many to print).
	Reference (2026-12-16, after the back/stomach fix and the open-gap rule): 0-5 skin holes per pose, almost all single
	rays (0.001 sq studs); 120 kg squat 4-9 cells at the hip/thigh join (under the shorts).
]]
local AS = game:GetService("AssetService")
local c = game.Players:GetPlayers()[1].Character
local R15 = { Head=1, UpperTorso=1, LowerTorso=1, LeftUpperArm=1, RightUpperArm=1, LeftLowerArm=1, RightLowerArm=1,
	LeftHand=1, RightHand=1, LeftUpperLeg=1, RightUpperLeg=1, LeftLowerLeg=1, RightLowerLeg=1, LeftFoot=1, RightFoot=1 }
local STEP = _G.HOLE_STEP or 0.035
local SIGN = _G.HOLE_SIGN or 1
FRONT, BACK = 0, 0
SPIKES, SPOT = 0, {}
local RN = math.ceil((_G.HOLE_R or 0.25) / STEP)
local parts = {}
for _, p in ipairs(c:GetDescendants()) do
	if p:IsA("MeshPart") and p.Transparency < 0.5 and (R15[p.Name] or (_G.HOLE_ALL and p.Name ~= "HumanoidRootPart")) then
		local ok, em = pcall(function() return AS:CreateEditableMeshAsync(p.MeshContent) end)
		if ok and em then
			local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, id in ipairs(em:GetVertices()) do local q = em:GetPosition(id); lo = lo:Min(q); hi = hi:Max(q) end
			table.insert(parts, { p = p, em = em, cf = p.CFrame, grow = p.Size / p.MeshSize, lo = lo - Vector3.one * 0.01, hi = hi + Vector3.one * 0.01 })
		end
	end
end
local function boxHit(o, d, lo, hi)
	local t0, t1 = -math.huge, math.huge
	for _, ax in ipairs({ "X", "Y", "Z" }) do
		local oa, da = o[ax], d[ax]
		if math.abs(da) < 1e-9 then
			if oa < lo[ax] or oa > hi[ax] then return false end
		else
			local a, b = (lo[ax] - oa) / da, (hi[ax] - oa) / da
			if a > b then a, b = b, a end
			t0, t1 = math.max(t0, a), math.min(t1, b)
			if t0 > t1 then return false end
		end
	end
	return t1 >= 0
end
local function cast(o, d)
	for _, P in ipairs(parts) do
		local ol = P.cf:PointToObjectSpace(o) / P.grow
		local dl = P.cf:VectorToObjectSpace(d) / P.grow
		if boxHit(ol, dl, P.lo, P.hi) then
			-- (only a face turned TOWARDS the ray blocks it: Roblox draws one side, so a ray that meets the inside of
			--  the far wall through a hole in the near one is seen through)
			local from = ol
			for _ = 1, 8 do
				local face, hit = P.em:RaycastLocal(from, dl)
				if not face or not hit then break end
				local vs = P.em:GetFaceVertices(face)
				local a, b, cc = P.em:GetPosition(vs[1]), P.em:GetPosition(vs[2]), P.em:GetPosition(vs[3])
				local nrm = (b - a):Cross(cc - a)
				local facing = nrm:Dot(dl) * SIGN
				if facing < 0 then FRONT += 1; return P.p.Name end
				BACK += 1
				from = hit + dl.Unit * 0.002
			end
		end
	end
	return nil
end
local LT = c.LowerTorso.CFrame
local centre = LT.Position + Vector3.new(0, 0.3, 0)
local views = {}
for a = 0, 315, 45 do table.insert(views, { name = "yaw" .. a, d = (LT * CFrame.Angles(0, math.rad(a), 0)).LookVector }) end
table.insert(views, { name = "below", d = Vector3.yAxis })
local out, total = {}, 0
for _, v in ipairs(views) do
	local d = v.d
	local u = (math.abs(d.Y) > 0.9) and LT.RightVector or d:Cross(Vector3.yAxis).Unit
	local w = u:Cross(d).Unit
	-- extents from every part's corners
	local umin, umax, wmin, wmax = math.huge, -math.huge, math.huge, -math.huge
	for _, P in ipairs(parts) do
		for _, sx in ipairs({ P.lo.X, P.hi.X }) do for _, sy in ipairs({ P.lo.Y, P.hi.Y }) do for _, sz in ipairs({ P.lo.Z, P.hi.Z }) do
			local q = P.cf:PointToWorldSpace(Vector3.new(sx, sy, sz) * P.grow) - centre
			umin, umax = math.min(umin, q:Dot(u)), math.max(umax, q:Dot(u)); wmin, wmax = math.min(wmin, q:Dot(w)), math.max(wmax, q:Dot(w))
		end end end
	end
	local nu, nw = math.floor((umax - umin) / STEP) + 1, math.floor((wmax - wmin) / STEP) + 1
	local grid = table.create(nu * nw, false)
	local dir = d * 30
	for j = 0, nw - 1 do
		for i = 0, nu - 1 do
			local o = centre + u * (umin + i * STEP) + w * (wmin + j * STEP) - d * 15
			grid[j * nu + i + 1] = cast(o, dir) or false
		end
		if j % 6 == 0 then task.wait() end
	end
	local function at(i, j) if i < 0 or j < 0 or i >= nu or j >= nw then return false end return grid[j * nu + i + 1] end
	local function near(i, j, di, dj)
		for k = 1, RN do local h = at(i + di * k, j + dj * k); if h then return h end end
		return nil
	end
	-- (SPIKES: torso skin only 1-2 cells thin across, with sky on both sides: a sliver sticking out of the outline)
	for j = 0, nw - 1 do for i = 0, nu - 1 do
		local h = at(i, j)
		if h == "UpperTorso" or h == "LowerTorso" then
			local lr = not at(i - 1, j) and (not at(i + 1, j) or (at(i + 1, j) and not at(i + 2, j)))
			local ud = not at(i, j - 1) and (not at(i, j + 1) or (at(i, j + 1) and not at(i, j + 2)))
			if lr or ud then
				SPIKES += 1
				local pw = centre + u * (umin + i * STEP) + w * (wmin + j * STEP)
				local rel = LT:PointToObjectSpace(pw)
				local key = v.name .. string.format(" %s (%.1f, %.1f)", h, rel.X, rel.Y)
				SPOT[key] = (SPOT[key] or 0) + 1
			end
		end
	end end
	-- (OPEN GAPS: a see-through spot joined, sky cell by sky cell, to the open air round the body is the normal space
	--  between an arm and the body (a slanted slit under the armpit has skin above and below each point, so the 4-side
	--  test alone called it a hole). Only spots sealed off on every side count as holes in the skin.)
	local outside = {}
	do
		local stack = {}
		local function push(i, j)
			local k = j * nu + i
			if i >= 0 and j >= 0 and i < nu and j < nw and not outside[k] and not grid[k + 1] then outside[k] = true; table.insert(stack, k) end
		end
		for i = 0, nu - 1 do push(i, 0); push(i, nw - 1) end
		for j = 0, nw - 1 do push(0, j); push(nu - 1, j) end
		while #stack > 0 do
			local k = table.remove(stack)
			local i, j = k % nu, k // nu
			push(i + 1, j); push(i - 1, j); push(i, j + 1); push(i, j - 1)
		end
	end
	local hole, seen = {}, {}
	for j = 0, nw - 1 do for i = 0, nu - 1 do
		if not at(i, j) and (_G.HOLE_OPEN or not outside[j * nu + i]) then
			local a, b, cc, dd = near(i, j, -1, 0), near(i, j, 1, 0), near(i, j, 0, 1), near(i, j, 0, -1)
			if a and b and cc and dd then hole[j * nu + i] = { a, b, cc, dd } end
		end
	end end
	for key, names in pairs(hole) do
		if not seen[key] then
			local stack, n, si, sj, around = { key }, 0, 0, 0, {}
			seen[key] = true
			while #stack > 0 do
				local k = table.remove(stack); n += 1
				local i, j = k % nu, k // nu; si += i; sj += j
				for _, nm in ipairs(hole[k]) do around[nm] = true end
				for _, o in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
					local i2, j2 = i + o[1], j + o[2]
					local k2 = j2 * nu + i2
					if i2 >= 0 and i2 < nu and hole[k2] and not seen[k2] then seen[k2] = true; table.insert(stack, k2) end
				end
			end
			local pw = centre + u * (umin + si / n * STEP) + w * (wmin + sj / n * STEP)
			local rel = LT:PointToObjectSpace(pw)
			local nm = {}; for k in pairs(around) do table.insert(nm, k) end; table.sort(nm)
			total += 1
			table.insert(out, { n = n, s = string.format("%s: %d cells (%.3f sq studs) at LT(%.2f, %.2f, %.2f) between %s", v.name, n, n * STEP * STEP, rel.X, rel.Y, rel.Z, table.concat(nm, "+")) })
		end
	end
end
for _, P in ipairs(parts) do P.em:Destroy() end
table.sort(out, function(a, b) return a.n > b.n end)
-- (SEAM = every piece round the spot is one joined chain: a real hole in the skin. Anything between two separate limbs,
--  or an arm/hand and the body below the shoulder, is the normal gap between them)
local JOIN = {}
local function j(a, b) JOIN[a .. "+" .. b] = true; JOIN[b .. "+" .. a] = true end
j("UpperTorso", "LowerTorso"); j("UpperTorso", "Head")
for _, s in ipairs({ "Left", "Right" }) do
	j("LowerTorso", s .. "UpperLeg"); j(s .. "UpperLeg", s .. "LowerLeg"); j(s .. "LowerLeg", s .. "Foot")
	j("UpperTorso", s .. "UpperArm"); j(s .. "UpperArm", s .. "LowerArm"); j(s .. "LowerArm", s .. "Hand")
end
j("LeftUpperLeg", "RightUpperLeg") -- (the crotch: both thighs meet the hips there)
local seam, normal = {}, 0
for _, o in ipairs(out) do
	local names = string.match(o.s, "between (.+)$")
	local list = string.split(names, "+")
	local ok = true
	for a = 1, #list do for b = a + 1, #list do
		if not JOIN[list[a] .. "+" .. list[b]] then ok = false end
	end end
	if #list == 3 and table.find(list, "LowerTorso") and table.find(list, "LeftUpperLeg") and table.find(list, "RightUpperLeg") then ok = true end
	if ok then table.insert(seam, o) else normal += 1 end
end
out = seam
total = #seam
local lines = { string.format("kg %s lv %s pose %s t %s: %d SKIN HOLES, plus %d normal gaps between limbs (%d meshes; faces hit front %d back %d)", tostring(_G.KG), tostring(_G.LV), tostring(_G.POSE_ID), tostring(_G.POSE_T), total, normal, #parts, FRONT, BACK) }
table.insert(lines, "  torso spike cells: " .. SPIKES)
local sp = {}
for k, n in pairs(SPOT) do table.insert(sp, { k = k, n = n }) end
table.sort(sp, function(a, b) return a.n > b.n end)
for i = 1, math.min(#sp, _G.SPIKE_LIST or 8) do table.insert(lines, string.format("    spikes %d at %s", sp[i].n, sp[i].k)) end
for i = 1, math.min(#out, _G.HOLE_LIST or 25) do table.insert(lines, "  " .. out[i].s) end
local report = table.concat(lines, "\n")
print("[SkinHoleCheck]\n" .. report)
return report
