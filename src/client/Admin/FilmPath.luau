--!strict
--[[
	FilmPath
	Client / Admin

	A smooth camera move through the points dropped with the free camera (AdminFreecam: K drops one, P plays it). One unbroken
	curve: no stop and no corner at a point, slow away from the first and slow into the last. A long stretch between two points
	takes more of the time than a short one.
]]

local FilmPath = {}

export type Point = { position: Vector3, look: Vector3, fov: number }

local points: { Point } = {}
local times: { number } = {}

function FilmPath.add(frame: CFrame, fov: number)
	table.insert(points, { position = frame.Position, look = frame.LookVector, fov = fov })
end

function FilmPath.undo()
	table.remove(points)
end

function FilmPath.clear()
	table.clear(points)
end

function FilmPath.count(): number
	return #points
end

-- Works the timing out again: call before playing.
function FilmPath.ready(): boolean
	table.clear(times)
	for index, point in ipairs(points) do
		if index == 1 then
			times[1] = 0
		else
			local last = points[index - 1]
			local turned = math.acos(math.clamp(point.look:Dot(last.look), -1, 1))
			times[index] = times[index - 1] + math.max(0.05, (point.position - last.position).Magnitude, turned * 8)
		end
	end
	return #points >= 2
end

local function slope(get: (Point) -> any, index: number): any
	local before, after = math.max(1, index - 1), math.min(#points, index + 1)
	return (get(points[after]) - get(points[before])) / (times[after] - times[before])
end

local function along(get: (Point) -> any, index: number, s: number, h: number): any
	local s2, s3 = s * s, s * s * s
	return get(points[index]) * (2 * s3 - 3 * s2 + 1) + slope(get, index) * ((s3 - 2 * s2 + s) * h)
		+ get(points[index + 1]) * (3 * s2 - 2 * s3) + slope(get, index + 1) * ((s3 - s2) * h)
end

-- The camera `u` (0..1) of the way through the time.
function FilmPath.at(u: number): (CFrame, number)
	u = math.clamp(u, 0, 1)
	-- (eased over the first and last fifth, even speed between)
	local edge = 0.2
	local gone = if u < edge then u * u / (2 * edge) elseif u > 1 - edge then (1 - edge) - (1 - u) * (1 - u) / (2 * edge) else u - edge / 2
	local t = gone / (1 - edge) * times[#times]
	local index = #points - 1
	for i = 1, #points - 1 do
		if t <= times[i + 1] then
			index = i
			break
		end
	end
	local h = times[index + 1] - times[index]
	local s = math.clamp((t - times[index]) / h, 0, 1)
	local position = along(function(p: Point) return p.position end, index, s, h)
	local look = along(function(p: Point) return p.look end, index, s, h)
	local fov = along(function(p: Point) return p.fov end, index, s, h)
	return CFrame.lookAlong(position, if look.Magnitude > 0.01 then look.Unit else points[index].look), fov
end

return FilmPath
