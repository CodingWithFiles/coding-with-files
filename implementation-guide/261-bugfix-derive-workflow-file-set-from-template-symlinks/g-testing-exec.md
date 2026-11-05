# Derive workflow file set from template symlinks - Testing Execution
**Task**: 261 (bugfix)

## Task Reference
- **Task ID**: internal-261
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/261-derive-workflow-file-set-from-template-symlinks
- **Template Version**: 2.2
- **Review Anchor**: b0cee43d3d14ec3be5f1c0424f76c06f0b7f5c2b
- **Reviewers launched**: security,best-practice

## Goal
Execute the test plan in e-testing-plan.md and record actual results.

## Test Execution Summary

`prove -r t/` — **91 files, 1560 tests, all successful** (1559 before the changeset-review
fixes below added TC-12a).
`.cwf/scripts/cwf-manage validate` — **OK.**

No test was skipped, weakened or deleted to accommodate the change. The single retirement
(Assertion 3b, TC-13) is the deliberate one the plan authorised, with its reason recorded in
the file it was removed from.

Three cases in the plan were withdrawn during planning (TC-5, TC-11, TC-14) and two were
merged (TC-15/TC-16). They are recorded below as withdrawn rather than omitted, so the
numbering still lines up against the reviews that cite it.

## Test Results

### Functional

| Case | Result | Evidence |
|---|---|---|
| **TC-1** — the five sets are unchanged (FR2/AC2) | **PASS** | One-shot check against the literal recovered from `4928fff7`; all five identical, order included. Output in `f-implementation-exec.md`, re-run unchanged after the review fixes. |
| **TC-2** — a symlink change moves the enumeration (FR9/AC3) | **PASS** | `t/workflowfiles-v21.t` subtest 10. Adds and removes a symlink with no code edited; also asserts no returned name ends `.template`. |
| **TC-3** — regular file, not a symlink (FR3/AC5) | **PASS** | subtest 11 — the list is unchanged; `t/validate-templates.t` TC-V2 confirms the validator still reports it. Derivation did not become a second, quieter validator. |
| **TC-4** — missing directory (FR4/AC4) | **PASS** | subtest 12. Asserts **the warning**, captured via `$SIG{__WARN__}`, and that it names the directory — not merely the empty return. |
| **TC-5** | **WITHDRAWN** in planning. A chmod-0000 directory is still readable by root, so its honest outcome was a `skip`. TC-4 and TC-6 cover the same branch by routes that always fire. |
| **TC-6** — directory with no accepted entry (FR4) | **PASS** | subtest 13. Warning asserted, and that it says *what* was wrong. |
| **TC-6a** — warns once per process (FR4) | **PASS** | subtest 14. Three calls, one warning. |
| **TC-7** — malformed task types rejected before a path is formed (FR4a/AC4a) | **PASS** | subtest 15. `..`, `../pool`, `/etc`, `a/b`, `''`, `Feature`, `feature ` and `undef`, each through both the lister and the wrapper. The empty-string case is explicit: it must not list the templates directory itself. |
| **TC-8** — `pool` and `install` are not phase sets (FR4a, D1) | **PASS** | subtest 16, calling `template_phase_entries` **directly**, not through the wrapper — the route the defect was invisible through. |
| **TC-9** — unknown type still yields the feature list (FR4b/AC4b) | **PASS** | subtest 7, **unmodified**. That it needed no edit *is* the assertion. |
| **TC-10** — `supported_types()` is exactly the five (AC6) | **PASS** | subtest 8. |
| **TC-11** | **WITHDRAWN** with D5a's missing-type-directory category, which belongs to the successor item. |
| **TC-12** — entry-name shape is a violation, and the fix is not a command (NFR4/AC6a) | **PASS** | `t/validate-templates.t` subtest 11. Four malformed names including a correctly-symlinked `a-task_plan.md.template`; asserts the **absence** of `ln -sfn` and that the offending name is not interpolated into the fix. **Extended after the security review** with a newline-bearing name, plus assertions that no printed field carries a raw control character and that the newline survives as a visible escape. |
| **TC-12a** — a hostile symlink **target** cannot forge a record either | **PASS** | `t/validate-templates.t` subtest 12. **Added during this phase's changeset review**, which found the escape covered the entry name but not the target — see below. |
| **TC-13** — Assertion 3b retired, 3a intact (FR7/AC9) | **PASS** | `t/task-type-inference-rubric.t`, 29 assertions green. 3b replaced by a comment stating it would now compare the symlinks with themselves; 3a untouched and still comparing through its own independent reader. |

### Non-Functional

| Case | Result | Evidence |
|---|---|---|
| **TC-14** | **WITHDRAWN** — it tested the memo's staleness and the owner dropped the memo. TC-2 reads a mutated tree twice, which is the property it protected. |
| **TC-15** — both sweeps complete | **PASS** | Both run below. |
| **TC-16** | **WITHDRAWN**, merged into TC-15. |
| **TC-17** — the fail-open consumers, recorded not tested | **DONE, and one half REFUTED** — see below. |
| **TC-18** — no permission or integrity drift | **PASS** | `cwf-manage validate`: OK. Twelve sha256 refreshes across two rounds (eight after the implementation, four more after the review fixes). No permission violation appeared at any point, so no clamp was needed. |

### TC-15 — both sweep paths, actual output

The `--workflow` path is the one that matters here: it reaches the enumeration **after**
`build_tree` has returned (`status-aggregator-v2.1:326-330`), so a plain run does not exercise
it. Neither script is edited by this task; both run the new code.

`status-aggregator-v2.1 --limit=5` (the plain full-tree sweep) completed over the whole
`implementation-guide/` tree with no warning and no error:

```
* 1 (bugfix): cig-command-permissions - 100%
* 1 (chore): documentation-updates-project-status - 100%
* 1 (feature): cig-commands-implementation - 100%
* 2 (feature): script-based-command-helpers - 100%
* 3 (feature): hierarchical-workflow-system-with-dynamic-step-transitions - 100%
```

`workflow-manager status 261 --workflow`:

```
+ 261 (bugfix): derive-workflow-file-set-from-template-symlinks - 25%
  * a-task-plan.md            Finished  (100%)
  * b-requirements-plan.md    Finished  (100%)
  * c-design-plan.md          Finished  (100%)
  * d-implementation-plan.md  Finished  (100%)
  * e-testing-plan.md         Finished  (100%)
  * f-implementation-exec.md  Finished  (100%)
  - g-testing-exec.md         Backlog   (0%)
  - j-retrospective.md        Backlog   (0%)
```

That eight-phase list is the bugfix set **derived from `.cwf/templates/bugfix/`** — the
end-to-end confirmation that the deleted hash is not being missed by the consumer that reads
the phase set most directly.

### TC-17 — the fail-open consumers, by inspection

The plan called for confirming by inspection that two consumers degrade in the direction that
looks clean, and recording them as known-open. The inspection **refuted one of the two**, and
the correction matters more than the confirmation:

- **`CWF::SubtaskGate` — confirmed fail-open, and knowingly left open.** On an empty phase set
  `$expected` is `[]`, the `for my $file_name (@$expected)` loop body never runs, `@blocking`
  is empty, and per the function's own header comment "Empty list means the child is
  terminal" (`SubtaskGate.pm:184-217`). A gate that could not evaluate a child passes it. This
  was **impossible before this change** — `get_workflow_files` ended
  `|| $WORKFLOW_FILES{feature}` and could not return empty. It is disclosed in FR4/D4, warned
  about at runtime, and deferred by explicit owner decision to the successor backlog entry.

- **`security-review-changeset` — REFUTED. It does not fail open; it over-supplies.** All five
  `expected_files` callsites were checked. The file list that becomes the changeset is not
  derived from `expected_files` at all: on an empty set the anchor falls back and the review
  window **widens** (`:785-786`), the derived exclusion class empties so **more** files are
  supplied (`:1022-1023`, deliberate per its own comment at `:1010-1012`), two more uses are
  unreachable without a `$wf_step_file` that was already declined (`:897-898`, `:911-912`), and
  the last costs disclosure context rather than coverage (`:1082-1083`).

  This was claimed as a fail-open site in `b-requirements-plan.md` FR4, `c-design-plan.md` D4
  and the successor BACKLOG entry. The BACKLOG entry is corrected. **`b-` and `c-` still carry
  the false claim** — correcting them needs their own skills and is flagged for the owner. The
  practical consequence is not cosmetic: the successor's author would otherwise go looking for
  a fix at a helper where the correct action is to change nothing, and "fixing" it by aborting
  would move it away from the fail-wide posture it deliberately holds.

## Coverage

Every failure branch of `template_phase_entries` has a test: bad type (eight inputs), missing
directory, directory with no accepted entry. That was the plan's 100%-required set and it is
met.

**The plan's load-bearing discipline held**: TC-4, TC-6 and TC-6a assert the *warning*, not
the empty return. With FR4 warning rather than throwing, an implementation that silently
returns `[]` passes any return-value-only assertion — and that silent `[]` is precisely the
defect this task exists to remove.

**One coverage gap is now known and is not closed** (raised by the changeset review, not by
this phase's testing): the **partial**-drop case has no test and no runtime signal. Nine
entries accepted and one dropped returns a short list silently; only *total* drop warns. It is
not testable as a defect at this layer because the layer behaves as designed — the gap is that
the copier will write an entry the derivation drops. Recorded against the backlog entry
*"Task creation silently skips a non-symlink template entry"*, which now carries it.

## Changeset review — what it caught, and what was fixed

Both reviewers returned `findings`. Ten findings; **nine fixed in this phase**, one recorded.
The security reviewer's first finding is the substantive one and it is a correct catch against
a fix landed one phase earlier.

### The one that mattered: `_escape` was half a fix, and the test read as though it were whole

The implementation-exec security review found that a control character in a template *entry
name* forges an extra violation record in `cwf-manage validate`'s line-oriented output. That
was fixed. This phase's reviewer found the same injection still reachable through the
**symlink target** — `readlink` output passed raw as the violation's `actual` — and confirmed
it end-to-end against a temp tree, producing a complete forged `[TEMPLATES]` record.

Two things make it worse than the case that was fixed:

- **It is the easier carrier.** `entry-name` needs a planted *filename*; `target` needs a
  planted *symlink target* and no odd filename at all. `target` is also a pre-existing
  category, so its trigger is an ordinary wrong target.
- **The test I added asserted the fix and did not cover it.** `no violation carries a raw
  control character into a printed field` held only over `entry-name` violations, so it would
  have passed unchanged with `$link` still raw. The assertion name overstated its scope —
  which is the failure mode that makes a test worse than no test.

Fixed: `_escape($link)` for the reported `actual` (the raw link still decides the
`pool-name`-vs-`target` branch), the invariant comment widened to name *both* untrusted
inputs, the field-scan assertion widened to every printed field, and **TC-12a** added — a
well-formed entry with a newline-bearing target, which is the path the old assertion missed.

### Also fixed

| Finding | Change |
|---|---|
| The `fix`-string injection guard compared against `$viol->{actual}`, the **escaped** form, so for the one input where escaped ≠ raw it could not catch a regression (bp 1) | Assertions now driven from `@bad`, the raw names. |
| TC-7 used `eval { …; 1 }` in void context and read `$@` as a global — the exact idiom `c-design-plan.md` D6 forbids, in the tests for the thing D6 is about (bp 2) | `my $ok = eval {…;1}; my $err = $@;`, sentinel kept, `$@` captured immediately. |
| The croak wording is pinned by seven assertions while D4 says the message is not a parsing surface (bp 3) | Recorded in the test file as a **deliberate** pin, with the reason: asserting only "it threw" would pass on a croak from anywhere else in the call. |
| Three bare `die $!` in the new tests, in a subtest whose subject is which file is where (bp 4) | Each names its operation and path. |
| `qr/\Q$dir\E\/bugfix/` escapes a slash inside `//` (bp 5) | `qr{…}`. |
| `create_templates_tree`'s `file:` prefix is in-band signalling in a fixture whose purpose is seeding adversarial names (bp 6) | Named options — `entries` / `regular_files`. A name beginning `file:` is now expressible. |
| TC-6a silently depends on the warned-set never having seen its `"$dir\0$type"` key (bp 7) | Comment naming the dependency and the failure it would look like. |
| The unquoted `ln -sfn` fix strings are safe only because the new shape check `next`s first (security 3) | The safety is now stated at the site as **positional**, and what breaks it. |
| `changeset-reviews/**` was not in `exclude-paths.review`, so five full review report **bodies** crossed into this changeset — the rule is that prior reviews cross as summaries, never bodies (security 2) | One glob added to `implementation-guide/cwf-project.json` beside the `plan-reviews` one. It is a config omission that predates the diff, and every reviewing phase from here would otherwise re-ship its predecessor's reports. |

### Recorded, not fixed

- **The fixture interpolates caller-supplied entry names into paths without validation.** Every
  caller passes a literal and the tree is a `tempdir(CLEANUP => 1)`, so it is not live. Noted as
  the shape to watch if a future test ever derives entry names from anything but constants.

Both reviewers independently declined to re-raise the `SubtaskGate` fail-open path (disclosed,
deferred, named successor) and both accepted Assertion 3b's retirement as not a weakening.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/changeset-reviews/testing-exec/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/changeset-reviews/testing-exec/best-practice.md`

Changeset context block: **present**.

## Failures Encountered

None in this phase. Two failures were hit and resolved during `f-` (a stale hash manifest
turning four integrity tests red, and a `BACKLOG.md` round-trip regression caused by this
task's own planning phase); both are recorded in `f-implementation-exec.md` and both are green
here.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All executed cases pass; three withdrawn in planning and one merged, each recorded above with
its reason. `prove -r t/` green at 1560 tests, `cwf-manage validate` OK, both sweep paths
complete.

Two findings of substance came out of this phase, and neither came from a test passing:

1. **TC-17's inspection refuted half of a claim this task had made in three artefacts.**
   `security-review-changeset` does not fail open on an empty phase set; it over-supplies.
   BACKLOG corrected; `b-` and `c-` still carry it and need the owner's call.
2. **The changeset review found the control-character escape was half a fix** — the entry name
   was covered, the symlink target was not — *and* that the test asserting the fix did not
   exercise the uncovered path while being named as though it did. Both fixed, with TC-12a
   added for the path that was missed.

## Lessons Learned
The two findings that mattered both came from a test *passing* — one from inspection refuting
a claim the task had asserted three times, one from a reviewer reading a passing test's name
against its actual coverage. Neither would have been reached by making the suite greener.

A half-applied escape is worse than no escape. The entry name was the obvious injection
carrier; the symlink target was the easier one, needing no odd filename at all. The test that
"proved" the fix scanned only `entry-name` violations while being named as though it covered
every printed field — so it retired the suspicion that would have found the gap. The guard was
also comparing against the *escaped* form, meaning for the one input where escaped and raw
differ it could not have caught a regression at all.

Reviewers check a task's assertions, not only its diff. TC-17 is the evidence: the false
fail-open claim had passed three plan-review rounds untouched, because plan review reads for
internal consistency and this was a statement about another component's runtime behaviour.

Four of the five mid-exec test failures were stale sha256 entries — the integrity signal
working exactly as designed, resolved in-diff per `hash-updates.md`. The fifth was a real
regression introduced by this task's own planning phase, which no planning checkpoint could
have caught because planning checkpoints do not run the suite.
