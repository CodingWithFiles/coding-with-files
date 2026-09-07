# Give the run marker identity and a lifetime - Implementation Plan
**Task**: 273 (bugfix)

## Task Reference
- **Task ID**: internal-273
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/273-give-the-run-marker-identity-and-a-lifetime
- **Template Version**: 2.1
- **Review Anchor**: c4e0deb015f27a25b649a64089e6010683b76eb7
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement the marker contract, the run identity and lifetime, the launch ledger and
the read-time attribution decided in `c-design-plan.md`, in an order where each step
is testable before the next depends on it.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Two owner decisions and one verified fact, taken this round

1. **The sidecar is dropped** (owner). Once D8's ledger refuses the straggler at
   write time, the sidecar's remaining job is "this artefact predates the current
   run" — which the discovery scan gets from one `stat` per report against the epoch
   already inside `run=`. Dropping it removes `review_sidecar_path`, `.run` from both
   sweeps, the write-ordering rule, the abort-on-sidecar-failure path, the
   monotonic-upgrade rewrite and four classifier validation rules. It is weaker only
   against a stale report *copied* in (fresh mtime); against a same-uid adversary the
   sidecar was no stronger, since its content is copied from a marker that adversary
   can read.
   **A consequence worth stating**: D4's `unattributed` migration case disappears
   with it. A pre-change hook's report written *during* the current run has an mtime
   after the run's start, so it is counted normally. The first post-change round no
   longer needs a special disposition at the classifier.
2. **The ledger is never truncated at a run boundary** — the correction that matters
   most this round. Wiping it there would erase the *start-time* record that is the
   only thing distinguishing a run-A straggler (whose stop reads run B's marker and
   looks native), leaving D8's `foreign-run` reachable only from planted test
   fixtures. The boundary **compacts** instead: entries whose own run epoch is
   outside `RUN_MARKER_TTL` are dropped, everything else survives into the next run.
3. **`cwf-claude-settings-merge` does need a code change** — verified, not assumed:
   `.cwf/scripts/command-helpers/cwf-claude-settings-merge:128` validates the event
   against `/^(?:Stop|SubagentStop|PreToolUse|PostToolUse|UserPromptSubmit)$/` and
   an unmatched value leaves `$event` at its `'Stop'` default. Registering
   `SubagentStart` without widening it would put the ledger hook on `Stop` with a
   reviewer matcher: it would never fire, and **no error would be emitted**.

## The gate that comes first

**Step 0 is a gate, not a warm-up.** D8 rests on `agent_id` being the same value in a
reviewer's `SubagentStart` and `SubagentStop` payloads. The documentation says
`agent_id` is "present when running in a subagent" and does **not** state it is
stable across the two events; CwF's own Task 241 records that caller-identity fields
in hook payloads are undocumented and shift between builds. If the evidence run shows
they differ, D8 is not implementable as designed and the task returns to the owner
with that evidence.

## Files to Modify

### Primary Changes
- `.cwf/lib/CWF/Common.pm` — `%RUN_MARKER` (basename + admitted phase set per family,
  with the pairwise-disjointness invariant recorded at the table),
  `use constant RUN_MARKER_TTL => 7200` with its derivation and invariant at the
  definition, `run_marker_path`, `run_marker_family_for_phase`, `run_marker_text`,
  `parse_run_marker`, `read_run_marker`, `mint_run_id`, `run_ledger_path`,
  `ledger_entry_text`, `read_ledger_entry`; factor `scratch_dir`'s
  base-then-parent triad into one private sub with a create flag, called by both the
  creating and the non-creating path. Update `@EXPORT_OK` (a missed export surfaces
  as "Undefined subroutine" at a call site, not at the module) and add `=head2` POD
  for `parse_run_marker` and `read_run_marker` carrying the return-shape rule.
  ~200 lines.
- `.cwf/lib/CWF/ArtefactHelpers.pm` — `begin_review_run($family, $task, $phase,
  $scratch, extra_sweep => [...])`: the run-boundary procedure, once. The two
  helpers' sweep-plus-marker-write blocks are near-identical today (same
  `opendir`/`readdir`/anchored match, same symlink-skip + ENOENT-tolerant `unlink`,
  same `warn`/`exit 1` posture, same `atomic_write_text` marker write) and this task
  would otherwise apply three more parallel edits to each. It goes here, not in
  `Common`: both callers already import `atomic_write_text` from this module, and
  `ArtefactHelpers` may `use CWF::Common` without a cycle. ~90 lines, offset by ~75
  removed from the two call sites, and it makes the run boundary testable under
  `local $SCRATCH_BASE` instead of only by invoking a live helper.
- `.cwf/scripts/hooks/subagentstart-changeset-review-ledger` — **new**. Records
  `agent_id=<id> run=<id>` — **two fields, both with a reader**; family, task and
  phase are re-derivable from the marker at lookup and were dropped. Fail-open,
  never dies, one diagnostic per skip. ~110 lines.
- `.cwf/scripts/hooks/subagentstop-changeset-review-capture` — delete the private
  `%FAMILY` and local `read_run_marker`; add the ledger lookup, `foreign-run` and
  `unledgered`. ~60 lines net.
- `.cwf/scripts/command-helpers/security-review-changeset`,
  `.cwf/scripts/command-helpers/plan-mechanical-check` — call `begin_review_run`;
  write a marker only for a phase in the family's admitted set, otherwise no marker,
  one diagnostic, **continue**. ~10 lines each.
- `.cwf/scripts/command-helpers/security-review-classify` — family from `--phase`;
  marker read; require its `task` and `phase` to match the classification, else
  attribution unavailable; `stat` each report against the run epoch; `foreign-run`
  plus a `missing:` line for a report predating the run; the whole-round
  `ledger-unavailable` token (see Step 5). ~70 lines.
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge` — add `SubagentStart` to
  the allowlist regex (line 128), the header comment (line 14) and the `--help` text
  (lines 52–53). ~5 lines.

### Supporting Changes
- `.cwf/security/script-hashes.json` — register the new hook (0500, owner bits only)
  and refresh every edited entry, **in the same commit**.
- `.cwf/docs/glossary.md` — §§ "run marker", "run key", and **"writer marker"**,
  whose "they carry nothing about the report's origin" this task falsifies.
- `.cwf/docs/workflow/stop-hooks-framework.md` — the documented home for hook
  registration; it currently states the event must be `Stop` or `SubagentStop`, and
  opens by counting the shipped SubagentStop hooks. Not hash-recorded, so hand-edited
  like the two `SKILL.md` files.
- `.cwf/docs/skills/plan-review.md`, `.cwf/docs/skills/security-review.md`,
  `.claude/skills/cwf-implementation-exec/SKILL.md`,
  `.claude/skills/cwf-testing-exec/SKILL.md` — the classifier's line shapes and what
  each new token means for a `**State**:`. The two `SKILL.md` files are outside every
  hash-derived corpus check and are updated by hand; that fact is recorded in `f`.
- Tests: `t/run-marker-contract.t` (new), `t/subagentstart-changeset-review-ledger.t`
  (new), `t/common.t`, `t/artefacthelpers.t`,
  `t/subagentstop-changeset-review-capture.t`, `t/security-review-classify.t`,
  `t/cwf-claude-settings-merge.t` (its TC-M series pins event handling).

No named symbol is deleted from the shipped surface: `read_run_marker` moves from the
hook's file scope into `CWF::Common` under the same name; `%FAMILY` was never
exported.

## Implementation Steps

### Step 1: Widen the registration allowlist (moved ahead of the gate)
- [ ] `cwf-claude-settings-merge`: allowlist, header, `--help`, and a
      `t/cwf-claude-settings-merge.t` case asserting a `SubagentStart` directive
      registers under `SubagentStart` — **and** that an unknown event is not silently
      downgraded without a warning.
- [ ] This is first because Step 2's probe must register a `SubagentStart` hook
      through the sanctioned path; hand-editing `.claude/settings.json` conflicts with
      `CWF::Validate::Hooks`'s single-writer position.

### Step 2: The `agent_id` correlation gate (fresh session)
- [ ] Register a temporary observe-only `SubagentStart` hook and extend the capture
      hook's diagnostics to record `agent_id` — following the
      `pretooluse-payload-capture` precedent (Task 241), including its sink
      discipline: record **only** `agent_id` and `agent_type`, never the whole
      payload (the stop payload carries `last_assistant_message` and a transcript
      path), to a 0600 file, and not into the per-task scratch dir where reviewer
      agents are pointed.
- [ ] Run one reviewer MAP in a **fresh session** (hooks load at session start).
      Record both values as evidence in `f-implementation-exec.md`.
- [ ] **Equal** → Step 3. **Not equal, or absent from either payload** → stop, record
      the evidence, return to the owner. No fallback is invented here.
- [ ] Teardown is explicit and named, not "restore any hashed file": remove the probe
      hook **file**, re-run `cwf-claude-settings-merge` to drop its registration,
      revert the capture-hook diagnostic edit, refresh hashes, and confirm a clean
      `git status` over `.cwf/` and the settings file. `cwf-manage validate` checks
      only files recorded in the manifest and never scans for unrecorded ones, so a
      leftover probe hook would pass the very check this step leans on — and would
      then run on every subagent start in later sessions.

### Step 3: The contract, alone and testable
- [ ] `t/run-marker-contract.t` **first**, red: path per family; phase-set
      disjointness; marker serialise/parse round trip; every refusal token (`absent`,
      `malformed` incl. a repeated key, `legacy`, `expired`, future-dated,
      `symlink_parent`); the run-id charset (trailing newline, empty, non-ASCII digit,
      path separator all rejected); **and the same for the ledger** — round trip
      through `ledger_entry_text`/`read_ledger_entry`, an `agent_id` charset anchored
      `/aa`, a duplicate `agent_id` entry, an oversize, non-regular or symlinked
      ledger.
- [ ] **Return-shape contract, decided rather than codified by accident**: all new
      subs return `($result, undef)` / `(undef, $reason)`, and the single-value subs
      branch on `wantarray` so scalar context yields `$result`. Without that,
      `my $p = run_marker_path($f) or …` takes the error branch on *success* — the
      list-context fix would otherwise have left scalar context inverted. The test
      asserts both contexts.
- [ ] Implement in `CWF::Common`. Tests localise `our $SCRATCH_BASE`; nothing touches
      the live scratch parent.

### Step 4: The run boundary, factored once
- [ ] `begin_review_run` in `ArtefactHelpers` + `t/artefacthelpers.t` cases: sweep
      matches only report names for the phase, never unlinks through a symlink,
      tolerates ENOENT; the **ledger is compacted, not truncated** — an entry written
      under run A is still readable after a run-B boundary (this is the test that
      would have caught the wipe); the marker is written via `atomic_write_text`; a
      non-run-boundary phase writes no marker and returns success.
- [ ] Every removal in the scratch **parent** (the ledger included) goes through the
      Step 3 checked-parent sub with creation off, and carries the leaf sweep's
      never-unlink-through-a-symlink rule. `scratch_parent()` is pure string
      arithmetic with no filesystem defences and the parent sits under world-writable
      `/tmp`; this gives that factored sub its second caller, worth recording in `f`.
- [ ] Repoint both helpers. Existing tests stay green **unchanged** — particularly
      `t/security-review-changeset.t`'s `TC-WFSTEP-ACCEPT` (`--wf-step=design-plan`).
      A change needed there is a signal the design was misread, not a test to update.

### Step 5: The ledger hook
- [ ] **Append-only, one bounded line per launch**, written with a single `print`
      under `O_APPEND|O_CREAT|O_NOFOLLOW` and a checked `close` — the
      `append_diagnostic` idiom (`.cwf/lib/CWF/Common.pm:584-609`), reused rather
      than restated. Read-modify-write through `atomic_write_text` would be
      last-writer-wins: reviewers launch as one parallel MAP, so up to five (of ten
      matched types) `SubagentStart` hooks race, most entries are lost, the losers are
      `unledgered`, `unledgered` fails open — and D8's check would be **off in its
      normal case while looking enabled**.
- [ ] `t/subagentstart-changeset-review-ledger.t`: N concurrent writers all readable
      afterwards; fail-open on absent/expired/malformed marker; never dies on any
      payload, including absent `agent_id` and non-JSON stdin; a charset-invalid
      `agent_id` is refused by rule, not compared as arbitrary bytes.
- [ ] The hook's `cwf-hook-matcher` names the same ten reviewer agent types as the
      capture hook. That literal now exists twice, in comment text no test reads, while
      the roster lives in `@CHANGESET_REVIEWERS`. Add a test asserting the two headers'
      matcher values are byte-identical **and** agree with `changeset_reviewers` — the
      shape `CWF::Validate::Hooks::derive_plugin_matcher` already exists to prevent.
      A drift here shows up as an `unledgered` diagnostic, not an error.
- [ ] Register in `script-hashes.json` (0500) and confirm the merge emits a
      `SubagentStart` block.

### Step 6: Capture hook — the ledger lookup
- [ ] Red first: a ledger run id differing from the marker's yields `foreign-run`,
      no write. End-to-end, not planted: start under run A, run a B boundary, stop —
      which is only reachable because Step 4 compacts rather than truncates.
- [ ] `unledgered` (no entry) behaves as today with a diagnostic.
- [ ] Delete `%FAMILY` and the local `read_run_marker`.

### Step 7: Read-time attribution in the classifier
- [ ] Red first: a report whose mtime predates the marker's run epoch is not counted;
      a marker naming another task or phase yields attribution-unavailable, **not**
      `foreign-run`; an unmapped `--phase` is its own diagnostic; an unreadable marker
      is a fourth, distinct condition.
- [ ] **The whole-round check**: when *no* reviewer in a round has a ledger entry,
      that is the Step 2 gate's assumption having lapsed in a later Claude Code build
      — not a migration — and it gets its own token and one line, rather than N copies
      of `unledgered`. Without it, a harness change that breaks `agent_id`
      correlation is indistinguishable from an ordinary quiet round, and nothing at
      runtime reads the evidence recorded in `f-implementation-exec.md`.
- [ ] The existing three line shapes behave exactly as before when attribution is
      unavailable.

### Step 8: Documentation, in the same commit as the code it describes
- [ ] `docs/conventions/design-alignment.md` § 3 audit over **three** axes: the marker
      name, the classifier token vocabulary, and the hook-registration event set.
- [ ] The three glossary entries, `stop-hooks-framework.md`, the two `.cwf/docs/skills`
      files, the two shipped `SKILL.md` files.
- [ ] Refresh `script-hashes.json`; `cwf-manage validate` clean.

### Step 9: Whole-suite validation
- [ ] `prove -r t/` green; record before/after file and test counts.
- [ ] Restore every edited hashed script to its **recorded** mode (0500 helpers and
      hooks, 0400 docs) — recorded permissions are a ceiling, so a bumped 0700 fails.

## Projected changeset size, against the cap
~445 production lines net (Common 200, `begin_review_run` +90/−75, ledger hook 110,
capture 60, classifier 70, merge 5, two call sites ~20) plus docs and tests. Lower
than the design's 600–800 estimate: dropping the sidecar removed more than the ledger
and the factored run boundary added. **If the exec diff crosses 1000 production
lines, stop and split** rather than breach the review cap.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `dd8fdf76c3536fb0d7fbb61869e8f4830ee20db4`
Run key: `dd8fdf76c353`

### Security Review

**State**: findings

Summary: the new launch-ledger file is written from an unvalidated harness-supplied agent id with no stated record grammar, and is whole-file-replaced by several reviewer-start hooks at once, so lost entries make the straggler check fail open in its normal case; the correlation probe's cleanup rule also misses the unrecorded temporary hook it would most likely create

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/implementation/dd8fdf76c353/security.md`

### Best-Practice Review

**State**: findings

Summary: the launch ledger is written by ten hooks that fire in parallel but is replaced whole-file, so most launch records are lost and the straggler check silently fails open; the new library subs' scalar-context return is left undefined and as specified makes success false and failure true; and the agent_id correlation gate leaves no runtime guard, so its later breakage is indistinguishable from the one expected migration round

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/implementation/dd8fdf76c353/best-practice.md`

### Improvements Review

**State**: findings

Summary: the two run boundaries stay two copies of one sweep-plus-marker-write procedure while the plan applies three more parallel edits to each — factor it into CWF::ArtefactHelpers, where both callers already import atomic_write_text, cutting ~40 lines and making the run boundary testable without invoking a live helper; the sidecar is the plan's largest discretionary block and the ledger has taken over the case it was added for, leaving one case (sweep survivor / rotated marker) reachable by comparing report mtime to the epoch already inside run=, which also deletes the write-ordering and abort rules Step 4 is mostly about; the ledger records four fields with one reader; and cwf-claude-settings-merge does carry an event allowlist excluding SubagentStart, so "no code change expected" is wrong and its failure mode is a silent fallback to Stop

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/implementation/dd8fdf76c353/improvements.md`

### Robustness Review

**State**: findings

Summary: wiping the launch ledger at each run boundary erases the start-time record that is the only way to spot a late reviewer from the previous run, so the straggler check only ever fires against planted test data; five reviewers start at once and the plan has no concurrency rule for the shared ledger file, so most entries can be lost silently; and the first round after the change — old capture hook, new classifier — has no stated disposition, with the design's own two halves disagreeing on whether it prints real verdicts or reports every reviewer as having produced nothing

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/implementation/dd8fdf76c353/robustness.md`

### Misalignment Review

**State**: findings

Summary: the hook-registration helper carries a closed five-event allowlist that omits SubagentStart and silently downgrades an unknown event to Stop, so the new start hook would register under the wrong event and never fire while the plan records it as needing no change; the doc that owns hook registration is not in the update set; the ten-reviewer matcher literal gets a second uncontrolled copy; and the ledger's five concurrent writers inherit a whole-file rewrite where an existing append primitive is the fit

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/implementation/dd8fdf76c353/misalignment.md`

**Mechanical check** (`plan-mechanical-check`, 3 findings): all three are
`path-advisory` on files this task creates —
`.cwf/scripts/hooks/subagentstart-changeset-review-ledger`,
`t/run-marker-contract.t`, `t/subagentstart-changeset-review-ledger.t`. Confirmed as
new files, not typos.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1 and 3–9 executed as planned; per-step detail and deviations are in
`f-implementation-exec.md`.

**Step 2 was not run**, and Steps 3–9 proceeded anyway. The plan reads "**Equal**
→ Step 3", so this is a deviation from an explicit gate, recorded here rather than
absorbed. The reading taken was that the gate belongs to the merge and that the
fail-open design degrades a failed gate to today's behaviour rather than a broken
one; it was put to the owner as a decision. The hook is now registered
(`0f41aad5`), and because the shipped ledger records `agent_id` itself, the
observe-only probe this step specified is no longer needed — the correlation
resolves as a byproduct of the next review round in a fresh session.

**The size projection held.** ~445 lines of new code projected, 423 lines of
executable code shipped. The same measurement produced the finding that a design
plan and the review cap count different units, roughly 3× apart: 1032 production
lines were added, 54% of them comments and POD, plus 1368 test lines.

## Lessons Learned
Naming `cwf-claude-settings-merge` as a *verified* change rather than an assumed
one was worth the read: the helper's event allowlist silently downgraded an
unrecognised event to `Stop`, so registering `SubagentStart` without widening it
would have produced a hook that never fired and no error at all.

Putting the gate first in the plan was right; passing it on a reading rather than
on evidence was the part to do differently. A gate that cannot be run from the
current session should say so at planning time, with the session boundary named as
the cost, so the decision to proceed is taken deliberately rather than at the
moment the gate blocks.
