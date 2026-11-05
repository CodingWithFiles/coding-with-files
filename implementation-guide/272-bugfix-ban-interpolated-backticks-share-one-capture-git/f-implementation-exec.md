# Ban interpolated backticks, share one capture_git - Implementation Execution
**Task**: 272 (bugfix)

## Task Reference
- **Task ID**: internal-272
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/272-ban-interpolated-backticks-share-one-capture-git
- **Template Version**: 2.2
- **Review Anchor**: 77e7885a07b1aa25a13e28af9fb55fa0eb7bf543
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–6 as planned. Actual results below, per step, with deviations named at the
step they occurred in rather than collected at the end.

## Actual Results

### Step 1: Patterns first
- **Planned**: Re-read `plan-round-resolve:502-539` (the contract's model, including the
  `chdir … or POSIX::_exit(127)`) and `Common.pm:263-292` (`run_quiet`, whose header
  comment sets the register); re-read `PerlConventions.pm` row shape, the `$is_script`
  gate and the file-keyed `$allow->{$rel}` bypass.
- **Actual**: Done. The model copy's structure was carried over intact — list-form spawn
  via `open '-|'`, `POSIX::_exit(127)` after both a failed `chdir` and a failed `exec`,
  drain-before-`close`, `WIFEXITED`/`WEXITSTATUS`. `run_quiet`'s header set the register
  for the new one: both contexts stated, and the reason for the convention rather than
  only the convention.
- **Deviations**: None.

### Step 2: Test first
- **Planned**: `t/common.t` for the four outcomes, `$detail`, scalar context, `croak`,
  `:raw`, stdin, the scrub, stderr inherit vs discard, both `chdir` cases and the
  `env`-survives-the-scrub case; signal induction via a stub on `PATH`;
  `t/validate-perl-conventions.t` for the new row (positives, five negatives, the three
  `qx` spellings) and for the `-z` arm including the call-site-granularity check. Run the
  suite and confirm the new tests fail for the right reason **before** writing code.
- **Actual**: All the listed coverage exists and passes. `t/common.t` gains 12 subtests
  (47 tests in that file, up from 35); `t/validate-perl-conventions.t` gains 8 subtests
  covering row 7 and the `-z` arm. The stub-on-`PATH` device carried more weight than
  planned: `capture_git` reaches git through `execvp`, so a stub earlier on `PATH` is what
  makes the scrub, the stdin disposition, the `:raw` bytes and signal death observable at
  all. Signal death is asserted as `($code, $detail) == (-2, 15)` with the partial
  pre-signal output still returned.
- **Deviations**: **The ordering was not honoured.** `CWF::Common::capture_git` was written
  before its tests, so the assertion that the new tests fail for the right reason first was
  not made for that function. It *was* honoured for the two validator rules: the row-7 and
  `-z`-arm probes were run against the tree before and after the migrations (3 → 0 and
  3 → 0 respectively, recorded under Step 6). Recorded rather than glossed — the value of
  test-first is precisely the evidence that was skipped here, and no later green run
  replaces it.
- **Deviation, second**: `$code == -1` (fork failure) has **no test**. Inducing it needs
  `RLIMIT_NPROC`, which core Perl cannot set (`POSIX` does not export `setrlimit`, and
  `BSD::Resource` is not core). The `-1` path is exercised indirectly — the two adapters
  branch on it — but not directly asserted. Stated as an uncovered path rather than left
  to be discovered from a coverage count.

### Step 3: Minimal implementation
- **Planned**: `CWF::Common`: `@GIT_ENV_SCRUB` (module-private) and `capture_git` with the
  full contract as its header comment, folding in the retired copies' rationale. The new
  `@SOURCE_RULES` row. The `_find_git_captures` arm plus a call-site-granular exemption.
  One commit-sized unit for the D3 row and the three FR4 migrations; then the remaining
  copies one file per unit; then the two adapters.
- **Actual**: All of it landed.
  - `CWF::Common::capture_git` at `Common.pm:294-401`, in `run_quiet`'s register, with the
    contract as its header: both contexts, `-1`/`-2`, `$detail`, `$stdout` possibly partial
    and never `undef`, the accepted 127 collapse (naming the failed-`chdir` route as well
    as the failed-`exec` one), stderr and stdin dispositions. Both retired rationales are
    folded in: the drain-before-`close` deadlock property from `cwf-manage:74-78` and
    "a flag list is per-invocation and this is not" from `plan-round-resolve`.
    `@GIT_ENV_SCRUB` is a `my` lexical; `@EXPORT_OK` gains `capture_git` only.
  - `PerlConventions.pm` ROW 7 `git_capture_interpolation`, `exempt => sub { 0 }`, `fix`
    citing `docs/conventions/perl.md`.
  - `_find_git_captures` gains one arm matching `capture_git`, `capture_git_soft` and
    `capture_git_lines` with a literal path-emitting first argument, with or without a
    leading `\%opt`. `%GIT_Z_CALL_EXEMPT` is keyed on **file and call text**, two entries,
    each with its reason.
  - The three FR4 migrations with their caller dispositions: `branch_exists` returns
    `undef` on `$code != 0` and all four `task-workflow.d/delete` callers refuse rather
    than read it as absent (`die_err` at the two safety checks, `die_partial` at the two
    cleanup steps, because cleanup has already removed things by then); `tag_at` returns
    `{ status => 'error' }` naming `$code` and `$detail` when `tag -l` cannot be read;
    `delete:167` becomes a list-form `rev-parse` with `$code` checked before `$sha` is used.
  - Six copies retired: `alignment-resolve`, `plan-round-resolve` (whose 10 call sites each
    gained `stderr => 'discard'`, and whose `@GIT_ENV_SCRUB` moved to `CWF::Common`),
    `plan-mechanical-check` (`capture_git_z`, with its `-1` warn moved to both call sites),
    `security-review-changeset` ×2 and `cwf-manage` ×1 as delegating adapters.
  - `cwf-detect-merges` untouched, per owner decision 2.
- **Deviation**: **The commit-sized units were not committed separately.** Everything landed
  as one working tree and is committed as one checkpoint. The gate the plan wanted from
  the split — that each unit passes `prove -r t/` and `cwf-manage validate` alone — was
  therefore never demonstrated per unit; only the final state is green. The one ordering
  hazard the split existed to avoid (the D3 rule row landing before its three sites, leaving
  `validate` red in between) does not survive into the history, because no intermediate
  commit exists to be red. What is lost is bisectability, not correctness.
- **Deviation, second**: `plan-round-resolve` and `cwf-manage` each lost a now-unused
  `use POSIX ();` — the only POSIX users in those files were the deleted fork bodies.
  Not named in the plan's Files-to-Modify inventory, and mechanical.

### Step 4: Refactor green
- **Planned**: Delete each local definition only after its callers or adapter are in place;
  apply decision 3's three renames; sweep for `capture_git_z` and `git_capture` with an
  **unconditional zero** expected and no exclusions.
- **Actual**: All three renames applied — `cwf-manage`'s adapter to `capture_git_lines`
  with its four call sites, and the test-local helper to `git_out` in `t/checkpoint-anchor.t`
  (4 occurrences) and `t/security-review-changeset.t` (15). `t/cwf-manage-git-capture.t`
  renamed `t/cwf-manage-describe-version.t` via `git mv`, its two capture subtests replaced
  by three that assert the **adapter's shape** rather than the capture contract (arrayref
  of chomped lines, the arrayref on the failure path too, and the empty-list-on-empty-output
  shape `find_git_root`'s `$cd->[0] // ''` depends on).
  The sweep — `grep -rnE '\bgit_capture\b|\bcapture_git_z\b' .cwf/ t/` — returns **zero**
  with no exclusion list.
- **Deviation**: one wording change was forced by the sweep itself. A first draft of
  `capture_git_lines`' header explained the rename by naming the retired spelling, which
  made the unconditional sweep non-zero on a comment. The sentence was rewritten to say
  what changed without spelling the dead name. Worth recording because it is the cost of
  an exemption-free sweep, and it is a cheap one.

### Step 5: Documentation
- **Planned**: extend `docs/conventions/perl.md` `## Convention` and `## Enforcement` and
  shorten the over-length `**Summary**`; the FR10 edit to `.cwf/docs/skills/security-review.md`;
  `CHANGELOG.md` / `BACKLOG.md`.
- **Actual**: `perl.md` gains a **Capturing git** bullet under `## Convention` (the shell
  hazard in both quoting states, the decoded-status defect, the no-policy rule, the
  delegating-adapter carve-out and the one recorded exception) and two `## Enforcement`
  bullets (row 7 with its anchoring measurement and both residuals; the `-z` arm with the
  call-site-granular exemption set and why it is not file-keyed). The `**Summary**` is
  rewritten to 188 characters, under the 200 cap it previously exceeded.
  `security-review.md` § FR4(a): the definition now names a capture alongside
  `system($string)`; the anti-pattern block carries all three spellings; **the false
  parenthetical is gone**, replaced by a sentence naming the three real instances CWF
  carried and saying plainly that the earlier claim was wrong; and a final bullet states
  that detection is by review — the validator scans only `.cwf/scripts` and `.cwf/lib/CWF`
  and only git-anchored captures, so a consumer's own Perl is never scanned.
  `CHANGELOG.md` gains the Task 272 entry.
- **Deviation, and it is the substantive one**: the plan said to retire "any related backlog
  item". Three matched, and **one of the three was retired and then put back**:
  - Retired: *Hoist the no-shell `capture_git` primitive* — delivered.
  - Retired, with a note recording the narrowing: *Nothing detects the seventh interpolated
    backtick* — the row is anchored on `git`, so the class it names is only partly covered.
  - **Retired, then reversed**: *security-review-changeset captures git with none of the
    hardening the other two call sites apply*. Retiring it was an overclaim. That entry's
    body is mostly about the in-repo `.gitattributes` routes — `diff.<d>.command`,
    `diff.<d>.textconv` surviving `--no-ext-diff`, and `filter.<f>.clean` making a changed
    file read as clean — and those are closed by **per-invocation flags**
    (`--no-ext-diff`, `--no-textconv`, a pinned `core.attributesFile`), not by a capture
    primitive. This task closed the **environment** half only. The CHANGELOG block was
    removed and a replacement entry added to `BACKLOG.md` at High
    (*security-review-changeset diff invocations still lack the per-invocation attribute
    hardening*) stating exactly which half closed and which did not, and carrying the two
    open questions forward. Recorded here because retiring it would have made the residue
    invisible, which is the direction NFR5 forbids.

### Step 6: Validation
- **Planned**: `prove -r t/` green; `cwf-manage validate` OK with `script-hashes.json`
  updated in the same diff and edited scripts at their **recorded** mode; the detector
  probe as one claim (3 before, 0 after); the `-z` probe as two separate claims; the
  `alignment-resolve --phase=plan` check on the `perl` entry and the `defects:` header.
- **Actual**: all six, each run rather than reasoned about.
  - `prove -r t/`: **PASS**, 104 files, 1957 tests (1936 at Task 271's close).
  - `cwf-manage validate`: **OK**. Eleven `sha256` entries refreshed with `sha256sum` — a
    different implementation from the verifier's `Digest::SHA`, deliberately. No permission
    violation was reported at any point, so no mode was changed and none needed clamping.
    Pre-refresh verification: `git status --porcelain .cwf/` listed exactly the eleven
    files the eleven violations named, and nothing else.
  - **Detector probe**: before the migrations the row reported exactly three sites —
    `task-workflow.d/delete`, `Versioning.pm`, `TaskPath.pm` — and no others, reproducing
    D3's measurement including its claim that `PerlConventions.pm:545` is **not** matched
    by the anchored form. After: **zero**.
  - **`-z` probe (a)**, exemption list disabled: exactly the three named calls, all in
    `security-review-changeset` — `diff <anchor> -- <specs>` (×2, `:567` and `:639`) and
    `diff --numstat` (`:1563`). **(b)** with the list in place: **zero**.
  - `alignment-resolve --phase=plan`: the `perl` entry is emitted (18 entries, 0 dropped)
    and the `defects:` header no longer names `perl`. The one remaining defect is
    `central-template-pool (applies-when-truncated)`, pre-existing and unrelated.
- **Deviation**: **the validator caught the plan's own code block.** `d-implementation-plan.md`
  specified `split /\n/` in the `capture_git_lines` adapter, which is exactly what ROW 5
  (`line_model`, Task 266) forbids, and `cwf-manage` is not in `%LINE_MODEL_EXEMPT`. The
  adapter now uses `split /^/` followed by `chomp`, which is literally what `<$fh>` + `chomp`
  did, needs no exemption entry, and additionally handles a final line with no terminator —
  which the planned form only handled by accident. Taking the exemption instead would have
  cost `cwf-manage` its line-model rule file-wide to buy nothing.

## Blockers Encountered

None. Four things were caught and closed in flight rather than blocking:

1. A brace-delimited `qr{}` with `[^}\n]` inside it — Perl counts balanced braces, so the
   class terminated the pattern. Escaped to `[^\}\n]`.
2. ROW 5 firing on the adapter, above.
3. The comment that reintroduced the swept name, under Step 4.
4. The backlog over-retirement, under Step 5.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

Nothing planned was deferred. Two things are **recorded as not covered** rather than
deferred silently: the `$code == -1` fork-failure path has no direct test (Step 2), and the
per-invocation `.gitattributes` hardening for `security-review-changeset`'s diff calls is a
new BACKLOG entry rather than a claim (Step 5). Both were already out of this task's scope;
what changed is that neither is now implied to be done.

## Changeset Review — implementation-exec

All five launched, all five captured, all five `findings`. `changeset-context: present`.
Reports are in the per-task scratch dir; this build preserves changeset reports there
rather than under the task directory (only the plan-review family is preserved in-repo).

## Review: implementation-exec

### Security Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-272/security-review-output-implementation-exec.out`

### Best-Practice Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-272/best-practice-review-output-implementation-exec.out`

### Improvements Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-272/improvements-review-output-implementation-exec.out`

### Robustness Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-272/robustness-review-output-implementation-exec.out`

### Misalignment Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-272/misalignment-review-output-implementation-exec.out`

### Disposition of the findings

**The round found a real security defect, and it was the one nobody had reasoned about.**
`@GIT_ENV_SCRUB` was taken verbatim from `plan-round-resolve:302` and inherited that list's
gap: **`GIT_CONFIG_PARAMETERS` was not in it**. It is a third spelling of the injection the
list exists to stop, and the reviewer's reproduction was confirmed independently here
before the fix — `GIT_CONFIG_PARAMETERS="'cwf.probe=injected'"` reached the child through
`capture_git` and set the key. With `diff.external` it substitutes the diff body, and this
task had just routed `security-review-changeset`'s changeset capture through the same
function, so the reachable target was **the artefact the exec reviewers judge**. Added, with
a test asserting it against real git and a control proving the vector is live on this git
(so a pass is the scrub working, not the vector being absent).

Fixed in this phase, each with its own test or probe where one applies:

| # | Finding | Raised by | Fix |
|---|---|---|---|
| 1 | `GIT_CONFIG_PARAMETERS` unscrubbed | security | added to `@GIT_ENV_SCRUB`; two tests (stub + real git with a control) |
| 2 | Row 7 blind to `${name}` | security, robustness | sigil class is `[\$\@][\w\{]`; TC-13e covers both spellings |
| 3 | `-z` arm blind to a nested-brace `%opt` | security, robustness | option-hash matcher tolerates one nesting level; TC-14e |
| 4 | Unchecked `open(STDIN)` / `open(STDERR)` in the child | security, best-practice | `or POSIX::_exit(127)` on both — a regression against the retired `cwf-manage` copy |
| 5 | `$opt->{stderr} \|\| 'inherit'` | robustness, best-practice | definedness test; a subtest asserts `''`, `0` and `'0'` all croak |
| 6 | `each` on a caller-owned hashref | security, robustness | `keys` — no shared iterator state |
| 7 | Option injection not distinguished from shell injection | security | stated at the contract: execvp does not decide operand-versus-flag |
| 8 | `TaskPath.pm:962`'s stale security comment | security, improvements | corrected — names the glob defect, records that the backtick half closed |
| 9 | `git_in` in the new test file used an interpolating backtick with **unquoted** `@args` | security, misalignment, best-practice | converted to the list-form pipe open its sibling test files use |
| 10 | `git-path-output.md` names one exemption home; this change made two | misalignment | both are now named there, with how each is keyed |
| 11 | "three entries" vs two entries covering three call sites | misalignment | counts corrected in both the header and `perl.md` |
| 12 | The `-z` arm's second residual (subcommand must be **first**) undocumented | best-practice | stated at the arm and in `perl.md` |
| 13 | FR4(a) erratum was audit text in an instructive slot | best-practice | trimmed to the half that does instructive work |
| 14 | Chained `eq` key check; stacked `or die … unless` | best-practice | lookup hash; unstacked |

Recorded rather than fixed, each with its reason:

- **Three post-census copies of the retired body** (`status-aggregator-v2.0`/`-v2.1`,
  `Validate::Consistency`) — raised by improvements, and correct. They were created by
  Task 271, *after* this task's census, and each carries the unchecked-`$?` defect. New
  BACKLOG entry at High naming all three sites and the one-line delegation. Not folded in
  because doing so after this phase's review round had run would ship three unreviewed
  migrations. **The CHANGELOG census claim was narrowed** to say what it measured rather
  than implying completeness — which was the reviewer's actual ask.
- **The remote-facing command hooks** (`GIT_SSH_COMMAND`, `GIT_SSH`, `GIT_PROXY_COMMAND`,
  `GIT_ASKPASS`, `GIT_ALTERNATE_OBJECT_DIRECTORIES`) — also raised by security, alongside
  the gap that *was* closed. `c-design-plan.md` D7 put `GIT_SSH_COMMAND` out of scope
  explicitly, and the same reasoning covers the others: unlike the config names, these are
  how a user legitimately configures a transport, so scrubbing them breaks a working
  remote rather than hardening it. New BACKLOG entry at Medium with the three questions to
  settle. `GIT_CONFIG_PARAMETERS` was treated differently *because* it is the same class as
  the names already enumerated — the distinction is stated at `@GIT_ENV_SCRUB`.
- **`branch_exists` still uses the `--list` glob** — improvements is right that the
  prefix-collision half survives, and it gates a branch deletion. The standing BACKLOG
  entry covering it was **rewritten** rather than left verbatim: retitled to name only the
  glob, status "Half closed by Task 272", with the exact-match `rev-parse` target and the
  `parent_branch_ancestry` comment that depends on the outcome. Same discipline as the
  entry retired-then-reversed under Step 5.
- **`plan-round-resolve` repeats `stderr => 'discard'` at ten sites** (improvements 4) and
  **six sites spell out the default `inherit`** (improvements 5). Both are the design's
  explicit instruction — D5: "Every Migration Map row states the value it passes" — so
  changing them is a design reversal, not an exec decision. The point that a per-invocation
  option is one a new call site loses by omission is the same argument D7 made for the
  scrub and answered the other way; worth the owner's attention, not mine.
- **`security-review-changeset`'s adapter is an exact homonym of the shared function**
  (best-practice 4). A sharper version of the objection that produced owner decision 3:
  that decision retired a *near*-homograph, and this is an exact one. `capture_git_abort`
  would match the file's own `capture_git_<policy>` form. Left as-is because the name is
  owner decision 1 and changing it touches twelve call sites — surfaced for the owner
  rather than decided here.
- **Three capture idioms left in `delete` and `cwf-manage`** (misalignment 3), including
  `cwf-manage:250`'s `resolve_sha` returning `undef` from a failed `rev-parse`. None
  interpolates, so no requirement reaches them; the `resolve_sha` case is named in the new
  BACKLOG entry because it is the same unchecked-status defect.
- **`delete:139` and `:270`** read non-interpolating backticks without a status check
  (robustness, note). Both fail safe. `Common.pm:91`/`:97`/`:258` and `Versioning.pm:271`
  are the same class and were already recorded as deferred in the plan; these two join them
  as known rather than as new.
- **`return undef` in `branch_exists`** (best-practice 3) — kept for its documentary
  value, with the scalar-context restriction now stated in the contract comment.

Re-verified after the fixes: `prove -r t/` **PASS** (104 files, **1961** tests),
`cwf-manage validate` **OK**, detector probe **0**, `-z` probe **3 / 0**, and the
`GIT_CONFIG_PARAMETERS` probe now reports the key absent from the child.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
**This phase was closed the wrong way, twice, and both failures were silent.**

1. The checkpoint was a hand-written `git commit` instead of
   `cwf-checkpoint-commit <task-path> f "<why>"`. The commit looked identical in `git log`;
   what was missing was the **Review Anchor** that helper writes into the *next* phase's
   file. Without it, `g`'s changeset was computed against the `a-task-plan.md` baseline,
   widened to the whole task, breached the review cap, deferred its own new code, and the
   round had to be re-run.
2. The lens sections in this file were written as `### Security Review` and siblings,
   nested under a self-invented `## Changeset Review — implementation-exec` umbrella. The
   skill gives them as `##`. `CWF::TaskState` matches `^## (.+?) Review$`
   (`TaskState.pm:1839`), so every `**State**:` line was invisible and this phase read as
   having produced no review evidence after five reviewers had run and reported. Caught
   only because the Task 267 closure gate refused to close `g`.

The `###`→`##` correction rides in `g`'s checkpoint rather than this one, because `g`'s
anchor names this commit's sha. This phase's own checkpoint therefore still holds the
broken headings — accepted deliberately rather than rewritten.

**Technical**: the security reviewer's `GIT_CONFIG_PARAMETERS` finding was correct,
non-obvious and reached a real path. Verifying it with a control before accepting it cost
little and was the right handling. Full account: `j-retrospective.md` § "Process failure —
what NOT to do".
