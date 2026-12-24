#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
. lib/common.sh
. lib/localnet.sh

LAB_YES=1 ./lab 04 setup
./lab 04 break
for c in canton-user splice-user; do
  [ "$(container_health "$c")" = healthy ] || { echo "e2e: $c is not healthy, but the lab says monitoring shows nothing"; exit 1; }
done
docker logs canton-user 2>&1 | grep -c 'is not supported by this node' >/dev/null || { echo "e2e: the reason is not in the participant log"; exit 1; }
if out="$(./lab 04 check 2>&1)"; then echo "e2e: check passed on the broken node, which it must not"; exit 1; fi
printf '%s\n' "$out" | grep -q FAIL || { echo "e2e: check failed without reporting a FAIL line"; printf '%s\n' "$out"; exit 1; }
printf '%s\n' "$out"

printf 'APP_USER_SPLICE_VERSION=0.10.6\n' > node.env
./lab compose up -d canton-user splice-user
wait_healthy splice-user 900
./lab 04 check
echo "e2e: lab 04 passed"
