--!strict
--[[
	SpawnHide
	Server / Economy

	SPAWN WITHOUT THE WRONG BODY (2026-12-17, overnight work the user started): a new character is hidden from its very
	first moment until its lifter body and clothes are on. The muscle body takes 2-8 s to build the first time, and the
	server reaches GearService (which builds and dresses it) only after starting many other systems; until now the
	player's own Roblox avatar showed in the meantime.

	Started first thing in the server's start-up (init.server.luau), so even the first character of the first player is
	caught. Every piece and decal is made see-through and remembered, pieces added meanwhile too (the new body, the
	clothes). GearService calls SpawnHide.show(character) when it has finished; showing puts back what each one had,
	unless something else has changed it since. Never longer than LIMIT seconds, whatever happens. (LIMIT was 25 s until
	2026-12-23: on a slow new server it ran out before the body was ready, and the plain avatar showed for 2 s.
	GearService always calls show() itself, at the latest after its own 60 s wait for the save; LIMIT is only for a
	server whose GearService never started.)

	SHOWN ONCE, NEVER HIDDEN AGAIN (2026-12-23): on a respawn the body and clothes are already made, so GearService can
	dress and show the character before this file's own CharacterAdded handler has even run; that handler then hid the
	finished lifter until LIMIT ran out. A character show() was called for is left alone from then on.

	PERFORMANCE: one connection per character while it is hidden; nothing after.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local SpawnHide = {}

local LIMIT = 90

type Hidden = { saved: { [Instance]: number }, connection: RBXScriptConnection }
local hidden: { [Model]: Hidden } = setmetatable({}, { __mode = "k" }) :: any
local shown: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local started = false

local function hidePiece(entry: Hidden, d: Instance)
	if d:IsA("BasePart") or d:IsA("Decal") then
		if entry.saved[d] == nil then
			entry.saved[d] = (d :: any).Transparency
		end
		(d :: any).Transparency = 1
	end
end

-- Hides `character` (once) until show() or LIMIT seconds.
function SpawnHide.hide(character: Model)
	if hidden[character] or shown[character] then
		return
	end
	local entry: Hidden = { saved = {}, connection = nil :: any }
	hidden[character] = entry
	for _, d in ipairs(character:GetDescendants()) do
		hidePiece(entry, d)
	end
	entry.connection = character.DescendantAdded:Connect(function(d)
		hidePiece(entry, d)
	end)
	task.delay(LIMIT, SpawnHide.show, character)
end

-- Shows `character` again (safe to call more than once, or for a character that was never hidden).
function SpawnHide.show(character: Model)
	shown[character] = true
	local entry = hidden[character]
	if entry == nil then
		return
	end
	hidden[character] = nil
	entry.connection:Disconnect()
	for d, t in pairs(entry.saved) do
		-- (only what is still hidden by this: a piece something else showed or hid since keeps that)
		if d.Parent and (d :: any).Transparency == 1 then
			(d :: any).Transparency = t
		end
	end
end

-- Everybody arrives FACING THE RACKS (spawn test, user 2027-01-01: three testers with every hint hidden all walked out of the
-- gym, because the place's pad looks at the way out). Here, first of all, and not where the lobby is built: a new server's
-- first player arrives before that.
local RACKS = Vector3.zAxis -- (from the lobby, StarterGymConfig)
local function faceRacks()
	for _, pad in ipairs(Workspace:GetChildren()) do
		if pad:IsA("SpawnLocation") then
			pad.CFrame = CFrame.lookAlong(pad.Position, RACKS)
		end
	end
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character.PrimaryPart
		if player.Character and root then
			player.Character:PivotTo(CFrame.lookAlong(root.Position, RACKS))
		end
	end
end

function SpawnHide.start()
	if started then
		return
	end
	started = true
	faceRacks()
	local function track(player: Player)
		player.CharacterAdded:Connect(SpawnHide.hide)
		if player.Character then
			SpawnHide.hide(player.Character)
		end
	end
	Players.PlayerAdded:Connect(track)
	for _, player in ipairs(Players:GetPlayers()) do
		track(player)
	end
end

return SpawnHide
