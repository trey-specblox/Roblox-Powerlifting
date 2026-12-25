--!strict
--!native
--!optimize 2
--[[
	OutlineMaths
	Server / Economy

	The heavy part of fitting clothes, shared by MuscleGearFit and MuscleGearLimbs, and the pause that keeps the server from
	standing still meanwhile (user 2026-12-24: "their is a lot of stutter in the game"; in the first half minute of a server the
	fits of the coaches and gym people took 7.9 of 9 seconds, in lumps of up to half a second).

		hull(points)   the rubber band round flat points { x, y }: the same answer as the plain way (sort with a comparison, then a
		               monotone chain), about four times quicker: whole numbers of points at one x keep only their lowest and
		               highest, and the x's are sorted as plain numbers. Does not change `points`.
		breathe()      call between two steps of a long job: waits for the next frame once this frame's share is used up. Yields.
]]

local RunService = game:GetService("RunService")

local OutlineMaths = {}

-- How long all fits together may work in one frame before they wait for the next (seconds).
local FRAME_SHARE = 0.018

local frameAt = os.clock()
RunService.Heartbeat:Connect(function()
	frameAt = os.clock()
end)

function OutlineMaths.breathe()
	if os.clock() - frameAt > FRAME_SHARE then
		task.wait()
	end
end

function OutlineMaths.hull(pts: { { number } }): { { number } }
	local low: { [number]: number }, high: { [number]: number } = {}, {}
	local xs: { number } = {}
	local count = 0
	for _, p in ipairs(pts) do
		local x, y = p[1], p[2]
		local l = low[x]
		if l == nil then
			count += 1
			xs[count] = x
			low[x], high[x] = y, y
		elseif y < l then
			low[x] = y
		elseif y > high[x] then
			high[x] = y
		end
	end
	table.sort(xs)
	-- (sorted, one x after another, lowest first)
	local px, py = table.create(2 * count, 0), table.create(2 * count, 0)
	local n = 0
	for i = 1, count do
		local x = xs[i]
		local l, h = low[x], high[x]
		n += 1
		px[n], py[n] = x, l
		if h ~= l then
			n += 1
			px[n], py[n] = x, h
		end
	end
	local out: { { number } } = {}
	if n < 3 then
		for i = 1, n do
			out[i] = { px[i], py[i] }
		end
		return out
	end
	local stack = table.create(n, 0)
	local function chain(from: number, to: number, step: number)
		local top = 0
		for i = from, to, step do
			local x, y = px[i], py[i]
			while top >= 2 do
				local o, a = stack[top - 1], stack[top]
				if (px[a] - px[o]) * (y - py[o]) - (py[a] - py[o]) * (x - px[o]) <= 0 then
					top -= 1
				else
					break
				end
			end
			top += 1
			stack[top] = i
		end
		for i = 1, top - 1 do
			table.insert(out, { px[stack[i]], py[stack[i]] })
		end
	end
	chain(1, n, 1)
	chain(n, 1, -1)
	return out
end

return OutlineMaths
