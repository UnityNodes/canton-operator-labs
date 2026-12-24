#!/usr/bin/env bash
. "$(cd "$(dirname "$0")/../.." && pwd)/lib/common.sh"
. "$LABS_ROOT/lib/localnet.sh"
. "$LABS_ROOT/lib/localnet-api.sh"

FROM="${LAB01_FROM:-0.10.6}"
TO="${LAB01_TO:-0.11.0}"
valid_version "$FROM" && valid_version "$TO" || die "LAB01_FROM and LAB01_TO must be Splice versions like 0.10.6"

reset_previous_localnet "$FROM"
rm -rf "$LABS_STATE" "$LABS_ROOT/node.env"

mkdir -p "$LABS_ROOT/backups"
if [ -n "$(ls -A "$LABS_ROOT/backups" 2>/dev/null)" ]; then
  aside="$LABS_ROOT/backups-previous-$(date +%s)"
  mv "$LABS_ROOT/backups" "$aside"
  mkdir -p "$LABS_ROOT/backups"
  say "moved the backups of an earlier run to $aside, so they are not mistaken for this run's"
fi

if ! version_at_least "$FROM" 0.11.0 && version_at_least "$TO" 0.11.0; then
  say "using the BFT sequencer on $FROM, the only one $TO still starts with"
  conf="$(localnet_dir "$TO")/conf/canton"
  mkdir -p "$LABS_STATE/bft-conf"
  cp -r "$conf/sv" "$conf/app-provider" "$LABS_STATE/bft-conf/"
  for node in sv app-provider; do
    sed '/init\.identity\.identifier\.name/d' "$conf/$node/app.conf" > "$LABS_STATE/bft-conf/$node/app.conf"
  done
  state_set lab01-from-compose "$LAB_DIR/bft-sequencer.yaml"
  state_set lab-compose "$LAB_DIR/bft-sequencer.yaml"
fi

localnet_up "$FROM"
say "giving app-user some Canton Coin, so there is data the rollback must keep"
balance=0
for _ in $(seq 1 36); do
  wallet_call app-user POST wallet/tap '{"amount":"250"}' >/dev/null 2>&1 || { sleep 10; continue; }
  for _ in $(seq 1 15); do
    balance="$(wallet_balance app-user 2>/dev/null || true)"
    [ -n "$balance" ] && [ "${balance%%.*}" -gt 0 ] && break 2
    sleep 2
  done
done
[ "${balance%%.*}" -gt 0 ] || die "app-user received no Canton Coin within 6 minutes; check ./lab status"

state_set lab01-from "$FROM"
state_set lab01-to "$TO"
state_set lab01-balance "$balance"
state_set lab01-participant-rank "$(pg participant-app-user 'SELECT max(installed_rank) FROM participant.flyway_schema_history')"
state_set lab01-validator-rank "$(pg validator-app-user 'SELECT max(installed_rank) FROM validator.flyway_schema_history')"

cat <<MSG

LocalNet runs Splice $FROM. app-user holds $balance CC.

Your node is about to be upgraded to $TO. Before that, take the backups you
would need to undo it, the way the validator backup page describes, and put
them in $LABS_ROOT/backups/.

  https://docs.canton.network/global-synchronizer/production-operations/validator-backups

LocalNet keeps every node's database in one Postgres container named postgres
(user cnadmin). The databases are listed by:

  docker exec postgres psql -U cnadmin -d postgres -Atc "SELECT datname FROM pg_database WHERE datname NOT IN ('postgres','template0','template1')"

When your backups are in place, run: ./lab 01 break
MSG
