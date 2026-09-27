<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 287
     Plan revision: dbb9eaffa4672fe1154e53b4ea16479b48c2110e   Run key: dbb9eaffa467-1790450023
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 write duplicates atomic_write_json: applied — dropped; `load_worktree` added. The Technology Stack attribution is corrected to `CWF::Common`.
- 2 pinned git in a store module: applied — `pinned_git` moves to `CWF::Common`; `delete` stays separate, out of scope.
- 3 wording split across files: applied — D5 keeps all wording in `cwf-manage`, and the `@PS_UNVERIFIABLE_REPORTED` loop stays whole.

**Misalignment review: Task 287 design plan (c-design-plan.md)**

I checked the plan against the alignment set, which records `defects: 1` (the `applies-when` for central-template-pool is truncated; that entry does not bear on this plan). I also checked it against the dead-code plan-time heuristics and the code it builds on:
- `.cwf/lib/CWF/PhaseSetHistory.pm`: `_git`, `load_approvals`, `_parse_approvals`, `write_approval`
- `.cwf/lib/CWF/ArtefactHelpers.pm`: `atomic_write_json`, `_resolve_mode`
- `.cwf/lib/CWF/Validate/Workflow.pm`
- `.cwf/scripts/cwf-manage`: `_phase_set_lines`, `@PS_UNVERIFIABLE_REPORTED`, and the off-set loop at line 775

**Findings from the requirements round:** all four were carried into this plan.
- The hash-updates reconciliation is in D10.
- The glossary entry is in D10.
- The store is extracted and the dependency points down (D1).
- Aggregate-line recounting is in D5.

**Parts that match existing code:**
- `off_set_complete()` follows Workflow.pm's existing module-state accessors (`unrecorded_count`, `malformed_type_headers`).
- The command mirrors `cmd_approve_phase_set` / `_approve_phase_set`: terminal guard, testable body, "applies only once committed".
- Stale entries use the same known-task rule as `_apply_approvals`.
- The generic seam has one consumer, but the owner chose that in O2, so I have not raised it again.

The one supplied source-history file (design.md) has no bearing on this lens.

Findings:

1. **`CommittedStore::write` duplicates an existing helper.** In System Design and D1, `write($path, $data)` is described as "an atomic JSON write that preserves the mode, 0600 when new". That is exactly `atomic_write_json($path, $data, mode => 'preserve')` in `.cwf/lib/CWF/ArtefactHelpers.pm`, which `write_approval` already calls (`.cwf/lib/CWF/PhaseSetHistory.pm:538`). Wrapping it adds a second name for the same primitive.
   - The part of `write_approval` that is actually worth sharing is the worktree read: `read_regular`, parse, then die on "does not parse" or "cannot be read" (lines 526–534). D7 step 4 needs exactly that.
   - Fix: drop `write` and call `atomic_write_json` directly. Replace it with something like `load_worktree($path, $parser)` carrying that refusal logic.
   - A smaller error: the Technology Stack line credits `capture_git` and `read_regular` to `CWF::ArtefactHelpers`. They come from `CWF::Common` (PhaseSetHistory.pm:31).

2. **The hardened git call ends up in a module that doesn't match what it does.** D1 moves `_git` to `CWF::CommittedStore` as `pinned_git`. Its purpose is defending history against replace objects, grafts and shallow files. That is mostly for PhaseSetHistory's history replay, not for storing anything.
   - After the move, the history module would import its core git primitive from a "store" module.
   - A second, hand-rolled `--no-replace-objects` call already exists at `.cwf/scripts/command-helpers/task-workflow.d/delete:275`, so this is a general git-hardening concern.
   - Fix: put `pinned_git` in `CWF::Common` beside `capture_git`, which it wraps. Both CommittedStore and PhaseSetHistory can depend on it there, and the dependency still points down. Say whether `delete` should adopt it or stays separate on purpose.

3. **D5/D8 splits one report's rendering between a library and `cwf-manage`.** Today library modules return data and `cwf-manage` writes the text:
   - `_phase_set_lines` renders every phase-set history line using shared `$pfx`, `$num` and `$path` closures (`.cwf/scripts/cwf-manage:878–904`).
   - `cmd_validate` renders the off-set lines (line 775).

   D5 moves line wording into `CWF::PhaseBaseline::report`. D8 then splits the `@PS_UNVERIFIABLE_REPORTED` loop: `not-committed` stays in `_phase_set_lines`, while `root-commit` and `no-templates` move to the module. As a result:
   - the same "N task(s) cannot be checked against history (tok): …" format string, prefix and number-clamping would live in two files;
   - the history lines would come from two emitters.

   Fix: have `PhaseBaseline` return the shown, covered and stale records plus the store state, and keep the wording in `cwf-manage`, where the `(tok)` loop stays whole and simply iterates the shown records. This also keeps per-command wording out of the library, which is the separation D1 is aiming for.

```cwf-review
state: findings
summary: the new committed-store write merely wraps the existing atomic_write_json preserve-mode helper, the history-hardening git wrapper is moved into a store module instead of beside capture_git, and moving validate line wording into a library splits one report's format strings across two files
```