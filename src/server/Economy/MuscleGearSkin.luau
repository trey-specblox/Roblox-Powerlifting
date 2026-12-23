--!strict
--[[
	MuscleGearSkin: a garment's hidden layer cut straight from a body piece's own surface (MuscleGearFit adds it to the
	cloth). Its own file because MuscleGearFit is close to the longest a script may be (200,000 characters).
	It only READS the body: nothing here changes a body part.
]]

local AssetService = game:GetService("AssetService")

local MuscleGearSkin = {}

-- The low part of a piece's own surface, `off` studs off its skin: its points (the tool's axes) and its triangles. Only
-- the triangles with a corner under `zTop`; of those facing forward, the ones with a corner under `zFront` (higher).
function MuscleGearSkin.low(part: MeshPart, restAt: Vector3, zTop: number, zFront: number, off: number): ({ Vector3 }, { { number } })
	local em = AssetService:CreateEditableMeshAsync(part.MeshContent)
	local grow = if part.MeshSize.Magnitude > 0 then part.Size / part.MeshSize else Vector3.one
	local at: { [number]: Vector3 } = {}
	for _, id in ipairs(em:GetVertices()) do
		at[id] = em:GetPosition(id) * grow + restAt
	end
	-- (each spot's own way out, shared by every point on it: a mesh doubled along its seams stays closed)
	local function spot(q: Vector3): string
		return string.format("%.3f,%.3f,%.3f", q.X + 0.0005, q.Y + 0.0005, q.Z + 0.0005)
	end
	local out: { [string]: Vector3 } = {}
	local picked: { { number } } = {}
	for _, face in ipairs(em:GetFaces()) do
		local ids = em:GetFaceVertices(face)
		local pa, pb, pc = at[ids[1]], at[ids[2]], at[ids[3]]
		local n = (pb - pa):Cross(pc - pa)
		if n.Magnitude > 1e-6 then
			for _, id in ipairs(ids) do
				local key = spot(at[id])
				out[key] = (out[key] or Vector3.zero) + n
			end
			local low = math.min(pa.Y, pb.Y, pc.Y)
			if low < zTop or (low < zFront and n.Unit.Z < -0.55) then
				table.insert(picked, ids)
			end
		end
	end
	em:Destroy()
	local points: { Vector3 } = {}
	local numberAt: { [string]: number } = {}
	local triangles: { { number } } = {}
	for _, ids in ipairs(picked) do
		local triangle = table.create(3)
		for i, id in ipairs(ids) do
			local key = spot(at[id])
			local n = numberAt[key]
			if n == nil then
				local way = out[key]
				local q = at[id] + (if way.Magnitude > 1e-6 then way.Unit * off else Vector3.zero)
				table.insert(points, Vector3.new(-q.X, q.Z, q.Y))
				n = #points
				numberAt[key] = n
			end
			triangle[i] = n
		end
		if triangle[1] ~= triangle[2] and triangle[2] ~= triangle[3] and triangle[1] ~= triangle[3] then
			table.insert(triangles, triangle)
		end
	end
	return points, triangles
end

return MuscleGearSkin
