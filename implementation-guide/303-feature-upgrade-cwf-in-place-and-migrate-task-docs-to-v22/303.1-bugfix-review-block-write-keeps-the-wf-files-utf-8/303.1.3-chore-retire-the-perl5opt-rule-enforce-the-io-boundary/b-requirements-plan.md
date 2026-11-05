# Retire the PERL5OPT rule, enforce the IO boundary - Requirements
**Task**: 303.1.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.3-retire-the-perl5opt-rule-enforce-the-io-boundary
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
State the `CWF::IO` rule once and remove the `PERL5OPT` rule it replaces (303.1 FR12),
and make `cwf-manage validate` refuse a new site that bypasses `CWF::IO` or reopens a
shell path (303.1 FR11). Scope: 303.1 d- Step 3; design: 303.1 c- D11, D13, A1, A4, A6.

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
### Core Features
- **FR1 (rule stated once)**: `docs/conventions/perl.md` states the I/O rule in one
  place: every read, write and spawn goes through `CWF::IO`, and a script calls
  `init_script`, which decodes STDIN, STDOUT, STDERR and `@ARGV`. It replaces the
  "Runtime I/O flags" rule and the `PERL5OPT` reasoning in § Why. § Why keeps the
  reasons for the no-`-C`-shebang rule and unconditional `use utf8;`, reworded so they
  no longer argue from `PERL5OPT`. It states the module rule in the owner's words:
  "internal libraries / modules are allowed, perl core modules are allowed, cpan /
  external modules are not". The same file's `## Index Entry` summary, "Capturing git"
  bullet and § Enforcement match: Enforcement lists both new rules and drops row 7.
- **FR2 (old rule out of the docs)**: the `design-alignment.md` §3 audit, applied to the
  retired rule. No shipped doc, skill, convention or code comment tells a reader to
  rely on `PERL5OPT`/`-CDSLA`: `docs/conventions/git-path-output.md`, `INSTALL.md` § 3
  and its troubleshooting line, the `cwf-init` skill,
  `.cwf/docs/skills/security-review.md`, `.cwf/docs/reference/cwf-markdown-reader.md`,
  and the comments, POD and messages in `.cwf/`, `scripts/` and `t/` that argue from
  it. A mention that stays (e.g. a test that sets `PERL5OPT` to prove it no longer
  matters) states why. A `t/` line that sets `PERL5OPT` only to load a `-M` shim does
  not rely on the rule and stays as it is. Separately, per 303.1 D13/A6,
  `.cwf/docs/skills/alignment-review.md`'s four `*-invalid-utf8` reason codes and its
  `applies-to-invalid-utf8` fail-open entry describe the A6 behaviour.
- **FR3 (old rule out of the code)**: `CWF::Common::check_perl5opt` (sub, export, POD,
  tests) is deleted; `cwf-claude-settings-merge` no longer adds `env.PERL5OPT` nor warns
  about its value; an existing `env.PERL5OPT` in a user's settings is left untouched.
  `PerlConventions`' header map and fix messages stop recommending `PERL5OPT`; the
  shebang rule itself stays.
- **FR4 (I/O boundary check)**: a `PerlConventions` rule fails `cwf-manage validate` on
  any I/O primitive or explicit encode/decode outside `CWF::IO` and a named exemption
  set, in `.cwf/lib`, `.cwf/scripts` and the installed git-hook Perl (`@HOOK_ROOTS`).
  Each exemption names one file, the complete call text and a reason, as
  `%GIT_Z_CALL_EXEMPT` does (303.1 FR11, D11). The rule has its own roots, not the
  shared `@SCAN_ROOTS`, so no existing row widens. The encode/decode forms it flags are
  `Encode::` calls, `utf8::upgrade`/`downgrade`, `decode_json`/`encode_json` and
  `->utf8`. It does not flag D4's JSON route, `JSON::PP->new->decode`/`->encode`
  without `->utf8`.
- **FR5 (shell-spawn check)**: a second rule fails validate on any shell-interpreting
  spawn in the same roots, `CWF::IO` included, with no exemption set. It passes only
  the shell-free shapes:
  - the block form, unless its target is a literal that names a shell;
  - a list whose first element is a one-word non-interpolating literal that names no
    shell (`sh`, `bash`, `dash`, `zsh`, …);
  - a no-command fork open (`open($fh, '-|')`, `'|-'`).

  A double-quoted literal with no `$` or `@` counts as non-interpolating. It matches
  spawns with or without parentheses. `PerlConventions.pm` passes it, and FR4, without
  exempting itself. `t/` is outside it (owner, D11).
- **Both rules**:
  - read a file as Perl by the existing test in `_check_file`: a perl shebang or a
    `package CWF::` line;
  - match a call, not a word. A word is not matched inside `'…'`, `"…"`, `q()`,
    `qq()`, a `qw()` list, a non-command heredoc body, a `$`/`@`/`%` name, a bareword
    before `=>` or in a `{…}` hash subscript, or `no warnings '…'`. A quote-like
    operator that spawns (backticks, `qx` with any delimiter, a heredoc with a
    backtick terminator) is a call, never a string;
  - check each file once, with roots deduplicated (`.cwf/scripts/hooks` is under both
    `.cwf/scripts` and `@HOOK_ROOTS`).
- **FR6 (row 7 retired)**: `git_capture_interpolation` is removed with its tests
  (`t/validate-perl-conventions.t`, `t/capture-git-migration.t`) and header-map line
  in the same commit that adds FR5, since FR5 covers it.
- **FR7 (owner step)**: the `cwf-init` skill edit, which the agent cannot write, is a
  patch file in scratch. The owner gets two short commands: one shows the diff and one
  applies it. Running the apply command is the owner's authorisation.
- **FR8 (`t/` deferred; owner, 2026-10-16)**: `t/` is outside FR4 in this task. That
  covers the `.t` files and the `t/lib` modules (`CWFTest::*`, `CWFTestShim::*`),
  which `_check_file` skips today. Subtask 303.1.4 converts them to `CWF::IO`, then
  adds `t` to FR4's roots. D11's coverage stands; only its order changes. Before this
  task closes, 303.1.4 exists and 303.1's plan records the reordering against D11.

### User Stories
- **As a** CwF maintainer **I want** validate to reject a new raw `open` or shell spawn
  **so that** the boundary 303.1.2 built does not erode.
- **As a** CwF user **I want** install docs that match what CwF does **so that** I am
  not told to set an environment variable that no longer matters.

## Non-Functional Requirements
### Performance (NFR1)
- `cwf-manage validate` median wall time grows by no more than 10% over baseline
  `3f12b997`, measured as in 303.1.2: the median of five runs of each.

### Usability (NFR2)
- An FR4 or FR5 failure names the file, the line and the matched form, and says what to
  use instead (`CWF::IO`, or the list/block spawn form).

### Maintainability (NFR3)
- The rules extend the `@SOURCE_RULES` row shape to report per match: the line
  number, which stays correct after `_strip_pod_and_comments`, and the matched call
  text.

### Security (NFR4)
- No exemption admits a shell-interpreting form. An exemption matches one complete
  call in one file, never a whole file or directory.

### Reliability (NFR5)
- The scanner reports these as a violation, never a pass, for every row:
  - a file it cannot read;
  - a directory it cannot read;
  - a symlinked root or file under a scan root.
- One walker, shared by every root set, does this. It extends Task 289.5's fail-closed
  hook walk and emits a row-neutral violation. So a symlinked file under a hook root,
  which the hook walk skips today, also becomes a violation.

## Constraints
- Core Perl only; every commit green (`prove -rQ t/`, `cwf-manage validate`); hashes
  refreshed in the commit that changes each hashed file.
- `.claude/skills/` and `.claude/settings.json` are write-denied to the agent; the
  project's own `env.PERL5OPT` stays (D13; removal on upgrade is parent 303's call).
- The rules are regex heuristics: a string `eval` is a review matter (D11).

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: retire a rule, enforce
      its replacement
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? Docs could; too small to split

No signals; no decomposition.

## Acceptance Criteria
- [ ] AC1: `perl.md` states the I/O rule, what `init_script` decodes, and the owner's
      module rule once; § Why still gives the shebang and `use utf8` reasons;
      § Enforcement lists both new rules and not row 7 (FR1)
- [ ] AC2: a grep for `-CDSLA` and `check_perl5opt` everywhere, and for `PERL5OPT`
      outside `t/` shim loading, over `.cwf/`, `.claude/`, `docs/`, `scripts/`, `t/`,
      `INSTALL.md` and `README.md` returns only lines that state why they stay, plus
      `.claude/settings.json`; the `cwf-init` hit clears once the owner applies FR7
      (FR2, FR3, FR7)
- [ ] AC3: `cwf-claude-settings-merge` on settings with no `env.PERL5OPT` adds none, and on
      settings with a differing value leaves it and prints no warning about it (FR3)
- [ ] AC4: validate passes the tree. Each seeded bypass fails it, and the reported line
      equals the seed's line, including a seed placed after a POD block. Seeds:
      - every form in 303.1 AC7: plain/2-arg `open`, `>>`, pipe open,
        backticks/`qx`/`readpipe`, `sysopen`/`sysread`/`syswrite`, `binmode` in a
        module, `IO::File->new`, `IPC::Open2/3`, `File::Temp`, an `encode`/`decode`
        call, `decode_json`/`encode_json`, `->utf8`;
      - `follow => 1`, `pipe(`, `utf8::upgrade`/`utf8::downgrade`;
      - a paren-less `open my $fh, '<', $f`;
      - a seed in a git-hook Perl file;
      - a variant of an exempted call, placed in the same file as that exemption.

      These must pass: `utf8::is_utf8`, `tempdir`/`newdir`, `->utf8(0)`,
      `JSON::PP->new->decode($text)`, `JSON::PP->new->canonical->encode($h)`, `'open'`
      as a value, `die "cannot open $f"`, `@open`, `open => 1`, `$h{open}`, and
      `CWF::IO`'s own function names.
      The git-hook seed yields exactly one violation (FR4, NFR2, NFR3, NFR4)
- [ ] AC5: these fail validate:
      - `system($x)`, `system $x`, `exec(@cmd)`, `exec("$d/prog", @ARGV)`,
        `exec "$d/prog", @ARGV`, `system('a|b', @x)`, `system('sh', '-c', $s)`,
        `system { 'sh' } 'sh', '-c', $s`, `qx{…}`, `qx'…'`, a backtick-terminated
        heredoc;
      - in `CWF::IO`: a backtick, `qx`, `qx{…}`, `readpipe`, a backtick-terminated
        heredoc, a 2-arg pipe open, and a 3-arg pipe open with a single command string.

      These pass: `system('git', @a)`, `system("git", @a)`, `system { $p } @a`,
      `open($fh, '-|')`, a spawn word in a double-quoted string, in a single-quoted
      value (`$shape = 'exec'`), in a `qw()` list, in `$h{exec}` and in
      `no warnings 'exec'`, the shell
      file `hook-stub`, and `PerlConventions.pm` itself (FR5)
- [ ] AC6: row 7, its tests and its header-map line are gone, in the commit that adds
      FR5 (FR6)
- [ ] AC7: each is a violation, under any root set including the hook roots: an
      unreadable regular file, an unreadable directory, and a symlink; a hook-root case
      yields exactly one violation (NFR5)
- [ ] AC8: validate's median time grows ≤ 10% over `3f12b997` (NFR1); `prove -rQ t/` and
      validate pass
- [ ] AC9: before j-, subtask 303.1.4 exists and 303.1's plan notes the `t/` reordering
      against D11 (FR8)

## Review: requirements

Run key: `563b3a8a1b16-1792139268`

### Improvements Review

**State**: no findings

Summary: round-3 fixes need a string-blanking pass because tighter patterns alone would still flag error-message text like "cannot open $f"; merging the overlapping scanner walks into one is less code than keeping two

### Misalignment Review

**State**: no findings

Summary: round-4 fixes align with existing code: no string-masking helper exists to reuse, and deduplicating roots matches the real overlap at the hooks directory and the single shared walker already required

### Robustness Review

**State**: findings

Summary: the call-not-word exclusions omit fat-comma keys and bareword hash subscripts (two in-tree sites, open => and $h{open}, would fail validate), and "any quote form" literally exempts backticks and qx

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.3-chore-retire-the-perl5opt-rule-enforce-the-io-boundary/plan-reviews/requirements/563b3a8a1b16-1792139268/robustness.md`

### Security Review

**State**: findings

Summary: the new rule that strings and heredoc bodies are not matched can let a backtick-terminated command heredoc or qx with a non-slash delimiter through the shell-spawn check; neither is a must-fail seed

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.3-chore-retire-the-perl5opt-rule-enforce-the-io-boundary/plan-reviews/requirements/563b3a8a1b16-1792139268/security.md`

### Best-Practice Review

**State**: no findings

Summary: string, variable and qw exclusions plus deduplicated roots cut false positives, as the Perl static-analysis guidance on noise asks; one-call exemptions with reasons and shell-free spawn forms stay consistent with the Perl I/O guidance

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered as planned; see j-retrospective.md.

## Lessons Learned
See j-retrospective.md § Key Learnings.

## Review: Owner Choice (Waived)

**State**: waived

Round 4 fixes are regex-heuristic precision edge cases; AC4/AC5 seed tests pin them at g-, and f-/g- changeset reviews see the implementation.

```text
round 563b3a8a1b16-1792139268 digest-of-round df7d6f2f8fb2
superseded re-review
digest 07052ed3e3f4
```
