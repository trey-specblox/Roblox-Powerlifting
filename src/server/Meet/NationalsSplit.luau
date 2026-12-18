--!strict
--[[
	NationalsSplit
	Server / Meet

	Splits one Nationals' signed-up lifters into the Nationals SERVERS it needs (GAME_DESIGN §46, user 2026-12-11:
	"skill-based matchmaking by points, plus region"; NationalsConfig "THE SPLIT"):
		1. lifters are grouped by their REGION (NationalsSplit.regionOf: their country's continent);
		2. a region with fewer than `minimum` lifters can't hold its own Nationals, so the small regions' lifters
		   join one WORLD group; a WORLD group still too small joins the biggest region;
		3. a group bigger than `maximum` is split by GL POINTS into the fewest even servers, strongest together
		   (60 in one region with 40 a server: two servers of 30, the top 30 GL and the next 30);
		4. every group is one Nationals server.
	Pure: no services, no yields (tools/studio can run it on made-up lists).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NationalsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("NationalsConfig"))

local NationalsSplit = {}

-- What the split needs of a lifter on the list.
export type Lifter = { userId: number, gl: number?, region: string? }

-- One Nationals server's lifters: its region's key ("NA" .. or "WORLD"), its label ("NORTH AMERICA") and who.
export type Group = { region: string, label: string, lifters: { Lifter } }

local WORLD = "WORLD"

-- Country code -> region key, from NationalsConfig.Regions.
local regionOfCountry: { [string]: string } = {}
local labelOfRegion: { [string]: string } = { [WORLD] = NationalsConfig.WorldLabel }
for _, region in ipairs(NationalsConfig.Regions) do
	labelOfRegion[region.key] = region.label
	for code in string.gmatch(region.countries, "%u%u") do
		regionOfCountry[code] = region.key
	end
end

-- The region key of a country code ("US" -> "NA"); WORLD when unknown.
function NationalsSplit.regionOf(countryCode: string?): string
	return if countryCode then regionOfCountry[string.upper(countryCode)] or WORLD else WORLD
end

-- A region key's name for signs and messages ("NA" -> "NORTH AMERICA").
function NationalsSplit.labelOf(region: string?): string
	return labelOfRegion[region or WORLD] or NationalsConfig.WorldLabel
end

-- Strongest first (GL points; no points last), then by UserId so the order never changes between runs.
local function byStrength(a: Lifter, b: Lifter): boolean
	local ga, gb = a.gl or -1, b.gl or -1
	if ga ~= gb then
		return ga > gb
	end
	return a.userId < b.userId
end

-- Cuts a strongest-first list into the fewest pieces of at most `maximum`, as even as possible.
local function cut(lifters: { Lifter }, maximum: number): { { Lifter } }
	local pieces = math.max(1, math.ceil(#lifters / maximum))
	local result: { { Lifter } } = {}
	local start = 1
	for piece = 1, pieces do
		-- (the first pieces take the extra one when it doesn't divide evenly)
		local size = math.floor(#lifters / pieces) + (if piece <= #lifters % pieces then 1 else 0)
		table.insert(result, table.move(lifters, start, start + size - 1, 1, {}))
		start += size
	end
	return result
end

--[[
	The Nationals servers for `lifters`: at most `maximum` a server, each region's (or WORLD's) needing at least `minimum`.
	Everyone in `lifters` ends up in exactly one group. An empty list gives no groups.
]]
function NationalsSplit.split(lifters: { Lifter }, maximum: number, minimum: number): { Group }
	local byRegion: { [string]: { Lifter } } = {}
	local order: { string } = {}
	for _, lifter in ipairs(lifters) do
		local region = if lifter.region and labelOfRegion[lifter.region] then lifter.region else WORLD
		if byRegion[region] == nil then
			byRegion[region] = {}
			table.insert(order, region)
		end
		table.insert(byRegion[region], lifter)
	end
	-- the small regions into WORLD
	local world: { Lifter } = byRegion[WORLD] or {}
	local big: { string } = {}
	for _, region in ipairs(order) do
		if region ~= WORLD then
			if #byRegion[region] < minimum then
				table.move(byRegion[region], 1, #byRegion[region], #world + 1, world)
			else
				table.insert(big, region)
			end
		end
	end
	table.sort(big, function(a, b)
		return if #byRegion[a] ~= #byRegion[b] then #byRegion[a] > #byRegion[b] else a < b
	end)
	-- a WORLD group still too small joins the biggest region (if there is one)
	if #world > 0 and #world < minimum and #big > 0 then
		local into = byRegion[big[1]]
		table.move(world, 1, #world, #into + 1, into)
		world = {}
	end
	local groups: { Group } = {}
	local function add(region: string, members: { Lifter })
		table.sort(members, byStrength)
		for _, piece in ipairs(cut(members, maximum)) do
			table.insert(groups, { region = region, label = NationalsSplit.labelOf(region), lifters = piece })
		end
	end
	for _, region in ipairs(big) do
		add(region, byRegion[region])
	end
	if #world > 0 then
		add(WORLD, world)
	end
	return groups
end

return NationalsSplit
