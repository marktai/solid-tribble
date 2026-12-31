# Emberfall

**[Play Emberfall](https://emberfall.marktai.com/)** · [Preview](https://emberfall.marktai.com/next/). Choose **Host co-op**, then **Invite**, and share the generated URL before pressing **Ready**. Keep `/next/` in preview invites. The two builds use separate servers and cannot join each other's runs. Each browser needs WebGL 2. The game is public; the invite URL is not an account or an access-control system.

Skill, Dodge and Fire stack vertically on mobile. Preview changes since promotion: each map node has one to three noncrossing exits. Single paths continue after three seconds. Each clear includes a 1.4-second celebration before rewards or results. With no visible target, Fire follows your movement or last facing unless you aim manually. Hero and enemy attacks roll 85–100% of maximum damage before mitigation; environmental hazards stay fixed.

**Give item (preview):** Before choosing your personal upgrade, tap **Give item**, select gear and tap a teammate to confirm. Each player can send one copy per stage, including to an AI ally. The reward timer keeps running. Ironbark transfers its 12 max HP without triggering another pickup heal. Talents and party blessings cannot be sent.

## Godot 4.5.1 (current)

Open `godot/project.godot` in Godot 4.5.1, or run these commands from the repo root with `godot` on PATH:

```sh
godot --path godot
godot --headless --path godot -s simulate.gd
godot --headless --path godot -s check_timing.gd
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

Use **Menu → Network** or F3 during multiplayer to display network timing. See [CONTEXT.md](CONTEXT.md) for features and remaining work, [godot/CONTEXT.md](godot/CONTEXT.md) for code structure and [NETWORK.md](NETWORK.md) for the network performance audit.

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

**Rush mode:** Click **Classic** in the lobby before readying up to switch to Rush. The host chooses for the party and a change clears ready checks. Rush keeps all nine stages and normal combat speed. Each assault lasts 24 seconds instead of 120, then you still clear the finale. Chests spawn every 3 seconds (2 in Vault), with kills shaving 0.1 seconds down to a 1.2-second minimum. Healing ticks every 6 seconds and route bonuses arrive at 12 seconds. One route challenge runs from 0:02 to 0:22. The timings below describe Classic.

Nine stages span three regions. Survive two minutes of increasing pressure, then clear an elite wave or defeat the Gatekeeper, Oracle or Ash King in stages 3, 6 or 9. Each new stage adds one enemy to regular packs and shortens the reinforcement interval by half a second. Empty arenas refill immediately. There is no deadline on the finale. The party recovers 12 HP every 30 seconds during the assault. Heroes and enemies collide; dodge to slip through a crowd.

Before each stage, vote by clicking a gold node or its card. Each seeded map branches and merges across columns of two to five nodes. Only connected choices are available. Mint lines show the path taken; blue lines preview the next forks from your vote. Human votes only; the most votes wins, then party order breaks ties. After 25 seconds non-votes abstain; if nobody votes, take the card marked DEFAULT. Hollow adds healing, Vault adds treasure, Quarry grants max health, Spire and Rift grant damage, and Shrine saves the party from one wipe. Health and damage bonuses earned at one minute persist for the run.

**Gold challenges.** At 0:10 the voted route starts an optional 42-second objective. At 1:05 a different one starts. Look for gold diamonds on the radar. Finishing spawns a gold chest somewhere on the map (80% uncommon, 20% legendary). Missing a challenge does not block progression.

| Route | How to earn the chest |
| --- | --- |
| Hollow | Lure five enemies into the circle and kill them there. |
| Vault | Touch three runes in sequence. |
| Quarry | Stand on each seal for five seconds. Split up or do them one at a time. |
| Spire | Follow the moving star for twelve seconds total. |
| Rift | Find and kill the crowned elite. |
| Shrine | Hold the shrine together for seven seconds. Requires two living heroes, or one when solo. |

Approach a chest to open it, then walk over the drop to equip it. Gear belongs to the collector, stacks across stages and resets on a new run. Check **Menu → Inventory** for stack counts and effects. Purple chest weights are 80:20:1 for common, uncommon and legendary (79.21%, 19.80%, 0.99%). Both modes roll rarity before choosing an item uniformly within that tier. If someone is down, either chest has a 30% chance of a party revive instead. A spare revive turns into a Phoenix Egg. AI heroes split up, give humans within 185 units priority, and leave player-opened drops alone for at least five seconds.

Stages start with three chests (five in Vault). New chests appear randomly across the arena every 15 seconds (10 in Vault), away from players, hazards and other loot. Each kill subtracts half a second, down to a six-second interval. Unopened chests accumulate without a count limit.

Two common drops improve secondary skills. Swift Charm adds 8% recharge speed per stack, additive with Hourglass. Rune Fang adds 10% damage per stack to Arrow fan, Fire wall burns and Flashover, Aegis, or Wild bloom. It does not increase healing or basic attack damage.

Each hero has a different basic attack trigger. Only Mage rolls a random chance for its signature effect. Gear and talents can modify these base stats.

| Hero | Starting HP | Damage per hit | Signature effect |
| --- | ---: | ---: | --- |
| Ranger | 95 | 14 | Stationary basic arrows fly at 1,200 units/s and pierce up to three targets for 150% damage. Moving arrows and Arrow fan fly at 900 units/s without piercing. |
| Mage | 80 | 25 | 25% Sunburst: area explosion and burn |
| Warden | 155 | 29 | Every third hammer swing slams in a full circle for 140% damage (180% with Momentum). The count resets each stage. |
| Druid | 115 | 12 | Thorns seek a new living foe within 235 units of each hit. Bounce chances halve per hop: 100%, 50%, 25%, 12.5%, etc. Each hop tracks its target and retains 60% of the previous hit's base damage. |

**Elevation and cover:** Green chevrons point uphill. Ground units, ordinary dodges and Charger rushes cross cliffs only at ramps. Mage blinks, enemy teleports and fliers can cross cliffs directly. Attacks cross ridges in both directions; direct hits from high ground to low ground deal 20% extra damage. Stone ruins block attacks as well as ground movement. Fire walls are magical fields, not cover.

Charger arrows warn of a moving body hit, not instant lane damage. Sidestep or put a ruin between you and the charge. Killing an attacker cancels pending damage. Broods still split into Skitters. At half health the Gatekeeper adds expanding rings, the Oracle fires a sequence of crossing rays and the Ash King sends staggered blasts along each hero’s path.

Try Trailblazer on Ranger to set up an ally’s detonation, Crossfire or Cinder Step on Mage with Echo Stone, or Warden’s Fault Line with a teammate’s Snowglass. Druid’s first draft includes Wild Relay (70% chance multiplier per hop), Far Roots (340 range) or Steel Briars (80% damage retention). Bounces can also heal with Sap Flow or spread Bloom marks with Sporefall.

Pick one personal upgrade after each non-final clear. Every draft offers a class talent while any remain. After stages 3 and 6 the party leader chooses an extra blessing. Both blessings stay active. Open Menu to review your picks.

**Stage mechanics** apply regardless of the voted route. The Pass sends pincer waves. Lantern Wood heals heroes standing near green lanterns for 4 HP per second. The Gatekeeper sends expanding quakes. Glass Marsh pools slow walking heroes by 25% and grounded pursuers by 55%; dodge or fly across. Moonwell doubles skill recharge in violet circles. The Oracle fires staggered beams. Coalworks lights furnace rows in sequence with one open lane. Dodge from inside either Cinder Gate to emerge at the other. In the final stage, elite Bastions lead every third pack and one joins the Ash King.

**Shared reactions work with any lineup.** Shoot or swing through a fire wall for +35% direct damage and burn. Walk through one to carry that effect for two seconds (gold sparks). Anyone hitting a Bloom-marked target heals 2 HP, once per second per attacker. Neither interaction needs a blessing.

After bosses, Firelink improves fire attacks and ignites every fourth hit. Forge lets any skill share fire with nearby teammates. Wildfire burns every fifth hit and spreads fire on kills. Shatter rewards alternating attacks on a blue diamond, with more damage for handing it off. Briarbind roots foes and bursts on crowd control. Renewal heals the party on skill use, twice as much near a teammate. All six work solo too.

Gold numbers show damage to enemies; red minus signs show enemy damage to the party. Green plus signs show healing and blue BLOCK labels show prevented hits. A red circle with an exclamation mark warns of an incoming attack. Dodge before its inner ring closes.

- Move with WASD. Hold F to attack the nearest enemy or hold the mouse button to aim. Q or right click casts toward the pointer. Space dodges. Press Escape or tap Menu to resume or quit. Solo pauses; multiplayer continues. Confirming Quit run returns to the main menu and hands your multiplayer hero to AI immediately.
- Mobile play uses landscape. If the browser cannot lock orientation, the game rotates its view and touch coordinates instead. Touch anywhere outside the buttons to place the joystick. The white dot marks your starting point, even at the screen edge. Drag until the ring turns green to move. Lift to stop and touch again to reposition. Use another finger to hold Fire, drag Skill to aim, or Dodge.
- Mage walls burn enemies. With Combustion, allied hits on your burns have triple the chance to explode.
- Warden is melee. Sweep the hammer through a 150° arc with left click, or hold F (Fire on touch) to swing automatically when enemies come within reach. Walk at 60% speed during swings and 40% during Slams. Dodges retain full speed. Armor reduces incoming damage by 25%, rounded to whole HP. Aegis protects nearby allies and damages surrounding enemies.
- Druid’s Wild bloom heals the caster and allies near the target, and roots non-boss foes. Aim it into a crowd before casting a fire wall.

## Legacy JavaScript LAN playtest

On Mac, run `./Play.command` from Terminal with Node installed. It binds to a private Wi-Fi or Ethernet address, prints a fresh room invite and opens it for the host. Share the printed URL with up to three friends on the same network before clicking Ready. Allow incoming connections for Node if macOS asks. Keep Terminal open. If you have multiple network adapters and the wrong one is selected, use the manual instructions below.

For manual setup use the Node.js or Docker commands above. The room starts when everyone is ready. Only the host adjusts bot count, picks the party blessing, and resets the run.

Rooms live in memory. Reopen in the same tab within 30 seconds to resume; after that an AI takes over during a run. No public hosting or account authentication is included. Keep the HTTP server on a trusted network. Stop with Ctrl+C.

## Legacy JavaScript implementation

`game.js` runs a fixed 60 Hz simulation locally and on the authoritative Node server. `client.js` samples input at 60 Hz, renders with `requestAnimationFrame`, and replays up to 24 unacknowledged commands for movement, dash and cast previews. `server.js` sends WebSocket snapshots at 30 Hz during combat and 10 Hz between fights. `art.js` draws the arena and pixel sprites.

The server decides hits, invulnerability, cooldowns and rewards. The HUD's ack time measures input to server confirmation, not display latency. Dodge and skill presses queue up to 100 ms before cooldown expires. In `game.js`, `frames()` converts durations authored in 30 Hz balance units to simulation ticks; `travelPerTick()` converts movement distances from those same units.
