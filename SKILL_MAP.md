## BNW skill map (all skills work as one pipeline)

Project rules always win: `CLAUDE.md` of the BNW repo (signature line, save_place, camera Fixed, no uploads of risky content, Rojo limits) and the shared Studio/Blender files `%USERPROFILE%\studio_handoff.txt` + `%USERPROFILE%\studio_play.lock` — check both before any Studio or Blender MCP write.

| Step | Skill | Hand-off to next step |
|---|---|---|
| 1. Source clips/mesh | Mixamo FBX (7.7; Y Bot mesh from `references/mixamo/movement/running_jump.fbx`) | `blender-core` |
| 2. Blender work (live MCP or headless) | `blender-core` → `blender-animation` (retarget, bake, root motion), `blender-character-rigging` (R15/YBot skeleton), `blender-pipeline-automation` (batch) | `blender-asset-qa` |
| 3. QA gate | `blender-asset-qa` | `blender-export-pipelines` (Roblox preset, FBX_SCALE_UNITS) |
| 4. Into Studio | `roblox-agent-studio` (Studio MCP connect/playtest loop, Edit-mode `execute_luau`) — no agent uploads of images/audio; animations only per CLAUDE.md §2 | `yuno-editor` / code |
| 5. Build / VFX in Studio | `yuno-editor` (Y.stairs, Y.redupe, Y.particles… via CoreGui bridge) + `roblox-building` (scale, layout, readback) | code |
| 6. Code | `roblox-luau-core` / `-patterns` / `-types` + ext refs above. Game modules go to `ReplicatedStorage.Modules` (Rojo owns and wipes `ReplicatedStorage.Shared`, `ServerScriptService.Server`, `StarterPlayerScripts.Client`; never delete `default.project.json`) | checks |
| 7. Verify | `roblox-agent-checks` (rojo build/selene/stylua/luau-lsp — covers only the Rojo `src/` part; Studio-only scripts are verified by playtest in `roblox-agent-studio`) | report |

Agents for review steps: `code-reviewer`, `security-auditor` (anticheat/remotes), `debugger`, `error-detective`, `architect-review`, `threat-modeling-expert`.
