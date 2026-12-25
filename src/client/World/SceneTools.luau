--!strict
--[[
	SceneTools
	Client / World

	Small helpers the gear sets' scenes share (client Meet/SetMoves): easing, smooth paths, particle emitters, unseen parts to
	hang things on, showing and hiding a prop.
]]

local SceneTools = {}

function SceneTools.clamp01(u: number): number
	return math.clamp(u, 0, 1)
end

-- 0 at `from`, 1 at `to`, slow at both ends.
function SceneTools.ease(from: number, to: number, t: number): number
	local u = SceneTools.clamp01((t - from) / (to - from))
	return u * u * u * (u * (u * 6 - 15) + 10)
end

-- Quick at first, slow to arrive.
function SceneTools.arrive(from: number, to: number, t: number): number
	local u = SceneTools.clamp01((t - from) / (to - from))
	return 1 - (1 - u) ^ 3
end

-- Past the end a little and back.
function SceneTools.spring(from: number, to: number, t: number): number
	local u = SceneTools.clamp01((t - from) / (to - from))
	return 1 + 2.2 * (u - 1) ^ 3 + 1.2 * (u - 1) ^ 2
end

function SceneTools.mix(a: number, b: number, u: number): number
	return a + (b - a) * u
end

-- Through points at times, smoothly (Catmull-Rom on eased time): { { t, Vector3 }, ... }.
function SceneTools.path(keys: { { any } }, t: number): Vector3
	local n = #keys
	if t <= keys[1][1] then
		return keys[1][2]
	elseif t >= keys[n][1] then
		return keys[n][2]
	end
	local i = 1
	while t > keys[i + 1][1] do
		i += 1
	end
	local p1, p2 = keys[i][2] :: Vector3, keys[i + 1][2] :: Vector3
	local t1, t2 = keys[i][1], keys[i + 1][1]
	local span = t2 - t1
	-- (each point's own speed, from its neighbours; standing still at the ends)
	local v1 = if i > 1 then (p2 - keys[i - 1][2]) / (t2 - keys[i - 1][1]) else Vector3.zero
	local v2 = if i + 2 <= n then (keys[i + 2][2] - p1) / (keys[i + 2][1] - t1) else Vector3.zero
	local u = (t - t1) / span
	local u2, u3 = u * u, u * u * u
	return p1 * (2 * u3 - 3 * u2 + 1) + v1 * span * (u3 - 2 * u2 + u) + p2 * (3 * u2 - 2 * u3) + v2 * span * (u3 - u2)
end

function SceneTools.emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Enabled, made.Rate = false, 0
	for key, value in pairs(props) do
		(made :: any)[key] = value
	end
	made.Parent = parent
	return made
end

-- `rate` particles a second, let out by hand: Roblox lets no Rate through at low graphics settings (a weak phone), where the
-- smoke of a scene was simply missing (2026-12-25). Call it every frame while the scene plays; 0 stops it.
local steadied: { [ParticleEmitter]: { at: number, owed: number } } = setmetatable({}, { __mode = "k" }) :: any
function SceneTools.steady(emitter: ParticleEmitter, rate: number)
	local now = os.clock()
	local state = steadied[emitter]
	if state == nil or rate <= 0 then
		steadied[emitter] = { at = now, owed = 0 }
		return
	end
	local owed = state.owed + rate * math.clamp(now - state.at, 0, 0.1)
	local whole = math.floor(owed)
	state.at, state.owed = now, owed - whole
	if whole > 0 then
		emitter:Emit(whole)
	end
end

function SceneTools.spot(folder: Instance, name: string, size: Vector3?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = size or Vector3.new(0.2, 0.2, 0.2)
	part.Parent = folder
	return part
end

function SceneTools.see(model: Model?, share: number)
	for _, d in ipairs(if model then model:GetDescendants() else {}) do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1 - share
		end
	end
end

--[[
	Fades a whole figure (its body, clothes and gear) and gives back exactly what was there: what other code already hides
	stays hidden. `fader(share)`: 1 all there, 0 gone.
]]
function SceneTools.fader(figure: Model): (number) -> ()
	local was: { [Instance]: number }? = nil
	return function(share: number)
		if share >= 0.999 then
			if was then
				for part, before in pairs(was) do
					(part :: any).LocalTransparencyModifier = before
				end
				was = nil
			end
			return
		end
		if was == nil then
			local found = {}
			for _, d in ipairs(figure:GetDescendants()) do
				if d:IsA("BasePart") or d:IsA("Decal") then
					found[d] = d.LocalTransparencyModifier
				end
			end
			was = found
		end
		for part, before in pairs(was :: { [Instance]: number }) do
			(part :: any).LocalTransparencyModifier = math.max(before, 1 - share)
		end
	end
end

return SceneTools
