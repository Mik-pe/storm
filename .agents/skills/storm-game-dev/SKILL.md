---
name: storm-game-dev
description: Build and test Storm games with storm-server, storm.toml, multi-agent roles (level, logic, 3D model, audio, QA), and live Storm Studio sync.
---

# Developing Games in Storm with Agents

Use `storm-server` as the single shared workspace for scenes, 3D models, contracts, spatial queries, 60 Hz physics sandboxes, and offscreen rendering.

## Core Rules

1. **Never hand-edit `.storm.json` or `.glb` files** for level or model authoring. Run `storm --serve` (or the game binary's `--serve`) and make all scene/model edits through `storm --ctl` or the `storm-server` MCP server, then save cleanly with `doc.save` / `model_save`.
2. **Use `storm.toml` (TOML) for project config and gameplay contracts.** Do not write hand-rolled JSON manifests; `storm --serve` automatically loads `storm.toml` from the project root and publishes `.storm/server.json`.
3. **Zero-boilerplate discovery:**
   - Endpoints resolve automatically to `<project-root>/.storm/server.json` (or `STORM_SERVER`).
   - Identify your role with `STORM_ACTOR=<role>` (or `--actor <role>`) so `events.poll`, leases, and per-actor `scene.undo` track your work cleanly.
   - Start every session with `storm --ctl brief` (or `server_brief` in MCP) to see active docs, revisions, contract roles, leases, and the last 5 events in plain text.
   - Prefer `key=value` parameters on `--ctl` (for example `storm --ctl spatial.query role=goal hasCollider=true`) instead of wrapping simple calls in JSON. Use `--ctl-json` or JSON args only for nested multi-op batches like `scene.batch`.

## `storm.toml` Format

```toml
name = "my-game"
default_doc = "main"

[scenes]
main = "scenes/main.storm.json"

[models]
hero = "assets/hero.glb"

[contract]
name = "my-game"
allow_unknown_roles = false
require_valid_colliders = true

[roles.spawn]
description = "Player start marker and camera"
min_count = 1
max_count = 1

[roles.platform]
description = "Walkable ground or platform"
min_count = 1
require_collider = true
allowed_shapes = ["box"]

[roles.goal]
description = "Reachable win trigger"
min_count = 1
require_collider = true
allowed_shapes = ["box", "sphere"]
```

## Multi-Agent Role Playbooks

When coordinating subagents or a `/swarm`, assign disjoint scopes:

### 1. Level Agent (`STORM_ACTOR=level-agent`)
- Run `--ctl brief` first; acquire `lease.acquire scope=domain:geometry ttlMs=60000` (or `subtree:<id>`).
- Author geometry, layout, materials, and `.glb` placements using `scene.batch` with `ifRevision=<rev>`. Note that Storm's `cube` primitive has half-extent `0.6` (`[-0.6, +0.6]` at `scale: [1,1,1]`), so matching box colliders use `halfExtents: [0.6, 0.6, 0.6]`.
- Verify clearances, sightlines, and bounds using `spatial.bounds`, `spatial.raycast`, `spatial.sightline`, and `spatial.overlaps`.
- Render visually with `scene.render view=overview_2x2 debugColliders=true savePath=/tmp/level.png` and inspect the PNG before handing off.
- Persist with `doc.save` and release the lease.

### 2. Logic Agent (`STORM_ACTOR=logic-agent`)
- Owns `.ddr` game code and `storm.toml` role contracts (`[contract]`, `[roles.*]`).
- Acquires `lease.acquire scope=domain:roles ttlMs=60000` or `domain:colliders` when patching gameplay roles/colliders in the live scene.
- Runs `contract.validate` to verify every scene satisfies the code's roles, collider shapes, and world transforms.
- Verifies game compilation and tests with `dunder check --unused-functions`, `dunder check --target x86_64-linux --unused-functions`, and `dunder test`.

### 3. 3D Model Agent (`STORM_ACTOR=model-agent`)
- Works directly in the warm `storm-model` host inside `storm-server` (`model.open`, `model.call tool=...`).
- Builds anatomical bind-pose `.glb` assets with SDF/primitives, QEM simplify, 3D paint, Dual Quaternion skinning, and constrained IK. (Note: `model_paint` resets base PBR albedo `[red, green, blue]` to `[1,1,1]`; on emissive parts, follow up with `model_edit_part` if you want a colored `emissiveFactor`.)
- Checks topology and poses with `model_check`, inspects renders with `model_preview`, and saves `.glb` before notifying the Level Agent to `import_glb`.

### 4. Audio Agent (`STORM_ACTOR=audio-agent`)
- Authors `.stormscore` tracks using `dunder run packages/storm-audio/tools/score.ddr` (`--template`, `--check`).
- Coordinates scene music hooks with the Logic Agent.

### 5. QA Agent (`STORM_ACTOR=qa-agent`)
- Read-only against live scenes (`scene.inspect`, `spatial.*`, `contract.validate`, `scene.render`).
- Tests gameplay physics in isolated 60 Hz sandboxes (`sandbox.create`, `sandbox.step`, `sandbox.assert`, `sandbox.render`) without mutating the live level.
- Inspects rendered PNGs visually and reports exact node IDs, coordinates, and failing assertions back to the owning role.

### Human-in-the-Loop (Storm Studio)
Launch Storm Studio connected to the same server:
```sh
./build/storm --server .storm/server.json
```
Studio streams agent edits live while preserving the human user's orbit camera, panel layout, search query, and selection, and syncs manual Studio edits back as actor `"studio"`.

## Scaffolding a New Game Project

From the Storm repo root:
```sh
dunder run tools/new-game.ddr -- my-game /path/to/my-game
```
The generated project compiles into a single binary that plays the game, opens Studio (`--studio`), and runs `--serve`, `--ctl`, and `--server-mcp` with `storm.toml` preconfigured.
