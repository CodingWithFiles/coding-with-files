# Fix async reviewer changeset capture hook - Implementation Plan
**Task**: 239 (bugfix)

## Task Reference
- **Task ID**: internal-239
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/239-fix-async-reviewer-changeset-capture-hook
- **Template Version**: 2.2

## Goal
Implement the design: a run marker written by the helper that already owns the run,
capture added on SubagentStop, a registration that can supersede itself, and a
reconciliation that — **once it runs** — cannot report silence as success.

The reconciliation is a helper contract, not a guarantee that it is invoked: the two
SKILL edits that call it are advisory, as all SKILL prose is. Nothing here compels the
model to run `security-review-classify` at all. That residual advisory gap is an accepted
cost of this task, recorded rather than papered over; closing it means moving the
reconciliation onto a deterministic surface, which is a larger change.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

**Test-first, concretely.** Before Step 4's edit, `t/subagentstop-changeset-review-capture.t`
gains a case that feeds crafted SubagentStop JSON and asserts the `.out` lands; it must be
**red against current HEAD**. Same for the `stop_hook_active` re-emit case. A test that
passes before the fix is testing the wrong thing.

## Sequencing gate

**Step 1 (the probe) gates Steps 3–6.** Step 2 (`CWF::Common` owners) is unconditional.
If the probe refutes D2 — SubagentStop does not fire for a backgrounded subagent — stop
and take the finding to the owner: the fallback is a different change, not a smaller one.
Step 3's marker-key choice also waits on the probe confirming that SubagentStop's
`agent_type` carries the same string form as the launcher's `subagent_type`.

## Files to Modify

### Primary Changes
- `.cwf/lib/CWF/Common.pm` — gains the reviewer roster, the name validator (hash lookup,
  not a lazy-quantifier pattern: `cwf-a-reviewer-changeset-reviewer-changeset` must not
  validate), the `<reviewer>-review-output-<phase>.out` path formula, and the shared
  diagnostics appender (D9, D10).
- `.cwf/scripts/hooks/subagentstop-security-verdict-guard` → **renamed** to
  `.cwf/scripts/hooks/subagentstop-changeset-review-capture` (`git mv`). Widened matcher
  directive; in-file `agent_type` re-validation via the shared validator; target
  re-derived from the run marker; write via `CWF::ArtefactHelpers::atomic_write_text`
  (`mode => 0600`, text encoded to UTF-8 octets first — it writes `:raw`), wrapped in
  `eval` because it dies; **capture on every matched stop**, with `stop_hook_active` and
  the other two early returns demoted to block-path-only checks.
- `.cwf/scripts/hooks/posttooluse-changeset-review-capture` — keeps its write and its
  classify+redact (D7a: the change is additive, no capture hole between commit and
  rollout). Its reviewer pattern at
  `.cwf/scripts/hooks/posttooluse-changeset-review-capture:69` repoints to the shared
  validator.
- `.cwf/scripts/command-helpers/security-review-changeset` — writes the run marker
  after `scratch_dir($task)` (`.cwf/scripts/command-helpers/security-review-changeset:286`),
  `atomic_write_text(…, mode => 0600)` (amended Pass 2 — the hand-rolled
  `sysopen O_WRONLY|O_CREAT|O_TRUNC|O_NOFOLLOW, 0600` specified here was replaced by
  round-2 fix 6; see `c-design-plan.md` Interface Design); sweeps the phase's stale
  `*-review-output-<phase>.out` in `scratch_dir($task)` via `opendir`/`readdir` with a
  `\A…\z`-anchored `/a` pattern (never `glob`); ignores only `ENOENT`, any other errno is
  `warn` + `exit 1` per this helper's existing convention.
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge` — supersession (D8): dedupe on
  `(command, matcher)`; prune CWF-owned hook entries whose script is gone; extend the
  prune to `permissions.allow`, which `merge_allow` never prunes today.
- `.cwf/scripts/command-helpers/security-review-classify` — `--expect` (comma-separated
  only) required in discovery mode, names charset-validated (`\A[a-z-]+\z`, `/` and `..`
  rejected); `missing: <reviewer>` lines; exit codes unchanged. Stays dependency-free —
  no `use lib`, no `CWF::*`. Contract block and `usage()` edited with the parser.
- `.cwf/scripts/hooks/pretooluse-planning-write-guard`,
  `.cwf/scripts/hooks/pretooluse-sandbox-logging` — migrated onto the shared diagnostics
  appender (D10), so the third copy is an extraction rather than a third format.

### Supporting Changes
- `.claude/skills/cwf-implementation-exec/SKILL.md:129` and
  `.claude/skills/cwf-testing-exec/SKILL.md:100` — pass `--expect`; record
  `**State**: capture-absent` per `missing:` line; a helper `exit 1` stops the line rather
  than being read as "no reports". Also `cwf-implementation-exec/SKILL.md:109` and its
  testing-exec twin: the paragraph describing which hook writes the report is now
  incomplete, since SubagentStop writes it on the async path.
- `.cwf/docs/skills/security-review.md:230-255` — two capture paths, the async redaction
  limitation as a stated cost, `capture-absent` beside `deferred`, the `--expect` contract
  including the `exit 1` rule.
- `.cwf/docs/skills/best-practice-review.md:117-121` — second `--dir` consumer: state
  whether it passes `--expect` or why it does not.
- `.cwf/docs/workflow/stop-hooks-framework.md` — renamed hook.
- `.cwf/docs/glossary.md` — one line for **run marker** (a new shared term; `sidecar` is
  not used anywhere in CWF and is dropped rather than introduced undefined).
- `.gitignore` — `.cwf/changeset-review-capture.log`.
- `.cwf/security/script-hashes.json` — re-record every edited script; remove the old hook
  path, add the new one; same commit as the edits.
- Tests: `t/subagentstop-security-verdict-guard.t` → renamed with the hook;
  `t/exec-changeset-reviewers.t:42`, `t/validate-hooks.t:57,63` hard-code the old hook
  path and must move with it; `t/posttooluse-changeset-review-capture.t`,
  `t/security-review-classify.t`, `t/security-review-changeset.t`,
  `t/cwf-claude-settings-merge.t`, `t/common.t` extended.
- `.claude/settings.json` — regenerated via `cwf-claude-settings-merge`, never hand-edited
  (except the probe's temporary entry in Step 1, which is reverted).

- **Deletes**: none. The redaction machinery stays — the probe structurally cannot tell
  whether `updatedToolOutput` is honoured (it sees only its own stdin, and exercises only
  the async path), so deleting it here would be a guess. Backlogged with its own evidence
  step.

**Source-form conventions** for every edited `.cwf/` Perl file, per
`docs/conventions/perl.md`: `#!/usr/bin/env perl`, unconditional `use utf8;`, core
modules only, `PERL5OPT=-CDSLA` rather than inline layer setup. Text I/O is encoded on
**both** sides — the marker reader and the report reader get `:encoding(UTF-8)` to match
the write side.

## Implementation Steps

### Step 1: Probe (gates Steps 3-6)
- [ ] Probe script in this task's **0700 scratch leaf** (not `$SCRATCH_BASE` itself),
      `chmod 0700`; dump file created 0600 — it slices raw SubagentStop stdin, which
      carries the full report. Dump name must not match `*-review-output-<phase>.out`.
- [ ] Register on `SubagentStop` only, by a **temporary hand edit** to
      `.claude/settings.json`. The merge helper structurally cannot register it
      (`partition_manifest` builds entries only from manifest-recorded
      `.cwf/scripts/hooks/*` paths), and recording a throwaway in the integrity manifest
      is the wrong precedent.
- [ ] **Fresh session**: launch exactly one backgrounded changeset reviewer against a
      trivial changeset.
- [ ] Record in `f-implementation-exec.md`: does SubagentStop fire for a backgrounded
      subagent; which fields the payload carries; and whether `agent_type` is the same
      string form as the launcher's `subagent_type`.
- [ ] Revert the settings entry; delete probe and dump; assert with a grep of
      `.claude/settings.json` **and** `git status --porcelain` clean. `cwf-manage validate`
      is allowlist-based and cannot see an unrecorded file, so it is not evidence here.

### Step 2: One owner (unconditional)
- [ ] `CWF::Common`: export the roster, the name validator (hash lookup), the report-path
      formula, and `append_diagnostic($file, $line)`
      (`sysopen O_WRONLY|O_APPEND|O_CREAT|O_NOFOLLOW, 0600`, single `print`, failure
      swallowed by design — state that as a considered exception, not an oversight).
- [ ] Migrate `pretooluse-planning-write-guard:95` and `pretooluse-sandbox-logging:58`
      onto the appender.
- [ ] `t/common.t`: roster, validator (including the lazy-quantifier rejection), formula,
      appender.

### Step 3: Run marker
- [ ] `security-review-changeset`: after `scratch_dir($task)`, write
      `<scratch-parent>/changeset-review-run` with `task` and `phase` tokens, via
      `atomic_write_text`, 0600 (amended Pass 2 — was `O_NOFOLLOW`, 0600).
      `scratch_dir` first is what forces the 0700 creation of the
      base and parent levels — `scratch_parent()` is pure string arithmetic with no
      filesystem defences and `$SCRATCH_BASE` sits under world-writable `/tmp`.
- [ ] Record the stated limitation: last-run-wins, so two concurrent exec MAPs in one
      checkout would interleave. CWF runs one exec phase per checkout at a time.

### Step 4: Capture on stop
- [ ] Write the failing tests first (crafted SubagentStop JSON → `.out` lands;
      `stop_hook_active: true` re-emit overwrites the verdict-less report).
- [ ] `git mv` the hook; update header, `cwf-hook-matcher` directive (five-name
      alternation — `cwf-claude-settings-merge:128` accepts alternation but silently
      drops a regex char class), and every reference the design-alignment §3 sweep finds,
      including the two test files that hard-code the old path.
- [ ] **Split the early returns**: capture runs on every matched stop; `stop_hook_active`,
      missing message and classifier failure gate only the block decision.
- [ ] Re-validate `agent_type`; read and validate the marker; `scratch_dir($task)` before
      `atomic_write_text`; wrap that call in `eval` — it dies, and a die-through would
      skip the block decision or surface a hook error on every reviewer stop.
- [ ] Diagnostics line on fail-open exits **after** the target is derivable.
- [ ] Repoint `posttooluse-changeset-review-capture:69` at the shared validator; leave its
      write and redaction in place.

### Step 5: Registration supersession
- [ ] `cwf-claude-settings-merge`: dedupe on `(command, matcher)`; prune dead CWF-owned
      entries in the hooks block **and** in `permissions.allow`.
- [ ] Re-run the merge; assert the **matcher string in `.claude/settings.json`** is the
      five-name alternation and that no entry anywhere in the file names the old hook
      path. Asserting the merge ran is not asserting it changed anything.
- [ ] Note for rollout: between this commit and the next session start, the loaded
      registration points at the renamed-away script. The guard is a backstop, not a gate
      — its absence degrades to the SKILL-level classifier. Recorded as an expected
      one-session artefact rather than left to be discovered.

### Step 6: Run boundary, reconciliation, docs
- [ ] `security-review-changeset`: sweep the phase's stale reports (`readdir`, `\A…\z`,
      `/a`; only `ENOENT` ignored, any other errno `warn` + `exit 1`).
- [ ] `security-review-classify`: `--expect` required, comma-separated, charset-validated;
      `missing:` lines; contract block and `usage()` in the same edit, plus a test that
      `usage()` names `--expect` so interface and help cannot drift.
- [ ] Grammar cases as tests: `--expect=a,b`, `--expect a,b`, empty element, trailing
      comma, absent value.
- [ ] Both exec SKILLs: pass `--expect`; record `capture-absent`; stop the line on
      `exit 1`.
- [ ] Docs and glossary per Supporting Changes.

### Step 7: Validation
- [ ] `prove -r t/` green, including: the `stop_hook_active` re-emit case; a write failure
      yielding exit 0, empty stdout and one diagnostics line; a non-security reviewer stop
      producing a report and **no** block JSON; the sweep's non-`ENOENT` path.
- [ ] `.cwf/scripts/cwf-manage validate` OK (hashes re-recorded, hooks 0500).
- [ ] Probe absence asserted (grep + clean porcelain).
- [ ] Rollout-phase, **not** in-session: the five-`.out` end-to-end proof, and
      design-alignment §3 step 5 (re-run a skill and grep its *output* for the old hook
      name). Both need a session boundary; record NOT EXERCISED and carry to
      `h-rollout.md`.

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

**Known deferrals, stated up front**: the five-`.out` end-to-end proof and the rename's
output-level grep both need a session boundary and land in rollout, as Task 238's
TC-9/TC-11 did. Recorded NOT EXERCISED, never as a pass.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 239
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All eight planned steps executed. Step 1 (the probe) gated Steps 3–6 as designed and
returned the finding the whole task turned on. One blocker was hit and resolved by
the owner: `.claude/settings.json` sits on a read-only mount, so the hook
registration had to be merged by a human rather than by the agent — correctly, since
that file governs the agent's own permissions.

The plan's step decomposition was accurate; no step had to be re-planned. What the
plan did **not** budget for was Step 8: four changeset-review rounds, three of which
breached the production-line cap, and two record-correction passes. Step 8 is one
checklist line and became the majority of the phase.

## Lessons Learned

- **A probe step that gates later steps is worth planning explicitly.** Naming Step 1
  as a gate meant the negative-result branch was a plan, not an improvisation.
- **Step 8 (changeset reviews) needs a cost model in the plan.** It is written as a
  single step and behaves like a phase — especially when the changeset grows past the
  cap and forces scoped re-reviews.
- **Editing a hash-tracked file has an unstated permission dimension**: adding a
  helper to `script-hashes.json` causes `partition_manifest` to emit a blanket
  `Bash(<path>:*)` grant, so a settings merge is a permission edit. Backlogged.
- The plan correctly anticipated that nothing behavioural could be verified in the
  authoring session, which is why the deferral was a sequencing note rather than a
  surprise.
