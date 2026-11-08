#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
. lib/common.sh
. lib/localnet.sh
. lib/localnet-api.sh

LAB_YES=1 ./lab 03 setup
./lab 03 break
started="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
./lab compose up -d canton splice
for _ in $(seq 1 60); do
  docker logs splice --since "$started" 2>&1 | grep -c 'Secret has already been used' >/dev/null && break
  sleep 10
done
docker logs splice --since "$started" 2>&1 | grep -c 'Secret has already been used' >/dev/null \
  || { echo "e2e: a plain start on empty databases did not fail on the used onboarding secret"; exit 1; }
if out="$(./lab 03 check 2>&1)"; then echo "e2e: check passed on a node that lost its identity, which it must not"; exit 1; fi
printf '%s\n' "$out" | grep -q FAIL || { echo "e2e: check failed without reporting a FAIL line"; printf '%s\n' "$out"; exit 1; }

./lab 03 fresh-host
printf 'APP_USER_PARTICIPANT_ID=app-user-restored\nAPP_USER_IDENTITIES_DUMP=%s\n' "$PWD/backups/app-user-identities.json" > node.env
./lab compose -f labs/03-restore-from-identities/restore.yaml up -d canton splice
ensure_node_ready
want="$(state_get lab03-balance)"
for _ in $(seq 1 30); do
  balance_kept "$(wallet_balance app-user 2>/dev/null || true)" "$want" && break
  sleep 10
done
./lab compose up -d --force-recreate canton splice
ensure_node_ready
./lab 03 check
echo "e2e: lab 03 passed"
