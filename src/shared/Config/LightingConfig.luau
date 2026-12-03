--!strict
--[[
	LightingConfig
	Shared / Config

	The game's overall lighting, applied by the server at start
	(src/server/World/LightingSetup.luau) so it lives in Git instead of only
	in the place file (user, 2026-10-31: "its so bright and glary").

	2026-12-02, the campus redo (user: "The video also tells you tricks on lighting, and shadows to make the game
	more clean"; References/Realistic Map Study.md): a warm late-afternoon sun low enough for long shadows (video
	step 8), the sky lighting and reflecting on every surface (step 5: EnvironmentDiffuseScale and
	EnvironmentSpecularScale 1), a warm distance haze (step 10), crisp shadows (step 12: ShadowSoftness 0.2),
	bloom, sun rays and a light colour grade (step 24), and our own sky (step 9; LightingConfig.Sky, its faces
	made by art/scripts/make_skybox.py from a CC0 Poly Haven panorama, the sun turned to where the light comes
	from) with Roblox's own sun and moon discs hidden (the painted sun is the sun).
	Still not glary (2026-10-31): exposure a little under 0, bloom only on the brightest things.

	Before 2026-12-02: ClockTime 14 (the place file), latitude 0, Brightness 1.6, ExposureCompensation -0.25,
	Ambient 0.33, OutdoorAmbient 0.42, EnvironmentSpecularScale 0.25, Bloom 0.3/14/2.6, Atmosphere Density 0.18.

	Each value is the Lighting property (or the effect's) of the same name. Scenes that change the light for a
	while (StateArenaLights, NationalsHallLights, the cinemas) save these values and put them back.
]]

local LightingConfig = {}

LightingConfig.Lighting = {
	ClockTime = 17.18,
	GeographicLatitude = -12, -- with ClockTime: the sun 10 degrees up from the west-south-west, as in the sky's picture
	Brightness = 2.4,
	ExposureCompensation = -0.1,
	Ambient = Color3.fromRGB(84, 80, 78), -- the shade indoors: a touch warm, never black
	OutdoorAmbient = Color3.fromRGB(128, 112, 100), -- the shade outside, warm like the evening sky
	EnvironmentDiffuseScale = 1,
	EnvironmentSpecularScale = 1,
	ShadowSoftness = 0.2,
	GlobalShadows = true,
}

-- The glow round bright things: only the lamps, screens and the sun.
LightingConfig.Bloom = {
	Intensity = 0.3,
	Size = 18,
	Threshold = 2.5, -- (2.2 made W Chews' chandelier glow too much, Studio 2026-12-02)
}

-- A warm haze that thickens with distance: far things fade and the campus feels big.
LightingConfig.Atmosphere = {
	Density = 0.3,
	Offset = 0.12,
	Color = Color3.fromRGB(230, 196, 160),
	Decay = Color3.fromRGB(150, 110, 90),
	Glare = 0.35,
	Haze = 1.4,
}

-- The beams coming off the sun: faint.
LightingConfig.SunRays = {
	Intensity = 0.06,
	Spread = 0.5,
}

-- A light film grade: a bit more contrast, a touch warm.
LightingConfig.ColorCorrection = {
	Name = "CampusGrade",
	Brightness = 0,
	Contrast = 0.08,
	Saturation = 0.06,
	TintColor = Color3.fromRGB(255, 245, 232),
}

--[[
	Our own sky: Poly Haven evening_road_01_puresky (CC0), cut by art/scripts/make_skybox.py and turned so its painted
	sun (9.9 degrees up) is where the light comes from (ClockTime 17.18 at latitude -12). Roblox draws sky faces
	mirrored left-right and turns the top one (tested in Studio 2026-12-02): the four sides are uploaded mirrored
	(Sky_EveningRoad_*_M), the top as made turned 90 degrees clockwise (Sky_EveningRoad_Up_rot270), the bottom one plain
	colour (hidden by the ground). Roblox's own sun and moon discs are hidden: the painted sun is the sun.
]]
LightingConfig.Sky = {
	SkyboxFt = "rbxassetid://113138911751356",
	SkyboxBk = "rbxassetid://129777693776272",
	SkyboxLf = "rbxassetid://89369142194128",
	SkyboxRt = "rbxassetid://88950351766642",
	SkyboxUp = "rbxassetid://118871196601036",
	SkyboxDn = "rbxassetid://87869336461194",
	CelestialBodiesShown = false,
	StarCount = 0,
} :: { [string]: any }?

return LightingConfig
