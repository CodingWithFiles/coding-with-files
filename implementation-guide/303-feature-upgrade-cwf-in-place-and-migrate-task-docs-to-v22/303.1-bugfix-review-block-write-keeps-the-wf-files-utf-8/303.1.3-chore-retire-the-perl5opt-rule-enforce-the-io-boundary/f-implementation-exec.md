# Retire the PERL5OPT rule, enforce the IO boundary - Implementation Execution
**Task**: 303.1.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.3-retire-the-perl5opt-rule-enforce-the-io-boundary
- **Template Version**: 2.2
- **Review Anchor**: 63db87a42bd4e845799f8b79a43ed3dcac130727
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
Steps 1–8 of d-, with the owner's decisions recorded in e- (AC9 amended; an
over-cap changeset is reviewed by hand).

## Step Results

### Step 1: Baseline (NFR1)
- **Actual**: `cwf-manage validate` median of five, 303.1.2's method, at HEAD
  before any code change: **7430 ms** (7305–7489).

### Steps 2–4: Scanner, `no_shell_spawn`, `io_boundary` — commit `b148fb86`
- **Actual**:
  - `_mask_literals` lexes each Perl file once into a scanned copy (comments, POD,
    data sections and non-running literal contents blanked) and a comment-blanked
    copy. Backticks, `qx`, `s///e` replacements and `@{[ ]}`/`${\ }` code stay. It
    fails closed (`unparsed`) on the forms d- lists.
  - `_walk` visits `@IO_ROOTS` once; `unreadable` replaces `hook_unreadable` and
    covers every root, symlinked files included.
  - Rows 9 (`no_shell_spawn`) and 10 (`io_boundary`) carry `find`; row 7 is gone.
    `_call_exempt` and `_exemption_tally` serve both `%GIT_Z_CALL_EXEMPT` and
    `%IO_BYTES_EXEMPT`.
  - `cwf-manage:703` runs `system { $installer } $installer`. With the exec bit
    missing it now dies with `install.bash could not be run: Permission denied`
    (`child_status`).
  - Tree triage: one `no_shell_spawn` hit (`cwf-manage:703`, converted), one
    `unparsed` (`plan-mechanical-check:184`, `${\(...)}`, a scanner fix), and 15
    `io_boundary` hits, all §1d sites, now in `%IO_BYTES_EXEMPT`:
    - `TaskStack.pm` `with_lock`, `cwf-manage` `acquire_update_lock`: lock
      `sysopen`s;
    - `cwf-manage` `compute_install_manifest_sha` and `_apply_recorded_perms`,
      `Security.pm` `_sha256`: `follow => 1`, a link target's digest;
    - `PerlConventions.pm` `_check_conventions`: the in-memory POD report;
    - `alignment-resolve` (top level), `cwf-markdown-reader` `read_file`:
      `follow => 1`, the text read is the link's target;
    - `cwf-apply-artefacts` `_hooks_move_refusal` and `_hooks_move`:
      `follow => 1`;
    - `cwf-git-hook-dispatch` `run_part`: `pipe`, `open STDIN '<&'`, `binmode`
      (N1, still raw);
    - `tool-check-seed` `atomic_write`: the exclusive `sysopen` and its
      `binmode`.
  - Tests: TC-1–TC-10 and the emitted-fields check added to
    `t/validate-perl-conventions.t`; the three `hook_unreadable` filters move to
    `unreadable`; TC-U3–U10 filter out the new fields; row 7's TC-13 block goes.
- **Deviations**:
  - Steps 2–4 are one commit: the scanner, the rows and their triage were built
    and tested together.
  - No `_blank_pod_and_data` helper. The masker blanks POD and `__END__`/`__DATA__`
    as tokens, so a heredoc holding `__END__` cannot cut the scan short (the
    pre-pass d- described would fail open there). `_hook_code` is unchanged.
  - `cwf-apply-artefacts`' two `follow => 1` calls sit in different subs, so they
    are two entries with `sub`, not one with `count => 2`. `count` is covered by
    TC-6.
  - No `cwf-claude-settings-merge` entry: its JSON round trip uses
    `JSON::PP->new->decode` and `->latin1`, which the row does not match (D4).
  - Fixture runs swap in their own exemption tables (`%FIXTURE_IO`,
    `%FIXTURE_GIT_Z`); live-tree runs call `validate_tree`.
  - `t/cwf-manage-update-end-to-end.t` and `t/cwf-manage-update-migrate.t` write
    their failing `install.bash` with mode 0755, as the real file is.
  - `t/capture-git-migration.t` had no row-7 cases, only a comment naming the
    field, which is reworded.

### Step 5: Retire `PERL5OPT` in code — commit `fa07beb1`
- **Actual**: `check_perl5opt` and its POD go from `Common.pm`; `merge_env`
  becomes the read-only `check_env` (silent when absent or `-CDSLA`, one review
  warning through `display()` otherwise, no `env {}` created); the summary line
  drops its env-key count. Tests: `t/common.t`, `t/cwf-claude-settings-merge.t`
  (TC-U7–U13 rewritten, TC-U9b for the escaped control byte),
  `t/install-bash-reinstall.t` (asserts no `PERL5OPT`),
  `t/backlog-manager-argv-utf8.t` (child runs with `PERL5OPT` deleted).
- **Deviations**: the `PerlConventions.pm` header and fix-message rewording
  landed with Steps 2–4.

### Step 6: Docs and comments — commit `d58f835d`
- **Actual**: `perl.md` (Index Entry, the I/O, no-shell and module rules, § Why,
  § Enforcement), `git-path-output.md`, INSTALL.md § 3 and troubleshooting,
  `security-review.md`, `cwf-markdown-reader.md`, `alignment-review.md` (the four
  `*-invalid-utf8` codes), `MarkdownParser.pm`, `context-inheritance-v2.1`,
  `plan-round-resolve`, `install.bash`.
- **AC2 grep**, outside `t/`: what remains is `.claude/settings.json`, the
  `cwf-init` lines (FR7), the settings-merge check, `cwf-markdown-reader:22` and
  `cwf-markdown-reader.md:89` (both explain a layer the code guards against), and
  INSTALL.md § 3 and troubleshooting (both say CwF no longer needs it).
- **Deviations**: the `t/` comments that describe the suite's ambient
  `PERL5OPT` are left: `.claude/settings.json` still sets it, so they are true,
  and `t/` is 303.1.4's.

### Step 7: Owner patch (FR7)
- **Actual**: `cwf-init.patch` in this task's scratch, `git apply --check` clean.
  `cwf-init/SKILL.md` is not hash-tracked, so applying it needs no hash refresh.
  For the owner:
  - show: `! cat /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-303.1.3/cwf-init.patch`
  - apply: `! git apply /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-303.1.3/cwf-init.patch`

### Step 8: Validation — commit `7a92f980`
- **Actual**: the first re-measure was **8309 ms, +11.8%**, over AC8. Profiling
  put 450 ms in the two finders: a lookbehind before a large alternation defeats
  the regex optimiser. A plain word trie with the package check in code takes
  13 ms. Re-measured: **7823 ms, +5.3%**. `prove -rQ t/` (3501 tests) and
  `cwf-manage validate` green at every commit point.

### Review round 1 fixes — commit `0a811188`
Round `adbafe1c4608-1792147518`: all five lenses `findings`. The owner put
robustness-1 in scope and left best-practice-1 (file-wide lexer state) as is;
every other finding was applied:
- **security-1/2, best-practice outside-lens:** `qx` with any delimiter, a layered
  pipe mode (`'-|:raw'`), `IO::File->new`/`->open` with a command, wrapper
  programs (`timeout`, `nice`, `xargs`, …) and `@{[ ]}` after an escaped
  backslash are all `no_shell_spawn` now, with TC-1/TC-2 seeds.
- **security-3:** `security-review.md` § (a) describes the new rule and its gaps.
- **robustness-1:** new `init_script` field: every Perl script calls
  `CWF::IO::init_script`. The post-checkout part (template and this repo's
  `.githooks` copy) now does, inside its existing `eval`.
- **robustness-2:** blocks after a control word's condition, `else`, `BEGIN`
  and `sub NAME` close to a statement; `STDIN`/`STDOUT`/`STDERR` take an
  operand, so `print STDERR <<EOT` is a heredoc; a bare `<<WORD` after a term
  with a `WORD` line following is `unparsed`; `__END__` counts indented. The
  perl.md fail-closed wording now names the forms it covers and says the rest is
  heuristic.
- **robustness-3:** exemptions are tallied once after the walk, so an entry
  for a walked file that is no longer checked is reported.
- **improvements-1, misalignment-2:** `_hook_code` is gone; the trap line is
  matched in the scanner's comment-blanked text.
- **improvements-2:** `_closer` serves `_island_end` and `_sub_at`.
- **misalignment-1:** backlog `yJpazRdKYqX1apgGwuLgcA` and
  `PO-d-qRLSg9qd1hqV1MXFw` retired under 303.1.3; `scf8yNLVnZi66jXK2QOllQ` notes
  that `check_perl5opt` is gone. This task's CHANGELOG entry is created as a stub
  for j-.
- **misalignment-3:** task-only design IDs removed from the module's comments.
- **misalignment-4, best-practice-2:** row 10 looks its table up when it runs,
  so the tests use `local` again.
- **best-practice-3/4/5:** one per-file hash replaces the 7–8 positional
  arguments; `_call_end`'s regex is `/x` with named captures; bare `return`.
- `prove -rQ t/` (3503) and validate green; the tree has no violation.

### Review round 2 fixes
Round `3da0781233d7-1792166088`: all five lenses `findings`, all applied:
- **security-1, robustness-3, improvements-1, best-practice-2, misalignment-1:**
  the `IO::File` branch anchors on `->new(`, `->open(` or `::open(` and takes
  its arguments from `_call_args`, so `|| die`, a chained call, the function
  form and a comma in a literal are read right. Any other use but `use` or
  `require`, a bare `IO::File->new` included, fails closed.
- **security-2:** `qx` with a word delimiter after whitespace is a spawn; a
  comment before a quote operator's delimiter is `unparsed`.
- **security-3, robustness-2:** `<<~` is `unparsed` after a term too.
- **robustness-1:** a control word arms `$control` only when its `(` follows,
  so a statement modifier no longer turns a later `( … ) / 2` into a pattern.
- **robustness-4:** an `unparsed` file's `io_boundary` exemptions are not
  reported as unused; the trap line counts only at column 0 again.
- **robustness outside-lens:** the `init_script` comment, fix text and perl.md
  say what it does: UTF-8 layers on `STDOUT`/`STDERR`, `STDIN` and `@ARGV` kept
  as bytes.
- **best-practice-1:** `_call_exempt` takes the per-file hash and named pairs.
- **misalignment-2:** perl.md names `no_shell_spawn` and `io_boundary` instead of
  "Both rules".
- New seeds in TC-1/2/3/8, a tally test and an indented-trap case.
  `prove -rQ t/` (3504) and validate green; validate 7577 ms, +2.0% on baseline.

### Review round 3 fixes
Round `621d6f11d078-1792167060`: all five lenses `findings`, all applied; the
owner chose a fourth round:
- **security-1:** `FileHandle` is read as `IO::File` by both rules, and
  `POSIX::system` is always a spawn.
- **security-2, robustness-1:** a control word arms `$control` only where a
  compound statement starts (after a statement or a label), so
  `return 1 if ($n) / 2` divides.
- **robustness-2:** any `->open(...)` method call is held to the `IO::File`
  open test.
- **security-3:** the quote-operator delimiter lookahead is no longer capped at
  64 characters.
- **security-4:** a trap line counts only outside literals and named subs.
- **improvements-1:** `_before` replaces four hand-written look-behind windows.
- **best-practice-2:** `_io_file_open_ok` holds the open test once; the anchor
  regex is `/x` with a named capture.
- **best-practice-1, robustness-3, misalignment-1:** comment and perl.md name
  `use`, `require` and `no`.
- A first build of the lookahead matched in list context with `/g`, scanning to
  the end of the file per quote word (validate +25%); caught by the profile and
  fixed. `prove -rQ t/` (3504) and validate green; validate 7363 ms, −0.9%.

### Review round 4 fixes
Round `c5321c94b273-1792169890`: improvements `no findings`, the rest
`findings`, all applied; the owner chose a fifth round:
- **security-1/2, robustness-1:** round 3's gate (statement start or label)
  missed a label after a comment and a modifier after `{ … }`. Replaced: a
  control word's bracket is a block head only when `{` follows its `)`, past
  space and comments; the label look-behind is gone.
- **security-3:** `->open` is found across a line break and after a package
  name (`->SUPER::open`).
- **best-practice-1, misalignment-1:** `_is_call_word`'s comment is back above
  it.
- **best-practice-2/3:** the trap check takes its first character from
  `$HOOK_TRAP_LINE`; the booleans are `$is_posix_system`, `$is_method_open`,
  `$is_function_form`.
- `prove -rQ t/` (3504) and validate green; validate 7819 ms, +5.2% (the suite
  ran slower too, so likely load).

### Review round 5 fixes
Round `2df4cba48e14-1792171639`: improvements and robustness `no findings`;
security, best-practice and misalignment `findings`, all applied; the owner
chose a sixth round:
- **security-1:** a head bracket followed by `(` was the variable list of
  `for my ($k, $v) (%h)`; the next bracket is the condition.
- **security-2:** a `do` or `eval` block closes to a term, so `do { … } / $n`
  divides.
- **best-practice-1:** the 64-character window is `$NEAR`, at all seven sites.
- **misalignment-1:** the block look-ahead says why it is not `_peek`.
- Seeds for both shapes and for a block after a comment and a newline.
  `prove -rQ t/` (3504) and validate green; validate 7782 ms, +4.7%.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met, bar the owner's FR7 apply
- [x] All requirements from b-requirements-plan.md addressed; AC9 as amended in e-
- [x] No planned work deferred without user approval (`t/` is 303.1.4's)
- [x] No follow-up task needed beyond 303.1.4

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `2df4cba48e14-1792171639`

### Security Review

**State**: findings

Summary: the scanner's new rule that a condition bracket must be followed by its block misreads Perl 5.36 multi-variable foreach, and a slash after a do or eval block still opens a pattern; both can silently hide a later system() call from the shell-spawn check

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.3-chore-retire-the-perl5opt-rule-enforce-the-io-boundary/changeset-reviews/implementation-exec/2df4cba48e14-1792171639/security.md`

### Best-Practice Review

**State**: findings

Summary: the scanner's 64-character look-around width is a bare literal repeated at seven sites, one newly added this round, so changing one copy silently misses the rest; all last round's comment, trap-character and boolean-naming fixes now match the Perl guidance

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.3-chore-retire-the-perl5opt-rule-enforce-the-io-boundary/changeset-reviews/implementation-exec/2df4cba48e14-1792171639/best-practice.md`

### Improvements Review

**State**: no findings

Summary: round-4 fixes reuse the existing lookback helper and the trap constant and delete the label look-behind; the new block-follows check is hand-written rather than using the 256-character peek helper, which would miss a block after a long comment

### Robustness Review

**State**: no findings

Summary: the control-word fix now decides block versus modifier at the closing bracket by whether a brace follows, which is sound for valid Perl and restores recovery after a misread block; only a contrived heredoc-in-condition with the brace on a later line is misread (latent)

### Misalignment Review

**State**: findings

Summary: last round's misplaced doc comment is fixed; minor: the new check for a block after a control word's bracket does a manual match-then-reset look-ahead where the scanner's existing _peek helper already does this (note _peek's 256-character limit if that is the reason)

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.3-chore-retire-the-perl5opt-rule-enforce-the-io-boundary/changeset-reviews/implementation-exec/2df4cba48e14-1792171639/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Four code commits (`b148fb86`, `fa07beb1`, `d58f835d`, `7a92f980`) and five
review-fix commits (`0a811188`, `b77af40e`, `dcb6744e`, `66361458`,
`ec3e370c`), the second carrying the owner's FR7 `cwf-init` patch. Both rules
pass the live tree with 15 exempted calls; validate is within NFR1 (+4.7% at the
last measure). Five review rounds: the owner chose rounds 4 and 5 and waived
round 5, whose fixes they review by hand.

## Lessons Learned
See j-retrospective.md § Key Learnings.

## Review: Owner Choice (Waived)

**State**: waived

Owner: round 5 findings applied in ec3e370c (latent lexer edge cases, no instance in tree); owner reviews the fixes by hand rather than a sixth round.

```text
round 2df4cba48e14-1792171639 digest-of-round 10ded716544f
superseded re-review
superseded re-review
superseded re-review
digest 42889cb2e671
```
