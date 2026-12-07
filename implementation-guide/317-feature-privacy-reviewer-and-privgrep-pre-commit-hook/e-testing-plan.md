# Privacy reviewer and privgrep pre-commit hook - Testing Plan
**Task**: 317 (feature)

## Task Reference
- **Tracker ID**: internal-317
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/317-privacy-reviewer-and-privgrep-pre-commit-hook
- **Template Version**: 2.2
- **Review Anchor**: 1c1bfdc21173b88a0d6418d7c93badf4a9558fd8

## Goal
Show that every b- acceptance criterion (AC1–AC10) holds for the d- plan as built, with
automated tests committed in the exec part that adds the behaviour, and the few
owner-only steps run by the owner inside g-.

## Test Strategy
### Test Levels
- **Unit** (`t/cwf-privgrep.t`, `t/privacy.t`, additions to `t/io.t`,
  `t/report-preserve.t`, `t/task-stack.t`, `t/task-state.t`): one module or helper,
  in a throwaway git repository per case (`t/report-preserve.t` pattern: `tempdir`,
  `git init`, cwd restored in `END`). No case reads the owner's `~/.cwf/` or privgrep
  configuration: each sets `HOME` and `--config` to its temp dir.
- **Integration** (`t/privacy-commit.t`, `t/privacy-round.t`, `t/history-scrub.t`):
  helpers end to end in a fixture repository with the dispatcher and hook parts
  installed through `cwf-apply-artefacts` (`t/checkpoint-commit-staging.t` fixture
  pattern, `CWFTest::Fixtures::run_cmd`).
- **Contract** (`t/privacy-scanner-contract.t`): the scanner contract (c- "Scanner
  contract") run against `cwf-privgrep`, and against any scanner named by
  `CWF_PRIVACY_CONTRACT_SCANNER` when set (how an `external` scanner is checked;
  skipped otherwise).
- **Acceptance / system** (g-): the full suite, a scan of this repository's tree, the
  history-rewrite rehearsal on a clone, the timing check, and the owner-only terminal
  routes.

### Test Coverage Targets
- Every b- AC and every test named in d- has at least one case; the case list below is
  the checklist, and g- ticks each against a `prove` line or an owner-run output.
- Every refusal path in d- has a negative case (no "happy path only" helper).
- Regression: `prove -rQ t/` green at the end of each part (AC9); the lens-roster test
  files found by grep in part 3 updated, not skipped.

## Test Cases
### Functional Test Cases
Each case names the part whose commit adds it. Private terms in fixtures are synthetic
(`zzq-private-host`-style tokens added to a temp term list); no real term, host or
person appears in any fixture (NFR4).

**Part 1: scanner and library**
- **TC-1.1** (C9, contract): **Given** a temp term list and key, **When**
  `cwf-privgrep` runs `version`, `--json staged|message|files|tree|history`, `redact`
  and `baseline`, **Then** each output matches the contract (JSON fields `path line
  rule label id kind`; ids 16 hex; exits 0/1/2); `redact` replaces whole-token matches
  with labels and leaves an in-token match; no output holds a term.
- **TC-1.2** (C9): **Given** an acceptance entry staged but not committed, **When**
  `--staged` runs, **Then** the finding is accepted (index read); an entry matching an
  unexemptable core rule is ignored and reported; a repository rule with `show` is a
  fault; `.privgrep-ignore` is not read.
- **TC-1.3** (C9): `core/private-term-in-token` id is keyed over the containing token,
  holds no term, and `baseline` accepts it while refusing whole-token terms and
  locations.
- **TC-1.4** (C1 settings): **Given** `~/.cwf/settings.json` missing / empty / invalid
  JSON / group-writable / a device / valid, **Then** absent / error / error / error /
  error / read; the error names the file.
- **TC-1.5** (C1 settings): `external` in the project `privacy` block is refused;
  `required: true` with scanner `none` is broken; an unstaged edit to `base-path` or
  to the `privacy` block in the working tree does not change what is read (HEAD);
  unborn HEAD → absent project layer.
- **TC-1.6** (C1 scan): a scanner that sleeps past the `redact` limit is killed with
  its process group and reads as broken; `staged` has no limit; a scanner printing a
  control character in `path` is displayed escaped.
- **TC-1.7** (C1 integrity): a modified `CWF::` module, a modified core rule file, an
  unhashed `CWF::` module and a late `require` of an unloaded `CWF/` module are each
  refused by `verify_running`; an unchanged install passes.
- **TC-1.8** (C1 intact report): a report unchanged at its path passes; one byte
  changed is refused; a renamed unchanged report passes; a blob written with
  `hash-object -w` but not reachable from the ref is refused.
- **TC-1.9** (C1 ledger): malformed or symlinked ledger → broken; sandbox off → not
  trusted, each acceptance addition stops.
- **TC-1.10** (FR2, AC2): a phase file with an absolute home path and a scratch path
  is committed by `cwf-checkpoint-commit` with placeholders; a phase with a closed
  round still closes and its round verifies; an Author Response region holding a
  location is fixed while the body bound still verifies; an undeterminable location
  refuses.

**Part 2: preservation, owner route, commit check**
- **TC-2.1** (C7, AC4b): a report quoting a listed term is preserved with its label;
  scanner not configured → locations only; scanner broken → preservation refuses;
  a capture-time `redact` timeout falls back to REDUCE and says so.
- **TC-2.2** (C3 accept): `cwf-privacy-accept` with no terminal refuses; `--id` not 16
  hex, or a TAB or newline in `--reason`/`--glob`, is refused; the write routine,
  called directly, appends one record line, stages it and writes the ledger; an
  all-paths glob without the extra word is refused.
- **TC-2.3** (TrustFiles): a Bash `tool_input` naming `~/.cwf/privacy/x`,
  `$HOME/.cwf/settings.json`, `${HOME}/.cwf/privacy`, the literal home path, and
  `sub/.privgrep-allow` is each denied; `~/.cwf/best-practices.json` is allowed; an
  immediate identical repeat is still denied; a project-local `"active": false` does
  not disarm it; it fires with no layer file present.
- **TC-2.4** (C4, AC1): with the hook parts installed, each is refused: a private
  location; a listed term in content, in a file name, and in the message; scanner
  missing; scanner faulting. A clean commit and an accepted finding pass; an entry for
  a whole-token term does not pass its commit; refusal and fault text hold no term;
  staged content and message are byte-identical after the hook.
- **TC-2.5** (C4 core refusals, AC5): a staged acceptance line absent from the ledger
  is refused; a staged change lowering `privacy.scanner` or removing
  `privacy.required` is refused; a commit adding an accepted entry is reported.
- **TC-2.6** (AC1c): re-staging an intact preserved report with a finding passes with
  the finding reported; with one byte changed it is refused; in a fixture with
  `privacy.required` and the scanner setting removed, the hook refuses and the
  checkpoint commit says the scanner is not configured.
- **TC-2.7** (AC1b): hooks disabled, `cwf-checkpoint-commit` refuses a phase with an
  unaccepted finding (exit 5, status still In Progress, stack unchanged); a test
  install with no scanner and no `required` commits after normalising; scanner
  broken → refused; a plain commit adding a home path is refused with its fix and the
  staged content unchanged.
- **TC-2.8** (checkpoint failure): a commit-msg part refusal after the status write
  leaves the phase In Progress in the working tree and the index, the stack unchanged,
  exit 1; an injected undo failure prints the manual repair.
- **TC-2.9** (dispatcher, D-O7): a modified `15-cwf-privacy` part is refused by the
  dispatcher before it runs.

**Part 3: privacy step, lens, discard**
- **TC-3.1** (C2, AC3): in a round, a planted private location in a non-phase file and
  a planted listed term are fixed by code before capture; the captured tree and the
  `.out` hold no term and no term-list path; an in-token term is listed for the owner
  (exit 5), not replaced; a hash-tracked file is never rewritten (stop, exit 6).
- **TC-3.2** (C2): `--probe` leaves the working tree byte-identical and exits 0/1;
  the excluded review run directories are scanned and only their Author Response
  regions fixed.
- **TC-3.3** (AC4): an ambiguous finding yields exit 5 with path, line, rule, label
  and id; the phase does not close until answered; a *generic* answer recorded
  through the accept routine is not asked again for the same text in another file; an
  accepted in-token finding leaves no term in the record; scanner not configured →
  the round runs, locations fixed, other findings asked.
- **TC-3.4** (D-O8, discard): a *private* answer naming text in a preserved report
  stops the next round naming the report; `cwf-review-round-discard` (no terminal →
  refused; write path called directly) records the key, then removes the dir and ref;
  the round still counts toward the limit; the redone round closes and can be waived;
  a forged `--run-key` (`../x`, symlink) is refused; a round no D-O8 stop names is
  refused; a failure after the record write leaves the round counted and a re-run
  completes.
- **TC-3.5** (C6, lens roster): the two agent files list only Read, Grep, Glob, LSP;
  a phase with no Privacy section is refused at closure; g-'s lens set is Security,
  Best-Practice, Privacy; every roster test file passes.

**Part 4: history rewrite** (fixture repository built by the test)
- **TC-4.1** (AC6): two unfixable history-only findings are both listed and nothing
  is rewritten; a binding already failing on the baseline is listed, not failed; an
  abbreviation matching two objects is listed, not remapped; a hex string naming no
  object is left and listed.
- **TC-4.2** (AC6): a planted tampered preserved report, a tampered round record, a
  missing term list, an empty term list each stop the run.
- **TC-4.3** (AC6): on success, `verify` on a fresh clone: full-history scan clean
  outside the record, every baseline-resolved name resolves, every binding verifies
  across all refs, `refs/cwf/*` and tags moved, `git fsck --full` clean; the origin's
  refs and objects are unchanged; no stdout, stderr or scratch file holds a term.
- **TC-4.4** (AC6b): a run forced to fail part-way exits non-zero, reports no success,
  and leaves the origin unchanged; a second run into the same `<dest>` is refused.

### Non-Functional Test Cases
- **Performance (AC7, NFR1)**: in g-, time `cwf-privacy-check --staged` with
  `BACKLOG.md` and `CHANGELOG.md` staged in this repository; pass under 5 s.
- **Security (AC5, AC8, NFR4)**:
  - g- scans the tracked tree and this task's commit messages with `cwf-privgrep`:
    no finding outside the acceptance record and the listed preserved reports;
  - `git grep` finds one definition of the private-location rule set
    (`private_locations`), no second copy;
  - a tracked config naming a scanner or disabling a user rule has no effect
    (TC-1.5, TC-1.2);
  - no test writes outside its temp repository: the suite is run once with `HOME`
    pointed at an empty temp dir and the real repository's `git status` compared
    before and after.
- **Usability (NFR2)**: each refusal in TC-2.4–2.8 and TC-3.1 is checked for a stated
  fix or "the owner may accept", plain words, and success on stdout with exit 0.
- **Reliability (NFR5)**: TC-4.4; TC-2.8; TC-3.4's injected failure.

## Test Environment
### Setup Requirements
- Perl core only; git 2.43+ (this host); POSIX `setsid` for the no-terminal and
  process-group cases (`t/io.t:184` precedent).
- Every case builds its own repository, term list, key and `HOME` under `tempdir`;
  none reads the owner's configuration (NFR3).
- The sandbox-on/off ledger cases set the condition by fixture (a settings file with
  and without the denies), not by changing the real session.

### Owner-only steps (run by the owner inside g-, on the task branch)
- `! cwf-privacy-accept ...` once with a terminal: the typed confirmation appears,
  echoes the fields, and the line lands in the record and ledger (TC-2.2's terminal
  half).
- `! cwf-privacy-accept --baseline` for the FR4 clean-up set (part 2), reviewed before
  confirming.
- `! cwf-review-round-discard ...` on a fixture round, confirming the terminal prompt
  (TC-3.4's terminal half).
- The history-rewrite rehearsal: `cwf-history-scrub rewrite` on a clone of this
  repository and `verify`, with the owner's real term list (AC6 on this repository).
  The real rewrite, push and re-tagging stay the owner's, after the task.

### Automation
- `prove -rQ t/`, started in the background at g- while the other checks run.
- No CI in this repository; the gate is the suite at each part's end and at g-.

## Validation Criteria
- [ ] AC1–AC10 each ticked against a test case or an owner-run output in g-
- [ ] Every TC above passes; every d- named test present
- [ ] `prove -rQ t/` passes (AC9)
- [ ] AC7 timing under 5 s
- [ ] Tree and commit-message scan clean outside the record and listed reports (AC5, AC8)
- [ ] Rehearsal `verify` passes on the clone; origin unchanged (AC6)
- [ ] `cwf-manage validate` OK

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
