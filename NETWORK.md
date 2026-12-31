# Emberfall network performance audit

Scope: Godot 4.5.1 single-room simulation and wire protocol, not the legacy JavaScript prototype. Main and preview both use protocol 4, with independent rooms. The original protocol 3 comparison is retained below. Keep each client paired with its own server build.

## Protocol 4: bounded compensation and client timing

- The browser samples server tick and RTT every two seconds. `timeline.gd` keeps up to eight position snapshots, adapting remote actor interpolation lag between two and six ticks. F3 or Menu → Network shows RTT, observed jitter, buffer, snapshot age and the number of local reconciliations over 25 units. These are diagnostics, not display latency measurements.
- Local unacknowledged commands replay movement, attack animations and provisional cast visuals. The server alone rolls random effects, deals damage, and grants pickups. The client does not roll back the world. On mobile, landscape fallback, coordinate transforms and the floating stick are local.
- Combat inputs with attack, skill or evade add a four-byte view tick and a one-byte offset to the estimated action tick. At 60 such inputs/s that adds 300 payload bytes/s/player plus occasional clock sync. WebSocket framing and TLS are not included. Other inputs retain the 7/15-byte layout.
- The online server retains at most nine ticks (150 ms) of enemy positions per room. Melee checks use past enemy positions and new projectiles advance through bounded historical segments. No enemy is resurrected; status effects and walls are evaluated in the current world. Eligible player impacts wait up to four ticks (67 ms) for a timely dodge. Solo play and bots do not use this grace window.
- Run `godot --headless --path godot -s check_timing.gd`. A local M4 Max sample using two runs per mode, four scripted attacking players, 60 seconds per run and six ticks of simulated view lag averaged 195.3 µs/tick with compensation off vs 200.7 µs/tick on. This includes command encoding, simulation and snapshot encoding but not socket I/O, rendering or nginx. Combat outcomes can differ. It is not a measurement of production CPU, maximum capacity or heap usage.

## Protocol 3 measurements

Local Apple M4 Max, headless Godot, seed 777, four AI-controlled heroes. Both codecs ran the same rebalanced combat workload, 12,000 simulation ticks and 5,819 snapshot frames. Timings are medians of three p95 results. Payload bytes include the compressed snapshot header, not transport overhead, input traffic or the web download.

| Metric | Previous delta codec | Protocol 3 |
| --- | ---: | ---: |
| Snapshot bytes per client | 5,773,491 | 4,183,905 |
| Capture + encode p95 | 227 µs | 167 µs |
| Client decode p95 | 78 µs | 51 µs |
| Simulation + encode p95 on snapshot ticks | 366 µs | 315 µs |

The new codec used 27.5% fewer snapshot bytes than the previous delta implementation. A separate full campaign compared protocol 3 against sending its **full projected state** every time: 27,471,625 vs. 111,915,928 bytes, 75.5% less. All 34,270 reconstructed snapshots matched the decoded full-state reference across nine stages and 16 enemy types. These are not end-to-end network latency or EC2 throughput measurements.

Reproduce with `godot --headless --path godot -s check_network.gd` for the short workload, or append `-- --campaign` for all stages. The check exercises every input flag combination, truncated inputs, wrong baselines, keyframe recovery, additions and removals. Run `simulate.gd` separately for bot and campaign behavior. Review logs for script errors.

## Changes and constraints

- Previously all combat input used JSON. Active controls now use four sequence bytes, two signed normalized movement bytes and one button mask. Manual aim adds two float32 coordinates. Both prediction and simulation normalize the same quantized vector. Sampling remains 60 Hz. Repeated idle or autopilot messages drop to 10 Hz, below the 16-tick stale input timeout. Release and action edges are sent immediately. Joins, resync requests, votes and reward picks stay JSON.
- Previously every snapshot deep-copied simulation data. Now capture projects render and prediction fields, excluding combat-only state such as burn ownership and projectile hit history. Do not mutate shared inventory arrays in place during combat. Add new visible state to the projection and verify in an exported client, not just the codec check.
- Ordered WebSockets allow one shared delta per room. Each client tracks the last successfully queued tick. Keyframes cover joins, reconnects, phase changes, two-second intervals and skipped sends. At 32 KiB of queued outbound data, skip a send. No state is captured when nobody is writable. A mismatched baseline requests a full frame. There is no rollback of confirmed hits.
- The four-byte header holds the uncompressed byte count. The FastLZ payload is a full dictionary or `[base_tick, fields, groups]`. IDs must be stable and unique, with survivors in order and new entities appended. Timed events, walls and zones are immutable after publication: transfer expiry once instead of decrementing counters. Replace with a fresh ID if their shape changes. Ordinary moving projectiles send just a position; changes in velocity or flags use a field patch.
- Clients must apply queued deltas in order but reconcile only the newest state once per poll. Prediction is capped at 24 commands. Render position storage tracks only current actors; short sound samples are reused.

## Remaining work

The main thread still owns room simulation and compression. TCP stalls can delay later snapshots, slow devices can fall behind, and a server restart still ends sessions. Before increasing the room cap, measure real client frame time, server p99 tick time, queue depth, resync frequency and end-to-end input acknowledgments under concurrent play on the target host. Do not extrapolate load capacity from local codec timings.
