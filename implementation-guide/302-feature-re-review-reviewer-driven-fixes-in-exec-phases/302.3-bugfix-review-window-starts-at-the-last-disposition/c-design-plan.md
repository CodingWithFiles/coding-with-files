# Review window starts at the last disposition - Design
**Task**: 302.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-302.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: bugfix/302.3-review-window-starts-at-the-last-disposition
- **Template Version**: 2.1
- **Review Anchor**: fc1d60f335487400c4efc927e633e38598ff5fad
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define architecture and design decisions for Review window starts at the last disposition.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

**Scope of this file.** The window is the parent's design and is **not** redesigned here:
parent `c-` D-C (`latest_end`, accept `mark`/`gate`, the tip rule, decline falls through to
steps 1–3), D-D (waiver `end … kind waived [reason <token>]`), § Interface Design (`# credited
<tree12> <reviewed|waived> …` / `# credited none <reason>`) and § Data Flow step 1. A defect
found there goes back to the parent `c-`. This file designs what 302.3's own `b-` adds: FR1
(message), FR2 (reason), FR3 (untracked files), FR4 (run accounting), FR5 (rule text).

## Key Decisions

### D1 — The disposition helper stops judging "late"; every recorded route exits 0 (`b-` FR1)
- **Decision**: delete `successor_anchored`, its `cut` refusal and `EX_NON_NARROWING` from
  `cwf-record-code-review-disposition`. After a successful write it prints one line per route,
  built from validated values only (route, phase letter, wf basename, the end's first 12 hex):
  - waive with end: `recorded a waiver for phase <x> in <file>. The next review can start
    after <end12>.`
  - halt / defer: `recorded a <halt|deferral> for phase <x> in <file>. This does not change
    where the next review starts.`
  - clear: `discharged the code-review bar in <file>. This does not change where the next
    review starts.` (`no code-review bar to discharge in <file>` unchanged).
- **Rationale**: "late" existed because the window start was fixed at the checkpoint anchor.
  With step 0 reading the latest end at review time (parent D-C), a waiver recorded after the
  checkpoint **is** read by the next phase's review, so "non-narrowing" is now false, not just
  badly worded. The `cut` refusal guarded only that judgement. The word "can" keeps the message
  honest: an unusable record still widens (parent NFR5).
- **Trade-offs**: exit code 4 is retired, not reused, so a caller written against it sees a
  usage-shaped change rather than a different meaning. `--reason` is still never echoed
  (`b-` NFR4). Net code removed.

### D2 — The waiver reason is copied from the artefact's `# credited none` line (`b-` FR2)
- **Decision**: `--waive` already parses `--from-changeset`'s context block. It also reads
  the block's `# credited` record — from the context block only, never from the diff body,
  whose lines are untrusted (the rule `context_records` already follows):
  - `# credited none <reason>` with `<reason>` in the closed set ⇒ the window line ends
    `… end <40hex> kind waived reason <reason>`;
  - `# credited <tree12> …` (narrowed) ⇒ no `reason`;
  - no `# credited` record, more than one, or a `none` reason outside the set ⇒ refused as a
    malformed artefact with the existing regenerate advice. After 302.3 the producer emits
    exactly one on every run, and the artefact is scratch-lived and rebuilt each run, so an
    absent record means a producer defect, not an old artefact.
- **Reader**: `# credited` has no window prefix, so it does not fit `context_records_of`'s
  `# <tag> <WINDOW_PREFIX_RE>…` grammar. Add one entry to its tail table for a tag without a
  window prefix, read in the same single pass with the same duplicate check, so the block is
  still read once.
  No flag supplies a reason. The reason does not take part in the `# breach` cross-check,
  which stays prefix equality through `end` (parent D-D).
- **One set**: the decline tokens are one exported list in `CWF::TaskState`, beside
  `latest_end` (their owner). The producer prints from it; the waiver grammar and this route
  validate against it.
- **Rationale**: deterministic, so in code; the owner cannot assert a reason the producer did
  not record (`b-` review, security 3).
- **Trade-offs**: an in-phase waiver (`--round`, 302.4) has no artefact and so no reason;
  302.4 decides whether it needs one.

### D3 — One task-directory status read, two callers; the guard is `checkpoints-branch-manager` (`b-` FR3)
- **Decision**: extract the status read from `.cwf/scripts/command-helpers/task-workflow.d/delete`
  (L368–372) into `CWF::Common::status_records(\%capture_opts, \@git_prefix, $dir_rel)` →
  `(\@records, undef)` or `(undef, $why)`. It keeps everything `delete` relies on: the caller's
  `capture_git` options (`chdir`, `GIT_OPTIONAL_LOCKS=0`) and git prefix (`delete`'s
  `--git-dir`/`--work-tree` onto the main worktree, `--literal-pathspecs`) are passed in;
  **stderr is always merged**, so git's "could not open directory" warning (which exits 0)
  arrives as a record; and the argv is fixed (`status --porcelain=v1 -z --ignored
  --untracked-files=all -- <dir>`). A rename or copy record carries its second path in the
  next NUL field; the split keeps the two together as one record. `delete` passes its own
  context and keeps its classification; behaviour unchanged.
- `checkpoints-branch-manager create` (the documented last guard before the retrospective's
  `git reset --soft`) and `verify` call a new `task_record_gaps($num)` in the same script,
  with `chdir` to the worktree top level, so paths and file tests never depend on the cwd:
  - `!!` (ignored) ⇒ reported on stderr, no refusal;
  - `??` whose path is a character or block device (the sandbox placeholders) ⇒ skipped;
  - **every other record** ⇒ **refuse**, named: an untracked file or directory (an untracked
    nested repository shows as a directory), a change not committed, or a merged git warning
    — the task directory must be fully committed before the squash;
  - `status_records` fails ⇒ refuse, naming why (fail closed);
  - the directory is the task's own (`resolve_any` on the branch's task), which contains its
    subtasks' directories, so they are covered. A branch whose task number resolves to no
    directory ⇒ refuse.
  - Each refusal line names the action: "commit it or remove it".
- A branch that names no task keeps today's pass-through: there is no task directory.
- **Rationale**: `create` is already the pre-squash guard (subtask gate), so no new route and
  no squash helper. Refusing everything except ignored files and device placeholders is the
  fail-closed reading, and the simplest one: no list of statuses to keep current. It reads
  `b-` FR3's "left out of git" as covering an uncommitted change too: the squash commits the
  index, so an unstaged edit under the task directory is lost from the record just as an
  untracked file is.
- **Trade-offs**: extracting rewires `delete`, a destructive, hash-recorded command, to save
  one argv and a split (review, improvements 3). Kept because `b-` NFR3 asks for one parse, and
  the extraction is mechanical with `delete`'s context passed through unchanged; its existing
  tests are the guard. `verify` now also fails on an uncommitted task directory; documented in
  `retrospective-extras.md` § 10. The stop hook `stop-uncommitted-changes-warning` keeps its own
  narrower warning (phase files only, at session end); folding it in is not worth the churn.

### D4 — Run accounting is a pure function in `CWF::TaskState`, reported by the same guard (`b-` FR4)
- **Decision**: `review_runs_unaccounted($task_dir)` → list of `{ dir, wf, why }`:
  - **One walk.** The run-name enumeration inside `phase_round_records` (its `CWF::DirWalk::in_dir`
    walk: every level `lstat`ed before it is entered, ENOENT told from a symlink or a read
    error, names filtered by `$RUN_KEY_RE`) is split out as a private helper both callers use.
    It is extended to return what it now drops: a non-matching name or a non-directory entry
    ⇒ `malformed`; a symlinked level, or a symlinked run directory ⇒ `symlink`, not descended;
    an unreadable level ⇒ `unreadable`. The phase directories under each family are found the
    same way.
  - **Mapping**: each family/phase goes to its wf file through `review_wf_file($task_dir,
    family => …, phase => …)` (b/c/d via `%PLAN_SHAPED`, f/g via `round_letter`), whose `$why`
    values (`no-wf-letter`, `wf-absent`, `wf-symlink`, `task-dir-unreadable`, …) pass through
    as the entry's `why`. `round_phase` is not used: it covers only round-bearing phases.
  - **Named** keys (owner, 2026-10-11): the file's run key from the existing accessor
    (`exec_run_key_get` for f/g, `plan_review_header_get` for b/c/d), plus every on-disk key
    that occurs inside a backtick span of the wf text. Every `Report:` pointer and every prose
    mention the writers produce is backticked, so the span scan covers both; it is the only new
    recogniser. Keys come from disk and are compared as strings, never opened as paths.
  - Only the task's own directory (subtasks are checked at their own retrospective).
  - A wf file that names no key ⇒ one `skip` entry for that phase (forward-only, visible);
    otherwise an unnamed run whose epoch (`run_key_epoch`) is greater than the greatest named
    epoch ⇒ `later-unnamed`; an unnamed run with no epoch ⇒ `unordered`.
- `checkpoints-branch-manager create`/`verify` print each entry on stderr through
  `CWF::Common::printable`; it never changes the exit status (a report, not a refusal).
- **Rationale**: pure over the directory and wf text (testable without a live review); one
  walk of the review tree and one wf mapper (`b-` NFR3); the guard is where 302.2's gap was.
- **Trade-offs**: the backtick rule is looser than the `Run key:` accessor alone (owner chose
  it, 2026-10-11, so prose-named runs count). A hand-written unbackticked mention outside the
  `Run key:` line would not count; the writers never produce one.

### D5 — The claims rule lives in `session-hygiene.md`; three skills link it (`b-` FR5)
- **Decision**: add a short § to `.cwf/docs/conventions/session-hygiene.md` beside "the on-disk
  state is authoritative", marked advisory and naming D3/D4 as its mechanical half. One-line
  links from `cwf-implementation-exec`, `cwf-testing-exec` and `cwf-retrospective`
  SKILL.md.

## System Design
### Component Overview
| Component | Change | `b-` |
|---|---|---|
| `security-review-changeset` | step 0 via `latest_end`, `# credited`, decline in `# anchor` (parent D-C) | parent FR5/FR6 |
| `CWF::TaskState` | `latest_end` (parent); exported decline set (D2); waiver `reason` parse; run-name walk split out of `phase_round_records`; `review_runs_unaccounted` (D4) | parent, FR2, FR4 |
| `cwf-record-code-review-disposition` | D1 messages, exit 0; D2 reason copy | FR1, FR2 |
| `CWF::Common` | `status_records` (D3); `# credited` entry in the context-record tail table (D2) | FR2, FR3 |
| `.cwf/scripts/command-helpers/task-workflow.d/delete` | uses `status_records` with its own git context; no behaviour change | FR3 |
| `checkpoints-branch-manager` | `create`/`verify`: untracked refusal, ignored report, run report | FR3, FR4 |
| `security-review.md` | ladder caveat, `credited` (parent); item 1 of the over-cap gotchas rewritten (D1) | FR1 |
| `retrospective-extras.md` § 10 | `create` now refuses untracked task files | FR3 |
| `session-hygiene.md`, three SKILL.md | D5 | FR5 |

### Data Flow
1. Review (parent): step 0 → `latest_end(mark)` → narrowed window with `# credited …`, or
   `# credited none <reason>` and steps 1–3.
2. Over cap → halt → owner waives with `--from-changeset` → D2 copies the `none` reason → D1
   prints the plain line, exit 0.
3. Next review (parent): step 0 reads that waiver's end.
4. Retrospective → `checkpoints-branch-manager create` → D3 refuses on untracked files, reports
   ignored → D4 reports unaccounted runs → squash → `verify` repeats both.

## Interface Design
```text
waiver window line   window … files <n> end <40hex> kind waived [reason <token>]    (parent D-D)
disposition stdout   <prog>: recorded a waiver for phase <x> in <file>. The next review can start after <end12>.
                     <prog>: recorded a <halt|deferral> for phase <x> in <file>. This does not change where the next review starts.
                     exit 0 | 1 usage | 2 io | 3 already       (4 retired)
status_records       CWF::Common::status_records(\%capture_opts, \@git_prefix, $dir_rel)
                       → ([records], undef) | (undef, $why)        (stderr merged)
unaccounted runs     CWF::TaskState::review_runs_unaccounted($task_dir) → ({dir, wf, why}, …)
                     why ∈ later-unnamed | unordered | skip | malformed | symlink | unreadable
                           | review_wf_file's own reasons
guard stderr         checkpoints-branch-manager: not committed in task <n>: <record>; commit it or remove it   (refuses)
                     checkpoints-branch-manager: ignored in task <n>: <path>        (report)
                     checkpoints-branch-manager: review run <dir> (<why>), phase file <wf>   (report)
```

## Constraints
- Perl core only; `git … -z`; printed paths through `printable`.
- `latest_end` and `review_runs_unaccounted` spawn no git (parent NFR3).
- Forward-only: no `reason` on old waivers; old run directories reported as `skip`, never
  refused.
- Hash-recorded files refresh in the commit that changes them; the allowlist seed is unchanged.

## Decomposition Check
- [ ] **Time**: no.
- [ ] **People**: no.
- [x] **Complexity**: borderline (window, disposition, record completeness); D1–D2 sit on the
      window's token set, D3–D5 are small and share one guard.
- [ ] **Risk**: no — D3 refuses only on untracked files; D4 only reports.
- [ ] **Independence**: partly; kept together (`a-`).

## Validation
- [x] Design review completed
- [x] Every `b-` FR maps to a decision: FR1 D1, FR2 D2, FR3 D3, FR4 D4, FR5 D5
- [x] Integration points verified against the code named above (by the design review)

## Plan Review — design

Plan revision reviewed: `ee7b88d601ed93da111bf5c684ba9fcd49e419c5`
Run key: `ee7b88d601ed-1791718092`

Mechanical check (0a): one `path-high` finding — the delete subcommand cited without its
`.cwf/scripts/command-helpers/` prefix; applied.

### Security Review

**State**: findings

Summary: extracted git-status helper must keep literal pathspecs and fail closed on git's unreadable-directory warning or untracked files can hide; file-only filter drops nested-repo dirs; run accounting follows symlinks above the run dir

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/design/ee7b88d601ed-1791718092/security.md`

### Best-Practice Review

**State**: no findings

Summary: design follows the Perl and Claude Code best-practice sources; one shared decline-token set, deterministic pure checks, fail-closed refusal on unreadable git state, and the retired exit code is not reused

### Improvements Review

**State**: findings

Summary: run accounting should reuse the existing review_wf_file mapper (round_phase cannot map requirements/design plan runs); the three "named" recognisers collapse to one backtick-span scan; extracting the status read into a shared helper rewires the destructive delete command for a one-line saving, and its path-only signature cannot carry delete's git options

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/design/ee7b88d601ed-1791718092/improvements.md`

### Robustness Review

**State**: findings

Summary: run-accounting check would flag every requirements/design plan-review run as unmapped (step-to-file table covers only implementation) and has no outcome for malformed names or a missing phase file; untracked-file guard lets git's merged unreadable-directory warnings and tracked-change records pass, so it does not fail closed; waiver-reason read does not fit the existing context-record grammar, and its no-record path would refuse rather than omit

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/design/ee7b88d601ed-1791718092/robustness.md`

### Misalignment Review

**State**: findings

Summary: run accounting re-walks review dirs that phase_round_records already enumerates; its round_phase mapping would mark every requirements/design plan-review run unmapped (review_wf_file exists); key parse ignores existing Run key/Report recognisers; status_records drops delete's main-worktree git context

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/design/ee7b88d601ed-1791718092/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Built as designed, with the deviations f- records (every preserved round is a candidate; the mark is the previous tip or its ladder).

## Lessons Learned
A credit rule must bind every input that grants credit; designing only the digest left a forgeable path.
