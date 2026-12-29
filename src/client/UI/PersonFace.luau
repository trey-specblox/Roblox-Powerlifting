--!strict
--[[
	PersonFace
	Client / UI

	A still picture of somebody in the gym (head and shoulders, one ViewportFrame each, drawn once and kept), for the QUESTS board
	and the COACH page of the stats card. `key`: a gym person's id (GymPeopleConfig), "Coach_<lift>" for a lift coach, or
	"Coach_Owner" for the Gym Owner. Clone what of() returns, and give the copy its own camera.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local ClothesConfig = require(Config:WaitForChild("ClothesConfig"))
local CoachingConfig = require(Config:WaitForChild("CoachingConfig"))

local PersonFace = {}

local faces: { [string]: ViewportFrame } = {}

-- Where a person stands in the world, or nil when they are too far away to be loaded here.
function PersonFace.figureOf(key: string): Instance?
	local gym = Workspace:FindFirstChild("StarterGym")
	local lift = string.match(key, "^Coach_(%w+)$")
	local group = if lift then Workspace:FindFirstChild("QuestCoaches") else gym and gym:FindFirstChild("GymPeople")
	return group and group:FindFirstChild(if lift == CoachingConfig.OwnerId then "GymOwner" elseif lift then "QuestCoach_" .. lift else key)
end

-- Where every piece of a figure is when it stands straight, not doing anything: the clothes are made round that pose, and
-- a still picture doesn't bend them.
local function standing(figure: Instance): { [BasePart]: CFrame }
	local rest: { [BasePart]: CFrame } = {}
	local root = figure:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return rest
	end
	rest[root] = CFrame.identity
	-- { one piece, the other, the second's place from the first (nil: as they are now, a stiff joint) }
	local links: { { any } } = {}
	for _, joint in ipairs(figure:GetDescendants()) do
		if joint:IsA("Motor6D") then
			table.insert(links, { joint.Part0, joint.Part1, joint.C0 * joint.C1:Inverse() })
		elseif joint:IsA("AnimationConstraint") or joint:IsA("RigidConstraint") then
			-- (bodies' joints; hair and hats)
			local from, to = joint.Attachment0, joint.Attachment1
			if from and to then
				table.insert(links, { from.Parent, to.Parent, from.CFrame * to.CFrame:Inverse() })
			end
		elseif joint:IsA("WeldConstraint") or joint:IsA("Weld") then
			table.insert(links, { joint.Part0, joint.Part1 })
		end
	end
	for _ = 1, 12 do
		local moved = false
		for _, link in ipairs(links) do
			local one, other = link[1], link[2]
			if one and other and (rest[one] == nil) ~= (rest[other] == nil) then
				local step = link[3] or one.CFrame:ToObjectSpace(other.CFrame)
				if rest[one] then
					rest[other] = rest[one] * step
				else
					rest[one] = rest[other] * step:Inverse()
				end
				moved = true
			end
		end
		if not moved then
			break
		end
	end
	-- A one-piece outfit's own box stands well above where the body bends it to: its collar goes to the top of the chest.
	local chest, head = figure:FindFirstChild("UpperTorso"), figure:FindFirstChild("Head")
	if chest and head and chest:IsA("BasePart") and head:IsA("BasePart") and rest[chest] and rest[head] then
		local collar = rest[chest].Position.Y + chest.Size.Y * 0.43
		for part, at in pairs(rest) do
			if part.Name ~= "Handle" and part.Size.Y > 4 and at.Position.Y + part.Size.Y / 2 > rest[head].Position.Y + head.Size.Y then
				rest[part] = at + Vector3.new(0, collar - part.Size.Y / 2 - at.Position.Y, 0)
			end
		end
	end
	return rest
end

-- A still of the person's head and shoulders; nil when they aren't loaded.
function PersonFace.of(key: string): ViewportFrame?
	local known = faces[key]
	if known then
		return known
	end
	local figure = PersonFace.figureOf(key)
	-- (a lift coach far off in another room: the dressed figure every screen has of them)
	local lift = string.match(key, "^Coach_(%w+)$")
	local stored = lift and ReplicatedStorage:FindFirstChild(CoachingConfig.FiguresFolder)
	if stored and (figure == nil or figure:FindFirstChild("Head") == nil or figure:FindFirstChild("Outfit") == nil) then
		figure = stored:FindFirstChild(lift :: string) or figure
	end
	local head = figure and figure:FindFirstChild("Head")
	-- (only once they are dressed)
	if figure == nil or head == nil or not head:IsA("BasePart") or figure:FindFirstChild("Outfit") == nil
		or figure:FindFirstChild("OutfitOld") then
		return nil
	end
	local view = PersonFace.still(figure)
	if view then
		faces[key] = view
	end
	return view
end

-- Stretched hair in a picture: its width and depth, and how high its top is over the head's middle (parts of the head's size).
local HAIR_ROOM = Vector3.new(1.24, 0.64, 1.26)

-- The same of anybody who stands here, not kept (the podium's lifters, MedalScene).
function PersonFace.still(figure: Instance): ViewportFrame?
	local head = figure:FindFirstChild("Head")
	if head == nil or not head:IsA("BasePart") then
		return nil
	end
	local view = Instance.new("ViewportFrame")
	view.Name = "Face"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.fromRGB(190, 190, 196)
	view.LightColor = Color3.fromRGB(255, 250, 240)
	view.LightDirection = Vector3.new(-0.4, -0.7, -0.6)
	local rest = standing(figure)
	local base = rest[head]
	if base == nil then
		view:Destroy()
		return nil
	end
	-- (dressed on the server, but still kept out of sight on this screen until the clothes have loaded: MuscleWearGate. A
	-- picture made now would be an empty one, and kept)
	for part in pairs(rest) do
		if part:GetAttribute(ClothesConfig.HiddenWasAttribute) ~= nil then
			view:Destroy()
			return nil
		end
	end
	for part, at in pairs(rest) do
		-- (what is near the head: hair, hat, glasses, the shoulders and the top)
		local near = base:PointToObjectSpace(at.Position)
		local half = part.Size / 2
		local reach = Vector3.new(math.max(0, math.abs(near.X) - half.X), math.max(0, math.abs(near.Y) - half.Y), math.max(0, math.abs(near.Z) - half.Z))
		if part.Transparency < 1 and part.Name ~= "HumanoidRootPart" and reach.Magnitude <= head.Size.Y * 1.2 then
			local archivable = part.Archivable -- (some pieces are kept out of copies)
			part.Archivable = true
			local copy = part:Clone()
			part.Archivable = archivable
			if copy then
				for _, inside in ipairs(copy:GetDescendants()) do
					if inside.Parent and not (inside:IsA("DataModelMesh") or inside:IsA("Decal") or inside:IsA("SurfaceAppearance")) then
						inside:Destroy()
					end
				end
				copy.Anchored = true
				copy.CFrame = base:ToObjectSpace(at)
				copy.Parent = view
				-- (hair that Roblox stretches over the head isn't stretched in a picture like this: small and down in the neck
				-- it left everybody bald. So it is made to fit round the head here, by eye. Studio 2026-12-29)
				if part ~= head and copy:IsA("MeshPart") and part:FindFirstChildWhichIsA("WrapLayer") and part.Parent
					and part.Parent:IsA("Accessory") and part:FindFirstChild("HairAttachment") then
					local wide, deep = head.Size.X * HAIR_ROOM.X / part.Size.X, head.Size.Z * HAIR_ROOM.Z / part.Size.Z
					local size = Vector3.new(part.Size.X * wide, part.Size.Y * (wide + deep) / 2, part.Size.Z * deep)
					copy.Size = size
					copy.CFrame = CFrame.new(0, head.Size.Y * HAIR_ROOM.Y - size.Y / 2, head.Size.Z * 0.04)
				end
				-- (a picture like this one draws a head's own face texture solid, white where the skin should show: the skin
				-- goes underneath and the face over it, a hair see-through, which makes it draw right. Studio 2026-12-29)
				if part == head and copy:IsA("MeshPart") and copy.TextureID ~= "" then
					local face = Instance.new("Part")
					face.Name = "HeadFace"
					face.Anchored = true
					face.Size = copy.Size
					face.CFrame = copy.CFrame
					face.Transparency = 0.01
					local mesh = Instance.new("SpecialMesh")
					mesh.MeshType = Enum.MeshType.FileMesh
					mesh.MeshId = copy.MeshId
					mesh.TextureId = copy.TextureID
					mesh.Scale = copy.Size / copy.MeshSize
					mesh.Parent = face
					face.Parent = view
					copy.TextureID = ""
					copy.Size *= 0.99
				end
			end
		end
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 24
	local far = head.Size.Y * 4.7
	camera.CFrame = CFrame.lookAt(Vector3.new(-far * 0.28, head.Size.Y * 0.12, -far), Vector3.new(0, head.Size.Y * 0.02, 0))
	camera.Parent = view
	view.CurrentCamera = camera
	return view
end

return PersonFace
