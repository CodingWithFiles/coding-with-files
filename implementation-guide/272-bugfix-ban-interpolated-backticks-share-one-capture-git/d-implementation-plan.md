# Ban interpolated backticks, share one capture_git - Implementation Plan
**Task**: 272 (bugfix)

## Task Reference
- **Task ID**: internal-272
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/272-ban-interpolated-backticks-share-one-capture-git
- **Template Version**: 2.1
- **Review Anchor**: 6cb964c0e6fe17ee327d8ba3261ddf9cd8fb403b
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement Ban interpolated backticks, share one capture_git following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Resolved Owner Decisions (implementation round)

Decisions 1 and 2 were taken during this phase's review; decision 3 was taken by the owner
during plan review, after this phase closed. All three change what earlier phases recorded.

1. **The disposition stays central: two files keep a thin delegating adapter.**
   `security-review-changeset` (12 call sites) and `cwf-manage` (4) keep a 4–6 line
   file-local wrapper that calls `CWF::Common::capture_git` and applies that file's own
   failure policy. The call sites are untouched. The wrappers contain no `fork`, no `exec`,
   no `$?` arithmetic — the parts FR5 exists to eliminate — so no eighth encoding can hide
   in one. The alternative fans one disposition into 16 sites where, because scalar context
   returns `$stdout`, a missed site keeps compiling and silently drops its abort: a git
   failure would yield an empty changeset that the classify contract records as
   `no findings: empty changeset`. `security-review-changeset:773-777` already centralises a
   different disposition with exactly this reasoning.
   **This qualifies FR5's "no helper carries its own copy of the idiom"**: a delegating
   wrapper is not the idiom. Recorded rather than read into the wording.
2. **`cwf-detect-merges` keeps its local copy — six retired, not seven.** This **reverses**
   the decision recorded in `b-requirements-plan.md` § Resolved Owner Decisions 1, on
   information not available then: `cwf-detect-merges:7-8` states it *always* exits 0
   because a detection failure must not abort its caller, and `:29` records that
   `cwf-manage` launches it via `system()` during migration. Adding `use lib` +
   `CWF::Common` makes a missing or half-written lib tree a compile-time death with a
   non-zero exit — during the very migration its contract protects. It has zero library
   dependencies today, so this would be a new failure mode created by a refactor.
   **FR5's exception list is therefore one entry, not empty**, and NFR3's "exactly one
   definition" is false by that one. Both are stated here rather than left to fail a gate.
3. **The name `git_capture` is retired outright — no near-homograph of `capture_git`
   survives.** This **reverses** the "adjudicated as out of scope" call this plan made for
   the two test-local helpers, on the owner's objection that the two spellings differ only
   by word order. Nobody ever designed a pair: the five encodings (`capture_git` ×4,
   `git_capture`, `capture_git_z`, `capture_git_soft`) are independent copy-paste
   divergences across seven files that never saw each other, and `git_capture` lost the
   count 27–5. The out-of-scope reasoning was sound for the *sweep* — the test-local helpers
   take `($dir, @args)` and are not callers of the production sub — but it is the wrong
   answer for the *codebase*: before this task both spellings were noise among five; after
   it they would be the only two left, one in `.cwf/lib/CWF/Common.pm` and one in `t/`, and
   would read as a deliberate distinction. Three renames, all mechanical:
   - `cwf-manage:79` — the surviving adapter (decision 1) becomes **`capture_git_lines`**,
     named for the shape that distinguishes it (chomped-lines arrayref, not a scalar) and
     matching `capture_git_soft`'s `capture_git_<policy>` form. Its four call sites
     (`:102`, `:113`, `:259`, `:397`) are renamed with it.
   - `t/checkpoint-anchor.t:729` and `t/security-review-changeset.t:39` — the test-local
     helper becomes **`git_out`**, pairing with the `git_in` each file already defines
     immediately above it (`:724`, `:33`) and preserving the local `git_*` convention.
   The payoff beyond the naming: Step 4's sweep becomes an unconditional zero, retiring the
   "expected residue" carve-out that best-practice and robustness both flagged as a check
   nobody can run clean.

## Files to Modify

### Primary Changes
- `.cwf/lib/CWF/Common.pm` — add `capture_git` **with the full contract as its header
  comment**, in `run_quiet`'s register (see Step 3). Add `@GIT_ENV_SCRUB` as a
  **module-private** lexical. `@EXPORT_OK` gains `capture_git` **only**.
- `.cwf/lib/CWF/Validate/PerlConventions.pm` — one new `@SOURCE_RULES` row (D3); one new
  arm in `_find_git_captures`; a **new, call-site-granular** exemption set for the `git_z`
  rule (see Step 3 — the inherited idiom cannot express this).
- `.cwf/lib/CWF/Versioning.pm` — `:278` → `capture_git`. `create_tag` returns its existing
  `{ status => 'error', message => … }` shape carrying `$detail` when `$code != 0`, so the
  `git tag -a` guard at `:288` is never passed blind on a failed read.
- `.cwf/lib/CWF/TaskPath.pm` — `:933` → `capture_git`. **`branch_exists` gains a third
  state**: it returns `undef` on `$code != 0`, distinct from `0` (absent) and `1` (present).
  Its four callers are all in `task-workflow.d/delete` (`:164`, `:178`, `:284`, `:293`) and
  each is updated to treat `undef` as "cannot tell" rather than "absent". Without this the
  captured status is discarded and the FR4 fix is encoding-only here.
- `.cwf/scripts/command-helpers/task-workflow.d/delete` — `:167`, **unquoted** interpolating
  `rev-parse` → `capture_git`, `$code` checked before `$sha` is used; plus the four
  `branch_exists` call sites above.
- `.cwf/scripts/command-helpers/alignment-resolve` — retire local `capture_git`, import it.
- `.cwf/scripts/command-helpers/plan-round-resolve` — retire local `capture_git`. **Its 11
  call sites each gain `stderr => 'discard'`** (`:395`, `:398`, `:705`, `:723`, `:733`,
  `:823`, `:829`, `:990`, `:1021`, `:1051` and the `:516` definition's own callers): the
  local copy reopens STDERR on `/dev/null` at `:521`, and the shared default is `inherit`,
  so leaving them bare would start leaking git diagnostics from the one file the design
  called "already correct". The first draft said these sites needed "no edit beyond the
  removed `\%opt` scrub key" — there has never been a scrub key; that sentence is withdrawn.
- `.cwf/scripts/command-helpers/plan-mechanical-check` — retire `capture_git_z`.
- `.cwf/scripts/command-helpers/security-review-changeset` — `capture_git` and
  `capture_git_soft` become **delegating adapters** (owner decision 1). Their 12 call sites
  are unchanged. `capture_git_soft`'s adapter keeps discarding `$out` on failure, preserving
  its refusal to return a partial diff.
- `.cwf/scripts/cwf-manage` — `git_capture` becomes a **delegating adapter** keeping
  `die_msg` on `-1` (now with `$detail`) and returning `(\@chomped, $code)`, and is
  **renamed `capture_git_lines`** (decision 3). Its four call sites (`:102`, `:113`, `:259`,
  `:397`) change only in the name they call, so the chomped-line shape they rely on is
  preserved by construction.

### Not migrating (recorded, not omitted)
- `.cwf/scripts/command-helpers/cwf-detect-merges` — keeps its local `capture_git:41`
  (owner decision 2). Unchanged.
- The bootstrap set — `checkpoints-branch-manager:15,23`, `task-stack:14`,
  `context-manager.d/location:14`.
- `.cwf/lib/CWF/Common.pm:91`, `:97`, `:258` — argument-free backticks, no interpolation.
- **`.cwf/lib/CWF/Versioning.pm:271`** — `` `git rev-parse --abbrev-ref HEAD` ``,
  interpolates nothing so FR4 and the new rule both skip it, but it shares `:278`'s other
  defect: the exit status is ignored, so a git failure renders as
  "not on main branch (HEAD is , expected main)". Named here as a **decision to defer**,
  not an oversight; candidate follow-up.

### Supporting Changes
- `docs/conventions/perl.md` — **extend the existing `## Convention` and `## Enforcement`
  sections** (`:13`, `:120`), beside the `git-path-output.md` cross-reference already at
  `:44`/`:154-157`. The file already carries `## Index Entry` at `:3`; `alignment-resolve`
  matches one such section per file, so a second block would be dead text. The first draft
  read as adding one — withdrawn. The existing `**Summary**` at `:4` already **exceeds the
  200-character cap** (this run's alignment set reports `defects: perl (summary-truncated)`),
  so it is shortened in the same edit rather than extended.
- `.cwf/docs/skills/security-review.md` — FR4(a) gains the interpolating-capture spelling,
  loses the false parenthetical, implies no automated detection (FR10).
- `.cwf/security/script-hashes.json` — sha256 + permissions for every edited hashed file,
  in-diff. `security-review.md` is itself a recorded file.
- `t/common.t`, `t/validate-perl-conventions.t` — new coverage (see `e-testing-plan.md`).
- `t/cwf-manage-git-capture.t` — **delete the two `git_capture` subtests** (`:64`, `:73`);
  `t/common.t` owns that contract now and porting them would give it a second, weaker home.
  The two `git_describe_version` subtests (`:88`, `:95`) are unrelated to this task and
  stay, so the file is **renamed `t/cwf-manage-describe-version.t`** and its `:3` header
  updated. With the adapter (owner decision 1) `cwf-manage` keeps a file-local wrapper, now
  named `capture_git_lines` (decision 3), so a thin adapter test replaces the deleted pair
  rather than nothing.
- `t/checkpoint-anchor.t`, `t/security-review-changeset.t` — the test-local
  `git_capture($dir, @args)` helper is renamed **`git_out`** in each (decision 3), with its
  call sites: 4 occurrences in `checkpoint-anchor.t`, 15 in `security-review-changeset.t`.
  Body unchanged; this is a rename, not a migration to `CWF::Common` — a test helper that
  shells `git -C $dir` for fixture setup is not the idiom FR5 retires.
- `CHANGELOG.md`, `BACKLOG.md` — entry, and retirement of any related backlog item.

**Remaining sweep hits, not rewritten**: historical wf files and `BACKLOG.md` /
`CHANGELOG.md` prose, which record past tasks. The two test-local helpers were previously
adjudicated out of scope here; decision 3 brings them in, so no code hit is exempt.

- **Deletes**: capture_git_z, git_capture

<!-- `capture_git_z` and `git_capture` both cease to exist: the former has no successor, the
     latter is renamed at all three of its definitions (decision 3). `capture_git_soft`
     survives as a delegating adapter of owner decision 1, and `capture_git` survives both as
     the CWF::Common export and as `security-review-changeset`'s deliberately same-named
     adapter — so listing either would make the sweep return intended references rather than
     stray ones. -->

## Implementation Steps

### Step 1: Patterns first
- [ ] Re-read `plan-round-resolve:502-539` (the contract's model, including the
      `chdir … or POSIX::_exit(127)` at `:523`) and `Common.pm:263-292` (`run_quiet`,
      whose header comment sets the register for the new one).
- [ ] Re-read `PerlConventions.pm:160-320` (row shape), `:454-480` (the `$is_script` gate
      and the **file-keyed** `$allow->{$rel}` bypass) and `:529-566`.

### Step 2: Test first
- [ ] `t/common.t` — the four outcomes; `$detail` (`$!` on `-1`, signal number on `-2`);
      scalar context returns `$stdout`; `croak` on an unrecognised `%opt` key; `:raw` bytes;
      stdin on `/dev/null`; unconditional scrub; `stderr` inherit vs discard.
- [ ] `t/common.t` — **`chdir` into a second temp repo returns that repo's data**, and
      **`chdir` to a non-existent path returns non-zero with empty stdout and never the
      parent repo's output**. Without the second, an implementation that omits
      `or POSIX::_exit(127)` runs git in the parent's cwd and returns well-formed data from
      the wrong repository with `$code == 0`.
- [ ] `t/common.t` — **`env` survives the scrub**: pass `env => { GIT_ATTR_NOSYSTEM => '1' }`,
      a name that is itself in `@GIT_ENV_SCRUB`, and assert it is set in the child.
      `plan-round-resolve:830` is a live caller depending on that ordering; invert it and
      the hardening vanishes while every other test still passes.
- [ ] Signal induction via a stub executable earlier on `PATH`, reusable per caller.
- [ ] `t/validate-perl-conventions.t` — the new row fires on an interpolating git capture;
      does **not** fire on the five negatives (lone escaped backtick in a string literal,
      backticked prose with `$` in a message string, backtick in a trailing inline comment,
      `qx''`, the argument-passing equivalent); fires on `qx{}`/`qx()`/`qx[]` with
      interpolation.
- [ ] `t/validate-perl-conventions.t` — the `-z` arm reports a path-emitting `capture_git`
      call without `-z`; does not report the three exempted calls; **and still reports an
      artificial non-`-z` `ls-files` capture placed in the same file as an exemption**
      (the check that the exemption is call-site-granular, not file-wide).
- [ ] Run the suite; confirm the new tests fail for the right reason before writing code.

### Step 3: Minimal implementation
- [ ] `CWF::Common`: `@GIT_ENV_SCRUB` (module-private) and `capture_git`. **Write the full
      contract as its header comment** — both contexts, `-1`/`-2`, `$detail`, `$stdout`
      possibly partial and never `undef`, the accepted 127 collapse, the chdir-failure code,
      stderr and stdin dispositions. Fold in the rationale the retired copies carry:
      `cwf-manage:74-78`'s drain-before-close deadlock property and `plan-round-resolve`'s
      "a flag list is per-invocation and this is not". Those comments are deleted in Step 4
      and their reasoning must land here first.
- [ ] `PerlConventions.pm`: the new row, `exempt => sub { 0 }`, `fix` citing
      `docs/conventions/perl.md`, and its own messages free of a matching form.
- [ ] `PerlConventions.pm`: the `_find_git_captures` arm, plus a **call-site-granular**
      exemption keyed on file *and* the matched capture text (or file + subcommand +
      argument shape). **The inherited idiom will not do**: `@GRANDFATHERED` and the
      `git_z` bypass at `:469` are keyed on `$rel` alone, and all three exemptions live in
      one file — so a file-keyed entry would switch `-z` off for the whole of
      `security-review-changeset`, including its compliant calls at `:1446` and `:1460` and
      every future one. That is the enforcement D6 exists to buy, spent. Each entry carries
      its one-line reason.
- [ ] **One commit-sized unit**: the D3 rule row *and* the three FR4 migrations
      (`delete:167` first — it is the unquoted one — then `TaskPath.pm:933`,
      `Versioning.pm:278`) plus their caller dispositions. Landing the row before its sites
      leaves `cwf-manage validate` red in between, and each unit must pass the gate alone.
- [ ] Migrate the remaining copies (`alignment-resolve`, `plan-round-resolve`,
      `plan-mechanical-check`), one file per commit-sized unit, each passing `prove -r t/`
      and `cwf-manage validate` on its own.
- [ ] Write the two adapters (`security-review-changeset`, `cwf-manage`) and delete the
      fork/exec/decode bodies beneath them.

### Step 4: Refactor green
- [ ] Delete each local definition only after its callers (or its adapter) are in place.
- [ ] Apply decision 3's three renames: `cwf-manage`'s adapter to `capture_git_lines` with
      its four call sites; the test-local helper to `git_out` in `t/checkpoint-anchor.t` and
      `t/security-review-changeset.t` with its 19 call sites.
- [ ] **Sweep, unconditional**: neither `capture_git_z` nor `git_capture` appears anywhere
      under `.cwf/` or `t/`. Expected result: zero, with no exclusions. Decision 3 removed
      the carve-out the first draft needed here — the earlier form had to except 19 kept
      occurrences, and a check that always fires is one that gets waved through. The only
      remaining hits are prose in historical wf files and `BACKLOG.md` / `CHANGELOG.md`,
      which the sweep's `.cwf/`+`t/` scope already excludes.

### Step 5: Documentation
- [ ] `docs/conventions/perl.md` — extend `## Convention` and `## Enforcement`; shorten the
      over-length `**Summary**` at `:4`.
- [ ] `.cwf/docs/skills/security-review.md` — FR10 edit, reusing NFR4's stated-limits
      wording so no automated-detection claim is implied.
- [ ] `CHANGELOG.md` / `BACKLOG.md`.

### Step 6: Validation
- [ ] `prove -r t/` green.
- [ ] `cwf-manage validate` OK, `script-hashes.json` updated in the same diff, edited
      scripts chmod'd back to their **recorded** mode (not a bumped 0700).
- [ ] **Detector probe, stated as one claim**: the D3 rule reports exactly the three
      interpolating sites before migration and **zero** after.
- [ ] **`-z` probe, stated as two separate claims** (the first draft asserted both "reports
      only the three exempted calls" and "does not report them", which no run can settle):
      (a) with the exemption list **disabled**, the new arm matches
      `security-review-changeset:567`, `:639`, `:1563`; (b) with it in place,
      `cwf-manage validate` reports **zero** `git_z` findings.
- [ ] `alignment-resolve --phase=plan` emits the `perl` entry **and its `defects:` header no
      longer names `perl`** — the summary-truncation defect is the one actually present, and
      asserting the entry's presence alone would pass today regardless of what was written.

## Code Changes

### Before — the defect, at its worst site (`task-workflow.d/delete:167`)
```perl
my $sha = `git rev-parse $task_branch 2>/dev/null`;
```
Unquoted: a branch name containing whitespace splits into multiple arguments and a
metacharacter is executed. The exit status is never checked, so a failed `rev-parse` yields
`""`, which is interpolated into a `die_err` message.

### After
```perl
my ($sha, $code) = capture_git({ stderr => 'discard' }, 'rev-parse', $task_branch);
```
`$task_branch` reaches `execvp` as one argument whatever bytes it holds, and `$code`
separates "no such ref" from "git did not run".

### Before — a fork copy that cannot see a signalled child (`alignment-resolve:646`)
```perl
return ($out, $? == 0 ? 0 : (($? >> 8) || 1));
```

### After
```perl
my ($out, $code) = capture_git({ stderr => 'inherit' }, @args);
```
`$? >> 8` is 0 for a signal-killed child, so the old form reports a crash as success.

### The adapter shape (owner decision 1), `security-review-changeset`
```perl
sub capture_git {
    my ($out, $code, $detail) = CWF::Common::capture_git({ stderr => 'inherit' }, @_);
    if ($code != 0) {
        warn "$PROG: git @_ failed (code $code" . ($detail ? ": $detail" : '') . ")\n";
        exit 1;
    }
    return $out;
}
```
`$code != 0`, never `> 0` — `-1` and `-2` are failures too. Twelve call sites unchanged.

### The adapter shape (owner decisions 1 and 3), `cwf-manage`
```perl
sub capture_git_lines {
    my ($out, $code, $detail) = CWF::Common::capture_git({ stderr => 'discard' }, @_);
    die_msg("capture_git_lines: fork failed" . ($detail ? ": $detail" : '')) if $code == -1;
    my @lines = split /\n/, $out;
    return (\@lines, $code);
}
```
Renamed from `git_capture` per decision 3. It keeps the `(\@chomped_lines, $exit)` shape its
four callers destructure, so `:102`, `:113`, `:259`, `:397` change only in the name they
call, and it keeps the file's existing `die_msg`-on-fork-failure policy — now carrying
`$detail`, which the hand-rolled `$!` interpolation at `:82` could not supply through a
shared function. `split /\n/` on a `:raw` scalar reproduces `<$fh>` + `chomp` for git's LF
output and yields the empty list on empty output, which is the shape `:104`'s
`$cd->[0] // ''` depends on.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

**Already deferred by owner decision, and not to be silently widened**: the git pre-commit
hook, the GitHub Actions workflow, lifting the `$is_script` gate, widening the scrub set
(`GIT_SSH_COMMAND`), the `stderr => 'merge'` variant, `Common.pm`'s three non-interpolating
captures, `Versioning.pm:271`'s unchecked status, and `cwf-detect-merges`' local copy.

## Plan Review — implementation

Plan revision reviewed: `0b8f062397a9d3a22b00c65f6459844ecb345632`
Run key: `0b8f062397a9`

### Security Review

**State**: findings

Summary: retiring the changeset helper's self-aborting git capture fans out to nine call sites that return a plain string in scalar context, so any site left unconverted turns a git failure into an empty changeset recorded as a clean review; and the -z exemption idiom the plan reuses is keyed per file, which would switch that rule off for the whole helper rather than for its three named calls

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/implementation/0b8f062397a9/security.md`

### Best-Practice Review

**State**: findings

Summary: the shared git-capture function's contract is written only into the task's design file and never into the source beside it, where the sibling function it copies carries its own; the option that re-sets a scrubbed environment name after the scrub has no test despite one production call depending on that ordering; the environment-name list may or may not become an exported package variable depending on how one sentence is read; and the completion check for retired symbols is stated in a form the plan's own out-of-scope decision makes unattainable

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/implementation/0b8f062397a9/best-practice.md`

### Improvements Review

**State**: findings

Summary: retiring the two security-review-changeset capture subs and cwf-manage's git_capture pushes one central failure disposition into about sixteen call sites, where scalar-context calls keep compiling if a site is missed, so a delegating four-line wrapper per file is the smaller change; the cwf-manage capture test duplicates the new shared-function coverage and should lose two subtests rather than be ported; and the Perl convention file already carries the index block the plan reads as adding

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/implementation/0b8f062397a9/improvements.md`

### Misalignment Review

**State**: findings

Summary: the plan reuses a whole-file exemption idiom for three same-file call sites, which would switch off the NUL-separation check for the entire file it is meant to keep enforcing; it also proposes adding an index block that already exists while the real defect is an over-length summary its own verification step cannot see, and gives one shared function two test homes

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/implementation/0b8f062397a9/misalignment.md`

### Robustness Review

**State**: findings

Summary: the plan tells the implementer that eleven migrated git calls need no change when each must now ask for the stderr discard the shared default no longer gives them, so a helper's diagnostics start leaking; two of the three sites the task exists to fix are migrated into boolean-returning callers with no third state, so the newly captured failure status is discarded and a failed git read still means "branch is free to create"; the never-abort merge detector gains a compile-time library dependency that can kill it during the very migration its contract protects; and the completion sweep and the validator probe are each stated in a form that no run can satisfy or that two opposite outcomes both satisfy

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/implementation/0b8f062397a9/robustness.md`

### Mechanical Reference Check

`plan-mechanical-check --plan-type=implementation` reported 4 findings. One `path-advisory`
(`task-workflow.d/delete:167` "does not exist") is the same `path:line` false positive the
requirements round produced — the file exists, the checker cannot resolve a line suffix.
The three `symbol` findings were the round's most useful mechanical output: they surfaced
`t/cwf-manage-git-capture.t`, which exercises the production sub being retired and was
missing from the first draft. Their remaining hits are the files this task edits, two
test-local helpers of the same name but a different signature (adjudicated out of scope
above), and historical wf/`BACKLOG`/`CHANGELOG` prose, which is not rewritten. The
`- **Deletes**:` line was narrowed to `capture_git_z` in consequence.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None. Two requirement-level qualifications are recorded under "Resolved Owner
Decisions" — FR5's exception list is one entry (not empty) and NFR3's "exactly one
definition" is false by that one.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned step executed. Two amendments were folded in during execution, each with its
own commit and its own rationale in this file: retiring the name `git_capture` outright
(`29eee6ea`) rather than keeping it as a delegating alias, and adding TC-31 (`fc5d221e`).

One deviation from the text above remains visible and is left as written: the
`capture_git_lines` block still shows `split /\n/`. The implementation uses `split /^/` +
`chomp`, because ROW 5 of `CWF::Validate::PerlConventions` forbids the planned form — the
validator fired on this plan's own code block.

## Lessons Learned
A plan that writes out real code in a code block is subject to the project's own
conventions, and nothing checks it there. ROW 5 caught `split /\n/` at implementation time
rather than at planning time, which cost nothing here but would have cost more if the
planned form had been subtly wrong rather than outright banned. Code in a plan is a
proposal, not a draft — keep it to the shape of the change and let the conventions be
checked where they are enforced.
