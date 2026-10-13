<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 302.5
     Plan revision: bb5aa3f7b9e9c02123549f1cc00faf1052221194   Run key: bb5aa3f7b9e9-1791793902
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied [old code: the value change dates from rounds 1–5] — the `latest_end` POD and the `t/latest-end.t` fixture move to `evidence-free`.

I checked the plan against the alignment set, the dead-code plan-time heuristics and the code it cites. The set loaded with 0 dropped and 1 defect: the `applies-when` of central-template-pool is truncated, but its phase-set condition is clearly met, so I checked that entry anyway.

**Already aligned:**
- **Ref scope:** `ref_in_task` is a literal string-prefix test placed beside `cwf_ref` in `TaskPath.pm`. That matches `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`, where parentage comes from string arithmetic. There is no existing descendant predicate it duplicates: `find_descendants` walks directories and is no help for refnames.
- **Code it reuses:**
  - `capture_git` with `stderr => 'discard'`, the `-c core.hooksPath=/dev/null` pattern (`@NO_HOOKS` in `security-review-changeset`) and `printable` all exist and are used as `docs/conventions/perl.md` intends.
  - The plan also reuses `_phase_runs`, `owner_round_record`, `phase_round_records`, `status_get`, `TaskLayout::compare` and `review_runs_unaccounted`, and calls `nonterminal_children`/`format_blocked` through the shared `create_gates`. It does not re-implement any of them.
- **`round_shape`:** it replaces the token logic hard-coded in `security-review-changeset` (L1449) and the `%REVIEW_TERMINAL` greps at `TaskState.pm` L2759 and L2919. It does not overlap `_lens_corroborated` or the wf-section round classifier (L4419–4482); the plan says `terminal` is not `ROUND_COMPLETE`.
- **Dead-code heuristics:** every new routine has two or more callers except `phase_review_audit`, which has one. It is still justified as the testable module half of the walk. No new knobs, hooks or exports.
- **Hashes and the new subcommand:** hash refresh is stated per `hash-updates.md`. The new `sweep` subcommand is covered by the existing `checkpoints-branch-manager:*` allowlist entry, and the plan updates every doc that names the helper's subcommands (`retrospective-extras.md`, `session-hygiene.md`, `security-review.md`).
- **Glossary:** the `cwfref` entry follows the BACKLOG constraints on its content. All four inbound links to the notice anchor are in `glossary.md`, as the plan says, and none are elsewhere.

**Finding:**

1. **A POD block the plan does not list goes stale** (Files to Modify, `security-review-changeset` bullet, and the `round_shape` bullet's first site). `round_records` will store `round_shape`'s `evidence-free` where it stores `none` today. The `latest_end` POD at `.cwf/lib/CWF/TaskState.pm` L1677 still says the record's `round` is `terminal`, `partial` or `none`, so it would contradict the code it describes. The fix is to add a sub-bullet under `TaskState.pm` to update that POD to `terminal`, `partial` or `evidence-free`, refused the same way as before. Optionally, change the `round => 'none'` fixture at `t/latest-end.t` L29 to `evidence-free` so the test exercises a value the producer can still emit.

```cwf-review
state: findings
summary: the plan reuses the existing gates, git wrapper, owner-record judge and run pairing without duplicating them, but switching the stored round value from none to evidence-free leaves the latest_end documentation in TaskState listing a value the producer no longer emits
```