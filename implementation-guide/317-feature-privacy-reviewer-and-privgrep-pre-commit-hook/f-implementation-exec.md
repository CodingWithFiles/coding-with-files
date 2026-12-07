# Privacy reviewer and privgrep pre-commit hook - Implementation Execution
**Task**: 317 (feature)

## Task Reference
- **Tracker ID**: internal-317
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/317-privacy-reviewer-and-privgrep-pre-commit-hook
- **Template Version**: 2.2
- **Review Anchor**: 1c1bfdc21173b88a0d6418d7c93badf4a9558fd8
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment,privacy

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [ ] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [ ] Verify all prerequisites met
- [ ] Execute implementation steps sequentially
- [ ] Update "Step Results" for each step
- [ ] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

[Reference to planning file, updated with actual results]

## Step Results

### Part 1: scanner, library, phase-file normalisation (C9, C1, FR2)
- **Planned**: d- Part 1, ≈1300 production lines.
- **Actual**: `cwf-privgrep` (652), `CWF::Privacy` (500), `.cwf/privgrep/rules/core/local.rules`
  (27); `capture_cmd` `timeout` (process-group kill, returns -2 `timeout`);
  `ReportPreserve::author_response_region`, the one Author Response locator, used by
  `author_response_line` and `fix_region`; `cwf-checkpoint-commit` `privacy_fix` after
  locate, before the closure gate (exit 1 on a broken scanner). ≈1310 production lines.
  Tests: `t/privacy.t` (TC-1.4–1.10), `t/cwf-privgrep.t` (TC-1.2–1.3),
  `t/privacy-scanner-contract.t` (TC-1.1), `t/io.t`; `t/artefacthelpers.t` pins 12
  `mode => 'preserve'` sites (was 10; the two new ones named).
- **Deviations**:
  1. No `diff`/`text` commands: CwF calls neither, and `-U0` patch reading would need a
     `-z` exemption.
  2. `core/private-term-in-token` is defined in code (its matches come from the term
     rules) and reserved, so no rule file can define it.
  3. A user `disable` line cannot turn off a core rule that acceptances cannot silence.
  4. `redact` replaces a term with its label, or `<private>` when it has none.
  5. `history` re-runs with acceptances via `--allow-rev REV`.
  6. The settings reader refuses unknown `privacy` keys, so a misspelt key never reads
     as not required.
  7. The user layer and ledger are found through the home directory from the user
     database, never `$HOME`.
  8. A repository with no `script-hashes.json` has nothing hash-tracked; an unusable one
     still refuses (existing checkpoint fixtures have none).
  9. `ledger_trusted` reads `sandbox.enabled` and the two file-tool deny strings
     (`@LEDGER_DENIES`); Part 2 writes those exact strings.
  10. TC-1.10 end to end covers a phase file with no round; the v2.2 body-bound case is
      a `fix_region` unit test.
  11. TC-1.4 uses a FIFO for the device case (a test cannot create a device file).

### Part 1 fix round (e182953b722e-1796140789, 35 findings, all applied)
- Committed with Part 1 as 2f785c9; reviewed in Part 2's round to keep within the
  round limit. HEAD and history reads pinned (`CommittedStore::load`, `pinned_git`);
  git failure reading the project layer is broken, never absent; preserved-report
  check uses `TaskState::round_record_parse`; ledger trust also reads
  `.claude/settings.local.json`; file-name terms printed as labels and refused by
  `baseline`; repository rule `fix`/`message` replaced by fixed text; every module
  loaded from `.cwf/lib` hashed; `fix_file` walks with `in_dir`; scanner stderr kept
  (`capture_cmd stderr => 'capture'`); caller's alarm preserved; `is_json_bool` shared;
  `core/flattened-home` renamed `core/dashed-home`; tests share one git fixture and a
  temporary privacy home (`CWFTest::PrivacyHome`).

### Part 2: preservation, owner route, commit check (C7, C3, FR4, C4, C5, D-O6/D-O7)
- **Planned**: d- Part 2, ≈950.
- **Actual**: `cwf-privacy-check` (`--staged`, `--message`, `--fix-tree`),
  `cwf-privacy-accept`, `CWF::ToolCheck::Plugin::TrustFiles`, hook parts
  `pre-commit.d/15-cwf-privacy` and `commit-msg.d/15-cwf-privacy` with stubs; C7 in
  `ReportPreserve`/`review-report-preserve`; `TaskStack::end_guard_undo`;
  `cwf-checkpoint-commit` runs the check before the status write (exit 5) and undoes on
  commit failure; grants, file-tool denies and `is_cwf_owned_deny` in
  `cwf-claude-settings-merge`; docs at the exit-5 sites; backlog entry "Decide whether
  the sandbox temp root joins the private-location rule set" and an update to "Two
  config readers and two config worlds". 881 production lines; the window with Part 1's
  fixes is 1574. Tests: `t/privacy-commit.t`, `t/trust-files.t`; every test gets a
  temporary privacy home through `CWFTest::Fixtures`.
- **Bug found in Part 1**: `cwf-privgrep` ran a second match before copying the first,
  so `redact` deleted in-token terms and whole-token ids hashed an empty string. Fixed,
  with a regression test.
- **Deviations**:
  1. The `privacy` block in `cwf-project.json` is not added in f-: it would turn the
     check on before the tree is cleaned and baselined. It moves to g-, after the
     owner's `--baseline`.
  2. `cwf-claude-settings-merge` is not run here; the owner runs it to add the denies.
  3. The ledger matches on id and glob, so a reason can be edited before commit.
  4. Untrusted ledger: each staged `.privgrep-allow` addition is listed and needs a
     typed `accept N` at the terminal; no terminal or a wrong answer refuses, naming
     `! cwf-privacy-accept`.
  5. The clean-up tooling is `cwf-privacy-check --fix-tree`; it is run in g-.
  6. `cwf-privacy-check` also hash-checks the modules `CWF::Privacy` loads lazily.

### Round 2 fixes (1c447ef1124d-1796148257, 31 findings)
- Committed as e6f64c3. Owner decision on security-1: an untrusted acceptance ledger
  refuses every staged acceptance outright (a terminal prompt can be answered through a
  session's own pseudo-terminal); the refusal names the route (enable the sandbox, run
  `cwf-claude-settings-merge`, then `! cwf-privacy-accept`). Owner recorded re-review.
  Part 2 deviation 4 is superseded by this.

### Part 3: privacy step, lens, discard (C2, C6, D-O8)
- **Planned**: d- Part 3, ≈1000.
- **Actual**: `CWF::Privacy::privacy_step`, run by `security-review-changeset` after the
  private index and skipped under `--probe`; exits 5 (`privacy-ask`) and 6
  (`privacy-stop`). `cwf-review-round-discard` (owner route, typed confirmation; plan and
  apply in `CWF::Privacy`; records the `discarded` kind first, then removes the ref and
  directory; resumes on re-run). `privacy` added to `@REVIEW_LENSES` and
  `@CHANGESET_REVIEWERS`; g- lens set Security, Best-Practice, Privacy. Agents
  `cwf-privacy-reviewer-changeset` and `cwf-plan-reviewer-privacy`; exec skill handlers
  for exits 5 and 6 — installed by the owner (sandbox-protected paths), with
  `cwf-claude-settings-merge` run in the same step. Docs: `plan-review.md`,
  `security-review.md` (D-O7 residual risk, TrustFiles limits, the accepted risk),
  `glossary.md` (body bound, privacy step, acceptance record, acceptance ledger),
  `checkpoint-commit.md`, `cwf-agent-shared-rules.md`. Test `t/privacy-round.t`
  (TC-3.1–3.5). Window from round-2 end ≈1305 production lines.
- **Deviations**:
  1. The privacy lens is required from Task 318 (`PRIVACY_LENS_CUTOVER`): earlier rounds
     predate it, and new agents load only at session start.
  2. `cwf-review-round-discard` also takes `--task-num`, to find the task directory.
  3. "An owner disposition names this round" is the phase file's
     `round <key> digest-of-round` line.
  4. Symlinked window files are skipped, not scanned as names.

### Round 3 fixes (15ff493e33f6-1796195482, 22 findings; privacy lens: no findings)
- At the round limit: all applied, reviewed in g-. Owner decisions on security-1: one
  acceptance ledger per repository, `~/.cwf/privacy/<project>/accepted`, named with
  `CWF::Common::encode_project_dir` (Claude Code's project-directory form) from the
  repository's real path; `cwf-privacy-accept --revoke=<id>` drops a line from it. The
  reviewer's suggested `Read` deny was added, then dropped on the owner's decision: Claude
  Code makes it a sandbox read deny, so a commit made from a session could not vouch for a
  line the owner accepted. Recorded as an accepted risk in `security-review.md`.
- security-2: `CWF::Privacy::foreign_scanner` — when the repository selects `cwf-privgrep`,
  `cwf-privacy-check` and `cwf-privacy-accept` refuse to run in a repository other than the
  install they verified (checked before `scanner_state`, which runs the scanner).
  `t/privacy-commit.t`'s fixture now carries its own copy of every helper.
- Privacy step: everything outside a preserved report's Author Response region is checked
  for locations; a report whose region cannot be found is checked whole; a die is caught
  by the producer and exits 6; the window is listed once. `--fix-tree` runs through
  `privacy_step`, so it never rewrites a sealed body.
- Discard: `review_wf_file` and `code_review_disposition_get` replace the private lookup
  and the regex; a location counts as private text with no scanner; a gone round still
  finishes its staging; a discard counts in a v2.1 task too.
- `confirm_typed` returns `('mismatch'|'terminal', phrase)` and fails closed on an
  unknown terminal failure. The `migrated_*` run-record functions are renamed
  `run_record_keys`, `compose_run_record`, `parse_run_record`.
- The two exec skills (owner-installed) record the Privacy section on every direct-record
  path; testing-exec describes its three-lens set.
- Tests: regressions for the checkpoint's exit-2 routing and the undo after a failed add;
  the per-repository ledger and revoke; sealed-tail and unlocatable-region locations;
  owner decisions through the reader. Shared fixtures in `t/lib/CWFTest/PrivacyFixtures.pm`.
  Full suite green (`prove -rQ -j16 t/`, 189 files).
- **Deviation**: Part 4 (`cwf-history-scrub`) is not yet done; the round limit is reached.

### Part 4: history scrub (C8, FR5a–f, NFR5)
- New `cwf-history-scrub` (`rewrite ORIGIN DEST`, `verify DEST`): clones into a fresh
  DEST, pre-scans the whole history with this install's verified `cwf-privgrep`
  (`--config` names the term list's directory) and stops with the full list on any
  unfixable finding; then rewrites depth first, memoised: locations and `redact` on text,
  hex runs naming exactly one old object remapped, digests and run keys protected;
  bindings recomputed only when the old one verifies; refs moved last in one
  transaction; `verify` (clean scan, remapped names resolve, bindings verify, `git fsck`).
  Report and object map in `DEST/.git/cwf-history-scrub/`.
- `CWF::Privacy::scanner_probe` split from `scanner_state`, so the scrub probes its own
  scanner without reading the clone's settings. Two `PerlConventions` exemptions for the
  scrub (one `git cat-file --batch` over `IPC::Open2`; bare-newline splits of git output).
- `t/history-scrub.t`: TC-4.1–4.4. Full suite green (`prove -rQ -j16 t/`, 190 files,
  3911 tests); validate OK.
- **Deviations**: a pure-digit or pure-letter hex run that names no object, or several,
  is not listed (every number would be); a phase file whose binding fails stops the run
  when the rewrite changes anything in it, not only the bound bytes; a v2.1 `masked`
  hash and an `ignored` digest are not recomputed (their inputs are not in the
  repository); the acceptance record is read from `HEAD`.
- **Open for g-**: no fixture yet for `digest-of-round` remapping, the off-record marker
  or `script-hashes.json` fix-up; `verify` leaves `script-hashes.json` to validate;
  `redact` is spawned per changed text object, so the full-history rehearsal's time is
  unmeasured; author and committer lines are kept byte for byte (c- C8), so a term there
  survives; a renamed branch leaves a symbolic `HEAD` pointing at the old name; SHA-1
  repositories only.

### Round 4 fixes (99ca9e1732f3-1796213451, 23 findings; privacy lens: no findings)
- Owner re-review of round 3 opened this round. All 23 applied.
- Ledger (owner decisions): keyed on the main checkout (`git rev-parse --git-common-dir`),
  so worktrees share it; the directory records the repository's real path in
  `repository` (0600), and a ledger made for another path, or one with lines and no
  record, is refused.
- Scrub: acceptance lines at ORIGIN's HEAD checked against ORIGIN's ledger (stop on an
  unvouched line or an untrusted ledger; honoured lines listed); re-recorded manifest
  entries listed; a stale entry for a file the rewrite changes stops the run (FR5c);
  verify checks every manifest entry; trees named by refs (review end trees) scanned,
  rewritten and verified; `cwf-privgrep history` also reads tag messages and ref-named
  trees; reflogs off, expired and pruned, verify fails on unreachable objects; all git
  reads pinned; one `bindings` routine for rewrite and verify; caches and a prefix index.
- `CWF::TaskState`: public `disposition_verify`/`disposition_reseal` and
  `off_record_evidence_verify`/`off_record_evidence_reseal`; `_disposition_seal` uses
  them; run-record POD documents `kind`.
- Smaller: revoke id check left to the library; the privacy-step die message; two skill
  counts (owner-installed); `git_output` in `CWFTest::Fixtures`.
- **Deviation**: the scrub writes its own loose objects rather than `hash-object`,
  `mktree` and `commit-tree` (one process per object is too slow for a whole history);
  recorded in its header.

### Round 5 fixes (602aafdeb71a-1796217949, 15 findings; privacy lens: no findings)
- Owner re-review of round 4 opened this round. All 15 applied.
- `CWF::Privacy::acceptance_vouch`: the one vouching rule (commit check, privacy step,
  scrub). `_ledger_repo` uses `CWF::Common::find_git_root($dir)` (new optional
  argument). Ledger refusals name the repair route.
- Scrub: unvouched acceptance lines listed by id only; honoured lines listed only after
  the pre-scan passes; a redaction failure stops; the report's `accepted` list is keyed
  on the id. Records judged only through library parsers; every reseal re-judged; the
  round body-bound update stops on a miss; one `record_blob` helper; `@_` unpacked.
- `CWF::TaskState`: `disposition_reseal` and `off_record_evidence_reseal` take the
  original lines and refuse unless they verify (fresh seals use an internal route);
  `disposition_verify` renamed `disposition_seal_verifies` (seal only); new
  `resolutions_parse`; the closure gate calls `off_record_evidence_verify`.
- Not reachable from a fixture, so untested: the stops on a redaction failure, a missed
  body-bound substitution and a reseal that does not verify.
- Full suite green (`prove -rQ -j16 t/`, 190 files, 3916 tests); validate OK.

## Blockers Encountered

[Document any blockers and resolutions]

## Deferral Check
Before marking status=Finished, verify:
- [ ] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met
- [ ] All requirements from b-requirements-plan.md addressed (if applicable)
- [ ] All design guidance in c-design-plan.md followed (if applicable)
- [ ] No planned work deferred without user approval
- [ ] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `602aafdeb71a-1796217949`

### Security Review

**State**: findings

Summary: last round's three fixes hold; the history scrub prints an acceptance glob unredacted when redaction fails and before its unfixable-term stop, and the newly exported disposition and evidence-marker resealers re-seal any edit without checking the old seal, so reuse could launder tampering

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/changeset-reviews/implementation-exec/602aafdeb71a-1796217949/security.md`

### Best-Practice Review

**State**: findings

Summary: last round's fixes hold except one: the history-scrub tool still seals the round, resolutions and run records with its own format code, checks resolutions more loosely than the task-state library, and does not check its body-bound substitution; a new four-argument closure indexes its arguments by position

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/changeset-reviews/implementation-exec/602aafdeb71a-1796217949/best-practice.md`

### Improvements Review

**State**: findings

Summary: last round's five reuse fixes are in; the history rewrite tool re-implements the library's rule for which acceptance lines the owner vouched for, the ledger re-derives the main checkout that the shared git-root helper already finds, one record-rewrite body is inlined twice, and the closure gate does not use the new marker-verify function

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/changeset-reviews/implementation-exec/602aafdeb71a-1796217949/improvements.md`

### Robustness Review

**State**: findings

Summary: last round's five fixes hold; the history rewrite prints an acceptance line unredacted if the scanner's redaction fails, and records it in a form verify may not match; a refused acceptance ledger (pre-binding or colliding path) blocks accept and revoke with no repair route named

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/changeset-reviews/implementation-exec/602aafdeb71a-1796217949/robustness.md`

### Misalignment Review

**State**: findings

Summary: the history scrub copies the commit check's acceptance-vouching rule and its id-and-glob helper verbatim; the new public disposition check verifies only the seal and skips the closure gate's grammar checks, so a sealed but malformed record passes the scrub and fails the gate; the gate still checks the evidence marker inline beside the new public sub; resolutions records skip the library grammar; the ledger re-derives the main checkout with a different submodule fallback

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/changeset-reviews/implementation-exec/602aafdeb71a-1796217949/misalignment.md`

### Privacy Review

**State**: no findings

Summary: the changeset names no people, hosts, accounts or internal URLs and copies no local tool output; home and ledger paths are placeholders and all test data is made up

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
- The four parts landed: one location rule set, the commit check and hooks, the privacy
  step and lens, and `cwf-history-scrub`. 5,151 production edit-lines against 4,000
  planned.
- Five review rounds; the owner waived the last at the round limit.

## Lessons Learned
*To be captured during retrospective*

## Review: Owner Choice (Waived)

**State**: waived

the round-5 fixes are reviewed in the g- changeset review

```text
round 602aafdeb71a-1796217949 digest-of-round 2db801df1b9e
superseded re-review
superseded re-review
superseded re-review
digest e3feb14856b5
```
