# only copy symlink templates warn on non-symlink - Testing Plan
**Task**: 262 (bugfix)

## Task Reference
- **Task ID**: internal-262
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/262-only-copy-symlink-templates-warn-on-non-symlink
- **Template Version**: 2.2
- **Review Anchor**: d87ee89bdfc4e8d18391de774166da7c09e310fc

## Goal
Define the test strategy that establishes, for every acceptance criterion in
`b-requirements-plan.md`, either a named automated case or a recorded reason why the
property has no runtime observation.

Two properties shape this plan and are not negotiable inside it:

1. **Red before green (AC11)**. This is a bugfix. A case that passes against the
   unmodified `template-copier-v2.1` is testing the wrong thing. Every functional case
   below carries an explicit *expected red shape*, so a wrong-looking red is not accepted
   as evidence.
2. **The extraction must be invisible (AC5, FR5)**. `t/validate-templates.t` is not a test
   this task writes — it is the **control**. It must remain byte-unmodified and green at
   every point in the sequence, which is why the one new classifier assertion lives in a
   separate file.

## Test Strategy
### Test Levels
- **Unit**: `classify_entry`'s single property that is unobservable through `validate` —
  bare `return;` in list context (D1c). One case, one new file.
- **Integration / system**: the copier end-to-end, run as a real process against a
  synthetic repo built by `make_repo` (`t/template-copier-standing-requirements.t:57-68`)
  and driven by `run_helper` (`:90-111`) / `create_task` (`:114-129`). This is where all
  refusal, exit-status and diagnostic behaviour is asserted, because the observable the
  requirements name — *what stderr says and what the created task contains* — only exists
  at process level.
- **Regression / control**: the whole of `prove -r t/`, with `t/validate-templates.t`
  singled out as the bit-identity checkpoint for the extraction.
- **Differential (acceptance)**: pre-change vs post-change run against the repository's
  **real** templates. FR5's claim is equality with the old script, which no assertion
  about the new script alone can establish.

### Test Coverage Targets
- **AC coverage**: 100% — every AC1–AC11 maps to a named case below, or to a recorded
  inspection with its reason. This is the target that matters here; line coverage is not
  tracked in this project (`Devel::Cover` is non-core and the suite is core-only Perl).
- **Critical paths**: the two decision points the task creates — `classify_entry`'s
  clean/violation split, and the copier's four outcomes per entry (skip-silently,
  warn-and-continue, `exit 2`, push). Every branch exercised.
- **Edge cases**: hostile entry names (control characters, shell metacharacters),
  entry *shapes* that are neither file nor symlink (a directory), symlink targets that
  are dangling, foreign, or absolute, and the degenerate all-bad type directory.
- **Regression**: `prove -r t/` green, and the FR5 differential clean.

## Test Cases
### Functional Test Cases

Unless stated, each case: **Given** a synthetic repo from `make_repo` whose copied
`.cwf/templates/<type>/` is then mutated by the local `break_entry($repo, $type, $name,
$how)` helper; **When** the copier is invoked through `create_task`; **Then** as below.
"Red shape" is what the case must do against the *unmodified* copier (AC11).

- **TC-1** (AC1, FR1/FR2 — regular file)
  - **Given**: `a-task-plan.md.template` replaced by a regular file with the same name.
  - **When**: a task is created for that type.
  - **Then**: the task directory contains **no** `a-task-plan.md`; stderr carries
    **exactly one** `[CWF] WARNING:` line naming the entry, what was found and the repair
    route; exit status unchanged from the entry-absent run.
  - **Red shape**: today the entry is silently skipped — the task is created without the
    file and stderr is empty. Fails on the missing warning, not on the file set. This is
    the case that most directly encodes the reported defect.

- **TC-2** (AC1 — directory)
  - **Given**: `a-task-plan.md.template` replaced by a **directory** of that name. It
    passes the `\.template$` candidacy filter and is neither file nor symlink.
  - **Then**: as TC-1.
  - **Red shape**: silently skipped, stderr empty.

- **TC-3** (AC9 — dangling exact-form symlink)
  - **Given**: an entry whose target is exactly `../pool/<name>` but the pool file is
    absent.
  - **Then**: **`exit 2`**, the copier's own `Target: … (not found)` message, and **no
    task directory created**.
  - **Why it is called out**: four of five design lenses found independently that the
    naive extraction would delete this gate — `classify_entry` classifies this entry as
    *clean* (the target string matches), so only the copier's surviving `-f $pool_file`
    check catches it. This case is the regression detector for D1e.
  - **Red shape**: **passes today.** Recorded deliberately as *not* AC11 evidence — it is
    a preservation case, and its value is that it must be green both before and after.

- **TC-4** (AC2 — foreign target) — **gated on OD-1/the containment widening**
  - **Given**: an entry symlinked to a target outside `.cwf/templates/pool/`, including
    one reached by `..` traversal (which `rel2abs` does not resolve).
  - **Then**: refused on TC-1's terms.
  - **Red shape**: today the entry is a symlink, so it is copied — the created task
    contains content from outside the pool. Fails on the file set *and* the warning.
  - **Gate**: this case is written and run only if the owner accepts the containment
    widening at plan review. If the owner declines, TC-4/TC-5 are dropped and AC2 is
    marked not-applicable in `g-testing-exec.md` — not silently omitted.

- **TC-5** (AC2 + security finding S1 — absolute target)
  - **Given**: an entry symlinked to an absolute path.
  - **Then**: refused; the run's only consequence is the warning; the classification is
    reported as `target` or `pool-name`.
  - **Why**: `classify_entry`'s violation branch does `-e "$dir/$link"` on the untrusted
    target to choose between two `fix` strings. This task moves that stat onto the
    `/cwf-new-task` path — including the first task created in a freshly cloned tree.
    The exposure is existence-only (no open, no read) and is kept deliberately, so this
    case exists to pin that it stays existence-only.
  - **Gate**: same as TC-4.

- **TC-6** (AC9 — unreadable symlink)
  - **Given**: an entry that is a symlink whose `readlink` fails.
  - **Then**: **`exit 2`** with the **copier's** message — not an uncaught module `die`
    and not exit 255.
  - **Why**: `classify_entry` inherits `validate`'s `die` on this path. The copier wraps
    the call in a success-flag `eval` precisely so the process-level contract survives.
  - **Red shape**: passes today (the copier's own `readlink` check fires). Like TC-3, a
    preservation case, not AC11 evidence.

- **TC-7** (AC7, FR7 — the floor)
  - **Given**: a type directory in which **every** candidate entry is a non-symlink.
  - **Then**: non-zero exit (`exit 2`), no success claim on stdout, and **no destination
    directory on disk**. The floor sits after `discover_templates` and before
    `standing_requirements_preflight`, so it lands before `copy_templates`' `make_path`.
  - **Red shape**: today this produces a *silent success* with an empty task directory —
    the worst outcome in the defect's family, and the strongest single piece of AC11
    evidence.

- **TC-8** (AC6, FR6 — the `b-` consequence)
  - **Given**: `b-requirements-plan.md.template` is the refused entry.
  - **Then**: **two** stderr lines — the generic refusal, plus a distinct line naming the
    loss of standing-requirements injection.
  - **Why**: `standing_requirements_preflight` returns a no-op `undef` when the `b-`
    template is absent, so the gate disappears silently. FR6 exists to make that audible.
  - **Red shape**: neither line emitted.

- **TC-9** (candidacy filter — negative case)
  - **Given**: a `README` (no `.template` suffix) in the type directory.
  - **Then**: **silence** — no warning, no refusal, exit unchanged.
  - **Why**: the fix must not turn every stray file into noise. `next unless $file =~
    /\.template$/` stays in the copier and stays *before* the classifier call.
  - **Red shape**: passes today. Preservation case.

- **TC-10** (AC8, NFR4 — crafted name)
  - **Given**: an entry name carrying a newline **and** a control character.
  - **Then**: **exactly one** stderr line, with the name escaped (`_escape`'s
    `\xNN` form) rather than emitted raw.
  - **Why**: a name that can forge a line break can forge a second, plausible-looking
    diagnostic. `check_perl5opt()` guarantees the UTF-8 layer on stderr, so the escape
    class covering `[\x00-\x1f\x7f]` is sufficient for this sink.
  - **Red shape**: no line emitted at all.

- **TC-11** (NFR4 — no injectable repair text)
  - **Given**: an entry name containing a shell metacharacter.
  - **Then**: the copier's warning contains **no `ln -sfn` text**.
  - **Why**: `$v->{fix}` is **omitted** from the copier's line by construction — the
    repair is carried by naming `cwf-manage validate` as the route. This case must hold
    because the raw name never reaches this sink, *not* because the entry-name gate
    happened to fire first.
  - **Companion, not a new case**: `t/validate-templates.t:240`'s
    `index($_->{fix}, $raw)` guard — that no `fix` string interpolates a planted entry
    name — must stay green. It depends on `fix` being **defined**; `index(undef, …)`
    returns 0 and would make the guard pass vacuously for every violation. The
    `entry-name` category therefore keeps its current non-command `fix` **string**. The
    `undef` in `c-design-plan.md`'s Interface Design block is an error carried from the
    design and is not to be implemented.

- **TC-12** (AC3, FR3 — exit-status parity)
  - **Given**: a type directory with one offending entry, and the same directory with
    that entry simply absent.
  - **Then**: identical exit status from both runs. Warn-and-continue, not fail.

- **TC-13** (D1c — list context)
  - **Given**: a clean entry.
  - **When**: `my @v = classify_entry($dir, $type, $name);`
  - **Then**: `@v` is **empty**, not a one-element `(undef)` list.
  - **Home**: a **new** file `t/validate-templates-classify-entry.t`. It must **not** go
    into `t/validate-templates.t`, whose `use CWF::Validate::Templates qw(validate);`
    (`:13`) would gain `classify_entry`, die at Exporter **import** against the
    unmodified module, and bail the whole file — destroying both the AC11 evidence and
    the control in one move.
  - **Red shape**: a **bail by absence** (`Undefined subroutine … classify_entry`). This
    demonstrates nothing about behaviour and is explicitly **not** part of the AC11
    evidence. Recorded so it is not counted as such.
  - **Scope**: one case. Record-shape and `field`-value assertions are **not** duplicated
    here — TC-V2–TC-V5 in `t/validate-templates.t` already pin them one frame up, since
    `validate` becomes a push-if-truthy over `classify_entry`.

- **TC-14** (AC5, FR5 — differential against the real templates)
  - **Given**: the repository's actual `.cwf/templates/`, and the pre-change script
    obtained by `git show HEAD:.cwf/scripts/command-helpers/template-copier-v2.1`.
  - **When**: both scripts run into two destinations under
    `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-262/`
    (`mkdir -m 0700 -p`; EUID-derived per `.cwf/docs/conventions/tmp-paths.md`, never
    `$TMPDIR`), in **both** `--format` modes.
  - **Then**: identical stdout, exit status, created file **set** and file **modes**.
  - **Harness constraint**: the pre-change copy must be written **inside**
    `.cwf/scripts/command-helpers/` under a temporary name, because the script does
    `use lib "$FindBin::Bin/../../lib"` — from a scratch directory `CWF::TaskPath`,
    `CWF::Common` and `CWF::WorkflowFiles` are not found, and the "before" run would die
    at compile time, making the diff compare a failure against a success. **Delete it in
    the same step.** This is an instruction, not an assumption: `cwf-manage validate` is
    allowlist-based — it checks only files recorded in `script-hashes.json` and never
    scans for unexpected ones — so a leftover copy is invisible to the gate.
  - **Blind spot, recorded**: this diff runs over a **well-formed** tree, so the
    broken-symlink `Target: $pool_file (not found)` message never prints during it. That
    string's stability is guarded by TC-3, not by this case. Hence `$pool_file` is derived
    as `File::Spec->rel2abs("../pool/$file", $type_dir)` — built from the literal rather
    than from a readlink value that could have been swapped, and byte-identical to today's
    value.

- **TC-15** (control — the extraction is invisible)
  - **Given**: `t/validate-templates.t`, **unmodified**.
  - **Then**: green at three points — before any change, after `Templates.pm` is changed
    but before the copier is touched, and at the end. The middle checkpoint is the cheap
    one; establishing it there is what makes a later failure attributable.
  - **Sequencing gate**: if this file is not green in the Step 2 red run, the control is
    broken and implementation does not proceed.

- **TC-16** (AC4, FR4 — predicate count)
  - **Then**: after the change, no code path in `template-copier-v2.1` decides what counts
    as a phase template by a pattern other than the one FR1 names.
  - **Method**: **inspection, recorded in `g-testing-exec.md`** — a dead-code property has
    no runtime observation, and this is the AC most easily written so that it passes
    today. The evidence is the deletion of `get_phase_sequence` and `compute_next_action`
    plus a grep showing the surviving matches are confined to `BACKLOG.md`,
    `CHANGELOG.md`, and the wf files of Tasks 44, 47, 48 and 261 — historical mentions in
    the archaeological record, which must not be edited.
  - **Not covered by this AC**: agreement with `CWF::WorkflowFiles::phase_entry_name`.
    That is OD-1, out of scope unless the owner reopens it.

### Non-Functional Test Cases
- **Performance (NFR1)**: no dedicated benchmark. The change adds one subroutine call and
  one `lstat`-class syscall per candidate entry, on a directory of ~10 entries, once per
  task creation. Asserted by inspection: the new code introduces no loop, no recursion and
  no additional directory walk. A benchmark here would measure noise.
- **Security (NFR4)**: TC-5 (untrusted-target stat kept existence-only), TC-10 (escaping,
  exactly one line), TC-11 (no injectable repair text) plus its companion guard in
  `t/validate-templates.t:240`. No new `exec`/`system`, environment variable, hook
  registration or write path is introduced — asserted by inspection of the diff.
- **Usability (NFR2)**: TC-1, TC-6, TC-8. The message must name the type, the entry, what
  was found, and the route to repair. Judged at `g-` by reading the captured stderr, not
  by a regex — a diagnostic that satisfies a regex and still reads badly has passed the
  wrong test.
- **Reliability (NFR5)**: TC-3, TC-6, TC-7, TC-12. The governing rule is that a refusal
  never leaves a **partial** task on disk: either the run continues without that file
  (TC-1/TC-12) or it exits before anything is written (TC-3/TC-6/TC-7).
- **Maintainability (NFR3)**: `prove -r t/` green; the net line count of the production
  change is **negative** (D2 deletes ~70 lines and the fix adds no new predicate); and no
  surface is added without a caller. The rejected fixture extension is the worked example
  — three options on `CWFTest::Fixtures::create_templates_tree` were planned and dropped
  once its only consumer was confirmed to be `t/workflowfiles-v21.t`, which neither new
  test reaches.

## Test Environment
### Setup Requirements
- Core-Perl only; no non-core module in production, tests or one-off helpers. macOS
  system-perl portability is a hard constraint.
- `prove -r t/` run bare — `PERL5OPT=-CDSLA` is already in the session environment; an
  inline assignment is not to be used.
- Synthetic repos only. **No test touches the repository's own
  `.cwf/templates/`** — except TC-14, which *reads* it and writes only to scratch.
  `make_repo` builds each repo by `cp -a` of the live `.cwf`, and its
  `--baseline-commit=` + `'0' x 40` trick supplies a baseline for a repo with no commit.
- Scratch root for captured output:
  `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-262/`, created with
  `mkdir -m 0700 -p`. EUID-derived per `.cwf/docs/conventions/tmp-paths.md`; never
  `$TMPDIR`.
- Local `break_entry($repo, $type, $name, $how)` helper (~10 lines) inside the new test
  file, matching the per-file-private-harness pattern the suite already uses.

### Automation
- Framework: `Test::More` under `prove -r t/`, the project's only test runner.
- New files: `t/template-copier-symlink-refusal.t` (TC-1..TC-12) and
  `t/validate-templates-classify-entry.t` (TC-13).
- No CI integration point to add — `prove -r t/` is the gate, run at `f-` (green) and
  again at `g-`.
- The red run's output is captured to
  `…/task-262/red-run.txt` and the failing count quoted in `f-implementation-exec.md`.

## Validation Criteria
- [ ] Red run recorded: N failing assertions in `t/template-copier-symlink-refusal.t`;
      a bail-by-absence in `t/validate-templates-classify-entry.t` (**not** AC11
      evidence); `t/validate-templates.t` unchanged and **green**. Implementation does not
      proceed if that last is untrue.
- [ ] TC-3, TC-6, TC-9 green **both** before and after — preservation cases, named so they
      are not mistaken for AC11 evidence when they pass in the red run.
- [ ] `prove -r t/` green after the change, with no test disabled or skipped.
- [ ] TC-14 differential clean on all four axes (stdout, exit status, file set, modes) in
      both `--format` modes; the temporary pre-change copy deleted.
- [ ] TC-16's inspection recorded in `g-testing-exec.md` with the grep evidence.
- [ ] AC2's disposition explicit: TC-4/TC-5 run, or AC2 recorded not-applicable with the
      owner's decision — never silently absent.
- [ ] `cwf-manage validate` clean, with all **three** recorded files rehashed
      (`Templates.pm`, `template-copier-v2.1`, `central-template-pool.md` at `0444`).

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: OD-1/OD-3 remain open owner decisions; TC-4/TC-5 are gated on the first.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Executed with four deviations, all recorded in `g-testing-exec.md`: TC-6 was constructed after
this plan's own "not constructible" assessment; TC-4/TC-5 were run rather than gated on OD-1
(and carry provisional-on-OD-1 comments); TC-7b was added from a robustness finding; and two
predicted red shapes were wrong. Final: `Files=93, Tests=1604, PASS`, 44 new assertions.

## Lessons Learned
This plan made one significant error and one good call.

**The error**: foreclosing TC-6 as "not constructible" because a real `readlink` failure on an
entry `lstat` has already confirmed is a symlink needs root or a race. That is true of the
**trigger** and irrelevant to the **property**, which was the copier's translation of a module
`die` into its own `exit 2` — constructible with a stub. The cost was not hypothetical: the
dead `$@ // 'unknown error'` expression lived on precisely that uncovered path and was caught
by three review lenses instead of by a test.

**The good call**: NFR2 was originally to be judged by *reading* the stderr rather than by
matching a regex. That is the right way to judge whether a message is good and the wrong thing
to rely on as a regression gate — a human read does not survive the next edit. Of the
four-part contract only "names the entry" was actually asserted, so a later change could have
made the second warning a duplicate of the first and still passed 42/42. TC-8 now asserts the
second line's content.

Both lessons are the same lesson from opposite ends: state the property under test separately
from the way you happen to observe it.
