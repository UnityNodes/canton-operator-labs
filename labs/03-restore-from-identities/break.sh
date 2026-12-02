#!/usr/bin/env bash
. "$(cd "$(dirname "$0")/../.." && pwd)/lib/common.sh"
. "$LABS_ROOT/lib/localnet.sh"
. "$LABS_ROOT/lib/localnet-api.sh"

VERSION="$(state_get lab03-version)"
[ -n "$VERSION" ] || die "run ./lab 03 setup first"
[ -s "$LABS_ROOT/backups/app-user-identities.json" ] || die "the identities backup is missing; run ./lab 03 setup again"

say "the host of app-user's validator is lost, and its Postgres with it"
docker stop -t 60 splice canton >/dev/null
for db in participant-app-user validator-app-user; do
  pg postgres "DROP DATABASE IF EXISTS \"$db\" WITH (FORCE)" >/dev/null
  pg postgres "CREATE DATABASE \"$db\"" >/dev/null
done
state_set lab03-broken 1

cat <<MSG

app-user's validator is gone, and so are its participant and validator
databases. The databases you see now are empty, like those of a new host.
LocalNet runs every node in the same two containers, so they are stopped too.

Bring app-user's validator back on the empty databases, with its party and
its Canton Coin, using the identities backup in
$LABS_ROOT/backups/app-user-identities.json. This page is what an operator has:

  https://docs.canton.network/global-synchronizer/production-operations/validator-disaster-recovery

LocalNet has no start.sh. Read the README of this lab for how its flags map
onto ./lab compose.

When you think it is fixed, run: ./lab 03 check
MSG
