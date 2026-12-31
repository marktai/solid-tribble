#!/bin/sh
set -eu
image=${1:?Usage: run.sh emberfall-godot:TAG}
shift
if [ -n "${METRICS_PATH:-}" ]; then
    set -- "$@" -e METRICS_DIR=/stats --mount "type=bind,src=$METRICS_PATH,dst=/stats"
fi
docker run -d --name "${NAME:-emberfall-godot}" --restart unless-stopped \
    -p "127.0.0.1:${BIND_PORT:-18764}:9101" --memory=384m --pids-limit=96 \
    --read-only --tmpfs /tmp:rw,nosuid,size=32m \
    --log-opt max-size=3m --log-opt max-file=2 "$@" "$image"
