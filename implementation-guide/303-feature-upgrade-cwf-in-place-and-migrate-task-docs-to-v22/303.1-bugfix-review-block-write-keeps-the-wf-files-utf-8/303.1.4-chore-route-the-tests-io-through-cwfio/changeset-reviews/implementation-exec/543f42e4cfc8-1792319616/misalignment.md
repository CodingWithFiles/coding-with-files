<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 303.1.4
     Window start: 543f42e4cfc80d8bb1e85b323929f3c88c946f69   Run key: 543f42e4cfc8-1792319616
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Misalignment review: 303.1.4 implementation-exec, fix-round changeset (window 543f42e4..worktree)**

**Degradation.** The set header shows `defects: 1`: the `central-template-pool` entry's applies-when was truncated. The part that survived is about workflow-file templates and phase sets, and this changeset touches neither, so I treated the entry as not applicable. Anything in the cut-off part of the condition could have been missed.

**Prior round** (`c998ae281663-1792318686`, misalignment lens; I confirmed the marker names this lens). Each finding checked against the tree as it stands now:
- Finding 1 (local readers that bypass the Fixtures helpers): fixed. The converted readers now call `read_file`, `must_read_bytes` or `must_read_json`. `read_file` croaks on anything except an absent file, so `// ''` no longer reads a corrupt file as empty. The byte readers now carry reason comments.
- Finding 2 (a duplicated is-Perl test): fixed. `_is_perl` and `_is_script` are in `PerlConventions.pm`, and both `_check_file` and `t/test-suite-io.t` call them.
- Finding 3 (consistency):
  - `alignment-resolve.t`'s local `write_text` and `write_bytes` are gone.
  - The nine forwarding wrappers now import `read_file`.
  - A Grep finds no `run_cmd({}, 'git', '-C', …)` left in `t/`.

**Alignment entries checked**
- `.cwf/docs/conventions/hash-updates.md`: met. `PerlConventions.pm` is edited and its `script-hashes.json` entry is refreshed in the same diff.
- `docs/conventions/perl.md`: met in substance.
  - The runner rule is written into `perl.md`.
  - `Time::HiRes` is a core module.
  - The three `t/` sites the new rule caught now run their scripts by shebang, or use `local $ENV{TMPDIR}`, instead of naming a shell or wrapper as the program.
  - `run_cmd` matches `capture_cmd`'s option names. The fork-failure difference from `capture_cmd` is stated in the comment.
- `.cwf/docs/conventions/tmp-paths.md` (its Applies-to covers `t/**`): not violated. `$RUN_TMPDIR` holds a transient `File::Temp` stdin file, not a per-task scratch directory. It follows the same `tmpdir` practice as the rest of the suite.
- `.cwf/docs/conventions/shell-hygiene.md`: the scripts are now written with mode 0700 and run by shebang, which matches its chmod-and-execute idiom.
- Not applicable: `git-path-output.md` (its Applies-to excludes `t/`, and the `ls-files` calls use `-z` anyway), `cross-doc-references.md` (no new reference), `design-alignment.md` (no named artefact renamed or removed), and `session-hygiene.md`, `subagent-tool-selection.md`, `worktree-process.md`, `commit-messages.md`.
- Glossary: "runner" is not a glossary term. It appears only in prose and does not clash with any term there.

**Findings**

1. **The fix round added new one-line forwarders while converting the identical ones to imports** (`docs/conventions/perl.md`, the test-suite section; this is prior finding 3 recurring). Each of these files now has `sub slurp { return CWFTest::Fixtures::read_file($_[0]) }`, a pure forwarder of exactly the kind the same round replaced with `use CWFTest::Fixtures qw(read_file)` in nine other files:
   - `t/pretooluse-changeset-review-capture.t:175`
   - `t/reviewer-report-contract.t:47`
   - `t/subagentstart-changeset-review-ledger.t:81`
   - `t/subagentstop-changeset-review-capture.t:189`
   - `t/template-copier-standing-requirements.t:65`
   - `t/template-copier-symlink-refusal.t:70`

   Seven more files define `slurp` as `read_file(...) // ''`. Those add behaviour, but the Fixtures comment presents `read_file(...) // ''` as the idiom to write at the call site. Suggested fix: import `read_file` in the six files above and call it directly.

2. **`_runner_ok` copies code and a list that already exist in the same module** (`.cwf/lib/CWF/Validate/PerlConventions.pm`; enforces `docs/conventions/perl.md`'s no-shell-spawn rule; R2/R3).
   - Lines 1530–1533 repeat `_plain_program`'s code at 1545–1548: the quoted-word regex and the basename strip.
   - Line 1534 lists the shells (`sh|bash|dash|zsh|ksh|csh|tcsh|fish`) a second time, as a regex. The first copy is the shell half of `%SHELL` at 1519.

   If the two lists drift, the failure is fail-closed: a shell added only to `%SHELL` would have its literal `-c` form flagged rather than missed. So the risk is noise, not a hole.

   Suggested fix: split `%SHELL` into a shells set and a wrappers set, and have both `_plain_program` and `_runner_ok` get the program's basename from one shared helper.

**Note, not a finding.** The byte counterpart of `read_file` is written out by hand twice, in `t/review-report-preserve.t:75` and `t/pretooluse-changeset-review-capture.t:520`, as `-e ? must_read_bytes : undef`. That checks whether the file exists, where `read_file` uses CWF::IO's `absent` reason. Two sites is below the Rule of Three, so I am not counting it.

These findings are advisory; you decide what to act on.

```cwf-review
state: findings
summary: the fix round left six test files with one-line slurp wrappers that only forward to the shared read_file, the kind it turned into imports elsewhere, and the new runner check in the Perl validator copies the program-name parsing and the shell-name list already in that module
```