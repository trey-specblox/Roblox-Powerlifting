# Builds the generated bodies with the approved rigid-piece arms (2026-12-04) from art/blender/GeneratedBodies_02.blend.
# Writes NEW files only (never overwrites the older blends):
#   1. art/blender/GeneratedBodies_02_Thick.blend        slim builds' shoulders thickened  (gen_body_thicken_02.py)
#   2. art/blender/GeneratedBodies_02_ThickRigged.blend  rigged                            (build_cartoon_rig_05.py + gen_body_builds_02.py)
#   3. art/blender/GeneratedBodies_02_Jointed.blend      rigid arms, joints inside        (gen_body_joints_02.py)
#   4. the same file, the resting arms straightened at the elbow                          (gen_body_straighten_02.py)
# Then check with art/scripts/check_models.py and art/scripts/anim_qa.py on the Jointed file.
#   powershell -File art/scripts/build_generated_bodies_02_joints.ps1
# -Tag "_Champ" reads GeneratedBodies_02_Champ.blend (+ _specs.json) and writes GeneratedBodies_02_Champ_Thick.blend etc.
# (the experimental Champion build, 2026-12-04: the approved files stay untouched until the user approves it).
param([string]$Blender = "D:\blender-5.4.0-alpha+main.a7d5c84e251a-windows.amd64-release\blender.exe", [string]$Tag = "")
$root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$s = Join-Path $root "art\scripts"; $b = Join-Path $root "art\blender"
$src = Join-Path $b "GeneratedBodies_02$Tag.blend"
$thick = Join-Path $b "GeneratedBodies_02${Tag}_Thick.blend"
$rigged = Join-Path $b "GeneratedBodies_02${Tag}_ThickRigged.blend"
$jointed = Join-Path $b "GeneratedBodies_02${Tag}_Jointed.blend"
$env:GEN02_SPECS = Join-Path $b "GeneratedBodies_02${Tag}_specs.json"
$jointsJson = Join-Path $b "GeneratedBodies_02${Tag}_joints.json"   # (written by build_generated_bodies_02.py)

Write-Host "1/4 thickening the slim shoulders"
& $Blender -b $src --python (Join-Path $s "gen_body_thicken_02.py") -- $jointsJson $thick 2>&1 | Select-String "Error|Traceback|saved|Saved"
if (-not (Test-Path $thick)) { Write-Host "FAILED: no $thick"; exit 1 }

Write-Host "2/4 rigging"
$env:BODY05_BUILDS = Join-Path $s "gen_body_builds_02.py"; $env:RIG05_OUT = $rigged
& $Blender -b $thick --python (Join-Path $s "build_cartoon_rig_05.py") 2>&1 | Select-String "Error|Traceback|saved|Saved"
Remove-Item env:RIG05_OUT
if (-not (Test-Path $rigged)) { Write-Host "FAILED: no $rigged"; exit 1 }

Write-Host "3/4 rigid arms with the joints inside"
& $Blender -b $rigged --python (Join-Path $s "gen_body_joints_02.py") -- $jointed 2>&1 | Select-String "Error|Traceback|\[Ball\] saved"
if (-not (Test-Path $jointed)) { Write-Host "FAILED: no $jointed"; exit 1 }

Write-Host "4/4 straightening the resting arms at the elbow"
& $Blender -b $jointed --python (Join-Path $s "gen_body_straighten_02.py") -- $jointed 2>&1 | Select-String "Error|Traceback|\[Straighten\] saved"
Write-Host "done: $jointed"
