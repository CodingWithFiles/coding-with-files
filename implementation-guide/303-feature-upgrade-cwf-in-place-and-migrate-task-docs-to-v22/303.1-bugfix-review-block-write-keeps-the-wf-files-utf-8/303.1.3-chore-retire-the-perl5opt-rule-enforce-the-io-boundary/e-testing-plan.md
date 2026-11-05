# Retire the PERL5OPT rule, enforce the IO boundary - Testing Plan
**Task**: 303.1.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.3-retire-the-perl5opt-rule-enforce-the-io-boundary
- **Template Version**: 2.2
- **Review Anchor**: 63db87a42bd4e845799f8b79a43ed3dcac130727

## Goal
Prove b- AC1–AC9 against d-'s Steps 1–8. Each automated test lands in the commit point
d- assigns it to.

## Test Strategy
### Test Levels
- **Unit (fixture trees):** `t/validate-perl-conventions.t`, using its `write_fixture` and
  `fresh_root` pattern. Each seed is written into a temp root and run through
  `validate($root)`. Assertions filter by `field` and check `actual`'s `line N:`.
- **Whole-tree:** `cwf-manage validate` on the real repo (AC4 "validate passes the tree"),
  plus a self-scan of the real `PerlConventions.pm`.
- **Script level:** `t/cwf-claude-settings-merge.t` and `t/install-bash-reinstall.t` run
  the helpers on fixture settings files.
- **Inspection:** the AC2 grep, the perl.md read-through for AC1, and the FR7 patch
  checked with `git apply --check`.
- **Regression:** `prove -rQ t/` at every commit point.

### Coverage Targets
- Every AC4 and AC5 seed listed in b- and d- has its own assertion. A seed is never
  folded into another one's fixture, so a single false pass can't hide.
- Every new field has at least one fail case and one pass case: `no_shell_spawn`,
  `io_boundary`, `unreadable`, `unparsed`, `exemption_ambiguous`, `exemption_unused`.
- The emitted-fields check: every field `validate` reports is in the module's known set.

## Test Cases
### Functional Test Cases
- **TC-1 (AC5, shell rule fails)**
  - **Given**: one fixture per seed in a scan root:
    - plain spawns: `system($x)`, `system $x`, `exec(@cmd)`, `exec("$d/prog", @ARGV)`,
      `exec "$d/prog", @ARGV`, `system('a|b', @x)`;
    - shells by name: `system('sh','-c',$s)`, `system { 'sh' } 'sh','-c',$s`,
      `system('/bin/sh','-c',$s)`, `system('/usr/bin/env','sh')`;
    - shell quote forms: `qx{…}`, `qx'…'`, a backtick heredoc, `"@{[ `id` ]}"`,
      `s/x/system($c)/e`, `s/x/@{[ `id` ]}/`;
    - opens: `open($fh,$x)`, `open($fh,"$x")`, `open($fh,$mode,@cmd)`,
      `open($fh,"$m",@cmd)`;
    - other spawners: `open3($w,$r,$e,"cmd $x")`, `IPC::Cmd::run(command=>"cmd $x")`,
      `IO::Pipe->new->reader("cmd $x")`;
    - context traps: a raw `system $x` after `foo(); # don't`, after
      `for (0 .. $#a) {`, after `next if /'/;` and after `local $/;`.
  - **When**: `validate($root)`.
  - **Then**: exactly one `no_shell_spawn` violation each, with `line N` equal to the
    seed's line.
- **TC-2 (AC5, inside `CWF::IO`)**
  - **Given**: a `package CWF::IO` fixture holding each of:
    - a backtick, `qx`, `qx{…}`, `readpipe`, a backtick heredoc;
    - a 2-arg pipe open, a 3-arg single-string pipe open;
    - the `open`/`open3`/`IPC::Cmd`/`IO::Pipe` seeds from TC-1.
  - **When**: `validate`.
  - **Then**: each is a `no_shell_spawn` violation, despite `IO.pm`'s whole-file
    `io_boundary` exemption.
- **TC-3 (AC5, shell rule passes)**
  - **Given**:
    - spawns: `system('git',@a)`, `system("git",@a)`, `system { $p } @a`;
    - opens: `open($fh,'-|')`, `open(my $fh,'-|','git',@a)`;
    - words that are not calls: a spawn word in `"…"`, in `$shape='exec'`, in a `qw()`
      list, in `$h{exec}` and in `no warnings 'exec'`;
    - masking traps: `-s $f`, `y => 1`, `my ($s) = /\A(.*)\.md\z/`, `split /'/, $s`,
      `format => $x`;
    - the shell file `hook-stub`.
  - **When**: `validate`.
  - **Then**: no `no_shell_spawn` and no `unparsed`.
  - **And**: the real `PerlConventions.pm` and the real tree have no `no_shell_spawn`
    hit.
- **TC-4 (AC4, I/O rule fails, line numbers)**
  - **Given**: one fixture per seed:
    - every form in 303.1 AC7;
    - `follow => 1`, `pipe(`, `utf8::upgrade`/`downgrade`;
    - `IPC::Cmd`, `IO::Pipe`, `File::Temp->new`, `tempfile`;
    - a paren-less `open my $fh, '<', $f`;
    - one seed placed after a POD block;
    - one in a git-hook Perl file.
  - **When**: `validate`.
  - **Then**:
    - one `io_boundary` violation each, with the reported line equal to the seed's line,
      including the seed after POD;
    - the hook seed is reported exactly once.
- **TC-5 (AC4, I/O rule passes)**
  - **Given**:
    - names that are not I/O calls: `utf8::is_utf8`, `tempdir`/`newdir`, `->utf8(0)`,
      `CWF::IO`'s own function names;
    - D4's JSON route: `JSON::PP->new->decode($t)`,
      `JSON::PP->new->canonical->encode($h)`;
    - the word as data: `'open'` as a value, `die "cannot open $f"`, `@open`,
      `open => 1`, `$h{open}`.
  - **When**: `validate`.
  - **Then**: no `io_boundary`.
- **TC-6 (AC4/NFR4, exemptions)**
  - **Given**: a fixture table with:
    - an entry for one call, with a variant of that call in the same file;
    - an entry with `count => 2` and two identical calls;
    - an entry matching two calls when `count => 1`;
    - an entry matching nothing;
    - an entry keyed to a file that is not present.
  - **When**: `validate`.
  - **Then**:
    - the variant is an `io_boundary` violation;
    - the `count => 2` pair passes;
    - the over-match is `exemption_ambiguous`;
    - the last two are each `exemption_unused`.
- **TC-7 (AC7, fail closed)**
  - **Given**, under a scan root and under a hook root:
    - a `chmod 000` file;
    - a `chmod 000` directory;
    - a symlinked file;
    - a symlinked root.
  - **When**: `validate`.
  - **Then**:
    - each is one `unreadable` violation, the hook-root cases exactly once;
    - the old `hook_unreadable` assertions (:902, :942, :960) now pass on `unreadable`.
- **TC-8 (`unparsed`)**
  - **Given**: each of:
    - an unterminated string at EOF;
    - unbalanced brackets at EOF;
    - `<<~EOT`;
    - a statement-start `format STDOUT =`;
    - `m/(?{ system $x })/`;
    - a call whose text reaches EOF.
  - **When**: `validate`.
  - **Then**: an `unparsed` violation naming the file and line; never zero violations.
- **TC-9 (call extent)**
  - **Given**: an exempted call inside `if (open my $s, '>', \$r) {` followed by a raw
    `open` in the block.
  - **When**: `validate`.
  - **Then**: the exemption covers only the condition, and the raw `open` in the block is
    reported.
- **TC-10 (AC6, row 7 gone)**
  - **Given**: Step 3's commit.
  - **When**: grep `git_capture_interpolation` and `_find_git_captures`' row-7 tests.
  - **Then**:
    - only historical task files mention the name;
    - an interpolated `` `git log $x` `` seed is reported as `no_shell_spawn`.
- **TC-11 (AC3, settings merge)**
  - **Given**: settings files that are:
    - with no `env`;
    - `env` without `PERL5OPT`;
    - `PERL5OPT` `-CDSLA`;
    - `-CDSL`;
    - `-MFoo`;
    - a value holding `\x1b`.
  - **When**: `cwf-claude-settings-merge` (normal and dry run).
  - **Then**:
    - the first two come out byte-for-byte unchanged and silent;
    - `-CDSLA` is silent;
    - the others keep their value and print one review warning, the `\x1b` value in
      `display()`'s `\x{..}` form;
    - no run adds `PERL5OPT`;
    - the reported change count matches the actual changes.
- **TC-12 (FR3 code)**
  - **Given**: Step 5's commit.
  - **When**: grep for `check_perl5opt` and `CANONICAL_PERL5OPT`; run `t/common.t` and
    `t/install-bash-reinstall.t`.
  - **Then**:
    - no live reference;
    - `t/common.t` passes without the three removed subtests;
    - the reinstall test asserts that no `PERL5OPT` is merged.
- **TC-13 (AC1, perl.md)**
  - **Given**: Step 6's commit.
  - **When**: read `docs/conventions/perl.md`.
  - **Then**:
    - the I/O rule is stated once;
    - `init_script` is said to decode STDIN, STDOUT, STDERR and `@ARGV`;
    - the owner's module rule appears verbatim;
    - § Why keeps the shebang and `use utf8` reasons;
    - § Enforcement lists both rules and not row 7;
    - the Index Entry summary no longer names `PERL5OPT`.
- **TC-14 (AC2, grep)**
  - **Given**: Step 6's commit.
  - **When**: grep `-CDSLA` and `check_perl5opt` everywhere, and `PERL5OPT` outside
    `t/` shim loading, over `.cwf/`, `.claude/`, `docs/`, `scripts/`, `t/`,
    `INSTALL.md` and `README.md`.
  - **Then**: only lines that state why they stay, `.claude/settings.json`, and the
    `cwf-init` SKILL lines remain, the last pending FR7.
- **TC-15 (FR7, owner patch)**
  - **Given**: `cwf-init.patch` in scratch.
  - **When**: `git apply --check` on it.
  - **Then**:
    - it applies to `.claude/skills/cwf-init/SKILL.md`;
    - after the owner applies it, TC-14 shows no `cwf-init` hit.
- **TC-16 (`cwf-manage:703`)**
  - **Given**: Step 3's commit.
  - **When**: `t/cwf-manage-update.t` and any update test that runs the installer.
  - **Then**:
    - it passes, with the installer run directly;
    - a non-executable installer gives a `child_status` error that names the cause.

### Non-Functional Test Cases
- **NFR1 (AC8)**:
  - the `cwf-manage validate` median of five runs, using 303.1.2's `nfr1.pl` method;
  - baseline taken in d- Step 1, before any code change, then re-run in Step 8;
  - pass when the median grows ≤ 10%.
- **NFR2**: every violation in TC-1, TC-4 and TC-6 names the file, the line and the
  matched form, and its fix text says what to use instead.
- **NFR4**: TC-6.
- **NFR5**: TC-7 and TC-8.
- **Security**: TC-2, the shell forms in TC-1, and TC-11's `-MFoo`.

## Test Environment
### Setup Requirements
- Core Perl and `Test::More`; temp roots from `File::Temp::tempdir` (allowed in `t/`
  until 303.1.4).
- TC-7 needs a non-root user so `chmod 000` takes effect. Wrap each mode change in
  `CWFTest::Fixtures::mode_guard`.

### Automation
- `prove -rQ t/` and `cwf-manage validate` at every d- commit point.
- The full run, the NFR1 measurement and the TC-13/14/15 inspection happen in g-.

## Owner Decisions on d-'s Open Items
These settle d- § "Open for owner review". They are recorded here because b- and d-
have closed review rounds.
- **AC9 amended.** 303.1.4 is created from 303.1's branch after the owner ff-merges
  303.1.3. AC9 now reads: "303.1.4 and the D11 reordering are recorded in this task's j-
  as the first follow-up."
- **Size accepted.** If f-'s changeset is over the review cap, the owner reviews it by
  hand.

## Validation Criteria
- [ ] TC-1–TC-16 pass
- [ ] AC1–AC8 checked; AC9 as amended above
- [ ] NFR1 median within 10% of baseline
- [ ] `prove -rQ t/` and `cwf-manage validate` green

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered as planned; see j-retrospective.md.

## Lessons Learned
See j-retrospective.md § Key Learnings.
