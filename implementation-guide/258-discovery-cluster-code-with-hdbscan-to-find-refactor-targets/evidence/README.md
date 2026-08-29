# Task 258 pipeline — how to run it

Procedure only. The rationale for every choice below is in `../c-design-plan.md`.

## Why three commands and not one

The Bash tool's sandbox puts the process in a network namespace with no route to host
loopback, and a sandboxed process cannot spawn an unsandboxed child. The embedding
stage is the only one that needs the network, so it cannot be folded into `run`.
Verified directly: `curl http://127.0.0.1:8082/health` exits 7 sandboxed and returns
HTTP 200 unsandboxed.

```
./run --extract                 # sandboxed
./embed.py perl                 # UNSANDBOXED — the only stage with network reach
./embed.py markdown             # UNSANDBOXED
./run --cluster-and-report      # sandboxed
```

`run` never invokes `embed.py`. `embed.py` takes no path arguments and reads nothing
from the environment: it derives its own run directory, so it cannot be pointed at an
arbitrary file to POST somewhere.

## Prerequisites

Six llama.cpp instances serving all-MiniLM-L6-v2 on `127.0.0.1:8082`–`8087`. Their not
running is this machine's ordinary state — `embed.py` probes first and exits 7 with an
*unavailable* verdict recorded in `endpoints.json`, which is a different outcome from a
failure and is reported as such.

## What is regenerated and what is committed

| | Where | Committed |
|---|---|---|
| `units.jsonl`, `vectors.npy`, `ids.json`, `tokens.jsonl`, `labels.json`, `endpoints.json`, `reconcile-*.json` | `CWF::Common::scratch_dir(258)/<corpus>/` | no |
| `report.md` | this directory | **yes** |

`report.md` is the single write outside the scratch directory in the whole pipeline.

`run --extract` unlinks every artefact for the corpus — `units.jsonl` included — before
extracting, so neither a stale vector file nor a stale *corpus* can survive a failed
run. `units.jsonl` matters most: it is the head of the stamp chain, so nothing
downstream can detect it.

The stage stamps in `ids.json` cover the case the unlink cannot: re-running `embed`
alone against a regenerated `units.jsonl`. Under the three-command procedure that is
expected operator behaviour rather than an unusual event, which is why both defences
exist. Both halves are checked — `input_stamp` against `units.jsonl` and
`vectors_stamp` against `vectors.npy`.

The scratch leaf is created `0700` and every stage asserts, before reading, that it is
a real directory owned by this user with no group or other bits. `mkdir -p` succeeds
silently on a directory it did not create, and the path under a world-writable `/tmp`
is fully predictable — and `units.jsonl` is what `report.py` renders into a committed
artefact, so a planted scratch file would be a route for chosen text into a document
later readers ingest.

## Gates

- `run --cluster-and-report` runs `cluster.py --self-test` first and aborts on failure.
  The three oracles are the only defence against a silently-wrong hand-rolled HDBSCAN.
- `report.py` runs the NFR4 sweep over the **rendered document before writing it**, so
  a violation means no file is published — not a published file plus a non-zero exit.
  `run` then re-runs `report.py --sweep` against what landed on disk as independent
  verification.
- `test-sweep.py` is the sweep's own negative test: it asserts the sweep FAILS on the
  fence-breakout shape that once shipped. A sweep never seen to fail is a sweep not
  known to work.
- The Perl extractor's reconciliation trip fires *before* `units.jsonl` is written and
  removes any previous copy, so a corpus the scanner refused to certify never reaches
  the embedding stage.

## Backlog de-duplication (manual)

Before adding anything to `BACKLOG.md`, check the top candidates against the existing
backlog:

```
.cwf/scripts/command-helpers/backlog-manager list --all-items
```

`--all-items` is required: the default caps at 20 entries and prints titles only, so
the uncapped form is the only one that checks the whole backlog. New candidates go in
with `backlog-manager add --body-file=<path>` followed by `backlog-manager validate`.
Corroborations of an existing entry are recorded in `report.md` by slug, not appended
to `BACKLOG.md` — `backlog-manager modify` supports `--priority` only, so appending to
an entry's body would mean the hand-edit FR8 prohibits.
