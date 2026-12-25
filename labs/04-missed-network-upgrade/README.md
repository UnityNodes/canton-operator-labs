# A validator that missed a network upgrade

The network moves to a new protocol version, and your validator still runs an
older release. Your monitoring stays quiet: the containers are healthy, nothing
restarts, and the validator answers on `readyz`. But every transaction fails.

In this lab you run a validator through a logical synchronizer upgrade (LSU) it
is not ready for, find out what happened, and bring it back with its party and
its Canton Coin.

**Time:** about 40 minutes, most of it waiting for nodes to start, plus the first image pull.
**Memory:** 14 GB for Docker. This lab runs the network and your node side by side.
**Versions:** the network moves from Splice 0.9.4 to 0.10.6, your node stays on 0.9.4.

## The docs you work from

- [Logical synchronizer upgrades](https://docs.canton.network/global-synchronizer/production-operations/logical-synchronizer-upgrade)
- [Validator upgrades](https://docs.canton.network/global-synchronizer/production-operations/validator-upgrades)
- [Disaster recovery](https://docs.canton.network/global-synchronizer/production-operations/validator-disaster-recovery)

## What runs

Unlike the other labs, your node has its own containers here.

| Containers | What it is | Version |
| --- | --- | --- |
| `canton`, `splice` | The network: Super Validator, sequencer, Scan | 0.10.6 after `setup` |
| `canton-user`, `splice-user` | Your validator, `app-user` | `APP_USER_SPLICE_VERSION` in `node.env` |
| `postgres` | The databases of both | |

There is no web UI and no port on your machine in this lab.

## Steps

1. `./lab 04 setup` starts the network and your node on 0.9.4, gives `app-user`
   Canton Coin, then upgrades the network's own nodes to 0.10.6.
2. `./lab 04 break` lets the Super Validator vote for an upgrade to protocol
   version 37 and waits until it has happened.
3. Find out why your node refuses transactions, and fix it.
4. `./lab 04 check`.

## What `check` verifies

- `canton-user` and `splice-user` are healthy and the validator answers on `readyz`.
- Your participant is on the same physical synchronizer as the network.
- It is the same participant with the same party, and `app-user` holds at least
  the balance it had before the upgrade. A node set up from scratch does not pass.
- `app-user` can submit a transaction.

## Hints

Open one at a time.

<details>
<summary>1. Where to look</summary>

Not at the health status. Read the warnings and errors of the participant:

```bash
docker logs canton-user 2>&1 | grep -E '"level":"(WARN|ERROR)"' | cut -c1-600
```

One of them was there minutes before the upgrade.
</details>

<details>
<summary>2. What the message means</summary>

A physical synchronizer runs one protocol version. The end of its id shows it:
`::36-0` is protocol version 36, `::37-1` is protocol version 37. Splice 0.9.4
knows protocol versions up to 36. At the upgrade time the network moved to
`::37-1`, and your participant could not follow it.
</details>

<details>
<summary>3. The fix</summary>

Set `APP_USER_SPLICE_VERSION=0.10.6` in `node.env`, the version the network runs,
and start your node again on the same databases:

```bash
./lab compose up -d canton-user splice-user
```

The participant catches up on the old synchronizer first, then moves to the new
one by itself.
</details>

<details>
<summary>4. Why you should not wait with it</summary>

This works because the old synchronizer still answers. The Super Validators
remove it 30 days after an upgrade. After that a newer version alone does not
help: the participant keeps trying to reach a sequencer that is gone, and the way
back is the identities backup, which is [lab 03](../03-restore-from-identities).
</details>

## Clean up

`./lab down` stops everything and deletes the volumes.
