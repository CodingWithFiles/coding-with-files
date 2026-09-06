# Resolve tasks under repo paths with whitespace - Design
**Task**: 271 (bugfix)

## Task Reference
- **Task ID**: internal-271
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/271-resolve-tasks-under-repo-paths-with-whitespace
- **Template Version**: 2.1
- **Review Anchor**: 118be7e10b193696ed60752c1ef52963fdc23ee7
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Specify how task and workflow-file discovery stops interpreting the paths it is
given, which call sites change, and what the replacement must preserve.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Measurements taken in this phase

Four premises the design rests on were measured, not assumed. Scripts preserved
at `<scratch>/task-271/probe.pl`, `probe2.pl` and `probe3.pl`.

**M1 — `glob()` ordering is plain string sort, over the task-directory grammar.**
Against a fixture of `1.10-feature-c`, `1.2-feature-d`, `10-feature-b`,
`2-feature-a`, `glob()` and `sort` over `readdir` basenames produced identical
sequences. **Scope of the claim**: that fixture is four lowercase, digit-prefixed
names, so it establishes equivalence *over the grammar these functions return*
(`<num>-<type>-<slug>`, and lowercase `.md` filenames) — not over arbitrary
names, where a case- or locale-sensitive difference is unprobed. Both functions
only ever return names from that grammar, so the conclusion holds for their use.

**M2 — `glob()` excludes leading-dot entries; `readdir` does not.** Against a
fixture holding `.9999-x-y` and `1-feature-real`, `glob("*-*-*")` returned only
the latter.
**Correction, recorded rather than quietly fixed**: the first draft of this
design justified the dot filter by claiming `parse_dirname` accepts a leading
dot. It does not — `.cwf/lib/CWF/TaskPath.pm:497` anchors on
`^(\d+(?:\.\d+)*)`, which rejects one. The filter is still required, for two
narrower reasons: `resolve_num`'s own dirname reader at
`.cwf/lib/CWF/TaskPath.pm:148` uses `^([0-9.]+)-` and *does* accept a leading
dot, and `list_md_files` would otherwise return editor swap files and
`.#`-lockfiles that `glob` never showed a caller.

**M3 — `quote_glob`'s escape class is a blocklist and cannot be completed.**
A directory named `a\nb` yielded 2 matches through
`glob(quote_glob($dir)."/leaf.md")` where 1 is correct; adding `\r\n` fixed
those two and left form feed (`\f`) and vertical tab (`\v`) still yielding 2 —
measured after the security review raised it. `csh_glob` word-splits on Perl's
whitespace set, not on an enumerable list of characters.

**M4 — `bsd_glob` does not word-split at all.** Same fixtures, `bsd_glob` in
place of `glob`: space, tab, newline, form feed and vertical tab each returned
**1** where `glob` returned 2, with **no escaping applied**. A leaf pattern
(`*.md`) still expanded correctly (2 of 3 files), and a bracket in the directory
portion still needs quoting (`a[b]c` → raw 0, quoted 1). So the residual quoting
obligation drops to the closed, documented glob-metacharacter set. This is what
D9 now uses.

## The stated scan (FR2)

Scan run: `grep -rn "glob(\|bsd_glob\|readdir" .cwf/lib .cwf/scripts`, then each
hit read in place and classified. Git pathspec magic (`:(glob)` in
`security-review-changeset` and `alignment-resolve`) is **not** `File::Glob` and
is out of scope; the `.cwf/lib/CWF/MarkdownParser.pm:70` metacharacter test is a
string check, not a call.

### Table A — the thirteen `File::Glob` call sites

| # | Site | What it discovers | Disposition |
|---|---|---|---|
| 1 | `.cwf/lib/CWF/TaskPath.pm:136` (`resolve_num`) | task dir for one ancestor level | **covered** — `list_task_dirs` |
| 2 | `.cwf/lib/CWF/TaskPath.pm:233` (`enumerate_tasks`) | all top-level task dirs | **covered** — `list_task_dirs` |
| 3 | `.cwf/lib/CWF/TaskPath.pm:425` (`detect_format`) | `*.md` in a task dir | **covered** — `list_md_files` |
| 4 | `.cwf/lib/CWF/TaskPath.pm:606` (`find_children`) | child task dirs | **covered** — `list_task_dirs` |
| 5 | `.cwf/lib/CWF/TaskPath.pm:649` (`find_siblings`) | all top-level task dirs | **covered** — `list_task_dirs` |
| 6 | `.cwf/lib/CWF/TaskPath.pm:924` (`find_first_free`) | all top-level task dirs | **covered** — `list_task_dirs` |
| 7 | `.cwf/scripts/command-helpers/status-aggregator-v2.0:133` | `*.md` in a task dir | **covered** — `list_md_files` |
| 8 | `.cwf/scripts/command-helpers/status-aggregator-v2.0:210` | task dirs under base | **covered** — `list_task_dirs` |
| 9 | `.cwf/scripts/command-helpers/status-aggregator-v2.1:211` | `*.md` in a task dir | **covered** — `list_md_files` |
| 10 | `.cwf/scripts/command-helpers/status-aggregator-v2.1:292` | task dirs under base | **covered** — `list_task_dirs` |
| 11 | `.cwf/scripts/command-helpers/cwf-apply-artefacts:802` | `cwf-*.md` symlinks in `.claude/rules` | **converted** in place |
| 12 | `.cwf/scripts/command-helpers/cwf-apply-artefacts:820` | `cwf-*.md` in `.cwf-rules` | **converted** in place |
| 13 | `.cwf/scripts/command-helpers/alignment-resolve:335` (`glob_quoted`) | config-supplied glob patterns | **justified** + converted to `bsd_glob` (D9) |

### Table B — the hand-rolled `readdir` enumerators the glob-scoped scan missed

Raised at design review: scanning for `glob` alone hid that both proposed
functions already exist in `readdir` form several times over, so "expressed
once" would not have been achieved by adding a shared function that left these
standing. Each is now dispositioned.

**This table was wrong in its first version, and the correction is recorded
rather than quietly applied.** The first version excluded all four non-`TaskPath`
sites with one blanket justification — "a validator needs what does not parse".
That is true of `Workflow.pm` and false of `Consistency.pm`, whose directory loop
gates on `parse_dirname` exactly as `list_task_dirs` does
(`.cwf/lib/CWF/Validate/Consistency.pm:89`, `next unless defined $num;
# node-gate: only real task dirs`). The first version also cited
`Consistency.pm:72-79` as recording a reasoned refusal to delegate; that comment
is about sort order and the symlink skip. **The recorded refusal is in
`.cwf/lib/CWF/Validate/Workflow.pm:70-73`** — one file's decision was attributed
to another. Each row below now carries its own reason.

| Site | What it enumerates | Disposition |
|---|---|---|
| `.cwf/lib/CWF/TaskPath.pm:833` (`next_task_num`) | task dirs under a base | **converted** — D12 |
| `.cwf/lib/CWF/Validate/Consistency.pm:81` (`_collect_nodes`) | task dirs, gated on `parse_dirname` | **converted** — D14. A near-exact duplicate of `list_task_dirs`: opendir, sort, skip `.`/`..`, skip symlink, `-d`, `parse_dirname` gate. |
| `.cwf/lib/CWF/Validate/Consistency.pm:50` (`_build_node`) | `.md` files in a task dir | **converted** — D14. `sort grep { /\.md$/ && -f }` is `list_md_files`. |
| `.cwf/lib/CWF/Validate/Workflow.pm:50,56` | task dirs and workflow files | **out of scope** — its directory grep is `/^\d/`, deliberately *looser* than `parse_dirname` so the validator sees what the grammar rejects; its file filter `_is_workflow_file` is *narrower* than `.md`. (The recorded refusal at `.cwf/lib/CWF/Validate/Workflow.pm:70-79` is about delegating the *phase-set classifier* to `CWF::TaskLayout`, not about directory enumeration — it is **not** cited as a reason here. The grammar mismatch is sufficient on its own.) |
| `.cwf/scripts/migrations/migrate-v2.1-file-order:62` | `.md` files in a task dir | **converted** — D15. Verbatim the `list_md_files` predicate, minus the sort. It was in the stated scan's output and the first two versions of this table simply failed to disposition it. |
| `.cwf/lib/CWF/TaskLayout.pm:242` | entries in a task dir | **out of scope** — applies no name grammar at all; it compares `readdir` against `$layout->{files}`, an expected-set membership test rather than a discovery. |
| `.cwf/lib/CWF/Backlog.pm:749` | task dirs for one task number | **out of scope** — matches against the config's `supported-task-types` (`:751-752`), not `parse_dirname`'s `\w+`. A different grammar, sourced from `cwf-project.json`, which `list_task_dirs` does not read. |
| `.cwf/lib/CWF/TaskContextInference.pm:510` | files, for max mtime | **out of scope** — no task grammar at all; it stats every non-dot file. |
| `.cwf/lib/CWF/TaskContextInference.pm:549` | phase files for inference | **out of scope** — filters `/^[a-j]-.*\.md$/`, narrower than `.md`, and that phase-letter set is `CWF::WorkflowFiles`' business, not this function's. |

**The inclusion rule, stated so the table can be checked rather than trusted** —
the first version's version of it was too broad, and the second version left the
rule implicit while omitting two sites. `list_task_dirs` returns *what parses as
a task* under `parse_dirname`'s grammar; `list_md_files` returns *every `.md`
entry*. A site is a **duplicate** when it asks one of those two questions. It is
**not** a duplicate when its grammar is deliberately looser (a validator seeing
what the grammar rejects), narrower (a phase-letter filter), sourced elsewhere
(the config's type list), or absent entirely (a membership test against an
expected set). Every `opendir` under `.cwf/lib` and `.cwf/scripts` is in the
table above, and each row states which of those five it is.

**This table has now been wrong twice.** Version 1 excluded four sites on one
false blanket reason. Version 2 corrected that but omitted
`migrate-v2.1-file-order:62` — which the stated scan *did* return — and
`TaskLayout.pm:242`. Both misses were of the same kind: the scan produced the
rows and the disposition step lost them. The Validation checklist below now
requires the table to be reconciled against a re-run of the scan rather than
against the previous version of the table.

Ten of the thirteen glob sites are discharged by two shared functions, which is
what NFR3 asks for. Sites 11–12 take a three-line in-place `readdir` each: they
match a fixed filename prefix rather than the task-dir grammar, and generalising
a shared helper to fit them would cost more than it saves.

**On `status-aggregator-v2.0` being a frozen legacy backend** (raised at
requirements review as a reason to convert in place rather than bind to a live
function): it *already* imports `CWF::TaskPath` at line 26
(`normalize validate resolve find_base_dir`). Adding one more name to an
existing import is not new coupling, and the shared function preserves behaviour
exactly. Freezing is about not evolving a backend's behaviour, and this changes
none.

## Key Decisions

### D1 — `opendir`/`readdir` with Perl-side filtering is the mechanism
- **Decision**: Discovery reads the directory and filters in Perl. No pattern
  is constructed from a path, and no path is escaped.
- **Rationale**: `readdir` has no metacharacter semantics at all, so FR1's "no
  character is interpreted" holds by construction rather than by an escape list
  that has to stay complete — M3 is what that failure looks like. The precedent
  is in-tree at `.cwf/lib/CWF/TaskPath.pm:833`,
  `.cwf/lib/CWF/Validate/Hooks.pm:80` and
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit:247`.
- **Trade-offs**: The filter that `glob` expressed as a pattern becomes a Perl
  predicate, which is more code at each site — answered by D2, which writes it
  once. `readdir` also returns things `glob` did not (D6).

### D2 — Two shared functions in `CWF::TaskPath`
- **Decision**: Add and export:
  - `list_task_dirs($dir)` — every immediate subdirectory of `$dir` whose
    basename parses as `<num>-<type>-<slug>`, as full paths, sorted by basename.
    Replaces sites 1, 2, 4, 5, 6, 8, 10 and D12.
  - `list_md_files($dir)` — every immediate regular-file entry of `$dir` whose
    name ends `.md`, as full paths, sorted by basename. Replaces sites 3, 7, 9.
- **The second name is `list_md_files`, not `list_workflow_files`**: in CwF a
  *workflow file* is a lettered a–j phase file (`.cwf/docs/glossary.md`), and the
  phase set is owned by `CWF::WorkflowFiles`, whose contract `PerlConventions`
  actively enforces. A function returning every `.md` in a directory with no
  phase-letter test must not carry a name asserting phase-set semantics one
  identifier away from `CWF::WorkflowFiles::workflow_file_mappings`.
- **Rationale**: Sites 2, 5, 6, 8 and 10 ask the same question with five
  slightly different patterns, and all five already discard the pattern's
  discrimination by running `parse_dirname` over the result. The differences are
  not load-bearing, so one function replaces them without a mode flag.
- **Callers filter, the function does not**: `find_children` (site 4) globs
  `$num.*-*-*` and *then* checks `get_parent($child) eq $num` — the prefix is
  redundant with a check the caller already makes. `resolve_num` (site 1)
  filters on `$num eq $ancestor_num` — an `eq`, not a match, per FR1.
- **Declared behaviour delta (FR4)**: sites 2, 5 and 6 apply **no `-d` filter**
  today, so a regular *file* named `12-feature-foo` currently enumerates as a
  task with `full_path` pointing at a file. `list_task_dirs` adds `-d` and drops
  it. This is a deliberate narrowing, recorded because FR4 forbids silent ones.
- **Trade-offs**: Sites 1 and 4 now read a whole directory where they previously
  matched a narrow pattern. D11 measures it; the alternative is a `prefix`
  option, a mode flag on a function whose value is having none.

### D3 — `build_glob` is removed, and the removal runs the rename audit
- **Decision**: Delete `build_glob` and its `@EXPORT_OK` entry. Its only caller
  is site 1, which D2 replaces.
- **Audit** (per `docs/conventions/design-alignment.md`, required by NFR3):
  - `.cwf/scripts/command-helpers/context-inheritance-v2.0:26` and `-v2.1:30`
    **import** `build_glob` but never call it — verified by grep; both lines lose
    the name only.
  - `t/taskpath.t:21` imports it and `t/taskpath.t:143` asserts the pattern it
    builds. That subtest tests a function that will not exist and is deleted with
    it, not rewritten against `list_task_dirs` — the two share no contract.
- **Rationale**: Leaving a glob-pattern constructor exported from the module
  whose purpose this task is to stop globbing invites the defect back, and would
  satisfy AC1's letter while leaving the loaded gun on the table.

### D4 — Unreadable directory raises; only ENOENT is empty
- **Decision**: Both functions call `opendir` **first** and branch on `$!`:
  `ENOENT` (via `POSIX`, core) returns the empty list; every other errno
  `croak`s.
- **Rationale**: NFR5. The obvious implementation — `return () unless -d $dir;`
  — cannot express this: `-d` is false both for ENOENT *and* for `EACCES` on an
  **ancestor** component, so an unreadable ancestor would produce the silent
  empty list again, which is the exact defect class this task exists to remove.
  Branching on `$!` also removes the TOCTOU window a `-d`-then-`opendir` pair
  would open.
- **`croak` not `die`** so a library failure reports at the caller's location;
  not a sentinel `undef`, because the defect being fixed *is* a caller ignoring
  a falsy result.
- **Scalar-context and empty-return contract**: both functions use bare
  `return;` for the absent-directory case so scalar context yields `undef`
  rather than the empty list's `0`, and scalar context otherwise yields the
  count. Stated because seven call sites change and `my $n = list_task_dirs($d)`
  is a plausible future write.

### D5 — Ordering is an explicit sort, named as reproducing `glob`
- **Decision**: Both functions `sort` on the basename, with a comment naming M1
  and **its scope** (equivalence over the task-directory grammar, not over
  arbitrary names).
- **Rationale**: `glob` returns sorted results and `readdir` returns directory
  order; without an explicit sort, the documented contract at
  `.cwf/lib/CWF/TaskPath.pm:224` ("top-level in glob order") silently becomes
  filesystem order — passing on ext4 and failing elsewhere.
- **Not a numeric sort**: `find_siblings` and `find_first_free` apply
  `version_compare` afterwards; changing the base order would alter
  `enumerate_tasks`'s output, which FR4 forbids.

### D6 — Dot-entries excluded; symlinks stay followed, against two precedents
- **Decision**: Both functions skip any entry whose name begins with `.`.
  Symlinked entries continue to be accepted, unchanged.
- **Dot-entries**: M2, with its corrected justification.
- **Symlinks — reconciled with the siblings that decided the other way.**
  `.cwf/lib/CWF/Validate/Consistency.pm:86` skips symlinks *before* its `-d`
  test to keep traversal inside `implementation-guide/`, and
  `.cwf/lib/CWF/Backlog.pm:753` refuses them with a comment stating the
  discipline is kept "so a later helper that reads inside the matched dir
  inherits it". `list_task_dirs` **is** that later helper, and seven call sites
  read inside its results — so this is a genuine divergence, not an oversight.
  It is resolved in favour of parity because FR4's reference is today's
  behaviour and today `glob` plus `-d` follows links: refusing them would break
  any existing checkout that symlinks a task directory, which is a restriction
  this task has no mandate to introduce. **Recorded as a follow-up**, not
  settled here: whether task-directory symlinks should be refused repo-wide is
  a real question the two validators have already answered differently, and it
  belongs in the backlog rather than being decided as a side effect of a
  path-quoting bugfix.

### D7 — Diagnostics name the caller-supplied directory, following an in-tree precedent
- **Decision**: A `croak` from either function names **`$dir` as the caller
  passed it**, and lets `$!` carry the reason. No `readdir`-derived basename is
  interpolated into any message.
- **Precedent, adopted rather than invented**: `.cwf/lib/CWF/WorkflowFiles.pm:322`
  does exactly this — `carp "[CWF] WorkflowFiles: cannot read template directory
  $dir: $!"` — and its surrounding comment records which strings are safe to
  interpolate and why.
- **This supersedes the first draft's preference to omit the path entirely**,
  which was wrong: NFR2 requires a refusal to name the offending path, and a
  message that cannot say which of ~270 directories failed is not diagnosable.
  FR3's hygiene requirement is sanitise-then-emit, not suppress. Naming the
  *argument* rather than a directory-entry-derived string satisfies both without
  moving `sanitise_label` anywhere.
- **The one residual, stated not skipped**: in `resolve_num`'s ancestor walk the
  `$dir` for level 2+ is itself derived from a previous `readdir`. There, the
  deepest failing level reports the path it was handed, which is
  filesystem-derived — so that one message is passed through a single-line,
  control-character-stripping filter before emission.
  `.cwf/scripts/command-helpers/alignment-resolve:343` (`sanitise_label`) is the
  existing implementation to lift, and the implementation phase lifts it into a
  shared module rather than copying it.
- **Existing sinks on the converted path are in scope.**
  `.cwf/lib/CWF/TaskPath.pm:458` emits
  `warn "WARNING: Version mismatch in $full_path\n"` — unsanitised,
  attacker-influenceable, into stderr that flows into agent context — and it
  sits inside `detect_format`, site 3. The implementation phase enumerates every
  diagnostic on the converted path that reproduces path- or slug-derived text
  and applies the same filter. That census is what makes FR3/AC4 checkable.

### D8 — The rule gets an enforcement point in `CWF::Validate::PerlConventions`
- **Decision**: Add a rule refusing `File::Glob` `glob()`/`<…>` in the files that
  module already scans, with a **site-scoped** exemption for `glob_quoted`.
- **Scope is the existing scan roots, not "under `.cwf/`"**: `@SCAN_ROOTS` at
  `.cwf/lib/CWF/Validate/PerlConventions.pm:57` is `.cwf/scripts` and
  `.cwf/lib/CWF` — Perl elsewhere under `.cwf/` is not scanned. All thirteen
  sites are inside those roots, so nothing is lost by stating the true scope,
  and an implementer who widened `@SCAN_ROOTS` would change what every other
  rule in that table fires on.
- **The exemption is not `@GRANDFATHERED`.** That array is documented at
  `.cwf/lib/CWF/Validate/PerlConventions.pm:30` as exempting the Git `-z` rule
  **only**; widening it would silently change a documented contract. The
  module's idiom for a second rule's exemptions is a separate named hash with
  per-entry reasons — `%PHASE_SET_EXEMPT` at `:82`, `%LINE_MODEL_EXEMPT` at
  `:102`. This rule adds its own, following that shape, with the reason and the
  condition that would remove it recorded inline.
- **A file-level exemption would be worse than none here**, and this is why the
  granularity is stated rather than left to the implementer: exemptions are
  keyed on the relative path, so a whole-file pass for `alignment-resolve` would
  exempt *any future* `glob()` in that ~800-line script, including one whose
  leaf is filesystem-derived — precisely the reuse D9 forbids. The module's own
  comments already record an earlier exemption that "protected nothing".
- **`bsd_glob` is permitted** by this rule, since M4 shows it does not
  word-split. The rule targets `glob`/`<…>`, and the docs record why.
- **An exemption records an invariant; it does not enforce one.** The first
  draft claimed otherwise. What enforces D9's invariant is the rule firing on
  any *new* `glob` call, plus the stated reason in the exemption entry that a
  reviewer reads.
- **Prose home**: `docs/conventions/perl.md`, sibling of
  `docs/conventions/git-path-output.md` — which exists for the same underlying
  cause and is the precedent for putting a path-handling rule in this validator.

### D9 — `alignment-resolve` keeps pattern expansion, via `bsd_glob`
- **Decision**: `glob_quoted` switches from `glob` to
  `File::Glob::bsd_glob` (core). `quote_glob`'s blocklist is replaced by
  quoting of the closed glob-metacharacter set (`? * [ ] { } ~ \`) on the
  directory portion only.
- **Rationale**: M3 showed the escape class is a blocklist that cannot be
  completed — after adding `\r\n` it still split on `\f` and `\v`, and
  `csh_glob` splits on Perl's whitespace set rather than an enumerable list.
  M4 showed `bsd_glob` does not word-split at all while still expanding the leaf
  pattern. So the derivation of what must be quoted becomes *documented and
  closed* rather than *measured and open*, which is the property D1 relies on
  everywhere else.
- **Invariant that makes the site safe** (FR2 requires it be named, and the
  first draft named it backwards): `@SOURCE_GLOBS` at
  `.cwf/scripts/command-helpers/alignment-resolve:114` is a **hardcoded literal
  list** — the leaf is a compile-time literal in this file. The *config*-supplied
  value is `project-docs-path`, which lands in the **directory** half and is
  quoted. The rule is therefore: *the leaf is a literal in this file; every
  runtime-derived component is quoted.* Routing a config- or
  filesystem-supplied leaf through `glob_quoted` is the reuse that breaks it.
- **A second latent defect at this site, recorded not fixed**:
  `glob_quoted` (`:329`) splits on the *last* slash, so only the final component
  is treated as a pattern. A source glob with a metacharacter in a non-final
  segment (`*/x.md`) would have that `*` quoted and silently match nothing — a
  false-empty of the same silent-zero class. No current entry in `@SOURCE_GLOBS`
  has one, so this is not reachable today; it is recorded so the next person to
  add one is not surprised. Backlog entry at rollout.
- **This narrows a b-phase claim, deliberately and visibly.**
  `b-requirements-plan.md` § "The two existing idioms" declares escape-then-glob
  "being retired". Retiring it here would mean writing a glob-to-regex
  translator — core Perl has no `fnmatch` and the tree has no such utility —
  which reintroduces exactly the interpretation surface this task removes. The
  claim narrows to: escape-then-glob is retired *for path discovery*, and
  survives only where the leaf is a literal pattern by intent.

### D10 — Test reachability: a character-class fixture, not a space-only one
- **Decision**: Add to `t/lib/CWFTest/Fixtures.pm` a helper that takes a
  **character-class key** and returns a created base directory whose name
  contains that character — space, tab, `[`, `]`, `{`, `}`, `\`, `*`, `?`. Tests
  pass its return value to the existing `create_git_repo($base)`.
- **Rationale**: AC2 requires fixtures for the whole measured class, and a
  space-only helper would let the implementation phase satisfy this decision in
  full while shipping AC2 untested for the characters where the defect is
  hardest to see. One place decides what the class is, so widening it later is
  one edit.
- **The `*` and `?` fixtures must be discriminating.** Those two currently
  "pass" only because the literal path also matched the pattern it became. The
  fixture therefore creates **sibling directories the expansion would also
  reach** — a base named `a*c` alongside `abc` — so a still-globbing
  implementation returns a *different* set and the test fails before the fix.
  Without this, AC2 is satisfiable with no code change.
- **The existing precedent is generalised, not duplicated**: `t/taskpath.t:364`
  already asserts a space-containing base path yields the real task number. It
  is rewritten onto the helper, so the repo ends with one whitespace fixture.
- **`create_git_repo`'s quoting is fixed, not documented.**
  `t/lib/CWFTest/Fixtures.pm:134` shells out as `git -C '$repo' …`,
  single-quote interpolation, at six call sites. Spaces and tabs pass through,
  but this decision is what makes hostile fixture roots a standing suite
  facility — introducing the trap and the thing that springs it together. The
  six lines become list-form `system`, matching the `cwf-manage:255` precedent.
  A caveat a future widener must remember to read is worse than a property that
  holds.
- **AC5 and AC10 fixtures**: the ordering fixture (AC5) asserts a fixed expected
  sequence against D5's basename sort. The unreadable-directory fixture (AC10)
  uses `chmod 000` and **skips when the suite runs as root**, where the mode is
  not enforced — otherwise it fails for the wrong reason.

### D11 — Performance is benchmarked against a stated threshold
- **Decision**: `Benchmark::cmpthese` (core) over repeated iterations on a warm
  cache, comparing `enumerate_tasks` before and after, on the live
  `implementation-guide/` tree. **The baseline is captured before the change
  lands** — it cannot be taken afterwards. Pass criterion: the post-change rate
  is within the same order of magnitude, i.e. no worse than **3×** the baseline;
  anything beyond that is a defect, not a note.
- **Rationale**: a single wall-clock pair over ~270 directories is dominated by
  page-cache state and cannot distinguish a real regression from noise, and two
  numbers with no criterion cannot fail — AC8 would not be a gate.
- **The specific risk it must catch**: D2 makes `resolve_num` read the full base
  directory once per ancestor level, and `resolve_num` is called once per child
  from inside `enumerate_tasks`'s recursion, so the cost is quadratic in task
  count. If the threshold is breached, memoising the base-directory read within
  a single `enumerate_tasks` call is the first remedy to try.

### D12 — `next_task_num` converts too, and keeps its `undef` contract
- **Decision**: `.cwf/lib/CWF/TaskPath.pm:833` uses `list_task_dirs`, wrapped so
  its existing `undef`-means-stop contract survives D4's `croak`.
- **Rationale**: it is a fourth hand-rolled copy of exactly the loop D2 extracts,
  ten lines from where the function lands. Shipping both would leave the module
  with a shared enumeration function and a hand-rolled instance side by side —
  the divergence D2 exists to prevent — and the next maintainer would have to
  work out which is canonical. It also carries M2's hazard live: it filters only
  `.` and `..`, not all dot-entries.
- **What the conversion must preserve**: the `$saw_subdir` signal.
  `next_task_num` fails closed by knowing that subdirectories existed but *none
  parsed* (`.cwf/lib/CWF/TaskPath.pm:859`), and `list_task_dirs` returns parsed
  dirs only, so it cannot express that test. `list_task_dirs` therefore returns,
  in list context, its parsed paths, and the "entries seen but unrecognised"
  signal is available as a **second return value** — not a mode flag. This is
  the one place FR6's rule lives, rather than a fourth loop kept for one boolean.
- **Cost, stated**: about one line added, ten removed, one latent dot-entry case
  closed, at the price of an `eval` or an existence pre-check to keep `undef`.

### D13 — The whitespace slug is refused deliberately, with an honest message
- **Decision**: `resolve_any`'s acceptance screen
  (`.cwf/lib/CWF/TaskPath.pm:285`, `/\A[\w.\/-]{1,128}\z/aa`) is **not widened**.
  A whitespace-bearing slug stays refused — but the refusal reason changes from
  the generic `'invalid identifier'` to one naming the slug and the reason,
  sanitised per D7.
- **Why this decision exists at all**: without it the task would ship a
  user-visible failure. Whitespace is not in `\w`, so after D2 a directory
  `1-feature-my task` enumerates correctly and is *then* refused by
  `resolve_any` with exactly the message FR3 and AC4 name as forbidden — the
  original defect wearing new clothes, one layer down. The glob-scoped scan
  never covered the acceptance path, which is how it was missed.
- **Why refuse rather than widen**: `b-requirements-plan.md` § Non-Goals already
  states that supporting whitespace slugs is not this task's business, and FR3's
  acceptance is a disjunction that permits refusal. Widening the screen is a
  larger change with its own blast radius (branch names, tags, and every
  identifier surface that consumes a slug) and belongs in its own task.
- **What D10's end-to-end fixture asserts**, consequently: a whitespace *slug*
  produces the naming refusal, and a whitespace *repo path* resolves normally.

### D14 — `CWF::Validate::Consistency` uses both shared functions
- **Decision**: `_collect_nodes` (`.cwf/lib/CWF/Validate/Consistency.pm:81`)
  calls `list_task_dirs`, and `_build_node` (`.cwf/lib/CWF/Validate/Consistency.pm:50`)
  calls `list_md_files`. Recursion and the symlink refusal move to the caller.
- **Rationale**: they are the same question, not a different one. NFR3's
  "expressed once" is not achieved by a shared function that leaves an exact
  duplicate standing two files away.
- **The symlink divergence needs no mode flag, but it does need a stated
  position.** D6 has `list_task_dirs` follow symlinks;
  `.cwf/lib/CWF/Validate/Consistency.pm:86` skips them *before* its `-d` test,
  and the comment at `:76-77` names the property that buys: *"keeping traversal
  inside implementation-guide/"*. The caller expresses it as `next if -l $dir;`
  over the returned list, which selects the same set — but **the filter must
  precede both the `_build_node` call and the recursive `_collect_nodes` call**.
  Placed after `_build_node`, the validator opens and reads `.md` files under a
  link target outside the tree, and reproduces their `**Task**` values and paths
  into violation output. Today that is impossible by construction; after this
  change it is one line's position, in a caller, one file away.
- **Because the control moves from structural to conventional, it gets a
  fixture.** `t/validate-consistency.t` TC-S1 already asserts a symlinked
  subtask dir is not followed; it is named here as the before/after evidence,
  and it fails if the post-filter is misplaced. That test is the enforcement
  point — the prose above is not.
- **Declared delta (stat-follow).** The set is unchanged, the *checks* are not:
  `:86`'s comment names `-d` stat-following as the hazard it skips before, and
  after this change every entry including symlinks is `-d`-stat-followed inside
  `list_task_dirs`. A task-grammar-named symlink pointing at an automount or a
  dead network mount is now dereferenced during enumeration. Low severity;
  declared because FR4 forbids silent ones.
- **Declared delta (hidden `.md` files).** This replaces a claim the previous
  version got backwards. `_build_node`'s `grep { /\.md$/ && -f }` currently
  admits `.foo.md`, so a hidden file contributes its `**Task**`, `**Branch**`
  and `**Status**` fields to the node record — and can raise a violation, set
  `branch`, or flip `active`. `list_md_files` excludes it (D6). That is a
  **narrowing of a validator's coverage**, not a hazard being closed.
  Accepted — a hidden file is not a workflow file and should not drive a
  consistency verdict — but recorded in Constraints, not presented as a benefit.
- **The dot-entry benefit claimed for `_collect_nodes` does not exist.**
  `parse_dirname` anchors on `^(\d+(?:\.\d+)*)` and already rejects a leading
  dot, as this plan's own M2 correction records. Nothing is closed there. The
  previous version listed it as a trade-off gain; it is removed.
- **Ordering is unchanged.** Today the loop sorts every `readdir` entry then
  filters; `list_task_dirs` filters then sorts. Over a total order these give
  the same sequence for the kept subset, so `:74-77`'s guarantee holds — and it
  must, because violation *order* is observable output.
  `t/validate-consistency.t` TC-R5 is the before/after evidence.
- **Both call sites trap, not just one.** The previous version wrapped
  `_build_node` only, which left `_collect_nodes`'s own croak path undecided —
  and protected today solely by statement order (`_build_node` opendirs the same
  path first at `:90` and returns undef, so `next unless $node` skips the
  recursion before `list_task_dirs` can croak). Reordering two lines in a loop
  would make the validator die. Per the Error propagation section:
  - `validate`'s top-level call is **fatal** if `implementation-guide/` itself
    cannot be read;
  - `_collect_nodes` **traps** a croak from any descendant, reports it, and
    continues;
  - `_build_node` **traps** and preserves its `undef`-means-skip contract.
- **A trapped failure is reported, never silently skipped.** `_build_node`
  returning `undef` today prunes the whole subtree without a word — in a
  *validator*, which then returns a clean bill of health for a tree it could not
  read. The trap emits the unreadable directory as a violation (or at minimum a
  `warn` naming `$dir`, sanitised per D7) before restoring `undef`.
- **`Consistency.pm:103`'s own pre-gate is dispositioned.**
  `return () unless -d $ig_dir;` is exactly the construct D4 rejects: `-d` is
  false for both ENOENT and EACCES on an ancestor, so an unreadable ancestor of
  `implementation-guide/` makes this validator report zero violations silently.
  It is replaced by the same `opendir`-first branch D4 specifies.
  (`.cwf/lib/CWF/Validate/Workflow.pm:47` carries the identical line and stays —
  that file is out of scope, and the line is recorded as a follow-up.)
- **The `undef` contract is preserved for EACCES, not for ENOENT.** D4 splits
  today's single failure mode: `opendir … or return undef` currently returns
  `undef` for both, whereas `list_md_files` returns empty for ENOENT. So a task
  directory removed between the parent's `readdir` and this call yields a node
  with no `.md` files instead of being skipped. Benign today (`branch` undef,
  `complete` 0, so it falls out of every downstream grep) — the trap maps that
  empty-on-vanished case back to `undef` so the contract is whole rather than
  nearly whole.
- **Trade-offs, priced honestly.** `CWF::Validate::Consistency` gains one more
  name on an import it already has (`.cwf/lib/CWF/Validate/Consistency.pm:24`
  already takes `parse_dirname` from `CWF::TaskPath`). Against that: the saving
  is **not** "two loops deleted". `list_task_dirs` returns full paths only, so
  `_collect_nodes` must `basename` each result and re-run `parse_dirname` to
  recover the `$num` and `$dir_name` that `_build_node($full, $num, $e)` needs —
  a parse the shared function already performed and discarded. Net is roughly
  four lines out, three back, plus the `-l` post-filter. The duplication removed
  is real; the line count is close to a wash.
- **The discarded parse is accepted, not overlooked.** Four converted callers
  (`resolve_num`, `find_children`, `next_task_num`, `_collect_nodes`) re-derive
  the number `list_task_dirs` computed. Returning a parsed tuple would be a
  third return shape on a function whose stated value is having no options (D2),
  and the second shape is already spent on D12's signal. Re-parsing a basename
  is cheap and local; a third interface shape is neither.

### D15 — `migrate-v2.1-file-order` uses `list_md_files`
- **Decision**: `.cwf/scripts/migrations/migrate-v2.1-file-order:62` calls
  `list_md_files`.
- **Rationale**: `grep { /\.md$/ && -f "$task_dir/$_" } readdir` is the
  predicate verbatim. It is a shipped, hash-recorded file inside D8's
  `@SCAN_ROOTS`, so the new validator rule reaches it regardless; leaving a
  hand-rolled copy there while the rule forbids the `glob` form would be
  inconsistent.
- **Considered and rejected — freezing it as a one-shot migration.** That is the
  argument made for `status-aggregator-v2.0`, and there it concluded *convert*.
  The same reasoning applies: a migration script that cannot read a task
  directory under a whitespace path is broken for exactly the users this task
  exists to unblock.
- **Its `opendir ... or die` stays a die.** A migration is a single-purpose
  operator-run script with no partial-success mode, so fail-fast is correct
  there and the trap-and-continue rule from the Error propagation section does
  not apply.

## System Design

### Component Overview
- **`CWF::TaskPath`** — owns both shared enumeration functions, the
  fail-closed signal (D12), and the acceptance screen (D13).
- **`CWF::Validate::PerlConventions`** — owns the standing prohibition (D8) and
  its own exemption hash.
- **`t/lib/CWFTest/Fixtures`** — owns what the hostile-path character class
  means to the suite (D10).
- **Call sites** — the two status aggregators, `cwf-apply-artefacts`,
  `alignment-resolve`, and `CWF::Validate::Consistency` (D14): consumers, not
  owners of any rule. `Consistency` keeps ownership of what is specific to it —
  recursion order, the symlink refusal, and the node record it builds.

### Data Flow
1. A caller supplies a base directory → `list_task_dirs` / `list_md_files`.
2. The function `opendir`s it — `ENOENT` returns empty, any other errno
   `croak`s naming `$dir` — `readdir`s, drops dot-entries, applies a type test
   (`-d` / `-f`) and a name test (`parse_dirname` / `\.md\z`), sorts by basename.
3. The caller applies its own discrimination with `eq`, never a pattern built
   from a path.
4. Nothing in the chain constructs a shell word, a glob pattern, or an unquoted
   regex from a path.

### Interface Design

```
list_task_dirs($dir [, \$saw_unparsed])  -> (@full_paths)   sorted by basename
list_md_files($dir)                      -> (@full_paths)   sorted by basename
```

**One list-context return shape, always.** The first version of this block
offered `(@full_paths)` *and* `(\@full_paths, $saw_unparsed)` with nothing to
discriminate them — both are list context, and D4 assigns scalar context to the
count, so `wantarray` cannot choose. As written neither call form could be
honoured reliably, and D14 made it worse by adding a third external caller of
the plain form. Resolved: the fail-closed signal (D12) is an **optional
scalar-ref out-parameter**, supplied only by `next_task_num`. It is not a mode
flag — the returned set does not change — and it costs eight callers nothing.

Both: bare `return;` when `$dir` does not exist (so scalar context is `undef`,
not `0`); `croak` naming `$dir` when it exists and cannot be read. Neither takes
a pattern, a prefix, or an option — a caller needing narrower results filters the
returned list. Neither returns the parsed task number; see D14's last bullet for
why the four callers that need it re-derive it.

Removed: `build_glob($path, $base_dir) -> $pattern`.

### Error propagation
`enumerate_tasks` recurses, so after D4 a single unreadable child directory
would turn a degrading enumeration into a total failure, and the croak would
pass straight through `resolve_any`'s own "cannot enumerate tasks" branch and
out of a helper as an uncaught `die`. That is a real availability trade and is
decided here rather than left to emerge:

- **At the library layer, loud wins.** The functions croak, per NFR5.
- **At the base directory, a failure is fatal** — if `implementation-guide/`
  itself cannot be read, no answer is correct.
- **Below it, one unreadable task directory does not abort the scan.**
  `enumerate_tasks` traps the croak from a *descendant* read, reports that
  directory as unreadable, and continues. A partial enumeration that says which
  directory it could not read is more useful than a total abort, and it is still
  loud — the requirement is that unreadable is distinguishable from empty, not
  that it is fatal.
- **Helper top levels trap and exit with a diagnostic and a non-zero code**,
  rather than letting a Perl die reach the user as a stack trace.

## Constraints
- Perl core only (`Carp`, `POSIX`, `File::Glob`, `Benchmark`, `File::Basename`);
  macOS system Perl.
- `.cwf` files are hash-recorded; `.cwf/security/script-hashes.json` needs
  updating for every file touched, and recorded permissions are a ceiling.
- `status-aggregator-v2.0` is a frozen backend — behaviour preserved exactly.
- FR4: no observable change for a readable, space-free tree, except the deltas
  declared in D2 (a regular file named to the task grammar stops enumerating),
  D13 (the whitespace-slug refusal reason changes), and D14 (a hidden `.md` file
  stops contributing to a consistency node record; symlinked entries are now
  `-d`-stat-followed during enumeration).

## Follow-ups recorded, not absorbed
Per the a-phase Risk 4 mitigation, these are backlog entries at rollout rather
than scope creep here:
- Whether task-directory symlinks should be refused repo-wide (D6) — two
  validators already answer it differently.
- `glob_quoted`'s last-slash split silently quoting a metacharacter in a
  non-final path segment (D9).
- Whether the `resolve_any` acceptance screen should ever admit whitespace
  slugs (D13).
- `.cwf/lib/CWF/Validate/Workflow.pm:47` carries the same
  `return () unless -d $ig_dir;` construct D4 rejects and D14 replaces in
  `Consistency.pm`. That file is out of scope here, so the line stays and the
  fix is recorded rather than absorbed.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No — two shared functions, the call
      sites that use them, one validator rule.
- [ ] **Risk**: high-risk components needing isolation? No.
- [ ] **Independence**: separable parts? The call-site swaps depend on D2.

**Result**: 0 signals triggered — no decomposition.

## Validation
- [ ] Design review completed
- [ ] Every `File::Glob` site (Table A) and every hand-rolled enumerator
      (Table B) has a disposition
- [ ] The `alignment-resolve` justification names its invariant correctly (D9)
- [ ] The `build_glob` removal audit names every referrer (D3)
- [ ] Every acceptance criterion AC1–AC11 has a design decision behind it
- [ ] Each Table B row carries its own reason, not a shared one (version 1's
      blanket justification was false for one row)
- [ ] **Table B reconciled against a re-run of the stated scan**, not against the
      previous version of the table — both prior versions lost rows the scan had
      already produced
- [ ] `Consistency`'s violation ordering and symlink containment are demonstrated
      by `t/validate-consistency.t` TC-R5 and TC-S1 run before and after (D14),
      not by a checklist tick
- [ ] An unreadable task directory leaves `validate()` reporting on the rest, and
      says so — a new case, since no existing test covers the D14 traps
- [ ] Every behaviour delta is in the Constraints list (D2, D13, D14 ×2)

## Plan Review — design (round 1, superseded — evidence only)

Round 1 reviewed revision `daaf57cdfa2d890182aa71115da7837d1997b591` under run key
`daaf57cdfa2d`. Its five reports are retained at
`implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/design/daaf57cdfa2d/`
and every finding was applied. **This block's `**State**:` lines are stripped to
prose deliberately**: a retained block carrying live states would leave two
blocks in the file claiming to be the current round, and `plan-round-resolve`
reads the last one. Round 2's block below is the live record.

Round 1 outcomes, as prose: security — findings (blocklist escape, file-level
exemption, unsanitised sink); best-practice — findings (fixtures, exemption
scope, diagnostic identity, benchmark); improvements — findings (FR6, the
`sanitise_label` decision, `next_task_num`, rule scope); robustness — findings
(the acceptance screen, ENOENT vs EACCES, propagation); misalignment — findings
(the five `readdir` enumerators, the `list_md_files` naming).

Round 1's mechanical check returned 13 `path-advisory` findings, all the
citation-form class; the repo-relative prefixes were applied.

## Plan Review — design

Plan revision reviewed: `2e4c33c420459e7d45bf64572f5d519f91ec5d8f`
Run key: `2e4c33c42045`

### Security Review

**State**: findings

Summary: moving the validator's symlink refusal out of the enumerator turns "traversal stays inside the task tree" from a structural property into an unfenced caller convention with no fixture and no stated ordering, so a link target's file contents could reach violation output; and the change is presented as behaviour-identical while reintroducing the stat-follow the existing code refuses and silently hiding dot-prefixed markdown from the consistency scan

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/design/2e4c33c42045/security.md`

### Best-Practice Review

**State**: findings

Summary: converting the consistency validator's file scan silently stops hidden markdown files from feeding its node records — an undeclared behaviour change presented as a hazard being closed, at a site where that hazard was never live; the shared directory-listing function is specified with two list-context return shapes nothing can tell apart, so one of its call forms must break; and the validator conversion is backed by a checklist tick rather than the existing regression tests plus a case for the new unreadable-directory trap

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/design/2e4c33c42045/best-practice.md`

### Improvements Review

**State**: findings

Summary: folding the two Consistency loops into the shared functions is right and the symlink post-filter is set-equivalent, but the change claims a dot-entry benefit its own parse_dirname gate already provides, leaves the recursive collector with no disposition for the new croak so one unreadable nested directory aborts the whole validator, and understates the caller-side re-parse the full-path return forces

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/design/2e4c33c42045/improvements.md`

### Robustness Review

**State**: findings

Summary: converting the consistency validator's two loops leaves its recursive enumerator's new fatal path undecided (protected today only by the order of two lines in a loop), and the mandated trap restores a silent skip for an unreadable task directory with no report, so an unreadable tree still returns a clean bill of health

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/design/2e4c33c42045/robustness.md`

### Misalignment Review

**State**: findings

Summary: the readdir census behind the corrected disposition table still misses a shipped migration script whose .md-listing loop is verbatim the duplicate the table converts elsewhere, and the new shared directory-lister discards the parsed task number that four of its converted callers immediately re-derive

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/design/2e4c33c42045/misalignment.md`

### Mechanical check

45 findings, all `path-advisory` of the `path:line` citation class that
`docs/conventions/cross-doc-references.md` itself requires and the checker
cannot resolve. No high-signal or `symbol` findings. Accepted, same as round 1.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design's central choice — two shared enumerators (`list_task_dirs`,
`list_md_files`) over one `_list_dir` body taking a `$select` coderef, rather than
per-site fixes — held unchanged through implementation and review.

Two design elements did not survive:
- **`build_glob` was never exported.** It existed to serve the one site expected to
  keep globbing legitimately; that site turned out to need two literal shapes and got
  `expand_source($dir, $leaf)` instead. The helper, its export, and its subtest all went.
- **The error-propagation design gained a constant it did not have.** `$UNREADABLE_PREFIX`
  was added after `enumerate_tasks`' trap failed to match `resolve_num`'s re-raise —
  the design specified two croak sites and one trap without specifying that they must
  agree on a string.

The `-d` pre-gate removal was designed as unconditional; implementation added one
argued exception (`next_task_num`), which is now recorded as a convention in
`docs/conventions/perl.md`.

## Lessons Learned
- **A design that names two throw sites and one catch site must also name the string
  they agree on.** Leaving that implicit produced a trap that matched neither raise and
  reintroduced the exact fatal-enumeration failure the design set out to remove.
- **Designing an exemption invites one.** The plan reserved a legitimate globbing site
  and a validator carve-out for it; deleting the site instead produced a stronger rule
  for less code. Worth asking, of any designed carve-out, whether the thing it protects
  is needed at all.
- **The design did not consider ordering cost.** "Sorted by basename" is a correctness
  statement that reads as free and is not: as a comparator it cost a 3.4× regression.
  Sort the key, not the derivation.
- Choosing a shared `_list_dir` over per-site fixes is what made the security sweep
  tractable — one body to reason about, thirteen call sites to re-point.
