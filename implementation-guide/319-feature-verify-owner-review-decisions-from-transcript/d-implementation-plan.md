# Verify owner review decisions from transcript - Implementation Plan
**Task**: 319 (feature)

## Task Reference
- **Tracker ID**: internal-319
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/319-verify-owner-review-decisions-from-transcript
- **Template Version**: 2.2
- **Review Anchor**: f24c8e9bc3634e84d10d0a97a270f3a76b44d75d
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment,privacy

## Goal
Implement Verify owner review decisions from transcript following the approved design and requirements.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends Simple (a new module of about 300 lines, three CLI modes,
  three trust-file rules) and some Efficient (a transcript scan per decision). Buys
  Useful (a tapped answer replaces a pasted command) and Correct (the dialog path
  refuses every answer it cannot prove; each residual is named).
- **Expected size**: 700
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/OwnerDialog.pm` (new) - `question($decision)` and `verify($decision, %env)`
  (c- D3, D4): locate, open, scan, tail decode, leaf, chain, decide, shape check.
- `.cwf/scripts/command-helpers/cwf-record-code-review-disposition` - `--question`,
  `--dialog` (no route flag; refuses all route flags), `--owner-route` required on the
  owner forms, exits 5 and 6 with refusal sub-kinds, owner-route script staging (c- D3,
  D7, D9, D10).
- `.cwf/lib/CWF/TaskState.pm` - read and render the `path` line inside the sealed block;
  a `path ` line matching neither form makes the record unverified (c- D5).
- `.cwf/lib/CWF/Privacy.pm` - `denies_trusted($root, @denies)`; `acceptance_ledger_trusted`
  calls it; `@TRANSCRIPT_DENIES` and `@OWNER_SCRIPT_DENIES` beside `@TRUST_FILE_DENIES`
  (c- D6). The sandbox check reports which condition failed, for D9's sub-kinds.
- `.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm` - three rules: a path under
  `~/.claude/projects` (every home spelling), `--owner-route`, and `owner-route-*.sh`
  (c- D6, D7, D10). Each with its own fixed deny reason.
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge` - seed the transcript and
  owner-script denies; `%ROUTE_SCOPED_GRANT` takes a list: `--halt`, `--dialog`,
  `--question` (c- D6, D8).

### Supporting Changes
- `.cwf/lib/CWF/IO.pm` - `is_str` (moved from `CWF::ActiveHours::_is_str`) and
  `is_answered` (the "answered" rule, c- D12), exported.
- `.cwf/lib/CWF/Common.pm` - `$SESSION_ID_RE` (strict 8-4-4-4-12 hex; used by
  `CWF::OwnerDialog` and by `CWF::TaskState` to parse the record's session field), `$TOOL_USE_ID_RE` (anchored, set from the real record shape,
  e.g. `\A[A-Za-z0-9_]{1,128}\z`; used by `CWF::OwnerDialog` and `CWF::TaskState`) and
  `shell_quote` (moved from `cwf-apply-artefacts::_shellquote`).
- `.cwf/lib/CWF/ActiveHours.pm` - use `CWF::IO::is_str`. Its loose `$UUID_RE` and
  `$MAIN_RE` stay: they filter directory names for an advisory report, and tightening
  them would change which sessions it counts.
- `.cwf/scripts/command-helpers/cwf-apply-artefacts`, `.cwf/lib/CWF/ArtefactHelpers.pm`
  (`claude_targets_message`'s inline quoting) - use `CWF::Common::shell_quote`.
- `.cwf/scripts/hooks/posttooluse-owner-question-stop` - keeps its shape check (the
  `unrecognised` stop) and calls `CWF::IO::is_answered` only after it passes (the
  `unanswered` stop), so both stop reasons and their tests are unchanged.
- `.cwf/scripts/hooks/pretooluse-bash-tool-check`, `.cwf/lib/CWF/Validate/Hooks.pm` -
  `registered_matcher` moves from the hook script into `CWF::Validate::Hooks`; the hook
  and the recorder's control check both call it.
- `.cwf/docs/skills/security-review.md` - new "Putting an owner choice" section (the
  procedure, c- D10); residuals added to "What the record's binding detects" and to
  "Privacy: what the controls cover, and what they do not" (c- D6, D7).
- `.cwf/docs/glossary.md` - owner route entry names `--owner-route` and the dialog path;
  launch-ledger entry gains the second carve-out; active-hours See-line follows.
- `.cwf/docs/skills/plan-review.md`, `.cwf/docs/skills/checkpoint-commit.md`,
  `.cwf/docs/sandboxing.md` - owner-choice lines point at "Putting an owner choice".
- `CWF::TaskState` (also) - seven closure refusal texts that print owner commands
  (Step 5).
- `.claude/skills/cwf-requirements-plan/SKILL.md`, `cwf-design-plan`,
  `cwf-implementation-plan`, `cwf-implementation-exec`, `cwf-testing-exec` - the
  round-limit owner-route sentence becomes a pointer to the procedure.
- `.cwf/security/script-hashes.json` - new entry for `CWF/OwnerDialog.pm`; refreshed
  sha256 for every hashed file above (including `.cwf/lib/CWF/ArtefactHelpers.pm`,
  `.cwf/lib/CWF/Validate/Hooks.pm`, `.cwf/scripts/hooks/pretooluse-bash-tool-check`
  and `.cwf/docs/sandboxing.md`), per `.cwf/docs/conventions/hash-updates.md`
  (pre-refresh `git log` per file first).
- Tests: `t/owner-dialog.t` (new) with fixtures under `t/fixtures/owner-dialog/`;
  extend `t/cwf-record-code-review-disposition.t`, `t/trust-files.t`, `t/privacy.t`,
  `t/cwf-claude-settings-merge.t`, `t/posttooluse-owner-question-stop.t`, `t/io.t`,
  `t/common.t`, `t/active-hours.t`, `t/cwf-apply-artefacts.t`, and the tests of
  `pretooluse-bash-tool-check` and `CWF::Validate::Hooks`.

- **Deletes**: _is_str, _shellquote

## Implementation Steps
Each step is test first, then code, then `prove` on the touched tests. `prove -rQ -j16 t/`
in the background after steps 3, 6 and 8.

### Step 1: Shared helpers (no behaviour change)
- [ ] `CWF::IO::is_str`, `CWF::IO::is_answered`; `CWF::Common::$SESSION_ID_RE`,
  `$TOOL_USE_ID_RE`, `shell_quote`. Tests in `t/io.t` and `t/common.t`, including one
  fixture question result (answered, timed out, empty, wrong types) for `is_answered`.
- [ ] Switch `CWF::ActiveHours` (`is_str` only), `cwf-apply-artefacts`,
  `CWF::ArtefactHelpers` and the question-stop hook to them; delete the private copies.
  The existing tests for all of them stay green unchanged.
- [ ] Move `registered_matcher` into `CWF::Validate::Hooks`, matching on that module's
  existing `$TOOLCHECK_HOOK` rather than its own path literal; the Bash tool-check hook
  calls it. Its tests stay green unchanged.

### Step 2: Controls
- [ ] `CWF::Privacy::denies_trusted`, returning which condition failed: a settings
  file unreadable or malformed (naming the file: `settings.json` unreadable or not an
  object, `settings.local.json` malformed or with a non-object `sandbox`, or unreadable
  other than absent); sandbox off in the effective project/local layer; a named deny
  missing. Each has a test. `acceptance_ledger_trusted`
  becomes a call to it; `t/privacy.t` ledger cases unchanged.
- [ ] `@TRANSCRIPT_DENIES` = `Edit`/`Write(~/.claude/projects/**/*.jsonl)`;
  `@OWNER_SCRIPT_DENIES` = `Edit`/`Write(//tmp/claude-*/**/owner-route-*.sh)`.
- [ ] `cwf-claude-settings-merge` seeds both lists (and treats them as CwF-owned denies,
  as `is_cwf_owned_deny` does for the privacy ones); the grant list gains `--dialog` and
  `--question`. Both readers of `%ROUTE_SCOPED_GRANT` change: the grant writer and the
  dead-grant prune (`is_dead_cwf_allow_entry`). Tests: seeded once, idempotent, grants
  written as `Bash(<path> --dialog:*)` and `Bash(<path> --question:*)`, and each of
  `--halt`, `--dialog`, `--question` pruned when the helper is gone and kept when present.
- [ ] `TrustFiles`: the three rules. The transcript rule matches every home spelling
  plus `$CLAUDE_CONFIG_DIR/projects` and `${CLAUDE_CONFIG_DIR}/projects`, optionally
  quoted. The owner-route rule has `$RESEAL_RE`'s shape,
  `(?<!$COMP)[-+]+owner-route(?!$COMP)`, checked against the raw and the unquoted
  command; the recorder also sets `prefix_pattern => '--'`. Tests: each home and
  config-dir spelling, quoting, a `memory/../` path (denied); `--owner-route`,
  `-owner-route`, `+owner-route`, `--owner-"route"` and `script -c` wrapping (all
  denied); `sh some-copy.sh` (allowed: the named residual, asserted so its scope is
  exact).

### Step 3: `CWF::OwnerDialog`
- [ ] Fixtures: small JSONL transcripts built from real record shapes (structure only,
  synthetic text): answered; timed out; declined (no result); free text; pre-filled
  `answers`; two questions; multi-select; changed description; sidechain ask; answer in
  Bash output only; re-asked (latest decides); answered then timed-out re-ask; rewound
  branch; ask before a compaction boundary; trailing PreToolUse attachment
  (`attachment.toolUseID`); unexpected trailing record; renamed and mistyped relied-on
  fields; truncated last line; unrelated record type; a `tool_use` id with a newline,
  and one with a code fence (both refuse: the id must match `$TOOL_USE_ID_RE`).
- [ ] `question`: exact JSON per decision kind (round / window), reason quoted when
  given, fixed labels and descriptions.
- [ ] `verify`: FR8 location checks with a fixture home (the `HOME_OF` seam): `HOME`
  mismatch, `HOME` unset, `CLAUDE_CONFIG_DIR` elsewhere, session id unset or empty,
  malformed session id, traversal, zero or two
  matches, symlinked `~/.claude`/`projects`/project directory, symlinked file, FIFO,
  file not owned by the user. Then D4 steps 3–8 against the fixtures. Returns
  `(route, evidence)` or a refusal kind, never transcript text, and never dies on an
  undefined value (each unset-variable case is a refusal kind of its own).

### Step 4: The record's path line
- [ ] `CWF::TaskState`: render `path dialog session <uuid> call <id>` / `path owner-route`
  inside the block; parse both, the session field with `$SESSION_ID_RE` and the call
  field with `$TOOL_USE_ID_RE`; a `path ` line
  matching neither form is unverified; no
  line is a pre-task record. Tests: each form verifies, digest covers the line, a
  stripped line with the digest not recomputed fails, a pre-task record still verifies.

### Step 5: The recorder
- [ ] `--question` and `--dialog` argument rules (refuse every route flag and each
  other), one test per combination.
- [ ] `--dialog`: control check (`denies_trusted` with the transcript denies, and
  `CWF::Validate::Hooks::registered_matcher`) with sub-kinds, then `verify`. The
  registration predicate: `undef` refuses (unregistered); `''` accepts (all tools);
  otherwise accept only when `Bash` is one of the `|`-separated alternatives. Tests:
  `undef`, `''`, `Bash`, `Bash|Write`, `Write`. Every "control absent" repair line also
  says to start a new session after `cwf-claude-settings-merge`, because the checks
  read the settings files and the running session's denies and hooks were fixed at its
  start. The route is
  set from the answer and, when no `--reason` was given, the fixed reason text is filled
  in, both before the existing route and reason checks run; tests for a dialog waive and
  a dialog defer with no `--reason`. Then the write with the path line; exit 6 on "no matching question",
  exit 5 on any other refusal, one stderr line naming the kind and repair.
- [ ] `--owner-route` required on `--waive`/`--re-review`/`--defer`; their record gets
  `path owner-route`. Existing tests updated to pass the flag.
- [ ] Exit-5 staging: `owner-route-<key>.sh` via `CWF::Common::scratch_dir` and
  `CWF::IO::write_text` at 0600, only when `@OWNER_SCRIPT_DENIES` are present; the
  script takes the route as its one argument and refuses others; arguments quoted with
  `shell_quote`; content and per-choice run lines printed; inline quoted command when
  staging is not possible.
- [ ] POD updated: synopsis, the new modes, exits 5 and 6.
- [ ] Every printed owner command follows the new forms. `CWF::TaskState`'s seven
  refusal texts that name `--waive`/`--re-review` (`REFUSAL_POST_ROUND_CHANGE`,
  `REFUSAL_POST_ROUND_PROBE_FAILED`, `REFUSAL_ROUND_NOT_TERMINAL`,
  `REFUSAL_FINDING_UNRESOLVED`, `REFUSAL_LIMIT_NEEDS_OWNER`,
  `REFUSAL_THIRD_ROUND_NEEDS_OWNER`, `REFUSAL_ROUND_LIMIT_REACHED`) point at "Putting an
  owner choice"; `.cwf/docs/sandboxing.md` likewise. A grep for the three route flags
  across `.cwf/` and `.claude/` finds no other printed form, and the assertions on these
  texts (e.g. `t/limit-decision-agreement.t`) are updated.

### Step 6: Documentation and skills
- [ ] `security-review.md` "Putting an owner choice" and the residuals, including: the
  control checks read the settings files, not the running session, so after a settings
  merge verification is trusted only in a new session; and hook registration is
  checked in the project settings file only.
- [ ] Glossary entries; `plan-review.md`, `checkpoint-commit.md` and the five SKILLs point
  at the procedure.

### Step 7: Hashes and validation
- [ ] Pre-refresh `git log` per hashed file; refresh the sha256 of every hashed file
  modified; add
  `OwnerDialog.pm`; `cwf-manage validate` clean.

### Step 8: Live check of the seeded denies (in f-, owner present)
- [ ] Run `cwf-claude-settings-merge`, then, in a fresh session started after it (the
  deny list is built at launch), confirm by attempt that a Write to a
  `~/.claude/projects/<key>/x.jsonl` path and to a real staged `owner-route-*.sh` are
  refused, and whether NotebookEdit is covered by the `Edit` deny; add a NotebookEdit
  deny if not (c- D6). A Write-tool refusal proves the permission rule only; the
  staged script's exposure to sandboxed Bash stays the named residual (c- D7), and g-
  records that.
- The live end-to-end dialog decision is g-'s AC1, an owner step on the task branch,
  not repeated here.

## Code Changes
The fenced block of an owner record. Before:
~~~text
round <run-key> digest-of-round <12 hex>
digest <12 hex>
~~~
After (a dialog record):
~~~text
round <run-key> digest-of-round <12 hex>
path dialog session <uuid> call <tool-use-id>
digest <12 hex>
~~~

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
One signal (risk, isolated in `CWF::OwnerDialog`); no decomposition (c-).

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `dae879cfd6b6-1796738157`

### Security Review

**State**: no findings

Summary: the hook-registration check now has an explicit fail-closed rule for which matchers count as covering Bash, repair texts say to start a new session, the record's session field is gated by a strict pattern, and closure refusals point at the procedure instead of printing owner commands

### Best-Practice Review

**State**: no findings

Summary: the implementation plan follows the applicable Perl, Claude Code hook and interface-design practices; its new hook-registration rule covers exactly the documented matcher strategies and refuses anything else

### Improvements Review

**State**: findings

Summary: the hash-refresh count says 17 and leaves the sandboxing doc as "if it is hashed", but that doc is hashed, so the plan modifies 18 hashed files

Report: `implementation-guide/319-feature-verify-owner-review-decisions-from-transcript/plan-reviews/implementation/dae879cfd6b6-1796738157/improvements.md`

### Robustness Review

**State**: no findings

Summary: the implementation plan is sound on robustness; last round's two gaps are fixed, so the closure gate's printed owner commands are repointed and the hook-coverage test states exactly which registrations count as covering Bash

### Misalignment Review

**State**: no findings

Summary: the plan reuses the existing hook-registration reader, scratch and IO helpers, quoting and trust-file rule shapes, and its hash-refresh list now covers every recorded file it edits

### Privacy Review

**State**: no findings

Summary: the implementation plan and its changeset hold only placeholders, the public harness directory layout, the project's own module, test and task names, commit hashes, run keys and synthetic fixture descriptions; nothing names a person, host, account, private service or the owner's machine

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All eight steps executed; 1321 production edit-lines against 700 planned (see g- Size against plan).

## Lessons Learned
Size estimate 700 against 1321 measured: the plan did not budget for review-round hardening of a security-sensitive verifier.
