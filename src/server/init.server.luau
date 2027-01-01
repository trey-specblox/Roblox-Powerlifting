--!strict
--[[
	Server entry point
	ServerScriptService.Server

	Starts server systems in order. Keep this file thin: it wires systems up and
	nothing else, so the startup sequence stays readable as the game grows.
]]

-- (first of all: a new character stays hidden until its lifter body and clothes are on, Economy/SpawnHide)
require(script:WaitForChild("Economy"):WaitForChild("SpawnHide")).start()
-- (the bodies' shapes are read in the background while the world is built, so the first player's body needn't wait)
require(script:WaitForChild("Economy"):WaitForChild("MuscleBody")).readAhead()

-- (before the first character: how fast everybody walks)
game:GetService("StarterPlayer").CharacterWalkSpeed =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MovementConfig")).WalkSpeed

local PlayerDataFolder = script:WaitForChild("PlayerData")
local PlayerDataService = require(PlayerDataFolder:WaitForChild("PlayerDataService"))

local LiftingFolder = script:WaitForChild("Lifting")
local LiftAttemptService = require(LiftingFolder:WaitForChild("LiftAttemptService"))

local TrainingFolder = script:WaitForChild("Training")
local TrainingStationService = require(TrainingFolder:WaitForChild("TrainingStationService"))
local RackSpawner = require(TrainingFolder:WaitForChild("RackSpawner"))

local WorldFolder = script:WaitForChild("World")
local StarterGymBuilder = require(WorldFolder:WaitForChild("StarterGymBuilder"))
local CardioMachineService = require(WorldFolder:WaitForChild("CardioMachineService"))

-- The overall lighting (sun, ambient, glow, haze) from LightingConfig, so it lives in Git, not only in the place file.
require(WorldFolder:WaitForChild("LightingSetup")).apply()

--[[
	The Starter Gym's floors and walls (Starter Gym step 3), around the rack rows.
	Visual and physical only; if it fails, everything else still starts.
]]
StarterGymBuilder.build()

-- The Cardio room's machines players can hop on (after the gym, which places them). Fun only: no stats.
CardioMachineService.start()

-- The treadmill rhythm game: rounds, notes and judging are the server's. Fun only: no stats, no rewards.
local CardioRhythmService = require(WorldFolder:WaitForChild("CardioRhythmService"))
CardioRhythmService.start()

-- Its saved all-time and weekly boards of best single runs (their own ordered stores, not player data).
local CardioRhythmLeaderboard = require(WorldFolder:WaitForChild("CardioRhythmLeaderboard"))
CardioRhythmLeaderboard.start()

-- The Champions Walk's saved class boards: best meet total per weight class, the top 3 on each podium (their own
-- ordered stores; the players' saves are only read).
require(WorldFolder:WaitForChild("ChampionsWalkBoards")).start()

-- The strongman beach's filler (GAME_DESIGN §45): implements, the event lane, the camp. Decor only.
require(WorldFolder:WaitForChild("StrongmanBeach")).build()

-- The Hercules Hold on the strongman beach (GAME_DESIGN §45): two rigs, the endless 105% checks, its saved board.
require(WorldFolder:WaitForChild("HerculesHold")).start()
-- The rare strongman (GAME_DESIGN §45): 5% each hour, holds his own rig, sells Stat Gain Boosters for coins.
require(WorldFolder:WaitForChild("RareStrongman")).start()

-- The Mock Meet: the check-in desk moves a player into their own private meet room and back.
-- Part 1: no lifting yet, nothing saved.
local MeetFolder = script:WaitForChild("Meet")
local MockMeetService = require(MeetFolder:WaitForChild("MockMeetService"))
MockMeetService.start()

-- The Local meet against other players: the venue, the sign-up timetable and the meet itself.
-- Step 1: nothing saved yet.
-- The gym record wall's saved records (GAME_DESIGN §31.6), before the meet that sets them.
local GymRecords = require(MeetFolder:WaitForChild("GymRecords"))
GymRecords.start()

-- The hall's chalk GYM RECORDS table shows them (built above by StarterGymBuilder).
local GymRecordsWall = require(WorldFolder:WaitForChild("GymRecordsWall"))
GymRecordsWall.start()

-- The celebrations after a good lift (GAME_DESIGN §36.4): before the meets that play them.
local CelebrationService = require(MeetFolder:WaitForChild("CelebrationService"))
CelebrationService.start()

local LocalMeetService = require(MeetFolder:WaitForChild("LocalMeetService"))
LocalMeetService.start()

-- The way into the State Championship arena, which LocalMeetService runs as a hall (GAME_DESIGN §36).
local StateArenaService = require(MeetFolder:WaitForChild("StateArenaService"))
StateArenaService.start()
-- The Local & Regional meet room's join zones (GAME_DESIGN §46): Local and Regional meets start from them.
local LocalRoomService = require(MeetFolder:WaitForChild("LocalRoomService"))
LocalRoomService.start()

-- Nationals, step 1 (GAME_DESIGN §39): the sign-up list shared by every server and the gathering into one Nationals
-- server, with the State arena as its stand-in venue. Not Live yet (NationalsConfig.Live): admins only in live servers.
local NationalsService = require(MeetFolder:WaitForChild("NationalsService"))
NationalsService.start()

-- The TELEPORT menu: the client asks for a place, the server checks and moves the player.
local TeleportService = require(WorldFolder:WaitForChild("TeleportService"))
TeleportService.start()

-- No Shift Lock while the game holds a character in place (meets, practice, stations): it shook and turned the lifter.
require(WorldFolder:WaitForChild("ShiftLockGuard")).start()

-- No surfaces drawn through each other (the flashing between two colours): the parts FlickerFixes lists are nudged a
-- hair apart as the world is built (looks only).
require(WorldFolder:WaitForChild("FlickerFixer")).start()

--[[
	Gym racks from TrainingStationConfig.GymRacks (6D.2a), built from the
	Git-tracked templates and tagged before TrainingStationService looks for racks.
]]
RackSpawner.spawnAll()

-- Of the game systems, player data comes first. Nothing that touches a player's stats can run safely
-- before the gateway is listening for joins.
PlayerDataService.start()

-- The numbered State Champion badges and the Roblox badges for meet wins (GAME_DESIGN §36.4): numbers any badge still
-- waiting and catches up the Roblox badges when a player joins.
local ChampionBadges = require(MeetFolder:WaitForChild("ChampionBadges"))
ChampionBadges.start()

-- The stats screen's read-only answer: a player's own stats, never written.
local PlayerStatsService = require(PlayerDataFolder:WaitForChild("PlayerStatsService"))
PlayerStatsService.start()

-- Each player's coins on their screen (the counter and the "+150 COINS" pop-ups). Display only.
local CoinDisplayService = require(PlayerDataFolder:WaitForChild("CoinDisplayService"))
CoinDisplayService.start()
local GainNews = require(PlayerDataFolder:WaitForChild("GainNews"))
GainNews.start()
local QuestService = require(PlayerDataFolder:WaitForChild("QuestService"))
QuestService.start()
-- Ranks and titles (GAME_DESIGN §41): the remotes, the name tag attributes and the player list's Rank column.
local RankService = require(PlayerDataFolder:WaitForChild("RankService"))
RankService.start()
-- The INVENTORY's items (GAME_DESIGN §42): food from the chef, medals, trophies.
local InventoryService = require(PlayerDataFolder:WaitForChild("InventoryService"))
InventoryService.start()
-- Getting coached (GAME_DESIGN §40.5): hiring, trial 1 in the Mock Meet room, trial 2 at meets, the active coach.
require(PlayerDataFolder:WaitForChild("CoachingService")).start()
local KitchenService = require(script:WaitForChild("Economy"):WaitForChild("KitchenService"))
KitchenService.start()
-- The pan hall waits for the prop models to load, so it builds without holding up the rest.
local KitchenPans = require(script:WaitForChild("Economy"):WaitForChild("KitchenPans"))
task.spawn(KitchenPans.start)
local KitchenChef = require(script:WaitForChild("Economy"):WaitForChild("KitchenChef"))
task.spawn(KitchenChef.start)
local KitchenBuilding = require(script:WaitForChild("Economy"):WaitForChild("KitchenBuilding"))
task.spawn(KitchenBuilding.start)
-- The mafia boss cow's wheel of luck and his games (GAME_DESIGN §40.7).
local LuckService = require(script:WaitForChild("Economy"):WaitForChild("LuckService"))
LuckService.start()

-- The Daily Rewards screen (GAME_DESIGN §47): the login calendar, the playtime tiers and their claims.
require(script:WaitForChild("Economy"):WaitForChild("DailyRewardService")).start()
-- The battle pass (GAME_DESIGN §35.3): pass XP, claims. Studio only until BattlePassConfig.Live.
require(script:WaitForChild("Economy"):WaitForChild("BattlePassService")).start()
-- The STORE (StoreConfig): game passes and TITAN FUEL. Then the passes themselves: everyone who joins gets what theirs give.
require(script:WaitForChild("Economy"):WaitForChild("StoreService")).start()
require(script:WaitForChild("Economy"):WaitForChild("PassService")).start()
-- Everything sold for Robux is given by one receipt handler: started after the services that sell something.
require(script:WaitForChild("Economy"):WaitForChild("ReceiptService")).start()

-- The Shop: cosmetic gear bought with coins at the Shop's counter (the server checks every purchase).
local ShopService = require(script:WaitForChild("Economy"):WaitForChild("ShopService"))
ShopService.start()
-- The celebration spin at the NPC in the dumbbell corner (the server rolls and takes the coins).
local CelebrationSpinService = require(script:WaitForChild("Economy"):WaitForChild("CelebrationSpinService"))
CelebrationSpinService.start()
-- Emotes from the wheel (B): the server checks each is theirs and that they aren't lifting or in a meet.
local EmoteService = require(script:WaitForChild("World"):WaitForChild("EmoteService"))
EmoteService.start()
-- A worn outfit's coat and oar are out of sight while their wearer lifts, sits or rides (client World/OutfitTuck).
require(script:WaitForChild("World"):WaitForChild("OutfitTuckService")).start()
require(script:WaitForChild("Economy"):WaitForChild("SetSceneProps")).start()

-- The people in the gym: the staff at their desks and counters, members in the sauna, on a bike ... (user 2026-12-23).
task.spawn(require(script:WaitForChild("World"):WaitForChild("GymPeople")).start)
-- The giant and the place of the Lava set's cutscene (GAME_DESIGN §40.3), after them.
task.spawn(require(script:WaitForChild("World"):WaitForChild("LavaForgeStage")).start)
-- ...and Santa and his factory, for the Winter Crate's (GAME_DESIGN §35.2).
task.spawn(require(script:WaitForChild("World"):WaitForChild("SantaFactoryStage")).start)
-- ...and the jobs they give (GymQuestConfig).
require(script:WaitForChild("World"):WaitForChild("GymQuestService")).start()

-- Wearing the gear: MY GEAR's choices are saved, and every R15 character is dressed in them.
local GearService = require(script:WaitForChild("Economy"):WaitForChild("GearService"))
GearService.start()

-- A new body as soon as training moves the weight into another build (GAME_DESIGN §38.3), once the lifter is free.
local BodyRefreshService = require(script:WaitForChild("Economy"):WaitForChild("BodyRefreshService"))
BodyRefreshService.start()

-- The admin panel: the server checks the account on every use (only for the accounts listed in AdminService).
local AdminService = require(script:WaitForChild("Admin"):WaitForChild("AdminService"))
AdminService.start()

--[[
	The orchestrator owns every lift attempt and all the lifting remotes. The phase
	services are driven by it rather than started on their own, so phase order is a
	server property and a client cannot ask for a phase directly.
]]
LiftAttemptService.start()

--[[
	Gym training racks: the only source of Competition Number. Starts after
	player data, because every tick goes through the data gateway.
]]
TrainingStationService.start()

-- The music button's choice, kept with the save.
require(PlayerDataFolder:WaitForChild("MusicSettingService")).start()
-- The settings page's switches, kept with the save.
require(PlayerDataFolder:WaitForChild("SettingsService")).start()

-- A brand-new player's first day (GAME_DESIGN §52): after the racks and practice it uses.
require(WorldFolder:WaitForChild("TutorialService")).start()

-- Who has a friend in this server (more coins from meets), and the funnels on Roblox's Creator Dashboard.
require(WorldFolder:WaitForChild("FriendBonusService")).start()
require(WorldFolder:WaitForChild("GameFunnels")).start()
-- What stands under a roof casts no sun shadow (never seen, but drawn twice).
require(WorldFolder:WaitForChild("IndoorShadows")).start()
