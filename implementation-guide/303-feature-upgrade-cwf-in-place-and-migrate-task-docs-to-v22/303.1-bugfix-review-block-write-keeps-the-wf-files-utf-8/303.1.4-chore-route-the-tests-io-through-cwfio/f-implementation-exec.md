# Route the tests' IO through CWF::IO - Implementation Execution
**Task**: 303.1.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.4-route-the-tests-io-through-cwfio
- **Template Version**: 2.2
- **Review Anchor**: c998ae28166348a52fc0d30a9e18e420ede7bd05
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Commits in plan order (AC9): 0 `b0e3df40`, 1 `c597e5f9`, 1b `93ee773f`, 2 `4bb5d9e6`,
3 `4eaccf27` `7e649991` `dd1e8e60` `f519f394` `5733faa9` `e2dce26d`, 4 `7963f2b4`,
6 `3b2cc0c8`, 7 `737db25d`, 5 `d18a6cb6`; then `eee52c80` (two reason comments the
final audit found missing).

## Step Results

### Step 0: Baselines
- **Actual**: `baseline-tap.tsv` (per file: passed, skipped, todo) and
  `baseline-validate.txt` (4 lines, `[CWF] validate: OK`) committed in this directory.

### Step 1: Test plumbing
- **Actual**: `tap_utf8()`, `must_read_json()` and `t/lib/CWFTest/IOExempt.pm`; the
  four inline JSON readers replaced. Suite green.

### Step 1b: Text at the helpers' edges
- **Tests first**: `t/cwftest-fixtures.t` (12 subtests) run against the old helpers
  through stand-in subs: 11 of 12 failed. Only "one string holding ; runs no shell"
  passed. Partial passes inside failing subtests: exit 0 on the echo, the byte-at-a-time
  sink equality, "stderr still collected", "no child left" after a dying sink, the
  alarm's prompt return, "stored as UTF-8". After the change all 12 pass.
- **Runner**: `run_cmd(\%opt, @cmd)` as planned (`stdin`, `chdir`, `stderr => 'merge'`,
  `stdout_sink`, `stderr_sink`; unknown option and merge+`stderr_sink` croak); `-2`
  abnormal exit, `-1` failed fork; environment passed through; cleanup on die closes
  the pipes, TERM, waits up to 2 s, KILL, reaps, rethrows as
  `"$e ($cmd[0]: exit N|signal N)"`. `run_cmd_bytes`, `collect_sink`, `text_sink`,
  `record_sink` exported. 114 `cwd =>` options renamed `chdir =>`.
- **File helpers**: `write_file` is `write_text`, `write_file_bytes` is `write_bytes`
  (no `is_utf8` sniff); `read_file` is `read_text(follow => 1)`, undef only when
  absent, croaks otherwise.
- **`use utf8;`** added to 34 `.t` files.
- **Callers fixed in the same commit** (found by `git grep`, not by the suite), e.g.
  `alignment-resolve` and `apply-artefacts-read-failures` invalid fixtures to the byte
  writer; `backlog-tree-*`, `checkpoint-commit-*`, `status-aggregator-walker` (`dec()`
  gone, `\x{9b}` as text) decodes removed; `cwf-git-hook-dispatch` TC-D3's `\xff`
  stdin moved to `run_cmd_bytes`/`must_read_bytes` (a case the suite did not catch);
  `io.t`, `v22-rounds`, `review-report-preserve` byte sites to the byte variants;
  JSON file reads to `must_read_json`.
- **Byte-payload sweep**: 124 hits, listed in `byte-sweep.txt`. Each was settled in
  1b or in its batch: the byte variant where the bytes are the subject (invalid
  UTF-8, BOM, CR/LF, sha256 over octets, byte-identical checks, binary blobs, argv
  octets, `\xff` hook payloads), else text. The per-hit settlement was not kept as a
  table (see Deviations); instead the final tree was audited: every
  `write_file_bytes`/`run_cmd_bytes`/`must_read_bytes` call carries a reason at the
  call, its enclosing sub or its block, except `t/cwftest-fixtures.t`, whose subject
  is the byte variants. The audit found two without one (`t/v22-rounds.t:480`,
  `t/test-suite-io.t:96`), fixed in `eee52c80`.
- **Negative-assertion audit** (all of `t/`, final tree), the non-ASCII and high-byte
  ones and their streams:
  - byte pattern on bytes: `backlog-manager-argv-utf8.t:106-110` (`slurp_raw`),
    `fence-convergence.t:292` (`slurp_raw`), `v22-rounds.t:486` (`must_read_bytes`);
  - character pattern on text: `checkpoints-branch-manager.t:349` (`\x{200b}`),
    `validate-workflow.t:645` (`\x{202E}`), `alignment-resolve.t:416` (`\x{fffd}`),
    `tool-check-compose.t:144`, `template-copier-standing-requirements.t:185`,
    `task-reference-template-version.t:93`, `agent-scope-lint.t:202,441`,
    `v22-rounds.t:178,302,392,414,651`;
  - `status-aggregator-walker.t:290-291` `[\x1b\x9b]` on `run_cmd` text: `\x9b` is
    U+009B, the decoded CSI, so the check is live;
  - `task-state.t:1893` compares two digests of an octet input, not a stream.
- Suite green with `PERL5OPT` set and unset.

### Step 2: Widen the scanner's Perl check
- **Seeds first**: re-run for this record against the pre-change scanner
  (`c597e5f9`'s `PerlConventions.pm`): "a non-CWF package module is checked" fails
  ("a raw open reports io_boundary"); the install-shaped `t/` subtest passes.
- `_check_file` matches any `package` line; comment updated; sha256 refreshed in the
  same commit. `cwf-manage validate` output equals `baseline-validate.txt`.

### Step 3: Convert the tests, in six batches
- Sites (scanner hits) before → after: batch 1 106 → 0, 2 156 → 0, 3 103 → 0,
  4 248 → 0, 5 and 6 → 0. Every `.t` calls `tap_utf8()`.
- Per commit: full `prove -rQ -j8 t/` green except `t/test-suite-io.t` (not yet
  committed, its live subtest waiting on later batches), and the batch's files green
  with `PERL5OPT` unset (batch 2: 28 files/381 tests; 3: 28/418; 4: 28/821;
  5: 28/788; 6: 28/487).
- **Encode/decode wrappers removed** (beyond 1b), e.g. `pretooluse-bash-tool-check.t`
  `->utf8->decode` of hook output, `install-bash-reinstall.t:317` `Encode::decode`,
  `pretooluse-payload-capture.t:109` `utf8::encode` of stdin,
  `plan-round-resolve.t:146-147` `utf8::decode`, `cwf-markdown-reader.t` argv
  `encode_utf8` → `encode_text` and output `decode(FB_DEFAULT)` dropped,
  `pretooluse-planning-write-guard.t:263` `encode_text` of the payload,
  `status-aggregator-walker`/`status-missing-phase` `decode_json` → `must_read_json`
  or `JSON::PP->new->decode`, `checkpoint-commit-*` argv `Encode::encode` →
  `encode_text` (argv is passed unchanged by `run_cmd`).
- **Shell uses and stubs (AC4)**: no `sh -c` carries an interpolated path.
  - Fixed-string shells: `bash -c 'echo $BASH_VERSINFO'` (update-end-to-end,
    update-migrate, install-bash-*), `sh -c 'command -v git'` (detect-merges,
    install-bash-*), `common.t` `kill -TERM $$`.
  - `cwf-claude-settings-merge.t` TC-16 runs the hook command under test through
    `sh -c`; the project dir reaches it as `$CLAUDE_PROJECT_DIR`.
  - Stubs whose paths moved from script text to the environment:
    `capture-git-migration` (`CWF_TEST_SENTINEL`), `cwf-active-hours`
    (`CWF_TEST_GIT_LOG`, `CWF_TEST_REAL_GIT`), `cwf-markdown-reader` TC-32
    (`CWF_TEST_MARKER`), `plan-round-resolve` TC-24/25 (`CWF_TEST_REAL_GIT`; not in
    `CWF::IO`'s scrub list, so it reaches the stub). `security-review-changeset`
    TC-209-2's `sh -c $script` became a Perl stub with paths in `R`, `H`, `MARK`.
  - Stubs that still interpolate a test-made tempdir or PATH dir:
    `security-review-changeset.t` ~3795 and `sessionstart-hooks-check.t:68` git stubs.
  - Fixed-text stubs with no paths: `common.t` git/reader/probe stubs,
    `describe-version` fake git, `claude-settings-merge` bwrap/manifest stubs,
    `security-review-module:81`, `security-review-changeset-adapters:94`,
    `skill-root-anchor` probe/anchor; `phase-set-history`/`phase-baseline` run
    `$^X -e $BODY` with paths in `@ARGV`.
  - `run_bm` in `backlog-manager.t` and `backlog-bootstrap-changelog.t` are
    `run_cmd` calls; both `_shell_quote` subs gone.
- **IOExempt entries** (each with its reason in the file): `artefacthelpers.t`
  (`->utf8` reader as subject); `common.t` (6 STDIN/STDERR swaps, capture_git's own
  handling); `cwf-manage-update.t` (O_NOFOLLOW lock sysopens); `cwf-markdown-reader.t`
  (TC-30a closed-STDOUT child); `io.t` (`read_bytes` through a symlink);
  `phase-baseline.t` (in-memory report handle); `report-preserve.t` (in-process
  STDOUT capture); `security-review-changeset.t` (kill-before-reap child's
  `/dev/null` opens); `status-set-one-read.t` (the open/sysopen overrides' forwarding
  calls and the probe); `task-state.t` and `v22-rounds.t` (`utf8::upgrade`/
  `downgrade` and the lax `utf8` encoder, the internal representation being the
  subject); `Fixtures.pm` (`tap_utf8`'s binmode, `read_file`'s `follow`, the runner's
  pipes/opens/`sysread`/tempfile, `text_sink`'s FB_QUIET decode).
- **Review of the batch agents' judgement calls**:
  - `status-set-one-read.t`: the batch-4 agent reached `CORE::open` through code refs
    and string-named globs so the scanner could not see the override's pass-through,
    which forwarded any mode, a pipe included. `no_shell_spawn` takes no exemption by
    design, so hiding it was not acceptable. The override now forwards only the four
    modes measured in use (`<`, `>`, 2-arg `-|`, `>&N` as 3-arg `>&`), each a literal,
    and dies on any other; the four forwarding calls are `io_boundary`-exempt. The
    globs stay string-named because the scanner reads `*CORE::GLOBAL::open = ...` as
    a call to `open`.
  - batch 2's report that `tap_utf8` double-encodes under `PERL5OPT=-CDSLA`: measured
    false. The test's bytes are identical with and without `tap_utf8`; the mojibake is
    `prove` re-encoding the TAP it reads through its own `-CS` STDOUT.
  - Other calls kept: `tool-check-seed`/`phase-set-consumers` report `-2` for a
    signal (no caller asserted the number); converted children get `/dev/null`
    stdin; `append_text` creates files 0600; `taskpath.t`'s fork is `run_cmd($^X)`;
    the local chdir guards (`TRTV::Chdir`, `CWFTest::Chdir`) are gone; reads that
    used to fall back to bytes (`markdown-fences`, `cwf-manage-update`'s call-site
    scan) now die on invalid UTF-8.

### Step 4: TC-16
- **Actual**: subtest in `t/cwf-manage-update-end-to-end.t`: `update-index --chmod=-x`
  in the test's upstream, `ls-tree` shows `100644`, the update fails naming
  "install.bash could not be run", `.cwf/version` unchanged, resume marker left. The
  tracked `scripts/install.bash` stays `100755`.

### Step 5: The suite's own check
- **Actual**: `t/test-suite-io.t` as planned; seeded subtests pass; the live subtest
  passes on the final tree. Committed last.

### Step 6: Remove the dead script
- **Actual**: `t/test-output-format.pl` deleted; its one remaining mention is a
  historical CHANGELOG entry.

### Step 7: Documentation
- **Actual**: `docs/conventions/perl.md` as planned, plus a line that
  `no_shell_spawn` takes no exemption under `t/` either.

### Step 8: Validation
- `prove -rQ -j8 t/`: 169 files, 3521 tests, PASS with `PERL5OPT` set and unset.
- `cwf-manage validate` output equals `baseline-validate.txt`.

### Deviations
- `run_cmd` passes argv unchanged; a test encodes a non-ASCII argument itself with
  `CWF::IO::encode_text` (the plan named `stdin` only).
- Three files failed with `PERL5OPT` unset before this task (`active-hours`,
  `backlog-manager`, `stop-uncommitted-changes-warning`); batches 1 and 5 fixed them.
- Batches 1–6 were converted by parallel agents in worktrees and applied here in
  order with `git apply --3way`; each `IOExempt.pm` conflict was resolved by keeping
  both sides in key order. The agents' worktrees failed three tests
  (`cwf-manage-fix-security`, `cwf-manage-phase-baseline`, `validate-walker`) on
  their own file permissions; the main checkout passes them.
- The byte sweep's per-hit settlement was not recorded as a table during 1b; the hit
  list is committed and the final-tree audit above stands in for it.

### Fix round 1 (`20b4f9b0`)
Round `c998ae281663-1792318686`: all five lenses `findings`; every finding recorded
`applied`.
- **security-1** (a shell named as `run_cmd`'s program was invisible to
  `no_shell_spawn`): owner decision (question dialog, 2026-10-18), extend the scanner
  in this task. `no_shell_spawn` now reads the program of `CWF::IO::capture_cmd`,
  `run_quiet` and the tests' `run_cmd`/`run_cmd_bytes`: a shell or wrapper named there
  is a spawn unless it is a shell given `-c` and a literal script; a program in a
  variable passes, as block form does. The rule found three `t/` sites, not none as
  the question said: `skill-root-anchor.t` (`sh $file`, now run by shebang),
  `pretooluse-payload-capture.t` (`env TMPDIR=… $hook`, now `local $ENV{TMPDIR}`,
  the runner's stdin file going in the temp dir fixed at load),
  `cwf-claude-settings-merge.t` TC-16 (`sh -c $cmd`, now the generated hook command
  written to a `#!/bin/sh` script and run). TC-16's subject is the shell's parse of
  product-generated hook text, so the rule cannot see that parse: it is stated at the
  site. Seeded subtest in `t/validate-perl-conventions.t`; `perl.md` states the rule;
  hash refreshed.
- **robustness-1**: a failed fork dies naming the command and `$!` (a deviation from
  d-'s "-1 as in `capture_cmd`": a test asserting only a non-zero exit would pass
  without the command running). The one dead `== -1` check is gone.
- **robustness-2**: the final `waitpid` runs inside the cleanup `eval`, with a test (an
  alarm while waiting on a child that closed both streams leaves no child). A process
  that outlives the child holding its pipes still holds the capture open: stated in
  the runner's comment.
- **robustness-3**: `record_sink` croaks on an empty separator, with a test.
- **best-practice-1/2**: 4-arg `substr`; `Time::HiRes::sleep`.
- **improvements-1**: the 10 git probes call `CWF::IO::run_quiet`; the two local
  `run_quiet` subs (inverted return) are gone.
- **improvements-2, misalignment-1**: the local readers over `CWF::IO` in 15 files (several reading
  a corrupt file as `''` or undef) call the Fixtures readers; byte ones carry reasons.
- **improvements-3, misalignment-2**: `PerlConventions::_is_perl` (and `_is_script`),
  used by `_check_file` and `t/test-suite-io.t`.
- **misalignment-3**: 9 forwarding wrappers became imports of `read_file`;
  `alignment-resolve.t`'s own `write_text`/`write_bytes` became the Fixtures writers;
  every `run_cmd({}, 'git', '-C', $d, …)` call passes `chdir` instead.
- After: 169 files, 3523 tests, PASS with `PERL5OPT` set and unset; validate equals
  the baseline.

### Fix round 2
Round `543f42e4cfc8-1792319616`: all five lenses `findings`; every finding recorded
`applied`.
- **security-1** (the runner rule passed any program that was not one quoted word, so
  `qw(sh -c)` or `q{sh}` with an interpolated script got through): it now fails
  closed. A program passes only as a variable (`$…`, `@…`), an interpolated string
  judged by its literal last path component, or a literal non-shell; a shell only
  with `-c` and a literal script. Seeds added for `qw(sh -c)`, `q{sh}` and
  `"$bin/sh"`. The stricter rule found three more `t/` shapes, fixed in the tests:
  `StatusTree.pm`'s expression program (now a variable), `phase-set-consumers.t`'s
  local `run_cmd(%arg)` (renamed `run_child`), and `\&…::run_cmd` references, which
  the scanner now skips as not calls.
- **improvements-1, misalignment-2**: `_program_base` is shared by `_plain_program` and
  `_runner_ok`; `%SHELL` is `%SHELLS` plus the wrappers, so the shell list exists
  once.
- **robustness-1, best-practice-1**: every git probe calls the new
  `CWFTest::Fixtures::have_git()`, which dies when `git --version` could not run
  (`run_quiet` below 0) and is false only on a non-zero exit, so a failed fork no
  longer skips a test file as passed; the probes no longer call `CWF::IO` without
  loading it.
- **misalignment-1**: the six remaining `slurp` forwarders became imports of
  `read_file`.
- Advisory taken: `_is_script` matches `env[ \t]+`, keeping its first-line meaning.
- After: 169 files, 3523 tests, PASS with `PERL5OPT` set and unset; validate equals
  the baseline.

### Fix round 3
Round `853b2f390129-1792320116`: improvements and misalignment `no findings`;
security, robustness and best-practice `findings`, every one recorded `applied`.
`control` then reports the round limit (3, the default) reached: whether to waive the
last round or re-review is the owner's choice.
- **security-1, robustness-1** (a program expression led by a variable, such as
  `$c ? 'sh' : 'git'` or `$bin . '/sh'`, passed as a variable): only a whole variable
  or element, or the array one holds, now counts as one (`$WHOLE_VARIABLE`). One `t/`
  site (`task-workflow-delete-containment.t`, `$o{script} // $DELETE`) moved into a
  variable. Seeds for the ternary, the concatenation and `//`.
- **best-practice-1**: `t/report-preserve.t` loads `CWF::IO`.
- **best-practice-2**: `have_git` has a test: statuses -1 and -2 die, a non-zero exit
  is no git, 0 is git.
- **best-practice-3**: seeds for a runner reference (passes), a `\&name(...)` call and
  a reference beside a real call (each fires). Robustness's advisory taken: a
  reference followed by `(` is a call. The new `have_git` test's
  `local *CWF::IO::run_quiet = sub {…}` showed that a glob was read as a call; a
  runner's glob is skipped like its reference, with a seed.
- **best-practice-4**: `%SHELL` is `%SHELL_OR_WRAPPER`.
- After: 169 files, 3524 tests, PASS with `PERL5OPT` set and unset; validate equals
  the baseline.

### Fix round 4
Round `24d008fb61b1-1792320899`, opened by the owner's re-review: misalignment
`no findings`; security, improvements, robustness and best-practice `findings`, every
one recorded `applied`.
- **security-1, improvements-1, robustness-1** (round 3's runner glob/reference skip
  matched a multiplication, `2 * run_quiet 'sh', ...`, and disagreed with
  `_is_call_word`, so an unqualified `&run_cmd(...)` or `\&run_cmd(...)` went
  unchecked): the skip is gone. `_is_call_word` now owns the sigil rule for every
  name: a sigil directly before the name, with or without a package qualifier, makes
  it a name, except `&name(` (or `\&name(`), which is a call. Fail seeds for both
  ampersand calls and the multiplication; pass seeds for `\&run_cmd` and
  `*CORE::GLOBAL::system = sub`.
- **best-practice-1**: the comment and `perl.md` now say an element passes only when
  subscripted by a word or a variable; a quoted key is a spawn (fail seed). Pass seeds
  for `$a[0]` and `$x->{k}`.
- **best-practice-2**: the overlong comment line is rewrapped.
- After: 169 files, 3524 tests, PASS with `PERL5OPT` set and unset; validate equals
  the baseline.

### Fix round 5
Round `e9d47a231563-1792323148`, opened by the owner's re-review: security,
improvements and misalignment `no findings`; robustness and best-practice `findings`,
each recorded `applied`.
- **robustness-1** (a qualifier after a sigil let `2*CWF::IO::run_quiet('sh', ...)`
  read as a glob): any sigil-name followed by `(` is now a call, since no sigil's name
  takes an argument list. Fail seed. Its advisory taken: the stale comment in
  `t/status-set-one-read.t` saying the scanner reads `*CORE::GLOBAL::open = ...` as a
  call is removed.
- **best-practice-1** (`_is_call_word` also serves `io_boundary`, unseeded): fail
  seeds `&open(...)`, `\&CORE::open(...)` and `&system(...)`; pass seeds
  `\&CORE::open` and `local *CORE::GLOBAL::open = sub`. The sigil sentence moved to
  `perl.md`'s bullet shared by both rules.
- Residual, noted by security and not changed: an unspaced operator before a runner
  called without parentheses (`2*run_quiet 'sh', ...`) still reads as a sigil. It
  predates this task, no site has the shape, and telling it from `local *X` needs
  keyword awareness.
- After: 169 files, 3524 tests, PASS with `PERL5OPT` set and unset; validate equals
  the baseline.

### Fix round 6
Round `01e5512b37fb-1792324832`, opened by the owner's re-review: security,
improvements, robustness and misalignment `no findings`; best-practice `findings`,
each recorded `applied`.
- **best-practice-1** (round 5's rule made a loop variable a call:
  `for my $pipe (@p)`): a name after `$` or `@` is never a call; after `&`, `*` or `%`
  it is one only with an argument list. Pass seeds for `pipe`, `open` and `system`
  loop variables; the comment and `perl.md` say which sigils.
- **best-practice-2**: `t/status-set-one-read.t` assigns its overrides to hard globs,
  and `no strict 'refs'` covers only the bareword-handle lookup.
- After: 169 files, 3524 tests, PASS with `PERL5OPT` set and unset; validate equals
  the baseline.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `01e5512b37fb-1792324832`

### Security Review

**State**: no findings

Summary: treating any sigil-prefixed name followed by an argument list as a call only adds detections to the shell-spawn and raw-IO checks; the unspaced operator before a runner called without parentheses predates this change

### Best-Practice Review

**State**: findings

Summary: the Perl scanner's new rule that a sigil-name followed by a paren is a call also matches a loop variable, so for my $pipe (@pipes) or for my $system (@cmds) now fails validation, unseeded and contradicting its comment; a test keeps string-named glob overrides after their stated reason was removed

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/changeset-reviews/implementation-exec/01e5512b37fb-1792324832/best-practice.md`

### Improvements Review

**State**: no findings

Summary: the fix replaces a nested sigil test with one line in the call-word check that the shell-spawn and IO-boundary rules already share; the new tests are added to the existing seed lists, and nothing duplicates existing code

### Robustness Review

**State**: no findings

Summary: the call-word check now treats any sigil-name followed by a paren as a call, closing the qualified multiplication gap with seeds on both scanners; only new false positive is a coderef call like &$open(...), which fails closed and occurs nowhere

### Misalignment Review

**State**: no findings

Summary: the fix round tightens the existing call-word helper in its own guard style, reuses the scanner's paren pattern, refreshes the hash entry and moves the perl.md sigil sentence to the bullet both scanners share; one alignment entry's applies-when was truncated

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every test's IO goes through `CWFTest::Fixtures` or `CWF::IO`, text by default; the
byte variants are kept for byte subjects, each with its reason. `t/test-suite-io.t`
holds `t/` to the scanner and the file checks, and the suite passes with and without
`PERL5OPT`.

## Lessons Learned
Fix rounds 4–6 each tightened the sigil rule and drew the next finding; a full seed
matrix up front would have settled it once.

## Review: Owner Choice (Waived)

**State**: waived

Round 6 fixes only narrow a fail-closed false positive and are seeded; round 6 security review found nothing.

```text
round 01e5512b37fb-1792324832 digest-of-round 3466ff713156
superseded re-review
superseded re-review
superseded re-review
digest b41d1169b6df
```
