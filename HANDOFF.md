# Emberfall session handoff — December 31, 2026

**Resume in this working tree, not a fresh clone.** The immediate job is to finish and verify the Warden balance and multiplayer position corrections, then ship the matching client/server to **preview only**. The last user request was to prepare this handoff. No deployment, commit or push was made as part of that request.

## Start here

- Local checkout: `/Users/mark.tai/.codex-personal/emberfall`. GitHub: `marktai/solid-tribble`, branch `main`, last local commit `bf70c62`. Run `git status -sb` and `git diff --stat` first. Much of the working game is **uncommitted**, including untracked `godot/terrain.gd`, `timeline.gd`, `metrics.gd`, `room_names.gd`, `key_labels.gd`, `check_timing.gd`, their UIDs and `deploy/admin/`. A Git diff alone will miss these. Do not reset, clean or replace the checkout with the remote snapshot.
- This is **Godot 4.5.1, GDScript**. Ignore the older root JavaScript game, HTML bundle, and root Node Dockerfile. Read `CONTEXT.md`, `godot/CONTEXT.md`, `NETWORK.md`, `deploy/CONTEXT.md` and `README.md`. This handoff supersedes older timing and packet descriptions until those docs are updated.
- The user prefers autonomous implementation, short progress updates, playtesting, and live preview releases. Do not push, commit, or promote to main without an explicit request. Use `apply_patch` for edits. No repository `AGENTS.md` was found at handoff; check again if the workspace changes.
- Original design reference: [Nathan game](https://docs.google.com/document/d/1cYd122uUJXvP1HGISwPyiiOP6ZoxHf7OZFL6ivoSUk0/edit?tab=t.z6956hjshp8l), tabs Brainstorm, AI ideas and Technical design. Later user decisions override the design draft.

## Last known releases

| Environment | Web / WebSocket | Container / Docker image | Loopback |
| --- | --- | --- | --- |
| Main | `https://emberfall.marktai.com/` / `/play` | `emberfall-godot` / `emberfall-godot:live-ridges` | 18764 |
| Preview | `https://emberfall.marktai.com/next/` / `/next/play` | `emberfall-loot` / `emberfall-godot:preview-gifts` | 18765 |

These are the last observed tags, not a fresh host inspection. Both use 60 Hz simulation, 30 Hz fight snapshots, 10 Hz menus, and independent in-memory rooms. The public dashboard is `https://emberfall.marktai.com/admin/`. Main was promoted from the ridges preview, then received the vertical mobile controls as a web-only update. Preview also has free firing, 85–100% damage rolls, a 1.4 s stage-clear celebration, noncrossing paths with 1–3 exits, and one gear gift per player per personal reward screen. All of that predates the pending work below.

**Do not interrupt main.** The user explicitly allows force-replacing `emberfall-loot` on preview updates even when games are running. This instruction does not apply to `emberfall-godot`. Do not restart shared nginx or take down Compose. The main rollback directories and stopped container are described in `deploy/CONTEXT.md`. Recheck actual host state before any release.

## Unfinished work, in priority order

### 1. Validate the Warden tuning

The user asked for knockback on all non-boss enemies, more damage and a slower swing. **The final requested base interval is 0.66 seconds**, not the earlier 0.57 s. Changes are already on disk:

- `godot/content.gd`: Warden maximum base hit 29 → 36, `rate=20`. `Run.attack_ticks` doubles this to **40 ticks = 0.667 s** before speed bonuses. Do not double it again. `SWING_TICKS=18` is the visual swing and slowdown duration, not the attack interval. `godot/view.gd` uses that constant.
- `godot/run.gd`: `knockback`, `act`, `pulse` and `enemy_step` apply eight ticks of decelerating displacement: 36 units for cleave, 72 for the third-swing Slam, 48 for Aegis. Pushes reuse `push_unit`. Bosses ignore the effect; elites and fliers do not. Charger and Blinker movement attacks are interrupted and their pending zones removed. Check that a smaller overlapping push does not unintentionally suppress a later swing.
- `godot/check_timing.gd`: `check_knockback`, `check_slam`, `check_damage_rolls` and movement tests were updated. Earlier `../tmp/hammer-{test,classic,rush,build}.log` runs used the **intermediate 34-tick build**. The campaign logs reached stage 9. They do not verify the latest edits. Update the Warden row in `README.md` (still says 29), explain the slowdown/knockback and clarify which build has it.

### 2. Finish bounded client position reconciliation

The user reports jitter and wants the client position trusted within reason, including when deciding whether a hit landed. The initial patch is **not playtested or deployed**. Only a client parse check and `git diff --check` were observed after this patch. Review these changes before extending them:

- `godot/client.gd`: `send()` predicts quantized controls before sending, keeps sending during dashes, and appends the predicted post-move local position when the clock is synchronized. `reconcile()` replays unacknowledged inputs and accumulates a render-only offset, capped at 24 units for errors up to 40 units. `_process()` decays it exponentially at rate 22/s. Large jumps should remain immediate. The camera and local actor both use `positions[player.id]`. Never mutate a received delta baseline.
- `godot/snapshots.gd`: optional flag `0x40` adds an 8-byte tail: two unsigned 16-bit coordinates at 1/16-unit resolution and a 32-bit estimated server tick. `append_position()` mutates the packed byte array. The original 7/15-byte packets plus optional 5-byte action timing are still accepted. `VERSION` remains **4**. Old servers reject the new lengths, so deploy a matched pair. Consider version negotiation or a preview-only bump if needed; document the final format in `NETWORK.md`.
- `godot/run.gd`: `command()` stores the hint on the input, `act()` consumes it once after `move_hero`, and `accept_position()` validates bounds, elapsed stage time, monotonicity, one report per tick, terrain and a 10-unit maximum deviation. Current timing window is nine ticks old through one tick ahead. Moving, non-dashing heroes can correct by up to 3 units per tick, with 8 units of credit replenishing at 0.1/tick. `begin()` clears per-stage budgets. `hit_positions` is cleared every battle tick. `hit_position()` is used as a second check for Charger sweeps and zones; only an otherwise valid server hit can be forgiven. The server still owns damage, cooldowns, collision, loot, randomness and all game outcomes.
- **Review before shipping:** position reports currently use the raw predicted position, not the smoothed display position. Damage forgiveness has the 10-unit limit but does not spend movement credit. Verify that it stays reasonable for stationary players, repeated reports, walls, terrain edges, dodges and replayed inputs. Current reports only affect the tick processed; delayed hits do not revisit late position samples. Do not accept arbitrary client HP, hit results or teleports. Check that idle suppression, reconnect, switching auto off, frame stalls and a full 24-command pending queue do not leave stale smoothing offsets. Large corrections, Mage blink and gate warps should not smear across obstacles.

### 3. Add missing tests and measure results

1. Extend `godot/check_network.gd::check_controls` to round-trip all 64 button combinations with and without the optional position tail. Verify exact lengths, quantization, timestamps, truncation rejection and old packet support. Existing tests cover only the old layout. Confirm the caller actually receives the resized buffer.
2. Add focused `godot/check_timing.gd` cases for fresh vs stale/future/duplicate positions, movement credit over repeated ticks, obstruction, a near-edge zone and Charger miss, a clear hit, and no hints for solo/bots. Verify `hit_positions` expires and that pending dodge grace and attacker-death cancellation still work.
3. Run both network campaigns and the timing suite. **Campaign tests use auto players; passing them does not exercise live human position reporting.** Test manual movement in two clients under variable delay. Compare movement reversals, stop/start, wall sliding, crowd separation, dodge, blink, gate warps and edge hits. Check F3 / Menu → Network for RTT, jitter, snapshot age and corrections. Measure under realistic latency before claiming the jitter is fixed.
4. Rebuild both exports from the final source. `dist/` may still contain the intermediate Warden build. Inspect logs for runtime or script errors even if Godot exits successfully. Update docs and the preview image tag after deployment.

## Local commands

From the repo root on this Mac (zsh, Godot 4.5.1 and templates were installed):

```sh
export GODOT="$PWD/../tmp/ef-tools/Godot.app/Contents/MacOS/Godot"
"$GODOT" --headless --path godot -s client.gd --check-only
"$GODOT" --headless --path godot -s run.gd --check-only
"$GODOT" --headless --path godot -s check_timing.gd
"$GODOT" --headless --path godot -s simulate.gd
"$GODOT" --headless --path godot -s simulate.gd -- --rush
"$GODOT" --headless --path godot -s check_network.gd -- --campaign
"$GODOT" --headless --path godot -s check_network.gd -- --campaign --rush
./deploy/build.sh > ../tmp/ef-resume-build.log 2>&1
rg 'SCRIPT ERROR|ERROR:' ../tmp/ef-resume-build.log
git diff --check
```

No matches from `rg` is good. Local macOS `Godot`/`godot` app-data path case warnings were previously benign. For manual testing run `"$GODOT" --headless --path godot -- --server` and in separate terminals `"$GODOT" --path godot -- --room=demo`. `../tmp/ef-live.cjs` is a Chrome smoke helper **defaulting to main**, not preview. Adapt its URL before testing. `../tmp/ef-mobile.cjs` takes a label and URL. `../tmp/ef-watch-slam.gd` tests live preview host and spectator; it is not a substitute for the manual jitter test. These helpers are outside the repo.

## Preview release checklist

Use only after validation and when continuing the requested preview update. See `deploy/CONTEXT.md` for the infrastructure and rollback policy. The host directory is a release snapshot, not a Git checkout. Use the user's existing authorized SSH setup, never copy credentials into the repository.

1. Inspect the running tags, disk and dashboard. Keep the current preview image and matching web files for rollback. Upload `dist/runtime/godot.pck` to `~/repos/emberfall/metrics-release/preview/` on `mtai@marktai.com`. Use the pinned Linux engine already there if unchanged.
2. From `~/repos/emberfall/` build a fresh tag with `docker build -t "$tag" metrics-release/preview` **before** removing `emberfall-loot`. Restart only preview with `NAME=emberfall-loot BIND_PORT=18765 METRICS_PATH=$HOME/repos/marktai.com/frontend/emberfall/admin/preview sh metrics-release/run.sh "$tag"`. Mirror the new pack to `preview/runtime/`.
3. Publish `dist/web/` using `rsync --delay-updates` to `~/repos/marktai.com/frontend/emberfall/next/`, including compressed siblings. Mirror `godot/` excluding `.godot/`, `deploy/`, `README.md`, `NETWORK.md`, and `CONTEXT.md` to `~/repos/emberfall/preview/source/`. Do not use `--delete` on shared directories.
4. Compare `curl -fsS --compressed https://emberfall.marktai.com/next/index.pck | cmp dist/web/index.pck -`. Check `docker logs --tail 20 emberfall-loot`, `/admin/preview/status.json`, and a real browser room on `/next/play`. Confirm main stayed up. Report what actually passed and which URL has the changes.
