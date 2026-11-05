# Hand changes for the v2.2 migration

The owner's decisions for the open items 303.3's mechanical pass left (Task 303.4, b- FR2),
and the what-and-why for any hand-changed task directory with no migration record (parent
FR7). Each decision is committed before the first hand change it governs.

## Measured set (303.4 f- Step 1, 2026-10-26)
- 27 v2.0 task directories (24 top-level, 3 under `1-chore-rollup`).
- 204 open `closure` items, all in `Finished` phases: `round-end-unusable` 138,
  `evidence-free` 43, `disposition-unverified` 15, `undecidable-heading` 6,
  `post-round-change` 2.
- No `phase-open` item; no open item in a v2.0 directory once renamed.

## Decision: v2.0 task directories (owner, 2026-10-26)
- **Means**: a rename script. Each phase file is renamed to its v2.1 name by the fixed
  table below, and its `Template Version` line is set to 2.1. No file is created, so a
  phase the task never had stays absent. The migration then takes them to v2.2 with the
  rest.
- **Format changes under parent FR9**: the renames, the header line, and (amended
  2026-10-26, owner) each plan file's `**Phase Set**` record, its names mapped through
  the table below in the same order. Nothing else in these files changes by hand.
- **Phase-set provenance** (amended 2026-10-26, owner): the plan file that carries each
  record moves from `a-plan.md` to `a-task-plan.md`, which validate reports as
  `carrier-changed`. The owner approves each of the 27 with `cwf-manage
  approve-phase-set`, and the approvals file is committed.

  | v2.0 | v2.1 |
  |---|---|
  | `a-plan.md` | `a-task-plan.md` |
  | `b-requirements.md` | `b-requirements-plan.md` |
  | `c-design.md` | `c-design-plan.md` |
  | `d-implementation.md` | `d-implementation-plan.md` |
  | `e-testing.md` | `e-testing-plan.md` |
  | `f-rollout.md` | `h-rollout.md` |
  | `g-maintenance.md` | `i-maintenance.md` |
  | `h-retrospective.md` | `j-retrospective.md` |

## Decision: closure items, all five classes (owner, 2026-10-26)
- **Means**: a reason line. The shipped migration is changed (subtask 303.4.1) so that a
  `reason:` settles a `closure` item only where the migration itself confirms, from the
  refusal's detail and the phase's history, that the phase closed before the rule
  refusing it. No phase file is edited and no review is claimed.
- Each reason is a fixed sentence per sub-cause, written by script, never typed by hand.
  The vocabulary below is provisional until 303.4.1 fixes its sub-cause names; it is
  amended here before any reason is written.

  | Sub-cause | Reason sentence |
  |---|---|
  | `round-end-unusable`, round record absent | closed before Task 302 added round records |
  | `round-end-unusable`, run key in a pre-Task-274 form | run key recorded in a form older than Task 274's |
  | `evidence-free`, single `error` security lens | review recorded before Task 267's evidence-free floor and halt routes |
  | `evidence-free`, lens sections under `## Changeset Review` | lens states recorded under a heading the v2.1 reader does not parse |
  | `disposition-unverified`, no digest | deferral recorded before Task 275 added disposition digests |
  | `undecidable-heading`, pass heading | multi-pass review recorded before Task 275's orphan-state rule |
  | `post-round-change`, completion placeholders only | only the completion placeholders changed after the plan round |

- A closure item the migration does not confirm gets an owner route (a re-review under
  v2.1, or an exception), recorded here before the reason commit.

## Decision: the owner's reason settles any closure item (owner, 2026-10-30)
Supersedes the means, the sub-cause table and the owner-route paragraph above. 303.4.1
built the history check, which left 150 of the 204 items with no route; the owner
deleted 303.4.1 and ruled that the exception letting work go forward is human-owned,
like a reviewer waiver.
- **Means**: the shipped migration is changed in 303.4 itself so that a committed
  `reason:` settles any `closure` item, while the record's `found:` still names the
  refusal the gate reports. No phase file is edited and no review is claimed.
- **The reason**, the same on every closure item in this repository:
  `waived: this evidence intentionally blank for historical reasons`.
- **Who writes it**: the owner, by running the fill script; the agent never does.
- Nothing goes to `--exclude`.

## Decision: abandoned tasks
None: no `phase-open` item exists (Step 1).

## Exceptions
None.
