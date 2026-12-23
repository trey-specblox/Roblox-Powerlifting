--!strict
--[[
	SoftFollow
	Client / World

	A point that follows another softly, for cutscene cameras (user 2026-12-20: "Just have smooth camera movement, no sharp
	camera turns or changes"): it starts from standing still, speeds up, slows down and settles, and never jerks when its
	goal jumps. (Moving a share of the way every frame, as scenes did, starts at full speed: that was the jerk.)

		local eye = SoftFollow.new(camera.CFrame.Position)
		-- every frame:
		local at = eye:step(whereItShouldBe, 4) -- higher = closer behind; it is there in about 5 / rate seconds
]]

local SoftFollow = {}
SoftFollow.__index = SoftFollow

export type SoftFollow = typeof(setmetatable({} :: { at: Vector3, speed: Vector3, clock: number }, SoftFollow))

function SoftFollow.new(at: Vector3): SoftFollow
	return setmetatable({ at = at, speed = Vector3.zero, clock = os.clock() }, SoftFollow)
end

-- One frame toward `goal`; returns where the point is now.
function SoftFollow.step(self: SoftFollow, goal: Vector3, rate: number): Vector3
	local now = os.clock()
	local dt = math.clamp(now - self.clock, 0, 0.1)
	self.clock = now
	-- (a critically damped spring, worked out exactly: the same at any frame rate)
	local gap = self.at - goal
	local push = (self.speed + gap * rate) * dt
	local fade = math.exp(-rate * dt)
	self.at = goal + (gap + push) * fade
	self.speed = (self.speed - push * rate) * fade
	return self.at
end

-- Straight there, standing still (a new scene, a change of place).
function SoftFollow.jump(self: SoftFollow, at: Vector3)
	self.at, self.speed, self.clock = at, Vector3.zero, os.clock()
end

return SoftFollow
