# Normalise paths when preserving review reports - Design
**Task**: 316 (feature)

## Task Reference
- **Tracker ID**: internal-316
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/316-normalise-paths-when-preserving-review-reports
- **Template Version**: 2.2
- **Review Anchor**: 08882420ac772599f29d0214f729cbddd9c7f2b6
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Rewrite the private locations b- defines (L1 scratch parent, L2 repository root, L3 home,
L4 dashed home) in every preserved report and every v2.2 review-block summary, before
the body bound is taken, without weakening any existing check.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `.cwf/lib/CWF/ReportPreserve.pm`: changes. It gains the location resolver and the
  rewrite (D1), and `preserve_lens` rewrites the body before composing (D1). It is already
  the one writer both producers call, so one change point serves both (Simple, Correct).
- `.cwf/scripts/command-helpers/review-report-preserve`: changes. Its summary read
  (line 242) and its `source-diverged` suffix compare (line 301) take the rewritten body
  (D7, D8). The POD gains the new cause (D6).
- `.cwf/lib/CWF/ReviewCapture.pm`: stays. Its call to `preserve_lens`
  (`_preserve_at_capture`, line 507) gets the rewrite for free; its existing failure
  path already announces a refusal and leaves the report for the REDUCE (NFR5), and its
  `__WARN__` handler already routes a warning to the session (D6). No change is the
  simplest answer that meets b-.
- Tests under `t/`: change. `t/report-preserve.t` and `t/review-report-preserve.t` gain
  the cases b- lists (d- names them).
- `.cwf/security/script-hashes.json`: changes for the two edited hashed files.
- Review-report docs: change (D9).
- Found here, not named in a-: `CWF::SecurityReview::classify_dir` reads a preserved copy's
  verdict (line 516). It stays: the copy it reads is already rewritten, and D5 keeps
  verdict lines unchanged.
- Found here, not named in a-: `CWF::ActiveHours::encode_project_dir` (line 54) already
  implements the harness's directory-name encoding. It moves, unchanged, to
  `CWF::Common` beside `scratch_parent`, with its comment contrasting the two encodings.
  It leaves ActiveHours' `@EXPORT_OK`, and its three importers take it from
  `CWF::Common`: `ActiveHours.pm:374`, `t/active-hours.t:23` and `t/cwf-active-hours.t:24`.
  This gives one definition and one name for each dashed spelling, side by side, without
  loading ActiveHours' dependencies on the hand-back hook path (Simple). Both `.pm` files
  get hash refreshes.

### D1 — One rewrite, inside the one writer
- **Decision**: `CWF::ReportPreserve` gains two functions:
  - `private_locations($root)` resolves the location set for the repository root it is
    given, or returns a refusal cause (D6). It is not memoised: its result depends on the
    root, and the cost is one `getpwuid` and two `realpath` calls. `preserve_lens` passes
    `$run->{root}`, which `preserved_run_dir` already resolved (line 273), so a
    hand-back pays no second `git rev-parse`. `preserve_lens` takes an optional
    precomputed location list and resolves only when none is given. The helper resolves
    once up front and passes that list to every `preserve_lens` call, so the set its
    check approved is the set every write uses, and a warning is printed once per run.
  - `normalise_paths($octets, $locations)` is a pure function: octets in, octets out,
    with the locations passed in.
  `preserve_lens` calls both on the body before `compose_header`, so `body_bound` is
  taken over the rewritten bytes and both producers write the same bytes.
- **Rationale**: both producers already reach the disk through `preserve_lens`, so
  putting the rewrite there gives FR4 by construction. Passing the locations in keeps the
  rewrite testable with any username (`jo.smith`, a `<user>-<more>` neighbour) without
  touching the host.
- **Trade-offs**: Simple and Correct over a little Efficient. One module grows by two
  small functions, and nothing new has to be kept in step.

### D2 — Sources of each location
- **L1**: `CWF::Common::scratch_parent($root)`. **L2**: `$root`, as `find_git_root`
  gave it to `preserved_run_dir`. Both are the derivations every CwF process already
  uses (Task 229), and neither reads `TMPDIR`.
- **Parity invariant**: the hook and the helper must derive the same location set.
  `getpwuid` and `realpath` are the inputs that could break it: a directory-service user
  whose user-database lookup the sandbox blocks, or a different mount view. Nothing leaks
  when parity breaks, because every path refuses. But the difference is deterministic, so
  every round on that host is blocked. The `location-undetermined` detail therefore names
  what the operator can act on ("the user database could not be read in this process"),
  and the D9 docs describe the case.
- **L3**: `(getpwuid($>))[7]`, the effective user's home from the user database (core
  Perl). The euid matches `$SCRATCH_BASE`'s. `HOME` is not read.
- **L4**: L3 in two spellings. One is CwF's (`/` → `-`), the same substitution
  `scratch_parent` applies at `Common.pm:139`. The other is the harness's,
  `encode_project_dir` (moved to `CWF::Common`): every character outside `[A-Za-z0-9]`
  becomes `-`. This was checked: `/home/<user>/dump/<sibling project A>` appears as
  `-home-<user>-dump-<sibling project A>` in the harness's projects directory. When the home
  holds no such character, the two spellings are equal.
- **Symlink spelling**: for L1 and L3, the `Cwd::realpath` spelling is added when it
  differs (macOS's `/private/tmp`, a home under `/var/home`). Both directories exist by
  construction: the scratch report lives under L1, and L3 is the user's own home. So a
  `realpath` failure on either is an anomaly, not an absent path. It refuses
  `location-undetermined`, with a detail naming the path, rather than silently dropping
  a spelling (D6). It is matched
  with the same replacement, and L4 is derived from both spellings of L3. L2 gets no
  realpath step: git already returns the resolved path, so it would never differ. The
  logical symlinked spelling of L2, the path the session started in, could only come from
  `PWD`, which NFR4 forbids, so it is added to b-'s Not covered list in the D9 docs.
- **Git environment** (b- Assumption): L2 comes from `git rev-parse`, which honours
  `GIT_DIR`. This adds no new dependency: `preserved_run_dir` already locates the task
  tree through the same root, so producers that saw different `GIT_DIR` values would
  already write to different trees. No AC3 git-environment variant is added; the
  dependency is stated in D9's docs.
- **Trade-offs**: Correct over Simple: the user-database home and the second L4
  spelling are each one more line, but without them the hook and the sandbox could
  disagree, or a dotted username would leak.

### D3 — Replacement forms
| Location | Followed by `/` | Otherwise |
|---|---|---|
| L1 scratch parent | `<scratch>/` | `<scratch>` |
| L2 repository root | `./` + the repo-relative path | `<repo>` |
| L3 home | `~/` | `~` |
| L4 dashed home | `-~` + rest of name | `-~` |

- `<scratch>` is the form CwF's own docs already use for the scratch parent. `~` is the
  shell's spelling of home. `./` keeps L2 a valid relative path.
- **Relative to the main checkout.** `find_git_root` returns the main checkout's root,
  even inside a worktree. A worktree path therefore becomes
  `./.claude/worktrees/<name>/…`, which is relative to the main checkout, not to the
  worktree. Nothing leaks; the D9 docs say "relative to the main checkout root".
- **No form joins its neighbours** (FR3, security). Every form is non-empty, and starts
  and ends with a character that is not whitespace, a backtick or a word character. A
  rewrite therefore cannot join the text on either side into a new verdict fence
  (`` ``` cwf-review ``), a closing fence or a `state:` line; a deleted L2 could. So
  the parsed verdict cannot change. The verdict-equality check in d-'s tests demonstrates
  this rather than a runtime guard, because `CWF::ReportPreserve` cannot import the
  verdict parser without closing a module cycle (noted at its line 415).
- **Idempotent** (FR2): no form contains a location. Every location is absolute, or for
  L4 begins with `-` and a name of at least one character, and no form does.
  **One stated exception**: `<scratch>/` ends in `>` + `/`, so a location directly after
  L1 (raw `L1/home/<user>`, which is a near miss the first time because it follows a
  name character) matches on a second pass. No call site applies the rewrite twice: D7
  and D8 each apply it once, to raw bytes. So the exception has no effect, and d- tests
  it as the stated exception, not as a defect.
- **Byte contract** (FR3): every form passes `record_free_text_ok`. None contains a
  backtick fence or `<!--`, a line break or an invisible character. Each form is shorter
  than what it replaces, except `<repo>` for a root shorter than six octets. A summary
  that a rewrite pushes over the 500-octet cap is refused by the existing rule, as b-
  allows.
- **Trade-offs**: Simple. Forms a reader already knows beat a new placeholder grammar.

### D4 — Matching
- **One alternation**, built from every spelling of every location, each literal passed
  through `quotemeta`. The order is longest first, and ties are broken by kind: repo,
  then scratch, home, dashed-home. So a dotfiles repository whose root is the home gives
  repo-relative paths. A single left-to-right pass therefore applies the longest-match
  rule (L2 inside L3, L4 inside L1) and never rewrites a replacement. Boundaries are
  zero-width lookarounds.
- **Name characters** are `[A-Za-z0-9._~+-]`: letters, digits, `.`, `_`, `~`, `+` and
  `-`. So `/home/<user>_old` is a near miss.
- **L1–L3 boundaries**:
  - On the left, the match must not follow a name character, so
    `/var/home/<user>` and `https://host/home/<user>` are near misses. A preceding `/`
    is allowed, so `file:///home/<user>` matches.
  - On the right, the match must not be followed by a name character, nor by `.`
    followed by a name character. So `/home/<user>.` at the end of a sentence matches,
    while `/home/<user>.old` and `/home/<user>-old` do not.
- **L4 boundaries**: on the left it must follow the start of input, a non-name
  character, `/` or the literal `cwf`. Those are the contexts the dashed home really
  occurs in: the harness's `projects/-home-…` and `$SCRATCH_BASE/-home-…` directories,
  and CwF's `cwf-home-…` scratch name. A short home such as `/root` gives L4 `-root`.
  Without the left boundary, that would rewrite `non-root` or `sort -u` in prose. This
  narrows b-'s "wherever it occurs" to the contexts a dashed path can take; the owner
  sees it at plan review. On the right it must be followed by `-`, `/`, a
  non-name character or the end of the input (`\z`), so `-home-<user>x` and
  `-home-<user>_x` are near misses. `-home-<user>-<more>` matches,
  and the over-match b- accepts is the case where `<user>-<more>` is another user.
- **Trade-offs**: Correct over Simple. The boundaries are what FR2's near misses need,
  and no simpler rule keeps them.

### D5 — Octets, not characters
- The rewrite works on octets with byte-string patterns. The locations are octet strings
  from the OS. Invalid UTF-8 in an `error` capture is passed through untouched, and no
  decode or encode step can fail.
- Verdict fields (`state`, `findings`, `security`) hold no paths, so the parsed verdict is
  unchanged (FR3). Only a `summary:` line or prose can change.

### D6 — Failure and warnings
- `private_locations` returns `(undef, 'location-undetermined', $detail)` in three
  cases:
  - L1 or L2 is unresolved;
  - L3 has no user-database entry, or is empty or relative;
  - `realpath` fails on L1 or L3 (D2).

  A location's set never silently shrinks.
  `preserve_lens` passes that through as its cause.
  - The hook's existing failure path announces it and leaves the report in scratch.
  - `review-report-preserve` calls `private_locations` once, at the top of its
    read-before-write section and before the summary read. On a refusal it refuses the
    whole run before any write: every lens refused `location-undetermined`, no block
    written, exit 3. The round cannot close.
  - No call site ever falls back to unrewritten bytes: not the summary, not the
    divergence compare, not `preserve_lens`.
  - The cause joins the closed vocabulary in the helper's POD.
- A home of `/` turns L3 and L4 off. `private_locations` `warn`s one line naming that.
  The hook's `__WARN__` handler sends it to the session, and the helper sends it to
  stderr.
- **Trade-offs**: Correct over Useful. Refusing blocks a round on a broken host, but a
  silent leak is unrecoverable.

### D7 — The `source-diverged` compare
- The helper compares the preserved copy's tail with `normalise_paths(scratch body)`.
  Otherwise every re-run over a rewritten copy would read as diverged.
- **Stated limit**: the rewrite is many-to-one. A scratch report that changed only from a
  path to its replacement form, or the reverse, is not detected as diverged. That is
  harmless: the committed bytes would be identical either way.
- **A round that straddles the change**: a hand-back copy written by the old code holds
  the raw body, so the new compare refuses it `source-diverged` whenever the body names a
  location. The recovery is a new round. The raw tail is never accepted, because that
  would commit unrewritten bytes. Only this task's own f- round can meet this, and the
  D9 docs state it.

### D8 — The summary in the v2.2 review block
- At line 242 the helper rewrites the scratch body before `verdict_summary`, so the
  `Summary:` line it writes into the phase file carries no location (FR1).
- v2.1 is not covered (b-).

### D9 — Documentation (FR5)
- Update these statements of verbatim preservation:
  - `.cwf/docs/glossary.md` § "preserved report", lines 322 and 337;
  - `.cwf/docs/skills/plan-review.md` § "Preserving the reports", the "What is committed
    is unread" paragraph and "copied without being read";
  - the header comment of `review-report-preserve`, line 26.
- Each updated statement names the four locations, the forms, and the Not-covered list
  from b-. The comments in `ReportPreserve.pm` that describe the copy as byte-exact say
  "byte-exact after path normalisation".
- The backlog entry "Normalise absolute paths when preserving a review report" is retired
  under this task at j-. Its "larger half", inspecting quoted content, is split into a
  new entry so it is not lost.

### Technology Stack
- Perl, core modules only: `Cwd` for `realpath`; `getpwuid` is built in.

## System Design
### Component Overview
- **`private_locations($root)`** (ReportPreserve): resolves L1–L4 and their spellings
  into an ordered list of `{ literal, kind }` entries (Interface Design), per call. Returns a refusal cause when a
  location is undetermined.
- **`normalise_paths($octets, $locs)`** (ReportPreserve): a pure, idempotent octet
  rewrite.
- **`preserve_lens`** (ReportPreserve): rewrites the body, then composes and writes as
  today.
- **`review-report-preserve`**: rewrites the scratch body for the summary and for the
  divergence compare.

### Data Flow
1. A reviewer's report reaches scratch (unchanged).
2. Hand-back: the hook calls `preserve_lens`, which calls `private_locations`, then
   `normalise_paths(body)`, then header + rewritten body, then `_write_once`.
3. The REDUCE runs `review-report-preserve`:
   - a lens with a hand-back copy has its suffix compared with the rewritten scratch body
     (D7);
   - any other lens goes through `preserve_lens` (step 2);
   - the summary is taken from the rewritten body (D8).
4. `body_bound` is computed over the file as written, so it covers the rewritten bytes,
   and every later check reads those bytes.

## Interface Design
### Functions
- `private_locations($root)` → `(\@locs, undef)` or `(undef, $cause, $detail)`. Each `@locs`
  entry is `{ literal => $octets, kind => 'scratch'|'repo'|'home'|'dashed-home' }`,
  ordered longest first, with ties broken by kind (D4).
- `normalise_paths($octets, \@locs)` → `$octets`. It never fails; undef in gives undef
  out.
- Both are exported from `CWF::ReportPreserve`.

### Data Models
None new. The round record and preserved-report formats are unchanged (b- Constraint).

## Constraints
- The body bound is taken after the rewrite, never before.
- No environment variable is read for a location, apart from git's own (D2).
- Perl core only. Hash refresh in the same commit for `ReportPreserve.pm`,
  `review-report-preserve`, `Common.pm` and `ActiveHours.pm`.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one function pair, two call sites, docs.
- [ ] **Risk**: Are there high-risk components that need isolation? No: the risk is covered by the FR3/FR4 tests.
- [ ] **Independence**: Can parts be worked on separately? No.

## Validation
- [ ] Design review completed
- [ ] Owner confirms the private-location list, the forms in D3 and the history decision (a-) before exec
- [ ] Integration points verified: `preserve_lens` callers (2), helper lines 242 and 301

## Review: design

Run key: `8ae960efddb9-1796046320`

### Improvements Review

**State**: no findings

Summary: path-rewrite design stays minimal: per-call location resolver replaces the memo, the shared encoder moves without a re-export, and no smaller option avoids hand-back-path dependencies or a drifting copy

### Misalignment Review

**State**: no findings

Summary: the path-rewrite design reuses the single report writer, the existing scratch-parent and git-root derivations and the moved harness directory encoder, with no re-export; last round's finding is applied

### Robustness Review

**State**: findings

Summary: a short home such as /root makes the dashed-home match a common token rewritten anywhere in prose (non-root, sort -u); the location set is re-resolved per lens, so the root-home warning repeats and the helper's up-front check does not fix the set its writes use

Report: `implementation-guide/316-feature-normalise-paths-when-preserving-review-reports/plan-reviews/design/8ae960efddb9-1796046320/robustness.md`

### Security Review

**State**: findings

Summary: a failed symlink resolution of the scratch or home path silently drops that spelling instead of refusing, so its resolved form is committed unrewritten wherever no hand-back copy exists to compare against

Report: `implementation-guide/316-feature-normalise-paths-when-preserving-review-reports/plan-reviews/design/8ae960efddb9-1796046320/security.md`

### Best-Practice Review

**State**: no findings

Summary: path-normalisation design follows the Perl sources: per-call location resolution, quoted literal alternation with lookaround boundaries, octet matching, core modules only, and refusal tuples matching the module's existing convention

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
