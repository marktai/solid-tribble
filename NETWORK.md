# Emberfall network performance audit

Scope: Godot 4.5.1 single-room simulation and wire protocol, not the legacy JavaScript prototype. Protocol 3 is deployed under `/next/`. Keep client and server versions paired. Existing `/` rooms use the older independent backend.

## Measurements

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
