#!/usr/bin/env bash
. "$(cd "$(dirname "$0")/../.." && pwd)/lib/common.sh"
. "$LAB_DIR/lib.sh"

[ -n "$(state_get lab04-balance)" ] || die "run ./lab 04 setup first"
[ -z "$(state_get lab04-broken)" ] || die "the network upgrade has already happened; run ./lab 04 setup to start over"

in_seconds() { date -u -d "@$(($(date +%s) + $1))" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -r "$(($(date +%s) + $1))" +%Y-%m-%dT%H:%M:%SZ; }
freeze="$(in_seconds 60)"
upgrade="$(in_seconds 300)"

dso="$(sv_api v1/dso)" || die "the SV app did not return the DSO rules; docker logs splice shows why"
sv_party="$(printf '%s' "$dso" | grep -o '"sv_party_id":"[^"]*"' | head -1 | cut -d'"' -f4)"
[ -n "$sv_party" ] || die "could not read the Super Validator's party"
request="$(printf '%s' "$dso" | awk -v freeze="$freeze" -v upgrade="$upgrade" -v protocol="$NEW_PROTOCOL" -v party="$sv_party" "$(cat "$LAB_DIR/vote.awk")")"
[ -n "$request" ] || die "could not build the vote from the DSO rules"

say "the Super Validators vote for a logical synchronizer upgrade to protocol version $NEW_PROTOCOL at $upgrade"
sv_api v0/admin/sv/voterequest/create "$request" >/dev/null || die "the vote was not accepted; docker logs splice shows why"

say "waiting for the upgrade, about 6 minutes"
waited=0
until [ "$(synchronizer_suffix "$(active_synchronizer sv)")" = "$NEW_PROTOCOL-1" ]; do
  [ "$waited" -ge 900 ] && die "the network did not move to protocol version $NEW_PROTOCOL within 15 minutes; docker logs splice shows why"
  sleep 10; waited=$((waited + 10))
done
sleep 45
[ "$(synchronizer_suffix "$(active_synchronizer app-user)")" != "$NEW_PROTOCOL-1" ] || die "your node followed the upgrade, which it must not on $(node_version)"
if node_api POST wallet/tap '{"amount":"1"}' >/dev/null 2>&1; then die "your node still accepts transactions, which it must not"; fi
state_set lab04-broken 1

cat <<MSG

The network upgrade is done and the network runs. Users of your validator say
their transfers hang and then fail with an error. Your monitoring shows nothing:
the containers are healthy and the validator answers on readyz.

Find out why, and get the node working again with its party and its coin.
These pages are what an operator has:

  https://docs.canton.network/global-synchronizer/production-operations/logical-synchronizer-upgrade
  https://docs.canton.network/global-synchronizer/production-operations/validator-upgrades
  https://docs.canton.network/global-synchronizer/production-operations/validator-disaster-recovery

Your node is the containers canton-user and splice-user. Its version is in
$LABS_ROOT/node.env. Apply a change with:

  ./lab compose up -d canton-user splice-user

When you think it is fixed, run: ./lab 04 check
MSG
