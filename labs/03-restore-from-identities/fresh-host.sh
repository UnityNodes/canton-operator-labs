#!/usr/bin/env bash
. "$(cd "$(dirname "$0")/../.." && pwd)/lib/common.sh"
. "$LABS_ROOT/lib/localnet.sh"

[ "$(state_get lab03-broken)" = 1 ] || die "run ./lab 03 break first"
say "emptying app-user's databases again, as on a new host"
docker stop -t 60 splice canton >/dev/null 2>&1 || true
for db in participant-app-user validator-app-user; do
  pg postgres "DROP DATABASE IF EXISTS \"$db\" WITH (FORCE)" >/dev/null
  pg postgres "CREATE DATABASE \"$db\"" >/dev/null
done
say "done; splice and canton are stopped"
