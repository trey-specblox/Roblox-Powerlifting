--!strict
--[[
	LightingSetup
	Server / World

	Applies LightingConfig to the Lighting service when the server starts
	(the clients get it by replication). Creates the Bloom, Atmosphere, SunRays,
	colour grade (LightingConfig.ColorCorrection.Name) and Sky if the place does not have them, so the look does not depend on
	the place file. Changes nothing else in Lighting.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LightingConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("LightingConfig"))

local LightingSetup = {}

local function effect(className: string): Instance
	local found = Lighting:FindFirstChildOfClass(className)
	if found then
		return found
	end
	local made = Instance.new(className)
	made.Parent = Lighting
	return made
end

local function apply(target: Instance, values: { [string]: any })
	for property, value in pairs(values) do
		-- (one refused property, e.g. a setting a live server may not change, must not stop the rest)
		local ok, err = pcall(function()
			(target :: any)[property] = value
		end)
		if not ok then
			warn(string.format("[LightingSetup] %s.%s not set: %s", target.Name, property, tostring(err)))
		end
	end
end

-- The campus colour grade by its name (scenes add their own ColorCorrectionEffects for a while; leave those alone).
local function namedEffect(className: string, name: string): Instance
	local found = Lighting:FindFirstChild(name)
	if found and found:IsA(className) then
		return found
	end
	local made = Instance.new(className)
	made.Name = name
	made.Parent = Lighting
	return made
end

function LightingSetup.apply()
	apply(Lighting, LightingConfig.Lighting)
	local optional = (LightingConfig :: any).LightingOptional
	if optional then
		for property, value in pairs(optional) do
			pcall(function()
				(Lighting :: any)[property] = value
			end)
		end
	end
	apply(effect("BloomEffect"), LightingConfig.Bloom)
	apply(effect("Atmosphere"), LightingConfig.Atmosphere)
	apply(effect("SunRaysEffect"), LightingConfig.SunRays)
	apply(namedEffect("ColorCorrectionEffect", LightingConfig.ColorCorrection.Name), LightingConfig.ColorCorrection)
	local sky = LightingConfig.Sky
	if sky then
		apply(effect("Sky"), sky)
	end
end

return LightingSetup
