# Review window starts at the last disposition - Testing Plan
**Task**: 302.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-302.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: bugfix/302.3-review-window-starts-at-the-last-disposition
- **Template Version**: 2.2
- **Review Anchor**: 6d6820e507e79b9cd04b38bf6b86c557cd28a240

## Goal
Define test strategy and validation approach for Review window starts at the last disposition.

## Test Strategy
### Test Levels
- **Unit (pure)**: `latest_end`, the waiver `reason` read, `review_runs_unaccounted`, and
  the guard's record classifier — all driven from constructed inputs, with no live review.
- **Integration (scratch repo, `t/lib/CWFTest/Fixtures.pm`)**: the producer's step 0, the
  disposition helper, `status_records`, and `checkpoints-branch-manager create`/`verify`.
- **System (live)**: this subtask's own `g-` narrowed by its `f-` round; at the retrospective,
  `create` clean over its own directory; the one-off real-tree check in `g-`.

### Test Coverage Targets
- Every parent `e-` § 302.3 case, every `b-` FR acceptance case, and every reason token or
  `why` value has a test.
- Each decline has a positive twin, so "always declines" cannot pass (TC-3.8).
- Regression: `delete`'s and `phase_round_records`' existing tests stay green unedited.

## Test Cases
### Functional Test Cases
**Parent cases, owned there** (parent `e-` § 302.3, not copied): TC-3.1–TC-3.12 — the window
narrows to the last terminal end or waiver end; each acceptance set; the tip rule and
`end-ambiguous`; the phase bound; every decline token widens and is named; `# credited`;
excluded and commit-state content re-enters; NFR1's one-record-per-file read.

**This subtask's own** (`b-` FR1–FR5; `d-` Steps 2–6):

- **TC-L1 — the end probe and the mark** (d- Step 2)
  - **Given** a candidate end that is absent / not a tree / whose start is not the mark
  - **When** the producer runs step 0
  - **Then** `# credited none tree-absent` / `end-not-a-tree` / `start-not-the-mark`, and steps
    1–3 run. The exit codes that tell "absent" from "error" are pinned first.
- **TC-L2 — disposition message** (FR1)
  - **Given** each route (halt, defer, waive with end, clear), before and after the phase's
    checkpoint
  - **When** it is recorded
  - **Then** exit 0 and that route's sentence on stdout; none of "narrowing", "anchor",
    "window"; `--reason` text never echoed; a refused write exits non-zero.
- **TC-L3 — waiver reason** (FR2)
  - **Given** an artefact with `# credited none <member>` / a narrowed `# credited` / none /
    two / an unknown reason / a `+# credited none …` line only in the diff body
  - **When** `--waive` is recorded
  - **Then** `reason <member>` read back / no reason / refused ×3 with regenerate advice /
    the diff-body line ignored. `--halt` and `--defer` with no `# credited` still record,
    exit 0. A waiver without `reason` parses; `latest_end` is unchanged by `reason`.
- **TC-L4 — `status_records`** (FR3, NFR3)
  - **Given** a staged rename among other records
  - **Then** one record carrying both paths, and the records after it still parse.
    `--literal-pathspecs` is in the argv. `delete`'s tests unchanged and green.
- **TC-L5 — pre-squash guard** (FR3)
  - **Given** a task directory with a subtask directory, built with the fixtures
  - **When** `create` and `verify` run
  - **Then**, one case each:

    | State under the task directory | Result |
    |---|---|
    | untracked file; in the subtask directory | refuse, named, "commit it or remove it" |
    | uncommitted change; staged rename (both paths) | refuse |
    | untracked nested repository | refuse |
    | unreadable subdirectory (mode 000) hiding an untracked file | refuse, merged warning named |
    | untracked symlink to `/dev/null` | refuse |
    | symlinked task directory, or symlinked level above it | refuse |
    | git cannot be read; task number with no directory | refuse |
    | ignored file, incl. via a `.gitignore` inside the task directory | reported, no refusal |
    | device entry (through the `lstat` file-type seam) | nothing |
    | sibling task's file; branch naming no task | nothing / passes |
    | name with a control character | escaped via `printable` |
    | everything committed | success |
- **TC-L6 — review-run accounting** (FR4), constructed trees
  - **Then**: named by `Run key:` / `Report:` / backticked prose ⇒ silent; earlier ⇒ silent;
    later unnamed ⇒ `later-unnamed`; no epoch ⇒ `unordered`; wf names no run ⇒ `skip`;
    malformed name or non-directory ⇒ `malformed`; symlink at any level ⇒ `symlink`;
    unreadable level ⇒ `unreadable`; missing wf ⇒ `review_wf_file`'s reason;
    `plan-reviews/design/` mapped; an escape sequence in a name ⇒ printed via `printable`;
    302.2's shape (two later runs named only in prose ⇒ silent; not mentioned ⇒ two
    `later-unnamed`). Reported from `create`/`verify` without changing the exit status.
- **TC-L7 — the claims rule** (FR5): `session-hygiene.md` states it, marked advisory; each of
  the three SKILL.md files links to it (checked by grep in `g-`).

### Non-Functional Test Cases
- **Performance (parent NFR1, b- NFR1)**: TC-3.11 counts record reads; FR3/FR4 read only the
  task directory (asserted by the sibling-task cases).
- **Security (b- NFR4)**: TC-L2's no-echo; TC-L3's diff-body line; TC-L5's fail-closed rows
  and control-character escaping; TC-L6's symlink and escape cases.
- **Usability (b- NFR2)**: every refusal names the item and the action (TC-L5).
- **Reliability (b- NFR5)**: TC-L6's `unreadable`; nothing skipped silently.

## Test Environment
### Setup Requirements
- Scratch repositories through `t/lib/CWFTest/Fixtures.pm`; no real task tree is read from
  `t/`.
- The mode-000 case runs as an unprivileged user (root can read it; skip visibly if `$> == 0`).

### Automation
- `prove -rQ t/`; new file `t/checkpoints-branch-manager.t`.
- `g-` one-off: `review_runs_unaccounted` over 302.1's committed tree (only `skip`) and
  302.2's (nothing), output recorded in `g-`.

## Validation Criteria
- [ ] Parent TC-3.1–3.12 and TC-L1–L7 pass; `prove -rQ t/` green.
- [ ] `cwf-manage validate` OK, no sha256 drift.
- [ ] The `g-` one-off real-tree results match.
- [ ] Live: this subtask's `g-` changeset carries `# credited … reviewed` from its `f-` round.

## Decomposition Check
No signals beyond `a-`'s borderline complexity; the cases follow `d-`'s steps one to one.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every TC-3.x and TC-L1–L7 case implemented and passing (202 tests in five files).

## Lessons Learned
Pairing each decline with a positive twin (TC-3.8) caught the all-clean-round regression.
