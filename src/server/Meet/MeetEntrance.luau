--!strict
--[[
	MeetEntrance
	Server / Meet

	A lifter's entrance at a meet (GAME_DESIGN §36.4, decided by the user 2026-11-08): their walk style out to the
	bar, and at State meets and up a short hype move before they set up. Which entrance: a player's own
	(PlayerDataService.getEntrance), or a random walk style for a computer lifter. Ids, speeds and lengths:
	EntranceConfig.

	Played by the server, so everyone sees the same thing, as with the lifts and the chalk. Visual only: nothing here
	decides anything. PERFORMANCE: one animation track per hype move, destroyed when it ends.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EntranceConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("EntranceConfig"))
local CelebrationConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CelebrationConfig"))
local SetThemeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("SetThemeConfig"))
local MuscleMoveAnimations = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MuscleMoveAnimations"))
local MeetWalkPath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Meet"):WaitForChild("MeetWalkPath"))
local CelebrationRemotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Meet"):WaitForChild("CelebrationRemotes"))
local Workspace = game:GetService("Workspace")

local FADE_SECONDS = 0.2
-- (client Meet/ActedMoves, Meet/FerryWalk)
local MOVE, ARRIVED = "ActedMove", "ActedArrived"
local THEME, THEME_SINCE = "SetTheme", "SetThemeSince"
-- On top of them when it plays at a gym rack: faint, and only for those near (client Meet/SetTheme).
local THEME_IN_GYM = "SetThemeInGym"
local keepingTheme: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local random = Random.new()

local MeetEntrance = {}

-- A random walk style for a computer lifter (an uploaded one, or the Default's Roblox walk).
function MeetEntrance.randomComputerId(): string
	local ids = EntranceConfig.computerWalks()
	return ids[random:NextInteger(1, #ids)]
end

-- The walk to play and its speed: nil, nil for Roblox's own walk at the meet's usual speed. `character`: the walker; a
-- muscle body gets its own version of the walk and the speed that one was made for (its legs are longer, so the same
-- stride covers more floor: at the cartoon walk's speed its feet would slide).
function MeetEntrance.walkOf(entrance: EntranceConfig.Entrance?, character: Instance?): (string?, number?)
	if entrance and EntranceConfig.hasWalk(entrance) then
		return MuscleMoveAnimations.walk(character, entrance.walkAnimationId :: string, entrance.walkSpeed)
	end
	return nil, nil
end

-- How long the hype move lasts, or 0 when there is none to play (not uploaded yet).
function MeetEntrance.hypeSeconds(entrance: EntranceConfig.Entrance?): number
	if entrance and entrance.quickSetup then
		return 0 -- (no move at the bar: straight into the lift, MeetLiftAnimation.begin)
	end
	if entrance and (entrance.acted or entrance.hypeAnimationId ~= "") then
		return entrance.hypeSeconds
	end
	return 0
end

--[[
	How far the walk style covers on `route` (floor points, start first): from where the walk passes `from` (the
	platform's banner at State, its doorway at Local and Regional; user 2026-11-11: "make the entrance animation start
	right when you start walking to the platform, so basically right when ur equal to the banner") to the end, flat.
	EntranceConfig.StyleWalkStuds when the platform has no such point.
]]
function MeetEntrance.styleStudsFrom(route: { Vector3 }, from: Vector3?): number
	if from == nil or #route < 2 then
		return EntranceConfig.StyleWalkStuds
	end
	local function flat(v: Vector3): Vector3
		return Vector3.new(v.X, 0, v.Z)
	end
	local target = flat(from)
	-- The point on the route nearest `from`: its segment, and how far along it.
	local bestIndex, bestAlong, bestGap = 1, 0, math.huge
	for index = 1, #route - 1 do
		local a, b = flat(route[index]), flat(route[index + 1])
		local span = b - a
		local length = span.Magnitude
		local along = if length > 1e-3 then math.clamp((target - a):Dot(span / length), 0, length) else 0
		local gap = ((if length > 1e-3 then a + span / length * along else a) - target).Magnitude
		if gap < bestGap then
			bestIndex, bestAlong, bestGap = index, along, gap
		end
	end
	local studs = (flat(route[bestIndex + 1]) - flat(route[bestIndex])).Magnitude - bestAlong
	for index = bestIndex + 1, #route - 1 do
		studs += (flat(route[index + 1]) - flat(route[index])).Magnitude
	end
	return math.max(1, studs)
end

-- How long the walk out along `route` (floor points, start first) takes: the usual speed, then the walk style's speed
-- over its last `styleStuds` (MeetEntrance.styleStudsFrom; EntranceConfig.StyleWalkStuds when nil), easing in and out
-- as the walk itself does (MeetWalkPath).
function MeetEntrance.walkOutSeconds(route: { Vector3 }, styleSpeed: number?, usualSpeed: number, styleStuds: number?): number
	if #route < 2 then
		return 0
	end
	local flat = function(v: Vector3): Vector3
		return Vector3.new(v.X, 0, v.Z)
	end
	local points: { Vector3 } = {}
	for index = 2, #route - 1 do
		table.insert(points, flat(route[index]))
	end
	return MeetWalkPath.new({
		from = flat(route[1]),
		look = Vector3.new(0, 0, -1),
		points = points,
		final = CFrame.new(flat(route[#route])),
		height = 0,
		usualSpeed = usualSpeed,
		styleSpeed = styleSpeed,
		styleStuds = if styleSpeed then (styleStuds or EntranceConfig.StyleWalkStuds) else nil,
	}).duration
end

--[[
	A gear set's walk out (EntranceConfig `acted`): every player near draws its scene over the walk (client Meet/ActedMoves)
	from `start` until the attribute ActedMove is cleared: at the end of playHype, or by `stop` when the walk never arrives.
	Does nothing for the other walks.
]]
function MeetEntrance.actedWalk(character: Model?, entrance: EntranceConfig.Entrance?): { start: () -> (), stop: () -> () }
	local acted = entrance and entrance.acted
	local id = nil
	for known, found in pairs(EntranceConfig.Entrances) do
		if found == entrance then
			id = known
		end
	end
	local function stop()
		if character and acted and character:GetAttribute(MOVE) == acted then
			character:SetAttribute(MOVE, nil)
		end
	end
	return {
		start = function()
			if character and acted and id then
				local startedAt = Workspace:GetServerTimeNow()
				character:SetAttribute(ARRIVED, nil)
				if (entrance :: EntranceConfig.Entrance).rise == nil then
					character:SetAttribute("ActedRise", nil)
				end
				character:SetAttribute("MeetQuickSetup", (entrance :: EntranceConfig.Entrance).quickSetup)
				if SetThemeConfig.Themes[(entrance :: EntranceConfig.Entrance).from or ""] then
					character:SetAttribute(THEME_SINCE, startedAt)
					character:SetAttribute(THEME, (entrance :: EntranceConfig.Entrance).from)
				end
				character:SetAttribute(MOVE, acted)
				CelebrationRemotes.createHypeOnServer(ReplicatedStorage):FireAllClients(id, startedAt, character)
				character:SetAttribute("ActedSince", startedAt)
				-- (whatever happens to the lifter meanwhile; only this walk, never the next attempt's)
				task.delay(EntranceConfig.ActedMostSeconds, function()
					if character:GetAttribute("ActedSince") == startedAt and character:GetAttribute(ARRIVED) == nil then
						stop()
					end
				end)
			end
		end,
		stop = stop,
	}
end

--[[
	THE SET'S THEME (SetThemeConfig; user 2026-12-25: one song, never off and on): marked on the lifter by the walk-out above and
	played by every player's game until the mark goes (client Meet/SetTheme). `current`: whether this attempt is still going;
	it is over when the lifter is back at their waiting spot, however they got there.
]]
local THEME_MOST_SECONDS = 240
function MeetEntrance.endTheme(character: Model?)
	if character then
		character:SetAttribute(THEME, nil)
		character:SetAttribute(THEME_IN_GYM, nil)
	end
end
-- At a gym rack (LocalMeetWarmUp `showsOff`): the theme of the set whose celebration or walk-out this lifter uses, faint, from the
-- first lift until they leave the rack (`endTheme`).
function MeetEntrance.gymTheme(character: Model?, celebrationId: string?, entranceId: string?)
	if character == nil or character:GetAttribute(THEME) ~= nil then
		return
	end
	local celebration = CelebrationConfig.byId[celebrationId or ""]
	local entrance = EntranceConfig.get(entranceId or "")
	for _, from in ipairs({ (celebration and celebration.from) or "", (entrance and entrance.from) or "" }) do
		if SetThemeConfig.Themes[from] then
			character:SetAttribute(THEME_IN_GYM, true)
			character:SetAttribute(THEME_SINCE, Workspace:GetServerTimeNow())
			character:SetAttribute(THEME, from)
			return
		end
	end
end
-- No walk out (a 2nd attempt at a Local meet, LocalMeetConfig.Quick): the set's theme starts with the lifter at the bar
-- instead, so the attempt still has its song. `keepTheme` ends it as ever.
function MeetEntrance.themeAtBar(character: Model?, entrance: EntranceConfig.Entrance?)
	if character and entrance and SetThemeConfig.Themes[entrance.from or ""] then
		character:SetAttribute(THEME_SINCE, Workspace:GetServerTimeNow())
		character:SetAttribute(THEME, entrance.from)
	end
end
-- Whatever scene is going on this lifter (a set's walk, re-rack or way off the platform) ends now, on every screen.
function MeetEntrance.callOff(character: Model?)
	if character then
		character:SetAttribute(MOVE, nil)
		character:SetAttribute("ActedOut", nil)
	end
end
function MeetEntrance.keepTheme(character: Model?, entrance: EntranceConfig.Entrance?, current: () -> boolean)
	if character == nil or entrance == nil or SetThemeConfig.Themes[entrance.from or ""] == nil then
		return
	end
	local mine = os.clock()
	keepingTheme[character] = mine
	task.spawn(function()
		while keepingTheme[character] == mine and character.Parent and current() and os.clock() - mine < THEME_MOST_SECONDS do
			task.wait(0.25)
		end
		if keepingTheme[character] == mine then
			keepingTheme[character] = nil
			MeetEntrance.endTheme(character)
		end
	end)
end

--[[
	No walk out (EntranceConfig `rise`): the lifter is gone from where they wait, is put on the platform `short` studs from
	`final` (coming from `from`) while nobody sees them, and the scene brings them on. Yields until it is over; false when it
	was called off. `place` puts the body somewhere; `current` says whether it is still their turn.
]]
function MeetEntrance.rise(character: Model?, entrance: EntranceConfig.Entrance, final: CFrame, from: Vector3?,
	place: (CFrame) -> (), current: () -> boolean): boolean
	local how = entrance.rise
	if character == nil or how == nil then
		return true
	end
	local way = if from then Vector3.new(from.X - final.Position.X, 0, from.Z - final.Position.Z) else -final.LookVector
	way = if way.Magnitude > 1 then way.Unit else -final.LookVector
	local at = final.Position + way * how.short
	local spot = CFrame.lookAt(at, if how.turned then at + way else at - way)
	-- (its floor: the platform's, wherever the way comes from)
	character:SetAttribute("ActedRise", true)
	-- (which bar is theirs, for a scene that loads it: client Meet/SenpuWalk)
	character:SetAttribute("ActedBar", final)
	character:SetAttribute("ActedSpot", spot)
	local began = os.clock()
	MeetEntrance.actedWalk(character, entrance).start()
	task.wait(how.movesAt)
	if not current() then
		return false
	end
	place(spot)
	task.wait(math.max(0, began + how.seconds - os.clock()))
	return current()
end

-- What this lifter leaves the platform with (EntranceConfig.Leaves), or nil to walk back.
local leaving: { [Model]: EntranceConfig.Entrance } = setmetatable({}, { __mode = "k" }) :: any
function MeetEntrance.wears(character: Model?, entrance: EntranceConfig.Entrance?)
	if character then
		leaving[character] = entrance :: any
	end
end
function MeetEntrance.leaveOf(character: Model?, good: boolean): string?
	local entrance = character and leaving[character]
	return if entrance then (if good then entrance.leaveGood else entrance.leaveMiss) else nil
end

-- A set entrance with its own set-up takes the bar back its own way too: its name (StationAnimationConfig.QuickReracks).
function MeetEntrance.quickRerackOf(character: Model?): string?
	local entrance = character and leaving[character]
	return if entrance then (entrance :: any).quickSetup else nil
end

-- The scene over a quick re-rack, on every screen.
function MeetEntrance.rackScene(character: Model, lift: string)
	local id = EntranceConfig.RackScenes[MeetEntrance.quickRerackOf(character) or "ShadowStep"] or "ShadowRack"
	local scene = EntranceConfig.Leaves[id]
	character:SetAttribute(ARRIVED, nil)
	character:SetAttribute("ActedRack", lift)
	character:SetAttribute(MOVE, scene.acted)
	CelebrationRemotes.createHypeOnServer(ReplicatedStorage):FireAllClients(id, Workspace:GetServerTimeNow(), character)
	task.delay(scene.seconds, function()
		if character:GetAttribute(MOVE) == scene.acted then
			character:SetAttribute(MOVE, nil)
		end
	end)
end

--[[
	Leaves the platform with `id` (EntranceConfig.Leaves): acted, then the body is put at `home` out of sight. Yields until it
	is over; false when it was called off.
]]
function MeetEntrance.leave(character: Model, id: string, home: CFrame, place: (CFrame) -> (), current: () -> boolean): boolean
	local leave = EntranceConfig.Leaves[id]
	character:SetAttribute(ARRIVED, nil)
	character:SetAttribute(MOVE, leave.acted)
	local began = os.clock()
	CelebrationRemotes.createHypeOnServer(ReplicatedStorage):FireAllClients(id, Workspace:GetServerTimeNow(), character)
	task.wait(leave.movesAt)
	if current() then
		place(home)
		task.wait(math.max(0, began + leave.seconds - os.clock()))
	end
	if character:GetAttribute(MOVE) == leave.acted then
		character:SetAttribute(MOVE, nil)
	end
	return current()
end

--[[
	Carried off the platform (EntranceConfig.Leaves `carried`): the scene begins, and once they are up `walk` takes the body to
	where it waits; the scene ends when `walk` says it is there. `door`: where the carriers put them down (a floor point).
]]
function MeetEntrance.carry(character: Model, id: string, door: Vector3?, walk: (() -> ()) -> ())
	local leave = EntranceConfig.Leaves[id]
	character:SetAttribute(ARRIVED, nil)
	character:SetAttribute("ActedDoor", door)
	character:SetAttribute(MOVE, leave.acted)
	CelebrationRemotes.createHypeOnServer(ReplicatedStorage):FireAllClients(id, Workspace:GetServerTimeNow(), character)
	local ended = false
	local function over()
		if not ended then
			ended = true
			if character:GetAttribute(MOVE) == leave.acted then
				character:SetAttribute(MOVE, nil)
			end
		end
	end
	task.delay(leave.seconds, over)
	task.wait(leave.movesAt)
	walk(function()
		-- (put down where they wait: the scene ends a moment after they are there)
		if leave.settles then
			task.wait(leave.settles)
		end
		over()
	end)
end

-- Where the walk out ends for `entrance`: at `final`, or a few steps short of it (coming from `from`) when a quick set-up
-- takes the lifter the rest of the way.
local QUICK_SHORT_STUDS = 3.4
function MeetEntrance.walkEnd(entrance: EntranceConfig.Entrance?, final: CFrame, from: Vector3?): CFrame
	if entrance == nil or entrance.quickSetup == nil or from == nil then
		return final
	end
	local way = Vector3.new(from.X - final.Position.X, 0, from.Z - final.Position.Z)
	if way.Magnitude < 1 then
		return final
	end
	return final + way.Unit * math.min(QUICK_SHORT_STUDS, way.Magnitude * 0.6)
end

--[[
	Plays the hype move on `character` and yields until it is over (its length in EntranceConfig). Returns at once when
	there is none, or the character can't play it (not R15).
]]
function MeetEntrance.playHype(character: Model?, entrance: EntranceConfig.Entrance?)
	local seconds = MeetEntrance.hypeSeconds(entrance)
	if entrance and entrance.quickSetup then
		return
	end
	if entrance and entrance.acted and character then
		-- (a gear set's: its scene has been going since the walk, and now sees the lifter arrive)
		if character:GetAttribute(MOVE) ~= entrance.acted then
			MeetEntrance.actedWalk(character, entrance).start()
		end
		character:SetAttribute(ARRIVED, Workspace:GetServerTimeNow())
		task.wait(seconds)
		if character:GetAttribute(MOVE) == entrance.acted then
			character:SetAttribute(MOVE, nil)
		end
		return
	end
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if seconds <= 0 or entrance == nil or humanoid == nil or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		local made = Instance.new("Animator")
		made.Parent = humanoid
		animator = made
	end
	local animation = Instance.new("Animation")
	animation.Name = "MeetEntranceHype"
	-- (a muscle body's own version of the move, solved for its build, when there is one)
	animation.AnimationId = MuscleMoveAnimations.swap(character, entrance.hypeAnimationId)
	local ok, loaded = pcall(function()
		return (animator :: Animator):LoadAnimation(animation)
	end)
	if not ok then
		return
	end
	local track = loaded :: AnimationTrack
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = false
	track:Play(FADE_SECONDS)
	-- Every player's game plays the move's own sound, in step with it (client CelebrationFx.playHype).
	if entrance.hypeSoundtrack then
		for id, known in pairs(EntranceConfig.Entrances) do
			if known == entrance then
				CelebrationRemotes.createHypeOnServer(ReplicatedStorage):FireAllClients(id, Workspace:GetServerTimeNow(), character)
				break
			end
		end
	end
	task.wait(seconds)
	track:Stop(FADE_SECONDS)
	task.delay(FADE_SECONDS + 0.05, function()
		track:Destroy()
	end)
end

return MeetEntrance
