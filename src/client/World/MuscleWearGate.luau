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
	  * a piece whose mesh is lost on the way (rare; it then never comes, and a lifter stood with no singlet on, Studio
	    2026-12-25) is asked for again: the server makes it anew and puts the outfit on again.
	Nothing waits for ever: an outfit that still cannot be read after READY_MAX seconds is shown anyway, and a bare
	body after BARE_MAX.

	HOW IT TELLS: a piece can be drawn once its mesh can be read back here (AssetService:CreateEditableMeshAsync fails
	until then; measured in a Studio play test, 2026-12-22). Should that reading never work on some device, it gives up
	after a few outfits and waits a fixed FALLBACK_WAIT instead.

	"Out of sight" is the piece's own Transparency, changed only here on this screen (its real value kept on it in
	the WAS attribute, so a copy of the body made meanwhile, a mirror or a menu's preview, still knows it). Looks
	only: nothing is sent to the server.
]]

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))
local GearSkinConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GearSkinConfig"))
local ClothesRemotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Economy"):WaitForChild("ClothesRemotes"))

local SHOWN = "MuscleWearShown" -- (on an outfit this screen has shown: a copy of it is shown at once)
local WAS = ClothesConfig.HiddenWasAttribute -- (on a piece kept out of sight: its own Transparency)
-- Seconds an outfit is waited for before it is shown anyway: long while the old clothes are still on (the server leaves
-- them there 8 seconds, MuscleWear OLD_KEEP), shorter for a body kept out of sight meanwhile. It was 1.5 for both until
-- 2026-12-24: a long coat's cloth took longer in a busy moment, and a body stood there bare but for its props.
local READY_MAX_OVER_OLD = 7
local READY_MAX = 7 -- (3 until 2026-12-25: a piece asked for again needs the time; the body waits out of sight)
local ASK_AFTER = 2.5 -- seconds without a piece before it is asked for again...
local ASK_EVERY = 7 -- ...and again, at most ASK_MOST times for one outfit
local ASK_MOST = 3
local AHEAD_LOOK = 1.2 -- seconds clothes sent ahead get to arrive
local READY_MARGIN = 0.08 -- ...and this long after its last piece could be read
local FALLBACK_WAIT = 0.6 -- the fixed wait, where reading a mesh never works
-- A themed set's cloth is white until its pictures arrive (a coat stood white for 0.7 s, Studio 2026-12-24): an outfit
-- waits for them too, once each, and never longer than this.
local PICTURES_MAX = 12 -- (the old clothes stay on meanwhile: a slow first download is no reason to show white ones)
local PICTURES_MAX_BARE = 2.5 -- (nothing on yet: the body itself waits out of sight, so not for long; the pieces' plain colours show till then)
local WARM_SECONDS = 2.0
local BARE_MAX = 20 -- seconds a body with no clothes is kept out of sight at most

local MuscleWearGate = {}

type Outfit = { folder: Instance, figure: Instance?, shown: boolean, added: RBXScriptConnection? }
type Body = { since: number, added: RBXScriptConnection }
local outfits: { [Instance]: Outfit } = {}
local bodies: { [Instance]: Body } = {} -- the figures kept out of sight
local gaveUp: { [Instance]: boolean } = {} -- (a bare body shown after BARE_MAX: not hidden again until it is dressed)
local watched: { [Instance]: RBXScriptConnection } = {}
local started = false
local everRead, neverRead = false, 0

local function hide(d: Instance)
	-- (again when the server wrote its Transparency meanwhile: that write brought it back on this screen)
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

local function showBody(figure: Instance)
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
	bodies[figure] = { since = os.clock(), added = figure.DescendantAdded:Connect(one) }
	for _, d in ipairs(figure:GetDescendants()) do
		one(d)
	end
end

-- The body shows whenever an outfit is on show, or none is being made for it.
local function refresh(figure: Instance)
	local shown, coming = wearing(figure)
	if shown then
		gaveUp[figure] = nil
	end
	if not shown and not gaveUp[figure] and (coming or figure:GetAttribute(ClothesConfig.BareAttribute) == true) then
		hideBody(figure)
	else
		showBody(figure)
	end
end

local function readable(part: MeshPart): boolean
	local content = part.MeshContent
	-- (a mesh made by the server while the game runs reads as "Opaque" here, Studio 2026-12-22; an uploaded mesh has
	--  an address and is the engine's own loading, not this gate's business)
	if content.SourceType == Enum.ContentSourceType.Uri then
		return true
	end
	local ok, mesh = pcall(function()
		return AssetService:CreateEditableMeshAsync(content)
	end)
	if ok and mesh then
		mesh:Destroy()
		return true
	end
	return false
end

-- One try at every piece, all at once: whether they can all be drawn, and whether any could be read.
local function allReadable(folder: Instance): (boolean, boolean, { string })
	local left, good, some = 0, true, false
	local missing: { string } = {}
	for _, p in ipairs(folder:GetChildren()) do
		-- (a mask or an oar is an uploaded model, never readable here and never cloth: it is not waited for)
		if p:IsA("MeshPart") and p:GetAttribute("Solid") ~= true then
			left += 1
			task.spawn(function()
				if readable(p) then
					some = true
				else
					good = false
					table.insert(missing, p.Name)
				end
				left -= 1
			end)
		end
	end
	if left == 0 and good and not some then
		return false, false, missing -- (its pieces have not come yet)
	end
	while left > 0 do
		task.wait()
	end
	return good, some, missing
end

local missingRemote: RemoteEvent? = nil
-- (only when other pieces of the outfit could be read: where none can, it is this device and not the sending)
local function askAgain(folder: Instance, names: { string })
	local figure = folder.Parent
	if missingRemote and figure and #names > 0 and folder.Name == ClothesConfig.FolderName then
		missingRemote:FireServer(figure, names)
	end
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
	local o: Outfit = { folder = folder, figure = folder.Parent, shown = false }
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
			reveal(o)
			return
		end
		-- (out of sight from the start, so its pieces do not turn up one by one over the clothes still on; also while they
		--  are looked at the first time: that takes a frame, and a respawned lifter's clothes stood there with nobody in
		--  them, the body itself being kept out of sight until its clothes are ready. 2026-12-23)
		keepOut()
		local from = os.clock()
		local asked = 0
		local good, some = allReadable(folder)
		if not good then
			local over = false
			for other, was in pairs(outfits) do
				if was ~= o and was.shown and other.Parent == folder.Parent then
					over = true
				end
			end
			local most = if over then READY_MAX_OVER_OLD else READY_MAX
			while not good and folder.Parent ~= nil and os.clock() - from < most do
				task.wait()
				local now, any, missing = allReadable(folder)
				good, some = now, some or any
				if not good and some and os.clock() - from > ASK_AFTER + asked * ASK_EVERY and asked < ASK_MOST then
					asked += 1
					askAgain(folder, missing)
				end
			end
			if some then
				everRead = true
				task.wait(READY_MARGIN)
			else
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
		-- (a scene that changes the clothes at a moment of its own: server GearModes; the old ones stay on till then)
		while dressed and folder.Parent do
			local notBefore = folder.Parent:GetAttribute(GearSkinConfig.NotBeforeAttribute)
			local left = if typeof(notBefore) == "number" then notBefore - Workspace:GetServerTimeNow() else 0
			if left <= 0 or left > 6 then
				break
			end
			task.wait()
		end
		reveal(o)
		-- (shown without a piece all the same: it is still asked for)
		while not good and some and asked < ASK_MOST and outfits[folder] == o do
			task.wait(ASK_EVERY)
			local now, _, missing = allReadable(folder)
			good = now
			if not good then
				asked += 1
				askAgain(folder, missing)
			end
		end
	end)
end

local function onOutfitGone(folder: Instance)
	local o = outfits[folder]
	if o == nil then
		return
	end
	outfits[folder] = nil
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
	local body = bodies[figure]
	if body then
		body.added:Disconnect()
		bodies[figure] = nil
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
		for figure in pairs(watched) do
			if figure:GetAttribute(ClothesConfig.BareAttribute) == true then
				if bodies[figure] == nil then
					refresh(figure)
				else
					for _, d in ipairs(figure:GetChildren()) do
						if d:IsA("BasePart") then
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
			elseif now - body.since > BARE_MAX then
				gaveUp[figure] = true
				showBody(figure)
			end
		end
	end)
end

return MuscleWearGate
