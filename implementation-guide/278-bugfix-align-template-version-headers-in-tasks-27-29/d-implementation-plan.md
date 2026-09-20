# Align template-version headers in tasks 27-29 - Implementation Plan
**Task**: 278 (bugfix)

## Task Reference
- **Task ID**: internal-278
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/278-align-template-version-headers-in-tasks-27-29
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice
- **Review Anchor**: 85d8e843604a6787f3b26fcdb9b7b3b3ad60da9a

## Goal
Execute the eighteen header rewrites and the S7 amendment decided in `c-design-plan.md`,
and establish each acceptance criterion in `b-requirements-plan.md` with the commands
below.

This file holds the mechanics the design phase deliberately excluded — command lines,
patterns, expected counts and statement-level test edits. Where a number or a path
appears here it is the single authority for it, written out literally rather than left
to be re-derived at exec time.

## Literals used throughout

Written once, used verbatim below. No placeholders: a step is read and executed
literally, and a rollback command whose operand must be re-derived is the worst place
for that.

- **Baseline commit**: `3baff304`
- **The three directory paths** (`<3dirs>` below expands to all three, always together):
  - `implementation-guide/27-bugfix-standardise-script-naming`
  - `implementation-guide/28-feature-enhance-workflow-scope-and-control-instructions`
  - `implementation-guide/29-bugfix-fix-order-of-workflow-steps`
- **Scratch leaf** (per `.cwf/docs/conventions/tmp-paths.md`, effective-UID-derived,
  never `$TMPDIR`): `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278`
  - baselines already captured in
    `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/baseline/` —
    **this directory already exists**, so the pre-edit captures in Step 1 need no `mkdir`
  - post-change captures go in
    `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/after/`, created at
    step 10 with an all-literal
    `mkdir -m 0700 -p /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/after`
    — the `0700` is the convention's mandatory first-use guard against symlink
    pre-creation under a world-writable `/tmp`, and shell redirection does not create
    intermediate directories.
  - **No `…` abbreviation is used below.** Every path is written in full. An earlier
    revision wrote `…/task-278/after/`, which is not executable text and, read against
    the leaf defined above, expands to `task-278/task-278/after/`. `<3dirs>` is the only
    abbreviation in this file and it is defined immediately above.
- **Every git command is prefixed `sleep 1 &&`** (background git holds `.git/index.lock`
  and the call fails without it). Written into each command below rather than left as a
  standing note.

## Files to Modify

### Primary — the eighteen headers (one line each)

Every file carries exactly one occurrence of the target line, verified. The `f-` and
`g-` files in all three tasks already read `2.1` and are **not** touched.

**Task 27** (5), under `implementation-guide/27-bugfix-standardise-script-naming/`:
`a-task-plan.md`, `c-design-plan.md`, `d-implementation-plan.md`, `e-testing-plan.md`,
`j-retrospective.md`

**Task 28** (8), under
`implementation-guide/28-feature-enhance-workflow-scope-and-control-instructions/`:
`a-task-plan.md`, `b-requirements-plan.md`, `c-design-plan.md`, `d-implementation-plan.md`,
`e-testing-plan.md`, `h-rollout.md`, `i-maintenance.md`, `j-retrospective.md`

**Task 29** (5), under `implementation-guide/29-bugfix-fix-order-of-workflow-steps/`:
`a-task-plan.md`, `c-design-plan.md`, `d-implementation-plan.md`, `e-testing-plan.md`,
`j-retrospective.md`

### Supporting — the detector's coverage

`t/task-reference-template-version.t` — S7 amended, `@CASES` gains a fourth column, the
header comment at `:3-14` updated.

### Not modified, and asserted so

`.cwf/lib/CWF/TaskPath.pm`. D6 forbids touching it; step 16's tree-wide diff proves it
was not, by its absence from the list.

## Standing rule — the stop condition applies to every comparison

`b-requirements-plan.md` FR5 defines the trigger and the response. It binds **every**
verification step from step 8 onward, not only the status comparison:

- **Triggers**: output that is empty or malformed; an exit status that **differs from the
  value recorded in
  `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/baseline/manifest.txt`**
  (not "non-zero where baseline was zero" — `task-context-inference` exits **1** at
  baseline, and the realistic failure is 1 → 3); a phase reported absent that exists on
  disk. **Also**: S7 passing under step 6's inverted expectation.
- **Response**: `sleep 1 && git checkout -- <3dirs>`, **preserve**
  `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/baseline/` and the
  failing output, escalate to the owner. Do not retry, do not adjust the criterion, do
  not continue to the next check. This is the command most likely to be run under
  pressure, so it carries no abbreviation beyond `<3dirs>`, which is defined above.
- **Why the rollback is safe here, stated so it is not copied blind**: those three
  directories hold frozen historical records, so this task's eighteen one-line edits are
  the only uncommitted content they can carry. The same command in a phase whose paths
  also hold in-flight authored work would destroy it with no reflog to recover from.

## Implementation Steps

### Step 1 — S7 lands first, and is seen to fail (AC7, AC4)

1. [ ] Add a fourth element to each `@CASES` entry in
       `t/task-reference-template-version.t:33-55`: the expected warning count.
       **The predicate**: the warning fires where `detect_format` *reads* a `2.1` header
       from inside the `## Task Reference` section — cases 1 (`normal`), 2 (`heading
       between the section and the field`) and 5 (`the section heading is matched
       case-insensitively`) → **`5`**; cases 3, 4, 6 (a `Template Version` line present
       but deliberately **not** read — two fenced, one past a level-1 heading) and case 7
       (no field) → `0`. Six of seven carry the string; three warn. **Five, not one** —
       `detect_format` emits five `warn` calls per firing (see step 4); an earlier
       revision of this step said `1` while step 4 said `5`, which is the contradiction
       this correction removes. **Check each value against the fixture body**, not by
       re-deriving it from this sentence: the design phase had to correct this predicate
       once already.
       Emission is *also* gated by the once-per-path memo
       (`!$warned_mismatch{$full_path}++`, `.cwf/lib/CWF/TaskPath.pm:645-646`); the
       counts of `5` hold only because S7 builds a fresh `$tmp/s7-N` directory per case.
       Consolidating those fixtures would silently drop every expectation to `0`.
       **The column is explicit rather than derived, and that is a decision**: `c-` D5
       chose an explicit per-case expectation over a predicate such as
       `defined $want ? 5 : 0`, and `b-` FR6 requires the mismatch precondition be
       asserted rather than inherited. A derived form couples the warning expectation to
       the same column it is meant to corroborate independently.
2. [ ] Replace S7's `local $SIG{__WARN__} = sub { };` (`:95`) with a **local
       `warnings_from`** defined in this file. `t/workflowfiles-v21.t:23` holds exactly
       this capture wrapper — **copy its shape; it cannot be called**, being a file-scoped
       `sub` that is neither exported nor in `t/lib/CWFTest/`. Note it returns only the
       collected list and discards the code's return value, so **capture
       `detect_format`'s return separately** — step 4 asserts both. Keep the handler
       `local` to the iteration so it does not leak into S8 below.
3. [ ] **Close S7 with `done_testing;` and delete its `plan tests => scalar @CASES`.**
       No multiplier of `@CASES` is correct: the assertion set is asymmetric — three
       assertions for each firing case, two for each silent one (see step 4), so the true
       count is `3 * 3 + 2 * 4 = 17`, not `2 * @CASES = 14`. A hard-coded plan here would
       assert a uniformity the subtest does not have, and the executor meeting the
       resulting plan/actual mismatch at step 6 — the one step that deliberately induces a
       failure — cannot tell it from the failure being demonstrated. `done_testing` is
       what the project's Perl testing guidance prescribes when the count is not itself a
       meaningful assertion. The sibling subtest's `plan tests => 2 * @CASES + 2` (`:74`)
       is left alone; its assertion set *is* uniform.
4. [ ] Assert, **per case**: `detect_format`'s return value (the existing assertion — it
       is **retained**, and the count in step 3 depends on that), **plus** the collected
       warning list's length, **plus**, for the three firing cases only, that
       `$warnings[0]` matches `/^WARNING: Version mismatch in \Q$dir\E$/`. So three
       assertions for cases 1, 2 and 5; two for cases 3, 4, 6 and 7. A firing case
       collects **5** warnings; a silent case collects **0**.
       - Five because `detect_format` emits five `warn` calls per mismatch
         (`.cwf/lib/CWF/TaskPath.pm:647-651`) and only the first matches
         `/Version mismatch/`, so a filtered count would still pass with four fifths of
         the diagnostic deleted.
       - **Not** an exact-text assertion over all five: three of them are advisory prose
         ("Using header version…", "Consider running migration to sync files") and
         pinning that wording makes a later reword a test failure, which is how a test
         becomes something people edit rather than read. Length plus first line catches
         every deletion and any unrelated warning, without the wording contract.
       - The first line interpolates `$full_path`, so build the expectation from the
         per-case `$dir`, not a literal. Note the fifth warn ends `\n\n`, so a
         split-on-newline construction would yield six elements, not five.
5. [ ] Update the header comment at `:3-14` so the file's own index describes what S7
       now covers.
6. [ ] **Demonstrate the test has teeth**: invert one case's expected count, run
       `prove -r t/ > /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/baseline/prove-inverted.out 2>&1`,
       and confirm that case fails. **If it passes under inversion the assertion is
       vacuous**: that blocks the change and takes the standing stop condition above —
       revert, preserve, escalate. It is not a result to explain. S7's fixtures are temp
       directories independent of tasks 27–29, so without this the assertion passes
       identically either side of the change and proves nothing. Copy the observed
       failure text into `g-testing-exec.md` from that file.
7. [ ] Restore the inverted value and run
       `prove -r t/ > /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/baseline/prove-pre-edit.out 2>&1`,
       green, before proceeding. **This is the restored run from step 6, not a third
       suite run** — invert, run, confirm, restore, run. (Redirected like every other
       command: an unredirected test runner is the canonical medium-output case and its
       lines would join every remaining turn of the exec session.)
       **Both files go under `baseline/`, which already exists** — they are pre-edit
       artefacts, `after/` is not created until step 10, and shell redirection does not
       create intermediate directories. This also matches AC7, which locates the inverted
       run's output alongside the baselines.

### Step 2 — The eighteen rewrites (AC1)

8. [ ] For each of the eighteen files, one `Edit` call:
       - `old_string`: `- **Template Version**: 2.0` **plus its trailing newline**
       - `new_string`: `- **Template Version**: 2.1` plus its trailing newline
       - `replace_all`: **not used** (D6 prohibits it)
9. [ ] If any `Edit` fails, **stop**. Diagnose against the file — a trailing space, a
       line-ending difference. Do **not** reach for `sed -i`, `perl -pi` or any shell
       substitution, and do not widen the target to a substring. Report the **path, the
       line number, and a byte-level rendering of that single line** (`cat -A`-style) —
       not the file's contents, which would dump historical document bytes into the
       transcript for no gain.

### Step 3 — One post-change capture, then assertions over it (AC2, AC5, AC6)

10. [ ] `mkdir -m 0700 -p /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/after`
11. [ ] Re-run the **full** baseline command set into
        `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/after/` by
        **re-running the script that captured the baselines**, not by retyping its eleven
        invocations:
        `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/capture-baselines.pl`
        holds the exact argv, filenames and manifest format. Take its output directory
        from `$ARGV[0]` (defaulting to `baseline`) and run it with the single argument
        `after`. Hand-retyping
        eleven invocations cannot keep the promise of "the same filenames, the same
        stdout/stderr separation and the same exit-status manifest", and any argv drift
        would surface downstream as a behaviour change rather than as a capture mistake —
        against a stop condition that blocks.
        - Two defects in that script to fix or work around while editing it: it calls
          `POSIX::_exit(127)` in the forked child after a failed `exec` without
          `use POSIX`, so that path dies confusingly instead of exiting 127; and its
          `mkdir` takes no mode, which is why step 10's explicit `mkdir -m 0700 -p`
          stays and the script must not be the thing that creates `after/`.
        - The set: both `workflow-manager status` forms for each of 27/28/29,
          `context-manager hierarchy` for each, `task-context-inference`, and
          `cwf-manage validate`. **One capture. Every check below reads these files
          rather than re-invoking**, so no two checks can read different processes'
          output while naming the same command.
12. [ ] Assertions over the captured files:
        - `after/hierarchy-{27,28,29}.stdout` **diffed against their baselines, with the
          sole differing line being `Format:`** — `v2.0` → `v2.1`. Not a containment
          check: "contains `Format: v2.1`" is satisfied by a truncated or partial
          capture, which is exactly the vacuous pass FR2's positive control exists to
          exclude. The baseline files are three lines (`Task:`, `Path:`, `Format:`), so
          the structural comparison costs nothing.
        - `after/hierarchy-{27,28,29}.stderr` are **empty**. Note: this is a **whole-tree**
          assertion, not a per-task one — one `hierarchy` invocation enumerates the whole
          tree and emits every mismatch block (the three baseline `.stderr` files are
          byte-identical at 736 bytes, which is the same fact three times). Two of the
          three are confirmatory, not independent evidence. **A warning naming a
          directory other than 27, 28 or 29 is new information to report, not this change
          breaking something.**
        - `after/task-context-inference.stderr` free of `Version mismatch`; its exit
          status still **1**, matching the manifest.
        - `after/validate.stdout` **byte-identical** to `baseline/validate.stdout` (914
          bytes, five `WORKFLOW` reports — five is expected, not a problem to
          adjudicate; `cwf-manage` does not call `detect_format`, so none of those lines
          can move).
        - `after/status-{27,28,29}.stderr` and `after/status-{27,28,29}-wf.stderr` are
          all six **empty**. This is the per-task evidence AC2 turns on, distinct from
          `hierarchy`'s shared whole-tree block: the manifest records these at **474 /
          520 / 478** bytes at baseline, one task each. A non-empty one takes the
          standing stop condition — it must not be absorbed into the "expected
          difference" below.
        - Both `status` forms' **stdout** per task compared against baseline. A
          difference there is **expected** and is explained, not blocked:
          `status-aggregator-v2.0` applies v2.0 names to directories that have none, so
          the post-change numbers are the corrected ones. Baseline oddity to carry:
          `--workflow` output is byte-identical to the plain form for all three. **This
          sentence is about stdout only** — an earlier revision let it absorb a stderr
          that failed to empty.
13. [ ] *(deleted)* The dedicated
        `git diff 3baff304 -- .cwf/lib/CWF/TaskPath.pm` is gone. `b-` FR4 records it as
        "**deleted rather than kept**", subsumed by step 16's tree-wide diff in which
        `.cwf/lib/CWF/TaskPath.pm` must simply not appear. Keeping it *alongside* the
        tree-wide form would be harmless duplication; keeping it *instead of* the
        tree-wide form — which is what this plan did — trades one check for two and loses
        the whole "some other tracked file was edited" class in the trade. The step
        number is retained as a tombstone rather than renumbering twenty-one steps.
14. [ ] Grep tool over `<3dirs>` (not bash `grep`, per
        `.cwf/docs/conventions/subagent-tool-selection.md`):
        - `^- \*\*Template Version\*\*: 2\.1$` → **24** matches
        - `^- \*\*Template Version\*\*: 2\.0$` → **0** matches
        24 rather than 18 because six headers already read `2.1`. The anchors keep the
        prose line at
        `implementation-guide/27-bugfix-standardise-script-naming/j-retrospective.md:156`
        out of the count.
15. [ ] **Do not "fix" the two `2.0`-pinned helpers.**
        `.cwf/scripts/command-helpers/context-manager.d/version` (exits 3, prints a
        version-discrepancy block) and `.cwf/scripts/validate-migration.sh` (exits 2,
        "Template Version 2.0 not found") will now complain about tasks 27–29 exactly as
        they already do for every other v2.1 task. That is the expected outcome, recorded
        in FR2 as knowingly excluded. **No header may be reverted to quiet them**, and
        neither helper is edited here.

### Step 4 — Changeset shape (AC3)

16. [ ] **The extent check is tree-wide, per `b-` AC3 and `c-` D3** — not scoped to the
        three directories. **Before the checkpoint commit**, worktree form, all literal:

        `sleep 1 && git diff --numstat -z 3baff304 -- . ':(exclude)implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29' ':(exclude)BACKLOG.md'`

        → exactly **19 entries**: the 18 header files at `1 1` each, plus
        `t/task-reference-template-version.t` (Step 1 lands it before the eighteen edits,
        so 19 is the correct tree-wide count, not 18). `.cwf/lib/CWF/TaskPath.pm` is
        among the paths that must **not** appear. After the commit the same check is
        `3baff304..HEAD` in place of `3baff304`: the two-dot form reads committed
        revisions only and reports zero entries against an uncommitted tree, while the
        bare form is empty once committed.
        - **The exclusion pathspec is written out rather than described.** "Excluding
          this task's own directory" is exactly where an executor improvises, and an
          improvised exclusion silently widens or narrows the criterion. Both exclusions
          are load-bearing: an unexcluded whole-tree diff over this range carries this
          task's own wf files and its `plan-reviews/` tree, so the naive form fails on
          the task's own artefacts.
        - **`-z`**, per `docs/conventions/git-path-output.md` and `c-` D3, which decided
          the form so it would not be re-derived here. This output is parsed per entry.
17. [ ] `sleep 1 && git diff 3baff304 -- <3dirs> > /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/after/diff.out`,
        then Grep that file: every `+`/`-` content line matches
        `^[-+]- \*\*Template Version\*\*:`. Two commands because `--numstat` emits counts
        and cannot feed a line-shape check. **This one stays scoped to `<3dirs>`** — it is
        the *shape* property, which `c-` D3 defines over the three directories; the test
        file's diff is legitimately not a header line.
18. [ ] **Two checks, not one — `c-` D3 states the split.**
        - **The assertion**:
          `sleep 1 && git status --porcelain=v1 -z -uall -- <3dirs>` → no added file.
          Scoped, parsed, and `-z` for the same reason as step 16.
        - **The observation**: a whole-tree `git status --untracked-files=all` is still
          run before each commit, read by eye. It necessarily lists this task's own
          `f-implementation-exec.md`, `g-testing-exec.md` and plan-review records, so it
          **cannot be a pass/fail gate**; anything unexpected in it is **reported to the
          owner, never staged** — `git add -A` is prohibited.

### Step 5 — Close

19. [ ] `prove -r t/ > /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/after/prove-final.out 2>&1`,
        green.
20. [ ] Checkpoint commit via `cwf-checkpoint-commit`, which stages the wf file and the
        review record.
21. [ ] If `cwf-manage validate` reports a **permission** violation, run
        `cwf-manage fix-security` on sight. A **sha256** violation is surfaced, never
        smoothed.

## Test Coverage

- **Regression (permanent)**: S7 in `t/task-reference-template-version.t` — the detector
  warns for a read mismatch and stays silent otherwise, asserted by list length and
  identifying line across seven existing fixtures.
- **Demonstration (one-off, recorded)**: the inverted-expectation run in step 6, which is
  what converts FR6 from asserted to demonstrated.
- **No new test file, and `Test::More` stays** — the project is core-modules-only
  (`docs/conventions/perl.md`), and `Test2::V0` is neither installed nor referenced
  anywhere in this repo. An earlier draft of this plan cited a "`Test2::V0` for new
  files" rule as though it were project convention; it came from an external
  best-practice corpus, not from CwF, and stating it here would have planted a false
  settled rule in a committed record. The corpus guideline in fact says `Test::More`
  "remains correct for existing suites and where you want zero new deps (it is core)", so
  half of it had been quoted — there was never a conflict to resolve.
- **S7 closes with `done_testing;`**, not a hard-coded plan. Its assertion set is
  asymmetric — three per firing case, two per silent one — so no multiplier of `@CASES`
  is correct, and a hard-coded count would assert a uniformity the subtest does not have.
- **Not tested, by decision**: the eighteen rewritten files. They are frozen historical
  records and a guard over them would protect against an edit nobody will make. The
  detector is live code and is where the coverage goes.

## Validation Criteria

- [ ] AC1 — 24 anchored `2.1`, 0 anchored `2.0` (steps 8, 14)
- [ ] AC2 — no `Version mismatch` in the captured stderr; the two `2.0`-pinned helpers
      excluded by name and not "fixed" (steps 12, 15)
- [ ] AC3 — one tree-wide `--numstat -z` against the baseline with both exclusions: 19
      entries (18 headers at `1 1` plus the test file), line shape over the three
      directories, no added file (steps 16–18)
- [ ] AC4 — `.cwf/lib/CWF/TaskPath.pm` absent from step 16's tree-wide list; warning
      demonstrated firing *and* silent by S7 (steps 16, 1–7)
- [ ] AC5 — both status forms compared with stderr and exit status; differences
      explained; the standing stop-condition rule followed if tripped (steps 11, 12)
- [ ] AC6 — `validate` stdout byte-identical (step 12)
- [ ] AC7 — `prove -r t/` green, S7 observed failing under inversion first (steps 6, 7, 19)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? — no
- [ ] **People**: Does this need >2 people working on different parts? — no
- [ ] **Complexity**: Does this involve 3+ distinct concerns? — two
- [ ] **Risk**: Are there high-risk components that need isolation? — no
- [ ] **Independence**: Can parts be worked on separately? — ordering matters (S7 before
      the rewrites), so no

**Result**: 0 of 5 signals triggered. No decomposition.

## Plan Review — implementation

Plan revision reviewed: `c3a6626cd92dcfb355dd779958f87c0e183ec866`
Run key: `c3a6626cd92d-1789914499`

**Round-level note — round 2, and the round that caught two exec-stoppers.** Round 1
(`47c72bd1d33f`) lost three of five reports and is superseded; its run directory is
retained as evidence and its findings were applied then, so none is re-raised.

This round the capture defect took **all five**. Every body was restored from its own
lens's agent transcript for this run, on the owner's decision of 2026-09-20: the
helper-written headers, their run attribution and the run key were not touched, and each
restored file carries a capture note. `security-review-classify` reads the scratch `.out`
files and so reports all five as `error`; the States below are recorded against the
preserved reports, which carry every reviewer's own verdict block. Known defect (BACKLOG:
"the review capture hook stores a reviewer's post-hand-back acknowledgement instead of its
report", Very High).

**Two findings here would have failed at exec rather than degraded quietly**: two capture
files redirected into a directory not created until three steps later, and a
`plan tests => 2 * @CASES` that does not match the 17 assertions the same steps prescribe
— the latter landing at exactly the step that deliberately induces a failure, where a plan
mismatch is indistinguishable from the failure being demonstrated.

**One finding is declined and flagged for the owner**: improvements finding 2, to derive
S7's warning expectation from the existing `template_version` column rather than adding a
fourth. The reviewer's mutation analysis holds, but `c-` D5 and `b-` FR6 both require the
expectation be asserted rather than inherited. See that report's Author Response — the
argument against my position is recorded there rather than answered away.

### Improvements Review

**State**: findings

Summary: the changeset-extent check was narrowed to three directories and then needed a second per-file check bolted back on, where one tree-wide diff covers both and the class neither sees; and the test amendment adds a hand-filled expectation column that restates a column already present

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/implementation/c3a6626cd92d-1789914499/improvements.md`

### Misalignment Review

**State**: findings

Summary: the changeset extent and stray checks drop the NUL-separated form and the tree-wide scope that the requirements and design phases had already decided, and revive a per-path detector check the requirements phase deleted as subsumed

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/implementation/c3a6626cd92d-1789914499/misalignment.md`

### Robustness Review

**State**: findings

Summary: two capture files are written into a scratch directory the plan does not create until three steps later, the amended test plan count does not match the assertions the same step prescribes so the subtest dies on a plan mismatch, and the changeset checks still use the per-path form the requirements replaced with a tree-wide diff, leaving accidental edits outside the three task directories asserted by nothing

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/implementation/c3a6626cd92d-1789914499/robustness.md`

### Security Review

**State**: no findings

Summary: all-literal commands with no untrusted interpolation, scratch dir uses the sanctioned 0700 first-use guard and no $TMPDIR derivation, edited files are outside the hash manifest so integrity output cannot move, and the destructive git-checkout rollback already carries its safe-here invariant

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/implementation/c3a6626cd92d-1789914499/security.md`

### Best-Practice Review

**State**: findings

Summary: the prescribed 2-per-case test plan count disagrees with the 2-or-3 assertions the same steps prescribe, and an undefined ellipsis abbreviation in five supposedly-literal commands doubles the scratch leaf

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/implementation/c3a6626cd92d-1789914499/best-practice.md`

### Mechanical check

`plan-mechanical-check` reported 14 `path-advisory` findings, all adjudicated as false
positives: cited paths carrying line suffixes the probe does not strip.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All 21 planned steps executed, in order, with no deviation from the file list: the
eighteen header edits were one `Edit` each, all at line 8, all first-time successes,
and `t/task-reference-template-version.t` changed by `+56 −13`. The plan's
before/after capture harness (`capture-baselines.pl`, run as `baseline`, `after` and
`verify`) is what made TC-5 a positive control rather than an absence check.

One plan-level item was declined during execution and recorded with its reason:
improvements finding 2 on this file — deriving S7's warning expectation from the
existing `template_version` column rather than adding a fourth. That remains open for
the owner.

## Lessons Learned
Planning the capture harness as a step in its own right, rather than as something the
exec phase would improvise, is why the evidence for "the warning is gone" is a diff
against a recorded baseline. A plan that says "verify the warning no longer appears"
gets an absence check; a plan that says "capture stdout before, capture after, diff"
gets a control.

The plan did not anticipate that an assertion added mid-phase in response to a review
finding would need the same demonstration as the planned ones. It does not have a step
for that, and the gap showed.
