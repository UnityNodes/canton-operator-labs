#!/usr/bin/env bash
. "$(cd "$(dirname "$0")/../.." && pwd)/lib/common.sh"
. "$LAB_DIR/lib.sh"

[ "$(state_get lab04-broken)" = 1 ] || die "run ./lab 04 break first; there is nothing to fix yet"
failed=0
pass() { ok "$1"; }
fail() { bad "$1"; failed=1; }

say "checking your node"
for c in canton-user splice-user; do
  [ "$(container_health "$c")" = healthy ] && pass "$c is healthy" || fail "$c is $(container_health "$c")"
done
if node_answers; then
  pass "app-user's validator answers on readyz (it did so while it was broken, too)"
else
  fail "app-user's validator does not answer on readyz"
fi

network="$(active_synchronizer sv 2>/dev/null || true)"
mine="$(active_synchronizer app-user 2>/dev/null || true)"
if [ -n "$network" ] && [ "$mine" = "$network" ]; then
  pass "your participant is on the synchronizer the network runs (...::$(synchronizer_suffix "$network"))"
else
  fail "your participant is on ...::$(synchronizer_suffix "${mine:-none}"), the network runs ...::$(synchronizer_suffix "${network:-unknown}")"
fi

participant="$(participant_id app-user 2>/dev/null || true)"
[ -n "$participant" ] && [ "$participant" = "$(state_get lab04-participant)" ] \
  && pass "it is the same participant as before the upgrade" \
  || fail "the participant is '${participant:-none}', before the upgrade it was $(state_get lab04-participant)"

party="$(node_party 2>/dev/null || true)"
[ -n "$party" ] && [ "$party" = "$(state_get lab04-party)" ] \
  && pass "app-user's party is the one it had before the upgrade" \
  || fail "app-user's party is '${party:-none}', before the upgrade it was $(state_get lab04-party)"

balance="$(node_balance 2>/dev/null || true)"
want="$(state_get lab04-balance)"
if balance_kept "$balance" "$want"; then
  pass "app-user holds $balance CC, at least the $want it held before the upgrade"
else
  fail "app-user holds '${balance:-nothing}' CC, before the upgrade it held $want"
fi

sent=0
for _ in 1 2 3; do
  node_api POST wallet/tap '{"amount":"1"}' >/dev/null 2>&1 && { sent=1; break; }
  sleep 10
done
[ "$sent" = 1 ] && pass "app-user can submit a transaction" || fail "app-user's transactions still fail"

echo
if [ "$failed" = 0 ]; then
  say "lab 04 passed"
  printf 'lab=04-missed-network-upgrade result=pass version=%s synchronizer=%s at=%s\n' "$(node_version)" "$(synchronizer_suffix "$network")" "$(date -u +%FT%TZ)"
else
  say "not fixed yet"; exit 1
fi
