# Re-onboarding a validator from an identities backup

The host of a validator is lost together with its Postgres, and the database
cannot be restored. What is left is the identities backup the operator took
after onboarding. In this lab you bring the validator back on a new host, with
its party and its Canton Coin, through the Super Validators. Then you make sure
it still starts the next time someone restarts it.

You run this procedure once, under pressure, after the host is already gone.
This lab lets you do it once before that day.

**Time:** about 30 minutes, plus the first image pull.
**Version:** Splice 0.10.6 by default (`LAB03_VERSION`), 0.10.0 or newer.

From Splice 0.10.0 a participant refuses to hand out its private keys, so the
identities backup fails until key download is switched on. `setup` switches it
on for its own start only. Every later start runs with it off, which is what the
backup page recommends.

## The docs you work from

- [Disaster recovery](https://docs.canton.network/global-synchronizer/production-operations/validator-disaster-recovery), the section Recovery from an identities backup
- [Validator backups](https://docs.canton.network/global-synchronizer/production-operations/validator-backups), the section Backup of Node Identities

## LocalNet and `start.sh`

The docs restore a docker-compose validator with `start.sh`. LocalNet has no
`start.sh`, so the same flags have LocalNet forms:

| `start.sh` | LocalNet in this lab |
| --- | --- |
| `-P <new_participant_id>` | `APP_USER_PARTICIPANT_ID=<new_participant_id>` in `node.env` |
| `-i <node_identities_dump_file>` | `APP_USER_IDENTITIES_DUMP=<absolute path>` in `node.env`, and `-f labs/03-restore-from-identities/restore.yaml` on `./lab compose` |
| `./start.sh ...` | `./lab compose up -d canton splice` |

The restore start, which the steps and hint 3 come back to:

```bash
./lab compose -f labs/03-restore-from-identities/restore.yaml up -d canton splice
```

`./lab 03 setup` creates `node.env` with both names commented out; uncomment them
and set the values.

`restore.yaml` is the LocalNet copy of `compose-restore-from-id.yaml`, the file
`start.sh` adds for `-i`. The sponsor SV, party hint and migration id that
`start.sh` also takes are already set in LocalNet.

## Steps

1. `./lab 03 setup` starts LocalNet, gives `app-user` Canton Coin and saves
   app-user's identities backup to `backups/app-user-identities.json`. Run all
   `./lab` commands from the repository root.
2. `./lab 03 break` stops the nodes and empties app-user's participant and
   validator databases, as on a new host.
3. Bring app-user's validator back from the backup.
4. `./lab 03 check`.

## What `check` verifies

- app-user's validator, Scan and the SV app answer as ready.
- app-user's participant has the namespace from the backup under an identifier
  never used before. A node that comes up under a new namespace has onboarded
  as a new validator, and the old party and coin are not on it.
- app-user's validator party is the one it had before, and it holds at least
  the Canton Coin it held before.
- The participant runs without repair commands, and the validator starts
  without the identities import. Both belong to the start that restores.
- After a restart with the current settings, app-user's validator comes back
  with the same participant, and it can submit a transaction.

## Hints

Open one at a time.

<details>
<summary>1. Starting the nodes is not the fix</summary>

`./lab compose up -d canton splice` with nothing else does not bring
app-user's validator back. On empty databases it generates new keys and tries
to onboard as a new validator, and the SV refuses with `Secret has already been
used`. The docs say what that means: do not ask for a new secret, check the
configuration. Starting it that way may already have written new keys, so
`./lab 03 fresh-host` empties app-user's databases again before you restore.
</details>

<details>
<summary>2. Why a new participant id</summary>

The backup holds the namespace key, and a participant id is an identifier plus
that namespace. The lost participant used the identifier `participant`, so the
same identifier on the same namespace would be the lost participant's id. The
docs ask for one never used before, in one line next to `-P`. Pick any other
string.
</details>

<details>
<summary>3. The restore start</summary>

Set both settings in `node.env` (the table above), then:

```bash
./lab compose -f labs/03-restore-from-identities/restore.yaml up -d canton splice
```

The validator imports the keys, moves app-user's party to the new participant
and asks Scan for the contracts the party is a stakeholder of. The balance
comes back a minute or two after the wallet answers. `docker logs splice`
names any setting it rejects.

On a validator that hosts other users, they have to onboard again, and their
coin and CNS entries come back. LocalNet's app-user validator has only its own
user.
</details>

<details>
<summary>4. After the restore</summary>

The docs say to keep passing `-P` on every later start, and the restore turns
on the participant's repair service, which has to be off in normal running.
`restore.yaml` is what turns repair commands on, so leave it out of every later
start. Keep `APP_USER_PARTICIPANT_ID` in `node.env`:

```bash
./lab compose up -d --force-recreate canton splice
```

If `APP_USER_PARTICIPANT_ID` is missing, the validator stops with
`Node has identity ..., but identifier participant was expected`.
</details>

## Clean up

`./lab down` stops LocalNet and deletes its volumes. The identities backup in
`backups/` holds app-user's private keys. They are LocalNet keys, but delete the
file anyway, the way you would delete a real one: `rm backups/app-user-identities.json`.
