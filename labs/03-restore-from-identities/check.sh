#!/usr/bin/env bash
. "$(cd "$(dirname "$0")/../.." && pwd)/lib/common.sh"
. "$LABS_ROOT/lib/localnet.sh"
. "$LABS_ROOT/lib/localnet-api.sh"

VERSION="$(state_get lab03-version)"
[ -n "$VERSION" ] || die "run ./lab 03 setup first"
[ "$(state_get lab03-broken)" = 1 ] || die "run ./lab 03 break first; there is nothing to fix yet"
failed=0
pass() { ok "$1"; }
fail() { bad "$1"; failed=1; }
namespace() { printf '%s' "${1##*::}"; }
identifier() { local id="${1#PAR::}"; printf '%s' "${id%%::*}"; }

old_participant="$(state_get lab03-participant)"
old_party="$(state_get lab03-party)"
old_balance="$(state_get lab03-balance)"

say "checking the node"
if node_ready; then
  pass "app-user's validator, Scan and the SV app answer as ready"
else
  if docker logs splice --since 30m 2>&1 | grep -c 'Secret has already been used' >/dev/null; then
    fail "app-user's validator stops on 'Secret has already been used': on empty databases it tried to onboard as a new validator instead of restoring from the identities backup"
  else
    fail "app-user's validator, Scan or the SV app is not ready"
  fi
  echo; say "not fixed yet"; exit 1
fi

participant="$(participant_id app-user || true)"
if [ -z "$participant" ]; then
  fail "could not read app-user's participant id"
elif [ "$(namespace "$participant")" != "$(namespace "$old_participant")" ]; then
  fail "app-user's participant is $participant, under a new namespace: the node onboarded as a new validator instead of restoring from the identities backup, so its party and coin are not on it. ./lab 03 fresh-host empties its databases again"
elif [ "$participant" = "$old_participant" ]; then
  fail "app-user's participant kept the identifier of the lost one ($participant); the restore needs one never used before"
else
  pass "app-user's participant is $participant: the namespace of the backup under a new identifier"
fi

party="$(wallet_call app-user GET wallet/user-status 2>/dev/null | sed -n 's/.*"party_id":"\([^"]*\)".*/\1/p' || true)"
[ "$party" = "$old_party" ] && pass "app-user's validator party is the one it had before the host was lost" \
  || fail "app-user's validator party is '${party:-none}', before the loss it was $old_party"

balance="$(wallet_balance app-user 2>/dev/null || true)"
if balance_kept "$balance" "$old_balance"; then
  pass "app-user holds $balance CC, at least the $old_balance it held before the host was lost"
else
  fail "app-user holds '${balance:-nothing}' CC, before the loss it held $old_balance"
fi

if docker inspect canton --format '{{range .Config.Env}}{{println .}}{{end}}' | grep -Ec 'enable-repair-commands *= *"?(yes|true|on)' >/dev/null; then
  fail "the participant still runs with repair commands enabled; the docs switch them off once the validator is up"
else
  pass "the participant runs without repair commands"
fi
if docker inspect splice --format '{{range .Config.Env}}{{println .}}{{end}}' | grep -c 'participant-bootstrapping-dump' >/dev/null; then
  fail "the validator still starts with the identities import; that belongs to the start that restores, not to every start"
else
  pass "the validator starts without the identities import"
fi

if [ "$failed" = 0 ]; then
  say "restarting app-user's validator with its current settings, as any later restart would"
  started="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  localnet_compose "$VERSION" up -d --no-deps --force-recreate splice >/dev/null
  waited=0; mismatch=0
  until node_ready; do
    if docker logs splice --since "$started" 2>&1 | grep -c 'but identifier .* was expected' >/dev/null; then mismatch=1; break; fi
    [ "$waited" -ge "${LABS_READY_TIMEOUT:-480}" ] && break
    sleep 10; waited=$((waited + 10))
  done
  if [ "$mismatch" = 1 ]; then
    fail "after a restart the validator expects another participant identifier than the one it was restored with, and stops"
  elif node_ready && [ "$(participant_id app-user || true)" = "$participant" ]; then
    pass "after a restart app-user's validator comes back as $participant"
  else
    fail "app-user's validator did not come back within $((${LABS_READY_TIMEOUT:-480} / 60)) minutes of a restart; ./lab status and docker logs splice show why"
  fi
fi

if [ "$failed" = 0 ]; then
  sent=0
  for _ in $(seq 1 30); do
    wallet_call app-user POST wallet/tap '{"amount":"1"}' >/dev/null 2>&1 && { sent=1; break; }
    sleep 10
  done
  [ "$sent" = 1 ] && pass "app-user can submit a transaction" || fail "app-user's transactions are refused; docker logs splice shows why"
fi

echo
if [ "$failed" = 0 ]; then
  say "lab 03 passed"
  printf 'lab=03-restore-from-identities result=pass version=%s participant=%s at=%s\n' "$VERSION" "$(identifier "$participant")" "$(date -u +%FT%TZ)"
else
  say "not fixed yet"; exit 1
fi
