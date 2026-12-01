# Accept flexible task identifiers in helpers - Plan
**Task**: 235 (feature)

## Task Reference
- **Task ID**: internal-235
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/235-accept-flexible-task-identifiers-in-helpers
- **Baseline Commit**: 72f334fd0927676bb6051ffd98e997f3063e7ee4
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Make CWF helper scripts accept a task identifier in any of the natural forms a
caller (human or agent) is likely to supply, instead of only a bare hierarchical
number.

**Why (intent):** The `--task-path` argument is named "path" but its validator
accepts only a bare hierarchical number (`\A\d+(?:\.\d+)*\z`) — it is even
documented internally as "Hierarchical task number". Agents read "path" and pass
a directory slug or the git-branch-name form, which is rejected. sibling project E holds **129**
memories containing `Invalid task-path format` and **107** containing `Task path
must be hierarchical numbers` — a recurring, self-inflicted failure class caused
by the name/validator mismatch. Meeting callers where they already are removes the
error class.

**Explicit request (verbatim deliverables):**
- Implement "Accept either — a bare task-num or a real task directory/path,
  normalising internally".
- Add a `--task-num` flag as well.
- Both `--task-num` and `--task-path` should accept `{task-num}`, `{task-path}`,
  or `"{task-num}-{task-path}"` — i.e. even the same string as the git branch name.
- This match should always require an **exact** match of `{task-num}` and/or
  `{task-path}`.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] A caller supplying a bare task-num, a task directory slug, or the combined
      `{task-num}-{task-path}` branch-name form resolves to the correct task across
      the in-scope helper surface (or gets a clear error).
- [ ] The identifier can be supplied under either the task-num or the task-path
      argument name, with identical resolution behaviour.
- [ ] Resolution succeeds only on an **exact** match of task-num and/or slug against
      an existing task; non-exact, partial, or ambiguous input is rejected — no
      fuzzy or prefix matching.
- [ ] Every input that resolved before (bare hierarchical numbers, incl. subtask
      forms like `1.2`) still resolves unchanged (backward compatible).
- [ ] Malformed or injection-shaped identifiers remain rejected and are never
      echoed back — the current validator's safety property is preserved.
- [ ] A sample of the <sibling project E>-observed failing inputs (path/branch-name form for a real
      task) resolves successfully rather than erroring.

## Original Estimate
**Effort**: 1-2 days
**Complexity**: Medium
**Dependencies**: existing `context-manager hierarchy` resolver (task-num → directory)

## Major Milestones
1. **Requirements fixed**: in-scope helper set, both-args-supplied behaviour, and
   exact-match/ambiguity rules agreed.
2. **Shared resolver designed**: one normalisation point that maps any accepted form
   to the canonical task-num while preserving the no-echo safety property.
3. **Helpers migrated + docs/skill help updated**: all in-scope helpers route through
   the resolver; "path == number" wording corrected.
4. **Verified**: backward-compat, new forms, ambiguity rejection, and injection
   rejection all covered by tests; sample output smoke-tested for stale wording.

## Risk Assessment
### High Priority Risks
- **Security — widened input surface**: moving from strict `\d+(\.\d+)*` to also
  accepting slugs/branch-name forms enlarges the accepted character set (hyphens,
  letters) and introduces path-resolution. Risk of injection or directory traversal
  if resolution shells out or builds paths from raw input.
  - **Mitigation**: resolve by **exact match against enumerated on-disk task
    directories**, never by constructing a path from raw input; keep the no-echo
    rule for rejected input; centralise so the guarantee lives in one place.
- **Broad blast radius**: the numeric validator is duplicated across ~15 helpers.
  Inconsistent edits cause divergent per-helper behaviour.
  - **Mitigation**: introduce a single shared resolver and migrate helpers to it,
    rather than editing each regex in place.

### Medium Priority Risks
- **Backward-compatibility regression**: existing skills/scripts pass bare numbers.
  - **Mitigation**: additive acceptance; regression test the numeric form first.
- **Ambiguity**: a slug with leading digits, or `{num}-{slug}` parsing, could match
  more than one task.
  - **Mitigation**: exact-match rule + defined precedence; reject on ambiguity.
- **Doc/skill drift**: 30+ skills and docs say "hierarchical number".
  - **Mitigation**: update help text/docs and smoke-test a generated artefact for
    stale wording (per the rebrand lesson).

## Dependencies
- `context-manager hierarchy` (existing num → directory resolution) — reuse rather
  than reimplement.
- On-disk task-directory enumeration under `implementation-guide/`.

## Constraints
- Perl core-only, POSIX, existing conventions (`perl.md`, `git-path-output.md`,
  `shell-hygiene.md`).
- Any change to a hashed script requires a same-commit hash/permission refresh
  (`hash-updates.md`).
- The no-echo security property of the current validator must be preserved.

## Open Decisions
- Which helpers are in scope — all that currently accept `--task-path`, or a defined
  subset? (requirements)
- When both `--task-num` and `--task-path` are supplied on one invocation, is that an
  error, or must-they-agree? (requirements)
- Should the slug/branch form support nested subtask identifiers (e.g. `48.1-slug`)?
  (requirements)
- Does resolution live in a new shared module/function, or a shared sourced snippet?
  (design)
- How is `{task-num}-{task-path}` split unambiguously from a slug that itself begins
  with digits? (design)
- How is the no-echo / injection-safety guarantee preserved once letters and hyphens
  are accepted? (design/security)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? No — focused helper-layer change.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes — shared resolver, helper migration,
      security-property preservation, docs/skill updates.
- [ ] **Risk**: high-risk components needing isolation? Security is high-risk but is
      intrinsic to the resolver, not separable from it.
- [ ] **Independence**: separable parts? Partially (resolver vs docs), but cohesive
      around one capability.

**Assessment**: one signal (Complexity) fires; the concerns are cohesive around a
single capability and share the resolver, so a single task is appropriate. Not
recommending decomposition — surfaced here for the owner's review.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Scope held: one shared resolver in `CWF::TaskPath` plus migration of the direct-resolver helper set. The single decomposition signal (Complexity) did not warrant subtasks — the concerns stayed cohesive around the resolver. Estimate (1–2 days) in band. The version-router trampoline family was deferred to a backlog follow-up.

## Lessons Learned
The "one normalisation point, migrate helpers to it" mitigation for the broad-blast-radius risk held exactly as planned. The high-priority widened-input-surface risk was retired by the enumerate-and-`eq` design named in the risk table.
