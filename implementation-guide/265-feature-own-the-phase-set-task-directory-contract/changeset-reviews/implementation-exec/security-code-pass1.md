I have read the full 5931-line changeset and verified the load-bearing bits against the shipped source. Here is the review.

## What I checked

**(a) Bash injection / unsafe command construction.** No new command construction anywhere in the diff. `cwf-checkpoint-commit` keeps list-form `system('git', 'add', $wf_file)` and `system('git', 'commit', '-m', $msg)`; the only change there is that `$phase_name` now comes from `phase_stem_of` instead of a hand-written `s///`, and it is interpolated into `-m`'s argument, not a shell string. `system("$FindBin::Bin/../cwf-manage", 'validate')` is still multi-arg. No backticks, no `qx`, no single-string `system` introduced. Clean.

**(b) git/user output consumed without `-z`.** Nothing in this changeset parses git porcelain. The new I/O is `opendir`/`readdir`/`lstat` in `CWF::TaskLayout::compare` and `readdir` in `CWF::Validate::Workflow`. Both treat entry names as opaque and never split on a delimiter. Clean.

**(d) Environment variables.** No new env-var reads, and no existing one changed. Clean.

**(c) Prompt injection / untrusted strings reaching model context**, and **(e) pattern risks** — this is where the findings are. I traced every new diagnostic and every new agent-read sink:

- `CWF::TaskLayout::_carp_once` — message is a fixed literal at all three call sites; `$task_dir` and `$!` appear only in the dedup key. Verified in source (`TaskLayout.pm` `resolve`/`compare`).
- `WorkflowFiles::template_phase_entries`' C4 carp interpolates `$type`, but control only reaches it after `/\A[a-z]+\z/`, and `$dir` is composed 45 lines later — validate-before-path-component ordering holds.
- `V20::phase_set`'s new carp re-validates `/\A[a-z]+\z/` into `$shown` and falls back to `'the requested type'` otherwise; the raw value is used only as a hash key. Correct.
- `status-aggregator-v2.1` and `context-inheritance-v2.1`'s new warnings are literal, with the directory in the key only.
- `clamp_name` uses explicit ASCII ranges (not `\w`, so no Unicode widening under `use utf8`) and `\z` (not `\Z`, so no trailing-newline admission). `%OFF_SET` is reset before `validate`'s early return, so `off_set_files()` cannot serve a stale list, and `cwf-manage` calls `Workflow::validate` immediately above the consumer loop.
- `state_done`'s new `undef` does not reach any gate decision: `SubtaskGate`'s blocking set comes from `compare()`, and `percent` is display-only.
- `resolve`'s `-f` version discriminator does fail in the widening direction as its comment argues — forcing a v2.0 directory to read v2.1 selects a disjoint name set, so everything classifies absent and the gate blocks.

## Findings

**1. `context-inheritance-v2.1` still tests phase-file presence with `-f`, over a set it now gets from the owner — the exact route `PerlConventions.pm` declares closed.** (`.cwf/scripts/command-helpers/context-inheritance-v2.1:182` then `:217-238`.)

The helper was migrated to `CWF::TaskLayout::resolve` but kept its own loop:

```perl
foreach my $file_name (@{ $set->{files} }) {
    my $file_path = "$parent_dir/$file_name";
    next unless -f $file_path;          # follows symlinks
    my $status  = status_get($file_path);
    my @headers = extract_headers($file_path);
    my $total_lines = count_lines($file_path);
```

`extract_headers` opens the target and emits every `/^(#{1,6})\s+(.+)$/` line verbatim as a section `title` into the parent-context map, which is printed as JSON or markdown and handed to a model. So a symlink named `c-design-plan.md` pointing anywhere readable causes that file's `#`-prefixed lines — comments in an ssh config, a Dockerfile, another checkout — to be lifted into agent context, plus its line count. Git carries symlinks, so this does not require local write access: a cloned CwF-using repo can ship one.

This is the same fail-open the task identified and fixed in `_get_all_statuses` (robustness 2, `TaskState.pm:995`) and in `list_v21`, and it is a *worse* sink than either: those leak a percentage, this leaks file content. The task's own note at `PerlConventions.pm:203-205` says the comparison-scan route "is closed by the set being reachable only through the owner, not by this validator" — that claim is false while this loop exists, and it is the kind of claim a later maintainer will rely on instead of re-checking. Remedy is one line of the shape already shipped twice: call `CWF::TaskLayout::compare($parent_dir)` and iterate `$cmp->{present}`.

Two lower-severity siblings in the same class, both pre-existing rather than introduced here, worth listing so the audit is complete: `security-review-changeset:1110` (`next unless -f $path` in `collect_prior_verdicts` — bounded because the transcribed summaries are re-scrubbed by the byte contract at assembly) and `Validate/Workflow.pm:56` (`-f "$task_path/$_"` selecting files whose status is then read — in the very sub this changeset edits).

**2. The `SubtaskGate` legacy carve-out uses `-e`, which does not mean what its new comment says.** (`.cwf/lib/CWF/SubtaskGate.pm:268-276`.)

The comment added by this change reads: "`-e`, not `compare()`'s classification: a b- that is on disk in ANY form (including a symlink, which compare calls malformed) means the directory does not predate the change, so the carve-out does not apply." `-e` stats through the link, so a **dangling** symlink named `b-requirements-plan.md` is invisible to it: the carve-out fires, `$skip` is set, and the entry `compare` classified `not-a-regular-file` stops blocking.

The net exposure is not an escalation — an absent `b-` is skipped by the same carve-out, so the disposition matches "no b- file at all", which is the intended legacy behaviour. What is wrong is the stated invariant, and the "narrow deliberately" argument rests on it. `lstat($b)` gives the comment's semantics exactly.

**3. The off-set report clamps name *content* but not name *count*, in an agent-read sink.** (`.cwf/scripts/cwf-manage:688-695`.)

`my $detail = join ', ', @{ $r->{names} };` is unbounded. Names reaching it are `[a-j]-[a-z-]+\.md` (so no control bytes — the clamp is correctly defence in depth, as `t/validate-workflow.t` says), but a task directory can hold arbitrarily many of them, and each produces one very long `[CWF] validate: WORKFLOW - …` line in output an operator and a model both read. The `hidden` field already establishes the right pattern for this file: report a bound and a count. Suggest capping the listed names (say 10) and folding the remainder into the same "n name(s) withheld" clause.

**4. Pattern risk (e) — `_carp_once`'s absolute claim holds only while `Carp` is non-verbose.** (`.cwf/lib/CWF/TaskLayout.pm`, `_carp_once`.)

The comment states "no path, errno or entry name reaches stderr from here". True of `carp` as invoked. Under `$Carp::Verbose` (or `-MCarp=verbose` in `PERL5OPT`, which `check_perl5opt` does not exclude) `carp` becomes `cluck` and the backtrace it prints includes the caller's arguments — i.e. the untrusted `$task_dir` this design deliberately keeps out of the message. Framing as required: safe here because nothing in the tree sets `$Carp::Verbose` and the value is only ever a key; audit any future use where verbose Carp is enabled, or where one of these is converted to `cluck`/`confess`. The one-word fix if you want the claim to be unconditional is a `local $Carp::Verbose = 0;` in `_carp_once`.

**5. Minor: the scalar-context contract now contradicts its own enforcement, and row 4's coverage is narrower than its comment implies.**

`TaskState.pm:123` still says "`CWF::Validate::PerlConventions` does not catch `my @x = state_done(...)`" — `@PHASE_SET_RULES` row 4 catches exactly that form now. Conversely, row 4's pattern matches only `my @x =` / `my (@x) =`; `return state_done(...)`, `push @r, state_done(...)` and passing the call as a function argument all propagate list context and are not matched, while the row's comment describes it as catching "the CONTEXT mistake, which is call-shaped". The file already does the right thing for two other routes ("NOT A ROW, deliberately"); this residual deserves the same one-line statement, so the row is not trusted as coverage it does not have. I checked all five current call sites and all five are scalar, so this is about the next file, not this one.

```cwf-review
state: findings
summary: a parent-context helper still tests phase-file presence with -f, so a symlinked phase name has its target's heading lines read verbatim into model context - the fail-open this task closed in two other consumers and then declared closed everywhere
```