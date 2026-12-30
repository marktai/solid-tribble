# Emberfall project context

Status as of December 30, 2026, based on `2a96491`. See [README.md](README.md) for setup, hosting and controls.

## Engine decision

The original proposal called for **Godot 4, GDScript, a web export and a headless Godot room server**. The playable prototype instead uses browser JavaScript and Canvas 2D, with Node.js and `ws` for multiplayer. Godot was unavailable in the initial development environment. There is no Godot project, GDScript, native client or Godot export in this repo. Docker runs the Node server, not a game engine.

Whether to keep this stack or port to Godot is an open decision. A port would require rebuilding the presentation, input, simulation and networking or retaining the Node server and implementing its protocol in Godot. Start with one arena and one hero, and compare movement, cooldowns and hit resolution against the current game before migrating the campaign.

## What works

- **Run:** Offline solo or one to four heroes in an invite room. A ready check locks the party. Bots fill requested slots. A player can toggle autopilot, resume a disconnected session within 30 seconds, or explicitly quit and hand control to AI. Solo menus pause; online menus do not.
- **Campaign:** Nine stages across three regions. A seeded route map offers two or three reachable nodes per stage. Six route types change enemy packs, hazards or rewards. Humans vote with a 25-second deadline. Each stage has a two-minute assault followed by an untimed elite wave or a boss in stages 3, 6 and 9. A wipe normally ends the run; Shrine grants one rescue.
- **Combat:** Ranger arrows, Mage fire walls, Warden melee cleaves and shields, Druid healing and roots. Includes body collision, dodge, attack warnings, animated pixel sprites, camera, minimap, keyboard/mouse and touch controls. Reserve red for hostile threats; friendly hits are gold, healing green and shields blue.
- **Loot:** Chests spawn across the arena, not around the player. Kills reduce spawn delays. There is no unopened chest count cap or countdown HUD. Opening and collecting are separate: a living player must step on the drop to give the party its reward. Bots do not loot. Unclaimed drops disappear between stages.
- **Progression:** Three personal choices after each non-final clear. Groups choose one team burst after stage 2. After stages 3 and 6 the leader picks party blessings, including six eligible duo combinations. Picks last for the run only. See the in-game menu for equipped effects.

## Where to change things

| File | Responsibility |
| --- | --- |
| `game.js` | Shared simulation, seeded randomness, balance, AI, collision, loot, voting, progression and local prediction. |
| `server.js` | Static files, WebSocket connections, in-memory rooms, reconnects, fixed-step clock and snapshots. |
| `client.js` | Input, network transport, prediction/reconciliation, menus, audio and route map. |
| `art.js`, `index.html` | Procedural sprites, animation, world rendering, HUD, page layout and touch UI. |
| `bundle.js`, `Play.command`, `Dockerfile` | Offline bundle, macOS LAN launcher and container packaging. Generated HTML and ZIP files are ignored. |

The simulation and client input target **60 Hz**. Combat snapshots are **30 Hz**, other phases **10 Hz**. Keep `frames()` and `travelPerTick()` in mind: much of the balance data is authored in 30 Hz units. Do not double those values again. The server owns hits, health, timers and rewards. Prediction should never mutate confirmed state. The client and server must agree on WebSocket protocol version 6; update both for incompatible changes.

## Verification and remaining work

These are development checks, not a committed automated test suite or production capacity guarantees.

- **Timing:** A five-second local WebSocket sample measured about 60 simulation ticks and 30 combat snapshots per second. In 36 simulated campaigns after the timing change, completed stages took 124–141 seconds; 34 runs cleared all nine stages. Bot results are not a substitute for human balance testing.
- **Regression coverage:** Add repeatable tests for timing, damage attribution, duplicate inputs and picks, reconnect during rewards, route ties, pickup ownership and full-run resets. Earlier builds had Chrome and multiplayer smoke checks; repeat them on the current build with a real phone and PC, including slow and interrupted networks.
- **Deployment:** A clean npm install and HTTP smoke test passed. Docker build/run validation was blocked by a Docker Desktop sign-in requirement. No remote deployment or EC2 load test was performed. The 32-room check is a software limit, not measured capacity. Benchmark CPU, memory, bandwidth, tick time and snapshot age under realistic load before sizing a host.
- **Operations:** Rooms share one process and disappear on restart. No accounts, durable saves, room isolation or hosted matchmaking. Use trusted access and HTTPS/WSS before exposing the server. Measure snapshot traffic before considering compression or delta updates.
- **Playtesting:** Assess whether AI carries idle players, how the melee hero fares on mobile, and whether players explore for loot and coordinate combo triggers. Tune with human feedback before adding more content.
