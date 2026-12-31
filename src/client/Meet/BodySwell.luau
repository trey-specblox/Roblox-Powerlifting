--!strict
--[[
	BodySwell
	Client / Meet

	A LIFTER WHO BLOWS UP AND LETS THE AIR OUT AGAIN (user 2026-12-30: "For the Titan fuel show the character drinking it and then
	growing extremely buff adn big, then just deflate back to original size").

	It is a stand-in: the player's own body at the biggest class, fully trained, in the clothes they wear (`big`: made by the server,
	Economy/TitanBody). It is first squeezed to the size of the real body, so taking its place is hardly seen; then its arms, its trunk
	and its height swell up each on their own, thicker than the body really is. Without `big` a copy of the real body swells instead.

		local swell = BodySwell.new(figure, big, folder)    nil when a body can't be read
		swell.set({ right, left, trunk, grow }, size)       each 0 = as the real body, 1 = the giant (past 1: further still)
		swell.body                                          pose it (World/ActingBody); a new one after each `set`
		swell.stand(floor)                                  its soles on `floor`
		swell.show(on)                                      in place of the real body, or out of sight
		swell.ready()                                       whether all of its clothes can be drawn

	Clothes are worn by the trunk and the legs together, so those always share one thickness: a leg may be thinner than that, never
	thicker, or it would come through the cloth. Sleeves go with their own arm.
	The real character is never touched, only kept out of sight on this screen while the stand-in is on.
	PERFORMANCE: about 45 parts are given a size while it changes, nothing while it holds still.
]]

local CollectionService = game:GetService("CollectionService")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local ActingBody = require(WorldFolder:WaitForChild("ActingBody"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))

local BodySwell = {}

export type Shares = { right: number, left: number, trunk: number, grow: number }

local V = Vector3.new
local AWAY = V(0, 600, 0)
-- An arm that has blown up while the rest is still small: this much of the big body's arm.
local EARLY = 0.92
-- Without the big body their own has to do: so much thicker still, or a light lifter's arms would hardly change.
local OWN_ARM, OWN_TRUNK = 1.75, 1.3
local TRUNK_FAT = 1.14
-- What each part goes by, and how many times as thick as the big body's it is on the giant.
local PARTS: { [string]: { by: string, fat: number } } = {
	UpperTorso = { by = "trunk", fat = 1.14 }, LowerTorso = { by = "trunk", fat = 1.14 },
	RightUpperArm = { by = "right", fat = 1.42 }, RightLowerArm = { by = "right", fat = 1.34 }, RightHand = { by = "right", fat = 1.12 },
	LeftUpperArm = { by = "left", fat = 1.42 }, LeftLowerArm = { by = "left", fat = 1.34 }, LeftHand = { by = "left", fat = 1.12 },
	RightUpperLeg = { by = "trunk", fat = 1.12 }, RightLowerLeg = { by = "trunk", fat = 1.12 }, RightFoot = { by = "trunk", fat = 1.0 },
	LeftUpperLeg = { by = "trunk", fat = 1.12 }, LeftLowerLeg = { by = "trunk", fat = 1.12 }, LeftFoot = { by = "trunk", fat = 1.0 },
	Head = { by = "head", fat = 1 }, HumanoidRootPart = { by = "root", fat = 1 },
}

type Piece = { part: BasePart, size: Vector3, name: string, by: string, fat: number, own: Vector3, factor: Vector3, marks: { { mark: any, at: Vector3, helper: boolean } } }
type Worn = { part: BasePart, size: Vector3, to: Piece, welds: { { weld: any, c0: CFrame, c1: CFrame } }, even: boolean, mesh: SpecialMesh?, scale: Vector3 }

local function partOf(model: Instance, name: string): BasePart?
	local found = model:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function moved(at: CFrame, by: Vector3): CFrame
	return at.Rotation + at.Position * by
end

local function even(factor: Vector3): Vector3
	return Vector3.one * (factor.X + factor.Y + factor.Z) / 3
end

function BodySwell.new(figure: Model, big: Model?, folder: Instance): any?
	local made = SceneFigure.copy(big or figure, 1, folder)
	local model = made.model
	model.Name = "SwellBody"
	-- (its humanoid makes the trunk solid again, whatever it is told: it pushed the real body over and stood in the camera's way)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:Destroy()
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		end
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Beam") or d:IsA("Trail") then
			d:Destroy()
		elseif d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = 0
		end
	end
	for name in pairs(model:GetAttributes()) do
		if string.sub(name, 1, 5) == "Acted" or string.sub(name, 1, 4) == "Meet" or name == "ShowKind" then
			model:SetAttribute(name, nil)
		end
	end
	local realBody = ActingBody.new(figure)
	local firstBody = ActingBody.new(model)
	local ownTrunk, bigTrunk = partOf(figure, "UpperTorso"), partOf(model, "UpperTorso")
	if realBody == nil or firstBody == nil or ownTrunk == nil or bigTrunk == nil then
		model:Destroy()
		return nil
	end
	-- (what the big body is squeezed by to be as tall, and as thick, as the real one)
	local tall = realBody.shoulder / firstBody.shoulder
	local thickX, thickZ = ownTrunk.Size.X / bigTrunk.Size.X, ownTrunk.Size.Z / bigTrunk.Size.Z

	local pieces: { [BasePart]: Piece } = {}
	for name, spec in pairs(PARTS) do
		local part, mine = partOf(model, name), partOf(figure, name)
		if part == nil or mine == nil then
			model:Destroy()
			return nil
		end
		local ratio = V(mine.Size.X / part.Size.X, mine.Size.Y / part.Size.Y, mine.Size.Z / part.Size.Z)
		local own = V(ratio.X, tall, ratio.Z)
		if spec.by == "trunk" then
			own = V(math.min(ratio.X, thickX), tall, math.min(ratio.Z, thickZ))
		elseif spec.by == "head" then
			own = even(ratio)
		elseif spec.by == "root" then
			own = V(tall, tall, tall)
		elseif string.find(name, "Hand") then
			own = even(ratio)
		else
			own = V((ratio.X + ratio.Z) / 2, tall, (ratio.X + ratio.Z) / 2)
		end
		local piece: Piece = { part = part, size = part.Size, name = name, by = spec.by, fat = spec.fat, own = own, factor = Vector3.one, marks = {} }
		for _, d in ipairs(part:GetChildren()) do
			if d:IsA("Attachment") then -- (a Bone is one too)
				table.insert(piece.marks, { mark = d, at = d.Position, helper = CollectionService:HasTag(d, "MuscleGearHelper") })
			end
		end
		pieces[part] = piece
	end

	-- What is worn: each thing hangs on a body part, or on something that does.
	local hangs: { [BasePart]: { { weld: any, other: BasePart } } } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("WeldConstraint") and d.Part0 and d.Part1 then
			local weld = Instance.new("Weld")
			weld.Name, weld.Part0, weld.Part1 = d.Name, d.Part0, d.Part1
			weld.C0 = d.Part0.CFrame:ToObjectSpace(d.Part1.CFrame)
			weld.Parent = d.Parent
			d:Destroy()
			d = weld
		end
		if d:IsA("Weld") or d:IsA("Motor6D") then
			local a, b = d.Part0, d.Part1
			if a and b then
				for one, other in pairs({ [a] = b, [b] = a }) do
					if pieces[one] == nil then
						hangs[one] = hangs[one] or {}
						table.insert(hangs[one], { weld = d, other = other })
					end
				end
			end
		end
	end
	local function homeOf(part: BasePart, deep: number): Piece?
		if pieces[part] then
			return pieces[part]
		end
		for _, one in ipairs(if deep < 6 then hangs[part] or {} else {}) do
			local home = homeOf(one.other, deep + 1)
			if home then
				return home
			end
		end
		return nil
	end
	local worn: { Worn } = {}
	local known: { [Instance]: boolean } = {}
	for part, list in pairs(hangs) do
		local home = homeOf(part, 0)
		if home then
			local mesh = part:FindFirstChildOfClass("SpecialMesh")
			local item: Worn = { part = part, size = part.Size, to = home, welds = {}, even = home.by == "head", mesh = mesh, scale = if mesh then mesh.Scale else Vector3.one }
			for _, one in ipairs(list) do
				if not known[one.weld] then
					known[one.weld] = true
					table.insert(item.welds, { weld = one.weld, c0 = one.weld.C0, c1 = one.weld.C1 })
				end
				-- (turned against what it hangs on: only the same all round keeps its shape)
				local turn = one.weld.C0.Rotation * one.weld.C1.Rotation:Inverse()
				if math.abs(turn.RightVector.X) < 0.97 or math.abs(turn.UpVector.Y) < 0.97 then
					item.even = true
				end
			end
			table.insert(worn, item)
		end
	end

	local armMore, trunkMore = if big then 1 else OWN_ARM, if big then 1 else OWN_TRUNK
	local swell: any = { model = model, root = made.root, face = made, body = firstBody, on = false }
	local hands = { model = model, open = {} }
	local hider = ShadowKit.hider(figure)
	local floor = CFrame.new(figure:GetPivot().Position + AWAY)

	function swell.set(share: Shares, size: number)
		local now: { [string]: number } = share :: any
		local thick = V(thickX, tall, thickZ):Lerp(Vector3.one * TRUNK_FAT * trunkMore * size, share.trunk)
		for part, piece in pairs(pieces) do
			local high = tall + (size - tall) * share.grow
			local factor: Vector3
			if piece.by == "root" then
				factor = V(high, high, high)
			elseif piece.by == "head" then
				factor = piece.own:Lerp(Vector3.one * size * 0.96, share.grow)
			elseif piece.by == "trunk" then
				local goal = piece.own:Lerp(Vector3.one * piece.fat * trunkMore * size, share.trunk)
				factor = V(math.min(goal.X, thick.X), high, math.min(goal.Z, thick.Z))
			else
				local much = now[piece.by]
				local round = piece.fat * (if string.find(piece.name, "Hand") then 1 else armMore) * (EARLY + (size - EARLY) * share.grow)
				if string.find(piece.name, "Hand") then
					factor = piece.own:Lerp(Vector3.one * round, much)
				else
					local w = piece.own.X + (round - piece.own.X) * much
					factor = V(w, high, w)
				end
			end
			piece.factor = factor
			part.Size = piece.size * factor
			for _, one in ipairs(piece.marks) do
				one.mark.Position = one.at * factor
				if one.helper then
					one.mark:SetAttribute("MuscleGearAt", one.at * factor) -- (World/MuscleGearJoints writes its place anew every frame)
				end
			end
		end
		for _, item in ipairs(worn) do
			local home = item.to
			local factor = home.factor
			-- (cloth goes by the trunk's one thickness, whichever part it hangs on)
			if home.by == "trunk" and not string.find(home.name, "Foot") then
				factor = V(thick.X, factor.Y, thick.Z)
			end
			if item.even then
				factor = even(factor)
			end
			item.part.Size = item.size * factor
			if item.mesh then
				item.mesh.Scale = item.scale * factor
			end
			for _, one in ipairs(item.welds) do
				one.weld.C0, one.weld.C1 = moved(one.c0, factor), moved(one.c1, factor)
			end
		end
		swell.body = ActingBody.new(model) or swell.body
	end

	function swell.stand(at: CFrame)
		floor = at
		if swell.on then
			model:PivotTo(at * CFrame.new(0, swell.body.sole, 0) * made.root.CFrame:ToObjectSpace(model:GetPivot()))
		end
	end

	function swell.show(on: boolean)
		if on then
			hider.hide(false)
		else
			hider.unhide()
			model:PivotTo(CFrame.new(floor.Position + AWAY))
		end
		swell.on = on
	end

	-- Its hands: open, or shut to fists.
	function swell.fists(left: boolean, right: boolean)
		SenpuKit.hands(hands :: any, not left, not right)
	end

	function swell.ready(): boolean
		return SceneFigure.isDressed(model)
	end

	-- (how tall it stands with nothing blown up, to know what fits under a ceiling)
	swell.height = firstBody.shoulder + 1.6 * firstBody.tall
	model:PivotTo(floor)
	swell.fists(false, false)
	return swell
end

return BodySwell
