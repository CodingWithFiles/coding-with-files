# Retire the PERL5OPT rule, enforce the IO boundary - Implementation Plan
**Task**: 303.1.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.3-retire-the-perl5opt-rule-enforce-the-io-boundary
- **Template Version**: 2.2
- **Review Anchor**: 7d5e23b4748079ca676f48a51544fed764e0efee
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Deliver b- FR1–FR8: two new `PerlConventions` rules (`io_boundary`, `no_shell_spawn`) on a
shared fail-closed walker, row 7 retired, and the `PERL5OPT` rule removed from code and
docs. Design: 303.1 c- D11, D13, A6; scope: 303.1 d- Step 3; sites: 303.1
`site-inventory.md` §1d and §10.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Validate/PerlConventions.pm`:
  - one fail-closed walker;
  - a masker that fails closed;
  - per-match rows;
  - rows `no_shell_spawn` and `io_boundary` with `%IO_BYTES_EXEMPT`;
  - one shared call-exemption lookup;
  - row 7 removed;
  - header map and fix messages reworded.
- `.cwf/lib/CWF/Common.pm` — `check_perl5opt` removed (sub, export, comment, POD); header
  line 5 reworded.
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge`:
  - `$CANONICAL_PERL5OPT` and the add-if-absent are removed;
  - the mismatch warning becomes a read-only check (owner, 2026-10-16, amending FR3/AC3
    after d- security-1). It says nothing when `env.PERL5OPT` is absent or exactly
    `-CDSLA`. For any other value it warns that CwF no longer sets `PERL5OPT` and the
    value should be reviewed, because a `-M`/`-I`/`-d` value loads code into every
    Perl run. It never adds or changes the value.
  - The warning prints the value through `display()`, which the script already
    imports from `CWF::IO` (:48, used at :160/:162), because the value comes from a
    repo file. There is no new escaper.
  - The empty `env` object that :697 creates goes, so a file with no `env` is left
    byte-for-byte unchanged.
  - `merge_env` no longer counts a change. f- checks that its caller's change count
    does not depend on it.
- `.cwf/scripts/cwf-manage:703` — `system('bash', $installer)` →
  `system { $installer } $installer`. `install.bash` is `100755` with a bash shebang in
  every commit (`git log --summary`), so it runs directly and FR5 needs no exemption.
  - A temp dir mounted `noexec` now fails this exec where `bash $installer` worked.
    Targets that ship `cwf-apply-artefacts` already exec from the same clone at
    :429/:640, so they fail earlier with "nothing was changed".
  - For older targets, f- confirms that :705's `child_status` error names the cause.
- `docs/conventions/perl.md`:
  - Index Entry summary;
  - "Runtime I/O flags" replaced by the I/O rule and the owner's module rule;
  - the `-CDSLA`/`A` paragraph (~l.160) replaced by what `init_script` decodes;
  - § Why keeps only the shebang and `use utf8` reasons;
  - "Capturing git" no longer cites row 7;
  - § Enforcement lists both rules and drops row 7.

### Supporting Changes
- **Docs (FR2):**
  - `docs/conventions/git-path-output.md:28,80`;
  - `INSTALL.md` § 3 (l.352–382) and l.519;
  - `.cwf/docs/skills/security-review.md:659`;
  - `.cwf/docs/reference/cwf-markdown-reader.md:88`;
  - `.cwf/docs/skills/alignment-review.md` § Reason codes: add the four codes
    `alignment-resolve` already emits, spelled out in the table's own format:
    - `source-name-invalid-utf8` (:226), marked *(dropped)*;
    - one row for `summary-invalid-utf8` / `applies-when-invalid-utf8` (:428; the
      only fields `normalise` is called with, :299–300);
    - `applies-to-invalid-utf8` (:456), added to the kept-unfiltered `applies-to-*`
      row at :139.
- **Comments (FR2):**
  - `MarkdownParser.pm:760`;
  - `context-inheritance-v2.1:223`;
  - `cwf-markdown-reader:22`;
  - `plan-round-resolve:1112`;
  - `scripts/install.bash:346`.
- **Tests:**
  - `t/validate-perl-conventions.t`, each change in the commit that needs it:
    - **Step 2:**
      - the three `field eq 'hook_unreadable'` filters (:902, :942, :960) move to
        `unreadable`. The zero-hit checks at :959–961 and `$r4` would otherwise pass
        vacuously;
      - a check that every reported field is one the module emits;
      - AC7;
    - **Step 3:**
      - AC5. The list-form `'-|', 'git'` fixtures pass `no_shell_spawn`;
      - TC-U3 :133, TC-U4 :148, TC-U3c :247, TC-U3b :263, TC-U7 :285, TC-U9 :305 and
        TC-U10 :319 use `qx{git …}` fixtures, which now trip `no_shell_spawn`. Their
        assertions filter by field. TC-U7's fixture is grandfathered, but
        `@GRANDFATHERED` applies to `git_z` only (`_check_file` :710); the new rows
        ignore it;
    - **Step 4:**
      - TC-U4b/U4c (:159, :174 assert `== 0`) and TC-U4d (`== 1`) filter by field,
        because their raw `open` now trips `io_boundary`;
      - other fixtures tripping `io_boundary` filter likewise;
      - AC4;
  - `t/capture-git-migration.t`: drop the row-7 cases (FR6);
  - `t/common.t`: drop the `check_perl5opt` import and its three subtests;
  - `t/cwf-claude-settings-merge.t` (Step 5):
    - TC-U7/U8/U9/U11/U12, the dry-run warning case and (b) at :706 assert: no add, and
      an existing value left as found;
    - silent for an absent value and for exactly `-CDSLA`. With no `env`, the file
      comes out unchanged;
    - a review warning for any other value (`-CDSL`, `-MFoo`), and one for a value
      holding a control character, shown in `display()`'s `\x{..}` form;
  - `t/install-bash-reinstall.t`: no `PERL5OPT` asserted after a merge;
  - `t/backlog-manager-argv-utf8.t`: premise moves from `PERL5OPT` to `init_script`;
  - the other §10b `t/` comment lines are reworded. Shim-loading `PERL5OPT` lines stay
    (FR2).
- **Hashes:** `.cwf/security/script-hashes.json`. Every hashed file above is recorded
  (checked against the manifest): `PerlConventions.pm`, `Common.pm`, `MarkdownParser.pm`,
  `cwf-manage`, `cwf-claude-settings-merge`, `context-inheritance-v2.1`,
  `cwf-markdown-reader`, `plan-round-resolve`, `security-review.md`,
  `cwf-markdown-reader.md` and `alignment-review.md`. Any file Step 4 converts is checked
  the same way.
- **Owner step (FR7):** `.claude/skills/cwf-init/SKILL.md` l.81, 132–133, 186, delivered
  as a patch in scratch.

- **Deletes**: check_perl5opt, $CANONICAL_PERL5OPT, _hook_unreadable, _git_z_exempt, git_capture_interpolation, hook_unreadable

## Implementation Steps
Each step below that changes code ends at a commit point. A commit point:
- refreshes the `sha256` of every hashed file it changed;
- runs `prove -rQ t/` and `cwf-manage validate`, both green;
- is then committed.

Steps 3 and 4 commit only once their tree hits are triaged to zero. FR6 holds because
row 7 leaves in Step 3's commit, the same commit that adds FR5.

### Step 1: Baseline (NFR1)
- [ ] Copy 303.1.2's `nfr1.pl` to this task's scratch, keeping only the
      `cwf-manage validate` row. Run it before any code change: HEAD's code is
      `3f12b997`'s, because only plan files changed since then. Record the median.

### Step 2: Scanner infrastructure (NFR3, NFR5) — commit point
- [ ] **Scanned text.** The new rows read one text, `$scan`, made in three stages.
      Every stage keeps both length and newlines, so an offset in `$scan` is the same
      offset in the raw source, and a line number is `1 +` the newlines before it.
  - [ ] **POD and data sections.** One helper, `_blank_pod_and_data`, replaces POD
        blocks, POD running to EOF, and everything after `__END__`/`__DATA__` with
        spaces, keeping `"\n"`. `_hook_code` calls it in place of its own two `s///`
        lines. The trap-line match is `^…$`, so it is unaffected. The trap check does
        not use the masker, which would blank the `'once'` in `$HOOK_TRAP_LINE`.
  - [ ] **The masker.** `_mask_literals` is one left-to-right pass.
    - **Blanked to spaces, keeping `"\n"`:**
      - comments: `#` to end of line, outside any literal, which covers trailing
        comments. `$` followed by one punctuation character (`$#`, `$/`, `$'`, `$"`,
        `` $` ``, `$(`, `$)`, `$;`) is one token, so its second character never
        opens a comment or a literal;
      - the contents of `'…'`, `"…"`, `q()`, `qq()` and `qw()` (any delimiter);
      - non-command heredoc bodies;
      - regex literals: `m`, `qr`, `s`, `tr`/`y`, and `/…/` wherever the token before
        the `/` is not a term (a variable, number, closing bracket, or an identifier
        that is not a Perl keyword or named operator). After a keyword or named
        operator (`split`, `grep`, `map`, `return`, `if`, `unless`, `and`, `or`,
        `not`, `x`, …), a `/` starts a regex. That decides between regex and
        division by position, not by a list of introducers.
    - **Left unblanked, because they run:**
      - backticks, `qx` with any delimiter, and a heredoc with a backtick terminator;
      - the contents of `@{[ … ]}` and `${\ … }` inside an interpolating literal,
        heredoc, regex pattern, or `s///` replacement;
      - the replacement part of an `s///` whose flags include `e`.
    - **Not read as quote operators:** `q`, `qq`, `qw`, `qx`, `m`, `s`, `y` or `tr`
      after a sigil, `->`, `{` with a `}` following it, before `=>`, or as a `-X`
      file test (`-s $f`).
    - **Fails closed (owner, 2026-10-16).** Each of these is reported as `unparsed`
      (file and line), never a pass:
      - a literal, regex or heredoc still open at EOF;
      - bracket depth not zero at EOF;
      - a heredoc form it does not handle (`<<~`, `<< "X"` with a space, two heredocs
        on one line);
      - `(?{` or `(??{` in any regex literal; the tree has these only in comments;
      - a statement-start `format NAME =`, with the same sigil, `->` and `=>`
        guards, so `format => $x` is not one.

      An `unparsed` hit is fixed in the masker, never exempted.
  - [ ] **Existing rows unchanged.** They keep reading `_strip_pod_and_comments`'
        output, and the existing `_strip_pod_and_comments` callers are untouched.
- [ ] **One walker.** Add `_walk($git_root, $cb, \@violations)` over `@IO_ROOTS` alone:
      `('.cwf/lib', '.cwf/scripts', '.cwf/templates/install/githooks')`.
      - **Roots.** `@SCAN_ROOTS` and `@HOOK_ROOTS` both sit inside `@IO_ROOTS`
        (`.cwf/lib` holds only `CWF/`), so each file is visited once by construction.
        A load-time `die` asserts every scan and hook root lies under an IO root.
      - **Which checks run.** A path-prefix test picks the checks per file:
        - `_check_file`'s existing checks (strict, warnings, utf8, POD, shebang,
          `git_z`, the existing rows) only under `@SCAN_ROOTS`, as today;
        - the hook trap only under `@HOOK_ROOTS`;
        - the two new rows everywhere.
      - **Fail closed.** It extends the Task 289.5 hook walk: an `lstat` check on each
        root, and the consumed `Can't opendir` warning. Unreadable files and
        directories, and symlinked roots or files, are each one violation with field
        `unreadable`, whose message names no rule. This replaces `_hook_unreadable`
        and the `hook_unreadable` field.
      - `_check_file` no longer returns silently on a read failure.
- [ ] **Per-match rows.** A row may carry `find => sub { ($scan) }`, which returns
      `[offset, call text]` pairs. It may also carry `exempt_calls => \%table`,
      omitted when the row has no exemption set.
      - **Call text.** For an in-argument match (`follow => 1`) it is the enclosing
        call, from that call's callee. Otherwise it runs from the keyword. Either
        way it ends at the first `;` at bracket depth 0,
        or to the first closer that takes the depth below 0, whichever comes first,
        counted in `$scan`. Reaching EOF first is `unparsed`. The text is read at the
        same offsets from a copy of the source with only comments blanked, so a
        comment inside the arguments cannot pose as an argument.
      - **Output.** `_check_file` emits one violation per pair, with `actual` set to
        `"line N: " . _summarise($text)`.
      - **Exemptions.** One shared `_call_exempt(\%table, $rel, $text)` replaces
        `_git_z_exempt` and serves both `git_z` and `io_boundary`.
      - **Entry shape.** An entry is `{ call => qr/…/, sub => NAME, count => N }` plus
        its reason comment. `sub` is the enclosing named sub. `count` defaults to 1 and
        lets textually identical calls be exempted on purpose, e.g.
        `cwf-apply-artefacts`' two `bytes_or_die($path, follow => 1)` at :1239/:1251.
      - **Entries that match the wrong number of calls.** `_call_exempt` reports:
        - an entry matching more than `count` calls (`exemption_ambiguous`, NFR4);
        - an entry matching fewer (`exemption_unused`);
        - after the walk, any table key whose file was never visited
          (`exemption_unused`).

        A stale entry cannot wait to exempt a new call. No `t/` entries are seeded
        while `t/` is not walked.

### Step 3: `no_shell_spawn`, retire row 7 (FR5, FR6) — commit point
- [ ] **The row.** It covers every file the walker visits that is Perl by the
      `_check_file` test, and has no `exempt_calls`.
- [ ] **Candidates**, found in `$scan` with the guards (not after a sigil, `->` or
      `{…}`, not before `=>`):
      - `system` and `exec`, with or without parens;
      - backticks, `qx`, `readpipe`, and a backtick heredoc;
      - every `open`;
      - `IPC::Open2`/`IPC::Open3`, `open2`/`open3`, `IPC::Cmd` and `IO::Pipe`.
- [ ] **Shape**, read at the same offset from the comment-blanked copy:
      - **`system`/`exec`, `open2`/`open3`, `IPC::Cmd` and `IO::Pipe`.** These pass:
        - the block form, unless its target is a literal that names a shell;
        - a first list element that is a one-word literal (`[\w./+-]+`,
          single-quoted, or double-quoted with no `$`/`@`) whose basename names no
          shell (`sh`, `bash`, `dash`, `zsh`, `ksh`, `csh`, `tcsh`, `fish`, `env`),
          so `'/bin/sh'` and `'/usr/bin/env'` fail. "Literal" in the `open` rules
          below means exactly this.

        For `open2`/`open3` the command list is the one after the handle arguments.
        The block form applies to `system`/`exec` only. Anything else fails.
      - **`open`.** A 2-argument `open` passes only when its second argument is a
        literal with no `|`, or exactly `'-|'`/`'|-'` (the no-command fork, as at
        `IO.pm:594`). Otherwise it fails. A 3-or-more-argument `open` fails if its mode is not a literal.
        A pipe mode (`'-|'`/`'|-'`) followed by a command list is judged by the
        `system` list rule: its first operand must be a one-word, non-shell literal,
        as in `open($fh, '-|', 'git', @a)`. The no-command fork (no further operand)
        passes, and so does any literal-mode non-pipe open.
      - **Backticks, `qx`, `readpipe` and a backtick heredoc** always fail.
- [ ] **Row 7.** Delete it (pattern, comment and header-map line), its tests in
      `t/validate-perl-conventions.t`, and its tests in `t/capture-git-migration.t`.
- [ ] **Conversion.** Convert `cwf-manage:703`.
- [ ] **Run.** Run the row over the tree: the only expected hit is :703 before the
      conversion. Any other hit is converted or raised, never exempted.
- [ ] **Tests (AC5).**
      - Every AC5 fail and pass seed, each also placed inside a `package CWF::IO`
        fixture where AC5 says so.
      - Must-fail seeds:
        - `"@{[ `id` ]}"` and `s/x/system($c)/e`;
        - a raw `system $x` on the line after `foo(); # don't`, and on the line after
          `for (0 .. $#a) {`;
        - `m/(?{ system $x })/` (`unparsed`) and `s/x/@{[ `id` ]}/`;
        - a raw `system $x` after `next if /'/;` and after `local $/;`;
        - `system('/bin/sh', '-c', $s)` and `system('/usr/bin/env', 'sh')`;
        - `open($fh, "$x")`, `open($fh, "$m", @cmd)`,
          `open($fh, $x)`, `open($fh, $mode, @cmd)`, `open3($w, $r, $e, "cmd $x")`,
          `IPC::Cmd::run(command => "cmd $x")` and `IO::Pipe->new->reader("cmd $x")`,
          each also inside a `package CWF::IO` fixture.
      - Must-pass seeds: `-s $f`, `y => 1`, `my ($s) = /\A(.*)\.md\z/`,
        `open(my $fh, '-|')`, `format => $x`, `split /'/, $s`, and a call inside
        `if (...) {` whose text must stop at the closer.
      - `unparsed` seeds: unbalanced brackets at EOF, `<<~EOT`, and a `format`.
      - A self-scan of the real `PerlConventions.pm`.

### Step 4: `io_boundary` (FR4) — commit point
- [ ] **The row.** It covers the same files, with `.cwf/lib/CWF/IO.pm` exempted whole
      (D11). Its `find` (on `$scan`, with the same guards) matches:
      - `open`, `sysopen`, `sysread`, `syswrite`, `binmode`, `pipe(`;
      - `IO::File`, `IPC::Open2`/`IPC::Open3`, `IPC::Cmd`, `IO::Pipe`;
      - `File::Temp->new` and `tempfile`, but not `tempdir`/`newdir` (303.1 c- :269);
      - `Encode::`, `utf8::encode`/`decode`/`upgrade`/`downgrade`;
      - `decode_json`/`encode_json`, `->utf8` other than `->utf8(0)`;
      - `follow => 1`.
- [ ] **`%IO_BYTES_EXEMPT`.** This is the design's name (D11, §1d). It is shaped like
      `%GIT_Z_CALL_EXEMPT`: a file maps to a list of complete-call regexes, each with
      a reason comment. It is seeded from §1d. Entries outside `t/`:
      - `TaskStack.pm` and `cwf-manage`: the lock `sysopen`s;
      - `PerlConventions.pm`: the in-memory `open '>', \$report`;
      - `.cwf/lib/CWF/Validate/Security.pm` `_sha256`: `follow => 1`;
      - `cwf-manage` `_apply_recorded_perms` (:1558) and
        `compute_install_manifest_sha` (:409): `follow => 1`, the same digest-of-target
        reason;
      - `cwf-markdown-reader` `read_file`: `follow => 1`;
      - `alignment-resolve:254` `read_bytes($s->{path}, follow => 1)`: an installed
        convention or abstraction doc may be a link, and its target is the text read.
        This is the same reason as `cwf-markdown-reader`, decided here so triage does
        not stall on it;
      - `cwf-apply-artefacts` `bytes_or_die`: `follow => 1`, `count => 2` (:1239,
        :1251);
      - `cwf-claude-settings-merge`: the Latin-1 JSON round trip;
      - `tool-check-seed` `atomic_write`: the exclusive branch;
      - `cwf-git-hook-dispatch` `run_part`: D1 has no way to feed a child's stdin
        (N1); taken only if the run confirms the site is still raw.
- [ ] **Triage.** Run the row over the tree and settle every hit. Each hit is:
      - in the list above;
      - converted to `CWF::IO`; or
      - a false positive, fixed in the masker or the guards.

      Any hit that fits none of these is raised to the owner, not exempted. f- records
      the final list.
- [ ] **Tests (AC4).** Every AC4 fail and pass seed, including:
      - a seed after a POD block, checking the reported line;
      - a variant of an exempted call in the same file;
      - an over-matching exemption entry, and an entry that matches nothing;
      - a hook-root seed, checked to report exactly once;
      - an unterminated literal at EOF, which must be `unparsed`.

### Step 5: Retire `PERL5OPT` in code (FR3, as amended) — commit point
- [ ] `Common.pm`: delete `check_perl5opt` (:17, :50–67, POD :1678–1695) and reword :5.
- [ ] `cwf-claude-settings-merge`: remove the canonical value and the add; replace the
      warning with the read-only check above; reword the usage text and comments.
- [ ] `PerlConventions.pm`: reword the header map (:17–26), the `use_utf8` and shebang
      fix messages (:653, :706) and the shebang comment (:697–701).
- [ ] Update the Step 5 tests named under Supporting Changes (`t/common.t`,
      `t/cwf-claude-settings-merge.t`, `t/install-bash-reinstall.t`).

### Step 6: Docs and comments (FR1, FR2) — commit point
- [ ] Make the `perl.md` edits listed under Primary Changes.
- [ ] Make the Supporting Changes doc and comment edits.
- [ ] Run the AC2 grep. Every remaining hit either states why it stays or is
      `.claude/settings.json`; the `cwf-init` hit stays until the owner applies FR7.

### Step 7: Owner patch (FR7)
- [ ] Write the edited `SKILL.md` copy to scratch.
- [ ] Make the patch with
      `diff -u --label a/.claude/skills/cwf-init/SKILL.md --label b/.claude/skills/cwf-init/SKILL.md`
      → `<scratch>/task-303.1.3/cwf-init.patch`.
- [ ] Check that it applies with `git apply --check`.
- [ ] f- records two commands for the owner: `! cat <patch>` to show it and
      `! git apply <patch>` to apply it. Running the apply command is the owner's
      authorisation.

### Step 8: Validation
- [ ] Run `cwf-manage fix-security` if a permission drifts.
- [ ] `prove -rQ t/` and `cwf-manage validate` must be green.
- [ ] Re-run Step 1's measurement: the median grows ≤ 10% (AC8).

## Code Changes
### Before
```perl
# cwf-manage:703
system('bash', $installer);   # cwd = $git_root (install.bash uses bare git)

# @SOURCE_RULES row: one regex per file, file-keyed exemption, no line
{ field => ..., pattern => qr/.../, exempt => sub { ... }, ... }
```

### After
```perl
# cwf-manage:703 — no shell name, no -c; install.bash runs by its own shebang
system { $installer } $installer;

# per-match row: masked text finds the call, raw text judges its shape
{ field => 'no_shell_spawn', find => \&_find_shell_spawns, ... }
{ field => 'io_boundary', find => \&_find_raw_io,
  exempt_calls => \%IO_BYTES_EXEMPT, ... }
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Open for owner review
- **FR8/AC9: where 303.1.4 is created.** `/cwf-new-subtask` branches from the current
  HEAD and needs 303.1 on top of the task stack. Creating 303.1.4 from 303.1.3's branch
  would base it on unmerged work. Proposal: create it from 303.1's branch after the
  owner ff-merges 303.1.3, and note the D11 reordering in 303.1's f- at that point.
  That puts AC9 after 303.1.3's j-, so AC9 would be reworded to "recorded in this
  task's j- as the first follow-up".
- **Size.** Steps 2–4 change `PerlConventions.pm` substantially, and Steps 5–6 touch
  ~25 files. The f- changeset may exceed the review cap, as 303.1.2's did.
- **Owner decisions, 2026-10-16.**
  - FR3/AC3 amended: keep a read-only `PERL5OPT` review warning (d- security-1).
  - The masker fails closed on anything it cannot parse.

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

Run key: `09866256b6f8-1792142720`

### Improvements Review

**State**: findings

Summary: the planned control-character escaping of the PERL5OPT review warning should call the display() helper the settings-merge script already imports, not add a new escaper

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.3-chore-retire-the-perl5opt-rule-enforce-the-io-boundary/plan-reviews/implementation/09866256b6f8-1792142720/improvements.md`

### Misalignment Review

**State**: findings

Summary: the settings-merge PERL5OPT warning plans its own control-character escaping where CWF::Common::printable already exists for echoing config-derived values safely

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.3-chore-retire-the-perl5opt-rule-enforce-the-io-boundary/plan-reviews/implementation/09866256b6f8-1792142720/misalignment.md`

### Robustness Review

**State**: findings

Summary: the shell-spawn rule fails CWF::IO's own command-less fork open; seven existing qx-based convention tests break at the shell-spawn step; identical follow=>1 calls cannot be exempted one at a time; regexes after keywords such as split or if are misread silently with no fail-closed signal

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.3-chore-retire-the-perl5opt-rule-enforce-the-io-boundary/plan-reviews/implementation/09866256b6f8-1792142720/robustness.md`

### Security Review

**State**: findings

Summary: the masker blanks regex code blocks and interpolation blocks inside regexes, so code that runs there is hidden from the shell-spawn rule; open's literal-mode test accepts quoted variables such as "$spec", reopening the variable-spec shell-spawn gap inside the exempt IO module

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.3-chore-retire-the-perl5opt-rule-enforce-the-io-boundary/plan-reviews/implementation/09866256b6f8-1792142720/security.md`

### Best-Practice Review

**State**: no findings

Summary: the shell-spawn rule now fails two-argument and variable-mode opens and IPC spawns, and the new unused-exemption check and fail-closed masker match the Perl guidance; the masker's rejected forms do not occur in today's Perl code

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered as planned; see j-retrospective.md.

## Lessons Learned
See j-retrospective.md § Key Learnings.

## Review: Owner Choice (Waived)

**State**: waived

Round 3 fixes are Perl-lexing edge cases prose cannot settle; f- tree triage, fail-closed unparsed reports, AC seeds and the f- exec review of the real code cover them.

```text
round 09866256b6f8-1792142720 digest-of-round 66ef0d42fcc7
superseded re-review
digest 8c77bc17a9cf
```
