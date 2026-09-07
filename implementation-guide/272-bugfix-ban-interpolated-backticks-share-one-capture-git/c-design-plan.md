# Ban interpolated backticks, share one capture_git - Design
**Task**: 272 (bugfix)

## Task Reference
- **Task ID**: internal-272
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/272-ban-interpolated-backticks-share-one-capture-git
- **Template Version**: 2.1
- **Review Anchor**: d9761287fbd32e5a86c76fc8574044d3b98ded69
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for Ban interpolated backticks, share one capture_git.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Resolved Owner Decisions (design round)

1. **The `-z` rule gains the new call form, and three legitimate calls are exempted by
   name.** See D6 for the measurement and the three entries.
2. **The git environment scrub is unconditional — no flag.** See D7. This deviates from
   FR3's "byte for byte" for the six callers that do not scrub today, in the safe
   direction, with the owner's agreement.

## Key Decisions

### D1 — Extend the existing primitive; do not introduce a parallel one

- **Decision**: The shared entry point is `CWF::Common::capture_git`, written as the
  output-capturing sibling of `CWF::Common::run_quiet` (`Common.pm:279`) and sharing its
  child-exit convention (`POSIX::_exit` after a failed `exec`, Task 159). `run_quiet`
  keeps its signature and its callers.
- **Rationale**: `run_quiet` already solves the hard half — list-form spawn, no shell, and
  a list-context `($code, $raw_status)` return documented precisely so a caller can tell
  signal death from exit 0. The only reason it is not already the answer is that it
  discards output. A fresh contract beside it would be an eighth encoding by a new route.
- **Trade-offs**: Two functions rather than one generalised runner. Rejected expressing
  `run_quiet` in terms of `capture_git`: it rewrites a working function with live callers
  for no behavioural gain, and Reversibility favours adding beside over rewriting beneath.

### D2 — Git-specific, named for the majority spelling

- **Decision**: `capture_git(\%opt, @args)` prepends `git` itself. It is not a general
  command capture.
- **Rationale**: all seven retired copies are git-specific, and FR8's `-z` check is
  textual — with `git` implied the subcommand is `$args[0]`, which a rule can match. A
  general `capture('git', …)` puts a variable number of tokens before the subcommand.
- **Name, corrected from the first draft**: `capture_git` is the majority spelling in the
  tree — 27 call sites across five files (`plan-round-resolve`, `security-review-changeset`,
  `alignment-resolve`, `cwf-detect-merges`, `plan-mechanical-check`) — against 5 uses of
  `git_capture`, all inside `cwf-manage`, the one file being retired. It is also the name
  in this task's title, branch, `a-task-plan.md` and `b-requirements-plan.md`, and it is
  verb-first like its sibling `run_quiet`. The first draft chose the minority spelling and
  argued "keeps the diff legible", which points the other way by a factor of five.
- **Trade-offs**: a future non-git capture needs its own entry point. Accepted — no such
  caller exists.

### D3 — The detector anchors on `git`, and this narrows FR6

- **Decision**: The new `@SOURCE_RULES` row matches an interpolating capture **that also
  contains a `git` invocation**, in backtick and interpolating-`qx` spellings. It does not
  match a non-git interpolating capture.
- **Rationale**: measured, not judged. Candidates were run against the real scan roots
  through the module's own comment/POD stripping:

  | Candidate | Hits | Outcome |
  |---|---|---|
  | any interpolating capture | 11 (3 true, 8 false) | needs 8 exemptions — **fails FR7** |
  | anchored on `git` | 3 — exactly the three known sites | **empty exemption set** |
  | interpolating `qx` | 0 | no `qx` in the roots today |

  The eight false positives are real code that must keep working: backticked `$tok` /
  `$sym` prose in `plan-mechanical-check` message strings (`:298`, `:299`, `:305`, `:364`),
  the same shape at `PerlConventions.pm:268`, `` `$file->{path}` `` in two
  `context-inheritance` print templates, and the existing rule's own regex literal at
  `PerlConventions.pm:545`. The stripper removes comments and POD but not string literals,
  so none can be stripped away.
- **`PerlConventions.pm:545` specifically**: it is a backticked, `git`-containing,
  interpolating literal, so it is a candidate for matching even the anchored pattern. The
  measurement answers it — it appears in the unanchored hit list and **not** in the
  anchored one. Verified rather than assumed, because a rule matching its own source is
  the trap this table's row-1 comment already records twice.
- **This narrows FR6 and is surfaced, not absorbed.** A non-git interpolating capture —
  `` `foo $bar` `` — is not reported. The alternative costs an eight-entry exemption list,
  which FR7 forbids.
- **Residual, stated**: `AgentScope.pm:209`'s lone escaped backtick fires neither
  candidate, because the pattern is line-bounded and requires an unescaped sigil.

### D4 — Operational dispositions stay at the call site; caller misuse is reported

- **Decision**: `capture_git` makes no policy about a git failure — no `die`, no `exit`
  about an operational outcome. It **does** `croak` on an unrecognised `%opt` key.
- **Rationale**: FR2, and the callers genuinely disagree — `security-review-changeset`
  aborts, `plan-mechanical-check` and `alignment-resolve` degrade, `cwf-detect-merges` must
  never abort. A `fatal => 1` option would move seven judgements into one place and then
  need a flag to tell them apart.
- **Why the `croak` carve-out**: an unrecognised key is a programming error, not an
  operational outcome, and a silently-ignored `%opt` typo is the named cost of a
  named-argument hash. The first draft's blanket "no `croak`" banned the one report that
  belongs inside the function. Operational fatality and caller misuse are different
  decisions and are now separated.

### D5 — Stderr is a per-call choice, and the default preserves the majority

- **Decision**: `%opt` carries `stderr => 'inherit' | 'discard'`, default `inherit`. Every
  Migration Map row states the value it passes. The **merge** (`2>&1`) variant is *not*
  implemented.
- **Rationale, correcting both the first draft and a claim in `b-requirements-plan.md`**:
  the requirements assert "Every capture above suppresses or redirects stderr inside the
  command string". That is false. Measured at source:
  - **Inherit today (4)**: `alignment-resolve:646`, `plan-mechanical-check:386`,
    `security-review-changeset:733`, `security-review-changeset:762` — bare
    `open(my $fh, '-|', 'git', @args)`, no redirect. Git's diagnostics reach the helper's
    stderr.
  - **Discard today (3)**: `cwf-detect-merges:41`, `plan-round-resolve:516`,
    `cwf-manage:79` — fork and reopen `STDERR` on `/dev/null`.

  So no single default preserves all seven, and the first draft's unconditional
  `/dev/null` would have silenced four — including `security-review-changeset`, whose
  abort path prints only a numeric status, making git's own `fatal: bad revision …` the
  entire diagnosis of whether an anchor is misconfigured or tampered with. Discarding it
  is smoothing a security signal, which NFR5 forbids.
- **The merge variant stays deferred**, and the reasoning that survives from the first
  draft is only this: its two dependants (`checkpoints-branch-manager:23`,
  `context-manager.d/location:14`) are in the bootstrap set this task does not migrate, so
  it would ship with no caller. The trigger for adding it is the first migrating caller
  that needs it.

### D6 — The `-z` arm, measured in both directions

- **Decision**: `_find_git_captures` (`:529`) gains one arm matching the shared call form.
  The `return unless $is_script` gate at `:454` is **left in place**. Three existing calls
  are exempted by name.
- **Coverage is preserved**: every path-emitting caller that migrates is a script. The two
  `.pm` sites that migrate run `tag -l` and `branch --list`, neither in `$PATH_CMDS`
  (`:354`). The new `@SOURCE_RULES` row is walked at `:419`, **before** the `$is_script`
  gate, so D3's rule still reaches `Versioning.pm` and `TaskPath.pm`.
- **The first draft measured only that direction. Measuring the other**: once a call
  carries a quoted literal subcommand, calls invisible today become visible. Ten
  path-emitting capture calls will carry one; seven already pass `-z`; **three do not**:

  | Site | Call | Disposition |
  |---|---|---|
  | `security-review-changeset:567` | `diff <anchor> -- <specs>` | **exempt** — captures a patch body; no path list is parsed |
  | `security-review-changeset:639` | `diff …` | **exempt** — same |
  | `security-review-changeset:1563` | `diff --numstat <anchor> …` | **exempt** — `count_production_lines` reads only the two numeric columns, and `:1566` documents why quoting cannot misclassify |

  None is a defect; each is a boundary its own code states. They are recorded in the
  `git_z` rule's exemption list with those reasons — a source edit visible in review, the
  idiom `@GRANDFATHERED` already uses. **This is the cost of the arm, accepted by the
  owner**: three named exemptions buy continued `-z` enforcement through the new call form.
- **Residual, stated to D3's standard**: the arm matches a **literal** first argument. A
  caller that assembles `my @args = ('ls-files', @rest); capture_git({}, @args);` is
  invisible to it and the `-z` guarantee lapses with no signal. Accepted as the generic
  limit of a regex rule standing in for a parser; recorded rather than discovered later.
- **Not lifting the gate** is a separate widening with its own false-positive surface, out
  of scope here. This is not a claim that `.pm` files are safe — only that this migration
  moves nothing into that blind spot.

### D7 — The environment scrub is unconditional

- **Decision**: `capture_git` always scrubs the git environment. `@GIT_ENV_SCRUB` moves
  from `plan-round-resolve:302` into `CWF::Common` as the single owner of the list. There
  is no `scrub` option.
- **The set is enumerated, never a glob.** The first draft wrote "drop `GIT_*`", which is
  wrong in both directions: read literally it also drops `GIT_DIR`, `GIT_WORK_TREE` and
  `GIT_INDEX_FILE`, changing which repository the child operates on — a correctness break,
  not a hardening — and read as the existing list it omits vectors the phrase promises.
  The set is the seven names already enumerated at `plan-round-resolve:302`
  (`GIT_EXTERNAL_DIFF`, `GIT_PAGER`, `GIT_CONFIG_COUNT`, `GIT_CONFIG_GLOBAL`,
  `GIT_CONFIG_SYSTEM`, `GIT_CONFIG`, `GIT_ATTR_NOSYSTEM`) plus the numbered
  `GIT_CONFIG_KEY_n` / `GIT_CONFIG_VALUE_n` sweep. Whether `GIT_SSH_COMMAND` joins them is
  **out of scope** — widening the list is a change to a security control that deserves its
  own reasoning, not a side effect of a refactor.
- **Rationale**: `GIT_EXTERNAL_DIFF` makes git run an arbitrary program on a `diff`, and
  `GIT_CONFIG_COUNT`/`GIT_CONFIG_KEY_n` inject arbitrary config into any invocation. The
  copy this contract is taken from scrubs unconditionally and says the choice is
  deliberate. An opt-in flag turns a standing control into one a call site loses by
  omission, with nothing detecting the omission — fail-open, and `plan-round-resolve`'s
  eleven calls would each have had to remember it.
- **Deviation, owner-approved**: the six callers that do not scrub today gain the scrub.
  This is a departure from FR3's "byte for byte", in the safe direction, and `env` remains
  available for a caller that must set something back (`plan-round-resolve:830` sets
  `GIT_ATTR_NOSYSTEM` this way, after the scrub, and keeps doing so).

## System Design

### Component Overview

- **`CWF::Common::capture_git`** — the single git-capture entry point, and `@GIT_ENV_SCRUB`
  alongside it. Spawns `git @args` with no shell, captures stdout as raw bytes, decodes the
  child's status, returns. Knows nothing about what a failure means.
- **`CWF::Common`'s three existing shell captures stay.** `find_git_root` (`:91`, `:97`)
  and `resolve_head_sha` (`:258`) keep their backticks: they interpolate nothing, so FR4
  does not reach them, and `find_git_root` is itself part of how a module locates the repo.
  Stated so the next reader does not have to re-derive why a module holding the canonical
  capture also holds three non-canonical ones. Converting them is a candidate follow-up.
- **`CWF::Validate::PerlConventions`** — one new `@SOURCE_RULES` row (D3), one new arm and
  three named exemptions in the `git_z` machinery (D6). Unchanged in shape.
- **The seven retired copies** — deleted, callers rewired, each keeping its own disposition.
- **`docs/conventions/perl.md`** — gains the convention the new rule's `fix` message cites,
  with an `## Index Entry` block so `alignment-resolve` emits it (FR9).
- **`.cwf/docs/skills/security-review.md`** — FR4(a) gains the interpolating-capture
  spelling and loses the false parenthetical (FR10). The added text must **not** imply
  automated detection: the new rule scans only `.cwf/scripts` and `.cwf/lib/CWF`, and after
  D3 only git-anchored captures. NFR4's stated-limits wording is reused verbatim so a
  consumer does not infer their own Perl is scanned.

### Data Flow

1. Caller invokes `capture_git(\%opt, @args)`; unknown keys `croak` (D4).
2. `fork`; the child optionally `chdir`s, scrubs `@GIT_ENV_SCRUB` (D7), applies `env`
   **after** the scrub, sets stderr per `%opt` (D5), reopens stdin on `/dev/null`, and
   `exec`s `git @args` — arguments reach `execvp` directly, so no shell parses them. A
   failed `exec` leaves via `POSIX::_exit(127)`, skipping inherited `END` blocks.
3. The parent drains the pipe to EOF **before** `close`, so large output cannot deadlock —
   the property `cwf-manage:74-78` records.
4. `close`; the raw `$?` is decoded through `POSIX::WIFEXITED` / `WEXITSTATUS`.
5. The caller receives `($stdout, $code, $detail)` and applies its own disposition.

**Stdin is reopened on `/dev/null`**, matching `run_quiet` (`Common.pm:284`). Today's
backtick and list-form captures inherit it, and no git command here reads stdin — but
`cwf-detect-merges` runs under `cwf-manage` and the hooks are fed harness JSON on stdin,
which a git child must not be able to consume. Stated because the sibling specifies it and
a silent divergence would be the harder thing to notice.

### Interface Design

```
CWF::Common::capture_git(\%opt, @args) -> ($stdout, $code, $detail)

  %opt   chdir  => <path>              run the child there        (default: inherit)
         env    => \%vars              set in the child, AFTER the scrub
         stderr => 'inherit'|'discard' (default: 'inherit')
         <any other key>               croak — caller error

  $stdout  raw bytes, ':raw', never decoded, never undef
  $code    >= 0   the child exited with this status (WEXITSTATUS)
            -1    fork failed; the child never started
            -2    the child did not exit normally, or the pipe could not be closed
  $detail  undef on success; $! on -1; the signal number on a signalled child
```

- **`$code` is decoded, never shifted.** `$? >> 8` is 0 for a signal-killed child, which is
  the defect this task removes.
- **`$stdout` on each failure path, stated because callers differ**: `''` on `-1`;
  **possibly partial** on `-2` and on a non-zero exit. Never `undef`. The Migration Map
  names the rows that must discard it — `security-review-changeset:762` returns `('', 0)`
  today precisely because a truncated diff is worse than none, and that judgement moves to
  its call site rather than being lost.
- **`$detail` exists so a caller can still say why.** `cwf-manage:82` prints
  `"fork failed: $!"` today, and `$!` is a global that any intervening operation resets —
  a bare `-1` cannot reproduce that message. The third element carries the datum at the
  moment it is true.
- **Scalar context returns `$stdout`.** Stated because Perl does not close this contract on
  its own and `run_quiet` specifies both contexts in the same file: `my $out = capture_git(…)`
  is a plausible call, and binding the *exit code* to a variable named for the output
  would be a wrong value with no warning.
- **`\%opt` is first and mandatory**, from `plan-round-resolve:516`. `{}` is the common call.
- **The 127 collapse is accepted and documented at the definition**: a failed `exec` reports
  127, indistinguishable from git's own 127. Unavoidable across a fork boundary.

### Migration Map

Two sets, and the first draft carried only the second. Each row keeps its caller's
disposition; only the encoding changes, except where a column says otherwise.

**A — the three interpolating sites (the defect this task exists to fix, FR4)**

| Site | Today | After |
|---|---|---|
| `.cwf/lib/CWF/Versioning.pm:278` | `` `git tag -l '$version'` `` — single-quoted, a `'` escapes; exit status ignored, `""` read as "tag absent" | `capture_git({stderr=>'discard'}, 'tag', '-l', $version)`; absence distinguished from failure via `$code` |
| `.cwf/lib/CWF/TaskPath.pm:933` | `` `git branch --list '$branch'` `` — same | `capture_git({stderr=>'discard'}, 'branch', '--list', $branch)` |
| `.cwf/scripts/command-helpers/task-workflow.d/delete:167` | `` `git rev-parse $task_branch` `` — **unquoted**; whitespace splits, metacharacters execute; `$sha` interpolated into a `die_err` message unchecked | `capture_git({stderr=>'discard'}, 'rev-parse', $task_branch)`; `$code` checked before `$sha` is used |

`delete:167` already carries `use lib` and `CWF::Common` (`:19-24`), so nothing blocks it.
It was absent from the first draft entirely — a de-scope of the worst of the three.

**B — the seven retired capture copies (FR5)**

| Site | Today | After |
|---|---|---|
| `alignment-resolve:646` | `('', -1)` / `($?>>8)\|\|1`; stderr inherited | `stderr=>'inherit'`; `$code < 0` or non-zero → disable filtering, as now |
| `cwf-detect-merges:41` | raw `$?`, undecoded; stderr discarded | `stderr=>'discard'`; `$code` checked; never aborts (D4) |
| `plan-round-resolve:516` | already correct; scrubs; stderr discarded | `stderr=>'discard'`; scrub now unconditional (D7), so the 11 call sites need no flag |
| `plan-mechanical-check:386` | `(undef,-1)` + warn; stderr inherited | `stderr=>'inherit'`; warn on `-1`, degrade as now |
| `security-review-changeset:733` | `exit 1` inside; stderr inherited | `stderr=>'inherit'`; `exit 1` at the call site, printing `$detail` |
| `security-review-changeset:762` | `('', 0)` soft; stderr inherited | `stderr=>'inherit'`; call site maps to `($out, $code == 0)` **and discards `$out` on failure**, preserving today's refusal to return a partial diff |
| `cwf-manage:79` | `(\@chomped,$code)` + `die_msg`; stderr discarded | `stderr=>'discard'`; `die_msg("… $detail")` at the call site; caller splits lines |

**Not migrating**: `stop-uncommitted-changes-warning:20` was named in the first draft's D6
rationale. It has no fork copy — one non-interpolating backtick — so no requirement reaches
it, and it keeps its current form. The bootstrap set (`checkpoints-branch-manager:15,23`,
`task-stack:14`, `context-manager.d/location:14`) likewise, per `b-requirements-plan.md`.

## Constraints
- Perl core only; `POSIX` is core. Perl::Critic is not core, which is why the detector is
  a bespoke rule row rather than a policy.
- Scan roots unchanged: `.cwf/scripts` (including `hooks/`) and `.cwf/lib/CWF`.
- `PERL5OPT=-CDSLA` sets process-wide layers, so the capture handle is explicitly `:raw`.
- Recorded permissions are a ceiling; edited scripts return to their recorded mode, and
  every edited hashed file gets its manifest entry updated in-diff.
- Out of scope, restated in full: **no git pre-commit hook**, **no GitHub Actions
  workflow**, **no lifting of the `$is_script` gate** (D6), **no widening of the scrub set**
  (D7), and **no conversion of `Common.pm`'s three non-interpolating captures**.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — No.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — Triggered; unchanged since `a-task-plan.md`.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — No.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition — No.

**Outcome**: 1 of 5. No decomposition.

## Validation
- [ ] Design review completed — one round, five lenses, 25 findings.
- [ ] Integration points verified: `run_quiet` unchanged and its callers untouched;
      `_find_git_captures` still reports every path-emitting call it reports today, and its
      three new reports are exempted by name.
- [ ] Deviations from `b-requirements-plan.md`, each accepted here rather than absorbed:
      **D3** narrows FR6 to git-anchored captures (evidence in D3);
      **D5** implements `inherit`/`discard` and defers only the merge variant, and
      **corrects a false claim in the b-file** that every capture redirects stderr;
      **D7** deviates from FR3's "byte for byte" for six callers, owner-approved.

## Plan Review — design

Plan revision reviewed: `98b333d13f2700c6d6e81f504e4310b8ee43ae83`
Run key: `98b333d13f27`

### Security Review

**State**: findings

Summary: the shared git runner turns an env scrub one migrated caller performs unconditionally into an off-by-default flag, re-opening a GIT_EXTERNAL_DIFF/GIT_CONFIG command-execution path, and it discards child stderr that four migrated callers pass through today, silencing the diagnostic behind a failed security-review changeset build

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/design/98b333d13f27/security.md`

### Best-Practice Review

**State**: findings

Summary: the shared git-capture design drops the fork-failure errno its current caller prints and names no signal, leaves scalar-context behaviour unspecified where the sibling function specifies it, lets a mistyped option key silently skip the environment scrub because the function may not report caller misuse, and records no evasion residual for the new detector arm that assumes a literal subcommand

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/design/98b333d13f27/best-practice.md`

### Improvements Review

**State**: findings

Summary: the shared capture is named against the tree's majority spelling at a cost of ~22 needless call-site edits; the scrub option is specified as a GIT_* wildcard wider than the seven-name list it is copied from and, defaulting off, silently contradicts the migration map's claim that plan-round-resolve's eleven call sites are unchanged (dropping the option and always scrubbing is the smaller design, with the FR3 deviation surfaced); and D6 adds a hook migration no requirement asks for

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/design/98b333d13f27/improvements.md`

### Misalignment Review

**State**: findings

Summary: the design drops one of the three interpolating call sites it exists to fix and gives the other two no migration row, renames the shared function away from the spelling used at five of seven existing sites and in the task's own artefacts, and turns an unconditional git-environment scrub into an opt-in flag without saying who passes it

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/design/98b333d13f27/misalignment.md`

### Robustness Review

**State**: findings

Summary: making the migrated git calls textually visible to the existing -z validator will newly flag three diff captures that pass no -z, so the "ships clean, empty exemption set" criterion fails on a green build; sending child stderr to /dev/null unconditionally silences git's own error text at the four call sites that inherit it today, including the one that aborts; the git-environment scrub is made opt-in and default-off, so a hardening control that currently applies to every child is lost by omission; and the three interpolating sites the task exists to fix have no migration row at all, the unquoted rev-parse among them going unmentioned

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/design/98b333d13f27/robustness.md`

### Mechanical Reference Check

`plan-mechanical-check --plan-type=design` reported 0 findings.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design was implemented as written, with two corrections that the design document
deliberately still shows in its original form (a plan file records what was planned):

- **D7's scrub set is incomplete here.** It enumerates the list inherited verbatim from
  `plan-round-resolve` and therefore inherits its gap: `GIT_CONFIG_PARAMETERS` is missing.
  The shipped `@GIT_ENV_SCRUB` includes it. `GIT_CONFIG_PARAMETERS="'diff.external=…'"`
  sets the external diff driver, whose stdout *becomes* the diff — reachable through
  `security-review-changeset`.
- The delegating-adapter decision held: two adapters kept (`security-review-changeset`,
  `cwf-manage`), each 4–6 lines holding its own failure policy, with no `fork`, `exec` or
  `$?` arithmetic in either.

## Lessons Learned
Enumerating a security-relevant set by copying an existing enumeration copies its holes.
D7 named the scrub set by transcribing `plan-round-resolve`'s list rather than deriving it
from what a git child can be steered by, and the omission travelled with it. When a design
step is "adopt the existing list", the review question is not "is the transcription
faithful" but "was the original complete".
