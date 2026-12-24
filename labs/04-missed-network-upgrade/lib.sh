#!/usr/bin/env bash
. "$LABS_ROOT/lib/localnet.sh"
. "$LABS_ROOT/lib/localnet-api.sh"

OLD_VERSION=0.9.4
NEW_VERSION=0.10.6
NEW_PROTOCOL=37

node_api() {
  local method="$1" path="$2" body="${3:-}" token
  token="$(localnet_token app-user "$(node_audience app-user)")"
  if [ "$method" = POST ]; then
    docker exec splice-user wget -q -O - --header "Authorization: Bearer $token" --header "Content-Type: application/json" \
      --post-data "$body" "http://localhost:2903/api/validator/v0/$path"
  else
    docker exec splice-user wget -q -O - --header "Authorization: Bearer $token" "http://localhost:2903/api/validator/v0/$path"
  fi
}

node_balance() { node_api GET wallet/balance | sed -n 's/.*"effective_unlocked_qty":"\([^"]*\)".*/\1/p'; }
node_party() { node_api GET wallet/user-status | sed -n 's/.*"party_id":"\([^"]*\)".*/\1/p'; }
node_answers() { docker exec splice-user wget -q -O /dev/null http://localhost:2903/api/validator/readyz 2>/dev/null; }
node_version() {
  docker exec splice-user wget -q -O - http://localhost:2903/api/validator/version 2>/dev/null | sed -n 's/.*"version":"\([^"]*\)".*/\1/p'
}

active_synchronizer() {
  pg "participant-$1" "SELECT physical_synchronizer_id FROM participant.par_synchronizer_connection_configs WHERE status = 'A'"
}
synchronizer_suffix() { printf '%s' "${1##*::}"; }

sv_api() {
  local token; token="$(localnet_token ledger-api-user https://canton.network.global)"
  if [ $# -gt 1 ]; then
    docker exec splice wget -q -O - --header "Authorization: Bearer $token" --header "Content-Type: application/json" \
      --post-data "$2" "http://localhost:5014/api/sv/$1"
  else
    docker exec splice wget -q -O - --header "Authorization: Bearer $token" "http://localhost:5014/api/sv/$1"
  fi
}

wait_container() {
  wait_healthy "$1" "${2:-900}" || die "$1 did not become healthy; docker logs $1 shows why"
}

fund_node() {
  local balance=0
  for _ in $(seq 1 36); do
    node_api POST wallet/tap '{"amount":"500"}' >/dev/null 2>&1 || { sleep 10; continue; }
    for _ in $(seq 1 15); do
      balance="$(node_balance 2>/dev/null || true)"
      [ -n "$balance" ] && [ "${balance%%.*}" -gt 0 ] && { printf '%s' "$balance"; return 0; }
      sleep 2
    done
  done
  return 1
}
