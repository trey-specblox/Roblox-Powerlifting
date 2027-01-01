--!strict
--[[
	MeshRead
	Client / World

	WHETHER THIS PLAYER'S GAME HAS A MESH THE SERVER MADE WHILE THE GAME RUNS (bodies, clothes, the light twins). The only way to
	tell is to read it back, and that has three answers:
	  true   it is here;
	  false  it is not here: still on its way, or lost ("Cannot convert non-forkable Runtime Content", Studio 2027-01-01);
	  nil    NOBODY CAN TELL: this device has used up the memory Roblox allows for reading meshes. Studio has no such limit.
	Until 2027-01-01 the third answer was taken for the second. On a friend's computer the game then believed again and again that
	a body standing there perfectly well was gone, and swapped it for its stand-ins ("I don't know why players bodies get switched
	out and look ugly"). Only a plain "not here" counts as lost now.

	A read copies the whole mesh, so only a few go on at once, and none for a while after the memory ran out.
	TESTS in Studio (attributes on Workspace): StudioNoMeshRoom = nobody can tell; StudioSlowPhone = nothing is here.
]]

local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MeshRead = {}

local AT_ONCE = 5 -- reads going on together at most
local REST = 4 -- seconds without reading after the memory ran out
local ARRIVES = 1.5 -- seconds a mesh is given to arrive where nobody can tell
local NOT_HERE = { "non-forkable", "Failed to load" } -- (what the error says when a mesh is not here)
local STUDIO = RunService:IsStudio()

local going = 0
local restTill = 0
local told = false
local had: { [MeshPart]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- (seen to be here once)
local since: { [MeshPart]: number } = setmetatable({}, { __mode = "k" }) :: any -- (first asked about)

local function cannotTell(why: string): boolean?
	restTill = os.clock() + REST
	if not told then
		told = true
		warn("[MeshRead] meshes cannot be read on this device now: " .. why)
	end
	return nil
end

-- The three answers. Yields.
function MeshRead.look(part: MeshPart): boolean?
	local content = part.MeshContent
	-- (an uploaded mesh has an address and is the engine's own loading)
	if content.SourceType == Enum.ContentSourceType.Uri then
		return true
	end
	if STUDIO and Workspace:GetAttribute("StudioSlowPhone") == true then
		return false
	elseif STUDIO and Workspace:GetAttribute("StudioNoMeshRoom") == true then
		return cannotTell("a Studio test")
	end
	while going >= AT_ONCE do
		task.wait()
	end
	if os.clock() < restTill then
		return nil
	end
	going += 1
	local ok, answer = pcall(function()
		return AssetService:CreateEditableMeshAsync(content) :: any
	end)
	going -= 1
	if ok and answer then
		answer:Destroy()
		had[part] = true
		return true
	elseif ok then
		return cannotTell("no memory left")
	end
	for _, words in ipairs(NOT_HERE) do
		if string.find(tostring(answer), words, 1, true) then
			return false
		end
	end
	return cannotTell(tostring(answer))
end

-- Whether it can be shown: where nobody can tell, yes if it was here before, or after the time a mesh takes to arrive. Yields.
function MeshRead.here(part: MeshPart): boolean
	since[part] = since[part] or os.clock()
	local answer = MeshRead.look(part)
	if answer == nil then
		return had[part] == true or os.clock() - since[part] > ARRIVES
	end
	return answer
end

return MeshRead
