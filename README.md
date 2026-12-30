# Emberfall

**[Play the new build](https://emberfall.marktai.com/next/)** · [Original live build](https://emberfall.marktai.com/). Choose **Host co-op**, then **Invite**, and share the generated URL before pressing **Ready**. Keep `/next/` in preview invites. The two builds use separate servers and cannot join each other's runs. Each browser needs WebGL 2. The game is public; the invite URL is not an account or an access-control system.

## Godot 4.5.1 (current)

Open `godot/project.godot` in Godot 4.5.1, or run these commands from the repo root with `godot` on PATH:

```sh
godot --path godot
godot --headless --path godot -s simulate.gd
godot --headless --path godot -s check_network.gd -- --campaign
godot --headless --path godot -- --server
```

For local co-op, leave the last command running and start a client in each of two other terminals: `godot --path godot -- --room=demo`. This uses loopback port 9101. Run the simulation and server separately; the simulation exits on completion. To connect a native client to the preview, append `--url=wss://emberfall.marktai.com/next/play` after `--room=demo`.

Install the matching Godot export templates, then build both the single-threaded Web client and Linux x86-64 dedicated server:

```sh
./deploy/build.sh
docker build -f deploy/Dockerfile -t emberfall-godot:local dist/runtime
./deploy/run.sh emberfall-godot:local
```

Set `GODOT` to the absolute editor executable if needed. The container only runs the simulation; it publishes WebSocket port 9101 on `127.0.0.1:18764`. Serve `dist/web/` over HTTP(S), with `/play` upgraded and forwarded to that port. See [deployment context](deploy/CONTEXT.md) before changing production. The root `Dockerfile` is **not** the Godot deployment.

See [CONTEXT.md](CONTEXT.md) for features and remaining work, [godot/CONTEXT.md](godot/CONTEXT.md) for code structure and [NETWORK.md](NETWORK.md) for the network performance audit.

## Original JavaScript prototype (reference only)

The following commands, root-level JavaScript files, Node.js Dockerfile and macOS launcher run the earlier Canvas prototype. It is independent of the Godot build and uses a different network protocol.

### Run the prototype with Docker

From the repository root on a machine with Docker running:

```sh
docker build -t emberfall:local .
docker run -d --name emberfall --restart unless-stopped \
  -p 127.0.0.1:8080:8080 emberfall:local
curl -fsS http://127.0.0.1:8080/ | head
docker ps --filter name=emberfall
```

Open `http://127.0.0.1:8080/` on the host. This binding deliberately limits direct access to this computer. To play on a trusted LAN, replace `127.0.0.1` in the port mapping with the host's LAN IP before running the container, then open that same IP in the browser. For instance, use `-p 192.168.1.20:8080:8080` and `http://192.168.1.20:8080/`. Keep `HOST=0.0.0.0` **inside** the container.

Choose **Host co-op**, then **Invite**. Have everyone open the shared URL before pressing **Ready**. Opening the root URL separately starts independent solo games. Verify multiplayer by checking that both browsers see each other in the lobby and enter the same route vote.

```sh
docker logs --tail 50 emberfall
docker stop emberfall
docker start emberfall
```

To update, rebuild the image, run `docker rm -f emberfall`, and repeat the run command. All rooms and runs are in memory: **restarting or replacing the container ends active games.** No volume is required. If port 8080 is busy, change only the host port, e.g. `-p 127.0.0.1:8085:8080`.

### Run directly with Node.js

Use Node.js 22+ and npm. In a POSIX shell:

```sh
npm ci --omit=dev --ignore-scripts
npm start
```

The default address is `http://127.0.0.1:8080/`. Set `HOST` and `PORT` to change it, e.g. `HOST=192.168.1.20 PORT=8080 npm start`. Stop with Ctrl+C.

### Hosting the prototype behind HTTPS

For a private playtest on a Linux host, run Docker with the loopback mapping above. Restrict access to trusted players via a VPN or an authenticated proxy. The game has no built-in user accounts; room links are not an access-control system. Do not expose port 8080 to the internet.

For example, with Caddy on the same host, point your game hostname at the server, configure DNS and firewall access for HTTPS and certificate issuance, and use a dedicated hostname at the root path. Replace the example hostname:

```caddyfile
game.example.com {
    reverse_proxy 127.0.0.1:8080
}
```

This example handles forwarding, not authentication. Keep the original `Host` and `Origin` headers and allow WebSocket upgrades on all paths, not only `/`. If the page loads but rooms fail, check that the browser receives a `101` upgrade and that the public host matches the browser origin. Keep all players in a room on the same process.

## Gameplay

For offline Godot play, run the project in the editor. The legacy prototype also supports opening `index.html` directly; `node bundle.js` creates the standalone JavaScript build only.

Pick Ranger, Mage, Warden or Druid and choose zero to three bots. Three bots fill the missing roles. Click **AI off** during combat to switch on autopilot, including automatic picks after three seconds. Click again to take control. A fallen hero returns next encounter if someone survives. A wipe ends the run.

Nine stages span three regions. Survive two minutes of increasing pressure, then clear an elite wave or defeat the Gatekeeper, Oracle or Ash King in stages 3, 6 or 9. There is no deadline on the finale. The party recovers 12 HP every 30 seconds during the assault. Heroes and enemies collide; dodge to slip through a crowd.

Before each stage, vote for a connected node on the seeded map. You may stay in your lane or shift one lane. Human votes only; the most votes wins, then party order breaks ties. After 25 seconds non-votes abstain; if nobody votes, take the middle lane. Hollow adds healing, Vault adds treasure, Quarry grants max health, Spire and Rift grant damage, and Shrine saves the party from one wipe. Health and damage bonuses earned at one minute persist for the run.

Approach a purple chest to open it, then walk over the drop to equip it. Gear belongs to the collector, stacks across stages and resets on a new run. Check **Menu → Inventory** for stack counts and effects. Common, uncommon and legendary gear have 65%, 30% and 5% odds. If someone is down, there is a 30% chance of a party revive instead. A spare revive turns into a Phoenix Egg. AI heroes split up, give humans within 185 units priority, and leave player-opened drops alone for at least five seconds.

Stages start with three chests (five in Vault). New chests appear randomly across the arena every 15 seconds (10 in Vault), away from players, hazards and other loot. Each kill subtracts half a second, down to a six-second interval. Unopened chests accumulate without a count limit.

The server rolls the signature effect once per basic attack, not per target. Rolling or blocking does not prime an attack. Gear and talents can modify these base stats.

| Hero | Starting HP | Damage per hit | Signature effect |
| --- | ---: | ---: | --- |
| Ranger | 95 | 14 | 25% Pierce: extra damage and up to three targets |
| Mage | 80 | 25 | 25% Sunburst: area explosion and burn |
| Warden | 155 | 29 | 30% Slam: full circle with bonus reach and damage |
| Druid | 115 | 12 | 50% Bounce: seek a second nearby target |

Watch for locked sniper and charger lanes, stay inside Bell rings, flank Bastions, and prioritize Menders. Bombers can explode on death and Broods split into Skitters.

Pick one personal upgrade after each non-final clear. Every draft offers a class talent while any remain. After stage 2 a group can choose a team burst. Every living hero (at least two) must land a direct hit within the same three seconds; bursts recharge for 12 seconds. After stages 3 and 6 the party leader chooses an extra blessing. Both blessings stay active. Open Menu to review your picks.

Teal cards require both named heroes, including bots. Firelink ignites Ranger arrows passing through Mage walls. Shatter lets Ranger arrows detonate Warden hammer marks (blue diamonds). Forge spreads fire with hammer hits. Druid blooms mark foes for four seconds (green flowers), even bosses: follow with arrows for Briarshot or firebolts for Wildfire. Wildfire also triggers when Bloom lands on burning targets. With Renewal, shield the Druid or bloom on the Warden to heal the entire party.

Gold numbers show damage to enemies; red minus signs show enemy damage to the party. Green plus signs show healing and blue BLOCK labels show prevented hits. A red circle with an exclamation mark warns of an incoming attack. Dodge before its inner ring closes.

- Move with WASD. Hold F to attack the nearest enemy or hold the mouse button to aim. Q or right click casts toward the pointer. Space dodges. Press Escape or tap Menu to resume or quit. Solo pauses; multiplayer continues. Confirming Quit run returns to the main menu and hands your multiplayer hero to AI immediately.
- On a phone, landscape is recommended. Move with the left pad. Hold Fire for the nearest enemy, or drag to aim. Tap Skill for automatic targeting or drag and release; drag back to cancel. Dodge through red circles before they detonate.
- Mage walls burn enemies. With Combustion, allied hits on burns have triple the chance to explode. Take Firelink before the boss with a mixed party and shoot arrows through the wall.
- Warden is melee. Sweep the hammer through a 150° arc with left click, or hold F (Fire on touch) to swing automatically when enemies come within reach. Armor reduces incoming damage by 25%, rounded to whole HP. Aegis protects nearby allies and damages surrounding enemies.
- Druid’s Wild bloom heals the caster and allies near the target, and roots non-boss foes. Aim it into a crowd before casting a fire wall.

## Legacy JavaScript LAN playtest

On Mac, run `./Play.command` from Terminal with Node installed. It binds to a private Wi-Fi or Ethernet address, prints a fresh room invite and opens it for the host. Share the printed URL with up to three friends on the same network before clicking Ready. Allow incoming connections for Node if macOS asks. Keep Terminal open. If you have multiple network adapters and the wrong one is selected, use the manual instructions below.

For manual setup use the Node.js or Docker commands above. The room starts when everyone is ready. Only the host adjusts bot count, picks the party blessing, and resets the run.

Rooms live in memory. Reopen in the same tab within 30 seconds to resume; after that an AI takes over during a run. No public hosting or account authentication is included. Keep the HTTP server on a trusted network. Stop with Ctrl+C.

## Legacy JavaScript implementation

`game.js` runs a fixed 60 Hz simulation locally and on the authoritative Node server. `client.js` samples input at 60 Hz, renders with `requestAnimationFrame`, and replays up to 24 unacknowledged commands for movement, dash and cast previews. `server.js` sends WebSocket snapshots at 30 Hz during combat and 10 Hz between fights. `art.js` draws the arena and pixel sprites.

The server decides hits, invulnerability, cooldowns and rewards. The HUD's ack time measures input to server confirmation, not display latency. Dodge and skill presses queue up to 100 ms before cooldown expires. In `game.js`, `frames()` converts durations authored in 30 Hz balance units to simulation ticks; `travelPerTick()` converts movement distances from those same units.
