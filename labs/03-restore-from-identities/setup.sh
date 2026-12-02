#!/usr/bin/env bash
. "$(cd "$(dirname "$0")/../.." && pwd)/lib/common.sh"
. "$LABS_ROOT/lib/localnet.sh"
. "$LABS_ROOT/lib/localnet-api.sh"

VERSION="${LAB03_VERSION:-0.9.2}"
valid_version "$VERSION" || die "LAB03_VERSION must be a Splice version like 0.9.2"
version_at_least "$VERSION" 0.10.0 && die "lab 03 runs on Splice 0.9.x: from 0.10.0 the identities backup needs key download switched on first, which this lab does not set up yet"

reset_previous_localnet "$VERSION"
rm -rf "$LABS_STATE" "$LABS_ROOT/node.env"
state_set lab-compose "$LAB_DIR/node.yaml"

localnet_up "$VERSION"
say "giving app-user Canton Coin"
balance=0
for _ in $(seq 1 36); do
  wallet_call app-user POST wallet/tap '{"amount":"500"}' >/dev/null 2>&1 || { sleep 10; continue; }
  for _ in $(seq 1 15); do
    balance="$(wallet_balance app-user 2>/dev/null || true)"
    [ -n "$balance" ] && [ "${balance%%.*}" -gt 0 ] && break 2
    sleep 2
  done
done
[ "${balance%%.*}" -gt 0 ] || die "app-user received no Canton Coin within 6 minutes; check ./lab status"

say "taking the identities backup of app-user's validator"
mkdir -p "$LABS_ROOT/backups"
dump="$LABS_ROOT/backups/app-user-identities.json"
token="$(localnet_token ledger-api-user "$(node_audience app-user)")"
docker exec splice wget -q -O - --header "Authorization: Bearer $token" \
  "http://localhost:2903/api/validator/v0/admin/participant/identities" > "$dump" \
  || die "could not read app-user's identities from its validator"
chmod 644 "$dump"
participant="$(sed -n 's/^{"id":"\([^"]*\)".*/\1/p' "$dump")"
[ -n "$participant" ] || die "the identities backup holds no participant id; docker logs splice shows why"
party="$(wallet_call app-user GET wallet/user-status | sed -n 's/.*"party_id":"\([^"]*\)".*/\1/p')"
[ -n "$party" ] || die "could not read app-user's party id"

state_set lab03-version "$VERSION"
state_set lab03-participant "$participant"
state_set lab03-party "$party"
state_set lab03-balance "$balance"

cat >"$LABS_ROOT/node.env" <<ENV
# Settings for the restore in lab 03: KEY=value, no quotes.
# Uncomment both. The dump path must be absolute.
# APP_USER_PARTICIPANT_ID=participant-dr-1
# APP_USER_IDENTITIES_DUMP=$dump
ENV

cat <<MSG

LocalNet runs Splice $VERSION. app-user's validator holds $balance CC.

  participant  $participant
  party        $party

Its identities backup is in $dump, the way an operator keeps
one outside the host after onboarding. Settings go in $LABS_ROOT/node.env (created now, with the two names
commented out), the way a docker-compose validator keeps them in .env.

Next, the host is lost together with its Postgres. Run: ./lab 03 break
MSG
