--!strict
--[[
	SceneMesh
	Client / World

	A sheet drawn and moved by code on this player's screen: water that rises into a wave, a sail that winds and fills
	(the set moves, client Meet/SetMoves). A grid of points, `rows` by `cols`, each with its own colour; `closed` joins the
	last column to the first; `twoSided` for a cloth (Roblox draws a face from one side only).

	PERFORMANCE: about 0.2 ms a frame for 1,000 points (measured in Studio 2026-12-24). No collision, no shadow.
]]

local AssetService = game:GetService("AssetService")

local SceneMesh = {}
SceneMesh.__index = SceneMesh

-- Half the box a sheet may move in: its part is made this big, so it is never thought to be out of the picture.
local ROOM = 40

export type Sheet = typeof(setmetatable({} :: {
	part: MeshPart,
	mesh: EditableMesh,
	rows: number,
	cols: number,
	points: { { number } },
	back: { { number } }?,
	colours: { { number } },
}, SceneMesh))

function SceneMesh.new(rows: number, cols: number, closed: boolean, twoSided: boolean, name: string): Sheet?
	local sheet: Sheet? = nil
	local ok, problem = pcall(function()
		local mesh = AssetService:CreateEditableMesh()
		-- (both sides of a cloth share their colours: half as many to change)
		local function side(flip: boolean, shared: { { number } }?): ({ { number } }, { { number } })
			local points, colours = {}, shared or {}
			for i = 1, rows do
				points[i] = {}
				colours[i] = colours[i] or {}
				for k = 1, cols do
					-- (spread through the whole box at first, so the part is made that big)
					local first, last = i == 1 and k == 1, i == rows and k == cols
					points[i][k] = mesh:AddVertex(if first then Vector3.one * -ROOM elseif last then Vector3.one * ROOM
						else Vector3.new(i * 0.01, 0, k * 0.01))
					colours[i][k] = colours[i][k] or mesh:AddColor(Color3.new(1, 1, 1), 1)
				end
			end
			for i = 1, rows - 1 do
				for k = 1, if closed then cols else cols - 1 do
					local n = k % cols + 1
					local a, b, c, d = points[i][k], points[i][n], points[i + 1][k], points[i + 1][n]
					local ca, cb, cc, cd = colours[i][k], colours[i][n], colours[i + 1][k], colours[i + 1][n]
					if flip then
						mesh:SetFaceColors(mesh:AddTriangle(a, b, c), { ca, cb, cc })
						mesh:SetFaceColors(mesh:AddTriangle(b, d, c), { cb, cd, cc })
					else
						mesh:SetFaceColors(mesh:AddTriangle(a, c, b), { ca, cc, cb })
						mesh:SetFaceColors(mesh:AddTriangle(b, c, d), { cb, cc, cd })
					end
				end
			end
			return points, colours
		end
		local points, colours = side(false)
		local back
		if twoSided then
			back = side(true, colours)
		end
		local part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
		part.Name = name
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		sheet = setmetatable({ part = part, mesh = mesh, rows = rows, cols = cols, points = points, back = back, colours = colours }, SceneMesh) :: any
	end)
	if not ok then
		warn("[SceneMesh] " .. name .. " could not be made: " .. tostring(problem))
	end
	return sheet
end

function SceneMesh.set(self: Sheet, row: number, col: number, at: Vector3)
	self.mesh:SetPosition(self.points[row][col], at)
	local back = self.back
	if back then
		self.mesh:SetPosition(back[row][col], at)
	end
end

function SceneMesh.colour(self: Sheet, row: number, col: number, colour: Color3)
	self.mesh:SetColor(self.colours[row][col], colour)
end

function SceneMesh.destroy(self: Sheet)
	self.part:Destroy()
	self.mesh:Destroy()
end

return SceneMesh
