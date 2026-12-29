--!strict
--[[
	MedalWatchers
	Server / Meet

	Somebody watches the medals: the spotters of the meet, done now (they are put away for the deadlifts), stand beside the podium
	between two platforms and clap while the medals are given. The medal scene's cameras look that way, and until now
	only empty platforms were behind it (overnight play test 2026-12-29).
	Switch: LocalMeetConfig.MedalMoment.On (in Studio also the workspace attribute StudioMedalMoment). Local meets only.
	PERFORMANCE: nobody new is built, these are figures the meet already has, three of them at most.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EmoteConfig = require(ReplicatedStorage.Shared.Config.EmoteConfig)
local LocalMeetVenue = require(script.Parent:WaitForChild("LocalMeetVenue"))
local MeetFigures = require(script.Parent:WaitForChild("MeetFigures"))

local MedalWatchers = {}

-- Where they stand, from the middle of the podium on the floor: this far along the line of lifters, and this far
-- behind it (toward the platforms). In a row with room between them: two in the gap between two platforms, the third on
-- the edge of the next one (Z: how high that is). They come once everyone stands in the line, as the camera cuts.
local SPOTS = { Vector3.new(21.5, 5.4, 0), Vector3.new(25.9, 5.8, 0), Vector3.new(30.5, 6.6, 0.6) }
local SPOTTER_TAG = "MeetSpotter"
local CLAP = "ChalkClap"

local function clapId(): string?
	for _, emote in ipairs(EmoteConfig.List) do
		if emote.id == CLAP then
			return emote.animationId
		end
	end
	return nil
end

-- Stands them there for the podium whose gold block's top is `gold` (facing the crowd). Returns how to send them away.
function MedalWatchers.stand(platforms: { LocalMeetVenue.Platform }, gold: CFrame, floorY: number): () -> ()
	local crowd = Vector3.new(gold.LookVector.X, 0, gold.LookVector.Z).Unit
	local along = -Vector3.new(gold.RightVector.X, 0, gold.RightVector.Z).Unit
	local middle = Vector3.new(gold.Position.X, floorY, gold.Position.Z)
	local standing: { Model } = {}
	local animation = Instance.new("Animation")
	animation.AnimationId = clapId() or ""
	for _, platform in ipairs(platforms) do
		for _, spotter in ipairs(platform.spotters) do
			local spot = SPOTS[#standing + 1]
			if spot == nil then
				break
			end
			local at = middle + along * spot.X - crowd * spot.Y + Vector3.yAxis * spot.Z
			-- (the client moves tagged spotters after the bar: not these any more)
			CollectionService:RemoveTag(spotter, SPOTTER_TAG)
			spotter.Parent = platform.staff
			MeetFigures.moveSpotter(spotter, at, middle + along * 6)
			table.insert(standing, spotter)
			local humanoid = spotter:FindFirstChildOfClass("Humanoid")
			local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
			if animator and animation.AnimationId ~= "" then
				local ok, track = pcall(function()
					return (animator :: Animator):LoadAnimation(animation)
				end)
				if ok and track then
					track.Looped = true
					track.Priority = Enum.AnimationPriority.Action
					-- (not all three in step)
					task.delay((#standing - 1) * 0.35, function()
						if spotter.Parent then
							track:Play(0.2)
						end
					end)
				end
			end
		end
	end
	return function()
		for _, spotter in ipairs(standing) do
			spotter.Parent = nil
		end
		animation:Destroy()
	end
end

return MedalWatchers
