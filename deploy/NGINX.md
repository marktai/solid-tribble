# Shared nginx: Emberfall context

This note concerns `emberfall.marktai.com` only. Read `~/repos/emberfall/CONTEXT.md` for the game release and rollback procedure. The nginx project also serves other websites. Preserve local edits in this repo and do not replace the entire config directory.

- Live nginx: Docker container `marktaicom_nginx_1`, image `marktai/nginx`, host networking on ports 80/443. The OS-level nginx and `/etc/nginx` on the host are not the live proxy. Verify container names and mounts with Docker if the stack has been recreated.
- Source: `~/repos/marktai.com/nginx/conf.d/emberfall.server`. Runtime: `/etc/nginx/conf.d/emberfall.server` inside the container. There is now a **single-file bind mount**. Preserve the mounted inode; atomic renames can leave the old version mounted. Do not `docker cp` over the mount. Verify the container reads the same bytes before reloading.
- Preview: `/next/` serves `frontend/emberfall/next/`; `/next/play` upgrades to the separate `emberfall-loot` backend at `127.0.0.1:18765`. Root `/play` uses the previous protocol. Do not interchange them.
- TLS: the existing `marktai.com` wildcard certificate in the container's `/etc/letsencrypt` mount. Do not replace certificates or copy private keys into any repo. Preserve the HTTP challenge include, TLS and redirect.
- Static: host `~/repos/marktai.com/frontend/emberfall/` is under an existing frontend bind mount, not part of the game image. WSS `/play` → `127.0.0.1:18764` → `emberfall-godot:9101`. The static root and WebSocket origin must match the public hostname.

For a proxy change, compare the running and source configs, back up the previous file outside `conf.d`, and edit only the Emberfall vhost. From `~/repos/marktai.com`, after reviewing the diff:

```sh
docker exec marktaicom_nginx_1 cat /etc/nginx/conf.d/emberfall.server | cmp - nginx/conf.d/emberfall.server
docker exec marktaicom_nginx_1 nginx -t && docker exec marktaicom_nginx_1 nginx -s reload
```

If validation fails, restore the previous file in both locations. Do not reload an invalid config. `nginx -s reload` gracefully restarts workers without bouncing the shared container. Verify the HTTP redirect, HTTPS index, compressed JS and WASM MIME types, and two-player browser entry. Keep the reviewed vhost mirrored in the game repo at `deploy/emberfall.server`. No proxy edit is required for normal game updates.
