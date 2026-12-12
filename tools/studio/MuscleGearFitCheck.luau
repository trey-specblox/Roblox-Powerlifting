--[[
	MuscleGearFitCheck (Studio play test, SERVER side; read-only apart from building a test body in ServerStorage).

	WHAT IT DOES. The game fits worn gear to each muscle body with src/server/Economy/MuscleGearFit.luau, a
	step-for-step copy of the Blender tool art/scripts/muscle_singlet_fit_01.py. This check holds the two against each
	other for one body: it fits the singlet in the game and compares every point with the tool's result for the same
	body. It also fits the belt and prints its numbers. It changes no player, no save and no script.

	BEFORE RUNNING
	  1. Make the tool's result for the body from the game's own data (kg, level 0..1):
	       SINGLET_GAME="59,0" blender -b --python art/scripts/muscle_singlet_fit_01.py -- D:/ClaudeScratch/gearfit/game/py_59_0.json
	  2. Put its "singlet.points" array into a TEMPORARY ModuleScript ReplicatedStorage.Shared.MuscleGearTest.P59_0
	     that returns the JSON text { "points": [...] } (src/shared/MuscleGearTest/P59_0.luau; remove it after the
	     test, file first and folder second: it must never stay in src).
	  3. Start a play test (Rojo misses edits made during Play) and run this in the SERVER command bar, with KG, LEVEL
	     and DATA set to match.

	PASS = "worst distance" under 0.003 studs and the same number of points. (2026-12-09: 59 kg untrained 0.0022,
	120 kg trained 0.0001, 120 kg untrained 0.0009; the fit took 240 to 440 ms on the server. The fitter changed
	later the same day (flat faces cleared from the hips down, hidden layers tucked under the sheet, the shorts cut):
	see DEVELOPMENT_STATUS.md for whether it was checked again.)
]]
-- CUT: nil for the singlet, "shorts" for the always-on shorts (make the tool's result with SINGLET_CUT=shorts too).
local KG, LEVEL, DATA, CUT = 59, 0, "P59_0", nil

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local economy = ServerScriptService:FindFirstChild("Server") and ServerScriptService.Server:FindFirstChild("Economy")
local dataFolder = ReplicatedStorage:FindFirstChild("Shared") and ReplicatedStorage.Shared:FindFirstChild("MuscleGearTest")
local dataModule = dataFolder and dataFolder:FindFirstChild(DATA)
if not (economy and economy:FindFirstChild("MuscleBody") and economy:FindFirstChild("MuscleGearFit")) then
	print("[MuscleGearFitCheck] FAILED: MuscleBody / MuscleGearFit not found. Nothing was done.")
	return
end
if not dataModule then
	print("[MuscleGearFitCheck] FAILED: ReplicatedStorage.Shared.MuscleGearTest." .. DATA .. " not found. Nothing was done.")
	return
end
local MuscleBody = require(economy.MuscleBody)
local MuscleGearFit = require(economy.MuscleGearFit)
local t = MuscleBody.templatesFor(LEVEL, LEVEL, LEVEL, KG)
if not t then
	print("[MuscleGearFitCheck] FAILED: no body for " .. KG .. " kg at level " .. LEVEL .. ". Nothing was done.")
	return
end
local child = { Waist = "UpperTorso", LeftHip = "LeftUpperLeg", LeftKnee = "LeftLowerLeg", LeftShoulder = "LeftUpperArm" }
local jointAt = { Neck = t.rest.UpperTorso.Position + t.neckMark }
for joint, part in pairs(child) do
	jointAt[joint] = t.rest[part].Position + t.joints[joint].inChild
end
local t0 = os.clock()
local fitted = MuscleGearFit.singlet(t.body, t.rest, jointAt, MuscleBody.classSize(KG).X, CUT)
if not fitted then
	print("[MuscleGearFitCheck] FAILED: the fitter returned nothing.")
	return
end
local ms = (os.clock() - t0) * 1000
local mine = fitted.singlet.points
local theirs = HttpService:JSONDecode(require(dataModule)).points
local n, m = #mine // 3, #theirs // 3
local worst, sum = 0, 0
for i = 1, n do
	local x, y, z = mine[i * 3 - 2], mine[i * 3 - 1], mine[i * 3]
	local best = math.huge
	-- (the same point is expected at the same place in the list; look near it first, then everywhere)
	if i <= m then
		best = (x - theirs[i * 3 - 2]) ^ 2 + (y - theirs[i * 3 - 1]) ^ 2 + (z - theirs[i * 3]) ^ 2
	end
	if best > 1e-6 then
		for j = 1, m do
			local d = (x - theirs[j * 3 - 2]) ^ 2 + (y - theirs[j * 3 - 1]) ^ 2 + (z - theirs[j * 3]) ^ 2
			if d < best then
				best = d
			end
		end
	end
	worst = math.max(worst, math.sqrt(best))
	sum += math.sqrt(best)
	if i % 400 == 0 then
		task.wait()
	end
end
print(string.format("[MuscleGearFitCheck] %d kg level %.2f: game %d points / %d triangles in %.0f ms, tool %d points; worst distance %.4f, mean %.5f -> %s",
	KG, LEVEL, n, #fitted.singlet.faces // 4, ms, m, worst, sum / n, if worst < 0.003 and n == m then "PASS" else "DIFFERENT"))
t0 = os.clock()
local belt = MuscleGearFit.belt(t.body, t.rest, jointAt, 0.045)
if belt then
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for i = 1, #belt.points // 3 do
		local p = Vector3.new(belt.points[i * 3 - 2], belt.points[i * 3 - 1], belt.points[i * 3])
		lo, hi = lo:Min(p), hi:Max(p)
	end
	print(string.format("[MuscleGearFitCheck] belt: %d points / %d triangles in %.0f ms, from %s to %s",
		#belt.points // 3, #belt.faces // 4, (os.clock() - t0) * 1000, tostring(lo), tostring(hi)))
else
	print("[MuscleGearFitCheck] belt: the fitter returned nothing.")
end
