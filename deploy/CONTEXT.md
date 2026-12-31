# Emberfall production runbook

Last verified December 30, 2026. Read this before changing the live service. The active game is Godot, **not** the root Node Dockerfile. There are two game containers behind one shared nginx instance. Never take the whole Compose stack down to update this game.

## Preview vs. main

| | Current preview | Main |
|---|---|---|
| Browser / WebSocket | `/next/` and `/next/play` | `/` and `/play` |
| Protocol | 4, binary controls and deltas | 4, binary controls and deltas |
| Container / image | `emberfall-loot`, `emberfall-godot:preview-gifts` | `emberfall-godot`, `emberfall-godot:live-ridges` |
| Host loopback | 18765 | 18764 |
| Deployment under `~/repos/emberfall/` | `preview/` | root |
| Web under `~/repos/marktai.com/frontend/` | `emberfall/next/` | `emberfall/` |

**Current source targets the preview.** From `~/repos/emberfall/`, stage the Linux pack in `metrics-release/preview/` and build the tagged image from there. Per owner instruction, replace the preview even during games: `docker rm -f emberfall-loot` then `NAME=emberfall-loot BIND_PORT=18765 METRICS_PATH=$HOME/repos/marktai.com/frontend/emberfall/admin/preview sh metrics-release/run.sh "$tag"`. Mirror the pack to `preview/runtime/` and source to `preview/source/`. Publish matching Web files only to `/next/`. Verify `/admin/preview/status.json`, `/admin/` and a browser room on `/next/play`. Never force-stop the root release or overwrite its files. Use atomic replacement for shared engine binaries.

## Request path

1. `https://emberfall.marktai.com/` reaches the existing `marktaicom_nginx_1` Docker container on host networking. This is not the OS nginx service. It terminates TLS with the existing wildcard certificate. HTTP redirects to HTTPS, except ACME challenges.
2. The nginx container sees host directory `~/repos/marktai.com/frontend` at `/home/mtai/repos/marktai.com`. The site's files are in the `emberfall/` child. Godot loads `index.html`, `index.js`, `index.wasm`, `index.pck` and supporting files there. `gzip_static` serves compressed siblings. Replace both plain and compressed files together. WASM must have `application/wasm` and JavaScript must have a JavaScript MIME type.
3. Exact paths `/play` and `/next/play` upgrade to WSS. Public origin must be `https://emberfall.marktai.com`. Nginx forwards over loopback to the corresponding port above, mapped to container TCP 9101. Do not publish these backend ports externally. No public firewall port beyond existing 80/443 is needed.
4. The headless container runs as a non-root user with a read-only root filesystem, tmpfs, bounded logs, 384 MiB memory limit, 96 PID limit and restart policy `unless-stopped`. Its image contains Godot and `godot.pck`. The initial working image is `emberfall-godot:v2`. Verify current tags instead of assuming. It runs one process, default `MAX_ROOMS=4`, up to four heroes per room, 60 physics ticks/s, 30 combat snapshots/s and 10 otherwise. All runs and reconnects live in memory. No persistent database or user authentication. Anyone with access to the URL can create a room.

## Inspect before touching production

Use an authorized shell on the host. Do not store SSH keys or tokens in the project. Check disk first: the root filesystem was nearly full on initial deployment. Avoid unbounded logs, large builds on-host, or pruning shared Docker data. Coordinate disk expansion with the owner.

```sh
df -h /
docker ps --filter name=emberfall-godot
docker inspect -f '{{.Config.Image}} {{.RestartCount}} {{.State.Status}}' emberfall-godot
docker logs --tail 40 emberfall-godot
docker stats --no-stream emberfall-godot
docker exec marktaicom_nginx_1 nginx -t
ss -tn state established sport = :18764
```

`18764` is WebSocket-only: plain HTTP probes there cause handshake errors. A quiet release container may have empty logs. Verify with a real browser. Reconnect slots can remain for 30 seconds after clients disappear.

## Main release procedure (explicit promotion only)

The pre-promotion backup is `~/repos/emberfall/rollback-20261230-234317/` and its stopped container is `emberfall-before-ridges` (restart policy disabled). Restore the matching Web files with the old server if rolling back. Always check `/admin/live/status.json` and port 18764 before replacing main. To promote a tested preview, tag its exact running image, copy only `next/index.*` into the main web directory, and mirror `preview/source/` and the Linux pack to the main deployment. Keep the two stats mounts separate.

The repo source is authoritative. Host `~/repos/emberfall/` is a deployment directory, **not** a Git checkout. It has `runtime/` (Linux engine, PCK and Dockerfile), `run.sh`, `emberfall.server`, this runbook and `source/` (a snapshot of the Godot project and deployment files). The runtime PCK is copied into the image, not bind-mounted. Replacing the host PCK alone has no effect on the running process.

1. On a build machine, install standard Godot 4.5.1 and matching Web and Linux export templates. From the repo root run `godot --headless --path godot -s simulate.gd`, then `./deploy/build.sh`. Set `GODOT` to the editor path if not on PATH. Check logs for script and export errors. Keep a matching rollback copy of both exports off-host.
2. Set `TARGET` to your authorized SSH destination. Upload only the game files, never the entire home directory. If only the client changed and the Linux pack is unchanged, skip the image replacement. If only the server changed and the Web package is unchanged, skip the static upload. For a protocol change, coordinate both and require players to refresh.

```sh
rsync -az dist/runtime/ "$TARGET:repos/emberfall/runtime/"
scp deploy/Dockerfile "$TARGET:repos/emberfall/runtime/Dockerfile"
scp deploy/run.sh "$TARGET:repos/emberfall/run.sh"
rsync -az --exclude=.godot godot deploy "$TARGET:repos/emberfall/source/"
```

3. On the host, build a new tag from the small runtime directory. Confirm space and the current image tag and wait for players to finish. **Replacement terminates all active runs.** Retain the old image until verified. Use a fresh tag for each change.

```sh
cd ~/repos/emberfall
old=$(docker inspect -f '{{.Config.Image}}' emberfall-godot)
printf 'Rollback image: %s\n' "$old"
tag="emberfall-godot:$(date -u +%Y%m%d%H%M%S)"
docker build -t "$tag" runtime
docker stop emberfall-godot && docker rm emberfall-godot && METRICS_PATH=$HOME/repos/marktai.com/frontend/emberfall/admin/live sh run.sh "$tag"
```

4. From the build machine upload the Web export to the mounted directory. No nginx restart is needed just for assets. Do not use `--delete` on the shared frontend.

```sh
rsync -az --delay-updates dist/web/ "$TARGET:repos/marktai.com/frontend/emberfall/"
```

5. Test `curl -fsSI https://emberfall.marktai.com/` and `curl -fsSI --compressed https://emberfall.marktai.com/index.wasm`. Open the homepage, choose Host co-op, use Invite, join in another profile, ready both, vote, and confirm both enter combat with WebSocket status 101. Check logs and container restarts. To roll back, replace the game container with `sh run.sh "$old"` after stopping/removing only that container, and restore the matching prior Web files. Repeat the checks.

## Change nginx only if routing changes

`deploy/emberfall.server` mirrors `~/repos/marktai.com/nginx/conf.d/emberfall.server`. The running container now bind-mounts this individual file. Verify the mount before changing it. See `deploy/NGINX.md` (also installed as `~/repos/marktai.com/nginx/CONTEXT.md`).
