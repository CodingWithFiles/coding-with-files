# Review vendored CwF trees by manifest match - Requirements
**Task**: 309 (feature)

## Task Reference
- **Tracker ID**: internal-309
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/309-review-vendored-cwf-trees-by-manifest-match
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for Review vendored CwF trees by manifest match.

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
Terms used below:
- **Install**: a repository that has CwF laid down into it by the installer or `cwf-manage update`, so that it holds an install record (`.cwf/version`, naming `cwf_ref`, `cwf_sha` and `cwf_source`).
- **Source repository**: a repository with no install record. CwF's own repository is one. Nothing in this task applies to it.
- **Release commit**: the commit named by the install record's `cwf_sha` at the changeset's end, read from the repository's own object store.
- **CwF-owned path**: a path under `.cwf/` or a top-level `.cwf-*/` bundle tree (such as `.cwf-skills/`, `.cwf-rules/`, `.cwf-agents/`). The set is fixed in the helper; no release, manifest or configuration can widen it. `.githooks/`, `.claude/`, `CLAUDE.md`, `.gitignore` and `.gitattributes` are never CwF-owned paths, although the release writes to them.
- **Laid down at**: the release commit lays a file down at an install path when the file is at that path in the release commit, or, for a bundle tree, at the source path that the helper's fixed source→install mapping sends there (for example `.claude/skills/` → `.cwf-skills/`). The mapping is never read from the release.
- **Upstream file**: a changed CwF-owned path that is either (a) present at the changeset's end with the object type (regular file, executable, symlink), mode and content of what the release commit lays down there, or (b) deleted in the window and not laid down by the release commit (a file the release dropped).
- **Stray install record**: an install record whose `cwf_sha` does not name a commit that lays down the window's CwF-owned files.

The three records that exist today do not serve as the reference on their own. `.cwf/security/script-hashes.json` records about 154 of the ~253 shipped files (no skills, few templates), and `.cwf/install-manifest.json` hashes a handful. Both, and `.cwf/version`, are rewritten by the very upgrade this task is for. The reference is therefore the release commit, which covers every laid-down file. Whether the existing manifest pin (`cwf_install_manifest_sha`) stays as a cross-check is for design.

### Assumptions (checked 2026-11-16 against two real v2.0.308 installs)
- After a `read-tree`-method `cwf-manage update`, the release commit's objects are in the install's object store, but no ref points at them, so `git gc` may prune them later. A `copy`-method install never fetches them.
- `cwf-manage update` is run by the installed (old) `cwf-manage`, which hands the laydown to the target release's `install.bash`.
- No release tag is fetched into the install, and CwF release tags are unsigned.
- An agent with Bash in the session can create local commits, and could create one that lays down a planted file and point the install record at it.

### Core Features
- **FR1 — Classify each round.** When a changeset review is built in an install, every changed CwF-owned path is classified upstream or not upstream (per the definition above), afresh for each round from that round's window. Everything else at a CwF-owned path is not upstream, including the deletion of a path the release commit still lays down.
  - AC: a clean laydown fixture built from the real source layout, with `.cwf/` and all three bundle trees, classifies every laid-down path upstream; an added file, an edited file, a mode-only change, a file-to-symlink swap and the deletion of a still-shipped file are each not upstream; an upgrade that removes files the release no longer ships classifies those deletions upstream.
  - AC: a record naming a different release than the laydown sets nothing aside that differs from that release; a downgrade is matched against the earlier release; a stray install record sets nothing aside.
  - AC: a fix round whose window still holds the laydown classifies it upstream again, with no configuration change.
- **FR2 — Upstream paths leave the review and the cap, together.** Upstream paths are not handed to reviewers and contribute nothing to the cap count. Every other path, including not-upstream CwF-owned paths, is handed to reviewers and counted exactly as today.
  - AC: a small clean-laydown fixture contributes zero files and zero lines to the cap count, and its non-CwF-owned changes (`.claude/settings.json`, `.gitignore`, `CLAUDE.md`, `.githooks/`) are still reviewed and counted.
  - AC: for every fixture, the paths absent from the reviewed changeset equal the paths absent from the cap count.
- **FR3 — Only an install that predates the task sets anything aside.** Nothing is set aside, and nothing is added to the output, unless the task's Baseline Commit already holds an install record. This covers a source repository, a first install, and a record added at any point in the task.
  - AC: a changeset in this repository touching `.cwf/` gives byte-identical output before and after this task.
  - AC: a window that adds `.cwf/version` naming a matching local commit sets nothing aside.
  - AC: a record committed in an earlier phase of the same task sets nothing aside in a later phase's round.
- **FR4 — Say what was set aside.** A run that sets anything aside reports it in the changeset output with the existing exclusion vocabulary: an exclusion record with its own class, and a note naming the release ref and commit. The set-aside paths are listed in that output too; how (an extension of the exclusion or note record, or a new per-path record type) is for design, as an extension of the vocabulary, not a second channel. A run that sets nothing aside adds nothing. Values echoed from the install record are shape-checked first (the ref against a ref grammar, the commit as 40 hex) and omitted if they fail.
  - AC: the output's set-aside paths are exactly the paths classified upstream, both ways. A malformed ref is not echoed.
- **FR5 — The release record is always reviewed.** A change to the install record, or to any shipped hash record, is never set aside.
  - AC: the install record and the shipped hash records are always in the reviewed changeset.
- **FR6 — The residual is stated.** When anything is set aside, the output says that the set-aside rests on the release commit named in the install record and that a forged local commit is not detected (owner decision, 2026-11-16). The forged commit can set aside only CwF-owned paths.
  - AC: a crafted local commit that lays down a planted `.cwf/` file, with the install record pointed at it, sets the planted file aside and prints the residual line. This AC records the accepted residual, so that a later change to it is visible.
  - AC: a crafted commit that also lays down `.githooks/pre-commit` and `.claude/settings.json` gets both reviewed.
- **FR7 — Fail closed, named.** In an install (FR3), if the reference cannot be used, nothing is set aside and the output names the cause in one record. Triggers: the install record is absent at the window's end, unreadable or malformed; `cwf_sha` is not 40 hex; the release commit is not available locally.
  - AC: each trigger, applied to the same upgrade fixture, gives a full review and its own cause.
- **FR8 — A set-aside path edited after the round is caught.** If a path set aside in a round is changed after that round, the closure gate refuses as for any post-round change.
  - AC: edit a set-aside path after the round; closure refuses `post-round-change`.
- **FR9 — The release commit stays available, for every install method, from the upgrade that delivers this task.** The laydown makes the release commit present in the install's object store for both the `read-tree` and `copy` methods and keeps it reachable from a ref. The work is done by code the target release runs, so the upgrade from a pre-309 install to this release already benefits. The ref's name is fixed, never built from install-record values; it points at the 40-hex `cwf_sha` just laid down, or is not written. It belongs to the install, not a task, so it reuses the existing `refs/cwf/` keepalive namespace outside the per-task sweep, and each update replaces it rather than adding one.
  - AC: upgrading a pre-309 fixture install to this release by each method, then running `git gc --prune=now`, leaves the release commit present, and the upgrade's changeset sets the laydown aside.
  - AC: two successive updates leave exactly one such ref, naming the second release; a checkpoints sweep leaves it in place; a fetch that does not yield `cwf_sha` writes no ref.
- **FR10 — Existing exclusions are unchanged.** `security.review.exclude-paths.review` and `.cap` behave as today.
  - AC: the existing exclusion tests pass unchanged.
- **FR11 — Docs.** The security-review docs and the update docs describe the set-aside, its residual and its fail-closed causes, and no longer present a path exclusion as the route for a CwF upgrade.
  - AC: the docs name the behaviour and the residual; no upgrade guidance recommends `exclude-paths.review` for the CwF trees.
- **FR12 — Backlog.** The backlog entry "An upgrade's vendored laydown always breaches the changeset review cap, and path exclusion leaves added files unreviewed" is retired by this task. The signed-tag follow-up is recorded as "Verify the installed release against a signed tag before treating vendored files as upstream".
  - AC: `backlog-manager list` no longer shows the first entry, CHANGELOG retires it under Task 309, and the second is active.

### User Stories
- **As an** adopter's owner **I want** my CwF upgrade task reviewed without hand-writing exclusions **so that** the review covers what I changed, not what upstream shipped.
- **As an** adopter's owner **I want** any file under a CwF tree that the release did not ship, or that differs from it, and every git hook or Claude setting, put in front of a reviewer **so that** a planted or edited file cannot hide inside an upgrade.
- **As the** CwF maintainer **I want** my own `.cwf/` changes reviewed exactly as now **so that** the product is never treated as vendored.

## Non-Functional Requirements
### Performance (NFR1)
- No network access during review: the reference must already be local. No timing budget: classification is local hashing beside git calls the helper already makes.

### Usability (NFR2)
- A fail-closed run (FR7) names the cause and what restores the set-aside (for example, re-running the update).
- Outside the path list itself, the set-aside adds at most three lines to the output.

### Maintainability (NFR3)
- Tests drive classification from fixtures, with no real adopter repository.

### Security (NFR4)
- A path is set aside only when it is a CwF-owned path and its type, mode and content all equal the release commit, or it is a dropped file; any doubt keeps it in review (FR1, FR7).
- The residual (a forged local commit) is stated in the output and the docs, not hidden, and is bounded to CwF-owned paths in installs that predate the task (FR3, FR6, FR11).
- Echoed values are shape-checked (FR4); the keepalive ref's name is fixed and its target is the 40-hex `cwf_sha` (FR9). This task widens no path exclusion.

### Reliability (NFR5)
- Same inputs, same classification: the result depends only on the Baseline Commit, the window's end tree and the release commit, not on the working directory, umask, git filters or line-ending settings.
  - AC: the same fixture classifies identically under umask 0077 and 0022 and with `core.autocrlf` set.

## Constraints
- Perl core modules only.
- Reuse the changeset helper's existing exclusion classes and disclosure records; extend that vocabulary rather than adding a second reporting channel.
- Forward-only: an install gets the behaviour from its upgrade to this release onwards (FR9).
- Committed files name no adopter project.
- The over-cap halt, its routes and the closure gate are unchanged for content that is not set aside.
- Out of scope: the round record gains no fields; a first install gets a full review (FR3).

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: 3+ distinct concerns? Borderline: classification, and the release-commit ref in the laydown. They share one reference and one test fixture.
- [x] **Risk**: High-risk components that need isolation? The trust root; settled by the owner (FR6), bounded by the fixed path set and FR3, with the stronger root in the backlog.
- [ ] **Independence**: Can parts be worked on separately? No.

One signal; no decomposition.

## Acceptance Criteria
- [ ] AC1 (FR1): on a real-layout fixture, every not-upstream case is reviewed and counted; dropped-file deletions are upstream; mismatched, downgrade and stray records behave; a later round re-classifies with no configuration.
- [ ] AC2 (FR2): a clean laydown contributes zero to the cap; non-CwF-owned changes are reviewed; reviewed set and cap count agree on every fixture.
- [ ] AC3 (FR3): byte-identical output in this repository; a record added in the window, or earlier in the task, sets nothing aside.
- [ ] AC4 (FR4): set-aside paths reported exactly; malformed values not echoed.
- [ ] AC5 (FR5): the release and hash records are always reviewed.
- [ ] AC6 (FR6): the crafted-commit residual is printed; its hook and settings files are reviewed.
- [ ] AC7 (FR7): each fail-closed trigger gives a full review and its own cause.
- [ ] AC8 (FR8): a post-round edit to a set-aside path refuses closure.
- [ ] AC9 (FR9): a pre-309 install upgraded by either method keeps the release commit through `git gc --prune=now` and gets the set-aside; one fixed-name ref, surviving the sweep.
- [ ] AC10 (FR10–FR12, NFR5): existing exclusion tests pass; docs updated; backlog state checked; classification is environment-independent.
- [ ] AC11: `prove -rQ t/` passes; a one-off g- check on a real v2.0.308-sized laydown stays under the default cap with no exclusion.

## Review: requirements

Run key: `24850e381df4-1794827429`

### Security Review

**State**: findings

Summary: install record must predate the task, not just the round window, or a record committed in an earlier phase lets later phases set aside source-repo .cwf edits; keepalive ref name and target need shape rules

Report: `implementation-guide/309-feature-review-vendored-cwf-trees-by-manifest-match/plan-reviews/requirements/24850e381df4-1794827429/security.md`

### Best-Practice Review

**State**: findings

Summary: the upstream-file definition does not cover dropped-file deletions that the classification rule calls upstream, and "stray record" is undefined; the release-commit availability requirement also carries an untested audit capability and fixes the ref namespace

Report: `implementation-guide/309-feature-review-vendored-cwf-trees-by-manifest-match/plan-reviews/requirements/24850e381df4-1794827429/best-practice.md`

### Improvements Review

**State**: findings

Summary: the rule that a window with no install record at its start sets nothing aside is stated in two requirements, and only one says the output stays unchanged, so a first install could be read as a fail-closed run that adds output; merge them

Report: `implementation-guide/309-feature-review-vendored-cwf-trees-by-manifest-match/plan-reviews/requirements/24850e381df4-1794827429/improvements.md`

### Robustness Review

**State**: findings

Summary: the upgrade delivering this feature runs the old cwf-manage so may get no release-commit ref or copy fetch; bundle-tree paths differ between release commit and install so path-only matching sets none aside; an install record deleted in the window has no defined outcome

Report: `implementation-guide/309-feature-review-vendored-cwf-trees-by-manifest-match/plan-reviews/requirements/24850e381df4-1794827429/robustness.md`

### Misalignment Review

**State**: no findings

Summary: requirements reuse the existing refs/cwf keepalive namespace outside the per-task sweep and extend the changeset exclusion vocabulary rather than adding a channel; no remaining overlap or convention divergence

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
FR1–FR5 and NFR1–NFR5 met (g-). The two refs, the gate order and the residual (a locally made orphan commit) were settled here and held through f-.

## Lessons Learned
Round 1 security findings reshaped the trust model before any design; requirements that state what is trusted, and why, cost less here than in f-.

## Review: Owner Choice (Re-review)

**State**: re-review

```text
round 84418c408529-1794815711 digest-of-round af55b110b411
digest 93ad197fd469
```
