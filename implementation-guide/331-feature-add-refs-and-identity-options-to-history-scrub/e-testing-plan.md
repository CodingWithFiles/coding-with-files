# add refs and identity options to history scrub - Testing Plan
**Task**: 331 (feature)

## Task Reference
- **Tracker ID**: internal-331
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/331-add-refs-and-identity-options-to-history-scrub
- **Template Version**: 2.2

## Goal
Prove AC1–AC10 of b- on fixture repositories, in `t/history-scrub.t`, and confirm the four integration points d- leaves to tests (gc on the mirror pack, `option no-deref`, `fix_clear` on identity parts, the `message`-mode scan over `i:` lines).

## Test Strategy
### Test Levels
- **System tests only**: each case runs the real `cwf-history-scrub` (through the file's `scrub` helper) against a fixture ORIGIN built with `origin` and `seed`, and reads DEST with git. No unit tests: the new subs are private to the helper, and every rule they hold shows in DEST, the report, the map, the exit code or the message.
- **Acceptance**: each TC names the AC it proves; AC9 is the full suite and `cwf-manage validate`.

### Test Coverage Targets
- Every FR2, FR4, FR5, FR8 and FR9 stop or failure has a case that triggers it and checks exit code and cause.
- Every "does not stop" case in AC2 has a case.
- **Regression**: the existing subtests pass unchanged, and TC-7 pins the no-option output (FR6).
- Every case asserts ORIGIN's `snapshot` is unchanged (NFR5) and that stdout, stderr, report and map hold no fixture term (FR7, AC8), through one shared check.

## Test Cases
Shared conventions:
- A **stop** means: exit 1 (2 for a FILE fault before the clone), the cause on stderr, no ref in DEST moved (DEST is left to be discarded), and ORIGIN unchanged.
- A term inside a ref name, an identity or FILE is `$TERM`, so the no-term check covers FR7 for ref names and identity values too.
- `--refs-from` FILE is written into the test's temporary directory.

### Functional Test Cases
- **TC-1 (AC1, FR1)**: selection drops a ref and everything only it reached.
  - **Given**: the seeded ORIGIN plus `refs/heads/private-side`, whose own commit holds a second term (`zzq-other-term`, in the term list) in a file and message, and whose commit id appears as a hex run in a listed branch's file.
  - **When**: `rewrite --refs-from=FILE` listing every ref but `refs/heads/private-side`.
  - **Then**: exit 0, `verified:`; `private-side` is absent from DEST; its commit, tree and blob ids do not resolve in DEST (`cat-file -e` fails), which proves `gc --prune=now` on the mirror pack; neither the second term nor any report line about it appears; the hex run is left as unknown (unchanged text, report line as today for an unknown name).
- **TC-2 (AC2, FR2)**: each selection stop, one subtest each, all asserting the stop convention and a message with no ref name:
  - FILE unreadable (mode 0000, skipped when running as root) → exit 2;
  - FILE empty, and FILE of blank lines only → exit 2;
  - a line `heads/main` (no `refs/` prefix), and a line `refs/heads/a..b` (fails `check-ref-format`) → exit 2, message names the line number;
  - a listed `refs/heads/$TERM-missing` that does not exist → exit 1, line number only;
  - `HEAD` on `refs/heads/$TERM-branch`, not listed → exit 1, message holds neither the branch name nor the term;
  - `HEAD` detached at a commit only an unlisted ref reaches → exit 1.
- **TC-3 (AC2, FR2)**: the cases that do not stop, each `rewrite` exit 0 and `verified:`:
  - ORIGIN with `refs/heads/alias` a symbolic ref to `refs/heads/main`, listed → DEST holds `alias` as a plain ref at main's rewritten commit;
  - `HEAD` detached at a commit a listed ref reaches → DEST's `HEAD` is that commit's rewritten id;
  - an unborn `HEAD` (`symbolic-ref HEAD refs/heads/none`);
  - FILE with blank lines and one name listed twice.
- **TC-4 (AC3, FR3)**: identity redaction.
  - **Given**: a commit with author `Ann $TERM <ann@$TERM>` and committer `$TERM <c@example.org>` (set through `GIT_AUTHOR_*`/`GIT_COMMITTER_*`), and an annotated tag with tagger holding the term; a second commit whose author is `<private-only>` where the term list holds an unnamed term (written `<private>` by the scanner).
  - **When**: `rewrite --identities`.
  - **Then**: each `author`, `committer` and `tagger` line in DEST has `HOSTA` for the term; the text after the closing `>` is byte for byte the original; the unnamed term's part is free of `<` and `>` beyond the frame and the line still parses (`git fsck` via `verify`); each changed commit and tag is in the report as `identity\t<old id>`; an equal identity on two commits gives equal results.
- **TC-5 (AC3)**: an unchanged part that holds a bracket stays byte for byte.
  - **Given**: a committer name `a>b` with no term, on a commit whose author holds the term.
  - **When**: `rewrite --identities`.
  - **Then**: the committer line is unchanged, and the run succeeds (the shape check is applied only to a changed value).
- **TC-6 (AC4, FR3)**: a commit changed only by its identity gets a new id, and the remap follows it.
  - **Given**: a commit whose only term is in its author, and a later file quoting its full and short id.
  - **When**: `rewrite --identities`.
  - **Then**: the quoting file in DEST names the new id (full and abbreviated), as the existing TC-4.3 asserts for message-changed commits.
- **TC-7 (AC7, FR6)**: no-option output is unchanged.
  - **Given**: the fixed-date fixture (`create_git_repo(unborn => 1)`, explicit `checkout -b main`, fixed `commit_all` epochs, a tag with fixed `GIT_COMMITTER_DATE`, file content with the term and no temporary path).
  - **When**: `rewrite` with no option.
  - **Then**: DEST's `for-each-ref` ids, report and map equal literals recorded at f- Step 1 from the Baseline Commit's code. The test never runs old code.
- **TC-8 (AC5, FR4)**: identity stops, each asserting the stop convention and a message without the term or the value.
  - an author with no `<…>` part (`$TERM`, written with `hash-object -w --literally`), which the redaction changes → stop: the changed value is not of the form `name <address>`;
  - an author with invalid UTF-8 bytes beside the term (written the same way) → stop naming "not UTF-8";
  - a tagger header with a continuation line (a line break in the value once joined by `split_headers`) → stop;
  - not a stop: a label holding `<` or `>` (term list `$TERM\tH<O>ST`) gives `HOST` in the identity and the run succeeds, since a changed part is stripped of both before the shape check.
- **TC-9 (AC6, FR5)**: verify checks identities after an identity run.
  - **Given**: a DEST from `rewrite --identities`.
  - **When**: an author line holding the term is re-introduced (a new commit made in DEST on top, by `commit-tree` with `GIT_AUTHOR_NAME=$TERM`, and the branch moved to it), then `verify` runs alone.
  - **Then**: `verify` fails naming the object id and rule, not the term.
  - **Inside `rewrite`**: an author `x${TERM}x <a@example.org>` holds an in-token term, which redaction leaves (as TC-4.1 shows for text) and the history scan does not read; `rewrite --identities` exits 1 at its `verify`, naming the object, with no success line.
  - a nested tag (tag of a tag) whose inner tagger holds the term is found;
  - an identity value starting with `# ` or holding a scissors line is still scanned (the `i:` prefix keeps it from being dropped);
  - a staged, unvouched `.privgrep-allow` line in DEST's index makes `verify` fail;
  - a scanner that cannot run (config pointed at a missing binary) makes `verify` fail, not pass.
- **TC-10 (AC6, FR9)**: lost or malformed files.
  - identity-run DEST: report removed; report mode 0000 (skipped as root); report given a line `bogus`; report given `option\tunknown` → each `verify` fails naming the file (and line number when malformed);
  - plain-run DEST: report removed → fails; map removed → fails; map line `x y` → fails;
  - plain-run DEST with an empty report → passes; a plain-run DEST with a term in an author line → passes (`verify` does not read identities without the record).
- **TC-11 (AC10, FR8)**: detached `HEAD`.
  - ORIGIN with `HEAD` detached at a term-holding commit a branch reaches: run without options and with `--refs-from` → DEST's `HEAD` is the rewritten commit and the old id does not resolve in DEST (proves `option no-deref`: the branch is not moved to the `HEAD` value);
  - ORIGIN with `HEAD` detached at a commit no ref reaches, run without options → same result;
  - a verified DEST whose `HEAD` (`update-ref --no-deref HEAD <old>` after re-importing the old commit by `fetch` from ORIGIN) or whose branch is set back to an old rewritten commit, and one whose tag ref is set back to an old tag → `verify` fails naming the old id.
- **TC-12 (NFR2, Step 2)**: usage.
  - two `--refs-from` → exit 2; `--refs-from` or `--identities` on `verify` → exit 2; `--help` (or the usage message) names both options.

### Non-Functional Test Cases
- **Security / privacy (FR7, AC8)**: the shared no-term check runs in every TC above, including the stop cases where a ref name or identity holds the term.
- **Reliability (NFR5)**: every TC asserts ORIGIN's `snapshot` is unchanged; every stop asserts no success line; `verify`'s `fsck` and unreachable-object checks run in TC-1, TC-4 and TC-11 (their passing is required for `verified:`).
- **Performance (NFR1)**: not timed. TC-4 shows equal identity values give equal results; the per-distinct-value scanner cost is a design property, checked by review, not a test.
- **Usability (NFR2)**: TC-12.

## Test Environment
### Setup Requirements
- Fixture repositories only, under `tempdir(CLEANUP => 1)`, with `isolate_git` (as the file does today); no real repository, network or database.
- Term lists through `link_scanner(..., terms => …)`; the second term and the unnamed term added per case.
- Identities set per commit through `GIT_AUTHOR_NAME`/`EMAIL` and `GIT_COMMITTER_NAME`/`EMAIL` in `run_cmd`'s environment; malformed objects written with `hash-object -w --literally`.

### Automation
- `prove -rQ -j16 t/` (whole suite, in background) and `prove t/history-scrub.t` while iterating.
- `cwf-manage validate` after the helper's hash refresh.

## Validation Criteria
- [ ] TC-1 to TC-12 pass
- [ ] Existing `t/history-scrub.t` subtests pass unchanged (regression)
- [ ] No test output, report or map holds a fixture term (AC8)
- [ ] `prove -rQ t/` passes and `cwf-manage validate` is OK (AC9)

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All twelve cases pass, TC-5 changed: git refuses an `a>b` name in any run, so that is asserted as the only failure. Four cases were added for the review fixes.

## Lessons Learned
Try an odd fixture against git before planning a pass on it.
