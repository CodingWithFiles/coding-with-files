# fix context-manager inheritance path arg - Requirements
**Task**: 282 (bugfix)

## Task Reference
- **Task ID**: internal-282
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/282-fix-context-manager-inheritance-path-arg
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Make `context-manager inheritance` accept what its documentation tells callers to pass, and
remove the root cause: give CwF three precise terms for identifying a task, then sweep every
live use so each names what it actually holds. The owner-widened goal (a-task-plan §Goal) is
carried in full: glossary definitions, and a full sweep leaving no detritus.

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

## Owner decisions carried in (2026-09-23)
Restated, not cited — these are the definitions every FR below is judged against.

- **task-num**: the dotted numeric identifier of a task (`1`, `1.1`, `1.1.1`), any depth.
  Its structure is the existing decimal-hierarchical-numbering abstraction.
- **task-path**: the task's **name**. One element is `{task-num}-{task-type}-{task-slug}`
  (e.g. `1.1-bugfix-fix-some-bug-for-the-chore`). The **full** form is the elements from the
  root down joined by `/` (`1-chore-do-some-chore/1.1-bugfix-fix-some-bug-for-the-chore`); the
  **leaf** form is the last element alone. The leaf resolves alone because its task-num
  carries the whole hierarchy — which holds only while task-nums are unique at every level
  (not yet enforced; see BACKLOG "Task creation does not detect task-identifier collisions
  (task-num or slug)").
- A repo-relative or absolute filesystem path to a task directory is **not** a task-path; it
  is an input a helper may accept and reduce to one.
- **task-id**: any form a task-resolving helper accepts — task-num, task-path (either form),
  slug, branch (full, or its `{task-num}-{task-slug}` tail), or a filesystem path to the task
  directory. (The branch tail is listed explicitly because `resolve_any` already accepts it;
  "any form accepted" covers it, so this completes the enumeration rather than extending it.)
- **The wf `**Task ID**` field is renamed** to a tracker term, with its `{{taskId}}` template
  variable (owner decision at requirements review; no code reads the field).
- **Scope**: full sweep of the live surface; no detritus left.

### Owner decisions at plan review (2026-09-23, before exec)
Restated, not cited, because each one changes what FRs below require.
1. **NFR1 amended**: `inheritance`/`status` resolution may cost **at most two** task
   enumerations (router plus backend).
2. **FR6 break approved**: the `context-manager hierarchy --format=json` key
   `parent_path` is renamed `parent_num`, the old key is dropped, and the change is
   recorded in CHANGELOG.
3. ~~`{task-num}` becomes the canonical branch placeholder, with `{task-id}` reported as
   deprecated~~. **Superseded by decision 6.**
4. **Dead code is deleted in this task** ("if it's dead code then drop it"). This covers
   `CWF::TemplateCopier::Core` with `t/templatecopier.t`, and `template-copier-v2.0`, which
   has no caller: `task-workflow.d/create:20` execs only v2.1. It was confirmed dead at
   round-2 requirements review.
5. **Scope widened**: the subtask Branch-field defect (BACKLOG "TemplateCopier's slug
   extractor cannot parse a subtask number, so every subtask gets a malformed Branch
   field") is folded in. It is a task-path element parse, `^\d+-` in
   `template-copier-v2.1:470` and `-v2.0:238`, and it is this task's subject.
6. **A task's branch name has one producer, the fixed shape `<type>/<task-num>-<slug>`**,
   built by `CWF::TaskPath::format_branch`. That function already names the branch for
   the skills' checkout, for `task-workflow delete` and for parent-ancestry. The wf
   `**Branch**` field is produced the same way. `source-management.branch-naming-convention`
   is **obsolete**: validate no longer requires it, and a configured one is reported as
   obsolete (reported, not a violation).

### Measured baseline facts (restated from a-task-plan, extended this phase)
- `context-manager inheritance <num>` works; `inheritance <dir-path>` fails with
  `Invalid task path format: <leaf>`. It is the only task-resolving helper that does not
  go through `CWF::TaskPath::resolve_any` (Task 235), which already accepts every task-id
  form. `hierarchy`, `workflow-manager {control,gate}`, `task-workflow delete`,
  `plan-mechanical-check`, `best-practice-resolve` and `alignment-resolve` all do.
- `resolve_any` reduces its input to `basename` before matching, so a full task-path's
  ancestor elements are never checked: `9-wrong-x/1.1-bugfix-y` resolves to 1.1.
- On those helpers `--task-num` and `--task-path` are **already synonyms** accepting any
  task-id, with a must-agree rule (`resolve_arg`). So the flag names mislead but do not
  restrict.
- `inheritance` exit codes today: top-level 3, invalid 1, not-found 2. Documented callers
  merge them: `.cwf/docs/context/tools.md:58` runs `… 2>/dev/null || echo "No parent context
  (top-level task or invalid path)"`; `workflow-preamble.md` Step 2 does not handle failure.
- The versioned backends echo the raw argument in errors (`context-inheritance-v2.1:53,67`,
  `-v2.0:49`), as do `status-aggregator-v2.1:422` and `-v2.0:307`.
- Skill arguments are validated by the preamble as **task-num only** (injection screen,
  `workflow-preamble.md` §Task Path Validation), yet the skills document them as
  `<task-path>` (COMMANDS.md:61-70, README.md:121-130, every phase skill's Next Steps).
- The glossary (line 11) delegates "Task path / task number / task type" to
  `workflow-preamble.md`, which defines task path as the dotted number — the reverse of the
  owner's definition.
- `CWF::TaskPath` (`TaskPath.pm:435-455`) already names its accepted forms `task-num`,
  `slug`, `branch-segment`, `dir-basename`, and its no-match reason reads "expected a
  task-num, slug, branch, or dir name".
- `**Task ID**: {{taskId}}` in all ten pool templates holds the **external tracker** id
  (`internal-282`). `{{taskId}}` is produced at `template-copier-v2.0:224`,
  `template-copier-v2.1:456` and `CWF/TemplateCopier/Core.pm:52`. No code parses the field;
  test fixtures build it literally (`t/closure-gate.t`, `t/markdownparser.t`,
  `t/review-round-headings.t`, `t/fence-convergence.t`).

## Functional Requirements
### Core Features
- **FR1 — One home for the definitions.** The glossary defines task-num, task-path (element
  grammar, full and leaf forms, the uniqueness dependency) and task-id as stated above, and
  maps `CWF::TaskPath`'s form names onto them (leaf task-path = dir-basename; branch tail =
  branch-segment). Any other place that defines or characterises these terms either agrees
  and cites the glossary, or is corrected; no contrary definition survives on the live
  surface.
- **FR2 — `inheritance` and `status` accept task-ids.**
  - `context-manager inheritance` accepts every task-id form its siblings accept, with
    the same results for subtasks (parent structural map) and top-level tasks ("no
    parent tasks found"), under both workflow formats (v2.0, v2.1).
  - `workflow-manager status`, which has the same defect, accepts every task-id form for
    its optional task argument. With no argument it is still a whole-tree sweep.
- **FR3 — Unresolvable input fails loudly, distinguishably.**
  - An argument to `inheritance` that is missing or empty, names no task, names more than
    one, or is malformed exits non-zero with a reason in its siblings' reason vocabulary, in
    text and JSON output alike. It never yields an empty map that reads as "top-level".
  - A **full task-path** whose ancestor elements do not match the resolved task's actual
    ancestry names no task and fails. (The leaf alone stays valid.)
  - "Top-level" keeps an exit status distinct from every failure status.
  - No documented call site folds a resolution failure into "no parent context".
- **FR4 — Every live use names what it holds.** Across the live surface (NFR3 scope), each
  use of these terms — prose, skill and helper placeholders (in skills, COMMANDS.md,
  README.md and inter-skill "Next Steps"), usage text, error and diagnostic messages
  (including `CWF::TaskPath`'s comment block and reason strings), Perl identifiers, test
  names — uses task-num if it holds or requires a number, task-path if a name, task-id if any
  accepted form. Each skill's placeholder names the kind that skill accepts after this task.
  - The sweep search is fixed as a reproducible command, with its patterns, **before** the
    sweep starts, and recorded.
  - Every hit is recorded with its kind and action.
  - Renamed **and removed** artefacts (anything other artefacts refer to by name) are
    audited with `docs/conventions/design-alignment.md` §3 "Rename audit checklist". The
    classification record covers the remaining prose and identifier uses.
- **FR5 — The tracker field is renamed.** The wf field carrying the external tracker id, and
  its template variable, are renamed to a tracker term, once, in the central template pool
  (`.cwf/docs/abstractions/central-template-pool.md`). The variable's one live producer
  (`template-copier-v2.1`; the other two are deleted under FR8) and the literal-building
  test fixtures are updated together. Existing task files
  keep the old label verbatim (records, NFR3) and still pass every check that passed at
  baseline.
- **FR6 — External callers keep working.** Every **external** interface form that worked at
  baseline `9ca7520c` — CLI flags, positional arguments, skill arguments, hook entry points —
  still works, unless the owner approves a specific break, which is then documented in
  CHANGELOG. The baseline forms are recorded as an inventory before any change. In-repo Perl
  modules and identifiers are **not** external: a rename updates every caller in the same
  change and needs no alias.
- **FR7 — A task's recorded Branch is its real branch, at any depth.** For a task created
  at any depth (e.g. `275.1`), the `**Branch**` field and the branch the creation step
  checks out come from the one producer in decision 6.
  - The copier reads task-num, type and slug from the destination's task-path element
    using `CWF::TaskPath`'s element parser, and grows no parser of its own.
  - The copier **refuses**, writing no file, when any of these holds:
    - the destination basename does not parse as an element;
    - its task-num or type differs from `--task-num` or `--task-type`;
    - its slug is not `generate_slug`-shaped (`[a-z0-9]` runs joined by single hyphens,
      at most `SLUG_MAX_LEN`).
  - It never falls back to the raw description, and no refusal echoes the basename
    (NFR4).
- **FR8 — No dead parallel copy of task-creation logic remains.**
  `CWF::TemplateCopier::Core`, `t/templatecopier.t` and `template-copier-v2.0` are
  removed, along with their manifest entries, and nothing live references them.
- **FR9 — `branch-naming-convention` is retired.**
  - `cwf-manage validate` no longer requires the key.
  - A configured key is reported as obsolete, not as a violation.
  - The shipped `cwf-project.json.template`, this repo's config, README and the
    validator's messages no longer carry it.

### User Stories
- **As an** agent running a subtask phase **I want** the parent-context call in the preamble
  to work with whatever the preamble tells me to pass **so that** the subtask is planned
  under its parent's constraints.
- **As an** adopter **I want** one definition of each task-identifying term **so that** I pass
  the right thing the first time.
- **As a** maintainer **I want** identifiers in code to say what they hold **so that** a
  number is never mistaken for a directory name, the confusion that caused this bug.

## Non-Functional Requirements
### Performance (NFR1)
- `inheritance`/`status` resolution costs at most **two** task enumerations, router plus
  backend (owner decision 1, amended from "one").

### Usability (NFR2)
- Error messages name the argument kind expected using the glossary terms.
- An operator who reads only the glossary entry can predict what every documented call site
  accepts.

### Maintainability (NFR3)
- **Live surface (in scope)**: `.cwf/` (docs, lib, scripts, templates), `.claude/skills/`,
  `.claude/agents/`, `.claude/rules/`, `t/`, `COMMANDS.md`, `README.md`, `INSTALL.md`,
  `CLAUDE.md`.
- **Records (out of scope, left verbatim)**: `implementation-guide/` task files,
  `CHANGELOG.md`, and `BACKLOG.md` entry bodies other than new text this task writes. They
  are history in the vocabulary of their time.
- One implementation each: task resolution (`resolve_any`), task-path element parsing,
  and branch-name formatting (`format_branch`). No helper grows its own.

### Security (NFR4)
- No widening of accepted input beyond what `resolve_any` already accepts and screens
  (no traversal, ASCII charset, length cap, equality match against enumerated tasks; input
  never reaches a shell, path or git). The FR3 ancestry check narrows, never widens.
- **No echo**: no error or diagnostic message this task writes or touches interpolates a raw
  argument — not only `resolve_any`'s reasons. Any script left directly executable that
  receives unresolved input rejects it without echoing it. (Supersedes a-task-plan's
  "fails loudly with the argument quoted": the input-free contract is the safer rule.)
- The preamble's skill-argument screen keeps its injection-prevention property. **If** skill
  arguments are widened beyond task-num, the screen is an explicit allowlist that rejects
  whitespace, quotes, shell metacharacters and a leading `-`, and every helper taking a
  positional task-id rejects a leading `-` or honours `--`.
- Hashed files: recorded permissions kept as a ceiling after edit; `script-hashes.json`
  updated via the sanctioned path; no sha256 signal smoothed.

### Reliability (NFR5)
- The full suite (`prove -r t/`) and `cwf-manage validate` pass.
- Both workflow-format backends of `inheritance` are exercised by tests.

## Constraints
- Core Perl only.
- The `resolve_any`/`resolve_arg` reason-token contract (leading words `missing`,
  `conflicting`, `invalid`) is load-bearing for callers' exit codes and must be preserved;
  the text after the leading word may change.
- `detect_version`'s no-task default belongs to the BACKLOG entry "Status sweep picks one
  aggregator version for the whole tree, defaulting to v2.0"; this task may rename around it,
  not change its behaviour.
- Duplicate-identifier enforcement belongs to the BACKLOG entry "Task creation does not
  detect task-identifier collisions (task-num or slug)"; this task documents the dependency,
  does not implement it.

## Open Decisions (for design)
- **Tracker term**: the new field label and variable name (e.g. `**Tracker ID**` /
  `{{trackerId}}`).
- **Flags**: the `--task-path`/`--task-num` flags already accept any task-id. Keep both as
  synonyms and correct only the documented examples, or add a `--task-id` flag (keeping the
  others per FR6)?
- **`CWF::TaskPath`**: its subject is resolving any task-id; keep the name, or rename
  (in-repo only, no alias needed per FR6)?
- **Skill arguments**: keep task-num only and document `<task-num>`, or widen to task-id
  under NFR4's allowlist rule?
- **Where `inheritance` resolves**: once in the trampoline before version dispatch, or in each
  backend — and what the backends then accept when run directly (NFR4 no-echo)?
- **Ancestry check (FR3)**: inside `resolve_any` for every helper, or only where a full
  task-path is recognised?

## Decomposition Check
- [ ] **Time**: ~1.5 days.
- [ ] **People**: One.
- [x] **Complexity**: definitions, one helper fix, and a wide rename sweep.
- [ ] **Risk**: managed by enumeration and FR6, not isolation.
- [x] **Independence**: FR2/FR3 could ship alone.

2 of 5. Not decomposing, per a-task-plan: the owner asked for one finish, and the sweep
depends on the definitions; splitting creates an interim state where they disagree.

## Acceptance Criteria
- [ ] **AC1 (FR1)**: The glossary carries entries for task-num, task-path and task-id matching
      §Owner decisions, including the mapping to `CWF::TaskPath`'s form names;
      `workflow-preamble.md` and `tools.md` no longer define them contrarily; the glossary's
      "Not defined here" line no longer delegates them.
- [ ] **AC2 (FR2)**: On a v2.0 and a v2.1 subtask fixture, `inheritance` given the task-num,
      the absolute directory path (the original defect) and the full task-path produces the
      same parent map; for a top-level task it reports no parents with the top-level exit
      status. Per-form resolution coverage is cited from `t/taskpath.t`, not re-tested.
- [ ] **AC3 (FR3, NFR4)**: In both text and `--format=json` output, `inheritance` given a
      missing argument, an empty one, an unknown task-num, a duplicate task-num (fixture), an
      ambiguous slug, `../x`, a metacharacter-bearing string, and a full task-path with a
      wrong ancestor exits with a failure status distinct from top-level, prints a reason,
      prints no parent map, and does not echo the argument. A direct call to each backend with
      unresolved input also rejects without echo.
- [ ] **AC4 (FR3)**: No documented `inheritance` call site maps a failure status to
      "no parent context".
- [ ] **AC5 (FR4)**: The recorded sweep command, re-run after the change over the live surface,
      yields only hits that appear in the classification record, each classified correct; the
      rename-audit checklist is completed for every renamed artefact.
- [ ] **AC6 (FR5)**: New task files carry the tracker label; no live-surface file writes or
      builds the old label; every existing task file passes `cwf-manage validate` and
      `workflow-manager status` as at baseline.
- [ ] **AC7 (FR6)**: Every form in the recorded external-interface inventory still works, or its
      break is owner-approved and in CHANGELOG.
- [ ] **AC8 (NFR4, NFR5)**: `prove -r t/` and `cwf-manage validate` pass; no sha256 violation
      smoothed; recorded permissions restored.
- [ ] **AC9 (FR7)**: Creating a top-level task (`7`) and a subtask (`7.1`) through the live
      creation path records a `**Branch**` equal to `format_branch(num, type, slug)`,
      which the skill checks out.
  - Each of these destination basenames is refused, with no file written and the basename
    not echoed:
    - unparseable;
    - num mismatch (`7.2-bugfix-x` with `--task-num=7.1`);
    - type mismatch;
    - slug with a metacharacter (`7.1-bugfix-a$b`);
    - slug with a space;
    - slug with a leading `-`;
    - overlength slug.
- [ ] **AC10 (FR8)**: `.cwf/lib/CWF/TemplateCopier/Core.pm`, `t/templatecopier.t` and
      `template-copier-v2.0` are gone; `script-hashes.json` has no entry for them;
      `cwf-manage validate` passes; no live-surface file references them.
- [ ] **AC11 (FR9)**: Against fixture configs, `cwf-manage validate` exits 0 with no
      `branch-naming-convention` key, and with one present it exits 0 and prints the
      obsolete report. The shipped template, this repo's config and README carry no key.
- [ ] **AC12 (NFR1)**: `inheritance` and `status` timings are measured per the e-plan, and
      pass within one added enumeration over baseline.

## Plan Review — requirements (round 1, superseded by round 2 below)

Plan revision reviewed: `af27e83791db1d57a012d3894f75702db4de9b3e`
Run key: `af27e83791db-1790170054`

Retained as evidence. States stripped: this round reviewed revision `af27e837…` (run key
`af27e83791db-1790170054`), before the owner decisions above. Its lens reports are
preserved under `plan-reviews/requirements/af27e83791db-1790170054/`.

Round 1 outcome, as prose: security, improvements, robustness and misalignment reported
findings, and best-practice reported none. Every finding was applied or decided by the
owner (Author Response blocks in each lens file).

## Plan Review — requirements

Plan revision reviewed: `6bb2e2607d4d5b11a6bcd5a472e2deb88c252bb5`
Run key: `6bb2e2607d4d-1790196848`

### Security Review

**State**: findings

Summary: the subtask-branch fix checks only that the destination directory name parses, not its characters, so shell metacharacters in the slug still reach the Branch field and the model-built git checkout command

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/requirements/6bb2e2607d4d-1790196848/security.md`

### Best-Practice Review

**State**: no findings

Summary: owner decisions (deprecated-but-honoured placeholder, CHANGELOG-recorded JSON key break, refuse-not-fallback branch derivation, dead-module deletion) match Perl interface-evolution, consistency and fail-loudly guidance; Go/Postgres sources not applicable

### Improvements Review

**State**: findings

Summary: the subtask Branch fix should reuse the existing TaskPath dirname parser and branch formatter instead of patching two private regexes; the new deprecation check for the {task-id} branch placeholder targets a config pattern that the checkout, delete and ancestry code all ignore, and no requirement or acceptance criterion carries it

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/requirements/6bb2e2607d4d-1790196848/improvements.md`

### Robustness Review

**State**: findings

Summary: subtask Branch fix lacks a num/type-agreement refusal, silently depends on the configured branch pattern (empty when absent), and patches an unreachable v2.0 copier that is itself a dead parallel copy; the deprecated-placeholder decision and the two-enumeration cap have no acceptance test

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/requirements/6bb2e2607d4d-1790196848/robustness.md`

### Misalignment Review

**State**: findings

Summary: subtask Branch fix may re-implement a task-path element parser the TaskPath module already has, and pins a literal branch shape while the checkout and the recorded field come from two different producers

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/requirements/6bb2e2607d4d-1790196848/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All requirements delivered, apart from a refusal for a task-num that more than one
top-level task shares. That needs a whole-tree scan on every call, so it is left to the
BACKLOG collision detector. NFR1 passes within +2 ms of baseline.

## Lessons Learned
NFR1 was the requirement that caught a regression the functional tests could not see
(9× on `inheritance`).
