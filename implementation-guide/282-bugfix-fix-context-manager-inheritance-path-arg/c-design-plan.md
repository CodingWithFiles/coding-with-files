# fix context-manager inheritance path arg - Design
**Task**: 282 (bugfix)

## Task Reference
- **Task ID**: internal-282
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/282-fix-context-manager-inheritance-path-arg
- **Template Version**: 2.1
- **Review Anchor**: f9926d9c0e916d12c14c8c442bb579e15dce3991
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Design the three-term vocabulary (task-num, task-path, task-id), the resolver change that
makes `inheritance` (and its twin, `status`) accept task-ids, and the method for a full,
checkable sweep. Requirements: `b-requirements-plan.md` FR1–FR6, NFR1–NFR5, AC1–AC8.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Measured this phase (baseline `9ca7520c`)
- **`inheritance` is not alone.** Four versioned backends take a raw positional through
  `normalize` + `validate` + `resolve` instead of `resolve_arg`:
  `context-inheritance-v2.{0,1}` and `status-aggregator-v2.{0,1}`. Both families sit behind
  a trampoline (`context-manager.d/inheritance`, `workflow-manager.d/status`) that calls
  `detect_version($ARGV[0])`. `/cwf-status [task-path]` (COMMANDS.md:41) is documented as
  taking a task-path and has the same defect. `cwf-active-hours` validates a task-num,
  which is its correct contract, so it is not affected.
- **`detect_version` only recognises numbers** (`VersionRouter.pm:25`,
  `/^\d+(\.\d+)*$/`). Any other form falls to the no-task default `v2.1`, so a v2.0 task
  named by its directory is routed to the v2.1 backend. Fixing only the backend would still
  pick the wrong backend.
- **The trampolines cannot parse their backends' arguments.** `status` has seven options,
  some taking values; the trampoline has no spec for them and passes `$ARGV[0]` blind.
  Rewriting argv in the trampoline would mean a second option parser per helper.
- **`parent_path` holds a task-num.** `resolve_num` returns `parent_path => get_parent($num)`
  (`TaskPath.pm:320,328`), and `context-manager hierarchy --format=json` emits it.
  `retrospective-extras.md:184-193` reads it and passes it back to `hierarchy`.
- **`parse_dirname`** (`TaskPath.pm:686`) matches `^(\d+(?:\.\d+)*)-(\w+)-(.+)$` — the
  task-path element shape, usable for the ancestry check.
- **`{{taskId}}`**: ten pool templates, three producers (`TemplateCopier/Core.pm:52`,
  `template-copier-v2.0:224`, `-v2.1:456`), plus `t/templatecopier.t:27-48`. No reader.
- **`cwf-status` passes `{arguments}` straight into a Bash command** (SKILL.md:22) with
  no screen; the phase skills screen through the preamble.

## Key Decisions

### D1 — The glossary owns the terms; the preamble screens task-nums
- **Decision**: Add glossary entries `task-num`, `task-path`, `task-id` and `tracker id`
  as stated in b §Owner decisions, with the mapping to `CWF::TaskPath`'s form names
  (leaf task-path = `dir-basename`, branch tail = `branch-segment`) and the uniqueness
  dependency citing the collision BACKLOG entry. Remove "Task path / task number" from the
  glossary's "Not defined here" list (task type stays delegated). In
  `workflow-preamble.md`, `## Task Path Validation` becomes `## Task-num Validation`; it
  keeps its rule and its injection rationale unchanged, and cites the glossary.
- **Also**: the glossary's existing `slug` entry says slugs are made by "truncating to 50
  characters". The copier refuses past 50 (`template-copier-v2.1:126-128`). The entry is
  corrected to "refused past `SLUG_MAX_LEN` (50)", and states the canonical form: the
  output of `generate_slug`.
- **Rationale**: FR1: one home, others cite it. The preamble's section is a *screen*, not a
  definition. It only needs to say which kind it admits.
- **Trade-offs**: Renaming the heading changes its anchor. `CWF::Validate::SectionRefs` will
  flag any stale citation, which is the check we want.

### D2 — Resolve task-ids in `detect_version` and in the backends, not in the trampolines
- **Decision**:
  - The trampolines pass `detect_version` the **first argv element that does not begin
    with `-`**, or `''` when there is none, instead of blind `$ARGV[0]`. This is exact:
    `CWF::Options` accepts values only as `--opt=value` (`Options.pm:62,77-79`), so a
    non-dash token is always the positional. It fixes today's misroute of
    `status --workflow 1-feature-x`.
  - `detect_version($arg)`: when `$arg` is non-empty, resolve it with `resolve_any` (any
    task-id) and return that task's format. When it does not resolve, return the existing
    default unchanged. The backend then refuses loudly (below), so the default never
    produces output for an unresolved task.
  - **A die in resolution propagates.** `resolve_any` can croak on an unreadable base
    directory. The router does not trap it: the backend would hit the same croak, and D11
    treats any non-zero, non-3 exit as failure.
  - The default route is also safe as a backstop. The v2.1 backends detect format per
    directory (`CWF::TaskLayout::compare`, `context-inheritance-v2.1:119`,
    `status-aggregator-v2.1:112`), so a task that reaches them by default is still read
    correctly.
  - The four backends replace `normalize`/`validate`/`resolve` on the raw positional with
    `resolve_arg(undef, undef, $positional)`. They carry on with the canonical `num`, and
    map the reason to their existing exit codes: `missing`/`invalid`/`conflicting` → 1,
    otherwise → 2. `status` with no positional stays a whole-tree sweep.
  - The trampolines are otherwise unchanged apart from comments and usage text.
- **Rationale**:
  - Correct (R1): the version is detected from the resolved task, so each form reaches the
    right backend.
  - One implementation (NFR3): `resolve_any` does all resolution. No argv rewriting and no
    second option parser. Each backend already owns its option parse and adds one call.
  - Consistency: this is the call `hierarchy` and `workflow-manager {control,gate}` already
    make.
- **Trade-offs**:
  - Resolution runs twice (router, then backend), so it enumerates the task tree twice.
    **Proposed NFR1 amendment (pending owner acceptance at plan review, 2026-09-23):**
    "`inheritance`/`status` resolution costs at most two task enumerations (router plus
    backend)". The cost is one extra `readdir` walk, milliseconds against a process exec.
    The e-plan measures against the amended bound, not the original.
  - The two v2.0 backends are deprecated but live (VersionRouter routes v2.0 tasks to
    them), so they get the same change.
  - `detect_version`'s *no-task* branch is untouched (b Constraints).
- **Rejected**:
  - Resolving once in the trampoline and passing the canonical num on. This needs the
    backend's option spec in the trampoline, a second parser.
  - A shared "route_resolved" function. It saves nothing once the resolution is a single
    call in each backend.

### D3 — A full task-path's ancestors are checked, in `resolve_any`, for every helper
- **Decision**: After `resolve_any` resolves the leaf to task T:
  - Split the raw input on `/` and **drop empty and `.` components**, so `a//b` and `a/./b`
    are checked the same as `a/b`. (`..` is already refused before this point.)
  - Take the run of components **immediately preceding** the leaf that are shaped as
    task-path elements.
  - "Shaped as an element" means `CWF::TaskPath::parse_dirname` returns a result. D13
    tightens that function to `\A…\z` with `/aa`. The result is used to classify only; no
    value is trusted.
  - A component that is not an ASCII element (e.g. `1-büg-x`) ends the run, exactly as
    `junk` does. That is safe: every on-disk task dirname is ASCII (measured 2026-09-23
    over the whole tree), so such a component cannot be any real ancestor's name. The
    check then rests on the leaf, which `resolve_any` already matched exactly.
  - Each classified component must `eq` the on-disk dirname of T's ancestor at the
    corresponding depth, counting back from the leaf.
  - A mismatch, or more elements than T has ancestors, returns the existing no-match
    reason, which is input-free.
  - Components that are not element-shaped end the run, so `implementation-guide/`,
    absolute prefixes and the legacy `1/1.1/1.1.1` numeric form are unaffected.
  - A suffix of the chain (`1.1-x/1.1.1-y`) is accepted: each element it names is
    verified.
  - Once D13 tightens it, `parse_dirname` is safe on raw input. Its invariant comment
    (`TaskPath.pm:684-685`) is rewritten to say so. Its header states that the returned
    slug is **not validated**, and that a caller using the slug as a value must check it
    itself (security round 2).
- **Rationale**: FR3 and robustness finding 1. Doing it in `resolve_any` gives every helper
  the same answer (NFR3). The check only **narrows** what is accepted (NFR4): it rejects
  input that was silently mis-resolved, and accepts nothing new.
- **Trade-offs**: A behaviour change for every task-resolving helper, but only for input
  that names a chain the tree does not have. Ancestors come from the resolved record's
  path, so there is no extra enumeration.

### D4 — Flags keep their names; documentation says what each call passes
- **Decision**: No `--task-id` flag. `--task-num` and `--task-path` stay synonyms (FR6),
  each accepting any task-id. Call sites that pass a number document
  `--task-num=<task-num>`, and ones that pass a name document `--task-path=<task-path>`.
  Every helper's usage text states once that either flag takes any task-id and cites the
  glossary.
- **Rationale**: A third synonym is one more part (R3) and keeps both old flags anyway
  under FR6. What misled callers was the documentation, not the flag's behaviour, since it
  accepts more than its name suggests.
- **Trade-offs**: A flag named `--task-num` still accepts a task-path. It is lenient, not
  wrong, and the usage text says so.

### D5 — `CWF::TaskPath` keeps its name; its insides use the terms
- **Decision**:
  - Keep the module name. Its header comment is rewritten to "identify tasks: parse,
    format and resolve task-nums, task-paths and task-ids", and the form-name block at
    `:435-455` uses the glossary terms.
  - Rename identifiers that hold a number but say "path": `get_parent($path)` args and
    comments, the resolver record key `parent_path` → `parent_num`, and backend locals
    `$task_path` → `$task_num` or `$task_id` by what they hold.
  - `normalize`'s comment ("task path") is corrected to what it does: reduce a
    slash-separated identifier to its last component.
- **Rationale**: The module does handle task-paths (dirnames, ancestry), so renaming it
  costs ~40 `use` sites for no behaviour. In-repo identifiers need no alias (FR6).
- **Trade-offs**: `TaskPath` is slightly narrower than its subject. The header says so.

### D6 — `hierarchy`'s JSON key `parent_path` is renamed `parent_num`
- **Decision**:
  - `context-manager hierarchy --format=json` renames the key `parent_path` to
    `parent_num`. The value is unchanged (the parent's task-num, `""` when top-level), and
    no `parent_path` key is emitted.
  - The markdown `Parent:` line keeps printing the number.
  - `retrospective-extras.md:184-193` reads `parent_num` in all four places. Step 3 passes
    a digits-only value to `hierarchy`, exactly as today.
- **Rationale**:
  - Improvements finding 1: no consumer needs the parent's task-path.
  - Security finding 1: a directory name in a model-built Bash call is new surface, and a
    digits-only value is not.
  - It matches D5's rename of the resolver record key, and a missing key breaks loudly
    where a changed value would mislead silently.
- **Trade-offs**: An external reader of `parent_path` gets a missing key. **FR6 break —
  owner decision at plan review**, CHANGELOG entry if approved. The alternative is to emit
  both keys for one release, which is the kind of detritus the owner asked to avoid.

### D7 — Skills take a task-num; `cwf-status` gets the screen
- **Decision**:
  - Skill arguments stay **task-num only**. Placeholders become `<task-num>` in every
    skill, COMMANDS.md, README.md and the "Next Steps" lines. `/cwf-new-subtask` becomes
    `<parent-num> <num>`.
  - `cwf-status` gets a screen before `{arguments}` reaches its Bash line, keeping its
    documented flag passthrough (security finding 3). Its arguments are split on
    whitespace:
    - At most one word may be a task-num, using the preamble's rule.
    - Every other word must exactly match a fixed allowlist: `--workflow`, `--no-workflow`,
      `--limit=<digits>`, `--depth=<-1 or digits>`, `--sort=numeric|date|modified`,
      `--format=markdown|json`.
    - Anything else stops the skill with a refusal that does not echo the word.
  - `/cwf-status`'s documented `[task-path]` becomes `[task-num]`. The helper beneath it
    accepts any task-id (D2), but the skill boundary admits only the screened kind.
- **Why the screen is model-applied, not a script** (best-practice round 2 suggested a
  script):
  - The hazard is the model **composing** a Bash command line from `{arguments}`. Any
    helper that receives the raw arguments has to be invoked through such a command line,
    so it cannot sit in front of the shell. The screen has to act before composition.
  - This is the same reason the preamble's task-num screen is prose.
  - A deterministic guard at that boundary would be a PreToolUse hook on the composed
    command, which is out of scope here. It is recorded as a follow-up in BACKLOG at
    retrospective.
- **Rationale**: Widening skill arguments was not requested, and it would need the NFR4
  allowlist rule. The `cwf-status` screen closes an existing gap the placeholder edit
  touches anyway (security reviewer's threat (a) surface).
- **Trade-offs**: A human cannot type `/cwf-status 282-bugfix-…`. That was already true.

### D8 — Tracker field: `**Tracker ID**` / `{{trackerId}}`
- **Decision**: In the ten pool templates, `**Task ID**: {{taskId}}` becomes
  `**Tracker ID**: {{trackerId}}`. The one live producer, `template-copier-v2.1`, is
  renamed in the same change. The other two producers are deleted (D14). The value stays `internal-<num>`. Existing task files keep their old
  label (records).
- **Rationale**: FR5 and the owner decision. "Tracker" matches the task-management
  integration (GitHub/GitLab/JIRA) the field was built for.
- **Trade-offs**: Old and new wf files differ in one label. Nothing reads it (measured).

### D9 — No echo: every touched message is input-free
- **Decision**:
  - Every message in the four backends that interpolates the raw argument
    (`context-inheritance-v2.1:53,67`, `-v2.0:49,63`, `status-aggregator-v2.1:422,428`,
    `-v2.0:307,313`) is replaced by `resolve_arg`'s input-free reason, prefixed `Error:`.
  - Any other message the sweep edits drops its interpolation of caller input.
  - Messages that interpolate a **resolved, canonical** value (a num from the resolver)
    may keep it: that is enumerated data, not input.
- **Rationale**: NFR4 no-echo, and security finding 2.

### D10 — Sweep method: a fixed command, a committed record, the rename checklist
- **Decision**:
  - **The command** is fixed before any edit and recorded verbatim at the head of the
    record: `git grep -z -n -i -E` over the NFR3 live-surface pathspecs (NUL-separated per
    `docs/conventions/git-path-output.md`), for the patterns `task[-_ ]?path`,
    `task[-_ ]?id\b`, `taskId`, `parent[-_ ]?path`, `<parent-path>` and `{task-path}`.
    Task-num spellings are not searched: they are the target term, and a task-num holding a
    name is not the defect class here.
  - **The record** is `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/sweep-classification.md`,
    committed. Rows are keyed by **file plus matched line text**, never line number, because
    edits shift lines. Each row carries its **kind** (holds task-num / task-path / task-id /
    tracker-id / other-meaning) and a **final classification** (`keep` or `changed`), with
    the action taken. Rows are grouped by file, so a file whose hits share one kind gets one
    rationale.
  - A scratch comparator script re-runs the command and matches each hit to a row by
    (file, line text).
  - **Renamed artefacts** (the template field and variable, the preamble heading, the
    `parent_path` record key and JSON field, skill placeholders) each get
    `docs/conventions/design-alignment.md` §3 run and its result recorded in the same file.
    That includes step 5: grep a generated wf file and `/cwf-status` output for the old
    names.
  - **Pass (AC5)**: every hit of the post-change re-run matches a row whose final
    classification is `keep`, or `changed` where the new line text is recorded as the
    row's post-change text.
- **Rationale**: Robustness finding 4 (a checkable sweep), misalignment finding 2 (use the
  project's checklist), R2 (the record is how a reviewer checks the classifications
  instead of trusting them).
- **Trade-offs**: The record is large (~350 rows) but is a task artefact, not live surface.

### D11 — `tools.md` and the preamble stop merging failure into "no parent"
- **Decision**:
  - `tools.md:58`'s `2>/dev/null || echo "No parent context (top-level task or invalid
    path)"` is replaced by a form that distinguishes exit 3 (top-level) from any other
    non-zero, which is reported as a failure.
  - The preamble's Step 2 states the same three outcomes: map, top-level, failure. A
    failure stops the phase with the helper's message, rather than proceeding as though
    top-level.
  - The file's stale helper names (`hierarchy-resolver`, `context-inheritance`) are
    corrected to `context-manager hierarchy|inheritance`.
  - `tools.md:57-58`'s pre-execution template (`` !`…context-inheritance $ARGUMENTS …` ``)
    is **removed** (security finding 2). A `!` command runs before any screen can apply,
    so raw arguments reach a shell. It is replaced by the model-run step: screen, then
    call.
- **Abstraction**: `.cwf/docs/abstractions/structural-map-context-inheritance.md` governs
  this; `tools.md` is its "downward contract". Its "Where it is realised" entries still
  hold after this change: `context-inheritance-v2.1` builds the map, `tools.md` states the
  contract, and the templates carry `**Parent Task**`. The entries need no edit. The
  contract text in `tools.md` gains the three outcomes (map / top-level / failure).
- **Rationale**: FR3 last bullet and robustness finding 2. Exit codes already distinguish
  the cases (0 / 3 / 1-2); only the callers merged them.

### D12 — ~~The `{task-id}` branch-naming placeholder~~: superseded by D13
Nothing here is implemented. The owner chose a single fixed-shape branch producer (D13),
which retires the setting and leaves no placeholder to rename. The round-1 text is in
commit `8febcee1`.

### D13 — One element parser, one branch producer, one slug (FR7, FR9)
- **Measured**:
  - `template-copier-v2.1:463-482` fills `{{branchName}}` from
    `source-management.branch-naming-convention`, which is `// ''`, so an absent key gives
    an empty Branch. It takes the slug from a private `^\d+-[^-]+-(.+)$` that cannot match
    a dotted task-num, and falls back to the raw description.
  - The skills check out a hard-coded `<type>/<num>-<slug>`
    (`cwf-new-task/SKILL.md:117`, `cwf-new-subtask/SKILL.md:91`). `task-workflow delete`
    and `parent_branch_ancestry` use `CWF::TaskPath::format_branch` (`TaskPath.pm:735`),
    which builds the same shape.
  - `source-management` holds only this key, in the template, in this repo's config and
    in README.
  - The copier already computes `$slug = generate_slug(description)` and refuses an
    empty or overlong one before any filesystem work (`template-copier-v2.1:119-129`).
    `construct_destination` builds the basename as `"$num-$type-$slug"` (`:218`).
- **Decision**:
  - **One element parser: tighten `parse_dirname`.** Change it to
    `/\A(\d+(?:\.\d+)*)-(\w+)-(.+)\z/aa`, and update its invariant comment. This is the
    "honest fix" the BACKLOG entry "parse_dirname and resolve_num anchor with ^...$…"
    already names. Its callers pass on-disk basenames, so only a newline-terminated or
    non-ASCII-digit name changes, and it changes toward rejection; the tree has none of
    either (measured). D3 uses it. There is no second parser (NFR3). `resolve_num`'s own
    `^…$` stays with that BACKLOG entry.
  - **Copier: one equality check against the slug it already has.** `compute_variables`
    refuses, before any file is written, unless
    `basename($params->{destination}) eq "$task_num-$task_type-$slug"`, using the `$slug`
    from `:120`.
    - That one test refuses every AC9 case. A generated slug cannot contain a
      metacharacter, a space or a leading `-`, and is already length-capped. It also
      refuses a canonical but different slug, which would otherwise leave
      `{{description}}` and the directory disagreeing.
    - It then sets `branchName = format_branch($task_num, $task_type, $slug)`. There is no
      config read, no description fallback, and no new function.
    - Refusals print a fixed reason, never the basename.
    - **This refines FR7's mechanism clause.** FR7 asks for the slug to come from
      `CWF::TaskPath`'s element parser. The copier instead compares the whole element to
      one it builds from validated parts, which satisfies FR7's purpose (one producer, no
      private parser, refuse on disagreement) more strictly. Recorded as a design decision
      against FR7's stated rationale, not as a silent change.
  - **The copier's existing callers and fixtures.** Tests that pass a non-element
    `--destination` must use element-shaped names so they still reach the refusal they
    target: `out-$type` in `t/template-copier-standing-requirements.t:118`, and
    `t/template-copier-symlink-refusal.t:108,286`. The new refusal runs in
    `compute_variables`, before `copy_templates`. The usage examples
    (`template-copier-v2.1:23-24,166-167`, `--destination=/tmp/test`) become
    element-shaped.
  - **Retire the setting (FR9).**
    - `CWF::Validate::Config` no longer requires `source-management`.
    - A present `source-management` block is recorded through a new accessor
      (`obsolete_keys`, the `off_set_files` pattern), and `cwf-manage` prints it beside
      the existing reported-not-a-violation lines. It prints the **key path and file
      only, never the configured value** (security round 2).
    - The block is removed from `.cwf/templates/cwf-project.json.template`, this repo's
      `implementation-guide/cwf-project.json` and README.
    - `cwf-init/SKILL.md:52` and `cwf-security-check/SKILL.md:33` stop naming it.
- **Rationale**:
  - One producer makes FR7 true by construction: the field and the checkout cannot
    disagree.
  - Reusing `format_branch`, the copier's own `generate_slug` result and one tightened
    `parse_dirname` adds no parallel implementation and no new function (NFR3).
  - Refusal rather than fallback follows the fail-loudly rule the rest of CwF applies.
- **Abstraction**: `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`. The element
  grammar is its dotted num plus type and slug. Branch names carry the num verbatim, so a
  subtask branch is `bugfix/275.1-<slug>`, as git already allows.
- **Trade-offs**:
  - An adopter who customised `branch-naming-convention` loses that customisation. It
    only ever changed a text field that disagreed with their actual branches, and the
    obsolete report tells them.
  - The skills' hard-coded checkout lines stay as they are (they already match
    `format_branch`). Pointing them at the Branch field instead is a separate
    simplification, not needed for FR7.

### D14 — Dead copies removed (FR8)
- **Decision**: Delete these, with their `script-hashes.json` entries:
  - `.cwf/lib/CWF/TemplateCopier/Core.pm` and `t/templatecopier.t`;
  - `.cwf/scripts/command-helpers/template-copier-v2.0`. It has no caller:
    `task-workflow.d/create:20` execs only v2.1, and no router routes `create`.

  Update the live references that explain or name them:
  - the comments at `t/template-copier-standing-requirements.t:13-17` and
    `CWF/WorkflowFiles.pm:116`;
  - `.cwf/docs/abstractions/central-template-pool.md:70`;
  - **owner action**: `.claude/settings.json:114` has a permission-allowlist entry for
    `template-copier-v2.0`. The file is write-protected from this session, so the owner
    removes the entry (or approves an edit through the `update-config` skill). The exec
    phase records whether it was done.

  Run the removal audit (design-alignment §3) for each deleted artefact. It may find more;
  this list is what is known, not a bound.
- **Rationale**: owner decision 4 ("if it's dead code then drop it"). Both are dead
  parallel copies of the live copier, which is how the slug bug survived: it was
  "tested" in the copy nothing runs.
- **Trade-offs**: none functional. The existing BACKLOG entry "CWF::TemplateCopier::Core
  is dead production code with a live test suite" is retired with this task. The slug
  entry is retired too, since D13 fixes it in the live copier.

### Owner decisions at plan review (2026-09-23): effect on this design
1. D2's two-enumeration cost is **accepted** (NFR1 amended in b).
2. D6's `parent_path` → `parent_num` break is **approved**, with a CHANGELOG entry at
   retrospective.
3. D12 is **superseded** by D13.
4. Dead code is dropped (D14).
5. The subtask slug bug is folded in (D13).
6. Branch shape is fixed and has one producer (D13).

## System Design
### Component Overview
- **`.cwf/docs/glossary.md`**: canonical definitions (D1).
- **`workflow-preamble.md`**: task-num screen, parent-context outcomes (D1, D11).
- **`CWF::TaskPath::resolve_any`**: sole resolver, plus the ancestry check (D3).
- **`CWF::VersionRouter::detect_version`**: format of any resolvable task-id (D2).
- **Backends** `context-inheritance-v2.{0,1}`, `status-aggregator-v2.{0,1}`: resolve via
  `resolve_arg`, input-free errors (D2, D9).
- **`.cwf/scripts/command-helpers/context-manager.d/hierarchy`**: JSON key `parent_num` (D6).
- **Trampolines** `.cwf/scripts/command-helpers/context-manager.d/inheritance`,
  `.cwf/scripts/command-helpers/workflow-manager.d/status`: pass the first non-dash argv
  element to `detect_version` (D2).
- **`template-copier-v2.1`**: element parse, refusals, `format_branch` Branch (D13),
  `trackerId` (D8).
- **`CWF::Validate::Config` + `cwf-manage`**: `source-management` no longer required; an
  obsolete-block report (D13).
- **Deleted**: `CWF::TemplateCopier::Core`, `t/templatecopier.t`, `template-copier-v2.0`
  (D14).
- **Pool templates and `template-copier-v2.1`**: tracker field (D8).
- **Skills, COMMANDS.md, README.md, tools.md**: placeholders and call sites (D4, D7, D11).
- **`sweep-classification.md`**: the checkable record (D10).

### Data Flow
1. Caller → trampoline with any task-id.
2. Trampoline → `detect_version(task-id)` → `resolve_any` → task format (or the default).
3. Trampoline → exec backend with the unchanged argv.
4. Backend → `resolve_arg` → canonical record (ancestry checked), or an input-free reason
   → exit 1/2.
5. Backend → works on the canonical num → output. `inheritance` exits 3 for top-level.

## Interface Design
### CLI
| Interface | Before | After |
|---|---|---|
| `context-manager inheritance <arg>` | task-num only | any task-id; exit 0 map, 1 missing/invalid, 2 no match/ambiguous, 3 top-level |
| `workflow-manager status [<arg>]` | task-num only | any task-id; no arg = sweep; exit codes as today |
| `--task-num=` / `--task-path=` | synonyms, any form | unchanged; documented by what the call passes |
| `hierarchy --format=json` | `parent_path` = num | `parent_num` = num; `parent_path` removed (owner decision) |
| Skill arguments | task-num (screened), documented `<task-path>` | task-num (screened), documented `<task-num>`; `cwf-status` screened: task-num plus a flag allowlist |
| `source-management.branch-naming-convention` | fills the Branch text field only | retired; not required; a present block is reported obsolete (D13) |
| `template-copier-v2.1 --destination` | basename parsed with private regex, falls back to description | parsed as a task-path element; refused if unparseable, if num/type disagree, or if slug not canonical (D13) |

### Data model
- Resolver record: `{ full_path, num, type, slug, format, parent_num, depth }`. The key
  `parent_path` is renamed, and every in-repo reader is updated in the same change.
- wf header: `- **Tracker ID**: internal-<num>`.

## Constraints
- Reason-token contract: leading words `missing`/`conflicting`/`invalid` kept (callers key
  exit codes off them).
- Hashed files edited here must be re-recorded via the sanctioned path, with permissions
  restored to their recorded ceiling.
- `detect_version`'s no-task default is out of scope (BACKLOG "Status sweep picks one
  aggregator version…").
- Records (`implementation-guide/`, CHANGELOG, existing BACKLOG bodies) are not edited.

## Decomposition Check
- [ ] **Time**: ~1.5 days.
- [ ] **People**: One.
- [x] **Complexity**: vocabulary, resolver/backends, sweep.
- [ ] **Risk**: D3 is the only behaviour change beyond the defect. It narrows, and it is
      tested.
- [x] **Independence**: D2/D3 could ship alone.

2 of 5, as at a/b; not decomposing for the same reason (one finish, no interim state where
definitions and code disagree). **Review-cap watch**: the exec changeset is wide. If
implementation-exec breaches the cap, the implementation plan splits exec review by commit
group (code, then sweep).

## Validation
- [ ] Design review completed (plan review below)
- [x] Owner review of plans: decisions 1–6 taken 2026-09-23 (see "Owner decisions at plan
      review" above).
- [ ] Integration points verified (e-plan)

## Plan Review — design (round 1, superseded by round 2 below)

Plan revision reviewed: `a60681ef7f9f76860a66e2fc3422fb4adf4a3af2`
Run key: `a60681ef7f9f-1790173060`

Retained as evidence; states stripped. Round 1 outcome, as prose: security, improvements,
robustness and misalignment reported findings, all applied (Author Response blocks in each
lens file); best-practice reported none. It reviewed the design before owner decisions 1–6.

## Plan Review — design

Plan revision reviewed: `17f5149daca1da01e373994c462e441ca6a84692`
Run key: `17f5149daca1-1790197320`

### Security Review

**State**: findings

Summary: the new shared task-path element parser returns an unvalidated slug while only the template copier checks it, so a future caller could pass shell metacharacters on; the obsolete-config report does not say whether it echoes the user's config value

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/design/17f5149daca1-1790197320/security.md`

### Best-Practice Review

**State**: findings

Summary: adding ASCII-only /aa to the ancestry classifier lets non-ASCII near-element path components escape the ancestry check, and D3 still describes the old looser local match; the cwf-status flag allowlist is a deterministic security screen written as model prose rather than a script

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/design/17f5149daca1-1790197320/best-practice.md`

### Improvements Review

**State**: findings

Summary: the branch fix adds a new element parser and a slug checker to recover a slug the copier already computes from the description; one equality check of the destination name against num-type-slug refuses every listed bad case, and tightening the existing dirname parser's anchors avoids a second parser of the same grammar

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/design/17f5149daca1-1790197320/improvements.md`

### Robustness Review

**State**: findings

Summary: the new basename refusal in the copier breaks existing copier test fixtures and the usage examples, which the design does not plan to update; the canonical-slug check depends on a length constant private to the copier, so the two length limits can drift; the dead-copier deletion misses a stale settings.json allowlist entry and an abstraction-doc reference

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/design/17f5149daca1-1790197320/robustness.md`

### Misalignment Review

**State**: findings

Summary: new shared slug-canonical check depends on a slug-length constant that lives only in the copier and has one caller; the glossary slug entry says slugs are truncated at 50 while the code refuses them and is not updated; ancestry-check text still describes a local regex the element parser now replaces

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/design/17f5149daca1-1790197320/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
D1–D11, D13 and D14 are implemented; D12 is superseded by D13. `hierarchy` gained an
additive `branch` key, emitted only for a canonical slug, so the retrospective no longer
composes branch names.

## Lessons Learned
Where a check lives matters. A canonical-slug check inside `format_branch` would have
blanked the ancestry check for legacy dotted-slug parents, so it stays with the one caller
that builds a command.
