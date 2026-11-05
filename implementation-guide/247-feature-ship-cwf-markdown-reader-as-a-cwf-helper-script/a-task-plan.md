# Ship cwf-markdown-reader as a CwF helper script - Plan
**Task**: 247 (feature)

## Task Reference
- **Task ID**: internal-247
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/247-ship-cwf-markdown-reader-as-a-cwf-helper-script
- **Baseline Commit**: dc16f555809ce74cc47e3c5509b96f56da9b7a4a
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Ship cwf-markdown-reader as a CwF helper script

**Why (intent):** CwF's own installed artefacts already steer agents at a structured
markdown reader — the tier-2 preference and the `sed`/`grep`/`cat`-on-`.md`
anti-pattern row in `.cwf/docs/skills/cwf-agent-shared-rules.md`, the mirror in
`.cwf/docs/conventions/subagent-tool-selection.md`, and the report-reading
instructions in `cwf-implementation-exec` / `cwf-testing-exec` — but every one of
them hedges with **"when available"**, because the reader they mean is a *user-level*
Claude skill under a maintainer's home directory. CwF does not ship it, so in a fresh
install the preference is unsatisfiable and the fallback is always taken. Shipping a
CwF-owned reader turns "when available" into "available", and is the prerequisite for a
follow-on that
CwF cannot do today: narrowly granting Bash to the Bash-less reviewer subagents via a
per-agent `PreToolUse` allowlist over exactly one read-only script, so those reviewers
can read a large best-practice corpus by section instead of whole-file.

**Explicit request:** "create a task to 'copy' markdown-reader into CwF (so that it's
available to all users of CwF), but obviously we will need to tweak / adjust it for our
purposes. so cwf-markdown-reader and put the script in our helpers dir and use
cwf-markdown-reader as the helper script / etc so that it doesn't conflict (name wise)
with my user installed version."

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] An agent in any CwF-installed project can read a named section, the heading list,
      or the frontmatter of a markdown file without reading the whole file, using a
      capability CwF itself ships — no dependency on any path under a user's home dir.
- [ ] The shipped reader carries a distinct identity from the maintainer's personally
      installed one: both can be present simultaneously with neither shadowing,
      overwriting, nor being confused for the other.
- [ ] Every place CwF currently steers an agent at the user-level reader instead names
      the CwF-shipped one, and a grep of installed artefacts for the user-level path
      returns nothing.
- [ ] The shipped reader satisfies the same integrity and convention gates as every
      other CwF-owned Perl helper: `cwf-manage validate` passes clean (content hash and
      permissions recorded and matching), and the repo's Perl conventions hold.
- [ ] A fresh install of CwF into an empty project yields a working reader — verified by
      invoking it, not by inspecting the installer.

## Original Estimate
**Effort**: 1-2 days
**Complexity**: Medium
**Dependencies**: Source script `~/.claude/skills/markdown-reader/scripts/markdown-reader`
(482 lines, core-only Perl) plus its `SKILL.md` / `reference.md`; CwF's hash+permission
registry (`.cwf/security/script-hashes.json`); `install.sh` wiring; the
`pretooluse-bash-tool-check` hook and `.cwf/docs/tool-check-rules.md`.

## Major Milestones
1. **Vendored and conformant**: the reader exists as a CwF-owned helper, renamed, and
   passes the repo's Perl and integrity conventions.
2. **Registered and installable**: recorded in the integrity registry with correct
   permissions and delivered by a fresh install.
3. **Referenced consistently**: agent rules, tool-check rules, and hook diagnostics all
   point at the CwF-shipped reader rather than a home-directory path.
4. **Verified end-to-end**: exercised from a fresh install and from the rejection path
   the hook drives agents down.

## Risk Assessment
### High Priority Risks
- **Divergence from upstream**: the vendored copy and the maintainer's personal copy
  drift, so behaviour differs depending on which one an agent reaches.
  - **Mitigation**: record provenance (source, size, date) in the design phase and treat
    the vendored copy as a fork from that point — CwF owns it, no sync obligation
    claimed. Decide and state this explicitly rather than leaving it implied.
- **Steering agents at something that is not there**: today every CwF reference hedges
  "when available" and falls back to `Read`. Dropping the hedge because CwF now ships a
  reader is only safe if the reader is genuinely present and runnable in every install —
  otherwise the guidance points at a missing path with no fallback. (A user's own
  `tool-check` rules may additionally *deny* markdown scraping, which removes the
  scraping fallback but never the `Read` tool.)
  - **Mitigation**: treat "reader absent or not runnable" as a first-class case in
    requirements. Whatever guidance replaces "when available" must still name a
    mechanism that works without the reader.

### Medium Priority Risks
- **Integrity-gate breakage**: a new hashed executable is an easy place to get
  permissions or hash recording wrong, and a wrong recording is a persistent false
  signal in `cwf-manage validate`.
  - **Mitigation**: register through the existing documented path for adding a hashed
    script; verify with a clean `validate` run, not by assumption.
- **Naming collision in the agent's mental model**: two similarly named readers with
  slightly different invocation strings invite an agent to call one with the other's
  arguments.
  - **Mitigation**: keep the CwF-shipped command surface behaviourally compatible with
    the source unless there is a stated reason to differ; state any deliberate
    difference where agents will read it.

## Dependencies
- The source script and its docs must remain readable at vendoring time (one-off; after
  copying there is no runtime dependency on the user's home directory).
- CwF's existing helper-registration path: `.cwf/security/script-hashes.json`,
  `cwf-manage validate` / `fix-security`, and `install.sh`.
- The installed artefacts carrying the "when available" hedge:
  `.cwf/docs/skills/cwf-agent-shared-rules.md`,
  `.cwf/docs/conventions/subagent-tool-selection.md`, and the report-reading sections of
  `cwf-implementation-exec` / `cwf-testing-exec`.

## Constraints
- **Perl conventions are binding**: `#!/usr/bin/env perl`, `PERL5OPT=-CDSLA` for UTF-8
  I/O (no `-C` on the shebang), `use utf8;` unconditionally, **core modules only**
  (macOS system-Perl portability). See `docs/conventions/perl.md`.
- **No user-level paths in installed artefacts**: nothing under `.cwf/`, `.claude/`
  skills, or templates may reference a maintainer's home directory.
- **Recorded permissions are an upper bound**: a hashed executable is recorded at its
  minimal working mode and `validate` fails anything more permissive.
- **This repo eats its own dog food**: all changes go through the CwF workflow.
- **No merge to main, no tagging** — human-only actions.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- **Where does the reader live?** The user named "our helpers dir"
  (`.cwf/scripts/command-helpers/`). Is that final, or does a
  markdown-reading capability belong somewhere else in the layout given every other
  helper there is workflow-specific rather than a general-purpose text utility?
- **What is the invocation surface?** Does CwF keep the source's `sections` /
  `section "Title"` / `frontmatter` command set and flags verbatim, or trim to the
  subset CwF's own rules actually direct agents to use?
- **Does the source's runtime UTF-8 block stay?** The source guards on `$LC_ALL`/`LANG`
  and conditionally decodes `@ARGV`; in a CwF-installed project `PERL5OPT=-CDSLA` is
  guaranteed, which may make that block dead code — keep for standalone robustness or
  simplify to CwF's guaranteed environment?
- **Is the source's `SKILL.md` / `reference.md` documentation vendored too, and in what
  form?** CwF documents helpers under `.cwf/docs/`, not as a Claude skill; is there a
  skill surface at all, or helper docs only?
- **Does the "when available" hedge come out?** Every current reference is conditional
  because CwF ships no reader. Once it does, is the guidance unconditional, or does the
  hedge stay for installs where the helper is absent or fails integrity checks?
- **What happens in a project where the reader is missing or fails integrity checks?**
  Hard failure, or documented fallback?
- **Is the third-party `markdown-reader` skill still named at all?** CwF references it
  by skill name today; do those become CwF-helper references, or does CwF name both?
- **Is any behavioural change to the source in scope for this task**, or is the tweaking
  limited to conventions/naming/registration with functional changes deferred?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — **No**, 1-2 days.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — **No**, single maintainer.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — **No**. Two: vendor+register the helper, and retarget the references that name the old path. Both touch the same small file set.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — **No**. A read-only text utility; the integrity registration is routine and gated by `validate`.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition — **No**. Retargeting the references is meaningless until the helper exists; splitting would leave a half-state where the hook names a path that is not there.

**Verdict**: 0 of 5 signals triggered. No decomposition — proceed as a single task.

**Explicitly out of scope** (named so the boundary is visible, not to narrow the goal):
the follow-on reviewer-side work this unblocks — granting Bash to the best-practice
reviewer subagents via a per-agent `PreToolUse` allowlist, rewriting their corpus-read
procedure, and coverage disclosure. That consumes the helper 247 ships; it is a separate
task and should be recorded in `BACKLOG.md`.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Delivered in 2 days against a 1–2 day estimate. Four of five success criteria met: the
helper ships and is invocable from any CwF install with no home-directory dependency
(AC1); it carries a distinct identity from the personal copy with neither shadowing the
other (AC2); every steering site names the CwF-shipped path and a grep for the
user-level path returns nothing (AC3); `cwf-manage validate` passes clean with content
hash and permissions recorded at `0500` (AC4). AC5 — a fresh install verified by
invoking, not inspecting — is met for the helper itself but its agent-facing half (TC-39)
could not be executed from the authoring session, because agent definitions and skills
are session-cached.

All eight open decisions were resolved: helpers dir confirmed; the invocation surface
kept and rationalised onto `Getopt::Long`; the runtime UTF-8 block kept for standalone
robustness; documentation vendored as a new **helper reference doc** class rather than a
skill; the "when available" hedge removed and replaced by an explicit `Read`/`Grep`
fallback that is primary-and-correct for Bash-less agents rather than a degraded mode;
behavioural change ruled **in** scope, which is what allowed the fence defect to be
fixed rather than faithfully reproduced.

The decomposition verdict — 0 of 5 signals, no decomposition — was defensible against
every signal the check has and still produced a changeset that breached the review cap
at both exec phases. AC7's independent code review is therefore **not discharged**. See
`j-retrospective.md`.

## Lessons Learned

- **Naming a risk in planning is what buys an explicit decision in design.** "Divergence
  from upstream" was recorded here as a high-priority risk with the mitigation *decide
  and state this explicitly rather than leaving it implied*. That is the whole reason
  fork-not-mirror exists as a written position, and why maintenance has a non-obligation
  to record instead of a sync process to build.
- **The estimate was accurate and uninformative.** 2 days against 1–2 days says nothing
  about the only thing that went wrong. Elapsed time was never the binding constraint;
  changeset size was, and nothing in this phase asks about it.
- **Open Decisions did its job.** Eight questions named here, eight resolved downstream,
  none silently. The one that mattered most — "is behavioural change in scope?" — would
  have been decided by default and wrongly if it had not been written down as a question.
