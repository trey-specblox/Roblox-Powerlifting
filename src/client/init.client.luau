--!strict
--[[
	Client entry point
	StarterPlayerScripts.Client

	Starts client systems. Keep this file thin: it wires systems up and nothing
	else.
]]

-- Every "hold E" prompt in the game, drawn in the game's one look. Drawing only.
local UIFolder = script:WaitForChild("UI")
local PromptController = require(UIFolder:WaitForChild("PromptController"))
PromptController.start()

-- The PLAYER STATS screen: press C or the STATS tab. It only shows the server's read-only snapshot.
local StatsScreen = require(UIFolder:WaitForChild("StatsScreen"))
task.spawn(StatsScreen.start)

-- The TELEPORT menu: press T or the TELEPORT tab. It only asks; the server checks and moves the player.
local TeleportMenu = require(UIFolder:WaitForChild("TeleportMenu"))
task.spawn(TeleportMenu.start)

-- The player's coins: the counter above STATS and the "+150 COINS" pop-ups. Display only.
local CoinCounter = require(UIFolder:WaitForChild("CoinCounter"))
task.spawn(CoinCounter.start)
local GainDisplay = require(UIFolder:WaitForChild("GainDisplay"))
task.spawn(GainDisplay.start)
local BoostBar = require(UIFolder:WaitForChild("BoostBar"))
task.spawn(BoostBar.start)
local KitchenMenu = require(UIFolder:WaitForChild("KitchenMenu"))
task.spawn(KitchenMenu.start)
-- The mafia boss cow's wheel of luck and his games (W Chews' back room).
local LuckMenu = require(UIFolder:WaitForChild("LuckMenu"))
task.spawn(LuckMenu.start)
local QuestTracker = require(UIFolder:WaitForChild("QuestTracker"))
task.spawn(QuestTracker.start)
-- The Daily Rewards button (left, under the coins) and screen: the login calendar and playtime rewards (GAME_DESIGN §47).
local DailyRewardsMenu = require(UIFolder:WaitForChild("DailyRewardsMenu"))
task.spawn(DailyRewardsMenu.start)
task.spawn(require(UIFolder:WaitForChild("TomorrowNote")).start)
-- The Gym Owner sends somebody with a lot of coins to the Shop, once ever.
task.spawn(require(UIFolder:WaitForChild("GearHint")).start)
-- A brand-new player's first day (GAME_DESIGN §52); nothing for anyone else.
task.spawn(function()
	require(UIFolder:WaitForChild("Tutorial")).start()
end)
task.spawn(function()
	require(script:WaitForChild("World"):WaitForChild("DreamScene")).start()
end)

-- A controller on every screen: the highlight, B to go back, Y up to the menu bar (consoles).
task.spawn(function()
	require(UIFolder:WaitForChild("GamepadMenus")).start()
end)

local QuestsMenu = require(UIFolder:WaitForChild("QuestsMenu"))
task.spawn(QuestsMenu.start)
-- INVITE: friends in the server mean more coins from meets.
task.spawn(require(UIFolder:WaitForChild("InviteFriends")).start)
-- Smooth camera in every cutscene (user 2026-12-20: no sharp camera cuts or turns): runs after every scene's camera.
local CinemaSmoother = require(script:WaitForChild("World"):WaitForChild("CinemaSmoother"))
task.spawn(CinemaSmoother.start)
local CoachDialogue = require(UIFolder:WaitForChild("CoachDialogue"))
task.spawn(CoachDialogue.start)
-- Talking to the people in the gym, and the gym owner's Index.
task.spawn(require(UIFolder:WaitForChild("GymPeopleTalk")).start)

-- The Shop's menu (hold E at the Shop's counter). It only asks; the server checks every purchase.
local ShopMenu = require(UIFolder:WaitForChild("ShopMenu"))
task.spawn(ShopMenu.start)
-- The celebration spin screen (hold E on the NPC in the dumbbell corner). It only asks; the server rolls and takes the coins.
local CelebrationSpinner = require(UIFolder:WaitForChild("CelebrationSpinner"))
task.spawn(CelebrationSpinner.start)
-- The emote wheel (B, or the EMOTES tab): it only asks; the server plays the emote.
local EmoteWheel = require(UIFolder:WaitForChild("EmoteWheel"))
task.spawn(EmoteWheel.start)
-- Ranks and titles (GAME_DESIGN §41): the rank-up moments (after the awards), the RANKS menu (R) and the small name
-- tags over other players.
local RankMoment = require(UIFolder:WaitForChild("RankMoment"))
local LocalMeetAwardsForRanks = require(script:WaitForChild("Meet"):WaitForChild("LocalMeetAwards"))
RankMoment.addBlocker(LocalMeetAwardsForRanks.isPlaying)
task.spawn(RankMoment.start)
task.spawn(require(UIFolder:WaitForChild("RanksMenu")).start)
-- The battle pass screen (GAME_DESIGN §35.3, 2026-11-28): a preview with placeholder rewards for now.
task.spawn(require(UIFolder:WaitForChild("BattlePassMenu")).start)
-- The STORE button and screen: premium, game passes (StoreConfig). It only asks; the server checks, Roblox takes the money.
task.spawn(require(UIFolder:WaitForChild("StoreMenu")).start)
task.spawn(require(UIFolder:WaitForChild("SettingsMenu")).start)
task.spawn(require(UIFolder:WaitForChild("RankNameTags")).start)
task.spawn(require(UIFolder:WaitForChild("GoldName")).start)

-- MY GEAR (the GEAR tab): put on and take off owned gear. It only asks; the server checks and dresses.
-- THE INVENTORY (GAME_DESIGN §42, user 2026-11-24): replaces MY GEAR (GearMenu, retired, no longer started): gear,
-- clothes, food from the chef, medals and trophies, in one screen on the same tab and key.
local InventoryMenu = require(UIFolder:WaitForChild("InventoryMenu"))
task.spawn(InventoryMenu.start)
-- Held items (GAME_DESIGN §42) are Roblox Tools in the hand; the INVENTORY is the item screen, so Roblox's own backpack bar
-- stays hidden. The floating win counter over held medals and trophies:
pcall(function()
	game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)
task.spawn(require(UIFolder:WaitForChild("HeldCounters")).start)
-- Food is carried in both hands: each screen fits the plate onto the carrier's palms.
task.spawn(require(script:WaitForChild("World"):WaitForChild("HeldPlates")).start)

local LiftingFolder = script:WaitForChild("Lifting")
local LiftAttemptController = require(LiftingFolder:WaitForChild("LiftAttemptController"))

-- The single client owner of a lift attempt. It shows whichever phase the server
-- presents and reports raw inputs; it decides nothing.
LiftAttemptController.start()

-- The training rack menu. The server opens it when the player holds E at a rack;
-- it only sends requests and shows what the server says.
local TrainingFolder = script:WaitForChild("Training")
local TrainingMenuController = require(TrainingFolder:WaitForChild("TrainingMenuController"))
TrainingMenuController.start()

-- Station rep animations and the bar following the lifter's hands. Visual only.
local StationPoseAnimator = require(TrainingFolder:WaitForChild("StationPoseAnimator"))
StationPoseAnimator.start()

-- The automatic sliding doors at the gym's entrance open for anyone near them. Visual only.
local WorldFolder = script:WaitForChild("World")
local KitchenClocks = require(WorldFolder:WaitForChild("KitchenClocks"))
task.spawn(KitchenClocks.start)
-- The game's music, by place, and its on/off button.
task.spawn(require(WorldFolder:WaitForChild("MusicPlayer")).start)
local KitchenWelcome = require(WorldFolder:WaitForChild("KitchenWelcome"))
task.spawn(KitchenWelcome.start)
local KitchenSignTimer = require(WorldFolder:WaitForChild("KitchenSignTimer"))
task.spawn(KitchenSignTimer.start)
local KitchenBackDoor = require(WorldFolder:WaitForChild("KitchenBackDoor"))
task.spawn(KitchenBackDoor.start)
local AutoDoorAnimator = require(WorldFolder:WaitForChild("AutoDoorAnimator"))
AutoDoorAnimator.start()

-- The wall mirrors show the room and the players in them. Visual only.
local MirrorController = require(WorldFolder:WaitForChild("MirrorController"))
MirrorController.start()

-- Legendary gear breathes and gives off embers, on every lifter near you.
require(WorldFolder:WaitForChild("GearGlow")).start()
require(WorldFolder:WaitForChild("GearModeFx")).start()
-- The frozen air round Deep Freeze plates (and any later design with an aura), on every bar near you.
require(WorldFolder:WaitForChild("PlateAura")).start()
require(WorldFolder:WaitForChild("SkinPreload")).start()

-- Riders on the Cardio room's machines run, cycle, row and ski; Jump hops you off. Visual only.
local CardioMachineAnimator = require(WorldFolder:WaitForChild("CardioMachineAnimator"))
CardioMachineAnimator.start()

-- The treadmill rhythm game: your lanes, the wall TV and the beat; it only sends lane presses.
local CardioRhythmController = require(WorldFolder:WaitForChild("CardioRhythmController"))
CardioRhythmController.start()

-- The Hercules Hold (GAME_DESIGN §45): every rig's columns and chains move here; the holder's checks and timer.
require(WorldFolder:WaitForChild("HerculesHoldRigs")).start()
task.spawn(require(WorldFolder:WaitForChild("HerculesHoldController")).start)
-- The rare strongman's news, his talk and his duffel-bag shop (GAME_DESIGN §45).
task.spawn(require(WorldFolder:WaitForChild("RareStrongmanController")).start)
-- After a move somewhere far off: says when this player's own game has the floor there (server World/SafeArrival).
task.spawn(require(WorldFolder:WaitForChild("Landing")).start)
task.spawn(require(WorldFolder:WaitForChild("TripCurtain")).start)
-- Decor drawn only near it (the strongman beach's filler; performance pass 2026-12-20).
task.spawn(require(WorldFolder:WaitForChild("NearOnlyDecor")).start)
-- What the coaches are doing in their upstairs rooms (user 2026-12-23).
task.spawn(require(WorldFolder:WaitForChild("CoachActivities")).start)
task.spawn(require(WorldFolder:WaitForChild("TailSway")).start)

-- While the game holds you in place (meets, Mock Meets, practice), you stand instead of hanging in a fall. Visual only.
require(WorldFolder:WaitForChild("LockedStance")).start()

-- The Mock Meet: the title and Leave button while you are in your private meet room.
local MeetFolder = script:WaitForChild("Meet")
local MockMeetController = require(MeetFolder:WaitForChild("MockMeetController"))
MockMeetController.start()

-- The Local meet: the venue screen (countdown, sign-up, standings) and the lifter's meet screen.
local LocalMeetController = require(MeetFolder:WaitForChild("LocalMeetController"))
task.spawn(LocalMeetController.start)
-- The Local meet room's join zones: the seated player's own panel (GAME_DESIGN §46).
local LocalRoomController = require(MeetFolder:WaitForChild("LocalRoomController"))
task.spawn(LocalRoomController.start)
-- Your chosen coach at your meets, on your screen only (GAME_DESIGN §40.5).
task.spawn(require(MeetFolder:WaitForChild("MeetCoachLook")).start)
-- The podium's floating trophy and place numbers turn and bob on this screen (server PodiumFloat).
require(MeetFolder:WaitForChild("PodiumFloatSpin")).start()
-- The coaches' voices: your coach says his lines out loud, on your screen only (GAME_DESIGN §40.5).
task.spawn(require(MeetFolder:WaitForChild("CoachVoice")).start)
-- The end-of-meet coach scene's camera, subtitle and SKIP, on your screen only (GAME_DESIGN §40.5).
task.spawn(require(MeetFolder:WaitForChild("MeetEndScene")).start)
-- (no "TITLE UNLOCKED" card over the end-of-meet scene, the walk or the podium ceremony: it waits for them)
RankMoment.addBlocker(require(MeetFolder:WaitForChild("MeetEndScene")).isPlaying)
-- (a new rank was drawn right over the meet's results on a friend's phone, 2027-01-01: first the one, then the other)
local MeetResultsCard = require(MeetFolder:WaitForChild("MeetResultsCard"))
MeetResultsCard.waitFor(LocalMeetAwardsForRanks.isPlaying)
MeetResultsCard.waitFor(require(MeetFolder:WaitForChild("MeetEndScene")).isPlaying)
RankMoment.addBlocker(MeetResultsCard.isOpen)
-- (nor behind the coach's page: UI/Tutorial says so only while the first day runs)
RankMoment.addBlocker(require(script:WaitForChild("UI"):WaitForChild("CoachLesson")).isOpen)

-- The meet's spotters follow the bar and the lifter (GAME_DESIGN §37.5). Visual only.
local MeetSpotterAnimator = require(MeetFolder:WaitForChild("MeetSpotterAnimator"))
MeetSpotterAnimator.start()

-- The dark State arena with its racks spotlit, while a State meet runs and you are inside. Visual only.
local StateArenaLights = require(MeetFolder:WaitForChild("StateArenaLights"))
StateArenaLights.start()
-- The Nationals hall as a dark room, while you are inside it (GAME_DESIGN §39). Visual only.
local NationalsHallLights = require(MeetFolder:WaitForChild("NationalsHallLights"))
NationalsHallLights.start()
-- The Nationals meet on the lifter's own screen: the click to step out from behind the curtain, a lift-off's pick.
local NationalsMeetUI = require(MeetFolder:WaitForChild("NationalsMeetUI"))
task.spawn(NationalsMeetUI.start)
-- The cinematic behind the Nationals curtain and the reveal as they push through it, on their own screen. Display only.
local NationalsCurtainScene = require(MeetFolder:WaitForChild("NationalsCurtainScene"))
task.spawn(NationalsCurtainScene.start)
-- The lift-off's judge walking through the curtain to the tied lifters, as a cinematic on their own screens. Display only.
local NationalsLiftOffScene = require(MeetFolder:WaitForChild("NationalsLiftOffScene"))
task.spawn(NationalsLiftOffScene.start)
-- The Nationals opening: the camera tour, the announcer's welcome and the coach's words, on each lifter's screen. Display only.
local NationalsOpeningScene = require(MeetFolder:WaitForChild("NationalsOpeningScene"))
task.spawn(NationalsOpeningScene.start)
-- The Nationals curtains swinging apart as lifters walk through them, on every screen. Visual only.
local NationalsCurtains = require(MeetFolder:WaitForChild("NationalsCurtains"))
NationalsCurtains.start()
-- In the Nationals hall the camera stays this side of the backdrops and inside the building. Display only.
local HallCameraGuard = require(MeetFolder:WaitForChild("HallCameraGuard"))
HallCameraGuard.start()
-- The State arena crowd's stomp-clap chant, on third attempts from chalking up to the lift's result. Sound only.
local MeetChant = require(MeetFolder:WaitForChild("MeetChant"))
MeetChant.start()
-- The Nationals hall crowd's chant, building while a lifter waits behind the curtain, until the lift's result. Sound only.
local NationalsChant = require(MeetFolder:WaitForChild("NationalsChant"))
NationalsChant.start()

-- The celebrations' effects for everyone near, and a Legendary one's cinematic on the celebrating player's own screen
-- (GAME_DESIGN §36.4).
local CelebrationFx = require(MeetFolder:WaitForChild("CelebrationFx"))
task.spawn(CelebrationFx.start)

-- Hand-shape swaps on the cartoon bodies during celebrations and emotes (GAME_DESIGN §38.7). Visual only.
local HandShapeAnimator = require(MeetFolder:WaitForChild("HandShapeAnimator"))
HandShapeAnimator.start()

-- Every meet animation downloaded in the background, so none is still loading the first time it plays (a gap there
-- showed the idle pose mid-lift). Visual only.
local MeetAnimationPreload = require(MeetFolder:WaitForChild("MeetAnimationPreload"))
MeetAnimationPreload.start()

-- The meet's walks (walk-outs, walks back, coaches), drawn smoothly every frame from what the server sends. Visual only.
local MeetWalkView = require(MeetFolder:WaitForChild("MeetWalkView"))
MeetWalkView.start()

-- The meet's sounds: referee claps, the bar, the lights and the crowd (GAME_DESIGN §37.5).
local MeetSoundController = require(MeetFolder:WaitForChild("MeetSoundController"))
task.spawn(MeetSoundController.start)
local SoundZones = require(MeetFolder:WaitForChild("SoundZones"))
task.spawn(SoundZones.start)

-- The bar's sound in each gym training rep, on the animation. Audio only.
local StationRepSounds = require(TrainingFolder:WaitForChild("StationRepSounds"))
StationRepSounds.start()

-- A gym record set at an official meet, for everyone in the server (GAME_DESIGN §31.6).
local GymRecordAnnouncer = require(MeetFolder:WaitForChild("GymRecordAnnouncer"))
task.spawn(GymRecordAnnouncer.start)

-- The coach's cutscene when a player wins a rare suit (GAME_DESIGN §35.12). Display only.
local SuitCutscene = require(MeetFolder:WaitForChild("SuitCutscene"))
task.spawn(SuitCutscene.start)

-- The State meet's caller, out loud (GAME_DESIGN §36.4). Display only.
local MeetCallerVoice = require(MeetFolder:WaitForChild("MeetCallerVoice"))
task.spawn(MeetCallerVoice.start)
local MeetLiveScreen = require(MeetFolder:WaitForChild("MeetLiveScreen"))
task.spawn(MeetLiveScreen.start)
-- Cheering at the big meets (GAME_DESIGN §36.4): the bar in a watching zone, and the microphone meter. Display only.
local MeetCheerBar = require(MeetFolder:WaitForChild("MeetCheerBar"))
task.spawn(MeetCheerBar.start)

-- The admin panel, only on an admin's screen: the server says who is one and checks every press.
local AdminPanel = require(script:WaitForChild("UI"):WaitForChild("AdminPanel"))
task.spawn(AdminPanel.start)

-- Worn gear on muscle bodies: turns the half-turn hip joints the cloth rides on. Looks only; idle until a body wears
-- such gear (src/server/Economy/MuscleGear.luau).
task.spawn(require(script:WaitForChild("World"):WaitForChild("MuscleGearJoints")).start)
-- ...and the skirts of long coats swing (server MuscleCoat).
task.spawn(require(script:WaitForChild("World"):WaitForChild("CoatSway")).start)
-- ...and are out of sight while their wearer lifts.
task.spawn(require(script:WaitForChild("World"):WaitForChild("OutfitTuck")).start)

-- A muscle body is never seen half dressed: a new outfit shows only once all of it can be drawn, the one it replaces
-- stays on until then, and a body with no clothes yet stays out of sight (src/server/Economy/MuscleWear.luau).
task.spawn(require(script:WaitForChild("World"):WaitForChild("MuscleWearGate")).start)

--[[
	TEMPORARY. There is no rack, barbell or attempt-selection UI yet, so a complete
	lift is started from the keyboard. Deleting the Dev folder and these two lines
	removes all test-only behaviour.
]]
local DevFolder = script:WaitForChild("Dev")
local LiftAttemptDebugTrigger = require(DevFolder:WaitForChild("LiftAttemptDebugTrigger"))
LiftAttemptDebugTrigger.start()
-- STUDIO TEST ONLY: with workspace StudioAutoPlay = true, plays the bench mash and deadlift typing (effects tests).
require(DevFolder:WaitForChild("LiftAutoPlay")).start()

-- TEMPORARY (6D.2a). Studio only, and only while the server's GymRackWatchProbe is ENABLED:
-- shows its PASS/FAIL results on screen. Display only; it sends nothing to the server.
local GymRackWatchDisplay = require(DevFolder:WaitForChild("GymRackWatchDisplay"))
GymRackWatchDisplay.start()
