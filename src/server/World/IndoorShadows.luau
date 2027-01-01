--!strict
--[[
	IndoorShadows (2027-01-01, user: "optimize the game more"): what stands under a roof casts no sun shadow.

	The sun never reaches the racks, the lockers or the community centre's furniture, so their shadows were never seen, but
	each of those ~1,000 pieces was drawn a second time for them: about 200 of the gym's 1,400 draw calls. Pictures with and
	without are the same. Walls, roofs, doors and everything outdoors keep their shadows, and so do people.
]]

local Workspace = game:GetService("Workspace")

local IndoorShadows = {}

-- Everything in these (paths under Workspace).
local PLACES = {
	{ "GymRacks" },
	{ "CommunityCentre", "Furniture" },
	{ "StarterGym", "Reception" },
	{ "StarterGym", "Props", "Lockers" },
	{ "StarterGym", "Props", "TrainingZone" },
	{ "StarterGym", "Props", "StaffRoom" },
	{ "StarterGym", "Props", "Cardio" },
}

local function off(part: Instance)
	if part:IsA("BasePart") and part.CastShadow then
		part.CastShadow = false
	end
end

-- The world is built over a server's first seconds: each place is waited for.
local WAIT_SECONDS = 60

function IndoorShadows.start()
	for _, path in ipairs(PLACES) do
		task.spawn(function()
			local at: Instance = Workspace
			for _, name in ipairs(path) do
				local found = at:WaitForChild(name, WAIT_SECONDS)
				if found == nil then
					warn("[IndoorShadows] not found: " .. table.concat(path, "/"))
					return
				end
				at = found
			end
			-- (pieces still being built, and what a later service adds: a rack's bar and plates)
			at.DescendantAdded:Connect(off)
			for _, part in ipairs(at:GetDescendants()) do
				off(part)
			end
		end)
	end
end

return IndoorShadows
