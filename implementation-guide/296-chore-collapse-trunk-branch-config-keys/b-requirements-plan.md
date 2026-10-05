# collapse trunk branch config keys - Requirements
**Task**: 296 (chore)

## Task Reference
- **Tracker ID**: internal-296
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/296-collapse-trunk-branch-config-keys
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Collapse the two `cwf-project.json` keys that name the trunk branch into one (see
`a-task-plan.md` § Goal).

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

## Current State
Three components need the trunk's name, and they read it from two places:

| Reader | Key | Default chain |
|---|---|---|
| Tagging (`CWF::Versioning::tag_at`) | `versioning.main_branch` | `main` |
| Task deletion (`.cwf/scripts/command-helpers/task-workflow.d/delete`) | `versioning.main_branch` | `main` |
| Changeset-review anchor fallback, tier 3 (`security-review-changeset`) | top-level `trunk` | `refs/remotes/origin/HEAD`, then `main` |

The changeset-review reader is reached only when a task has neither a recorded Review
Anchor nor a Baseline Commit. Only `trunk` is documented in an installed doc
(`.cwf/docs/skills/security-review.md`, anchor tier 3). This repo sets neither key.

The changeset-review reader also differs from deletion in how it handles the value.
Deletion refuses when the config cannot be read, passes the name to git only as
`refs/heads/<name>`, escapes it in messages, and names the key when the branch is
missing. The changeset-review reader swallows a config-read failure (so a broken or
incomplete `cwf-project.json`, including one missing `versioning.major_minor`, silently
becomes `main`), passes the name to `git merge-base` bare (so a tag of the same name
shadows the branch), and prints the raw value.

Validate already reports retired config keys: `CWF::Validate::Config` keeps a
`@RETIRED_KEYS` list (Task 282), and `cwf-manage validate` prints
`validate: CONFIG - <file> sets '<key>', which CwF no longer reads (reported, not a
violation); remove the block`. It names no replacement.

## Decisions Taken Here
A chore has no design phase, so the plan's open decisions are settled here. Each is stated
as a requirement below; the reasoning is recorded once, here.

- **D1. `versioning.main_branch` survives; top-level `trunk` is retired.** It already has
  the shared accessor (`CWF::Versioning::main_branch`), two readers, a malformed-shape
  check and tests. Retiring it would move two readers and a test file to reach the same
  state that moving one reader reaches.
- **D2. One default chain: the key, else `main`. The `origin/HEAD` tier is dropped.**
  Adding it to tagging and deletion would make those depend on remote state that many
  clones lack, and on a value the project did not choose. A project whose trunk is not
  `main` sets the key, as it already must for tagging and deletion.
- **D3. The retired key is not read by any component.** Honouring it would keep two keys,
  which is the defect. It is not ignored silently either: FR3 reports it.
- **D4. The report goes through validate's existing retired-key path, extended to name a
  replacement.** One retired-key report, not two. It stays advisory (reported, not a
  violation): CwF guides rather than hamstrings, and a stale key is not damage.
- **D5. The changeset-review reader takes deletion's handling of the value**: refuse
  rather than default when the config is present but unusable, resolve only
  `refs/heads/<name>`, escape the value in messages, name the key when the branch is
  missing. Collapsing the key while keeping the weaker handling would leave the readers
  disagreeing on the same config.

## Functional Requirements
### Core Features
- **FR1 — One source for the trunk name.** Tagging, task deletion and the changeset-review
  anchor fallback each obtain the trunk name from `versioning.main_branch`, defaulting to
  `main` when it is unset. No component reads top-level `trunk` or derives the trunk from
  `refs/remotes/origin/HEAD`. When both keys are set, `versioning.main_branch` governs.
  "The config" means the project's `cwf-project.json`. Deletion reads the one in its task
  tree and the other two read `implementation-guide/cwf-project.json`; these are the same
  file while `directory-structure.base-path` is the default, which task creation now
  requires (Task 292). Unifying the path lookup is out of scope.
  - *Acceptance*: tagging and deletion already use the accessor and are unchanged, so their
    existing tests stand (deletion: TC-16 and the default-`main` cases); tagging gains the
    one case it lacks, a non-`main` `versioning.main_branch`. The changeset-review fallback
    is tested in every configuration: key set to a non-`main` name, unset, only `trunk`
    set (→ `main`), and both set to different names (→ `main_branch`).
- **FR2 — The changeset-review fallback never substitutes the default for a configured
  trunk.** It refuses, exiting non-zero with a message naming `versioning.main_branch` and
  computing no anchor, when: the config file is present but unreadable or not valid JSON;
  `versioning` is not an object; `versioning.main_branch` is not a string or not a valid
  branch name. A config that is otherwise incomplete (e.g. no `versioning.major_minor`)
  must yield either the configured branch or a refusal, never `main`. Only an absent
  config file, or an absent key, defaults to `main`.
  - *Acceptance*: one test per refusal case above, plus the missing-`major_minor` case.
- **FR3 — A missing trunk branch is named.** When the resolved trunk has no local branch,
  the changeset-review fallback exits non-zero with a message naming the branch,
  `versioning.main_branch` and the `main` default, as deletion's message does. This is the
  failure an adopter on `master` with no key set will meet after D2.
  - *Acceptance*: a repo with no `main` branch and no key gets that message.
- **FR4 — The retired key is reported, through the existing retired-key report.** When
  `cwf-project.json` has a top-level `trunk` key, whatever its value, `cwf-manage validate`
  reports it on the existing retired-key line, which for a key with a replacement names
  the replacement (`versioning.main_branch`) instead of "remove the block". The line names
  keys only, never the retired key's value. Validate's exit status is unchanged by it.
  - *Acceptance*: `t/validate-config.t` extended: with `trunk` present (string, `null`,
    non-string) it is reported with its replacement; with it absent nothing is reported;
    the existing `source-management` report is unchanged.
- **FR5 — Docs name one key.** Installed documentation that names the trunk's config key
  names `versioning.main_branch` and the `main` default, and no longer documents `trunk` or
  the `origin/HEAD` tier.
  - *Acceptance*: in files under `.cwf/` and `.claude/`, `git grep` finds no `"trunk"`,
    `` `trunk` field ``, `trunk field` or `origin/HEAD` in a trunk-config sense (code that
    reads `$cfg->{trunk}` counts); `security-review.md` anchor tier 3 names
    `versioning.main_branch`.
- **FR6 — Backlog retired.** The BACKLOG entry "Two config keys name the trunk branch:
  versioning.main_branch and trunk" moves to CHANGELOG under Task 296.

### User Stories
- **As an** adopter whose trunk is `master` **I want** to set the trunk name once **so
  that** tagging, task deletion and changeset review all use the same branch.
- **As an** adopter who set `trunk` for an older CwF **I want** validate to tell me the key
  moved **so that** my setting is not silently lost on upgrade.

## Non-Functional Requirements
### Performance (NFR1)
- No measurable change. One config read replaces one config read.

### Usability (NFR2)
- The FR4 line tells the adopter exactly which key to set.
- Refusal messages name `versioning.main_branch`, so the fix is findable from the message.

### Maintainability (NFR3)
- One accessor resolves the trunk name and its default; no reader restates the default or
  the shape checks. One retired-key report, not a second one beside it.

### Security (NFR4)
- The trunk name is untrusted config text, under the rule stated at
  `CWF::Versioning::main_branch`: it is validated with `git check-ref-format --branch`, and
  reaches git only as `refs/heads/<name>` (or is compared as a string), never bare.
  - *Acceptance*: with a tag and a branch both named as the trunk, at different commits,
    the changeset-review anchor comes from the branch.
- Any message that shows the trunk value escapes it for the terminal, as deletion does.
- The existing malicious-trunk refusal (`t/security-review-changeset.t`, the `".."` case)
  keeps its coverage under the surviving key.

### Reliability (NFR5)
- Fail closed: no reader replaces a configured trunk with the default (FR2). Deletion and
  tagging keep their current config-failure handling.

## Constraints
- Core Perl only. Edited hashed scripts and docs get their recorded hashes updated and keep
  their recorded permission ceilings.
- Behaviour change accepted (D2): a repo with no key whose remote default is not `main`, and
  whose task has no Review Anchor or Baseline Commit, now anchors against `main` (or fails
  with FR3's message if there is none) rather than the remote default. Its reach is the
  narrow tier-3 case.
- Behaviour change accepted (D5): a present-but-broken config now refuses in the
  changeset-review fallback where it used to default to `main`.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one config surface.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No.

No signals triggered.

## Acceptance Criteria
- [ ] AC1: FR1's acceptance tests pass (changeset fallback in four configurations; tagging's
      non-`main` case; deletion's existing cases).
- [ ] AC2: FR2's refusal cases and FR3's missing-branch message are shown by tests; the
      existing malicious-name test passes under `versioning.main_branch`.
- [ ] AC3: NFR4's tag-shadowing test passes, and a refusal showing a control character in
      the value prints it escaped.
- [ ] AC4: FR4's validate-config tests pass and validate's exit status is unaffected.
- [ ] AC5: FR5's grep finds nothing.
- [ ] AC6: `prove -r t/` passes and `cwf-manage validate` reports OK.

## Plan Review — requirements

Plan revision reviewed: `cf18f64639fc4bfe72c4c5bde4430cd5e4aea6cc`
Run key: `cf18f64639fc-1791142532`

### Security Review

**State**: findings

Summary: changeset-review fallback would still pass the trunk name to git bare (a same-named tag can move the review anchor), still defaults to main when the config file itself is unreadable, and prints the untrusted value unescaped

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/plan-reviews/requirements/cf18f64639fc-1791142532/security.md`

### Best-Practice Review

**State**: no findings

Summary: trunk-key collapse requirements fit the Perl sources: malformed values are refused rather than defaulted, one accessor owns the default, docs follow one key

### Improvements Review

**State**: findings

Summary: the retired-key advisory should extend validate's existing retired-config-key list (adding a replacement-name field) rather than add a new check; the three-configuration reader test matrix re-tests tagging and deletion code that does not change

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/plan-reviews/requirements/cf18f64639fc-1791142532/improvements.md`

### Robustness Review

**State**: findings

Summary: changeset fallback still swallows config-read failures (missing major_minor silently defaults trunk to main), missing-trunk failure gives no key-naming message, and trunk still reaches git bare where a tag can shadow the branch

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/plan-reviews/requirements/cf18f64639fc-1791142532/robustness.md`

### Misalignment Review

**State**: findings

Summary: retired-key advisory reinvents the existing CWF::Validate::Config @RETIRED_KEYS / obsolete_keys mechanism (Task 282) instead of adding trunk to it

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/plan-reviews/requirements/cf18f64639fc-1791142532/misalignment.md`

Mechanical check: one `path-high` (`task-workflow.d/delete` written without its directory), applied; two `path-advisory` (`origin/HEAD`, `refs/remotes/origin/HEAD`) are git refs, not files, rejected.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR5 were delivered as written. The `main`-only default chain (no `origin/HEAD`) held
up through exec.

## Lessons Learned
Treat the config as absent only on ENOENT. This rule settled every case of a present but
unusable config.
