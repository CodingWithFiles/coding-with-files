# Settle phase vs workflow step terminology - Testing Plan
**Task**: 306 (chore)

## Task Reference
- **Tracker ID**: internal-306
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/306-settle-phase-vs-workflow-step-terminology
- **Template Version**: 2.2
- **Review Anchor**: 39850beed21f0c15750954d7f401aa13881c994a

## Goal
Show that every acceptance criterion of [b-requirements-plan.md](b-requirements-plan.md)
(FR1–FR13, AC1–AC5) holds for the design in
[d-implementation-plan.md](d-implementation-plan.md) (D1–D6), and that no old name changes
behaviour (NFR5). Binding restatements: `implementation-guide/` history, `BACKLOG.md` and
`CHANGELOG.md` history are not rewritten; existing tests that pin old strings are
updated, **never disabled**; old names are pinned only by alias tests (NFR3).

## Test Strategy
### Test Levels
- **Unit** (`prove`, core Perl only): the D2 subs in `CWF::TaskLayout`, the `WorkflowFiles`
  accessors, D3 `resolve_renamed_flag`, D4 `phase_config`.
- **Integration**: each renamed helper run as a subprocess against a fixture task tree —
  stdout, files written, exit status and stderr compared between old and new flag.
- **System**: install fixtures (`t/install-bash-reinstall.t`) by both methods;
  `cwf-manage validate` over tampered links; the planning write-guard hook end to end.
- **Acceptance (g-)**: the FR11 census, the FR4 caller grep and the FR13 copy grep run
  over the tracked tree and classified in g-; `prove -rQ t/` and `cwf-manage validate`
  green.

### Test Coverage Targets
- Every FR AC case named in b- has at least one assertion (traceability below).
- Every old public form (FR4, 6 rows plus classify) has a both-forms test.
- Every refusal path asserts its exit code **and** that the raw value is not echoed where
  b- requires it.
- Regression: the whole existing suite stays green with pins updated, none skipped.

## Test Cases
### Shared definitions (FR6, FR13; D2)
- **TC-1 — Derived stems, fail closed.**
  - **Given** the repo's template pool. **When** `known_phase_stems()` is called. **Then**
    it returns an arrayref equal to the ten v2.1+ stems.
  - **Given** a fixture pool with one type's set undetermined. **When** called. **Then**
    `(undef, $reason)`; a resolver, the changeset helper and classify each refuse with a
    usage error whose message carries `$reason`, and the reason text is not accepted as a
    stem.
- **TC-2 — Pure pairing.** `phase_group_of`, `review_token_of` and `round_stem_of` agree
  with `plan_type_of_letter` / `round_table()` for every letter and stem; unknown → undef;
  `review_token_of`'s image equals `%RUN_MARKER`'s phase tokens; the round-limit set
  (`_round_limit_stems` less `review`) is a subset of `known_phase_stems()`; the
  accessors return copies (mutating one does not change the next call); the
  `_round_table` contract test passes against the accessor.
- **TC-3 — `resolve_phase_selector` (FR6 AC).** One assertion each: grouping names
  `plan`, `implementation-exec`, `testing-exec`; a stem (`design-plan` → `plan`); a
  letter (`c` → `plan`, by the task's layout); a glob within one group (`*-exec` is
  cross-group → refused; `implementation-ex*` → `implementation-exec`; `d*-plan` →
  `plan`); no match; cross-group; `*-plan` (refused: matches `task-plan` /
  `testing-plan`); each no-group stem (`task-plan`, `testing-plan`) and v2.1+ letter
  (`a`, `e`, `h`, `i`, `j`); a letter on an undetermined layout (refused); regex
  metacharacters (`.*`, `[a-z]`, `(plan)`, `plan|x`) are literal and do not match; a
  traversal-shaped value (`../x`, `plan/../../x`).

### Alias flags (FR4, FR5; D3)
- **TC-4 — `resolve_renamed_flag`.** New only: value, no warning, `name_used` new. Old
  only: same value, one stderr warning naming both flags (and not the value),
  `name_used` old. Both, same value: accepted with the warning. Both, different: usage
  error naming both. Neither: undef.
- **TC-5 — `security-review-changeset`.** `--wf-step=X` and `--phase-stem=X` give the
  same stdout, output file and exit status for each review-keeping stem; the warning on
  the old name only; both-given conflict; a traversal value refused via each name;
  `\A…\z` anchoring (`--phase-stem=$'implementation-exec\n'` refused); `--help` names
  `--phase-stem` and its value domain, not `--wf-step`. `TaskState`'s internal call uses
  the new flag.
- **TC-6 — `alignment-resolve`, `best-practice-resolve`.** Old `--phase=<g>` equals
  `--phase-glob=<g>` for each group (output file, content, exit); `--phase-stem` refuses
  a no-group stem; the output filename is `…-<group>.out` for every selector form and
  never contains raw input; traversal refused via each of the three names; `--help`
  names the new flags.
- **TC-7 — `security-review-classify`.** `--phase requirements`, `--phase=requirements`,
  `--phase-stem requirements-plan` and `--phase-stem=requirements-plan` give identical
  output; likewise for each exec stem; `--phase-stem=requirements` refused (exit 1, not
  echoed); `--phase=requirements-plan` refused; `--dir D --phase-stem S` pairs (no
  "given together" error); a traversal value refused via both names before any path is
  built; `--help` names `--phase-stem`.
- **TC-8 — `workflow-manager control`.** `--current-step` and `--current-phase` give the
  same two lines for every phase file of a v2.2 fixture; traversal (`../../x`,
  `b-requirements-plan/../../x`) refused exit 1 with the raw value absent from stderr;
  a valid name with no file, and `c-design-plan` on a chore, exit 3; a fixture whose
  layout is undetermined still answers for a valid name; every `--current-step` value
  in the shipped skills (grep-derived) is accepted.

### Config (FR7; D4)
- **TC-9 — `phase_config` resolver and readers.** Old only, new only, both: per-leaf
  merge with `phase_config` winning (e.g. old `retrospective.bump_version: false` kept
  beside new `review.max_review_rounds`); old per-phase `max_review_rounds` beats new
  `review` (lookup order unchanged); a non-object key and a non-object block under each
  key contribute nothing and validate reports them; an invalid `max_review_rounds`
  under each key is `round-limit-invalid`, including one shadowed by a valid value
  under the other key; `round_limit`'s `source` names the key actually used; helpers
  print nothing about the old key; `cwf-manage validate` warns on the old key naming
  `phase_config`, and names both when both are present; `cwf-version-bump` /
  `cwf-version-tag` read `phase_setting` the same under either key.

### Output fields and hook (FR3, FR8; D6)
- **TC-10 — `task-context-inference`.** On the correlated and the uncorrelated path,
  `phase:` and `workflow_step:` (and `phases:` / `workflow_steps:`) are both printed with
  equal values; the verbose label reads `Phase:` and appears once; the POD's documented
  fields and line counts match each path's printed output. The planning write-guard
  hook, end to end, **allows** a protected-file write in a correlated exec phase and
  still denies one in a plan phase.

### Doc links and validation (FR9; D5)
- **TC-11 — Links and validate.** `cwf-manage validate` fails, naming the path, for each
  old path: absent, a regular file, a regular directory, an absolute target, retargeted
  (`../x`, `other`), dangling; passes for the correct links. Per install method
  (read-tree, copy): a forced install over an old-layout `.cwf/` with a real
  `workflow-steps/` directory leaves each old path a symlink whose readlink is exactly
  `phases` / `phases.md`, and a file reads through each old path
  (`workflow-steps/requirements.md`, `workflow-steps.md#status-values` heading).
  `cwf-check-tree-symlinks` accepts both links unmodified.

### Vocabulary, prose, completion (FR1, FR2, FR10–FR13)
- **TC-12 — Headings.** `## Phase Semantics`, `## Always-Required Phases` and
  `## Ten Phases (v2.1)` exist; `t/task-type-inference-rubric.t`'s pin is updated; a
  grep finds no tracked citation of the old anchors outside task history.
- **TC-13 — Repository checks (run and recorded at g-).**
  - FR11 census (prose word-bounded, identifiers case-insensitive substrings) with every
    hit classified into b-'s categories; an unclassified hit fails.
  - FR4 caller grep: no old form outside alias handling and its tests.
  - FR13 grep: no stem or phase-group list outside the shared definition (`%RUN_MARKER`
    is the review-token vocabulary, per d- D2).
  - FR1: `## phase group` exists; the value domains are defined or pointed to from
    `## phase stem`; no glossary entry uses the deprecated terms except to name them.
  - FR10: `design-alignment.md` §2/§4 cover every FR4 row. FR12: the `BACKLOG.md` entry
    lists each FR4 row and states the links stay.

### Non-Functional Test Cases
- **Security (NFR4)**: TC-3, TC-5–TC-8 traversal and no-echo cases; TC-11 tamper cases
  fail rather than warn; `script-hashes.json` records `phases/*.md` and `phases.md`,
  and not the old paths; every recorded edited file's hash refreshed (validate clean).
- **Usability (NFR2)**: each deprecation warning is one plain line saying what to use
  instead, on stderr, and the run with an old flag exits 0 when the new flag would;
  `#status-values` resolves at the new path.
- **Reliability (NFR5)**: TC-5–TC-10 compare old-name and new-name outcomes byte for
  byte, excluding only the warning line.
- **Performance (NFR1)**: none (b- NFR1).

## Test Environment
### Setup Requirements
- Fixture task trees built in per-test temp dirs (existing `t/` helpers); fixture pools
  with an undetermined type set for TC-1 / TC-3; an old-layout `.cwf/` for TC-11.
- Never write the real repo's config or task tree; config cases use fixture
  `cwf-project.json` files.

### Automation
- `prove -rQ t/` (core Perl, `Test::More`); new tests sit beside the files they cover
  (e.g. `t/task-layout.t`, `t/workflow-manager-control.t`, `t/validate-config.t`,
  `t/install-bash-reinstall.t`).
- TC-13's repository checks are run once at g- with their output captured to the task
  scratch dir and the classification recorded in `g-testing-exec.md`.

## Traceability
| b- | Test cases |
|---|---|
| FR1 | TC-13 |
| FR2 | TC-12, TC-13 (census) |
| FR3 | TC-10 (hook), TC-13 (census) |
| FR4 | TC-5–TC-8, TC-13 (caller grep) |
| FR5 | TC-4–TC-8 |
| FR6 | TC-1, TC-3, TC-6 |
| FR7 | TC-9 |
| FR8 | TC-10 |
| FR9 | TC-11 |
| FR10, FR12 | TC-13 |
| FR11 | TC-13 |
| FR13 | TC-1, TC-2, TC-13 |
| NFR2–NFR5 | Non-Functional Test Cases |

## Validation Criteria
- [ ] TC-1 – TC-12 pass under `prove -rQ t/`
- [ ] TC-13 checks recorded and classified in g-, no unclassified hit
- [ ] `cwf-manage validate` clean; hashes refreshed
- [ ] No existing test disabled; old names pinned only by alias tests

## Decomposition Check
Same two signals as a-/b-/d-; one task, per the owner (2026-11-12).

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
