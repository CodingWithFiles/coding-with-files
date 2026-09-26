# Recorded phase sets self-contained - Design
**Task**: 286 (bugfix)

## Task Reference
- **Tracker ID**: internal-286
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/286-recorded-phase-sets-self-contained
- **Template Version**: 2.1
- **Review Anchor**: 1f705be6dd62274f3dad1bb6970ffbbb9fcaaadf
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Make recorded phase sets self-contained: drop the current-template membership rule, and
add a git-history check (b- Goal). There are two halves:
- a self-referential well-formed rule on the status path, with no git (b- FR1, FR2);
- a historical check, run by `cwf-manage validate`. It compares each record with its
  type's templates at the task's history-derived reference commit. An approval is the
  only way a difference is accepted (b- FR3–FR9).

**Two parallel methods (b- Goal, D-H).**
- **Cheap**: the plan doc's record: the phase set, plus the **recorded type** header
  `**Task**: <num> (<type>)`. It runs on every `resolve`, uses no git, and is
  forgeable.
- **Exhaustive**: git history. It runs in `validate`, is costly, and is hard to
  forge.

Each reads only its own source, and neither reads a type's current template set. The
record is written only by code: `template-copier-v2.1` at creation and
`record-phase-sets` for backfill (D1b).

**Owner decisions, all made** (b- § Owner decisions):
- **D-A**: the vocabulary is the type directories' pool-linked symlinks (D1).
- **D-B**: narrowed is a violation; widened is a warning only under `--verbose` (D7).
- **D-D**: `record-phase-sets` is unchanged.
- **D-E**: approvals are human-only.
- **D-F**: no Baseline cross-check.
- **D-G**: the owner adds the deny rules to this repository; the install-time half is
  out of scope (§ Owner decisions raised here).

D-C is decided here (D5, D6). **D5 is the one place the tokens and their dispositions
are defined**; D7, Data Flow and Interface Design refer to it.

**Deviations from b-, each stricter than b-, from design-round security review:**
- `version-mismatch` and `no-type` are violations, not reported `unverifiable`. Both
  can be reached by committed file operations.
- A delete-and-re-add, or a move combined with a heavy edit, is linked by task number
  (D3b). It is not re-dated.
- `carrier-changed` is a new violation token.

None of these loosens b-, and none changes an owner decision: b- D-B already makes a
failed or forged check a violation.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Evidence (design prototype)
Scratch prototypes are in the Task 286 scratch leaf. The current one is
`histcheck4.pl`, and its output is `histcheck6.txt`.
- **`--follow` is unusable** (`histcheck.pl`). It followed task 109's `a-task-plan.md`
  back to `.cig/templates/pool/a-plan.md.template`: a plan file starts as a near-copy of
  its template, so git's similarity rename detection pairs the two. It also took 23.2 s.
- **One pass, with renames followed only inside the task tree** (`histcheck4.pl`,
  1.8 s, 290 carriers, historical type from the origin path):
  - 284 `agrees`, including all five subtasks and tasks 26–29 (through FR6);
  - 5 `unverifiable` (`no-templates`): tasks 1, 1, 1, 2 and 3, created under
    `implementation-guide/<type>/…/plan.md` before any v2.0 template existed;
  - 1 widened `differs`: Task 260;
  - 0 `type-changed`. This needs D3a's supported-type rule: without it,
    `parse_dirname` reads `1-cig-command-permissions` as type `cig` (`histcheck5.txt`).
- **Consequences**:
  - One override is needed, for Task 260 (b- FR9).
  - The Baseline is dropped (D-F): every current subtask's Baseline (275.1–275.3,
    283.1, 283.2) is unreachable from `HEAD`.

## Key Decisions

### D1 — Well-formed against the version vocabulary (FR1)
- **The one change to `CWF::TaskLayout::_record_well_formed`.** Its existing checks stay
  (carrier, `Template Version`, non-empty, names the carrier, supported type). Only the
  **rank lookup** changes: from `_type_set($version, $type)` to
  `_version_vocabulary($version)`.
- **v2.1 vocabulary (D-A).** A new `CWF::WorkflowFiles::V21::pool_linked_names($type)`,
  in V21 because it owns the private `$TEMPLATES_DIR`:
  - It lists `.cwf/templates/<type>/` and keeps each entry that meets both conditions:
    - `CWF::Validate::Templates::classify_entry` accepts it (a symlink whose target
      is exactly `../pool/<name>`);
    - **and** the target exists as a regular file.

    The existence test is a **deliberate addition** to the shared rule.
    `classify_entry` accepts a dangling link as long as it is correctly spelled. The
    owner's rule is "the ones that link to the pool", and a dangling link links to
    nothing.
  - Kept entries are mapped by `phase_entry_name`.
  - `CWF::Validate::Templates` is loaded by a `require` placed outside any `eval`:
    Templates `use`s V21, so a compile-time `use` in V21 would be circular.
  - Only the `classify_entry` call sits in the `eval`. A die there means the directory
    could not be read, so the type gets `determined => 0`. It does **not** silently drop
    one name (best-practice review).
  - Readable entries that are not pool links (regular files, wrong targets, dangling
    links) are simply excluded.
  - A readable directory with **zero** pool links is `determined => 0` for that type.
    An install that copied files instead of links then reads undetermined, not an
    empty vocabulary.
- `_version_vocabulary('2.1')` is the union of `pool_linked_names` over the determined
  types, sorted by name. It is `determined => 0` only when no type is determined. A
  letter shared by two different names across types does **not** undetermine it: the
  sorted order still ranks every name. The clash is made visible instead by D1a.
- **v2.0 vocabulary**: the union of the frozen `CWF::WorkflowFiles::V20` literal across
  types.
- **D1a — Cross-type letter clash (robustness review)**. `CWF::Validate::Templates::validate`
  gains a set-level `phase-letter` check across **all** type directories: two
  different pool-linked names that share a letter are a violation. Today's check is per
  directory only. The rule reuses `phase_letter_of` over derived names.
- **The type (b- FR1, the cheap method)**:
  - It is the **recorded type** when the header is well-formed.
  - Otherwise it is the caller's type, or else the directory name's, as today.
  - A well-formed recorded type **wins over a caller-supplied type**, and `resolve`
    returns it as `type`.
  - A **malformed header** makes the whole record malformed: it falls back and warns,
    through the existing carp.
  - "Supported" is `grep { $_ eq $type } supported_types()`. It never reads a type's
    current set (b- FR1 stated limit). This replaces the `_type_set(...)->{determined}`
    test the first draft used.
- **Header reader.** `CWF::WorkflowFiles::recorded_phase_set` gains a type result, in the
  same single read (no second parser).
  - The header region is every non-fenced line before the first `##` heading.
  - A loose match `^\*\*Task\*\*:` finds candidate lines.
  - The strict form is `our $TASK_HEADER_RE = qr/\A\*\*Task\*\*: ([0-9]+(?:\.[0-9]+)*)
    \(([a-z]+)\)\s*\z/aa`. It follows `$PHASE_SET_KEY_RE`'s style: `\z` and `/aa`, so
    no Unicode digits or spaces match.
  - Result: `type_state => recorded | absent | malformed`, `type`, `type_num`:
    - **absent**: no loose line;
    - **malformed**: more than one loose line, or a loose line that fails the strict
      form;
    - **recorded**: exactly one line that matches.
  - **Every return path defines `type_state`.** The header is computed right after
    decoding, before the `no-section` and cut-short returns. So a doc with a valid
    header but no `## Task Reference` still reports `type_state => recorded`. An absent
    file gives `type_state => absent`; an unreadable or undecodable one gives
    `malformed`.
  - `resolve` then requires `type_num eq` the directory's `parse_dirname` number, as a
    **string** comparison, so `275.1` differs from `275.10` and `01` from `1`. A
    different number → malformed. It also requires the type to be supported.
  - **The header state is independent of the phase-set state** (improvements and
    robustness reviews). `record_candidate` keeps its `state` exactly as today, driven
    by the phase set alone, and adds a separate `type_state` key from the same read.
    - A doc with a recorded phase set and no header stays `recorded`. It is compared
      in the history check (D5), and the migration never rewrites its phase set.
    - `CWF::Validate::Workflow`'s single unrecorded count becomes `state eq
      'candidate' || type_state eq 'absent'`. There is still one line (b- FR1a).
  - **Relation to `CWF::Validate::Consistency`** (misalignment review): that module
    compares a `**Task**:` number with the directory, but only inside `## Task
    Reference`, where no template puts the header, so in practice it never fires. This
    task leaves it unchanged. The header number check here belongs to the record's
    well-formedness. The dead check is recorded in BACKLOG, not folded in: wiring it to
    the line-2 header would make about 244 phase docs of every kind checkable for the
    first time, which is outside this task.
- **Stricter than the type set**: a regular file or a wrongly targeted entry in a type
  directory still counts toward that type's phase set (`template_phase_entries`), but
  not toward the vocabulary. The owner chose the stricter rule.
- **`phase_names_union` is untouched.** Its two callers are `CWF::Validate::TemplateRefs`
  and `security-review-changeset`.
- `version_vocabulary` is exported for D4's one caller.
- **Cost (b- NFR1)**: five directory listings per `resolve` of a recorded task, plus
  an `lstat`, a `readlink` and a `stat` per entry. The status run is timed before and
  after, and a regression past the threshold goes to the owner.
- **D-A residual** (glossary): a phase removed from every type leaves the vocabulary.
  That is a format change.

### D1b — Backfilling the type header (b- FR1a)
- **Writer**: `CWF::TaskState::task_type_header_set($plan_path, $num, $type)`, beside
  `phase_set_record_set`. It follows the same pattern: validate the input, write all or
  nothing with `atomic_write_text` and `mode => 'preserve'`, and read back.
  - It refuses unless the reader says `type_state eq 'absent'`. Any `**Task**:` line
    before the first `##`, well-formed or not, means the doc is never written.
  - It refuses an unsupported type, and a `$num` that does not match the directory.
  - It inserts `**Task**: <num> (<type>)` directly after the first H1 line. With no H1
    before the first `##`, it refuses (`no-title`).
  - It writes a trailing blank line only if the next line is not already blank.
- **Migration**: `record-phase-sets` reports and, with `--write`, backfills the header for
  every task whose `type_state` is absent. **This is a separate pass from the
  phase-set pass.** It calls only `task_type_header_set`, and it never calls
  `phase_set_record_set` on a doc that already has a recorded phase set. Its
  read-back checks only `type_state`. The type comes from `task_type_of` on the
  directory name, and the number from `parse_dirname`. Nothing is read from git (D-D).
  - Each write is read back: the task must then report `type_state eq 'recorded'`,
    with the same type and number.
  - A malformed header is reported as `type-header-malformed` and left alone for a
    human.
  - The existing report-only default and exit codes are unchanged.
- **This repository**: the 46 legacy docs. Their directory types are all supported
  (checked with `task_type_of` in e-).

### D2 — Status path stays git-free (FR2)
Nothing in D1 touches git, and `CWF::PhaseSetHistory` is loaded only by `cwf-manage`.
Status helpers already run git for other reasons, so the claim is scoped: no
*history-check* git call on the status path. There are three test assertions:
- `resolve` and `compare` run under an argv-logging `git` shim, and the log is empty;
- `status-aggregator-v2.1` runs as a subprocess, and the log shows no `ls-tree` and no
  `log -M`;
- `CWF::PhaseSetHistory` is not in `%INC`.

### D3 — Reference commit: one history pass (FR4)
- **One `git log`**, run from the git root through `capture_git` with the global
  options `--no-replace-objects --literal-pathspecs -c diff.renameLimit=0 -c
  log.showSignature=false`. The command is
  `log --topo-order --reverse --no-show-signature --no-relative --no-color --no-ext-diff
  --no-textconv -M --diff-filter=ADR --name-status -z --format=%x01%H -- <base-rel>/`.
  - `--topo-order` guarantees parents come before children. Replaying adds and
    deletes needs that; commit date order does not guarantee it under clock skew.
  - `--no-show-signature` stops a user's `log.showSignature` from putting text into
    the stream.
  - `renameLimit=0` stops rename detection being skipped silently on large commits.
  - `--no-relative` ignores a user's `diff.relative`.
- **Replay**. Each carrier path gets an **origin**: the commit that created it and the
  path it had at that commit.
  - `A` sets the origin. If an earlier carrier **for the same task number** was
    deleted (D3b), the origin is inherited from that deleted carrier.
  - `D` moves the path's origin into `%gone{<task-num>}` and clears the path.
  - `R` carries the source's origin to the destination only when all three hold:
    - the source is under `<base-rel>/`;
    - the source has an origin;
    - the basenames match: the same name, or a v1.0 → v2.0 pair from
      `@WORKFLOW_MAPPINGS` (`plan.md` → `a-plan.md`).

    Any other `R` is treated as `D` of the source followed by `A` of the destination.
  - The task number comes from `parse_dirname` on the path's task directory. The
    pre-Task-4 layout's number is still found this way, because the type does not
    have to be valid for the number to parse.
- **D3b — Continuity across delete and re-add (security review)**. Task numbers are
  never reused (`task-workflow next-num`). A carrier that reappears after a delete is
  therefore the same task, and keeps its **earliest** origin. The replay records its
  first historical type and carrier name. If the re-added carrier has a different type
  → `type-changed`. A different carrier name (`a-task-plan.md` ↔ `a-plan.md`) →
  `carrier-changed`.

  Deleting a file and adding it back cannot reset the history it is judged against.
  Tasks that share a number and **coexist** (the three legacy task 1s) are unaffected,
  because only a delete links them. A carrier that exists on disk and was committed
  once, but has since been deleted from history, is judged against its `%gone` origin.
  It does **not** read `not-committed`.
- **Parse invariant**: the only lines starting with `\x01` are headers, and every path
  token starts with `<base-rel>/`. A breach → `git-failed`.
- **Reference commit** = the origin commit's first parent.
- **D3a — Historical type**, taken from the origin path:
  - `parse_dirname` on its task directory, **accepted only if that type is in
    `supported_types()`** (the `\w+` charset otherwise reads `cig`);
  - failing that, for the pre-Task-4 layout `<base-rel>/<type>/<n>-<slug>/plan.md`,
    the segment under the base, if supported;
  - failing both → `no-type`.

  The historical type is compared with the **recorded type**. If that is absent or
  malformed, it is compared with the directory name's type. A difference →
  `type-changed`. D4 always measures against the historical type.
- **D3c — The type check runs first, and for every committed task** (b- FR3; security
  and robustness reviews):
  - It covers every enumerated task whose carrier has an origin, whatever the state of
    its phase set (absent, malformed or recorded).
  - `type-changed` and `no-type` are decided **before** any `unverifiable` cause.
    Comparing types needs only the origin path, not a template set.
  - A forged header over a deleted phase-set line is therefore a violation.
  - The set comparison (D4, D5) then runs only for tasks whose record is recorded and
    well-formed.
- **Nothing in the task's own files, and not its current directory name, decides the
  result.** The Baseline is not read (D-F). The carrier version comes from the origin's
  carrier name. FR1 requires `Template Version` to agree with the *current* carrier
  name. A difference between the two names is `carrier-changed` (D3b).
- **Stated limits**:
  - A move combined with a heavy edit falls below git's similarity threshold. It
    arrives as `D` + `A` of the same task number, so D3b links it (it is no longer
    silently re-dated).
  - An add inside a merge resolution shows no `--name-status` output by default, so
    that task reads `not-committed`. CwF histories are linear (project memory); an
    installing project that merges carries this limit.
  - Two same-named carriers swapped within one commit are accepted.
- **Why not `--follow`**: it followed a plan file into the template pool (§ Evidence).
  `plan-round-resolve`'s `capture_source_path` also records that `--follow` combined with
  `--reverse` silently prints nothing. A test asserts that a committed task is never
  `not-committed`.
- **Git hardening**: every call goes through `capture_git`. Revisions come only from
  this log. `<base-rel>` must pass `path_contained`.
- **Known consequence**: a task that changes its own type's templates is measured
  against the set from before the change. It reads `differs`, and an approval is the
  resolution. Task 260 is the case in this repository.

### D4 — Historical set (FR4a, FR6)
- `ls-tree -z --name-only <rev> -- .cwf/templates/<type>/`. When that yields no phase
  entries, the same at `.cig/templates/<type>/`.
  - Entries are mapped by `phase_entry_name`.
  - `<type>` is D3a's historical type, checked against `supported_types()` first.
- **Any non-zero `ls-tree` exit** → per-task `git-failed`. A missing path gives empty
  output with exit 0.
- **File-order rename (FR6)**: a module-private two-entry map is applied to every
  historical set. Its comment cites `migrate-v2.1-file-order` and gives the reason for
  a second copy (a frozen fact; sharing it would mean editing a hash-recorded
  migration).
- **Empty set** → `no-templates`. **A set not within
  `version_vocabulary(<origin carrier version>)`** → `version-mismatch`.
- **Memo**: `(rev, type) → set`, local to one `check` call.

### D5 — `CWF::PhaseSetHistory`: tokens, classes, dispositions (authoritative)
- `check($git_root, %opt)` (`%opt`: `base`, for tests) returns:
  `{ repo_wide => [ { token, detail } ], tasks => [ { task, num, class, token, history_only,
  record_only, from_type, to_type } ], approvals => { state, uncommitted, stale => [ { task,
  why } ] }, counts => { class => n } }`.
- `violations($result)` → a list of violation hashrefs, in the shape every validator
  returns. `cwf-manage` puts them into `@all_violations` alongside the other validators
  (improvements review). The module prints nothing.
- **Scope**: `enumerate_tasks($base)`, subtasks included.
  - The type check (D3c) covers every task with an origin.
  - The set comparison covers every task with `record_candidate(...)->{state} eq
    'recorded'`, whatever its `type_state`. That is every record `resolve` uses. A
    deleted header over a narrowed phase set is therefore still compared, and still a
    violation.
- **Classes**: `agrees`, `approved`, `differs`, `unverifiable`, `failed`. Narrowed means
  `history_only` is non-empty; widened means `record_only` is non-empty.

| Token | Scope | Class | Disposition |
|---|---|---|---|
| (narrowed) | task | `differs` | **violation** |
| (widened) | task | `differs` | reported, verbose only |
| `type-changed` | task | `differs` | **violation** |
| `carrier-changed` | task | `differs` | **violation** |
| `version-mismatch` | task | `differs` | **violation** (security review: reachable through the carrier name) |
| `no-type` | task | `unverifiable` | **violation** (security review) |
| `not-committed` | task | `unverifiable` | reported (every new task before its first checkpoint) |
| `root-commit` | task | `unverifiable` | reported |
| `no-templates` | task | `unverifiable` | reported (the five legacy tasks here) |
| `git-failed` | task | `failed` | **violation** |
| `git-failed` | repo | — | **violation** (the log pass fails, or a parse-invariant breach) |
| `internal-error` | repo | — | **violation** (an unexpected die; detail on stderr) |
| `tree-unreadable` | repo | — | **violation** (`enumerate_tasks` dies with `UNREADABLE_PREFIX`; no per-task work) |
| `git-unavailable` | repo | — | reported (git cannot be run) |
| `not-a-work-tree` | repo | — | reported |
| `no-commits` | repo | — | reported (`rev-parse --verify -q HEAD` fails: a fresh `git init`) |
| `shallow` | repo | — | reported (any of `--is-shallow-repository`, `.git/shallow`, `.git/info/grafts`, as in `plan-round-resolve`'s `repo_is_shallow`, three probes copied) |
| `no-task-base` | repo | — | reported (`find_base_dir` undef, or the base fails `path_contained`: nothing to check) |
| `approvals-unreadable` | store | — | reported; no approvals applied |
| `approvals-uncommitted` | store | — | reported; only the committed copy applies |
| stale (`no-such-task`, `record-changed`, `now-agrees`, `not-recorded`, `type-changed-since`) | store entry | — | reported |

- A repo-wide token of either disposition stops per-task work. Every recorded task is
  then counted under that token.
- **Never throws**: `eval { …; 1 } or do { my $err = $@ // 'unknown'; … }`. A die is
  classed by its prefix: `UNREADABLE_PREFIX` → `tree-unreadable`, anything else →
  `internal-error`. The detail is the first line of the error with control characters
  replaced.

### D6 — Approvals (FR7, D-E)
- **Store**: `<task base>/phase-set-approvals.json`, tracked. Its shape is
  `{ "approvals": [ { "task": "<task-path>", "phase_set": [ … ], "from_type": "<type>" } ] }`.
  - `from_type` is required exactly when the task's token is `type-changed`. It
    records the historical type being approved, and a later type change makes the
    entry stale (`type-changed-since`).
  - `task` is resolved by exact match (`resolve_any`).
  - `phase_set` is the record's normalised names.
- **Reader** `load_approvals($git_root, $base_rel)` reads **the committed copy at `HEAD`
  only**:
  - `ls-tree -z HEAD -- <base-rel>/phase-set-approvals.json`: no entry → no approvals;
    a mode other than `100644` → `approvals-unreadable`;
  - otherwise `cat-file blob <sha>` and `JSON::PP`. A bad shape or a duplicate task →
    `approvals-unreadable` (fail closed);
  - no `HEAD` → covered by the repo-wide `no-commits`.
- **Uncommitted comparison**: the working-tree file is read with `read_regular`. The
  file existing but differing from the `HEAD` blob, being absent from `HEAD`, or being
  refused by `read_regular` (a symlink or a directory) → `approvals-uncommitted`. None
  of these is applied.
- **Applies** when the task resolves, its class would be `differs`, `phase_set` equals
  the record's names, and (for `type-changed`) `from_type` matches. Otherwise the entry
  is stale.
- **Writer** `write_approval($base, $task_path, \@names, $from_type)` writes the
  **working-tree** file:
  - It refuses if that file exists and does not parse under the same shape rules,
    naming the file.
  - It replaces the task's entry and sorts the entries.
  - It writes through `atomic_write_json` with `mode => 'preserve'` (0600 when new).
- **CLI** `cwf-manage approve-phase-set <task-path>`:
  1. TTY guard (`-t STDIN && -t STDOUT`, through `_tty_ok`), as in
     `cwf-apply-artefacts`. It is friction, not a control (`script(1)` can supply a
     pty).
  2. `check`. Refuse unless the task's class is `differs`.
  3. Print the task, the direction(s), the names found only in history and only in the
     record and, for `type-changed`, the historical and current types. Every value is
     clamped.
  4. `write_approval`, then print that the approval applies only once committed.

  Steps 2–4 take an output handle, so they can be tested without a pty.
- **Control, stated plainly**: approvals are *detected*, not prevented.
  - An approval counts only once committed, so it is in a reviewable changeset.
  - Every applied approval is listed on every validate run.
  - D-G's deny rules add friction in this repository.
- **No revoke subcommand**: deleting an entry makes the check stricter, so a hand edit
  is enough.

### D7 — Reporting in `cwf-manage validate` (FR8)
- **Placement**: one guarded call, `eval { $h = check(…); push @phase_set_violations,
  violations($h); 1 } or do { push an internal-error violation }`, **before**
  `@all_violations` is assembled. `@phase_set_violations` is then part of that list,
  so it is counted by the `validate: OK` test. A die during rendering cannot lose the
  `@security` report.
- **`--verbose`**: `cwf-manage validate [--verbose]`, parsed from `@ARGV` in the
  pattern `fix-security` uses for `--dry-run`. An unknown validate argument → exit 2.
- **Violation text**: category `WORKFLOW`, field `**Phase Set**`. `actual` and
  `expected` are the clamped name lists, or the types for `type-changed`. `fix` reads:
  "restore the record, or have the owner run `cwf-manage approve-phase-set <task>` in
  a terminal and commit the approvals file". A failed check's `fix` names the token
  instead.
- **Reported lines** are printed after the existing Task-285 lines, in their `log_msg`
  pattern:
  - **Always**:
    - one line per `unverifiable` token (`<n> task(s) cannot be checked against
      history (<token>): <nums>`);
    - one line per reported repo-wide token;
    - approved (`<n> task(s) differ from history by owner approval: <nums>`);
    - one line per stale entry;
    - `approvals-unreadable` (`phase-set approvals file could not be read; no
      approvals applied (<path>)`);
    - `approvals-uncommitted` (`phase-set approvals file has uncommitted changes; only
      the committed copy is applied (<path>)`).
  - **`--verbose` only**: widened lines and the counts line.
  - **The exit status never depends on `--verbose`.**
- **Output hygiene**:
  - Task numbers come from `parse_dirname`.
  - Names, types and task-paths go through `clamp_name`, and a value that fails is
    withheld and counted.
  - The only thing printed from the store is a task-path that `resolve_any`
    resolved.
  - `internal-error` details go to stderr.

### D8 — `record-phase-sets`: no history, plus the header backfill (D-D, D-H)
It still reads no git (D-D). Its read-back uses `record_candidate`, which follows D1. It
gains the header backfill (D1b).

### D9 — Docs and tests (FR10)
- **Glossary**:
  - The `recorded phase set` entry states D1 and the record's two parts. It adds a
    **recorded type** term, or a new entry for it.
  - The `layout` entry: the type comes from the recorded type first, and from the
    directory name only as a fallback.
  - New entries, each with **See**: `version vocabulary` (with the D-A residual),
    `reference commit`, `historical set`, `phase-set approval` (with D6's control).
- **Header tests**:
  - `t/workflowfiles.t` or `t/tasklayout.t`: absent, recorded, unparseable, a second
    line, a mismatched number, `275.1` vs `275.10`, non-ASCII digits, a header with no
    Task Reference section, an unsupported type, and a recorded type winning over a
    caller type (and returned).
  - `record_candidate`: a recorded phase set with no header stays `recorded`, with
    `type_state => absent`.
  - `t/record-phase-sets.t`: a legacy doc with a recorded phase set and a missing phase
    file → `--write` adds only the header, and the Phase Set line is byte-identical
    afterwards.
  - `t/phase-set-history.t`: header deleted and phase set narrowed → narrowed violation.
  - `t/record-phase-sets.t`: backfill, report-only, never touching a doc that has a
    header, `no-title`, read-back.
  - `t/phase-set-history.t`: a forged header with the phase set deleted →
    `type-changed`; a changed type with no templates → `type-changed`, not
    `unverifiable`.
- **`.cwf/docs/abstractions/central-template-pool.md`**: the removed-phase leak is now
  a non-leak, and it names the historical check.
- **Caller-listing comments** (misalignment review):
  - `phase_entry_name`'s header in `WorkflowFiles.pm` gains `pool_linked_names` as a
    reader;
  - `classify_entry`'s header in `.cwf/lib/CWF/Validate/Templates.pm` names V21 as its third caller,
    and says why V21 adds an existence test.
- **`t/tasklayout.t`**:
  - TC-20b's off-set case becomes an admission;
  - an unsupported-type refusal;
  - one type undetermined;
  - a regular-file-only name outside the vocabulary.
- **The V21 test** (`t/workflowfiles-v21.t`), for `pool_linked_names`:
  - it keeps valid pool links, and drops regular files, wrong targets and dangling
    links;
  - a readable directory with zero links, or a `classify_entry` die, gives
    `determined => 0`.
- **The templates validator test**: a cross-type letter clash is a `phase-letter`
  violation (D1a).
- **`t/phase-set-history.t`** (fixtures on a real temporary repo, built with
  `CWFTest::Fixtures`), one case per D5 token and class, plus:
  - a moved directory is dated to its creation;
  - a v1.0 `plan.md` move;
  - a delete then re-add keeps its earliest origin;
  - delete-and-re-add under another type → `type-changed`;
  - carrier renamed to `a-plan.md` → `carrier-changed`;
  - moved plus heavily edited → linked by task number;
  - legacy coexisting duplicate numbers are unaffected;
  - a committed-then-deleted carrier still present on disk is judged against `%gone`;
  - the file-order rename;
  - a subtask after its parent changed templates;
  - a pre-Task-4 dirname word (`1-cig-…`);
  - a committed task is never `not-committed`;
  - `--topo-order` holds under a date-skewed fixture;
  - the store: apply; void on a name change; keep on a whitespace-only edit; each
    stale reason; duplicates; unparseable; a `HEAD` symlink; working-tree-only,
    differing, and symlinked working copies → `approvals-uncommitted`; writer refusal;
    a `type-changed` approval with `from_type`;
  - `internal-error` distinct from `git-failed`, and `tree-unreadable`.
- **A validate end-to-end test** (the `t/cwf-manage-fix-security.t` fixture pattern):
  - narrowed → exit 1;
  - widened → exit 0, and its line appears only under `--verbose`;
  - `no-commits` → exit 0;
  - `internal-error` → exit 1, and the detail is on stderr.
- **The CLI test**: the TTY refusal; `_tty_ok` in all four combinations; a
  not-`differs` refusal; a write; a `type-changed` display.
- **D2's shim test.**
- **`.cwf/security/script-hashes.json`**: add the new module; refresh `TaskLayout.pm`,
  `V21.pm`, `.cwf/lib/CWF/Validate/Templates.pm`, `.cwf/lib/CWF/Validate/Workflow.pm`,
  `WorkflowFiles.pm`, `TaskState.pm`, `cwf-manage`,
  `.cwf/scripts/migrations/record-phase-sets`, the glossary and
  `central-template-pool.md`.

## Owner decisions raised here (both decided: accepted)
- **D-F — No Baseline cross-check.** It gates nothing, flags every subtask, and gives
  an edited Baseline a way to downgrade a result. Applied: b- FR4 reads no Baseline.
- **D-G — Deny rules.**
  - **In this repository**, the owner adds three things by hand:
    - a `permissions.deny` entry for
      `Bash(.cwf/scripts/cwf-manage approve-phase-set:*)`;
    - Edit and Write deny entries for the store path;
    - a CLAUDE.md File Protection entry.

    This task edits none of these files.
  - **The install-time half is out of scope, not deferred silently.**
    `cwf-claude-settings-merge` merges only `permissions.allow`. It counts only a
    `Read(...)` deny as CwF-owned (improvements and security reviews). Carrying
    `Bash`/`Edit`/`Write` denies to installs would need a second ownership rule in that
    merge. The owner called that part optional, and it is flagged to the owner at
    handover as a possible separate task.

## System Design
### Component Overview
- **`CWF::WorkflowFiles`** (changed): `recorded_phase_set` returns the header type.
- **`CWF::TaskState`** (changed): `task_type_header_set`.
- **`record-phase-sets`** (changed): the header backfill.
- **`CWF::WorkflowFiles::V21`** (changed): `pool_linked_names`.
- **`CWF::TaskLayout`** (changed): `_version_vocabulary`, `version_vocabulary`, and the
  rank change.
- **`CWF::Validate::Templates`** (changed): the cross-type `phase-letter` check (D1a).
- **`CWF::PhaseSetHistory`** (new): `check`, `violations`, `load_approvals`,
  `write_approval`. It prints nothing and never throws, apart from the writer's
  refusal.
- **`cwf-manage`** (changed): the `validate` guarded call, reported lines and
  `--verbose`; the new `approve-phase-set`.
- **`phase-set-approvals.json`** (new, project data).

### Data Flow
1. `cwf-manage validate`: the guarded call runs `check` and `violations` before
   `@all_violations` is assembled (D7).
2. `check` runs the repo-wide probes (D5). Any repo-wide token stops per-task work.
3. One `git log` replay (D3) gives each carrier's origin, origin path, historical type
   and carrier name.
4. Per recorded task: the reference is the origin's parent; the historical set comes
   from `ls-tree` (D4); tokens and class come from D5.
5. The approvals are read from `HEAD` (D6) and applied, and stale entries are
   collected.
6. `violations` turns D5's violation rows into hashrefs, and `cwf-manage` prints the
   reported rows (D7).
7. `approve-phase-set`: TTY guard, `check`, display, `write_approval`. The owner
   commits the file, and only then does the approval apply.

## Interface Design
### Library
- `CWF::WorkflowFiles::recorded_phase_set($plan)` → as today, plus `type_state`,
  `type`, `type_num`.
- `CWF::TaskState::task_type_header_set($plan, $num, $type)` → dies with `[CWF] ERROR:`
  on refusal.
- `CWF::WorkflowFiles::V21::pool_linked_names($type)` → `{ determined, files }`.
- `CWF::TaskLayout::version_vocabulary($version)` → `{ determined, files }`.
- `CWF::PhaseSetHistory::check($git_root, %opt)` → the D5 hashref.
- `CWF::PhaseSetHistory::violations($result)` → a list of violation hashrefs.
- `CWF::PhaseSetHistory::load_approvals($git_root, $base_rel)` → `{ state => ok |
  none | unreadable, entries, uncommitted }`.
- `CWF::PhaseSetHistory::write_approval($base, $task_path, \@names, $from_type)` →
  dies with `[CWF] ERROR:` on refusal.

### CLI
- `cwf-manage approve-phase-set <task-path>`: exit 0 when written; 1 on a refusal (no
  TTY, not `differs`, unresolvable, unreadable working store); 2 on a usage error.
- `cwf-manage validate [--verbose]`: new lines only. The exit status changes only
  through D5's violations.

### Data
- `phase-set-approvals.json`: the D6 shape, `atomic_write_json` style, 0600 when new.

## Constraints
- Core Perl only (`JSON::PP`); `#!/usr/bin/env perl`; `use utf8;`.
- `git ... -z` for every path read.
- The status path loads no module that runs the history check.
- Hash manifest entries are added or refreshed.
- No harness settings file and no CLAUDE.md is edited (D-G is the owner's).

## Decomposition Check
- [ ] **Time / People / Risk**: no.
- [x] **Complexity**: the rule, the history check and approvals, one module entry point
      each.
- [ ] **Independence**: D1 alone is possible; the owner asked for all of it.

No decomposition.

## Validation
- [x] Design review completed (plan review below)
- [x] Owner decisions D-A, D-B, D-D, D-E, D-F, D-G decided (2026-09-26)
- [ ] The shipped module reproduces the prototype evidence (g-)

## Plan Review — design

Plan revision reviewed: `9f0408545f37f546a67aad56a9ce15b90ac25b52`
Run key: `9f0408545f37-1790437449`

### Security Review

**State**: no findings

Summary: earlier findings on delete/re-add origin reset, log-only version and type tokens, the install-time deny rules, forged-header escape and unpinned header parsing are all applied; the new type-header reader and backfill writer add no unguarded surface

### Best-Practice Review

**State**: findings

Summary: the planned strict type-header regex uses a line-end anchor and no ASCII flag, so it accepts Unicode digits and spaces, unlike the string-end-anchored /aa phase-set regex in the same reader; last round's eval and contract findings are both applied

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/plan-reviews/design/9f0408545f37-1790437449/best-practice.md`

### Improvements Review

**State**: findings

Summary: the design reports a missing type header as the same 'needs a phase set written' state the migration and history check read, so the backfill rewrites phase sets and fails its read-back, and those tasks skip the history comparison; add a separate header-state field instead

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/plan-reviews/design/9f0408545f37-1790437449/improvements.md`

### Robustness Review

**State**: findings

Summary: a plan file missing its type header still has its phase set honoured on the status path but is excluded from the history comparison, so deleting the header plus narrowing the set evades validate; the migration would also rewrite already-recorded phase sets for such docs and fail its own read-back; header result undefined on the reader's early returns; dotted task-number match needs string comparison

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/plan-reviews/design/9f0408545f37-1790437449/robustness.md`

### Misalignment Review

**State**: findings

Summary: the new plan-doc type-header reader adds a task-number-vs-directory check alongside the existing Consistency validator one, which only looks inside the Task Reference section and so never sees the line-2 header; the plan must say which is kept, or make one parser serve both

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/plan-reviews/design/9f0408545f37-1790437449/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Built as designed, plus review-driven additions: the `partial-clone` token,
`type_state` `unreadable`, same-number deletes kept apart (`_take_gone`), and
`no-type` made approvable.

## Lessons Learned
The replay's edge cases (same-number tasks deleted in one commit, grafts and
replace refs) were found by the exec reviewers, not the design reviews.
