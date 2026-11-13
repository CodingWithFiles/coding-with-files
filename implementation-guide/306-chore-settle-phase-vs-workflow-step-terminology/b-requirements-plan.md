# Settle phase vs workflow step terminology - Requirements
**Task**: 306 (chore)

## Task Reference
- **Tracker ID**: internal-306
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/306-settle-phase-vs-workflow-step-terminology
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define what "settled" means for the phase / workflow-step terminology, across the glossary,
shipped prose, code and the public surfaces, so that no existing caller breaks. Goal,
explicit request and the owner's alias-and-symlink decisions are in
[a-task-plan.md § Goal](a-task-plan.md#goal); the exclusion that binds every requirement
below is restated here: **`implementation-guide/` task history is not rewritten.**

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

## Owner Decisions (2026-11-12)
Recorded here because the requirements below depend on them; each was put to the owner
through the question dialog during the requirements review.

1. **Old names keep working, and warn** (a-, restated): every old flag, the old config key,
   the old output fields and the old doc paths stay usable in this release.
2. **Flag names say their value domain.** `security-review-changeset --wf-step` becomes
   `--phase-stem` (an exact [phase stem](../../.cwf/docs/glossary.md#phase-stem), e.g.
   `implementation-exec`). `alignment-resolve` and `best-practice-resolve` take the same
   `--phase-stem`, plus a `--phase-glob` that accepts an exact stem, a phase letter, or a
   glob over stems — the form that reproduces today's `--phase=plan` grouping.
   `security-review-classify --phase` (a plan type or exec stem) also becomes
   `--phase-stem` (decided in round 4). `workflow-manager gate --phase` and
   `cwf-checkpoint-commit --phase` keep their name: a letter names a phase.
3. **Removal timing.** The old flags, the old config key and the old output fields are
   removed in the **next minor release**, as `docs/conventions/design-alignment.md` §4
   prescribes for `cwf-manage` subcommand aliases. The old doc-path links **stay
   permanently**: unrewritten task history cites them.
4. **The old config key warns through `cwf-manage validate` only**, not on every read.

**Exception to the maintainer convention.** `design-alignment.md` §2 ("No legacy
aliases") and §4 ("In-repo artefacts … no deprecation period") forbid aliases for in-repo
helpers. Decision 1 is an owner-decided exception: these names reach adopters' installed
skills, scripts, config and docs, which §4's "no external consumers" premise no longer
covers. FR10 amends §2 and §4 to say so.

## Functional Requirements

### Vocabulary
- **FR1 — Glossary completes the settlement.** The glossary already has `## phase`
  (canonical, "workflow step" / "wf step" deprecated), `## workflow` and `## wf` ("wf step
  files" deprecated). Remaining:
  - a defined term for the grouping `plan` (b–d) / `implementation-exec` (f) /
    `testing-exec` (g) the resolvers use internally — neither "phase" nor "family", which
    already names the review family (`plan` / `changeset`);
  - glossary entries for `--phase-stem` and `--phase-glob`'s value domains, or a pointer
    from `## phase stem` to where they are defined;
  - every other glossary entry using "workflow step(s)" or "step file(s)" for the unit
    (e.g. `## skill`) converted.

  *AC*: the grouping term is an entry; `--phase-stem` and `--phase-glob`'s value domains are
  defined in the glossary or pointed to from `## phase stem`; no glossary entry uses "workflow step", "wf step"
  or "step file" except to name it deprecated.

### Prose and identifiers
- **FR2 — Shipped prose uses the settled terms.** Every tracked file outside
  `implementation-guide/`, `BACKLOG.md` and `CHANGELOG.md` — installed docs, skills, agent
  definitions, templates, rules, top-level docs — names the unit "phase", its file a
  "phase file" (not "step file"), and the sequence "workflow".

  Converted **by sense, not by string**:
  - a numbered procedure step ("Step 5: Read …") stays: "step" alone is not the unit;
  - the rollout template's "Phase 1: Limited Release" is a release stage and becomes
    "Stage 1", so "phase" in a template means only the a–j unit.

  Named headings (backlog scope 2), renamed: the task-type rubric's `## Step Semantics`
  and `## Always-Required Steps`, and `workflow-overview.md`'s "Ten Workflow Steps".

  *AC*: FR11's census; plus the three named headings renamed, their test pins updated, and
  no tracked citation of the old anchors left.
- **FR3 — Code comments, user-facing messages and internal identifiers use "phase".**
  Help text, error and status messages, comments, and private variable, sub and hash-key
  names in `.cwf/lib/`, `.cwf/scripts/` and `t/`.

  Exported `CWF::` subs are renamed **without** an alias, on a stated assumption: `.cwf/lib/`
  is installed into adopter projects, but no shipped doc presents it as an interface for
  adopters' own code. d- verifies that assumption against the shipped docs; if any doc
  does present it, the sub is a public surface and goes to the owner under FR4.

  A private key also read outside its module is renamed in the same change as every
  reader: `task-context-inference`'s returned `workflow_step` key is read by the planning
  write-guard hook (`$ctx->{workflow_step}`), and a drift there denies every protected-file
  write in the exec phases. The module's documentation of its output (e.g. the simple
  format's line count) is updated to match FR8.

  *AC*: FR11's census over these trees; the write-guard hook's end-to-end test still
  **allows** a protected-file write in a correlated exec phase.

### Public surfaces
- **FR4 — Each public surface gets a canonical name.** The set is **closed** to this table.
  A further surface found while converting goes to the owner; once approved it is added
  here, so FR5–FR9 cover it.

  | Old (deprecated) | Where | New (canonical) |
  |---|---|---|
  | `--wf-step=<stem>` | `security-review-changeset` | `--phase-stem=<stem>` |
  | `--phase=<plan\|implementation-exec\|testing-exec>` | `alignment-resolve`, `best-practice-resolve` | `--phase-stem=<stem>` or `--phase-glob=<stem\|letter\|glob>` |
  | `--phase <plan-type\|exec-stem>` (e.g. `requirements`) | `security-review-classify` | `--phase-stem=<stem>` (e.g. `requirements-plan`; the old plan-type value maps to `<type>-plan`) |
  | `--current-step=<name>` | `workflow-manager control` | `--current-phase=<name>` |
  | `wf_step_config` | `cwf-project.json` config key | `phase_config` |
  | `workflow_step` / `workflow_steps` | `task-context-inference` output fields | `phase` / `phases` |
  | `.cwf/docs/workflow/workflow-steps/`, `.cwf/docs/workflow/workflow-steps.md` | doc paths | `.cwf/docs/workflow/phases/`, `.cwf/docs/workflow/phases.md` |

  Every shipped caller (skills, docs, hooks, tests) uses the new form. Each command's
  help states its flag's value domain.

  *AC*: each new form works; each renamed command's help names its flag's value domain; a
  grep of shipped callers finds no old form outside alias handling and its tests.
- **FR5 — Old flags stay accepted, and warn.** Each old flag is accepted with exactly the
  meaning it has today:
  - the run's result — stdout, files written, exit status — is the same as with the new
    flag;
  - one plain warning per invocation, on stderr, names the old flag and the new one;
  - the old and new flag resolve to **one value first**; then a both-given conflict
    (different values) is refused as a usage error naming both (the same value is
    accepted, with the warning); then that single value is checked against the command's
    allowlist **before any filesystem use**, whichever flag supplied it;
  - `workflow-manager control` has **no** allowlist today: it builds
    `<task-dir>/<value>.md` from the raw value and echoes it. This task **adds** one:
    the value must be a phase-file name (without `.md`) of the task's format version —
    the full a–j name list (`CWF::TaskLayout::phase_names_union`), not the type's subset
    and never a new list — so it needs no readable plan file and works on a damaged task.
    It is checked before the path is built. A refusal is a usage error, exit 1, and does
    not echo the raw value. A valid name whose file is missing (including a phase outside
    the task type's set, e.g. `c-design-plan` on a chore) keeps exit 3;
  - old `--phase=<g>` on the resolvers gives the same result as `--phase-glob=<g>` (FR6).

  *AC*: a test per old flag compares its outcome with the new flag's, asserts the warning,
  the both-given cases, and a traversal-shaped value refused through each flag name
  (including both `control` flags, exit 1); a valid name with no file, and a phase outside
  the type's set, still exit 3; `control` on a task whose layout is undetermined still
  answers for a valid name; every
  `--current-step` / `--current-phase` value a shipped skill passes is accepted.
- **FR6 — `--phase-glob` is defined and bounded.** It accepts a grouping name (`plan`,
  `implementation-exec`, `testing-exec` — the old `--phase` values, reproducing them
  exactly), an exact stem, a phase letter, or a glob. Glob syntax is `*` and `?` only,
  matched against the known stems; no regex is built from the raw input (keeping
  `alignment-resolve`'s stated no-glob-to-regex stance, header ~46–47).
  - The known stems and their groupings come from FR13's single definition.
  - **Letters are not stable across format versions** (glossary `## phase stem`): a letter
    is mapped to its stem through the task's own layout (`CWF::TaskLayout`) before the
    grouping rule runs.
  - The value resolves to the grouping (FR1) that contains **every** stem it matches.
  - Refused: a value matching no known stem; one matching stems of more than one grouping;
    one matching any stem that belongs to **no** grouping (`task-plan`, `testing-plan`,
    and, in the v2.1+ layout, letters `a`, `e`, `h`, `i`, `j`) — so `*-plan` is refused.
    `--phase-stem` on the resolvers follows the same rule for its single stem.
  - Any filename or path component (e.g. `alignment-set-<g>.out`) is derived from the
    resolved grouping, for both `--phase-stem` and `--phase-glob`, never from the raw text.

  *AC*: tests for each grouping name, a stem, a letter, a glob within one grouping,
  no-match, cross-grouping, `*-plan`, each no-grouping stem and letter, a regex
  metacharacter, and a traversal-shaped value.
- **FR7 — Old config key keeps working; validate warns.** Every reader of the config —
  round limits, version bump/tag switches, validate — goes through one resolver (NFR3)
  that reads `phase_config`, `wf_step_config`, or both:
  - each key's own shape is validated **before** merging, so a malformed block under
    either key is reported by validate, never hidden behind the other. Its effective
    value is as today for a malformed `wf_step_config` (`CWF::TaskState::round_limit`): a
    non-object key or block contributes nothing, so the other key's valid leaves or the
    default apply. An invalid `max_review_rounds` value in **any** block of **either** key
    is the existing `round-limit-invalid` refusal, checked on each key's leaves before
    the merge — even when the other key shadows it — matching today's every-block check;
  - **both present**: merged per leaf, `phase_config` winning for the same leaf, so no
    setting under the old key is silently dropped. The existing lookup order (per-phase
    setting, then `review`, then default) then runs **unchanged** on the merged value: an
    old per-phase `max_review_rounds` still beats a new `review.max_review_rounds`, as it
    would today under one key;
  - helpers read the old key **without** warning (Owner Decision 4);
  - `cwf-manage validate` warns when the old key is present, naming `phase_config`, and
    names both keys when both are present;
  - a message that names the key a value came from (e.g. the round-limit `source`) names
    the key actually used.

  An adopter's `cwf-project.json` is **not** rewritten for them.

  *AC*: tests for old-only, new-only, both (per-leaf merge), old per-phase vs new `review`
  precedence, a malformed block under each key (contributes nothing; validate reports it),
  an invalid value shadowed by a valid one under the other key (refused), an invalid value under each key, the
  validate warnings, and the source-key message.
- **FR8 — Old output fields are still emitted.** A reader cannot be warned, so
  `task-context-inference` prints each new `key: value` field **and** its old field, with
  the same value, on every path that prints it today (correlated and uncorrelated). The
  verbose human label (`Workflow Step:`) is renamed, not doubled.

  *AC*: a test asserts both fields, equal, on each path; the module's documented output
  (fields and line count) matches what each path prints.
- **FR9 — Old doc paths resolve, and a tampered link fails validation.** Each old doc path
  in FR4 resolves for a reader (a person, an agent, an adopter's file, an old task doc) to
  its renamed target — in this repo, after a fresh install and after an upgrade, by both
  install methods.
  - Each link is **relative, same-directory** (`phases`, `phases.md`), so it passes the
    existing tree-symlink escape guard **unmodified** — no exemption is added to that guard.
  - Upgrade needs no special case: both methods already clear and re-lay `.cwf/`, and
    `cwf-manage update` refuses a dirty CwF tree, so the link is laid down fresh and no
    write-through occurs — as for the 41 template-pool links (`../pool/…`), the precedent.
  - Both install methods lay the link down as a link, including the copy method on
    macOS/BSD `cp`.
  - `cwf-manage validate` **fails**, naming the path, when an old path is absent, is not a
    symlink (lstat), or its readlink string is not exactly the expected target. It extends
    the existing template-symlink check (`CWF::Validate::Templates`) rather than adding a
    second link checker; the expected link/target pairs are a constant in that recorded
    module, so editing them is itself a validate failure.

  This is a **failure, not a warning**: validate checks only paths recorded in
  `script-hashes.json`, so a retargeted link would otherwise go unseen. Content integrity
  behind the link comes from recording the renamed docs (NFR4).

  *AC*: validate tests for absent, regular file, regular directory, absolute target,
  retargeted, dangling, and pass; per install method, one forced install over an existing
  old-layout `.cwf/` (a real `workflow-steps/` directory) asserting the link, its exact
  readlink, and a file read through each old path — extending `t/install-bash-reinstall.t`.
  Upgrade runs the same forced laydown (`cwf-manage update` → `install.bash` under
  `CWF_FORCE`), so it has no separate test.

### Completion and follow-up
- **FR10 — The maintainer convention records the exception.**
  `docs/conventions/design-alignment.md` §2 and §4 are amended: adopter-reached names
  (helper flags, config keys, output fields, doc paths) get a one-minor-release alias with a
  plain deprecation warning, and a doc path cited by task history keeps a permanent,
  validated link.

  *AC*: the amended §2/§4 cover every row of FR4's table.
- **FR11 — Census re-run.** At g-, the Task 285 census is re-run over tracked files:
  - prose, case-insensitive and word-bounded: `wf[ -]steps?`, `workflow[ -]steps?`,
    `step[ -]files?`;
  - identifiers, as case-insensitive **substrings** (so compounds such as
    `wf_step_config`, `_infer_workflow_step`, `%WF_STEP` match): `wf_step`,
    `workflow_step`, `wfstep`, `workflowstep`, `current-step`, `wf-step`.

  Every remaining hit is classified as one of: deprecated-alias handling, its tests, a
  glossary deprecated-synonym line, the FR10 convention text, task history
  (`implementation-guide/`), or the excluded history files (`BACKLOG.md`, `CHANGELOG.md`,
  including the FR12 entry). This is a per-task criterion, not a shipped gate.

  *AC*: the classified census is recorded in g-; an unclassified hit fails it.
- **FR12 — Removal is recorded.** A `BACKLOG.md` entry, created through the backlog helper,
  lists every old flag, the old config key and the old output fields for removal in the
  next minor release (Owner Decision 3), and states that the doc-path links stay.

  *AC*: the entry exists and lists each FR4 row.
- **FR13 — One definition of the known stems and groupings.** Scope found in review: FR6
  needs a stem-to-grouping map in both resolvers, and three copies of stem or grouping
  lists exist today (`%PHASE` in `alignment-resolve` and `best-practice-resolve`,
  `%WF_STEP` in `security-review-changeset`). They become one shared definition, used by
  all three, reusing the existing stem derivation rather than a further copy.

  *AC*: a grep finds no stem or grouping list outside the shared definition.

### User Stories
- **As an** adopter upgrading CwF **I want** my scripts, config and doc links to keep
  working **so that** the upgrade does not break my setup, and the warnings tell me what to
  change.
- **As an** agent reading a skill **I want** one name for a phase **so that** I do not
  treat "phase" and "workflow step" as two things.
- **As the** maintainer **I want** a retargeted compatibility link to fail validation
  **so that** the rename does not open an unreviewed path to agent instructions.

## Non-Functional Requirements
### Performance (NFR1)
- None: nothing in this task is on a performance-sensitive path.

### Usability (NFR2)
- Warnings follow the plain-message rule: no CwF-internal jargon, say what to change, and
  never turn a successful run into an error exit.
- A renamed doc keeps its anchors; an anchor cited elsewhere (e.g. `#status-values`)
  resolves at the new path.

### Maintainability (NFR3)
- One place per surface knows each old name, so removing an alias next minor is a deletion,
  not a hunt. The config key has one resolver, following the precedence shape of the
  existing deprecated-key handling in `security-review-changeset` (`declared_rules`: new
  key wins).
- Existing tests that pin old strings are updated to the new names, never disabled; the
  old names are pinned only by alias tests.

### Security (NFR4)
- FR9's link check is an integrity signal: it fails, and no tooling added here can silence
  or auto-repair it.
- Every edited file recorded in `.cwf/security/script-hashes.json` has its entry refreshed
  through the hash-update procedure; recorded permissions stay owner-bits only.
- The renamed docs (`phases/*.md`, `phases.md`) are recorded in `script-hashes.json` under
  their new paths; the old doc paths are not recorded.
- A flag value is allowlisted after alias resolution and before filesystem use (FR5, FR6).

### Reliability (NFR5)
- `prove -rQ t/` and `cwf-manage validate` green at g-.
- No old name changes behaviour in this release (FR5–FR9), with one stated exception: the
  new `control` allowlist (FR5) refuses a `--current-step` value that is not a phase-file
  name, which today reads an arbitrary `.md` path. Every value a shipped skill passes is
  still accepted.

## Constraints
- `implementation-guide/` task history, `BACKLOG.md` and `CHANGELOG.md` history are not
  rewritten.
- `.claude/skills/` is write-denied to sandboxed Bash; skill edits go through the Edit tool.
- Perl core modules only; British spelling in prose.
- No public name beyond FR4's table without the owner's decision.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ concerns? Yes — prose, identifiers, compatibility surfaces.
- [ ] **Risk**: isolated high-risk component? No — the link check is small.
- [x] **Independence**: separable parts? Yes.

Same two signals as a-; the owner decided (2026-11-12) to keep this as one task. The
requirements review widened the surface work (`--phase-glob`, per-leaf config merge,
a new `control` allowlist); the estimate in a- rises by about 2 h of f-/g- work, still well
under a week.

## Acceptance Criteria
- [ ] AC1: FR1 glossary complete; FR2's named headings renamed; FR11 census classified with
      no unclassified hit.
- [ ] AC2: every old flag behaves as its new form and warns (FR5); `--phase-glob` bounded
      (FR6) over one stem definition (FR13); old config key works with per-leaf merge and validate warns (FR7); old output
      fields still emitted (FR8).
- [ ] AC3: old doc paths resolve in the repo and after a forced install over the old layout
      by both methods, and each tampered-link case fails `cwf-manage validate` (FR9).
- [ ] AC4: `design-alignment.md` §2/§4 amended (FR10); removal backlog entry exists (FR12).
- [ ] AC5: `prove -rQ t/` and `cwf-manage validate` green; hashes refreshed (NFR4, NFR5).

## Review: requirements

Run key: `a0a4e65b9421-1794497615`

### Improvements Review

**State**: no findings

Summary: prior-round finding on duplicate upgrade tests is applied; the shared stem and grouping table, the control allowlist taken from the existing layout modules, and the hook-key rename are each the smaller option, so nothing more can be removed

### Misalignment Review

**State**: findings

Summary: the rule that a flag name must say its value domain is applied to three commands but not to security-review-classify --phase (takes a plan type or exec stem), workflow-manager gate --phase or cwf-checkpoint-commit --phase (take letters); scope needs an owner decision now

Report: `implementation-guide/306-chore-settle-phase-vs-workflow-step-terminology/plan-reviews/requirements/a0a4e65b9421-1794497615/misalignment.md`

### Robustness Review

**State**: findings

Summary: the workflow-manager control allowlist has no defined behaviour when the task's phase set cannot be determined, which would refuse the blocked-task recovery call; an invalid old-key round limit shadowed by a valid new-key value is both refused and ignored under the config merge rules

Report: `implementation-guide/306-chore-settle-phase-vs-workflow-step-terminology/plan-reviews/requirements/a0a4e65b9421-1794497615/robustness.md`

### Security Review

**State**: no findings

Summary: control allowlist now sourced from the task layout, exits 1 without echoing the value, and the write-guard key rename blocks writes if missed; no security gap remains in the requirements

### Best-Practice Review

**State**: findings

Summary: the new single-shared-stem-list clause has no acceptance check and is a refactor bundled into the glob requirement; the inference module's output documentation update has no acceptance check

Report: `implementation-guide/306-chore-settle-phase-vs-workflow-step-terminology/plan-reviews/requirements/a0a4e65b9421-1794497615/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*

## Review: Owner Choice (Re-review)

**State**: re-review

Owner chose re-review: robustness capture-absent (marker expired); round 3 reviews the applied fixes

```text
round dc80689ff5b6-1794488491 digest-of-round 20461e09f352
digest 735c2cd9d438
```
