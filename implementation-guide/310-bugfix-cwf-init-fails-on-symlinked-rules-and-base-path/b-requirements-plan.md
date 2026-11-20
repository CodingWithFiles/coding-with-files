# cwf-init fails on symlinked rules and base-path - Requirements
**Task**: 310 (bugfix)

## Task Reference
- **Tracker ID**: internal-310
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/310-cwf-init-fails-on-symlinked-rules-and-base-path
- **Template Version**: 2.2
- **Reviewers launched**: security,improvements,robustness,misalignment,best-practice

## Goal
Define functional and non-functional specifications for cwf-init fails on symlinked rules and base-path.

Restated from `a-task-plan.md` § Goal: a fresh install cannot complete `/cwf-init`.
(1) `cwf-apply-artefacts --bootstrap-init` uses the host as its own source, where
`.claude/rules/cwf-*.md` are symlinks into `.cwf-rules/` (laid by `scripts/install.bash`);
since Task 303 the source digest refuses links and returns `''`, so the rules bundle reports
a `source SHA mismatch (... file=)` and the step exits 3. (2) The `cwf-project.json`
template has no `directory-structure.base-path`, so `derive_base_path` returns nothing and
the task-tree `.gitattributes` entry is never written; `CWF::ReportPreserve` already falls
back to `implementation-guide` for the same absent value. Both are fixed in this one task.

## Field Evidence
- Consumer: fresh install of v2.0.308, `/cwf-init` step 6b. Stderr (verbatim excerpt):
  `[CWF] ERROR: cwf-rules-bundle/cwf-owner-questions.md: source SHA mismatch
  (manifest=5b09ec29…, file=)` and
  `[CWF] WARN: gitattributes-entries: <base-path> could not be derived; entry not written`.
- The installed `.cwf-rules/cwf-owner-questions.md` hashed to the manifest value exactly,
  so the content was correct and only the read failed.
- Before aborting, the step had already appended `.gitignore` lines, inserted the
  `CLAUDE.md` preamble and set `core.hooksPath=.githooks`.
- `cwf-manage update` passes a fresh CwF clone as `<source_root>`; in a clone
  `.claude/rules/*` are regular files, so the update path is not known to be affected.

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

## Functional Requirements
### Core Features
- **FR1 — Bootstrap on an installed layout.** `cwf-apply-artefacts <root> <root>
  --bootstrap-init` on a tree laid down by `scripts/install.bash` (rules as
  `.claude/rules/cwf-*.md` symlinks into `.cwf-rules/`) exits 0 with the rules bundle
  verified in place or applied. Afterwards every file the manifest lists for the bundle is a
  regular file in `.cwf-rules/` whose digest equals the manifest's, and each listed name
  under `.claude/rules/` that is a link resolves to its own `.cwf-rules/<name>`; a listed
  name that is an accepted regular file (FR2) stays a regular file, as today (under in-place
  verification the existing `claude-rules-symlinks` step repairs a dangling or off-target
  link, as today; under read-through FR2 refuses it instead). Whether
  the bundle is checked by reading through the links or by checking `.cwf-rules/`
  directly is a design decision (c-).
  - *AC*: exit 0; no `source SHA mismatch`; every listed file present with the manifest
    digest; every link resolves to its own `.cwf-rules/<name>`.
- **FR2 — The pin still refuses.** On the bootstrap path, for the rules-bundle bytes the
  step checks (whichever files c- chooses to check):
  - content not matching the manifest → refused;
  - a listed file missing, not a regular file (directory, FIFO) or not readable →
    refused;
  - the bundle directory missing or not a directory → refused;
  - any directory from the git root down to `.cwf-rules/` or `.claude/rules/` (so
    `.claude/` too) itself a symlink (checked without following it, as the hooks step
    already does for `.githooks/`) → refused;
  - under either choice, a **regular file** at `.claude/rules/<name>` for a name the
    manifest lists for the bundle, whose digest does not match the manifest → refused
    (Claude loads that path, so it is never left unchecked); one that matches is accepted
    and left as a regular file. This is not a new refusal: on the bootstrap path today that
    file is the copy source, so a mismatch already fails the pin. **Unlisted** `cwf-*.md`
    regular files stay untouched (the link step's D7/3e leave-alone rule; TC-RS-3 passes
    unchanged).

  Each refusal exits non-zero, and **nothing in `.cwf-rules/` changes when any listed file
  is refused** (every file is checked before any is written). This replaces today's
  warn-and-skip, per file and per directory (`cwf-apply-artefacts:648`), on this path: a
  skip would satisfy "exit 0" with a rule missing.
  - **If c- reads through the links**, also: a link resolving anywhere other than its own
    `.cwf-rules/<name>` (inside or outside the repository) → refused, **even when the
    target's content matches**; a dangling link → refused, not repaired (the bundle runs
    before `claude-rules-symlinks`, so the bootstrap stops first).
  - *AC*: one case each — tampered file; missing file; directory; FIFO; unreadable file;
    missing bundle directory; symlinked `.cwf-rules/`; symlinked `.claude/rules/`;
    symlinked `.claude/`; tampered listed regular file at `.claude/rules/<name>`; plus,
    under read-through, link to another in-repo file with
    matching content, link outside the repo with matching content, dangling link. Each
    exits non-zero and leaves `.cwf-rules/` byte-identical, including a fixture where a
    good file sorts before the bad one. One accepting case: a listed regular file whose
    digest matches → exit 0, the file still a regular file with unchanged bytes.
- **FR3 — A refusal says why.** Each FR2 refusal's own error line names the path as
  recorded in the manifest (not a resolved link target, never file content) and a
  specific cause, never an empty digest. The next step is the `cwf-init` abort line the
  skill already appends (`… resolve the error above and re-run /cwf-init`); the helper's
  line does not repeat it.
  *Scope: kept in this task by the owner (OD1).*
  - *AC*: asserted on the helper's stderr: each FR2 case names the file and a cause; no
    message prints an empty digest.
- **FR4 — Absent base-path writes the default entry.** For the `gitattributes-entries`
  artefact, the outcome splits on one question — did the shared check **reject** a value?

  | `directory-structure.base-path` input | Outcome |
  |---|---|
  | present, valid — **including in a config without `versioning`** (the shipped template's shape) | entry for that value |
  | present, rejected by the shared check | no entry; warning names the reason (unchanged) |
  | every other input (the shared check passes over it silently: key or `directory-structure` absent, null, `""`, non-scalar, non-object, config missing or failing `read_config`) | entry for `implementation-guide` (**new**) |

  The default is a fixed literal, never interpolated from the config, so it cannot widen
  what the entry covers; on a malformed config it matches what `CWF::ReportPreserve`
  already assumes. *Owner decision (round 3): the two-way split replaces the earlier
  "malformed config writes nothing" rule.*
  - *AC*: in `t/gitattributes-entry.t` (which already covers rows 1–2): the default row
    with a config built from `.cwf/templates/cwf-project.json.template` itself (no
    `versioning`, no `directory-structure`) writes exactly
    `implementation-guide/** text=auto eol=lf`; the same template-shaped config with a valid
    custom `base-path` (e.g. `tasks`) writes `tasks/** text=auto eol=lf`, not the default;
    plus one case each for a missing config and a non-scalar `base-path`.
  - The `/cwf-init` skill's step-6b text (`.claude/skills/cwf-init/SKILL.md:72`, "a
    rejected or absent value writes **no entry at all**") is updated to the split above.
- **FR5 — A half-applied project recovers by re-running.** A project left by the v2.0.308
  abort completes `/cwf-init`'s artefact step on re-run. No new code is expected: each
  artefact is already idempotent (`t/cwf-apply-artefacts.t`, hooks TC-I16/N5/N8); this
  requirement is met by FR1's test running the bootstrap two further times.
  - *AC*: in FR1's installed-layout test, runs 2 and 3 exit 0 and leave `.gitignore`,
    `.gitattributes` (the FR4 entry exactly once), `CLAUDE.md`, `.githooks/`,
    `core.hooksPath` and `.cwf-rules/` byte-identical to run 1, with no
    `bootstrap-init overwrote` line.
- **FR6 — Regression tests on the installed layout.** FR1's and FR4's default-row tests
  fail against baseline `aa981283` and pass with the fix. FR1's test builds its tree with
  real symlinks in the shape `install.bash` lays them (`ln -s ../../.cwf-rules/<name>`),
  not this repository's regular files.

### User Stories
- **As a** new adopter **I want** `/cwf-init` to finish on a fresh install **so that** I
  can start a first task without debugging CwF.
- **As a** CwF maintainer **I want** the installed layout under test **so that** a change
  that only works in CwF's own checkout cannot ship again.

## Non-Functional Requirements
### Performance (NFR1)
- None for this task: one step over a handful of small files; no threshold earns its cost.

### Usability (NFR2)
- Covered by FR3.

### Maintainability (NFR3)
- The absent-case default is the same value `CWF::ReportPreserve` uses
  (`implementation-guide`), and a test fails if the two diverge. The two callers
  **deliberately differ** on a rejected value: ReportPreserve falls back, the apply step
  writes nothing. Consolidating the other literal `implementation-guide` fallbacks
  (TaskPath, TaskStack, PhaseBaseline, …) is out of scope.
- FR1/FR2/FR5 tests live beside the existing `cwf-apply-artefacts` tests, FR4's in
  `t/gitattributes-entry.t`, unless the design shows a new fixture is needed.

### Security (NFR4)
- The bytes written into `.cwf-rules/` are the bytes whose digest was checked — one read
  per source file, no second read between check and write.
  - *AC*: checked at design (c-) and changeset review; a test cannot reliably race it.
- Writing a destination through a link stays refused, as today.

### Reliability (NFR5)
- `cwf-manage update` (a clone as `<source_root>`) behaves exactly as before — AC3.

## Domain Facts
Checked 2026-11-17 against this repository at `aa981283`:
- **A clone has no link among the laydown sources.** `git ls-files -s .claude/rules
  .cwf/templates/install` lists only mode `100644` entries (no `120000`). So the update path
  (`cwf-manage update`, clone as source) never meets a link there.
- **The rules bundle is the only laydown source that is a link on an installed layout.**
  The manifest's kinds are `line-additive` (×2, no source file), `tree` (the rules
  bundle), `embedded-block` (`.cwf/templates/install/claude-md-preamble.md`) and
  `hooks-dispatch` (`.cwf/templates/install/githooks/`). `install.bash` lays `.cwf/` from
  `git ls-files` as regular files; only `.claude/{rules,skills,agents}` entries are links,
  and only the rules are a laydown source. No manifest entry uses the `replace` strategy,
  so `apply_replace` (`cwf-apply-artefacts:556`) is not reached today; it is out of scope.
- **`CWF::Versioning::base_path_checked` has three callers**: `cwf-apply-artefacts`,
  `CWF::ReportPreserve` and `security-review-changeset`. Its silence on missing, null and
  non-scalar input is documented as deliberate. **ReportPreserve's and
  security-review-changeset's behaviour must not change** (their existing tests pass
  unchanged), with one permitted exception: if c- makes the shared check read
  `base-path` without requiring `versioning` (FR4 row 1), those callers then honour a
  valid value in such a config too, a correction rather than a regression. FR4's default
  is the apply step's alone.
- **`read_config` requires `versioning.major_minor`** (`Versioning.pm:57`), which the
  shipped `cwf-project.json.template` lacks and `/cwf-init` does not add, so
  `base_path_checked`'s `eval { read_config() }` discards a fresh install's config before
  `directory-structure` is read. FR4 row 1 therefore needs `base-path` read without
  depending on `versioning`; whether that is done in the shared check or by not going
  through `read_config` (which has other callers and keeps its requirement) is for c-.
- **Other readers of `base-path` are unaffected.** `CWF::TaskPath::find_base_dir` and
  `template-copier-v2.1` read the key but are not changed by this task.

## Constraints
- Perl core modules only; `use utf8;` in every Perl file touched.
- Any new link-following read is registered in `CWF::Validate::PerlConventions`'
  exemption list with its reason (validate refuses an unregistered one).
- Changed hashed files are re-registered in `.cwf/security/script-hashes.json` with
  owner-only modes — including `.claude/skills/cwf-init/SKILL.md` if it is hashed. The
  agent sandbox denies writes under `.claude/skills/`, so that edit may need an owner step
  in f-.
- `scripts/install.bash`'s laydown shape (`.cwf-rules/` plus `.claude/rules/` links) is the
  given; this task does not change it.
- Out of scope: the other warnings in the field log (`.githooks/` not committed, the
  `git-hooks` sample notice) — they are working as designed.

## Open Decisions
- **OD1 — resolved**: the owner kept FR3 (the refusal-cause message) in this task
  rather than moving it to the backlog.
- **OD2 — resolved**: the owner chose FR4's two-way split (rejected → no entry; every
  other non-valid input → default) over a five-way classification (round 3).
- **For c-**: verify the bundle in place on bootstrap (no link-following read) vs read
  through the links — this decides whether FR2's read-through cases apply; and how the
  apply step learns "was the value rejected?" from `base_path_checked` without changing
  the other two callers (no second copy of its checks). FR3's cause should reuse `CWF::IO`'s failure
  reasons where the check goes through that read.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — two defects in one step.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Yes; the owner asked for one
      task. 1 signal; no decomposition.

## Acceptance Criteria
- [ ] AC1: FR1–FR6 each pass their *AC* in `prove -rQ t/`; FR6's
      baseline-failure run is recorded in g-.
- [ ] AC2: `cwf-manage validate` is clean, including the follow-exemption check.
- [ ] AC3: `cwf-manage update`'s, `CWF::ReportPreserve`'s and
      `security-review-changeset`'s existing tests pass unchanged.

## Review: requirements

Run key: `25363cc88cf2-1794990000`

### Security Review

**State**: findings

Summary: the no-follow check refuses a symlinked rules directory but not a symlinked .claude folder above it, so the rule-link repair step can still delete and create links outside the repository

Report: `implementation-guide/310-bugfix-cwf-init-fails-on-symlinked-rules-and-base-path/plan-reviews/requirements/25363cc88cf2-1794990000/security.md`

### Improvements Review

**State**: no findings

Summary: the absent base-path default now splits only on whether the shared check rejected the value, so no second config parse is needed; the new rules-directory refusals reuse the hooks step's existing symlink guard

### Robustness Review

**State**: findings

Summary: on a fresh install the shared config reader fails, so a valid custom base-path is silently replaced by the implementation-guide default; the cwf-init skill text still says an absent value writes no entry

Report: `implementation-guide/310-bugfix-cwf-init-fails-on-symlinked-rules-and-base-path/plan-reviews/requirements/25363cc88cf2-1794990000/robustness.md`

### Misalignment Review

**State**: findings

Summary: refusing a mismatched regular rule file reverses the link step's recorded leave-user-files-alone rule and its pinning test without naming either, and the refusal is not limited to manifest-listed names

Report: `implementation-guide/310-bugfix-cwf-init-fails-on-symlinked-rules-and-base-path/plan-reviews/requirements/25363cc88cf2-1794990000/misalignment.md`

### Best-Practice Review

**State**: findings

Summary: a matching regular file in the rules directory is said to be accepted but has no test case or stated end state, and refusing a non-matching one silently reverses the existing leave-user-files-alone rule

Report: `implementation-guide/310-bugfix-cwf-init-fails-on-symlinked-rules-and-base-path/plan-reviews/requirements/25363cc88cf2-1794990000/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
Captured in `j-retrospective.md` § Key Learnings.

## Review: Owner Choice (Re-review)

**State**: re-review

```text
round 1ff10e8cdf7d-1794948695 digest-of-round bb7f6ba4ccd7
superseded re-review
digest 24cb86d85690
```
