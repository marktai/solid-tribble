#!/bin/zsh
set -eu
unsetopt BG_NICE
cd "${0:A:h}"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export PORT=8080
export HOST=$(node -e '
  const devices = Object.entries(require("node:os").networkInterfaces())
  const addresses = devices.filter(([name])=>/^en\d+$/.test(name)).flatMap(([,entries])=>entries)
  const lan = addresses.find(entry=>entry.family==="IPv4" && !entry.internal && /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(entry.address))
  if(lan)process.stdout.write(lan.address)
')
if [[ -z "$HOST" ]]; then
  echo 'No private LAN address found. Connect to Wi-Fi or Ethernet and try again.' >&2
  exit 1
fi
base="http://${HOST}:${PORT}/"
invite="${base}?room=$(uuidgen)"
node server.js &
server_pid=$!
trap 'kill "$server_pid" 2>/dev/null || true' EXIT
for attempt in {1..50}; do
  kill -0 "$server_pid" 2>/dev/null || { wait "$server_pid"; exit 1; }
  if curl -fsS --noproxy '*' --max-time 1 "$base" 2>/dev/null | grep -q '<title>Emberfall'; then
    echo "Invite players on your Wi-Fi: $invite"
    echo 'Wait for friends to join before clicking Ready. Press Control-C to stop hosting.'
    open "$invite" || echo 'Open the invite link manually.'
    wait "$server_pid"
    exit 0
  fi
  sleep 0.1
done
echo 'Emberfall did not start on port 8080.' >&2
exit 1
