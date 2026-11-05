# Route all file and process IO through CWF::IO - Requirements
**Task**: 303.1.2 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.2-route-all-file-and-process-io-through-cwfio
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
State what 303.1.2 must deliver: 303.1's FR2–FR10 and the ACs they carry, for every
call site, by 303.1 d- Step 2 (c- D16 steps 1, 3–5, 6a). 303.1's requirements and c-
decisions are cited, not restated. FR11 and FR12 (the guard and the docs) are 303.1.3's.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
Terms (channel, text, bytes, CwF Perl) are 303.1 b-'s.

### Core Features
- **FR1**: `CWF::IO` exists with the interface of 303.1 c- (Interface Design, D2, D6,
  A3, A5), registered in `script-hashes.json` (D15), and each function has tests.
- **FR2**: Every text read and write in CwF Perl, on every channel, goes through
  `CWF::IO`, decoding or encoding UTF-8 once (303.1 FR2, FR3, FR5). The only exceptions
  are the bytes sites `site-inventory.md` names, each with its reason.
- **FR3**: Paths and other bytes stay bytes end to end (303.1 FR4, c- D3, A7).
- **FR4**: Strictness follows the destination (303.1 FR6, c- D5, A6), including the
  `error` classification of a reviewer report that does not decode (303.1 AC4b), which
  303.1.1 left to this task.
- **FR5**: A prior round's `Summary:` line handed to the next reviewers
  (`security-review-changeset:2290`, `scrub_summary`) is decoded strictly, then checked
  by the rule the writer applies (`record_free_text_ok`, 303.1.1), and only then put
  through the existing byte layer, which stays as it is (`#` and backticks stripped, the
  200-character cap). A line that does not decode, or that the rule refuses, carries no
  summary: the next reviewers get the report path only. The prior wf file is read as
  bytes and decoded line by line (`read_verdicts`), so one bad byte never drops the
  file's verdicts: a bad byte in a `Summary:` line loses only that summary, and one
  anywhere else adds an existing-vocabulary `# note wf-undecodable <path>` record beside
  the file's decodable verdicts; no new record type. The byte-layer table of
  `.cwf/docs/skills/cwf-agent-shared-rules.md` names `record_free_text_ok`, and the
  `site-inventory.md` rows for `read_verdicts` and `scrub_summary` are updated to
  match.
- **FR6**: The review-round write and `migrate-v2.1-to-v2.2 --write` check every input
  before their first write and report partial writes (303.1 FR7, c- D10).
- **FR7**: Each helper 303.1 d- lists for deletion is gone by the end of this task, with
  its tests ported, except two that 303.1.3 deletes: `check_perl5opt`, whose 17 calls
  are replaced by `init_script` here, and `git_capture_interpolation` (ROW 7), retired
  with the new rules (303.1 FR8). No forwarding stub remains.
- **FR8**: Every converted site keeps each protection it has today, and the spawn
  helpers gain the ones they lack:
  - open and write, kept: symlink and non-regular refusal, size bound, short-read
    check, a written file's mode (303.1 FR9, c- D7, D8);
  - spawn, kept (`capture_cmd` today): the git environment scrub on every child, STDIN
    on `/dev/null`, checked child redirects, and an exit status that reads a
    signal-killed child as a failure (c- D9);
  - spawn, added: the same four for `run_quiet` and every site moved onto it or onto
    `capture_cmd`/`capture_git` (c- D1, D9), and `capture_cmd`'s `stdin =>` option,
    used only when the caller passes it, with SIGPIPE handling restored after its
    write (A3);
  - fail-closed reads: a converted read's caller either branches only on `absent` or
    treats every other reason (`symlink`, `not-regular`, `invalid-utf8`, …) as an error,
    and a caller of a helper that dies today still dies (303.1 d- rules).
- **FR9**: The three gating hooks keep the outcome a malformed input takes today, on
  every channel they read; a library or load failure keeps today's behaviour exactly
  (303.1 FR10, c- D14, A2; BACKLOG `W1a1FMPxnpaN8vfvC1acKg` holds the rest).
- **FR10**: No spawn in `.cwf/lib` or `.cwf/scripts` can reach the shell. Every
  shell-interpreting form c- D11 lists (`system`, `exec`, backticks, `qx`, `readpipe`,
  pipe `open`) is either a `CWF::IO` call or one of D11's passing shapes (block form, or
  a list led by a one-word non-interpolating literal); no backtick, `qx` or `readpipe`
  remains (c- D9, D11, A1, D16 step 6a). The six live shell paths in A1 are fixed.

### User Stories
- **As a** CwF maintainer **I want** one way to read, write and spawn **so that** a new
  site cannot reintroduce double encoding or a shell path.

## Non-Functional Requirements
### Performance (NFR1)
- No helper's run time grows noticeably (303.1 NFR1): the start-up time of
  `workflow-manager`, `context-manager` and `cwf-manage validate` grows by less than
  50 ms each, median of five runs before and after.

### Usability (NFR2)
- A refusal names the source (file, channel or command) and why (303.1 NFR2).

### Maintainability (NFR3)
- Every converted site gets simpler or stays the same (303.1 NFR3).

### Security (NFR4)
- FR4, FR5, FR8, FR9, FR10; hashes refreshed in the commit that changes a recorded file.

### Reliability (NFR5)
- Every commit is green: `prove -rQ t/` and `cwf-manage validate` run before each
  commit in f-, and f- records it.

## Constraints
- Core Perl only; macOS system Perl, 5.20 minimum.
- A helper and its replacement may coexist only inside this task (303.1 d- rules).
- Owner decision (a-): one task, area-grouped commits. The f- changeset is over the review
  cap; at the halt the owner picks the route.
- Out of scope (owner decision, b- round 1, for `no_shell_spawn`): the `io_boundary`
  and `no_shell_spawn` checks, ROW 7's retirement, the
  docs in 303.1 c- D13, `check_perl5opt`'s deletion and the settings-merge change
  (303.1.3); the `cwf-init` skill edit (owner, 303.1.3).

## Decomposition Check
- [x] **Time**: Will this take >1 week? Likely: 27 h
- [ ] **People**: Does this need >2 people working on different parts? No
- [x] **Complexity**: Does this involve 3+ distinct concerns? Module, call sites, spawns,
      tests
- [ ] **Risk**: Are there high-risk components that need isolation? No: each protection
      has a test that passes before its site is converted (AC10)
- [x] **Independence**: Can parts be worked on separately? Partly, after the module

Three signals; the owner chose no split (a-).

## Acceptance Criteria
- [ ] AC1: 303.1 AC2 and AC3 pass: round trips through every read and write mode, and
      `STDIN`/`STDOUT`/`STDERR`/`@ARGV`, under each 303.1 FR5 environment (FR1, FR2)
- [ ] AC2: 303.1 AC4, AC4a and AC5b pass (FR3)
- [ ] AC3: 303.1 AC4b's classification half passes. Seeded prior-round `Summary:` lines:
      one holding `—` reaches the next reviewers intact, encoded once; ones holding
      U+202E, CR, U+2028, invalid UTF-8 or a code fence reach them as the report path
      with no summary text; a `#`-led line reaches them with the `#` stripped. A wf file
      with an invalid byte outside any `Summary:` line still gives its decodable
      verdicts, plus `# note wf-undecodable <path>` (FR4, FR5)
- [ ] AC4: 303.1 AC5 and AC5a pass (FR4, FR6)
- [ ] AC5: `git grep -w`, over `.cwf/` and `t/` and ignoring comment lines, finds no
      definition or call of a helper FR7 deletes, and none of `check_perl5opt` or
      `git_capture_interpolation` outside their definition, export, POD, rule table and
      their own tests; each subtest of a deleted helper's tests exists, by name, in its
      ported form (FR7)
- [ ] AC6: 303.1 AC8 passes: a test per FR8 protection, kept and added, for
      `capture_cmd` and `run_quiet` alike (the scrub, `/dev/null` STDIN by default,
      `stdin =>` only on request, SIGPIPE restored after its write, checked redirects,
      a signal-killed child read as a failure); a failure-path test for each caller
      303.1 d- names as converted from a dying helper, asserting its message names the
      source and why (NFR2); existing sealed records and disposition digests still
      verify (FR8)
- [ ] AC7: 303.1 AC6 passes for each of the three gating hooks, refined by c- D14 and
      A2 (FR9)
- [ ] AC8: each of the six A1 sites, run with no arguments from a checkout whose path
      holds a space, a `;` and a `$`, runs its program and no shell; every
      `system`, `exec` and pipe `open` in `.cwf/lib` and `.cwf/scripts` is ticked off
      against `site-inventory.md` §3 as a `CWF::IO` call or one of c- D11's passing
      shapes; `git grep` over `.cwf/lib` and `.cwf/scripts`, ignoring comments, finds no
      backtick, `qx` or `readpipe` (FR10)
- [ ] AC9: 303.1.1's AC1 still passes; `prove -rQ t/` and `cwf-manage validate` pass
- [ ] AC10: each test for a defect this task fixes (FR4's `error` classification, FR5,
      FR8's added spawn protections, FR10's shell paths) fails on the baseline before
      its fix; each kept FR8 protection test passes on the unconverted code before its
      site is converted (R1)
- [ ] AC11: the cases 303.1 c- § Validation adds beyond the 303.1 ACs cited above pass:
      D6 (scalar-context croak, a truncated context block reading as not ended, a
      scalar `capture_cmd` spawn failure dying), D2 (`write_text` of a lone surrogate
      dies naming its source), D14 (the surrogate `file_path` and undecodable-config
      cases), A2, A3, A5, A6 and A8. The seeded `no_shell_spawn` and `io_boundary`
      cases are 303.1.3's (FR1–FR9)
- [ ] AC12: f- records the NFR1 start-up medians before its first conversion commit and
      again at the end, and the growth is under 50 ms for each (NFR1)

## Review: requirements

Run key: `3a6c20f188bc-1792049659`

### Improvements Review

**State**: findings

Summary: last round's finding is applied (the catch-all criterion now lists only the extra design cases); the new requirement for an undecodable task file leaves open whether it adds a new changeset record type when the existing generic note record would do

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.2-chore-route-all-file-and-process-io-through-cwfio/plan-reviews/requirements/3a6c20f188bc-1792049659/improvements.md`

### Misalignment Review

**State**: findings

Summary: the new requirement that an undecodable wf file yields an explicit error record defines an unnamed record instead of reusing the changeset's closed record set (the existing wf-unreadable reason, note or verdict-error records), leaving the record legend and security-review.md field docs unaddressed

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.2-chore-route-all-file-and-process-io-through-cwfio/plan-reviews/requirements/3a6c20f188bc-1792049659/misalignment.md`

### Robustness Review

**State**: findings

Summary: a prior-round summary line with an invalid byte gets two contradictory outcomes, path-only versus whole-file error record, and the inventory's planned strict whole-file read makes the test seed for it unpassable

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.2-chore-route-all-file-and-process-io-through-cwfio/plan-reviews/requirements/3a6c20f188bc-1792049659/robustness.md`

### Security Review

**State**: no findings

Summary: the no-shell requirement and its check now cover every shell-reaching form (system, exec, backticks, qx, readpipe, pipe open), and the git calls moved off backticks gain the env scrub with tests; summary-line and undecodable-file handling fail closed

### Best-Practice Review

**State**: no findings

Summary: new criteria fit the Perl testing and error-handling practices: added spawn protections must fail on old code first, valid non-ASCII summaries are tested, failure messages must name source and reason

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All FRs met; AC10 baseline-first runs recorded in f- and g-.

## Lessons Learned
A fail-first criterion needs the run recorded, not reasoned (round-4 tests, g-).

## Review: Owner Choice (Waived)

**State**: waived

All three round-3 findings are one FR5/AC3 sentence; fixed by per-line decode and the existing note record, no new record type.

```text
round 3a6c20f188bc-1792049659 digest-of-round 9df51069ceb7
superseded re-review
digest 527fde8cf949
```
