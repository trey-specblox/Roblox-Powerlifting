--!strict
--[[
	MuscleWearGate: a muscle body is never seen half dressed (user 2026-12-22, on a test picture of a bare body with red
	scraps at the hips: "make sure that does NOT ever happen").

	WHY: the server swaps a whole outfit in one step (MuscleWear), but its pieces are meshes made while the game runs,
	and a player's game can only draw one a moment after it arrives: 0.1 to 0.55 s in Studio the first time a garment
	is made, longer on a slow connection. In that moment the old clothes were already gone: a bare body, its hips in
	the cloth's colour, a sleeve or a shoe drawn here and there.

	WHAT IT DOES, on this player's screen only, for every body it can see:
	  * a new outfit (a folder with ClothesConfig.OutfitTag) is kept out of sight until every piece of it can be drawn,
	    then shown in one frame, and the outfit it replaces (kept on the body by the server for a few seconds, under
	    ClothesConfig.OldFolderName) is taken out of sight in that same frame;
	  * a body with no outfit on show (ClothesConfig.BareAttribute = true while its first clothes are being made, or
	    its clothes have arrived but cannot be drawn yet) is kept out of sight until they are.
	  * a lifter who was dressed and gets a new body in place (it grew, LifterBodyService.regrow) is not out of sight
	    meanwhile: a stand-in in the old body and clothes moves exactly as they do until the new ones can be drawn (2026-12-28:
	    "he was invisible for a second").
	  * a piece whose mesh is lost on the way (rare; it then never comes, and a lifter stood with no singlet on, Studio
	    2026-12-25) is asked for again: the server makes it anew and puts the outfit on again.
	Nothing waits for ever: an outfit that still cannot be read after READY_MAX seconds is shown anyway, and a bare
	body after BARE_MAX.

	HOW IT TELLS: a piece can be drawn once its mesh can be read back here (AssetService:CreateEditableMeshAsync fails
	until then; measured in a Studio play test, 2026-12-22). Should that reading never work on some device, it gives up
	after a few outfits and waits a fixed FALLBACK_WAIT instead. A device that has run out of memory for reading meshes cannot tell
	at all (World/MeshRead): then everything counts as being here.

	THE REAL BODY IS NEVER TAKEN AWAY ON A GUESS (user 2027-01-01: "I don't know why players bodies get switched out and look
	ugly"). One that seems lost stays where it is, with a simple figure INSIDE it (World/UnderBody), seen only if the body is really
	missing, while the server makes it anew. The light twin for far away never stands in for anybody near.

	"Out of sight" is the piece's own Transparency, changed only here on this screen (its real value kept on it in
	the WAS attribute, so a copy of the body made meanwhile, a mirror or a menu's preview, still knows it). Looks
	only: nothing is sent to the server.
]]

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FarBodies = require(script.Parent:WaitForChild("FarBodies"))
local FarLettering = require(script.Parent:WaitForChild("FarLettering"))
local MeshRead = require(script.Parent:WaitForChild("MeshRead"))
local FigureShadows = require(script.Parent:WaitForChild("FigureShadows"))
local SceneFigure = require(script.Parent:WaitForChild("SceneFigure"))
local UnderBody = require(script.Parent:WaitForChild("UnderBody"))
local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))
local CoachingConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CoachingConfig"))
local GearSkinConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GearSkinConfig"))
local ClothesRemotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Economy"):WaitForChild("ClothesRemotes"))

local SHOWN = "MuscleWearShown" -- (on an outfit this screen has shown: a copy of it is shown at once)
local WAS = ClothesConfig.HiddenWasAttribute -- (on a piece kept out of sight: its own Transparency)
-- Seconds an outfit is waited for before it is shown anyway: long while the old clothes are still on (the server leaves
-- them there 8 seconds, MuscleWear OLD_KEEP), shorter for a body kept out of sight meanwhile. It was 1.5 for both until
-- 2026-12-24: a long coat's cloth took longer in a busy moment, and a body stood there bare but for its props.
local READY_MAX_OVER_OLD = 32 -- (7 until 2026-12-28: "i just teleported and exited the kitchen now im naked"; as long as the old ones are there)
local READY_MAX_FIGURE = 25 -- (a coach or a gym member: better a moment away than standing there half dressed, user 2026-12-28)
local READY_MAX = 7 -- (3 until 2026-12-25: a piece asked for again needs the time; the body waits out of sight)
local ASK_AFTER = 2.5 -- seconds without a piece before it is asked for again...
local ASK_EVERY = 7 -- ...and again, at most ASK_MOST times for one outfit
local ASK_MOST = 3
local ASK_MOST_OWN = math.huge -- (this player's own clothes: until they are there, however long it takes)
local ASK_EVERY_MOST = 120 -- (each time takes longer, up to this: the answer is a whole new outfit, made by the server)
-- Clothes shown without a piece that covers the body: the body wears this colour there until the piece comes. Never bare.
local STAND_IN_CLOTH = Color3.fromRGB(26, 26, 30)
local STAND_IN_FOR: { [string]: { string } } = {
	MuscleSinglet = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg" },
	MuscleShorts = { "LowerTorso", "LeftUpperLeg", "RightUpperLeg" },
	MuscleJoggers = { "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" },
	MuscleTop = { "UpperTorso" },
	MuscleBenchShirt = { "UpperTorso" },
}
-- This player's own clothes are looked at again after a big jump across the map, this many seconds later each time.
local JUMP_STUDS = 400
local LOOKS_AFTER_JUMP = { 1.5, 5, 12 }
local AHEAD_LOOK = 1.2 -- seconds clothes sent ahead get to arrive
local READY_MARGIN = 0.08 -- ...and this long after its last piece could be read
local FALLBACK_WAIT = 1.5 -- the fixed wait, where reading a mesh never works
-- A themed set's cloth is white until its pictures arrive (a coat stood white for 0.7 s, Studio 2026-12-24): an outfit
-- waits for them too, once each, and never longer than this.
local PICTURES_MAX = 12 -- (the old clothes stay on meanwhile: a slow first download is no reason to show white ones)
local PICTURES_MAX_BARE = 2.5 -- (nothing on yet: the body itself waits out of sight, so not for long; the pieces' plain colours show till then)
local WARM_SECONDS = 2.0
local BARE_MAX = 20 -- seconds a player's body with no clothes is kept out of sight at most
local BARE_MAX_FIGURE = 150 -- ...and one of the game's own: on a fresh server their turn to be dressed can take a while

local WORLD_STUDS = 170 -- (as far as a new arrival sees anybody clearly)

local HAND_SHAPES = "HandShapes"

local MuscleWearGate = {}
-- (on an outfit that can be drawn, whether it is shown yet or waits for its moment)
MuscleWearGate.READY = "MuscleWearReady"

type Outfit = { folder: Instance, figure: Instance?, shown: boolean, added: RBXScriptConnection?, lost: { string }, watch: { RBXScriptConnection } }
type Body = { since: number, added: RBXScriptConnection }
local outfits: { [Instance]: Outfit } = {}
local bodies: { [Instance]: Body } = {} -- the figures kept out of sight
local gaveUp: { [Instance]: boolean } = {} -- (a bare body shown after BARE_MAX: not hidden again until it is dressed)
local watched: { [Instance]: RBXScriptConnection } = {}
local started = false
local everRead, neverRead = false, 0

local function hide(d: Instance)
	-- (again when the server wrote its Transparency meanwhile: that write brought it back on this screen)
	if d.Name == ClothesConfig.FarBodyName then
		return -- (the light twin: World/FarBodies)
	end
	if (d:IsA("BasePart") or d:IsA("Decal")) and (d:GetAttribute(WAS) == nil or (d :: any).Transparency < 1) then
		d:SetAttribute(WAS, (d :: any).Transparency)
		;(d :: any).Transparency = 1
	end
end

local function show(d: Instance)
	local was = d:GetAttribute(WAS)
	if typeof(was) == "number" then
		d:SetAttribute(WAS, nil)
		-- (written by the server since it was hidden here: that newer value stands)
		if (d :: any).Transparency >= 1 then
			(d :: any).Transparency = was
		end
	end
end

local function inOutfit(d: Instance, figure: Instance): boolean
	local p = d.Parent
	while p and p ~= figure do
		if outfits[p] then
			return true
		end
		p = p.Parent
	end
	return false
end

-- (whether `figure` has an outfit on show, and whether one is still on its way)
local function wearing(figure: Instance): (boolean, boolean)
	local shown, coming = false, false
	for folder, o in pairs(outfits) do
		if folder.Parent == figure then
			if o.shown then
				shown = true
			elseif folder.Name == ClothesConfig.FolderName then
				coming = true
			end
		end
	end
	return shown, coming
end

-- The stand-in for a lifter between two bodies.
type StandIn = { copy: SceneFigure.Figure, from: Model, hip: number, on: boolean }
local standIns: { [Instance]: StandIn } = {}

local function follow(one: StandIn)
	local root = one.from:FindFirstChild("HumanoidRootPart")
	local humanoid = one.from:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil then
		return
	end
	one.copy.root.CFrame = root.CFrame * CFrame.new(0, one.hip - humanoid.HipHeight, 0)
	for _, d in ipairs(one.from:GetDescendants()) do
		if d:IsA("AnimationConstraint") then
			local joint = one.copy.joints[d.Name]
			if joint then
				joint.Transform = d.Transform
			end
		end
	end
end

local function dropStandIn(figure: Instance)
	local one = standIns[figure]
	if one then
		standIns[figure] = nil
		one.copy.model:Destroy()
	end
end

-- Made while the old body is still whole; only seen from the moment that goes.
local function makeStandIn(figure: Instance)
	local humanoid = figure:FindFirstChildOfClass("Humanoid")
	if standIns[figure] or not figure:IsA("Model") or not figure:IsDescendantOf(workspace) or humanoid == nil or humanoid.Health <= 0
		or Players:GetPlayerFromCharacter(figure) == nil then
		return
	end
	local ok, copy = pcall(SceneFigure.copy, figure, 1, workspace)
	if ok then
		local made = copy :: SceneFigure.Figure
		made.model.Name = "BetweenBodies"
		made.model:SetAttribute(ClothesConfig.BareAttribute, nil)
		local one: StandIn = { copy = made, from = figure, hip = humanoid.HipHeight, on = false }
		standIns[figure] = one
		follow(one)
		for _, d in ipairs(made.model:GetDescendants()) do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = 0.985 -- (not drawn at all, it would not be ready when it is needed)
			end
		end
	end
end

-- `keep`: the stand-in stays ready (the old clothes are still on, but about to go).
local function showBody(figure: Instance, keep: boolean?)
	if not keep then
		dropStandIn(figure)
	end
	local body = bodies[figure]
	if body == nil then
		return
	end
	bodies[figure] = nil
	body.added:Disconnect()
	for _, d in ipairs(figure:GetDescendants()) do
		if not inOutfit(d, figure) then
			show(d)
		end
	end
end

local function hideBody(figure: Instance)
	if bodies[figure] then
		return
	end
	local function one(d: Instance)
		if not inOutfit(d, figure) then
			hide(d)
		end
	end
	local standIn = standIns[figure]
	if standIn then
		standIn.on = true
		SceneFigure.show(standIn.copy.model)
	end
	bodies[figure] = { since = os.clock(), added = figure.DescendantAdded:Connect(one) }
	for _, d in ipairs(figure:GetDescendants()) do
		one(d)
	end
end

-- The body shows whenever an outfit is on show, or none is being made for it.
local function refresh(figure: Instance)
	local shown, coming = wearing(figure)
	local bare = figure:GetAttribute(ClothesConfig.BareAttribute) == true
	if shown then
		gaveUp[figure] = nil
	end
	-- (THE STAND-IN STAYS UNTIL NEW CLOTHES ARE ON SHOW. Until 2027-01-01 it was thrown away as soon as it was made, the old clothes
	--  still being on at that moment, and everybody whose body grew stood there as a plain figure for a second or two)
	if not shown and not gaveUp[figure] and (coming or bare or standIns[figure] ~= nil) then
		hideBody(figure)
	else
		showBody(figure, shown and bare)
	end
end

local readable = MeshRead.here
-- Whether a piece that was here is really gone: several looks, seconds apart, and every one a plain "not here".
local GONE_LOOKS = { 0.2, 0.5, 1 }
local function isGone(part: MeshPart): boolean
	if MeshRead.look(part) ~= false then
		return false
	end
	for _, seconds in ipairs(GONE_LOOKS) do
		task.wait(seconds)
		if part.Parent == nil or not part:IsDescendantOf(Workspace) or MeshRead.look(part) ~= false then
			return false
		end
	end
	return true
end

-- READING A MESH COPIES IT, so it costs. With 40 lifters arriving at once every piece of every one was read again each frame, most of
-- the long stops of 2026-12-30: now a piece is read once it can be and never again while its outfit waits (`known`), and only a few
-- are read each frame by everybody together; this player's own clothes never wait for their turn.
local READS_A_FRAME = 6
local readsLeft = READS_A_FRAME
RunService.Heartbeat:Connect(function()
	readsLeft = READS_A_FRAME
end)

-- The garments of an outfit that are not here (yet): they come one by one, and go when the figure is far away.
local function absent(folder: Instance): { string }
	local list = folder:GetAttribute(ClothesConfig.PiecesAttribute)
	if typeof(list) ~= "string" or list == "" then
		return {}
	end
	local here: { [string]: number } = {}
	for _, p in ipairs(folder:GetChildren()) do
		here[p.Name] = (here[p.Name] or 0) + 1
	end
	local out: { string } = {}
	for name in string.gmatch(list, "[^,]+") do
		local n = here[name] or 0
		if n > 0 then
			here[name] = n - 1
		else
			table.insert(out, name)
		end
	end
	return out
end

-- One try at every piece, all at once: whether they can all be drawn, and whether any could be read.
local function allReadable(folder: Instance, known: { [Instance]: boolean }?): (boolean, boolean, { string })
	local own = folder.Parent == Players.LocalPlayer.Character
	local left, good, some = 0, true, false
	local missing: { string } = {}
	for _, p in ipairs(folder:GetChildren()) do
		-- (a mask or an oar is an uploaded model, never readable here and never cloth: it is not waited for)
		if p:IsA("MeshPart") and p:GetAttribute("Solid") ~= true then
			if known and known[p] then
				some = true
				continue
			end
			left += 1
			task.spawn(function()
				while not own and readsLeft <= 0 do
					task.wait()
				end
				readsLeft -= 1
				if readable(p) then
					some = true
					if known then
						known[p] = true
					end
				else
					good = false
					table.insert(missing, p.Name)
				end
				left -= 1
			end)
		end
	end
	if left == 0 and good and not some then
		return false, false, absent(folder) -- (its pieces have not come yet)
	end
	while left > 0 do
		task.wait()
	end
	-- (the ones that have not come at all: waited for like the rest, never asked for again: they are on their way)
	for _, name in ipairs(absent(folder)) do
		good = false
		table.insert(missing, name)
	end
	return good, some, missing
end

-- How often each figure's clothes were asked for since they last came whole. (Counted on the figure and not on the outfit: every
-- answer is a new outfit, and the count began again with it, Studio 2026-12-28: the same six made anew every 6 seconds for good.)
local askedFor: { [Instance]: number } = {}
local function askGap(figure: Instance?): number
	return math.min(ASK_EVERY * 1.6 ^ (if figure then askedFor[figure] or 0 else 0), ASK_EVERY_MOST)
end
local missingRemote: RemoteEvent? = nil
-- (only when other pieces of the outfit could be read: where none can, it is this device and not the sending)
local function askAgain(folder: Instance, all: { string })
	local figure = folder.Parent
	local names: { string } = {}
	for _, name in ipairs(all) do
		if folder:FindFirstChild(name) then
			table.insert(names, name)
		end
	end
	if missingRemote and figure and #names > 0 and folder.Name == ClothesConfig.FolderName then
		askedFor[figure] = (askedFor[figure] or 0) + 1
		missingRemote:FireServer(figure, names)
	end
end

local PAINTED = "MuscleWearPainted" -- (on a body piece painted here: its own colour)
local function unpaint(figure: Instance)
	for _, d in ipairs(figure:GetChildren()) do
		local was = d:GetAttribute(PAINTED)
		if typeof(was) == "Color3" and d:IsA("BasePart") then
			d:SetAttribute(PAINTED, nil)
			-- (given another colour by the server meanwhile: that one stands)
			if d.Color == STAND_IN_CLOTH then
				d.Color = was
			end
		end
	end
end
-- The body wears the stand-in colour where one of the pieces `missing` should cover it (none missing: its own colours again).
local function paint(figure: Instance?, missing: { string })
	if figure == nil then
		return
	end
	unpaint(figure)
	for _, name in ipairs(missing) do
		for _, partName in ipairs(STAND_IN_FOR[name] or {}) do
			local part = figure:FindFirstChild(partName)
			if part and part:IsA("BasePart") and part:GetAttribute(PAINTED) == nil then
				part:SetAttribute(PAINTED, part.Color)
				part.Color = STAND_IN_CLOTH
			end
		end
	end
end

-- The stand-in colour where a garment of the outfit on show is lost or not here: looked at whenever one comes or goes, and when
-- a limb comes back.
local function repaint(o: Outfit)
	local figure = o.folder.Parent
	if outfits[o.folder] ~= o or not o.shown or figure == nil or o.folder.Name ~= ClothesConfig.FolderName then
		return
	end
	local names = absent(o.folder)
	for _, name in ipairs(o.lost) do
		table.insert(names, name)
	end
	paint(figure, names)
end
local function keepPainted(o: Outfit, missing: { string })
	o.lost = {}
	for _, name in ipairs(missing) do
		if o.folder:FindFirstChild(name) then
			table.insert(o.lost, name)
		end
	end
	repaint(o)
	local figure = o.folder.Parent
	if #o.watch > 0 or figure == nil then
		return
	end
	local function look()
		repaint(o)
	end
	o.watch = { o.folder.ChildAdded:Connect(look), o.folder.ChildRemoved:Connect(look), figure.ChildAdded:Connect(look),
		o.folder:GetAttributeChangedSignal(ClothesConfig.PiecesAttribute):Connect(look) }
end

local pictures: { [string]: boolean } = {} -- (each set's look seen so far: whether it can be drawn)
--[[
	Loading a picture is not enough: it is only made ready for drawing once something wearing it is in view, and clothes kept
	out of sight are not. So a speck of 0.006 studs wears the set's look in a corner of the view for a moment first.
]]
local function warm(look: SurfaceAppearance, id: string)
	pictures[id] = false
	task.spawn(function()
		local loaded = look:Clone()
		pcall(function()
			ContentProvider:PreloadAsync({ loaded })
		end)
		local props = ReplicatedStorage:FindFirstChild("SetSceneProps")
		local from = props and props:FindFirstChildWhichIsA("MeshPart", true)
		if from and from:IsA("MeshPart") then
			local speck = from:Clone()
			speck:ClearAllChildren()
			loaded.Parent = speck
			speck.Size = Vector3.one * 0.006
			speck.Anchored, speck.CanCollide, speck.CanQuery, speck.CanTouch, speck.CastShadow = true, false, false, false, false
			speck.Transparency, speck.LocalTransparencyModifier = 0, 0
			speck.Parent = workspace
			local step = RunService.PreRender:Connect(function()
				local camera = workspace.CurrentCamera
				if camera then
					local high = math.tan(math.rad(camera.FieldOfView / 2)) * 1.5
					speck.CFrame = camera.CFrame * CFrame.new(high * 0.9, -high * 0.93, -1.5)
				end
			end)
			task.wait(WARM_SECONDS)
			pictures[id] = true
			task.wait(1)
			step:Disconnect()
			speck:Destroy()
		else
			loaded:Destroy()
		end
		pictures[id] = true
	end)
end
-- Makes a look's pictures ready before anything wears it (GearModeFx: gear with modes was plain white in the first moment of
-- its first change, Studio 2026-12-25).
function MuscleWearGate.warmLook(look: SurfaceAppearance)
	local id = look:GetAttribute("Look")
	if typeof(id) == "string" and id ~= "" and pictures[id] == nil then
		warm(look, id)
	end
end
local function waitForPictures(folder: Instance, most: number)
	local mine: { string } = {}
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("SurfaceAppearance") then
			local id = d:GetAttribute("Look")
			if typeof(id) == "string" and id ~= "" and pictures[id] ~= true and not table.find(mine, id) then
				table.insert(mine, id)
				if pictures[id] == nil then
					warm(d, id)
				end
			end
		end
	end
	local from = os.clock()
	while #mine > 0 and os.clock() - from < most do
		local all = true
		for _, id in ipairs(mine) do
			all = all and pictures[id]
		end
		if all or folder.Parent == nil then
			return
		end
		task.wait()
	end
end

local sweepSoon: ((figure: Instance) -> ())? = nil -- (the body under the clothes: further down)
local function reveal(o: Outfit)
	local folder = o.folder
	if outfits[folder] ~= o or folder.Parent == nil then
		return
	end
	local figure = folder.Parent :: Instance
	if folder.Name ~= ClothesConfig.FolderName then
		-- (overtaken by a newer outfit before it was ever shown: it stays out of sight until the server removes it)
		for _, d in ipairs(folder:GetDescendants()) do
			hide(d)
		end
		return
	end
	if o.added then
		o.added:Disconnect()
		o.added = nil
	end
	for _, d in ipairs(folder:GetDescendants()) do
		show(d)
	end
	o.shown = true
	folder:SetAttribute(SHOWN, true)
	if sweepSoon then
		sweepSoon(figure)
	end
	for other, was in pairs(outfits) do
		if was ~= o and other.Parent == figure then
			was.shown = false
			other:SetAttribute(SHOWN, nil)
			other.Archivable = false -- (never copied into a mirror or a menu's preview)
			for _, d in ipairs(other:GetDescendants()) do
				hide(d)
			end
		end
	end
	refresh(figure)
end

local function onOutfit(folder: Instance)
	if outfits[folder] then
		return
	end
	local o: Outfit = { folder = folder, figure = folder.Parent, shown = false, lost = {}, watch = {} }
	outfits[folder] = o
	local figure = folder.Parent
	if folder:GetAttribute(SHOWN) == true then
		-- (a copy of clothes already on show here: a mirror, a menu's preview, a cutscene's stand-in)
		o.shown = true
		for _, d in ipairs(folder:GetDescendants()) do
			show(d)
		end
		if figure then
			refresh(figure)
		end
		return
	end
	if figure then
		refresh(figure)
	end
	task.spawn(function()
		local hidden = false
		local function keepOut()
			if not hidden then
				hidden = true
				for _, d in ipairs(folder:GetDescendants()) do
					hide(d)
				end
				o.added = folder.DescendantAdded:Connect(hide)
			end
		end
		if everRead == false and neverRead >= 3 then
			keepOut()
			task.wait(FALLBACK_WAIT)
			local waited = os.clock()
			while #absent(folder) > 0 and folder.Parent ~= nil and os.clock() - waited < READY_MAX_FIGURE do
				task.wait(0.2)
			end
			reveal(o)
			keepPainted(o, {})
			return
		end
		-- (out of sight from the start, so its pieces do not turn up one by one over the clothes still on; also while they
		--  are looked at the first time: that takes a frame, and a respawned lifter's clothes stood there with nobody in
		--  them, the body itself being kept out of sight until its clothes are ready. 2026-12-23)
		keepOut()
		local from = os.clock()
		local askMost = if figure ~= nil and figure == Players.LocalPlayer.Character then ASK_MOST_OWN else ASK_MOST
		local askAt = from + (if figure and askedFor[figure] then askGap(figure) else ASK_AFTER)
		local function mayAsk(): boolean
			return os.clock() > askAt and (if figure then askedFor[figure] or 0 else 0) < askMost
		end
		-- (a figure that waits outside the world, a scene's giant or a coach's original, is never drawn, so its meshes are not
		--  sent yet and none of them can be read: they are not lost)
		local inWorld = figure ~= nil and figure:IsDescendantOf(Workspace)
		local known: { [Instance]: boolean } = {}
		local good, some, missing = allReadable(folder, known)
		if not good then
			local over = false
			for other, was in pairs(outfits) do
				if was ~= o and was.shown and other.Parent == folder.Parent then
					over = true
				end
			end
			local most = if over then READY_MAX_OVER_OLD
				elseif figure and inWorld and figure:IsA("Model") and Players:GetPlayerFromCharacter(figure) == nil and (everRead or neverRead == 0) then READY_MAX_FIGURE
				else READY_MAX
			local gap = 0
			while not good and folder.Parent ~= nil and os.clock() - from < most do
				task.wait(gap)
				if figure ~= Players.LocalPlayer.Character then
					gap = math.min(gap + 0.03, 0.3)
				end
				local now, any
				now, any, missing = allReadable(folder, known)
				good, some = now, some or any
				-- (none of them readable here, on a device that has read others: all of them were lost)
				if not good and (some or (everRead and inWorld)) and mayAsk() then
					askAgain(folder, missing)
					askAt = os.clock() + askGap(figure)
				end
			end
			if some then
				everRead = true
				task.wait(READY_MARGIN)
			elseif inWorld then
				neverRead += 1
			end
		elseif some then
			everRead = true
		end
		local dressed = false
		for other, was in pairs(outfits) do
			dressed = dressed or (was ~= o and was.shown and other.Parent == folder.Parent)
		end
		waitForPictures(folder, if dressed then PICTURES_MAX else PICTURES_MAX_BARE)
		folder:SetAttribute(MuscleWearGate.READY, true)
		-- (a scene that changes the clothes at a moment of its own: server GearModes; the old ones stay on till then)
		while dressed and folder.Parent do
			local notBefore = folder.Parent:GetAttribute(GearSkinConfig.NotBeforeAttribute)
			local left = if typeof(notBefore) == "number" then notBefore - Workspace:GetServerTimeNow() else 0
			if left <= 0 or left > 6 then
				break
			end
			task.wait()
		end
		local canRead = some or (everRead and inWorld)
		if good and figure then
			askedFor[figure] = nil
		end
		if figure and o.figure and folder.Name == ClothesConfig.FolderName and folder.Parent == figure then
			-- (also where nothing can be read here, a phone out of room for one: the dark cloth lies under the clothes and is seen
			--  only if they never come. It was left bare then, user 2026-12-30: "some npcs spawned with no cloths")
			paint(figure, if good then {} else missing)
		end
		reveal(o)
		keepPainted(o, if good then {} else missing)
		-- (shown without a piece all the same: it is still asked for)
		while not good and canRead and (if figure then askedFor[figure] or 0 else 0) < askMost and outfits[folder] == o do
			askAt = os.clock() + askGap(figure)
			while os.clock() < askAt and outfits[folder] == o do
				task.wait(1)
				good, _, missing = allReadable(folder, known)
				if good then
					break
				end
			end
			if outfits[folder] == o and figure and folder.Name == ClothesConfig.FolderName then
				keepPainted(o, if good then {} else missing)
				if not good then
					askAgain(folder, missing)
				elseif figure then
					askedFor[figure] = nil
				end
			end
		end
	end)
end

local lateSince: { [Instance]: number } = {} -- (since when a garment has been on its way)
local function onOutfitGone(folder: Instance)
	local o = outfits[folder]
	if o == nil then
		return
	end
	outfits[folder] = nil
	lateSince[folder] = nil
	for _, connection in ipairs(o.watch) do
		connection:Disconnect()
	end
	if o.added then
		o.added:Disconnect()
	end
	local figure = o.figure
	if figure and figure.Parent ~= nil then
		refresh(figure)
	end
end

local function onFigure(figure: Instance)
	if watched[figure] == nil then
		watched[figure] = figure:GetAttributeChangedSignal(ClothesConfig.BareAttribute):Connect(function()
			if figure:GetAttribute(ClothesConfig.BareAttribute) == true and wearing(figure) then
				makeStandIn(figure)
			end
			refresh(figure)
		end)
	end
	refresh(figure)
end

local function onFigureGone(figure: Instance)
	local connection = watched[figure]
	if connection then
		connection:Disconnect()
		watched[figure] = nil
	end
	gaveUp[figure] = nil
	askedFor[figure] = nil
	dropStandIn(figure)
	UnderBody.set(figure, false)
	local body = bodies[figure]
	if body then
		body.added:Disconnect()
		bodies[figure] = nil
	end
end

--[[
	CLOTHES THAT ARE LOST WHILE THEY ARE WORN (user 2026-12-30, walking about in the live game: "i just randomly got naked"; the
	singlet, shirt, belt and shoes were still on, their flames burned, but the screen no longer had their shapes and drew nothing).
	Until then clothes were only looked at when they were put on and after a big jump. Now one garment is looked at every
	LOOK_EVERY seconds for as long as the game runs: this player's own cloth first, then the rest of what they wear, then the
	cloth of whoever is near. A lost one: the body wears dark cloth there at once, and the server makes the garment anew.
	PERFORMANCE: one mesh read every LOOK_EVERY seconds, however many people there are.
]]
local LOOK_EVERY = 0.5
local LOOK_NEAR = 70
local LATE = 5 -- seconds a garment may be on its way before it is asked for
local COVERS = { MuscleSinglet = true, MuscleShorts = true, MuscleJoggers = true, MuscleTop = true, MuscleBenchShirt = true }
--[[
	THE BODY ITSELF CAN BE LOST TOO (user 2026-12-30, in the live game: "this bug where u are just invisible"; the whole outfit stood
	there with a head and no body, arms, legs or hands in it). Everything but the head is a mesh made while the game runs, like the
	clothes, and only the clothes were watched. Now the body's pieces have their turn as well, and all of them are looked at a moment
	after somebody is dressed or as soon as anything of theirs is lost. A lost one: a simple figure stands inside the body (keepSeen;
	the light twin did until 2027-01-01, torn at the hips when seen near), and the server makes this player's own body anew
	(BodyRefreshService.again), each time after a longer wait. For anybody else the figure stays: their body is fine on their own screen.
]]
local BODY_LOOKS_AFTER = { 0.4, 2.5 } -- seconds after somebody is dressed
local ASK_BODY_EVERY = 10 -- (three times as long after each time)
local lostBody: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local sweeping: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local bodyAskAt, bodyAsks = 0, 0
local function bodyPieces(figure: Instance): { MeshPart }
	local list = {}
	local hands = figure:FindFirstChild(HAND_SHAPES)
	for _, from in ipairs({ figure, hands or figure }) do
		for _, p in ipairs(from:GetChildren()) do
			if p:IsA("MeshPart") and p.Name ~= ClothesConfig.FarBodyName and p.Name ~= "Head" and (from == hands or p.Transparency < 1)
				and p.MeshContent.SourceType ~= Enum.ContentSourceType.Uri and not table.find(list, p) then
				table.insert(list, p)
			end
		end
	end
	-- (a suit made in one piece is all there is of a judge but the head and the hands: server MuscleOutfit)
	local outfit = figure:FindFirstChild(ClothesConfig.FolderName)
	for _, p in ipairs(if outfit then outfit:GetChildren() else {}) do
		if p:IsA("MeshPart") and p:GetAttribute(ClothesConfig.WholeOutfitAttribute) == true then
			table.insert(list, p)
		end
	end
	return list
end
-- Whose whole body this screen has been seen to have (until it is lost, or they get another one).
local whole: { [Instance]: BasePart } = setmetatable({}, { __mode = "k" }) :: any
local looked: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any -- (since when it is looked for in vain)
local COMES_IN = 0.8 -- seconds a new body may take before the simple figure stands there
-- Looks at the whole body of `figure`, a piece a frame.
local function sweepBody(figure: Instance)
	if sweeping[figure] or figure:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true then
		return
	end
	sweeping[figure] = true
	local gone = false
	local list = bodyPieces(figure)
	for _, p in ipairs(list) do
		if p:IsDescendantOf(Workspace) and isGone(p) and p:IsDescendantOf(figure) then
			gone = true
			break
		end
	end
	sweeping[figure] = nil
	local chest = figure:FindFirstChild("UpperTorso")
	if gone or #list == 0 then
		looked[figure] = looked[figure] or (if whole[figure] then 0 else os.clock())
		whole[figure] = nil
	elseif chest and chest:IsA("BasePart") then
		whole[figure], looked[figure] = chest, nil
		everRead = true
	end
	if not everRead then
		return -- (nobody's body could be read on this device yet: it is on its way, not lost)
	end
	if gone and not lostBody[figure] then
		warn("[MuscleWearGate] body lost: " .. figure.Name)
	end
	lostBody[figure] = if gone then true else nil
	if gone and figure == Players.LocalPlayer.Character and missingRemote and os.clock() > bodyAskAt then
		bodyAskAt = os.clock() + ASK_BODY_EVERY * 3 ^ bodyAsks
		bodyAsks += 1
		missingRemote:FireServer(figure, { ClothesConfig.BodyLost })
	end
end
sweepSoon = function(figure: Instance)
	for _, seconds in ipairs(BODY_LOOKS_AFTER) do
		task.delay(seconds, sweepBody, figure)
	end
end

--[[
	WHO NEEDS THE SIMPLE FIGURE (World/UnderBody) NOW: whoever stands near the camera and is not known to be drawn. Until 2026-12-30
	a game that got nobody's body in its first seconds (a phone, in the tutorial's dream) stopped looking for good and showed
	everybody as if they were there: heads and hands over empty chairs.
]]
local UNDER_STUDS = 130
local HIDDEN_MOST = 0.4 -- seconds somebody whose body is here may be out of sight while they are dressed (one whose body is not: none at all)
local headShown: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function ofHead(d: Instance): boolean
	return d.Name == "Head" or d.Name == "HeadShape" or d:FindFirstAncestorOfClass("Accessory") ~= nil or (d.Parent ~= nil and d.Parent.Name == "Head")
end
local function isWhole(figure: Instance): boolean
	local chest = whole[figure]
	return chest ~= nil and chest.Parent == figure
end
local function keepSeen()
	local at = 0
	while true do
		task.wait(0.25)
		local camera = Workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local now = os.clock()
		local unsure: { { figure: Instance, away: number } } = {}
		for figure in pairs(watched) do
			local chest = figure:FindFirstChild("UpperTorso")
			local need, sure = false, false
			if figure:GetAttribute(ClothesConfig.MuscleBodyAttribute) == true and chest and chest:IsA("BasePart") and chest:IsDescendantOf(Workspace)
				and (chest.Position - eye).Magnitude < UNDER_STUDS then
				local out = bodies[figure]
				if not isWhole(figure) then
					table.insert(unsure, { figure = figure, away = (chest.Position - eye).Magnitude })
				end
				if out then
					need, sure = (now - out.since > HIDDEN_MOST or UnderBody.has(figure) or not isWhole(figure)) and standIns[figure] == nil, true
				elseif not isWhole(figure) and looked[figure] ~= nil and now - looked[figure] > COMES_IN and not FarBodies.isFar(figure) then
					need = true -- (the thin one, inside the body: nobody can be sure)
				end
				if out and need and not headShown[figure] then
					headShown[figure] = true
					for _, d in ipairs(figure:GetDescendants()) do
						if ofHead(d) then
							show(d)
						end
					end
				elseif not out then
					headShown[figure] = nil
				end
			end
			if need ~= UnderBody.has(figure) or need then
				UnderBody.set(figure, need, sure)
			end
		end
		-- (the nearest is looked at again first; in turn, so one that never comes does not keep the others waiting)
		if #unsure > 0 then
			table.sort(unsure, function(a, b)
				return a.away < b.away
			end)
			at = at % math.min(#unsure, 12) + 1
			task.spawn(sweepBody, unsure[at].figure)
		end
	end
end
-- Whether this screen has all of `figure`'s body and shows it dressed. `can`: whether it can tell at all yet.
function MuscleWearGate.isWhole(figure: Instance): (boolean, boolean)
	if figure:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true then
		return true, true -- (an ordinary body: nothing of it is made while the game runs)
	end
	return isWhole(figure) and bodies[figure] == nil, everRead
end

local function keepLooking()
	local turn, ownAt, coverAt, otherAt, bodyAt, otherBodyAt = 0, 0, 0, 0, 0, 0
	-- (one piece of a body; a lost one: the whole body is looked at)
	local function lookBody(figure: Instance, at: number)
		local list = bodyPieces(figure)
		local p = list[(at - 1) % math.max(#list, 1) + 1]
		if lostBody[figure] or (p and MeshRead.look(p) == false) then
			sweepBody(figure)
		end
	end
	local function garments(o: Outfit, coversOnly: boolean): { MeshPart }
		local list = {}
		for _, p in ipairs(o.folder:GetChildren()) do
			if p:IsA("MeshPart") and p:GetAttribute("Solid") ~= true and (not coversOnly or COVERS[p.Name]) then
				table.insert(list, p)
			end
		end
		return list
	end
	local function look(o: Outfit, p: MeshPart)
		if MeshRead.look(p) ~= false then
			local at = table.find(o.lost, p.Name)
			if at then
				table.remove(o.lost, at)
				repaint(o)
			end
			return
		end
		if not isGone(p) or p.Parent ~= o.folder or outfits[o.folder] ~= o then
			return
		end
		if not table.find(o.lost, p.Name) then
			table.insert(o.lost, p.Name)
			warn("[MuscleWearGate] lost while worn: " .. p.Name)
		end
		keepPainted(o, o.lost)
		askAgain(o.folder, { p.Name })
		if o.figure then
			task.spawn(sweepBody, o.figure)
		end
	end
	while true do
		task.wait(LOOK_EVERY)
		if not everRead then
			continue
		end
		local me = Players.LocalPlayer.Character
		local folder = me and me:FindFirstChild(ClothesConfig.FolderName)
		local mine = if folder then outfits[folder] else nil
		turn += 1
		if me and turn % 2 == 0 and me:GetAttribute(ClothesConfig.BareAttribute) ~= true then
			bodyAt += 1
			task.spawn(lookBody, me, bodyAt)
		end
		if mine and mine.shown and turn % 3 ~= 0 then
			local list = garments(mine, turn % 3 == 1)
			if turn % 3 == 1 then
				coverAt += 1
			else
				ownAt += 1
			end
			local p = list[((if turn % 3 == 1 then coverAt else ownAt) - 1) % math.max(#list, 1) + 1]
			if p then
				look(mine, p)
			end
			-- (one that never came at all)
			local gone = absent(mine.folder)
			if #gone == 0 then
				lateSince[mine.folder] = nil
			else
				local since = lateSince[mine.folder] or os.clock()
				lateSince[mine.folder] = since
				if os.clock() - since > LATE and missingRemote and me then
					lateSince[mine.folder] = os.clock()
					repaint(mine)
					missingRemote:FireServer(me, gone)
				end
			end
		else
			local root = me and me:FindFirstChild("HumanoidRootPart")
			local near: { { o: Outfit, p: MeshPart } } = {}
			if root and root:IsA("BasePart") then
				for other, o in pairs(outfits) do
					local figure = other.Parent
					local chest = figure and figure:FindFirstChild("UpperTorso")
					if o.shown and figure ~= me and other.Name == ClothesConfig.FolderName and chest and chest:IsA("BasePart") and chest:IsDescendantOf(Workspace)
						and (chest.Position - root.Position).Magnitude < LOOK_NEAR then
						for _, p in ipairs(garments(o, true)) do
							table.insert(near, { o = o, p = p })
						end
					end
				end
			end
			otherAt += 1
			local one = near[(otherAt - 1) % math.max(#near, 1) + 1]
			if one then
				look(one.o, one.p)
				if one.o.figure then
					otherBodyAt += 1
					lookBody(one.o.figure, otherBodyAt)
				end
			end
		end
	end
end

function MuscleWearGate.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		missingRemote = ClothesRemotes.waitForClient(ReplicatedStorage).missing
	end)
	task.spawn(FigureShadows.start)
	task.spawn(FarBodies.start)
	task.spawn(FarLettering.start)
	CollectionService:GetInstanceAddedSignal(ClothesConfig.OutfitTag):Connect(onOutfit)
	CollectionService:GetInstanceRemovedSignal(ClothesConfig.OutfitTag):Connect(onOutfitGone)
	CollectionService:GetInstanceAddedSignal(ClothesConfig.FigureTag):Connect(onFigure)
	CollectionService:GetInstanceRemovedSignal(ClothesConfig.FigureTag):Connect(onFigureGone)
	for _, figure in ipairs(CollectionService:GetTagged(ClothesConfig.FigureTag)) do
		onFigure(figure)
	end
	for _, folder in ipairs(CollectionService:GetTagged(ClothesConfig.OutfitTag)) do
		onOutfit(folder)
	end
	-- NOBODY SEES THE GAME BEFORE EVERYBODY IN IT IS DRESSED (user 2026-12-28: "make sure that the game waits until everything is
	-- loaded until someone can go in"): the loading screen (first/LoadingScreen) waits for this mark.
	task.spawn(function()
		local me = Players.LocalPlayer
		while me:GetAttribute("LoadingScreen") == true do
			local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
			local figures = ReplicatedStorage:FindFirstChild(CoachingConfig.FiguresFolder)
			local owner = figures and figures:FindFirstChild(CoachingConfig.OwnerId)
			me:SetAttribute("WorldDressed", owner ~= nil and owner:FindFirstChild(ClothesConfig.FolderName) ~= nil and SceneFigure.isDressed(owner :: Model)
				and root ~= nil and root:IsA("BasePart") and MuscleWearGate.allDressed(root.Position, WORLD_STUDS))
			task.wait(0.2)
		end
	end)
	-- CLOTHES SENT AHEAD (ClothesConfig.AheadFolderName) for this player's own lifter: looked at a moment after they came, and what
	-- was lost on the way is asked for again, long before it is needed.
	task.spawn(function()
		local all = ReplicatedStorage:WaitForChild(ClothesConfig.AheadFolderName, math.huge) :: Instance
		local mine = tostring(Players.LocalPlayer.UserId)
		local function look(folder: Instance)
			if folder.Name ~= mine then
				return
			end
			task.wait(AHEAD_LOOK)
			-- (their pictures too: the Golden King's gold was fetched only as he put it on, 2 seconds and more of white)
			for _, d in ipairs(folder:GetDescendants()) do
				if d:IsA("SurfaceAppearance") then
					MuscleWearGate.warmLook(d)
				end
			end
			while folder.Parent ~= nil do
				local good, some, missing = allReadable(folder)
				local figure = Players.LocalPlayer.Character
				if good or not some or missingRemote == nil or figure == nil then
					return
				end
				missingRemote:FireServer(figure, missing, true)
				task.wait(AHEAD_LOOK * 2)
			end
		end
		all.ChildAdded:Connect(look)
		for _, folder in ipairs(all:GetChildren()) do
			task.spawn(look, folder)
		end
	end)
	task.spawn(keepLooking)
	task.spawn(keepSeen)
	-- AFTER A BIG JUMP ACROSS THE MAP this player's own clothes are looked at again (user 2026-12-28, out of the Kitchen: "now im
	-- naked"): a piece this screen no longer has is made anew, and the body is dark there meanwhile, never bare.
	task.spawn(function()
		local lastAt: Vector3? = nil
		local turn = 0
		local me = Players.LocalPlayer
		while true do
			task.wait(0.5)
			local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
			local at = if root and root:IsA("BasePart") then root.Position else nil
			if at and lastAt and (at - lastAt).Magnitude > JUMP_STUDS then
				turn += 1
				local mine = turn
				task.spawn(function()
					for _, wait in ipairs(LOOKS_AFTER_JUMP) do
						task.wait(wait)
						local figure = me.Character
						local folder = figure and figure:FindFirstChild(ClothesConfig.FolderName)
						local o = if folder then outfits[folder] else nil
						if turn ~= mine or figure == nil or folder == nil then
							return
						end
						if o and o.shown and everRead then
							local good, _, missing = allReadable(folder)
							if outfits[folder] == o and folder.Name == ClothesConfig.FolderName then
								paint(figure, if good then {} else missing)
								if not good then
									warn("[MuscleWearGate] lost on the way: " .. table.concat(missing, ", "))
									askAgain(folder, missing)
								end
							end
						end
					end
				end)
			end
			lastAt = at or lastAt
		end
	end)
	-- THE LAST LOOK BEFORE EACH FRAME IS DRAWN: news from the server (clothes gone, a new body part) reaches the code above
	-- a moment after it is in the world, and a body growing in place stood bare for one frame in between (Studio
	-- 2026-12-23, 2 frames in 7 changes). Cheap: one attribute per body, and more only for a body between clothes.
	-- THIS PLAYER'S OWN NEW LIFTER too (2026-12-23), looked at before the signals above have told of it: a first body's
	-- head stood alone for a frame on joining.
	local localPlayer = Players.LocalPlayer
	local function ownLifter()
		local own = localPlayer.Character
		if own == nil then
			return
		end
		if watched[own] == nil and own:GetAttribute(ClothesConfig.BareAttribute) == true and own:HasTag(ClothesConfig.FigureTag) then
			onFigure(own)
		end
	end
	RunService:BindToRenderStep("MuscleWearGate", Enum.RenderPriority.Last.Value - 1, function()
		ownLifter()
		for _, one in pairs(standIns) do
			follow(one)
		end
		UnderBody.step()
		for figure in pairs(watched) do
			if figure:GetAttribute(ClothesConfig.BareAttribute) == true then
				if bodies[figure] == nil then
					refresh(figure)
				else
					for _, d in ipairs(figure:GetChildren()) do
						if d:IsA("BasePart") and not (headShown[figure] and ofHead(d)) then
							hide(d)
						end
					end
				end
			end
		end
	end)
	-- (nothing is kept out of sight for ever)
	local last = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - last < 0.5 then
			return
		end
		last = now
		for figure, body in pairs(bodies) do
			if figure.Parent == nil then
				body.added:Disconnect()
				bodies[figure] = nil
				dropStandIn(figure)
			elseif now - body.since > (if Players:GetPlayerFromCharacter(figure :: Model) then BARE_MAX else BARE_MAX_FIGURE) then
				gaveUp[figure] = true
				-- (no clothes came at all: dark cloth on the body, never bare skin)
				paint(figure, { "MuscleSinglet" })
				showBody(figure)
			end
		end
	end)
end

-- Whether everybody within `studs` of `at` is dressed and can be drawn (the loading screen waits for it), and how many are not.
function MuscleWearGate.allDressed(at: Vector3, studs: number): (boolean, number)
	local waiting = 0
	for figure in pairs(watched) do
		if figure:IsA("Model") and figure:IsDescendantOf(workspace) and (figure:GetPivot().Position - at).Magnitude < studs then
			local _, coming = wearing(figure)
			if coming or bodies[figure] or figure:GetAttribute(ClothesConfig.BareAttribute) == true then
				waiting += 1
			end
		end
	end
	return waiting == 0, waiting
end

return MuscleWearGate
