--!strict
--[[
	GearModes
	Server / Economy

	Gear that changes for each lift (Brunhild's set; the user, 2026-12-25: "make it where the gear changes modes. Like one
	default mode, then a mode for squat, then bench, then deadlift"). Watches which lift a player is set up for, at a gym rack
	(StationPoses) or on a meet's platform or warm-up rack (MeetLiftAnimation), writes it on the character
	(GearSkinConfig.ModeAttribute) and has the gear put on again; every player's game plays the ring of fire
	(client World/GearModeFx). The old gear stays on until the new one can be drawn (MuscleWear): never bare for a moment.
	LOOKS ONLY: no lift is easier in any mode. Which skin a mode is: GearSkinConfig.Skins[...].modes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local GearSkinConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GearSkinConfig"))

local GearModes = {}

local LIFT_MARKS = { "MeetLift", "StationPose" } -- (whichever is set says the lift: "Squat", "Bench", "Deadlift")
local BACK_AFTER = 2.5 -- seconds after a lift before the default mode is back
local CARRIED = "ShieldLeave" -- (carried out asleep after it)
local MISS, CRUMBLES = "FireFail", 0.72 -- (her miss, StationAnimationConfig.SetFails.TheFireGoesOut: the dress goes this long after the bar)

local function liftOf(character: Model): string?
	for _, name in ipairs(LIFT_MARKS) do
		local lift = character:GetAttribute(name)
		if typeof(lift) == "string" and lift ~= "" then
			return lift
		end
	end
	return nil
end

-- (`player` nil: a figure of the game's, dressed by its own `redress`)
local function watch(player: Player?, character: Model, redress: (any) -> ())
	local token = 0
	local function set(lift: string?)
		if character:GetAttribute(GearSkinConfig.ModeAttribute) == lift then
			return
		end
		character:SetAttribute(GearSkinConfig.ModeAttribute, lift)
		-- (nobody else's clothes are touched)
		if character:GetAttribute("GearHasModes") == true and (player == nil or player.Character == character) then
			redress(player)
		end
	end
	local function changed()
		token += 1
		local mine = token
		local lift = liftOf(character)
		if lift then
			set(lift)
		else
			task.delay(BACK_AFTER, function()
				-- (never in the middle of a set's own scene: she celebrates in the dress she lifted in. Studio 2026-12-25)
				local since = os.clock()
				local idle = 0 -- (one scene follows another with a moment between them)
				while token == mine and character.Parent and idle < 3 and os.clock() - since < 30 do
					idle = if character:GetAttribute("ActedMove") ~= nil then 0 else idle + 1
					task.wait(0.2)
				end
				if token == mine and character.Parent then
					set(nil)
				end
			end)
		end
	end
	for _, name in ipairs(LIFT_MARKS) do
		character:GetAttributeChangedSignal(name):Connect(changed)
	end
	character:GetAttributeChangedSignal("ActedMove"):Connect(function()
		if character:GetAttribute("ActedMove") == MISS then
			-- (asked for at once, so it is ready; shown at the moment the scene wants it)
			local release = tonumber(string.match(tostring(character:GetAttribute("ActedFail")), "^%a+,([%d%.]+)")) or 1
			character:SetAttribute(GearSkinConfig.NotBeforeAttribute, Workspace:GetServerTimeNow() + release + CRUMBLES)
			set(GearSkinConfig.AsleepMode)
		elseif character:GetAttribute("ActedMove") == CARRIED and character:GetAttribute(GearSkinConfig.ModeAttribute) ~= GearSkinConfig.AsleepMode then
			-- (the way off watched on its own, from the admin panel: asleep all the same, and dressed again after it)
			set(GearSkinConfig.AsleepMode)
			changed()
		end
	end)
	if liftOf(character) then
		changed()
	end
end

-- Every mode's look where the players' games can load its pictures ahead of time (client World/GearModeFx).
local function layOutLooks()
	local looks = ServerStorage:FindFirstChild(GearSkinConfig.LooksFolder)
	local folder = Instance.new("Folder")
	folder.Name = GearSkinConfig.ModeLooksFolder
	local function add(name: string)
		local skin = GearSkinConfig.find(name)
		for _, picture in ipairs(if skin == nil then {} elseif skin.gown then { skin.look, skin.gown.look } else { skin.look }) do
			local template = if looks then looks:FindFirstChild(picture) else nil
			if template and folder:FindFirstChild(picture) == nil then
				local copy = template:Clone()
				copy:SetAttribute("Look", picture)
				copy.Parent = folder
			end
		end
	end
	for name, skin in pairs(GearSkinConfig.Skins) do
		if skin.modes then
			add(name)
			for _, mode in pairs(skin.modes) do
				add(mode)
			end
		end
	end
	folder.Parent = ReplicatedStorage
end

-- A computer lifter or a filmed actor in gear with modes: `redress` puts its gear on again.
function GearModes.watchFigure(figure: Model, redress: () -> ())
	watch(nil, figure, redress)
end

-- `redress`: puts the player's gear on again (GearService.redress).
function GearModes.start(redress: (Player) -> ())
	layOutLooks()
	local function add(player: Player)
		player.CharacterAdded:Connect(function(character)
			watch(player, character, redress)
		end)
		if player.Character then
			watch(player, player.Character, redress)
		end
	end
	Players.PlayerAdded:Connect(add)
	for _, player in ipairs(Players:GetPlayers()) do
		add(player)
	end
end

return GearModes
