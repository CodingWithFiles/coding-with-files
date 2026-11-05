# Install and upgrade release blockers - Plan
**Task**: 292 (bugfix)

## Task Reference
- **Tracker ID**: internal-292
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/292-install-and-upgrade-release-blockers
- **Baseline Commit**: 74e7fe2028346b6cd4d7c6c199d86be2fdd16b62
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Clear the install/upgrade defects a user meets on first contact with a release, so the
next release does not ship a brown-paper-bag install or upgrade.

**Why (intent):** a release is imminent. Install and upgrade are the first thing every
new or upgrading user runs; a defect there is seen by everyone, and several of these
leave the user's tree dirty, failing CwF's own `validate`, or told to turn the sandbox
off — the reflex CwF tells people not to reach for.

**Explicit request:** fix the six install/upgrade items from the pre-release triage,
verifying each against current code first and retiring any that are stale:
1. BACKLOG "R5" (Task 219 group) — upgrade leaves `.cwf/version` staged-deleted and
   untracked; the sandbox-off requirement is undocumented.
2. "Decide whether fresh install.bash should clamp perms to the recorded ceiling" — a
   fresh install fails its own `cwf-manage validate` (~42 permission violations).
3. "Embedded-block first-insert treated as conflict when CLAUDE.md lacks preamble
   markers" — false conflict forcing `CWF_UPGRADE_RESOLVE=new`.
4. "cwf-claude-settings-merge fails under the Bash-tool sandbox (EBUSY …)".
5. "template-copier reads snake_case directory_structure.base_path" — non-default base
   path ignored.
6. "Two helpers are pinned to template version 2.0 and wrong for every v2.1 task".

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

### Verification against current code (baseline `74e7fe20`)
None of the six is stale; one is narrower than its entry says.

| # | Still live? | Evidence |
|---|---|---|
| 1 | Yes | `scripts/install.bash:209` clears `.cwf/` from the index; `:333` rewrites `.cwf/version` unstaged; the source tree does not track it. Sandbox-off still undocumented in `INSTALL.md`. |
| 2 | Yes | `install_read_tree`/`install_copy` leave umask-derived modes; `post_install` never clamps. |
| 3 | Yes, narrower | `cwf-apply-artefacts:741` already inserts silently when there is **no installed-manifest entry**. The false conflict is the other branch (`:730-737`): an installed entry exists but the container has no block, so `''` ≠ recorded sha and it prompts. |
| 4 | Yes | `cwf-claude-settings-merge:703` → `atomic_write_text` rename onto the bind-mounted path. |
| 5 | Yes | `template-copier-v2.1:286` reads `{directory_structure}{base_path}`; the key is `directory-structure.base-path`, which `CWF::Versioning::base_path_checked` already reads. |
| 6 | Yes | `context-manager.d/version:30-31` pins `2.0` (exit 3 on every v2.1 file); `validate-migration.sh:46` requires `2.0`. `context-manager version` is still referenced by `cwf-extract` SKILL.md:44. |

## Success Criteria
- [ ] After an upgrade, `git status` shows no deleted-and-untracked `.cwf/version`; the
      upgrade's staged result is consistent with what it wrote.
- [ ] A fresh install (both methods) passes `cwf-manage validate` with no permission
      violations — or, if the owner declines the clamp, the documented expectation says
      exactly what the user must run and why.
- [ ] Upgrading an install whose `CLAUDE.md` has no CwF block completes without
      demanding `CWF_UPGRADE_RESOLVE`, and never overwrites user-authored text.
- [ ] Under the Bash-tool sandbox, the settings merge either succeeds or fails with a
      message naming the sandbox as the cause and the exact remedy; ordinary-case
      atomicity is not weakened. The install docs state any sandbox requirement that
      remains.
- [ ] A project with a non-default task base path gets new tasks created under it.
- [ ] No shipped helper reports a v2.1 task as out of date or failing migration.
- [ ] Each of the six BACKLOG entries is closed (or narrowed to its remaining residue) in
      BACKLOG.md; `prove -r t/` and `cwf-manage validate` are green.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 0.75 h · c Design: 1 h · d Implementation plan: 0.75 h
- e Testing plan: 0.5 h · f Implementation: 3 h · g Testing: 1.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 8.5 h
**Complexity**: Medium (six small fixes; the install/upgrade test harness is the cost)
**Dependencies**: existing install tests (`t/install-bash-*.t`), `cwf-apply-artefacts`
tests, `CWF::Versioning::base_path_checked`, `CWF::ArtefactHelpers::atomic_write_text`.

## Major Milestones
1. **Decisions settled**: the open decisions below resolved in b/c.
2. **Install path fixed**: items 1, 2, 4 (install.bash + settings merge) with tests.
3. **Upgrade + helpers fixed**: items 3, 5, 6 with tests.
4. **Docs + BACKLOG**: INSTALL.md sandbox/upgrade notes; six entries closed.

## Risk Assessment
### High Priority Risks
- **Install changes break the curl|bash bootstrap path**, which is hard to exercise from
  inside the repo.
  - **Mitigation**: extend the existing `t/install-bash-*.t` harness (local-source
    installs into temp repos) for both methods; no change without a test there.
- **EBUSY fallback weakens settings.json atomicity** — a truncated settings.json is a
  broken session.
  - **Mitigation**: any non-atomic path needs a durability argument in design, or take
    the detect-and-explain option the entry itself calls smallest.

### Medium Priority Risks
- **Auto-inserting the preamble re-adds a block the user deliberately removed.**
  - **Mitigation**: design decides the policy explicitly (OD3); never touch text outside
    the markers.
- **Install→`cwf-manage` coupling at bootstrap** adds a failure surface (item 2).
  - **Mitigation**: OD2 weighs it; a clamp failure must be loud, not silent.
- **Deleting helpers still referenced** (item 6: `cwf-extract` uses `context-manager
  version`).
  - **Mitigation**: grep all references and check `.cwf/docs/dead-code-audit.md` first.

## Dependencies
- No external dependencies. Builds on Tasks 155/161/185/219/268 install work.

## Constraints
- Perl core modules only; POSIX tools; macOS system-Perl portability.
- Hash-tracked files edited here refresh their `script-hashes.json` entry in-diff.
- Never weaken a security signal to make install quieter (no blanket permission
  raises, no silencing of sha256 checks).

## Open Decisions
- **OD1 (item 1)**: should an upgrade *stage* the rewritten `.cwf/version`, or should the
  file stop being tracked (ignored / not under the cleared prefix)? Which matches
  "install stages, user commits"?
- **OD2 (item 2)**: should `install.bash` clamp permissions to the recorded ceiling
  itself (and via which tool, given the bootstrap coupling), or should the fresh-install
  expectation be documented instead?
- **OD3 (item 3)**: when the installed manifest records a block but the container has
  none, is that "first insert" (insert silently) or "user removed it" (respect, or
  prompt)? Does the source repo adopt the preamble markers itself (dog-fooding note)?
- **OD4 (item 4)**: fallback in-place write, detect-and-explain, or write through a
  non-mountpoint path?
- **OD5 (item 6)**: derive the expected template version from the pool, or retire one or
  both helpers as dead code (and what replaces `cwf-extract`'s use)?

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No (~8.5 h).
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes — six independent defects.
- [ ] **Risk**: high-risk components needing isolation? No — each is small and tested.
- [x] **Independence**: parts separable? Yes.

Two signals trigger. Recommendation: **keep one task** — the owner scoped it as one
release batch, each fix is small, and items 1, 2 and 4 share `install.bash` and its test
harness, so subtasks would mostly add ceremony. Raised for the owner at plan review.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All six items were live (one narrower than its entry); all fixed and their BACKLOG
entries closed. Every success criterion met: suite 3048 tests PASS, validate OK.
3.0 active hours against 8.5 estimated.

## Lessons Learned
The pre-plan verification table (each entry checked against code at the baseline)
paid off: it found item 3 narrower than written before any design was spent on it.
