# Video study: "Make the most REALISTIC Roblox games with AI" (YorusDevs, fE1D4aqGnn4, 11:43, 2026-11-27)

**Coverage:** every second 0:00-11:43 gridded at 1 frame per second (16 per sheet, 45 sheets, no gaps; 11:26-11:27.5
re-gridded at 0.5 s), watched in the built-in browser, muted; the full English auto-transcript (100 segments) read
alongside (read in full in the browser). On-screen "TELL YOUR AI" boxes read from the frames where the voice was unclear.

**What it is:** a Tokyo street map (Claude-made in Blender, 368 pieces, 270k triangles) taken from "plain import" to
photo-real in 27 numbered steps, each one switch. Before (0:17-0:24, 11:16): flat grey ground, bright midday blue sky,
no shadows, "giving 2008". After (0:25-0:31, 11:18): low golden sun, long crisp shadows, rough wet asphalt, warm haze,
painted cloud sky, dust in the air. Our campus picture (step 1) is the "before" shot almost exactly.

## The 27 steps, with the Roblox setting and what it means for our campus

| # | Time | Step | What / why (video) | Our campus |
|---|---|---|---|---|
| 1 | 0:46 | Render fidelity | Far big meshes get simplified (road paint thinned, sky shows through). RenderFidelity = Precise on map meshes. | Precise on big ground meshes (Blender ground/paths). |
| 2 | 1:04 | Color maps | The picture on a surface; without it every wall is one flat colour. Via SurfaceAppearance / MaterialVariant. | Done for gym/lobby/ground; every new piece textured. |
| 3 | 1:22 | Normal maps | Fake bumps (tile edges, joints) so flat walls stop looking like plastic. | All our variants have them. |
| 4 | 1:40 | Roughness + metalness | How shiny / if metal. "Nothing happens" until step 5. | Ours have roughness; metal on lamps/rails. |
| 5 | 1:57 | Environment light | EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1 (Roblox has them at 0): surfaces reflect and take the sky's colour. | GLOBAL Lighting change: test inside gym + venues. |
| 6 | 2:36 | Real scans | CC0 photo scans (ambientCG, Poly Haven): dirt, cracks, variation sell it. (Megascans: licence clash when uploaded, asset privacy.) | Use real scans for paths/plaza/grass, not clean flat ones. |
| 7 | 3:03 | A rougher road | Scan shrunk 8x to tile = bumps average out flat; rebuild the normal from the height map at the used size. | Check our ground normals at tile size. |
| 8 | 3:24 | Golden sun | No date: ClockTime + GeographicLatitude. Low sun = warm light, long shadows. Frame 3:37: ClockTime 13, Latitude -42.5, "sun 24 degrees up". | GLOBAL. Low warm sun. |
| 9 | 3:57 | Your own sky | Default sky stays midday blue, light comes off the sky so a golden sun looks cold. A custom Sky: warm gradient, or a 360 golden-hour panorama cut into 6 faces with the sun where the real sun is. Best: "golden cumulus", "after rain". Roblox 3D Clouds OFF under a painted sky (4:41). | Custom skybox (6 faces), clouds off. Needs images (upload). |
| 10 | 4:48 | Atmosphere | Haze thicker with distance, sunset colour: far things fade, the place feels huge. | Atmosphere in warm colour. |
| 11 | 5:03 | A skyline | Streets ending in empty sky kill scale: far buildings out in the haze. | Far skyline/treeline ring past the campus edge. |
| 12 | 5:19 | Sharper shadows | Default blurry; real sun shadows crisp. Frame 5:31 "Set ShadowSoftness to 0.2". | ShadowSoftness 0.2 (GLOBAL). |
| 13 | 5:32 | Light parts | No bounce light, shade goes black: soft invisible lights in shaded areas, no shadows. | Soft fill lights in shaded spots (under trees, building fronts). |
| 14 | 5:53 | Contact shadows | Darker where walls meet ground; Roblox doesn't: bake ambient occlusion in Blender from the whole map, lay it on the ground. | AO strips/decals at building feet (Blender bake). |
| - | 6:10 | Realistic vs Soft | "Outside almost the same." Seasons by latitude (summer/winter). | Keep style; latitude choice. |
| 15 | 6:37 | Rounded edges | No razor corners; bevel every hard edge 2.5 cm in Blender so edges catch the light. | Bevel all new Blender props (~0.11 stud). |
| 16 | 6:59 | Grime | Clean = fake: dirt at wall feet, rain streaks, patches, manholes, oil, worn paint (keep it light). | Light grime at the feet of walls, worn path edges. |
| 17 | 7:25 | Every building its own shade | One material on every building = one grey block; vary shade per building. | Each campus building its own tint. |
| 18 | 7:41 | Trees | Blobs -> crowns of leaf cards (little leaf pictures) around the blob. | Trees with leaf-card crowns (kit tree tool + leaf texture). |
| 19 | 7:57 | Street furniture | "The biggest one": empty streets look like a model. Rails, poles with wires, lamps, signals, vending machines in Blender at real size; a script reads the ground and places them, each with a soft little shadow; gaps at crossings. (First try put every rail in twice: check duplicates.) | Lamps, benches, bins, bollards, rails, bike racks, planters, signs along every path; soft shadow under each. |
| 20 | 8:36 | Wet floor | Wet asphalt mirrors sky and lights; puddles in dips, water in joints. | Optional: damp sheen on plaza; maybe skip (sunny campus). |
| 21 | 8:51 | A bit of gloss | Damp walls and smooth metal reflect a little more. | Slightly lower roughness on walls/metal. |
| 22 | 9:04 | The glass | Very reflective glass looks wrong (Roblox only reflects the sky): darker, glossier, still see-through. | Check gym glass fronts. |
| 23 | 9:29 | Glowing signs + lights | Neon doesn't light the street: real lights in front of big screens; glow at 55% or they blow out. | Stage screen + signs: lights in front, 55%. |
| 24 | 9:49 | Camera effects | Bloom, then sun rays, then a light colour grade. | Tune existing Bloom/SunRays + add ColorCorrection. |
| 25 | 10:08 | Depth of field | Focus on what the camera looks at, no blur up close; high graphics only. | Existing DOF: check it doesn't blur close. |
| 26 | 10:24 | Wind + dust | Dust floating in the sunlight sells depth. | Light dust particles in the plaza (low VFX setting respects it). |
| 27 | 10:36 | The edit | No motion blur/grain in Roblox: in the video edit; sounds from code (city hum, cars, walk signal); rain one switch. | Ambient outdoor sound bed (ElevenLabs per project rule). |

**Roblox can't (10:53):** reflect anything but the sky; real volumetric light (dust + sun rays fake it); bounce light
and contact shadows (light parts + the bake fake those); textures above 1024 px.

## What it says about OUR map (the user's complaint)
- The step-1 campus = the video's "plain import": midday blue sky, flat ground, nothing between the player and the
  horizon. The fixes that matter most for "want to step outside": the golden sun + own sky + atmosphere + crisp
  shadows (steps 8-12), street furniture (19, "the biggest one"), trees (18), a far skyline/treeline so no view
  ends in empty sky (11), real scans (6) and contact shadows/grime (14, 16).
- The ChatGPT layout already shows those: tree clusters everywhere, lamps, benches, planting beds, paths with edges,
  buildings framed by greenery, a plaza with stalls and a stage.


## Second reference (2026-12-02): "Ken Release Teaser" (Mikami, x_gcuRLfIVw, 0:43) + the user's screenshots of that game

**Coverage:** every second 0:00-0:43 gridded at 1 frame per second (8 sheets) in the built-in browser at 1080p,
muted; 16 frames re-taken full size (0.2-29.6 s). About half the teaser is combat/UI (7-9 s, 14-19 s, 23-27 s,
30-40 s); the map shots are 0-6 s, 9-14 s, 19-23 s, 27-30 s. Plus the user's 7 screenshots (beach at night, pergola
promenade, paved lamp path, pier, neon towers). Inspiration only: nothing of that game is copied.

What makes it look smooth, clean and pleasing:
- **Clean massing:** simple blocks and round towers with strong horizontal floor bands, big glass grids, rounded
  corners, white/cream walls; little texture noise. Thin lit edge lines on the bands (warm by day, coloured at night).
- **The map never ends:** the city sits on the coast, beach and sea all round to the horizon; streets and park
  paths end at the water (20.2 s). Edges have a promenade, palms, lamps, picnic tables under pergolas with string
  lights, a pier with buildings on stilts.
- **Streets read at a glance:** dark asphalt, white lane lines and hatched crossings, raised kerbed sidewalks with
  rounded corners, green planted strips, palms in rows, lamps at a steady rhythm, traffic lights at junctions.
- **Paths lead the eye:** one straight paved path with darker edging, lawn both sides, lamps along it, the sea at its
  end; paved promenade with modern pole lamps and mulch beds.
- **Luxury gym front (9.3-11.2 s):** a big smooth concrete feature wall with lit letters, raised entrance on wide
  low steps, palms in planters; inside warm wood, concrete, hidden cove light, a glowing ring ceiling light, white sofas.
- **Light:** warm low sun and haze by day; at night lit windows, lit bands, string lights, warm lamp pools.
Used in: Campus Master Plan v2 (D:\ClaudeScratch\campus\v2\Campus_Master_Plan_v2.png).
