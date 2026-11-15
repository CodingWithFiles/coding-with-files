<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 308
     Window start: bcbdd4156173f97762225589522004dc4a30f3a6   Run key: bcbdd4156173-1794685123
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — the dispatcher exit-66 refusal lives once, in `t/inheritance-task-id.t` TC-2 (both dispatchers, existing fixture and runners); `t/versionrouter.t` keeps only the never-`v2.0` case and the empty-argv test.
- improvements-2: applied — the stray bullet is deleted; "only where they describe the v2.0 route" moves into the BACKLOG and `central-template-pool.md` bullets.

Improvements review: implementation plan, Task 308 (4th round, re-plan for the kept VersionRouter)

**Prior context.** I read a-task-plan.md, b-requirements-plan.md and c-design-plan.md (c- in part: D5's router bullets, lines 139–174, plus a grep of the router mentions; the rest structurally). No previous report for this lens was supplied: the caller says the previous round had no findings for it. The changeset at /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-308/security-review-changeset-implementation-plan.out contains only the c-, d- and e- plan files and no code, so there were no other paths to apply a changeset rubric to. I treated the plan-source history artefacts as optional and did not read them. The router question was settled against the live source instead: /home/matt/repo/coding-with-files/.cwf/lib/CWF/VersionRouter.pm, /home/matt/repo/coding-with-files/t/versionrouter.t, /home/matt/repo/coding-with-files/t/inheritance-task-id.t and the two dispatchers.

**What I checked.** The router change is already as small as it can be. One pattern narrows (line 37, to `eq '2.1'`), comments and POD are rewritten, `route_to_version` and the two dispatchers (the only callers, confirmed by grep) stay unchanged, and the refusal comes from the existing `resolve_num_first` raise site. After the narrowing, `detect_version` always returns `v2.1`. One could argue it should simply return a constant. But the owner kept the router on purpose (c- D5) as the place where a future format's route gets added. Keeping a one-line conditional costs nothing and matches that decision, so I don't count it as a finding. The rest of the plan is unchanged from the round where this lens found nothing, and I found no new surplus in it. Two small points remain.

## Findings

1. **The dispatcher refusal is tested twice.** Step 1 and Supporting Changes add a subprocess case to `t/versionrouter.t`: "a named v2.0 task through each dispatcher exits 66". The same Tests list also converts `t/inheritance-task-id.t` TC-2 into a refusal assertion, because it "drove a named v2.0 task". TC-2 (line 79) already runs `context-manager inheritance` as a subprocess against a v2.0 fixture, and the file already has a `workflow-manager status` runner (`st`, line 63). So after both changes, exit 66 through the dispatchers is asserted in two files with two v2.0 fixtures. Fix: give it one home. Convert TC-2 to the exit-66 assertion for both dispatchers, reusing its existing fixture and runners, and limit the `t/versionrouter.t` addition to the "never returns `v2.0`" case plus the unchanged empty-argv test. Trade-off: putting all router behaviour in the router's own test file is a reasonable layout, but the duplicate means two fixtures to keep in step and two places to update when the refusal message changes (R3).

2. **The Supporting Changes section has a stray restatement.** The final bullet (lines 170–172, "`CWF::VersionRouter` is kept … rewritten only where they describe the v2.0 route") repeats the Primary Changes VersionRouter entry (lines 102–110). It also partly contradicts the BACKLOG bullet just above it (lines 166–168, "rewrite or retire the three items"). Fix: delete the stray bullet. Add its one new qualifier, "only where they describe the v2.0 route", to the BACKLOG bullet and to the `central-template-pool.md` mention in the Docs bullet. That leaves one place that says how the three `detect_version` BACKLOG items are handled (R2).

```cwf-review
state: findings
findings: 2
summary: the kept version router is changed minimally, but the dispatcher exit-66 refusal is planned in both the router test and the converted inheritance test, and a stray bullet restates the router decision and blurs how the backlog items are handled
```