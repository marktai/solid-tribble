# Emberfall project context

Status as of December 30, 2026. Read [godot/CONTEXT.md](godot/CONTEXT.md) before editing gameplay and [deploy/CONTEXT.md](deploy/CONTEXT.md) before changing production. See [README.md](README.md) for setup and controls.

## Engine decision

**Main and preview both use Godot 4.5.1 and protocol 4.** Main `/` uses `/play` and runs the promoted ridges build including the floating joystick. New gameplay changes target `/next/` and `/next/play` until promoted. They have separate containers, deployments and rooms. Host co-op creates a `?room=...` URL. Share the full URL before readying up. No database is involved.

The earlier Canvas/Node prototype is retained for comparison. Root-level `.js` files, `Play.command`, `index.html`, `package.json` and `Dockerfile` are not used by the deployed game. Do not deploy the Node image in place of the Godot image.

## What works

- **Run:** Offline solo or one to four heroes in an invite room. A ready check locks the party. Bots fill requested slots. A player can toggle autopilot, resume a disconnected session within 30 seconds, or explicitly quit and hand control to AI. Solo menus pause; online menus do not.
- **Campaign:** Nine stages across three regions. `Run.build_map` generates two to five nodes per stage and explicit outgoing connections. `state.options` drives both vote validation and rendering. Humans vote with a 25-second deadline. Classic assaults last two minutes, Rush assaults 24 seconds. Both end with an untimed elite wave or a boss in stages 3, 6 and 9. Shrine grants one rescue.
- **Combat:** Ranger arrows, Mage fire walls, Warden melee cleaves and shields, Druid healing and roots. Includes body collision, dodge, attack warnings, animated pixel sprites, camera, minimap, keyboard/mouse and touch controls. Reserve red for hostile threats; friendly hits are gold, healing green and shields blue.
- **Loot:** Chests spawn across the arena, not around the player. Kills reduce spawn delays. No count cap or countdown HUD. Opening and collecting are separate. The preview gives the collector stackable run gear and lets AI collect too, with human priority. Unclaimed drops disappear between stages.
- **Progression:** Three personal choices after each non-final clear. On preview, each player can give one gear copy to a teammate during personal rewards. Only stages 3 and 6 add a party blessing draft. All six shared reactions work without roster restrictions. Fire walls empower all weapon types and Bloom marks heal attackers without requiring a draft. Picks last for the run only.

## Verification and remaining work

- A seeded four-hero Godot run cleared all nine stages using the actual rules and JSON-decoded choices. Two independent Chrome profiles joined a public WSS room, voted and reached the same combat stage. Those checks do not establish production capacity or exact parity with the earlier implementation.
- Test physical iOS/Android devices, poor connectivity, reconnect through rewards, prolonged multiplayer sessions and worst-case tick time. Measure bandwidth and CPU before raising the default four-room cap.
- Rooms are public, ephemeral and share one process. A restart loses current runs. No matchmaking, accounts, persistence or per-room isolation. Keep the Docker backend loopback-only.
- The host was short of free disk space at deployment. Check capacity before updates. Do not prune unrelated Docker images or other services' data.
