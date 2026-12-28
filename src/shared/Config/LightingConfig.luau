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

	2026-12-07: THE USER'S OWN SKY AND SETTINGS. The user changed the sky and some settings in Studio by hand (Edit
	mode), and Play kept putting the old values back over them. The values below were read from the place's Lighting in
	Studio (execute_luau, 2026-12-07) and copied here exactly, so code and the place agree. The user's grade is the
	place's own effect "ColorCorrection" (the old "CampusGrade" is no longer made). The 2026-12-02 values are kept in
	LightingConfig.Previous for going back.

	2026-12-08, DIMMED (user, with a picture of the rack hall: "can we dim some lighting? the light is extremely
	bright"). Measured in a Studio play test from that view: the white glow round the lifter, the bar, the racks and
	the plates was the bloom (gone at Bloom.Intensity 0, unchanged by the haze), fed by a very bright indoor ambient
	and the hall's light bars. Three changes, the smallest that cleared it without touching the outdoor look
	(Brightness, ExposureCompensation, OutdoorAmbient, the sky and the grade stay the user's): Bloom.Intensity 1 ->
	0.2, Ambient x0.7 (the same purple hue: was 0.882353, 0.666667, 0.941176), and the hall's light bars 1.5 -> 1.1
	(StarterGymConfig.HallLightBrightness).

	2026-12-15, BLOOM OFF (user, with a picture of their white-skinned lifter in the rack hall: "i thought we updated
	the lights why is it still so bright and glowy"). A near-white skin (248, 248, 248) lit by the sun and the indoor
	ambient is far past any bloom threshold: at Intensity 0.2 it still glowed, and thresholds 2.5 and 3 changed
	nothing; only Intensity 0 cleared it (and the muscles read again). The rest of the hall looked the same either way.

	2026-12-28, THE NEW LOOK (user, on before/after pictures of the plaza and the rack hall: "New look"; asked for colour
	grading, reflections and light shafts): less purple in the indoor and outdoor ambient, clearer colours
	instead of the washed-out grade, more reflection on floors and metal, softer and wider sun rays, and soft sunbeams
	under the hall's roof windows (LightingConfig.Sunbeams, made by StarterGymBuilder). BLOOM STAYS 0 (2026-12-15).
	The values before it are in LightingConfig.BeforeNewLook, for going back.

	Each value is the Lighting property (or the effect's) of the same name. Scenes that change the light for a
	while (StateArenaLights, NationalsHallLights, the cinemas) save these values and put them back.
]]

local LightingConfig = {}

-- The user's values (read from Studio's Lighting, 2026-12-07), with the new look's ambient and reflections (2026-12-28).
LightingConfig.Lighting = {
	ClockTime = 14,
	GeographicLatitude = 0,
	Brightness = 2,
	ExposureCompensation = 0,
	Ambient = Color3.fromRGB(128, 116, 132),
	OutdoorAmbient = Color3.fromRGB(104, 92, 112),
	ColorShift_Top = Color3.new(0.921569, 0.882353, 0.635294),
	ColorShift_Bottom = Color3.new(0, 0, 0),
	EnvironmentDiffuseScale = 1,
	EnvironmentSpecularScale = 0.65,
	ShadowSoftness = 0.2,
	GlobalShadows = true,
	FogColor = Color3.new(0.752941, 0.752941, 0.752941),
	FogStart = 0,
	FogEnd = 100000,
}

-- Lighting settings a script may not be allowed to set in a live game; tried one by one, skipped if refused.
LightingConfig.LightingOptional = {
	LightingStyle = Enum.LightingStyle.Soft,
	PrioritizeLightingQuality = true,
}

LightingConfig.Bloom = {
	Enabled = true,
	Intensity = 0, -- (0.2 until 2026-12-15: white skin still glowed, see the header)
	Size = 24,
	Threshold = 2,
}

LightingConfig.Atmosphere = {
	Density = 0.3,
	Offset = 0.25,
	Color = Color3.new(0.780392, 0.780392, 0.780392),
	Decay = Color3.new(0.415686, 0.439216, 0.490196),
	Glare = 0,
	Haze = 0,
}

LightingConfig.SunRays = {
	Enabled = true,
	Intensity = 0.05,
	Spread = 0.6,
}

-- The user's grade: the place's own effect called "ColorCorrection".
LightingConfig.ColorCorrection = {
	Name = "ColorCorrection",
	Enabled = true,
	Brightness = -0.06, -- (0 with contrast 0.08 burnt out white skin in the hall's sunny spots: a third of it pure white)
	Contrast = 0,
	Saturation = 0.08,
	TintColor = Color3.fromRGB(255, 250, 244),
}

-- Soft sunbeams under each of the rack hall's roof windows: `Layers` wide, faint beams over each other along the sun's
-- own direction, fading out before the floor. They hang on the window, so they load and unload with it.
LightingConfig.Sunbeams = {
	Enabled = true,
	Layers = 8, -- (4 showed as hard stripes)
	Drop = 36, -- how far down they reach (studs)
	TopWidth = { 2, 19 }, -- the narrowest and the widest layer, at the window
	BottomWidth = { 3, 30 },
	Transparency = 0.958, -- of one layer at the window
	Color = Color3.fromRGB(255, 236, 200),
}

-- The look until 2026-12-28 (the user's own values of 2026-12-07, dimmed 2026-12-08), for going back.
LightingConfig.BeforeNewLook = {
	Lighting = {
		Ambient = Color3.new(0.617647, 0.466667, 0.658824),
		OutdoorAmbient = Color3.new(0.376471, 0.298039, 0.419608),
		EnvironmentSpecularScale = 0.3,
	},
	SunRays = { Intensity = 0.01, Spread = 0.1 },
	ColorCorrection = { Brightness = -0.05, Contrast = -0.1, Saturation = -0.2, TintColor = Color3.new(1, 1, 1) },
}

-- The user's sky (2026-12-07).
LightingConfig.Sky = {
	SkyboxBk = "rbxassetid://13107325341",
	SkyboxDn = "rbxassetid://13107329809",
	SkyboxFt = "rbxassetid://13107334845",
	SkyboxLf = "rbxassetid://13107337703",
	SkyboxRt = "rbxassetid://13107340396",
	SkyboxUp = "rbxassetid://13107344387",
	StarCount = 3000,
	SunAngularSize = 21,
	MoonAngularSize = 11,
	SunTextureId = "rbxasset://sky/sun.jpg",
	MoonTextureId = "rbxasset://sky/moon.jpg",
} :: { [string]: any }?

--[[
	The 2026-12-02 campus look (before the user's own sky), for going back: Poly Haven evening_road_01_puresky (CC0),
	cut by art/scripts/make_skybox.py and turned so its painted sun is where the light comes from; Roblox's sun and
	moon hidden; grade "CampusGrade".
]]
LightingConfig.Previous = {
	Lighting = {
		ClockTime = 17.18, GeographicLatitude = -12, Brightness = 2.4, ExposureCompensation = -0.1,
		Ambient = Color3.fromRGB(84, 80, 78), OutdoorAmbient = Color3.fromRGB(128, 112, 100),
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.2, GlobalShadows = true,
	},
	Bloom = { Intensity = 0.3, Size = 18, Threshold = 2.5 },
	Atmosphere = { Density = 0.3, Offset = 0.12, Color = Color3.fromRGB(230, 196, 160),
		Decay = Color3.fromRGB(150, 110, 90), Glare = 0.35, Haze = 1.4 },
	SunRays = { Intensity = 0.06, Spread = 0.5 },
	ColorCorrection = { Name = "CampusGrade", Brightness = 0, Contrast = 0.08, Saturation = 0.06,
		TintColor = Color3.fromRGB(255, 245, 232) },
	Sky = {
		SkyboxFt = "rbxassetid://113138911751356", SkyboxBk = "rbxassetid://129777693776272",
		SkyboxLf = "rbxassetid://89369142194128", SkyboxRt = "rbxassetid://88950351766642",
		SkyboxUp = "rbxassetid://118871196601036", SkyboxDn = "rbxassetid://87869336461194",
		CelestialBodiesShown = false, StarCount = 0,
	},
}

return LightingConfig
