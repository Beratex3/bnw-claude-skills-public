---
name: yuno-editor
description: "Drive the user's Roblox Studio plugin Yuno Editor (CoreGui bridge, 45 functions) from Studio MCP execute_luau: building ops, stairs/redupe/archimedes generators, brush/details scatter, textures, water, particle presets, and BNW tools (securityScan, stampSignatures, cleanModels, audit, gameIdsCheck, migration). Use for any Studio building, VFX preset, place security scan or signature stamping instead of hand-written geometry code."
---

# Yuno Editor (user's Studio plugin)

Installed plugin: `%LOCALAPPDATA%\Roblox\Plugins\YunoEditor.rbxm` (API 1.0.0 until the user installs `tools/yuno_editor/build/YunoEditor_v1.1.0.rbxm` per `build/INSTALL.md`; check with `Y.ping()` — v1.1.0 functions error on 1.0.0). Extracted source (only copy — original repo is gone): `<BNW proje klasörü>\tools\yuno_editor\src\`. Full API: [references/api-full.md](references/api-full.md). Adding functions / rebuilding: [references/architecture.md](references/architecture.md).

## Before any call
1. Studio ownership: `%USERPROFILE%\studio_handoff.txt` must name your account (KARDES1/HESAP1) — `USER` means read-only; no `%USERPROFILE%\studio_play.lock` held by someone else. Edit mode only (stop playtest first).
2. Call through Studio MCP `execute_luau` (datamodel Edit):
```lua
local Y = require(game:GetService("CoreGui"):WaitForChild("YunoEditor", 5))
return Y.ping()  -- "1.0.0"; missing CoreGui.YunoEditor = plugin not loaded → user restarts Studio
```
3. `targets`: nil = current Selection, an Instance, or a list. Options must be plain tables (no functions, no mixed keys).
4. Most mutating calls are one undo step "Yuno: <name>"; errors roll back and re-raise. Read-only calls (details, audit, securityScan, gameIdsCheck, migrationInventory, dry-run migrationApply, particles list/open/emit, select, ping, help) record nothing.
5. `execute_luau` returns only the first value → return one string (`string.format`/`table.concat`) with counts/paths as evidence.
6. Test away from the map (Folder `Workspace._YunoTest` at (5000,0,5000)), read back, delete it. Never build west of x=602 in Tokyo (user test area). Don't touch user objects in Workspace without asking.

## Which function for which job
| Job | Call |
|---|---|
| Move/rotate/resize/paint/material/anchor/collide/weld/group/duplicate/delete | `Y.move(t, Vector3)`, `Y.rotate(t,"Y",90)`, `Y.resize(p,"Top",3)`, `Y.paint`, `Y.material`, `Y.set(t,"CastShadow",false)` … |
| Close gaps / align | `Y.gapFill(a,b)`, `Y.resizeAlign(wall,"Right",pillar,{mode="outer"})`, `Y.matchTop(t,ref)`, `Y.snapFlush(t,ref,"Top")` |
| Stairs (metro: 16–20 studs wide, no turnstiles) | `Y.stairs({from=v1,to=v2,width=18,railing=true})`, spiral `{type="spiral",position=v,count=24}` |
| Arrays / rings | `Y.redupe(p,{count=20})`, `{mode="circular",count=11,radius=20}`, `{mode="grid",grid=Vector3.new(4,1,4)}`, `Y.archimedes(seg,{angle=15,axis="Y"})` |
| Scatter props | `Y.brush({position=v,assets={tree},radius=20,density=12,spacing=6})`, `Y.placeDetail(...)`, `Y.erase` |
| Textures / water / paving | `Y.texture(parts,{texture=<IMAGE id, not decal id>,studsPerTile=4})`, `Y.toWater(parts)`, `Y.paving(t,{variant="BNW_SidewalkPaver"})` |
| Particles | `Y.particles("list")`, `("apply",name,part)`, `("emit",part,30)` — see traps |
| **CLAUDE.md §6 security scan** of inserted models / whole place | `Y.securityScan("place")` → review → `Y.deleteFlagged(scope,"high")` (user prefers Destroy over quarantine; tell the user) |
| **Signature rule** (`-- Scripted By 13xBlister Discord Acc:Berqt1`) | `Y.stampSignatures(scope)` after writing scripts; keep other authors' license notes |
| Clean a Toolbox/Creator Store model | `Y.cleanModels(model,{scripts=true,remotes=true,…})` after securityScan |
| Place hygiene (Backup_* folders, unanchored, fallen parts) | `Y.audit({minY=-50})` — report, don't delete without asking |
| Migration to group | `Y.gameIdsCheck()`, `Y.migrationInventory()`, `Y.migrationApply(data,{dryRun=true})` first; pairs with `tools/migrate/` (port 34874) |
| Appearance copy rig→rig | `Y.transferAppearance(src,dst)` |
| **v1.1.0** Check the fighter rig (52 mixamorig bones, Humanoid/Animator/HRP, RigKind, height, unsigned scripts) | `Y.rigCheck()` (default `ReplicatedStorage.CharacterRig.BNWFighterYBot`) → `{ok, problems, warnings, stats}` |
| **v1.1.0** List scripts missing the signature line (read-only) | `Y.signatureAudit("place")` → then `Y.stampSignatures(scope)` |
| **v1.1.0** Will particles work? (VfxCodec / YunoLibrary / Rojo wipe) | `Y.vfxCodecCheck()` before any `particles` call |
| **v1.1.0** Import one FBX rig — **agents NEVER call `importFbx`; only the user, per file, never during a ban/warning period; export texture-less (flat colour) from Blender first** (user picks + confirms; meshes get uploaded to the account → ONE safe file only, never bulk) | `Y.importFbx({confirm=true, r15=true})`; fallback File > Import 3D then `Y.placeImported(model,{expectedHeight=6, fixScale=true})` (moves to test area, detects cm-scale ~100×) |

## Traps
- (1.0.0 only; fixed in 1.1.0 — returns `(names, libraryError)`) `particles("list")` hangs forever if `ServerStorage.YunoLibrary` exists but `ReplicatedStorage.Shared.VfxCodec` doesn't; `particles("apply")` needs VfxCodec and swallows errors (returns empty list). In BNW, Rojo owns and wipes `ReplicatedStorage.Shared` → check `ReplicatedStorage.Shared:FindFirstChild("VfxCodec")` before any particles call. Prefer Roblox's own particle textures; **never upload** VFX images (CLAUDE.md §2: no blood/gore, no bulk uploads).
- `texture` does not resolve decal ids. `Y.VERSION`/`Y.FUNCTIONS` can't be read from the client module — use `Y.ping()`/`Y.help()`.
- The plugin polls `http://127.0.0.1:34873` (Yuno HTTP bridge, `tools/vfx_bridge.py`) — don't run another server on 34873; the kardeş bus uses 47321.

## Extending the plugin (only when the user asks, Studio closed or plugin reload planned)
Add `Api.newName = function(...) return record("Name", Module.fn, ...) end` in `src/YunoEditor/Core/Build/Api.ModuleScript.luau` (+ a line in `Api.FUNCTIONS` for help); rebuild the .rbxm with Lune (`lune.exe` on PATH, 0.11.1) per architecture.md into a NEW file, back up the installed .rbxm first, then the user restarts Studio. Signature line on every edited script.

> BNW pipeline: step 5 of the skill map at the end of `../roblox-luau-core/SKILL.md`. Connection/playtest loop: `roblox-agent-studio`; layout/scale rules: `roblox-building`.
