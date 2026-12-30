# Godot code map

Use the Godot 4.5.1 standard editor and matching export templates. This directory is the project root. The repository root contains the older Canvas prototype; editing its JavaScript will not change the deployed game. For infrastructure see `../deploy/CONTEXT.md`.

## Ownership

- `project.godot`, `main.tscn`, `main.gd`: 960×540 logical viewport, Compatibility renderer and 60 Hz physics. User argument `--server` selects the dedicated server, otherwise the scene loads the client. Keep the user argument separator `--` when launching.
- `content.gd`: stage, route, skill, upgrade, pair and pixel-art definitions. Add content here, then implement its actual rule in `run.gd` and its presentation in `view.gd`. Check the offer pool never falls below three options.
- `run.gd`: one independent simulation per room. Holds state, random streams, commands, AI, collisions, stage progression, combat, drops and rewards. Positions are Godot Vector2 values. Collision and damage are resolved in simulation code, not by browser clients. Durations here are 60 Hz ticks except the role table's original attack/skill durations, which are converted at use. `ASSAULT` is 7,200 ticks. Keep both solo and network games on these rules.
- `server.gd`: TCP listener and WebSocketPeer connections. Accepts JSON menu commands and compact binary combat input and sends a welcome followed by compressed binary snapshots. Input is validated against the assigned hero, sequence, phase and offer deadline. Never accept client-authored state or put session tokens in shared state. Do not enable object deserialization.
- `snapshots.gd`: protocol 3. See `../NETWORK.md` for field ownership, timing and baseline invariants. Keep client prediction off the received baseline. Run `godot --headless --path godot -s check_network.gd -- --campaign` to compare reconstructed states and compressed bytes against full snapshots.
- `client.gd`: join/reconnect, session storage, menu actions, sound, input and prediction. It replays up to 24 unacknowledged movement commands against authoritative positions. `view.gd` draws sprites, effects, touch controls, radar and menus. Preserve red for hostile actions. `content.gd` is the shared data source, not a runtime dependency on Node.
- `export_presets.cfg`: single-threaded Web and x86-64 Linux. Server excludes client/view scripts; browser excludes the listener. Both reference `Snapshots.VERSION`. Do not mix these exports with the older protocol 1 server.

## Check a change

From the repo root run `godot --headless --path godot -s simulate.gd`. The seeded four-hero simulation sends JSON-decoded choices and exits nonzero on failure. Check the output for script errors and nine clear times. This is a smoke test, not a substitute for testing input and multiplayer. For networking, start `godot --headless --path godot -- --server` and two instances of `godot --path godot -- --room=demo`.

Test voting, bot count, an attack, a skill, dodge, chest pickup, reward selection, and reconnect. The route is selected by humans only. Confirm an explicit quit hands the hero to AI but a brief network interruption allows reconnect for 30 seconds. Test the compiled Web client too; browser WebSockets, storage and touch differ from native builds. Rebuild with `deploy/build.sh` and follow the deployment runbook. Do not edit generated `.pck`, `.wasm` or `.godot` files.
