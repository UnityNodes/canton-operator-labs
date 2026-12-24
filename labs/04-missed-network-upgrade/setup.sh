#!/usr/bin/env bash
. "$(cd "$(dirname "$0")/../.." && pwd)/lib/common.sh"
. "$LAB_DIR/lib.sh"

if [ "${LABS_SKIP_PREFLIGHT:-0}" != 1 ]; then
  [ "$(docker info --format '{{.MemTotal}}')" -ge 15032385536 ] \
    || die "this lab runs the network and your node side by side and needs 14 GB of memory for Docker; set LABS_SKIP_PREFLIGHT=1 to try with less"
fi

reset_previous_localnet "$NEW_VERSION"
rm -rf "$LABS_STATE" "$LABS_ROOT/node.env"

for version in "$OLD_VERSION" "$NEW_VERSION"; do
  conf="$(localnet_dir "$version")/conf"
  target="$LABS_STATE/node-conf/$version"
  mkdir -p "$target/canton" "$target/splice"
  cp -r "$conf/canton/app.conf" "$conf/canton/app-user" "$target/canton/"
  cp -r "$conf/splice/app-user" "$target/splice/"
  sed 's/address = canton$/address = canton-user/' "$conf/splice/app.conf" > "$target/splice/app.conf"
done
printf 'APP_USER_SPLICE_VERSION=%s\n' "$OLD_VERSION" > "$LABS_ROOT/node.env"
state_set standalone-compose "$LAB_DIR/compose.yaml"

say "starting the network and your node on Splice $OLD_VERSION (the first start pulls about 4 GB of images)"
state_set localnet-version "$NEW_VERSION"
state_set lab04-network-version "$OLD_VERSION"
localnet_compose "$NEW_VERSION" up -d >"$LABS_STATE/compose-up.log" 2>&1 || say "docker compose reported a problem; its output is in $LABS_STATE/compose-up.log"
wait_container splice
wait_container splice-user

say "giving app-user Canton Coin"
balance="$(fund_node)" || die "app-user received no Canton Coin within 6 minutes; docker logs splice-user shows why"
state_set lab04-balance "$balance"
state_set lab04-party "$(node_party)"
state_set lab04-participant "$(participant_id app-user)"

say "the network moves to Splice $NEW_VERSION, your node stays on $OLD_VERSION"
state_set lab04-network-version "$NEW_VERSION"
state_set standalone-compose "$LAB_DIR/compose.yaml
$LAB_DIR/successor.yaml"
localnet_compose "$NEW_VERSION" up -d --no-deps canton >/dev/null
wait_container canton
localnet_compose "$NEW_VERSION" up -d --no-deps splice >/dev/null
wait_container splice
node_answers || die "app-user's validator stopped answering; docker logs splice-user shows why"

cat <<MSG

Two parts run now:

  the network      canton, splice             Splice $NEW_VERSION
  your validator   canton-user, splice-user   Splice $OLD_VERSION, holds $balance CC

Your validator's version is in $LABS_ROOT/node.env, the way a docker-compose
validator keeps IMAGE_TAG in .env. Everything works.

The network has announced an upgrade. Run: ./lab 04 break
MSG
