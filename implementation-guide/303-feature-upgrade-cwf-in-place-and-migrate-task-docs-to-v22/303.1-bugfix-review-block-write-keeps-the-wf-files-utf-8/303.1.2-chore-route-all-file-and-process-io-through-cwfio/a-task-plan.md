# Route all file and process IO through CWF::IO - Plan
**Task**: 303.1.2 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.2-route-all-file-and-process-io-through-cwfio
- **Baseline Commit**: 60ece2483f656ab0a889fedecdfe9b6426eb77f4
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Route all file and process IO through CWF::IO.

**Why (intent):** CwF reads and writes text in many places, each choosing its own
encoding (or none), and relies on `PERL5OPT=-CDSLA` to make the result come out right.
Where that guess is wrong, text is double-encoded or mangled, as 303.1.1's defect showed.
The owner's rule: "use one consistent method of reading / writing files so that we do
encoding/decoding once and do it correctly". 303.1's c- designs that method (`CWF::IO`);
this subtask builds it and moves every call site onto it.
**Explicit request:** "create the 303.1.2 subtask"; the scope is 303.1 d- Step 2:
"`CWF::IO` and every call site (D16 steps 1, 3–5, 6a)".

## Success Criteria
- [ ] Non-ASCII text round-trips byte-identically through every read and write mode, in
      a script and in a module, with `PERL5OPT=-CDSLA`, with it unset, and under
      `LC_ALL=C` (303.1 AC2); the same holds on STDIN, STDOUT/STDERR and `@ARGV` (AC3)
- [ ] Git output, repository paths and task paths holding non-ASCII (and one filename
      that is not valid UTF-8) come back as the same characters or bytes (AC4, AC4a); a
      changeset over a non-UTF-8 file keeps that file's diff byte-for-byte (AC5b)
- [ ] An invalid sequence in a file CwF rewrites is refused, naming the file, before any
      write; a failed multi-file write reports which files were written (AC5, AC5a); a
      gating hook fed invalid UTF-8 on any channel still denies (AC6)
- [ ] Every converted site keeps its existing protections, each with a test, and existing
      sealed records and disposition digests still verify (AC8); 303.1.1's AC1 still
      passes
- [ ] None of the original IO helpers that 303.1 d- lists for deletion remains, except
      `check_perl5opt`, which loses its last caller here and is deleted in 303.1.3;
      `prove -rQ t/` and `cwf-manage validate` pass

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.25 h · b Requirements: 0.5 h · c Design: n/a · d Implementation plan: 1 h
- e Testing plan: 0.5 h · f Implementation: 23 h · g Testing: 1.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.25 h · **Total**: 27 h
**Complexity**: High (every IO site in `.cwf/lib`, 61 scripts, the hooks, the spawn
sites and `t/`; mechanical per site, but many hashed files)
**Dependencies**: 303.1's c- (D1–D16, A1–A10), `site-inventory.md` and d- Step 2;
303.1.1 merged

## Major Milestones
1. **Module**: `CWF::IO`, registered and tested
2. **Library**: library, JSON, capture and display sites converted, with the old helpers
   deleted as their last callers go
3. **Scripts and hooks**: `init_script` in every script, the gating hooks, `pod_usage`,
   and every spawn site
4. **Tests**: `t/` on Fixtures' byte helpers or `CWF::IO`; the local helper subs gone

## Risk Assessment
### High Priority Risks
- **The f- changeset is far over the 1000-line review cap**: the round halts and no
  reviewer runs.
  - **Mitigation**: owner decision (a-): one task with area-grouped commits, not a split.
    At the halt the owner picks the route (review, waive, defer).
- **A converted site loses a protection** (symlink refusal, `fchmod`, fail-closed die),
  silently weakening a gate.
  - **Mitigation**: each protection has a test in the commit that converts its site
    (303.1 d- rules, AC8).

### Medium Priority Risks
- **Read failure reasons change** (`symlink`, `not-regular` where today both are
  `unreadable`): a caller that branches on the reason changes behaviour.
  - **Mitigation**: every caller listed in 303.1 d- is checked to branch only on
    `absent`; `CommittedStore`'s message is reworded.
- **A hashed file changes without its hash**: `validate` fails.
  - **Mitigation**: hashes refreshed in the commit that changes the file.

## Dependencies
- 303.1 c- interface design and `site-inventory.md` (§1–§9)

## Constraints
- Core Perl only; every commit green.
- No original helper survives 303.1.2; within it a helper and its replacement may
  coexist until the commit that converts the helper's last caller.
- Out of scope (303.1.3): docs, `check_perl5opt` deletion, the `PERL5OPT` install, the
  `io_boundary` and `no_shell_spawn` checks.

## Open Decisions
None open — the mechanism is settled in 303.1 c- and d- Step 2, and the owner chose one
task over a split (a-); the review route at the over-cap halt is the owner's at f-.

## Decomposition Check
- [x] **Time**: Will this take >1 week? Likely: 27 h
- [ ] **People**: Does this need >2 people working on different parts? No
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: module, call sites,
      spawns, tests
- [ ] **Risk**: Are there high-risk components that need isolation? No: each protection
      is tested where it is converted
- [x] **Independence**: Can parts be worked on separately? Partly, after the module

Three signals. Owner decision (a-): no split; area-grouped green commits instead.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All success criteria met; see j-retrospective.md. 4.3 active hours against 27 estimated.

## Lessons Learned
A sweep this size should be split at planning so each changeset fits the review cap.
