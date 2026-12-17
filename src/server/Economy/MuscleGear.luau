--!strict
--[[
	MuscleGear: worn gear for the muscle body, built at run time as bendable meshes (GAME_DESIGN §38.2: muscle bodies
	only; the method and what was tried are in art/scripts/muscle_singlet_fit_01.py and muscle_belt_fit_01.py).

	The muscle body has no fixed builds: its shape runs with the weight class, the three lift levels and fat. So a
	garment cannot be an uploaded mesh per build as the cartoon gear was. It arrives here as DATA fitted to one body
	(art/scripts/export_muscle_gear.py: points, triangles with a colour each, and what every point rides on) and is
	built into ONE MeshPart with its colours on its points.

	STIFF GEAR (the belt) rides on one body piece: it is welded there.

	CLOTH (the singlet) rides on several: each of its points follows one or two JOINTS. A joint is a Bone inside a
	body piece, named as the garment's data names it:
	  * a body piece's own joint (LowerTorso, LeftUpperLeg, ...) sits at the piece's middle and turns with the piece;
	  * a HELPER joint (LeftHipHalf, RightHipHalf) sits in one piece at a given point and is turned by the client
	    every frame to HALF the turn another piece has made against it (src/client/World/MuscleGearJoints.luau). The
	    seat of the singlet rides on the hips, the top of each leg passes through the helper to the thigh, and a
	    hidden under-layer rides on the helper: that is what keeps the seat one smooth shape when the hips bend.

	Nothing here decides who wears what, and nothing is saved: the caller passes the body's rest places
	(MuscleBody.templatesFor(...).rest) and the colours. Needs the experience's "Allow Mesh / Image APIs".
]]

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")

local MuscleGear = {}

export type Piece = {
	points: { number }, -- x, y, z, ... in the body's rest frame (Roblox axes, studs, y from the floor)
	faces: { number }, -- a, b, c, colour, ... (0-based points, 0-based index into `colours`)
	colours: { string },
	follow: { { number } }?, -- per point: joint, share, joint, share ... (0-based index into the set's `joints`)
	on: string?, -- a stiff piece: the body piece it is welded to
}
-- (`push`, a KNEECAP helper: as well as half the turn, it moves the cloth on it forward along the half-turned front,
--  by push x a share of the bend that rises from pushFrom to pushTo radians: MuscleGearJoints, MuscleGearLimbs.knee)
-- (`share`: how much of the turn it takes, 0.5 when nil: knee sleeves add quarter and three-quarter helpers)
export type Helper = { ["in"]: string, half_of: string, at: { number }, push: { number }?, pushFrom: number?, pushTo: number?,
	share: number? }
export type Palette = { [string]: Color3 }

local HELPER_TAG = "MuscleGearHelper" -- on every helper's Bone, so each client finds the ones it must turn
local HELPER_OF = "MuscleGearHalfOf" -- attribute on a helper's Bone: the body piece whose turn it halves
local HELPER_PUSH = "MuscleGearPush" -- (a kneecap helper: Vector3 in its piece's frame, and the bend range, Vector2)
local HELPER_PUSH_RANGE = "MuscleGearPushRange"
local HELPER_SHARE = "MuscleGearTurnShare"
-- A joint's Bone is NEVER named as its body piece: an animation's poses are applied by name to Bones as well as to the
-- body's own joints, so a Bone called "LeftUpperLeg" inside the thigh was turned a second time on top of the thigh's
-- own turn, and the cloth's legs swung out of the thighs whenever an animation played (Studio, 2026-12-09).
local JOINT_PREFIX = "Gear_"

-- The piece as a MeshPart, and where its middle belongs in the body's rest frame. `joints` are the names the piece's
-- `follow` indexes; `bindAt` gives each one's place in the rest frame.
function MuscleGear.build(piece: Piece, palette: Palette, joints: { string }?, bindAt: { [string]: Vector3 }?): (MeshPart?, Vector3)
	local n = #piece.points // 3
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local P = table.create(n, Vector3.zero)
	for i = 1, n do
		local p = Vector3.new(piece.points[i * 3 - 2], piece.points[i * 3 - 1], piece.points[i * 3])
		P[i] = p
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local centre = (lo + hi) / 2
	local em = AssetService:CreateEditableMesh()
	local ids = table.create(n, 0)
	for i = 1, n do
		ids[i] = em:AddVertex(P[i] - centre)
	end
	if piece.follow and joints and bindAt then
		local bones: { [number]: number } = {}
		for j, name in ipairs(joints) do
			local at = bindAt[name]
			if at then
				bones[j - 1] = em:AddBone({ Name = JOINT_PREFIX .. name, CFrame = CFrame.new(at - centre), Virtual = false })
			end
		end
		for i = 1, n do
			local row = piece.follow[i]
			local who, share = {}, {}
			for k = 1, #row, 2 do
				local bone = bones[row[k]]
				if bone then
					table.insert(who, bone)
					table.insert(share, row[k + 1])
				end
			end
			if #who > 0 then
				em:SetVertexBones(ids[i], who)
				em:SetVertexBoneWeights(ids[i], share)
			end
		end
	end
	local colourIds = table.create(#piece.colours, 0)
	for c, name in ipairs(piece.colours) do
		colourIds[c] = em:AddColor(palette[name] or Color3.new(1, 0, 1), 1)
	end
	for f = 1, #piece.faces, 4 do
		local face = em:AddTriangle(ids[piece.faces[f] + 1], ids[piece.faces[f + 1] + 1], ids[piece.faces[f + 2] + 1])
		local c = colourIds[piece.faces[f + 3] + 1]
		em:SetFaceColors(face, { c, c, c })
	end
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(em))
	if result ~= Enum.CreateContentResult.Success then
		em:Destroy()
		warn("[MuscleGear] " .. tostring(result))
		return nil, centre
	end
	local ok, made = pcall(function()
		return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	em:Destroy()
	if not ok then
		warn("[MuscleGear] " .. tostring(made))
		return nil, centre
	end
	local part = made :: MeshPart
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	return part, centre
end

-- A joint (Bone) called `name` in `body`'s piece `inPiece`, `offset` from the piece's middle; made once per body.
-- (one already there in another place is replaced: a body that grows in place, LifterBodyService.regrow, keeps the
--  old body's joints on its new pieces, and cloth bound to them bent about the old knee: torn knee sleeves, Studio
--  2026-12-14. Replaced, not moved, so MuscleGearJoints on the clients picks up the new place of a helper)
local function jointIn(body: Model, inPiece: string, name: string, offset: Vector3): Bone?
	local piece = body:FindFirstChild(inPiece)
	if not (piece and piece:IsA("BasePart")) then
		return nil
	end
	local bone = piece:FindFirstChild(name)
	if bone and bone:IsA("Bone") then
		if (bone.CFrame.Position - offset).Magnitude < 1e-4 then
			return bone
		end
		bone:Destroy()
	end
	local made = Instance.new("Bone")
	made.Name = name
	made.CFrame = CFrame.new(offset)
	made.Parent = piece
	return made
end

--[[
	Puts a built piece on `body` (a character or figure made of muscle pieces). `centre` is from build; `rest` is the
	body's rest places (piece name -> CFrame); `anchor` is the body piece the part is welded to (a stiff piece's `on`;
	for cloth the LowerTorso: the weld only carries the part along, its points follow their joints).
]]
function MuscleGear.attach(body: Model, part: MeshPart, centre: Vector3, rest: { [string]: CFrame }, anchor: string,
	joints: { string }?, helpers: { [string]: Helper }?): boolean
	local onto = body:FindFirstChild(anchor)
	local ontoRest = rest[anchor]
	if not (onto and onto:IsA("BasePart") and ontoRest) then
		return false
	end
	for _, name in ipairs(joints or {}) do
		local helper = if helpers then helpers[name] else nil
		if helper then
			local home = rest[helper["in"]]
			if home then
				local at = Vector3.new(helper.at[1], helper.at[2], helper.at[3])
				local bone = jointIn(body, helper["in"], JOINT_PREFIX .. name, at - home.Position)
				if bone then
					local push = helper.push
					bone:SetAttribute(HELPER_PUSH, if push
						then home:VectorToObjectSpace(Vector3.new(push[1], push[2], push[3])) else nil)
					bone:SetAttribute(HELPER_PUSH_RANGE, if push
						then Vector2.new(helper.pushFrom or 0, helper.pushTo or math.pi) else nil)
					bone:SetAttribute(HELPER_SHARE, helper.share)
					bone:SetAttribute(HELPER_OF, helper.half_of)
					CollectionService:AddTag(bone, HELPER_TAG)
				end
			end
		else
			jointIn(body, name, JOINT_PREFIX .. name, Vector3.zero)
		end
	end
	part.CFrame = onto.CFrame * ontoRest:Inverse() * CFrame.new(centre)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = onto
	weld.Part1 = part
	weld.Parent = part
	part.Parent = body
	return true
end

-- Where each of `joints` sits in the rest frame: a body piece's joint at its piece's middle, a helper at its point.
function MuscleGear.bindPlaces(joints: { string }, rest: { [string]: CFrame }, helpers: { [string]: Helper }?): { [string]: Vector3 }
	local out: { [string]: Vector3 } = {}
	for _, name in ipairs(joints) do
		local helper = if helpers then helpers[name] else nil
		if helper then
			out[name] = Vector3.new(helper.at[1], helper.at[2], helper.at[3])
		elseif rest[name] then
			out[name] = rest[name].Position
		end
	end
	return out
end

MuscleGear.HelperTag = HELPER_TAG
MuscleGear.HelperOf = HELPER_OF

return MuscleGear
