# Resolve tasks under repo paths with whitespace - Requirements
**Task**: 271 (bugfix)

## Task Reference
- **Task ID**: internal-271
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/271-resolve-tasks-under-repo-paths-with-whitespace
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for making CwF resolve and
enumerate tasks correctly when the checkout's absolute path contains characters
that `glob()` interprets — whitespace first among them.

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

## Relationship to the recorded backlog

This task subsumes the BACKLOG entry **"Sweep for `glob()` directory enumeration
(csh word-splitting class)"** (bugfix, Medium, from Task 238's retrospective).
`BACKLOG.md` already pairs the two and says whichever runs first owns the scan.
This task owns it. Two of that entry's three scope items are folded in below —
the sweep (FR2) and the per-site whitespace regression (FR5) — and its third,
the fail-closed rule for a derived value, is FR6. The entry is retired at
rollout, not re-derived; any remainder is stated in the retrospective.

The Task 238 precedent it cites is live in-tree: `t/taskpath.t:364-376` already
asserts that a space-containing base path yields the real task number rather
than 1. FR5 generalises that precedent rather than building a parallel one.

## Measured Evidence

Two measurements taken during this phase ground the requirements below. Scripts
preserved at `<scratch>/task-271/repro.pl` and `<scratch>/task-271/charclass.pl`.

**Repro at the library layer** — `CWF::TaskPath::enumerate_tasks` against two
identical two-task trees differing only in an ancestor directory name:

| Base path | Tasks found |
|---|---|
| `<tmp>/plain/repo/implementation-guide` | 2 |
| `<tmp>/my dir/repo/implementation-guide` | **0** |

This is the whole bug: the count silently becomes zero, and every caller reads
that as "not a CWF repo".

**Character class** — same fixture, one ancestor directory per candidate character:

| Character in ancestor dir | Result |
|---|---|
| space, tab | **broken** (word-split) |
| `[` `]`, `{` `}`, `\` | **broken** (interpreted as pattern syntax) |
| `*`, `?` | reported passing — but only because the literal path also matched the pattern it became |
| `~`, `$`, `'`, `"`, `(` `)` | passes |

The `*`/`?` rows are a coincidence of that fixture, not a guarantee. They are
the reason FR1's acceptance below requires a *discriminating* fixture rather
than a repeat of this one: a test that passes before the fix is testing the
wrong thing.

The requirement is therefore stated as "no character is interpreted", never as
a list of characters to escape.

## The two existing idioms, and which one is canonical

The repo already solves this problem twice, differently. This must be settled
here rather than left to the implementer, because "be consistent" is
unresolvable while two patterns exist:

- **`opendir`/`readdir`** — `.cwf/lib/CWF/Validate/Hooks.pm:79`,
  `.cwf/lib/CWF/TaskPath.pm:833` (the Task 238 fix), and
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit:246` (Task 254).
- **escape-then-glob** — `.cwf/scripts/command-helpers/alignment-resolve:335`,
  with a private `quote_glob` sub at line 337 escaping a fixed metacharacter
  class.

**`opendir`/`readdir` is canonical.** Escape-then-glob is an
allowlist-of-metacharacters defence and cannot satisfy FR1: its class omits
newline, so a directory name containing one is still word-split. Its
disposition is FR2's business, not a silent exception.

## Functional Requirements
### Core Features
- **FR1**: Task enumeration and resolution must not interpret any character in
  the paths they are given, by any parser. A tree that resolves under a
  space-free path must resolve identically under any ancestor directory name
  the filesystem permits.
  - **Acceptance (structural)**: no `glob()`, `bsd_glob()` or `<…>` call remains
    on the task-discovery or workflow-file-discovery path. This tests the
    absence of interpretation rather than a sample of characters, and it is the
    criterion that survives a character the fixture does not name.
  - **Acceptance (behavioural)**: for each character measured above — space,
    tab, `[`, `]`, `{`, `}`, `\`, `*`, `?` — a fixture yields the same task set
    as the space-free control. The `*` and `?` fixtures must be **discriminating**:
    constructed with sibling directories the pattern would also match, so a
    still-globbing implementation returns a *different* set and the test fails
    before the fix.
  - **No substituted surface**: any path- or slug-derived string interpolated
    into a regular expression is `\Q`-quoted, and an exact comparison uses `eq`
    rather than a pattern. Moving the interpretation from `File::Glob` to the
    regex engine does not satisfy this requirement.
- **FR2**: Every `glob()` call site under `.cwf/lib` and `.cwf/scripts` reachable
  from task or workflow-file discovery must be dispositioned — not only the one
  the Task 254 repro happened to reach.
  - **Acceptance**: the design record enumerates every site found by a stated
    scan (the enumeration lives there, not here — a hand-copied census in a
    requirements file is one commit from being stale), and each site is in one
    of three states:
    1. **converted** to the canonical idiom;
    2. **covered** by a shared enumeration function, which is the preferred
       discharge where several sites ask the same question (see NFR3);
    3. **justified** as safe, naming *the invariant that makes it safe* — not a
       bare "safe". A site left globbing because its input is currently trusted
       is the safe-here-risky-if-reused pattern, and the next maintainer needs
       to know what they would break by reusing it. The reasoning already
       recorded at `.cwf/lib/CWF/TaskPath.pm:146` is the model.
  - `.cwf/scripts/command-helpers/alignment-resolve` is **in scope** for a
    disposition under this FR. `.cwf/scripts/command-helpers/status-aggregator-v2.0`
    is a deliberately frozen legacy backend, so binding it to a live library
    function is a real cost — an in-place conversion or a justification is
    expected there rather than shared-function coverage.
- **FR3**: A task directory whose *slug* contains whitespace must not produce a
  misleading repo-level diagnostic. Either it resolves, or it is refused with a
  message naming the slug and the reason.
  - **Acceptance**: neither outcome produces "not in a CWF repo" or "invalid
    identifier", and a slug that resolves is not then rejected by a *different*
    layer with a repo-level message — that is the original defect wearing new
    clothes.
  - **Diagnostic hygiene**: any path or slug reproduced in a diagnostic is
    forced onto one line and stripped of control characters before emission.
    Helper stdout and stderr flow into skill and subagent context, and the
    string being echoed is an attacker-influenceable directory name. The
    precedent is `sanitise_label` at
    `.cwf/scripts/command-helpers/alignment-resolve:343`.
- **FR4**: For a space-free tree **whose directories are all readable**, no
  change may alter which tasks are found, their order, or their fields. The
  substance of this requirement is **order and field identity**: `glob()`
  returns sorted matches and `readdir` returns directory order, so every
  conversion silently risks reordering `enumerate_tasks`, whose documented
  contract at `.cwf/lib/CWF/TaskPath.pm:224` is "top-level in glob order, each
  followed by its children". Correctness in general is R1's business, not a
  restatement here.
  - **Acceptance**: the ordering contract is stated explicitly in the code (an
    explicit sort reproducing `glob`'s ordering, named as such) and asserted by
    a fixture with a fixed expected sequence — not by a one-shot before/after
    comparison on the live repo, which is not a repeatable guard.
  - **No widened enumeration**: `glob()` does not match leading-dot names and
    `readdir` does, so a naive conversion newly admits `.9999-x-y` into the task
    set. Enumeration must continue to skip dot-entries, and the design record
    must state whether a symlinked task directory — including one resolving
    outside `directory-structure.base-path` — is followed or refused. Decided
    deliberately now, not discovered later as a behaviour change.
- **FR5**: The whitespace class must be reachable by the test suite after this
  task closes, so a regression fails a test rather than reaching a user.
  - **Acceptance**: at least one end-to-end test runs under a whitespace-bearing
    root; the mechanism is available to any test rather than welded into one
    file; and reverting any single production change made by this task turns at
    least one test red.
  - Whether that warrants new helper API is a design decision, not a
    requirement. `t/lib/CWFTest/Fixtures.pm:124` — `create_git_repo($base)` —
    already accepts an arbitrary base, so the gap may be one `make_path` call.
    Note for the design record: that helper shells out as `git -C '$repo' …`
    (`Fixtures.pm:134`), single-quote interpolation. Spaces and tabs pass
    through it, so it does not block the measured class — but a fixture root
    containing a single quote would break the *helper*, not the code under
    test, and a future widening of the class must not misdiagnose that.
- **FR6**: A scan that recognises nothing must return a failure, never a
  default. This is the Task 238 defect the backlog entry names: `next_task_num`
  returned `max(0) + 1` = **1** on a whitespace path while exiting 0, and that
  number would have become a branch name and a release-tag component.
  - **Acceptance**: every helper deriving a value that becomes a branch name,
    tag, or path fails closed when its scan recognises nothing.

### Non-Goals
- Supporting whitespace in task *slugs* as a first-class feature. FR3 requires
  an honest outcome, not acceptance. Whether to allow such slugs is a separate
  decision and belongs in the backlog.
- Auditing helpers that neither enumerate nor resolve paths. Anything found
  broken under a whitespace path but outside that layer is recorded as a
  backlog entry, per the a-phase Risk 4 mitigation.

### User Stories
- **As a** CwF user whose checkout lives under `~/My Documents/` **I want** task
  resolution to work **so that** the tool functions at all rather than reporting
  my repo is not a CwF repo.
- **As a** CwF maintainer **I want** the whitespace class covered by a fixture
  **so that** a future refactor that reintroduces `glob()` fails a test instead
  of shipping.

## Non-Functional Requirements
### Performance (NFR1)
- Enumeration cost must stay within the same order as today for the live repo
  (~270 task directories). The budget is stated without a mechanism claim: a
  directory read *may* be the same single pass, but that is a design assertion
  to be measured, not a premise. AC8 attaches the measurement.

### Usability (NFR2)
- Error recovery: any refusal must name the offending path and the reason,
  subject to FR3's diagnostic hygiene. The failure this task fixes was expensive
  precisely because its message pointed at the wrong layer.
- Consistency: `opendir`/`readdir` is the canonical idiom, per "The two existing
  idioms" above. The escape-then-glob idiom is being retired, not tolerated as
  an equal alternative.

### Maintainability (NFR3)
- The rule must be expressed once, somewhere a later maintainer will meet it —
  not re-derived at each call site. Two existing homes are candidates and the
  design record must name which it uses or why it rejects both:
  - `.cwf/lib/CWF/Validate/PerlConventions.pm`, which already enforces
    "every Perl file under `.cwf/` must X" rules — `use utf8;`, the shebang
    form, and, closest of all, the `-z` git path rule from
    `docs/conventions/git-path-output.md`, which exists for *this same reason*
    (paths with spaces) and carries its own grandfather list and
    `cwf-manage validate` entry point;
  - `docs/conventions/perl.md`, the prose sibling of `git-path-output.md`.
- A shared enumeration function is preferred over repeated in-place conversions
  where several sites ask the same question. `.cwf/lib/CWF/TaskPath.pm:233`,
  `:649`, `:924` and `status-aggregator-v2.1:292` all ask "task directories
  under a base matching `NUM-TYPE-SLUG`", and `status-aggregator-v2.1:21`
  already imports from `CWF::TaskPath`, so one more exported function costs
  nothing new. Sites globbing a leaf pattern (`cwf-apply-artefacts:802,820`) do
  not fit and should not force the helper to generalise.
- Any change to an exported symbol runs the rename/removal audit in
  `docs/conventions/design-alignment.md`. This is live, not hypothetical:
  `build_glob` is exported from `CWF::TaskPath:19`, imported by
  `context-inheritance-v2.0:26` and `-v2.1:30`, and asserted by
  `t/taskpath.t:143`. Converting the site at `TaskPath.pm:136` either obsoletes
  that symbol or changes its contract.

### Security (NFR4)
- No path-derived string may be interpreted by any parser. The class, not one
  member of it: no shell (`system` with a single interpolated string, backticks,
  `qx//`), no `open` mode-parser (two-argument or piped `open` — three-argument
  `open` is the required form), and no Perl compiler (string `eval`). FR1's
  `\Q` clause covers the regex engine.
- Rationale, recorded once rather than as a requirement: removing pattern
  interpretation from filesystem enumeration removes an
  attacker-influenced-filename surface, and the fix must not trade it for a
  quoting surface.

### Reliability (NFR5)
- A directory that cannot be read must be distinguishable from a directory that
  is empty. Today both yield an empty list, and the existing converted site
  (`opendir(my $dh, $scan_dir) or return undef;` at `.cwf/lib/CWF/TaskPath.pm:833`)
  takes the silent option — so this is a deliberate departure from the current
  reference implementation, and the design record must say so.
- **Signalling mechanism**: failures propagate as thrown exceptions, `croak`ed
  from the library layer so they report at the caller's location. Not a sentinel
  return the caller may forget to check — the defect this task exists to fix is
  a silent zero, and a returned `undef` reproduces its class.

## Constraints
- Perl core modules only; macOS system Perl must work.
- `.cwf` files are hash-recorded; changes require a hash update, and recorded
  permissions are a ceiling.
- Test fixtures must live under the sandbox-writable scratch tree.
- `File::Temp::tempdir` never yields a whitespace-bearing path, so FR5 cannot be
  satisfied by tempdir alone.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? No — 1-2 days.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No — one concern (path
      interpretation in enumeration) recurring across call sites.
- [ ] **Risk**: high-risk components needing isolation? No.
- [ ] **Independence**: separable parts? The sweep depends on the resolution fix
      to be testable end-to-end.

**Result**: 0 signals triggered — no decomposition.

## Acceptance Criteria
- [ ] AC1: No `glob()`/`bsd_glob()`/`<…>` call remains on the task- or
      workflow-file-discovery path (FR1, structural).
- [ ] AC2: For space, tab, `[`, `]`, `{`, `}`, `\`, `*` and `?`, a fixture
      yields the same task set as the space-free control — with the `*` and `?`
      fixtures discriminating, so each fails before the fix (FR1).
- [ ] AC3: The design record enumerates every `glob()` site found by a stated
      scan, each converted, covered by a shared enumeration, or justified with
      its invariant named (FR2).
- [ ] AC4: A whitespace-bearing slug either resolves or is refused naming the
      slug and reason; neither path emits a repo-level message, and no
      downstream layer re-rejects a slug that resolved (FR3).
- [ ] AC5: Enumeration order is explicitly specified and asserted by a fixture
      with a fixed expected sequence; dot-entries stay excluded; the symlink
      disposition is recorded (FR4).
- [ ] AC6: An end-to-end test runs under a whitespace-bearing root, the
      mechanism is reusable by any test, and reverting any single production
      change turns a test red (FR5).
- [ ] AC7: A scan recognising nothing fails closed rather than returning a
      default, asserted for every helper deriving a branch name, tag or path
      (FR6).
- [ ] AC8: Enumeration time over the live `implementation-guide/` tree is
      measured before and after and recorded; a regression beyond the stated
      order of magnitude is a defect (NFR1).
- [ ] AC9: A grep-based assertion shows no path-derived string reaching a shell,
      a two-argument or piped `open`, backticks, or string `eval`; and every
      path- or slug-derived interpolation into a pattern is `\Q`-quoted (NFR4,
      FR1).
- [ ] AC10: An unreadable directory (a `chmod 000` fixture) raises rather than
      returning an empty list, and the exception reports at the caller's
      location (NFR5).
- [ ] AC11: `prove -r t/` passes and `cwf-manage validate` reports no violations.

## Plan Review — requirements

Plan revision reviewed: `8d6d7371702da497d384eb0c3195050bb40d7c2e`
Run key: `8d6d7371702d`

### Security Review

**State**: findings

Summary: diagnostics are required to echo raw filesystem-derived paths into agent-read output with no sanitisation requirement, and the site sweep omits the escaping-based glob hardening in alignment-resolve while its stated site count does not match the code

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/requirements/8d6d7371702d/security.md`

### Best-Practice Review

**State**: findings

Summary: acceptance for the two glob metacharacters passes without any fix; failure signalling left open to a sentinel where an exception is required; the string-interpolation ban names only system() and misses two-arg open, backticks and string eval; nothing forbids replacing the glob surface with an unquoted regex one; performance budget asserted without measurement

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/requirements/8d6d7371702d/best-practice.md`

### Improvements Review

**State**: findings

Summary: a wrong hand-counted site census, a fixture-helper requirement the existing test helper already satisfies, and a speculative partial-read rule all add work the evidence does not support; a shared task-dir enumeration in CWF::TaskPath would discharge four of the twelve sites at once

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/requirements/8d6d7371702d/improvements.md`

### Robustness Review

**State**: findings

Summary: preserving today's behaviour and distinguishing an unreadable directory from an empty one are stated as separate requirements that directly conflict; readdir ordering, unreadable-directory disposition and all five non-functional requirements have no acceptance criterion; a third in-tree escaping idiom the plan forbids already exists and is unmentioned

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/requirements/8d6d7371702d/robustness.md`

### Misalignment Review

**State**: findings

Summary: requirements re-derive an existing backlog sweep, mis-count the glob sites they enumerate, and omit the existing validate-rule mechanism and conventions doc that already own "every .cwf Perl file must X" rules

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/requirements/8d6d7371702d/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR6 all met, and FR2 met more strongly than written: it asked that every reachable
`glob()` site be converted or justified, and the one site expected to keep globbing
legitimately (`alignment-resolve`) was **deleted** instead, so the census returns zero
and the validator rule's exemption set is empty and unused.

NFR2 (a diagnostic must name the path) drove the shape of `_diag_path`: control bytes
are stripped, but the path is neither truncated nor replaced by a placeholder — which
is the opposite of `CWF::TaskLayout::clamp_name`, and deliberately so.

FR6 (a scan that recognises nothing is a failure, not an empty result) is what removed
the `-d` pre-gates; the residual `-d` in `next_task_num` is the argued exception, since
an allocating site must fail closed rather than reissue a live number.

AC coverage is tabulated in `g-testing-exec.md` § Coverage Report (AC1→TC-1 …
AC11→the regression run).

## Lessons Learned
- **Deciding the character class in requirements, rather than inheriting it from a
  fixture, paid off directly.** The `*`, `?` and `$` decoys exist because FR1 named the
  class; without them the suite would have proved only that spaces work.
- **FR4's qualifier — "whose directories are all readable" — was added during review and
  turned out to be the whole of FR6.** Without it, "no behaviour change for space-free
  trees" would have licensed keeping the `-d` pre-gates that swallow EACCES.
- An acceptance criterion phrased as an outcome ("resolves with the same results as an
  otherwise-identical space-free repo") survived a mid-task change of mechanism; one
  phrased around `build_glob` would not have.
