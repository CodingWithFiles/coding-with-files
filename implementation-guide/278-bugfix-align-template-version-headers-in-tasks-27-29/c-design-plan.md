# Align template-version headers in tasks 27-29 - Design
**Task**: 278 (bugfix)

## Task Reference
- **Task ID**: internal-278
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/278-align-template-version-headers-in-tasks-27-29
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice
- **Review Anchor**: f6729767f0828561c5a789e138c409d8118564dd

## Goal
Define architecture and design decisions for Align template-version headers in tasks 27-29.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's
`b-requirements-plan.md`: `R1`–`R4` rank the outcome, these rank
how to reach it. See `.cwf/docs/workflow/workflow-steps/design.md` for how the two lists
relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

**On the scope of this file**: the decisions below state *what must be true and which
reader establishes it*. The command lines, regexes, expected counts and statement-level
test edits belong to `d-implementation-plan.md` and `e-testing-plan.md`, per
`.cwf/docs/workflow/workflow-steps/design.md:35-40`. An earlier draft carried them here; two
copies of a number in two phase files drift, and the next phase is left with nothing to
decide. The **measurements** are carried forward, because they are evidence rather than
instructions.

## Measured facts carried into implementation

Established this phase and relied on by the decisions below. Each was reproduced by at
least two independent readers.

| Fact | Value |
|------|-------|
| Files carrying the anchored `2.0` header in tasks 27–29 | 18, exactly one occurrence each |
| Headers in those directories already reading `2.1` | 6 (`f-`, `g-` in each task) |
| Lines containing the string `Template Version` at all | 25 (the 25th is prose, `implementation-guide/27-bugfix-standardise-script-naming/j-retrospective.md:156`) |
| Therefore, anchored `2.1` headers after a correct change | 24, and anchored `2.0` headers 0 |
| `warn` calls `detect_format` emits per mismatch | 5 (`.cwf/lib/CWF/TaskPath.pm:647-651`); only the first matches `/Version mismatch/` |
| The mismatch memo's key | `$warned_mismatch{$full_path}` (`.cwf/lib/CWF/TaskPath.pm:646`) — **per path**, so distinct directories each warn once within one process |
| `context-manager hierarchy <n>` scope | enumerates the **whole tree**: one invocation emits the mismatch block for all three directories on **stderr**, and prints `Format: v<x>` for the named task on **stdout** |

## Key Decisions

### D1 — Eighteen `Edit` calls, no rewrite script

- **Decision**: each header is rewritten with one `Edit` call whose `old_string` is the
  whole header line **including its trailing newline**. No script is written, and the
  task produces no executable artefact.
- **Rationale**: the property a script would have had to implement — *this file yields
  exactly one match or nothing is written* — is already a precondition of the `Edit`
  tool, which fails the call unless `old_string` matches exactly once. It is enforced by
  tested harness behaviour, per file, for no new code, and the measurement above shows
  the precondition holds for all eighteen.
- **`old_string` is literal text, not a pattern.** It carries no `^` and no `$`; the
  trailing newline is what gives it whole-line behaviour. This correction matters
  because an earlier draft credited regex anchoring for safety the mechanism does not
  have — see D2.
- **What is given up, stated rather than glossed**: whole-run atomicity. A failure at
  file twelve leaves eleven rewritten. Acceptable because the eighteen edits share no
  invariant, a partial run is discriminated by the changed-line count check (D3), and
  recovery is a checkout of the three paths — sound precisely because FR3 requires the
  rest of the tree clean.
- **Reversal recorded.** The previous draft specified a throwaway Perl rewriter. The
  reversal dissolved four findings raised against it (an undefined partial-write
  ordering; an unstated no-arguments/no-environment/no-shell bound; an unspecified `/m`
  and encoding contract; and a "demonstrate the refusal" step that, run against the real
  file list, would itself have been the corrupting event).

### D2 — The closed file list is the protection

- **Decision**: only the eighteen enumerated paths are touched. No directory walk, no
  glob, no recursion.
- **Rationale, corrected twice.** An earlier draft claimed a whole-line *anchor* kept
  body occurrences safe "because a fenced line is indented". Both halves were wrong.
  Task 30's occurrences sit flush-left **inside** a ```` ```markdown ```` fence
  (`implementation-guide/30-bugfix-fix-format-detector-for-v2.1-format/d-implementation-plan.md:273-292`),
  and regex anchors know nothing about fences; and D1's mechanism is literal-substring
  matching, which has no anchors at all. **The closed list is the only thing protecting
  task 30**, and the uniqueness precondition is the only thing protecting each file's
  interior.
- **That record is already damaged**, which is why this is not hypothetical: task 30's
  "**Before**" and "**After**" blocks now both read `2.1`, so the distinction the
  document existed to show has been erased by an earlier blanket substitution. It was
  committed in that state (`9a50dcab`), so git history does not hold the original.
  Recorded in `BACKLOG.md` ("Task 30 d-implementation-plan.md has its Before/After blocks
  both reading 2.1") so the observation outlives this task — fixing it is out of scope
  here, where the header-only constraint binds.
- **Not used as a writer**: `CWF::WorkflowFiles::template_version` is read-only, and
  growing a write side on a hashed library to serve eighteen lines is not warranted. It
  is used instead as the independent verifier in D4 — a different implementation reading
  the same field, which is the verifier/producer diversity this project asks for at an
  integrity boundary.

### D3 — What must be proved about the changeset's shape, and against what

- **Decision**: three properties, each established against the task's recorded baseline
  commit rather than a moving ref:
  1. **Extent** — **scoped to the three task directories**, exactly eighteen files
     changed, one line each. The scope is part of the property, not context for it: D5
     lands `t/task-reference-template-version.t` *before* the eighteen edits, so a
     tree-wide diff at the same point correctly shows **nineteen** — which is what `b-`'s
     AC3 requires ("the 18 header files at `1 1` each plus
     `t/task-reference-template-version.t`"). With `d-`'s standing rule making an
     unexpected count a blocking stop condition, an executor comparing a scoped count
     against a tree-wide criterion would halt on a correct change.
  2. **Shape** — every changed line under the three directories is a `Template Version`
     header line.
  3. **No strays** — see the split below.
- **The comparison must name the baseline, and the ordering decides its form.** A bare
  worktree diff is empty after the checkpoint commit; a commit-range diff is empty
  *before* it. Both are reachable from a correct change, so `d-` states which form runs
  at which point rather than leaving it to be discovered. This is the mirror of a defect
  the requirements round already fixed once, in the other direction.
- **Path-emitting forms are NUL-separated**, per `docs/conventions/git-path-output.md` —
  `--numstat -z`, `status --porcelain=v1 -z -uall`. `d-` names the command lines; the
  *form* is decided here so it is not re-derived there.
- **No strays is two checks, not one, and conflating them makes it unpassable.** A
  whole-tree `git status --untracked-files=all` necessarily lists this task's own
  `f-implementation-exec.md`, `g-testing-exec.md` and its `plan-reviews/` records, so
  "no file this task did not intend exists anywhere in the tree" can never pass as
  written. The split:
  - **The assertion** is the scoped form over the three task directories: pass/fail, and
    it is what FR3 means.
  - **The whole-tree form is an observation**, read by eye and **reported to the owner,
    never staged** — `git add -A` is the wrong response and is prohibited here. This
    tree also legitimately carries untracked sandbox artefacts that are not strays.

  Stated here because `d-` step 18 had already narrowed it this way to make it runnable.
  A gate that cannot pass as written is a gate that gets waived at exec time, and the
  waiver belongs in the design rather than in the phase that trips over it.
- **`security-review-changeset` is not reused here, and that is a decision rather than an
  oversight.** That helper is the project's single source of truth for changeset
  construction — it resolves the recorded `**Review Anchor**`, applies its widening
  fallbacks and ancestry guard, and makes untracked non-ignored files diff-visible via a
  transient `git add -N`. It runs at exec Step 8 for this task regardless. It is declined
  for D3's purpose because it subtracts the declared `security.review.exclude-paths.*`
  classes and this task's own later-lettered wf files, so it is not a drop-in for the
  whole-tree stray sweep, and because it emits a diff where D3 wants a count and a line
  listing. Recorded in the same shape as D6's decline of `.cwf/scripts/migrations/`:
  declining a shipped implementation is a decision that has to be visible, or the next
  reader cannot tell it from a duplicate nobody noticed.
- **Two outputs are needed**, because a count and a line listing are different
  questions; `d-` names both commands.

### D4 — Verification by a different reader than the one that made the change

- **Decision**: the change is confirmed through `context-manager hierarchy`, a shipped
  helper that already calls `detect_format`, plus a count check over the three
  directories. Naming the helper is deliberate: "call `detect_format`" alone invites an
  inline `perl -e`, which `.cwf/docs/conventions/shell-hygiene.md` prohibits.
- **The assertion is about stderr, and must say so.** The helper prints `Format: v<x>`
  on stdout and the mismatch block on stderr. An executor capturing stdout alone finds
  no warning whether or not one fired — a vacuous pass. The two streams are captured
  separately and the stderr one is required empty.
- **The liveness control is on stdout, and it is a structural comparison, not a
  byte-identical one.** FR2's "the helper must still produce its output" cannot be
  "stdout matches the baseline capture": the baseline `hierarchy-27.stdout` reads
  `Format: v2.0` and a correct change makes it read `Format: v2.1`, so byte-identity and
  correctness are mutually exclusive for exactly the capture that matters. The control
  is: stdout is still produced, still well-formed, and differs from its baseline **only**
  in the version digit on the `Format:` line. Distinguishing "produced and structurally
  unchanged" from "byte-identical" is what keeps this from collapsing back into the bare
  stderr-absence check FR2 already warns against — a helper that died early also emits
  no warning.
- **One invocation is a whole-tree enumeration.** This follows from the measurement
  above and has two consequences worth stating: FR2's whole-tree half is discharged by
  the same call that discharges the per-task half, and an unrelated directory acquiring
  a mismatch later will fail this check. That is desirable, but it is recorded here so
  that at exec time an unexplained fourth warning reads as new information rather than
  as this change breaking something.
- **Rationale corrected.** An earlier draft required a fresh process per directory,
  reasoning that the memo would suppress a repeat. It would not: the memo is keyed per
  path, so three directories each warn once in one process. The item is gone rather than
  reworded, because a false reason in a design is something a later reader designs
  around.
- **FR2 names four helpers; this establishes one reader.** `task-context-inference`,
  `workflow-manager`, `context-manager hierarchy` and `best-practice-resolve` all reach
  the warning through `detect_format`, so one reader covers the mechanism — but the
  whole-tree enumeration baseline FR2 rests on is `task-context-inference`, and it is
  captured and compared in its own right. Both are in the pre-edit baseline set.

### D5 — The warning assertion goes inside S7, and is demonstrated to fail first

- **Decision**: `t/task-reference-template-version.t`'s S7 stops swallowing warnings and
  asserts them, using an explicit per-case expectation column rather than a derived
  predicate. `e-` holds the statement-level shape.
- **Rationale**: every S7 case writes only `a-plan.md`, so the layout is 2.0 throughout
  and the seven existing fixtures already cover both directions — no new fixture is
  built. It also satisfies FR6's acceptance verbatim ("S7 … captures warnings rather
  than swallowing them"), where a separate subtest would have been a silent deviation.
- **The predicate, corrected.** The warning fires for the cases where `detect_format`
  **reads** a `2.1` header from inside the `## Task Reference` section — three of the
  seven. It is *not* "the case carries a header at all": three further cases contain a
  `Template Version` line that is deliberately not read (two fenced, one after a level-1
  heading), so a literal reading of the earlier wording would have marked six cases as
  firing. This matters precisely because the column is filled in by hand from this
  sentence.
- **The assertion is over the whole collected warning list, not a filtered count.**
  `detect_format` emits five `warn` calls per mismatch and only the first matches
  `/Version mismatch/`; a filtered count would still pass if the other four were
  deleted, and would silently ignore an unrelated warning raised inside the loop. A
  firing case asserts the expected block and nothing else; a silent case asserts the
  list is empty.
- **It must be seen to fail before it is trusted.** The fixtures are temp directories
  independent of tasks 27–29, so the amended subtest passes identically before and after
  the eighteen edits — a test that cannot fail is not evidence. It is landed **before**
  the edits and observed failing once under a deliberately inverted expectation, then
  restored. One run, no new fixture.
- **Conventions of the file it joins**: the existing `write_file` and
  `tempdir(CLEANUP => 1)` idioms are reused, the subtest keeps its `S`-numbered identity,
  and the header comment enumerating what each subtest covers is updated so the file's
  own index does not stop describing it. **`Test::More` stays, and the reason is the
  project constraint, not a style preference**: `docs/conventions/perl.md` makes this
  repository core-modules-only, and `Test2::V0` is neither core, nor installed, nor
  referenced anywhere in the tree. An earlier draft of this file (and of `d-`, where it
  was caught first) carried "`Test2::V0` applies to new files" as though it were a
  project rule; it came from an external best-practice corpus and contradicts the
  constraint. Corrected here at source so the claim stops propagating — a best-practice
  document does not outrank a stated project constraint.

### D6 — Prohibitions

Restated rather than cited, because a prohibition reduced to a citation reads as
permission. This is their single home; `## Constraints` points here.

- **`detect_format` is not edited.** Not to suppress the warning, not to gate it, not to
  downgrade it. A changeset that silenced the signal instead of removing its false
  firing would be smoothing, which this project forbids — and this warning is how the
  defect was found in the first place. That the detector is unmodified is asserted, not
  assumed: `d-` names the check.
- **Every rewrite is a single-match `Edit`.** `replace_all` is not used. A failing
  `Edit` is diagnosed against the file — never worked around with `sed -i`, `perl -pi`
  or any shell substitution, and never widened to a substring target. The natural
  exec-time recovery from a mismatch is exactly the anti-pattern D1's reversal removed,
  so it is forbidden here explicitly.
- **The two `2.0`-pinned helpers are not fixed here.**
  `.cwf/scripts/command-helpers/context-manager.d/version` and
  `.cwf/scripts/validate-migration.sh` will complain about tasks 27–29 after this
  change, exactly as they already do for every other v2.1 task. No header may be
  reverted to quiet them.
- **No general migrator is written**, and no file is renamed or moved. This declines an
  established pattern deliberately: `.cwf/scripts/migrations/` is the repo's home for
  one-shot task-tree migrations, its occupant `migrate-v2.1-file-order` detects v2.1 by
  reading this very header, and the detector's own warning text says "Consider running
  migration to sync files". It is declined because this is a one-off data fix over three
  known directories, not a re-runnable migration over an open set — the distinction that
  directory exists to serve.

## System Design

### Component Overview

- **The eighteen task files** (tasks 27, 28, 29): the subject. One `Edit` each.
- **`CWF::TaskPath::detect_format`** (unchanged, `.cwf/lib/CWF/TaskPath.pm:613`): the
  independent verifier, reached through `context-manager hierarchy`, and the subject of
  FR6's coverage.
- **`t/task-reference-template-version.t`** (S7 amended, header comment updated): the
  permanent assertion that the warning still fires once the three live triggers are gone.
- **The pre-edit baselines** (`<scratch>/task-278/baseline/`): stdout, stderr and exit
  status captured separately for both `workflow-manager status` forms per task, all
  three `context-manager hierarchy` invocations, `task-context-inference` and
  `cwf-manage validate`, with a manifest. These **cannot be regenerated from the working
  tree after the first `Edit`**, which is why the set was completed before this phase
  closed rather than during implementation.
- **Their loss is recoverable, and saying so is the point.** They live under
  `/tmp/claude-{uid}/…`, which no phase gate protects and which does not survive a reboot
  or a tmp sweep. If they are lost: `git checkout 3baff304 -- <the three directories>`
  restores the exact pre-edit content of the only inputs those helpers read, so the
  recapture is deterministic — `cwf-manage validate` was separately established to emit
  nothing time-varying. Recorded because asserting irreversibility where a cheap reversal
  exists is what makes a later executor treat a missing baseline as a reason to proceed
  without one.

No component is added. The task produces no committed executable artefact.

### Data Flow

1. Pre-edit baselines captured (**done**) → `<scratch>/task-278/baseline/`
2. S7 amended, observed failing under an inverted expectation, restored, `prove -r t/`
   green (D5) — **before** the edits, so the assertion is demonstrated rather than
   asserted
3. Eighteen `Edit` calls, each failing unless its whole-line target matches exactly once
4. `context-manager hierarchy` → `Format: v2.1` on stdout, **stderr empty**; count check
   over the three directories (D4)
5. Changeset extent, shape and no-strays established against the recorded baseline (D3)
6. `prove -r t/` green again, and `detect_format` confirmed unmodified (D6, FR4)
7. Post-change captures compared against step 1's baselines (AC5, AC6)

## Interface Design

No API, no data model, no new user-facing surface, and no new invocation: every command
is an existing shipped helper or a git plumbing call. The only *contract* touched is the
value of one metadata field, whose three consumers are enumerated in
`b-requirements-plan.md` under Correction 3.

## Constraints

- **The four scope prohibitions live in D6** — header-only, no detector change, no
  migrator, three directories plus FR6's test file. Not repeated here.
- **The `.claude/rules/cwf-workflow-files.md:11` no-direct-edit rule is exempted for
  this task by the owner's instruction.** The skills would rewrite far more than the
  header, which the header-only constraint forbids. Recorded so the next phase does not
  rediscover the rule and re-litigate it.
- **Scratch paths for this task's own artefacts** follow
  `.cwf/docs/conventions/tmp-paths.md`: derived from the effective UID, never from
  `$TMPDIR` — **and created under the convention's `mkdir -m 0700 -p` guard**, which is
  the half that actually protects the baselines. They are load-bearing evidence (AC5 and
  AC6 compare against them) captured during this phase, so the creation guard and its
  per-level symlink reject are the control, not the derivation rule. Verified live: the
  baseline directory is `drwx------` and its contents `-rw-------`.
  **This does not govern D5's test fixtures**, which keep the target file's
  existing `File::Temp::tempdir(CLEANUP => 1)` idiom — `File::Temp` honours `$TMPDIR` by
  design, is a safe-create with bounded cleanup, and is what `t/taskpath.t` already uses.
  Reading the constraint literally into the test would produce a hand-rolled fixture path
  with no cleanup. **This supersedes a narrower claim in `b-`'s NFR4(d)** — see
  Open Items.
- **Medium-sized command output goes to a file under the task scratch directory** rather
  than into the session transcript, and is then read with the Grep tool. The diff and
  helper captures are squarely that shape, and this also makes each check's result an
  artefact rather than a reading.

## Amendments this phase raised against `b-` — all applied

This section used to list four open questions. **All four were decided by the owner and
applied to `b-requirements-plan.md`**, in `feb0578e` ("Amend requirements from
design-round findings") and `f6729767`, both of which land after this design file's last
substantive revision:

1. **NFR4(d)** — restated to endorse `File::Temp::tempdir(CLEANUP => 1)` for D5's
   fixtures, with the effective-UID rule scoped to this task's own scratch artefacts.
2. **AC6 and Constraints** — now read **five** `WORKFLOW` reports, not two.
3. **FR4/AC4** — the standalone `detect_format($tmpdir)` demonstration is deleted; both
   now route through AC7's S7 assertion, and the unmodified-detector half moved to AC3's
   tree-wide diff.
4. **FR5's stop condition** — the response is defined: revert the three task directories
   to the baseline commit, preserve the captures, escalate. `d-` § "Standing rule" binds
   it to every comparison.

The provenance now lives at each point of use in `b-` (each site carries its own
"amended 2026-09-20, owner decision, on a design-round finding" note), so this section is
a pointer rather than a second copy that can go stale — which is precisely what it had
done: three lenses independently reported it as presenting settled questions as open, and
an executor reading "`d-` cannot invent this" would have concluded the main degradation
path was missing when it is defined two files away.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? — no
- [ ] **People**: Does this need >2 people working on different parts? — no
- [ ] **Complexity**: Does this involve 3+ distinct concerns? — two (the header rewrite,
      the detector's coverage), the second existing only because the first removes the
      detector's last live trigger
- [ ] **Risk**: Are there high-risk components that need isolation? — no
- [ ] **Independence**: Can parts be worked on separately? — yes, but FR6's justification
      depends on FR1 landing

**Result**: 0 of 5 signals triggered. No decomposition.

## Validation
- [x] Design review completed — three rounds; round 3's record is below
- [x] Integration points verified — the three header consumers named in `b-`'s
      Correction 3 are the complete set, each verified by running it
- [x] Pre-edit baselines captured before any `Edit` — **done**, with stdout, stderr and
      exit status separated
- [x] The `b-` amendments this phase raised are decided and applied — see the section
      above. The gate is retired rather than left unticked: an unticked blocking gate
      whose condition was met three commits ago is how a phase stalls on a closed
      question, or gets ticked without checking.

## Plan Review — design

Plan revision reviewed: `64955085a212fa8c97e1696360904530accf432b`
Run key: `64955085a212-1789914016`

**Round-level note — round 3, and the first with a complete record.** Rounds 1
(`a43fb011f3f3`) and 2 (`881b677298f5`) lost five and four of five reports respectively to
the capture defect; both are superseded by this round and their run directories are
retained as evidence. Findings from both were adjudicated at the time and are applied
above, so none is re-raised here.

This round lost four of five to the same defect — the hook stored each reviewer's trailing
acknowledgement in place of its report for improvements, misalignment, security and
best-practice, while robustness was saved by the upgrade guard. **The four bodies were
restored from each lens's own agent transcript for this run**, on the owner's decision of
2026-09-20: the helper-written headers, their run attribution and the run key were not
touched, and each restored file carries a capture note recording what happened to it.
`security-review-classify` reads the scratch `.out` files and so still reports those four
as `error`; the States below are recorded against the preserved reports, which now carry
every reviewer's own verdict block. Known defect (BACKLOG: "the review capture hook stores
a reviewer's post-hand-back acknowledgement instead of its report", Very High), recorded
rather than smoothed.

### Improvements Review

**State**: findings

Summary: the design's open-decisions section lists four amendments the owner already applied two commits ago and leaves an unticked blocking gate against them, and it specifies a re-runnable rewriter the same document forbids building

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/design/64955085a212-1789914016/improvements.md`

### Misalignment Review

**State**: findings

Summary: the changeset extent and stray checks re-derive anchor-to-worktree diff construction that a shipped helper already owns, without reusing it or recording the decline, and a newly authored citation uses the retired section-sign form pointing at a bold label rather than a heading

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/design/64955085a212-1789914016/misalignment.md`

### Robustness Review

**State**: findings

Summary: the design's open-items list and its validation gate still present four questions the requirements file already answered by owner decision, so the executor is told the main failure response is undesigned when it is defined; the no-strays check is whole-tree and cannot pass as written; the changed-file count omits its path scope so a correct change can read as a blocking stop condition; and the one unrepeatable capture set has no loss response despite a cheap recovery existing

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/design/64955085a212-1789914016/robustness.md`

### Security Review

**State**: no findings

Summary: the header rewrite adds no attack surface, the one-match bound is now correctly grounded in the full metadata line and the closed file list, the false temp-path security claim is surfaced to the owner rather than rewritten, and nothing touched is hash-tracked

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/design/64955085a212-1789914016/security.md`

### Best-Practice Review

**State**: findings

Summary: the design still lists four corrections as open for the owner that the requirements file has already applied, and its liveness check requires a helper's output to be unchanged from a baseline the change is supposed to change

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/design/64955085a212-1789914016/best-practice.md`

### Mechanical check

`plan-mechanical-check` reported three `path-advisory` findings, all adjudicated as false
positives: every one is a citation carrying a `:line` or `:range` suffix the probe does not
strip, and all the base paths resolve.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design held: eighteen header edits, no change to `detect_format`, and the warning
covered by a test rather than by an argument. The decision to extend S7 in
`t/task-reference-template-version.t` rather than write a new test file was correct —
the file already owned the three readers of the header, and the fixture table it
already carried took the warning expectation as a fourth column.

The design round also surfaced three defects in the requirements, which were folded
back into `b-` rather than carried here as carve-outs.

## Lessons Learned
The design's central move was refusing the obvious one: the warning could have been
silenced, downgraded, or routed around a migrator, and all three were rejected in
favour of removing the condition that made it false. A check that fires on every
invocation is not noise to be suppressed — it is a check on its way to being ignored,
and the repair is to make it true again.

Choosing an existing test file over a new one also chose its constraints: S7 inherited
the fixture table, and with it the memoisation hazard that made per-case directories
mandatory. That constraint is now recorded at the table rather than left to be
rediscovered.
