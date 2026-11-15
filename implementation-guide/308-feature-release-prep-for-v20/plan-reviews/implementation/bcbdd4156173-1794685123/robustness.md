<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 308
     Window start: bcbdd4156173f97762225589522004dc4a30f3a6   Run key: bcbdd4156173-1794685123
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — Step 1 reaches the pattern by locally overriding the imported `resolve_num_first` to return a `format => '2.0'` record, asserts `v2.1`, and confirms the test fails unnarrowed; the in-process subtest ~66–88 is on the floor list. Past the round limit: f-/g- review the fix.

I reviewed the implementation plan at /home/matt/repo/coding-with-files/implementation-guide/308-feature-release-prep-for-v20/d-implementation-plan.md for robustness. It has one finding.

**What I checked**
- **Earlier reports.** Both preserved reports are marked robustness.
  - Last round's three findings are still applied. The set-status call goes before the closure gate and only runs on phase-file directories, with a byte-identical test. `record-phase-sets` now skips v2.0 tasks and has a sweep re-grep. Step 3 now has the mismatched-header cases.
  - The design-phase findings are also carried. The routable set narrows to `2.1`, both in the Files list and in the Code Changes sample. The list of direct `resolve_num` callers is now open-ended, with a Step 2 re-grep. The router and its test are no longer planned for deletion.
- **Changeset.** It holds only plan files (c-, d-, e-). With no code in it, the changeset rubric had nothing to apply to.
- **Code read:**
  - `.cwf/lib/CWF/VersionRouter.pm` (whole) and `WorkflowFiles::layout_version_of`.
  - Both dispatchers (`workflow-manager.d/status`, `context-manager.d/inheritance`).
  - `t/versionrouter.t` lines 60–269.
  - `git grep` for every router reference outside the task docs.

**What holds up**
- The two dispatchers are the router's only callers, and neither wraps `detect_version` in an `eval`. A named v2.0 task therefore reaches an untrapped refusal inside `resolve_num_first` and exits 66 before any exec.
- A v2.2 task still maps to layout `2.1`, so narrowing the pattern costs nothing.
- The empty-argv exec test stays unchanged.

## Findings

1. **The "router never returns `v2.0`" test cannot fail as planned, so the narrowed pattern ships with no test.**
   - **Where**: Step 1, the VersionRouter bullet, and the `t/versionrouter.t` entry under Tests.
   - **What is wrong**: under this plan, `resolve_num_first` raises on any `'2.0'` record before `detect_version` reaches line 37. A real v2.0 fixture therefore never gets to the pattern. Any test built on fixtures passes against the old `/\A2\.[01]\z/` just as well as against `eq '2.1'`. The narrowing is defence in depth for a missed refusal, and that is exactly the case a fixture cannot produce.
   - **Fix**: state in Step 1 how the test reaches the pattern. Inside the test, locally override the imported `CWF::VersionRouter::resolve_num_first` so it returns a record with `format => '2.0'`. Then assert that `detect_version` returns `v2.1`. Confirm the test fails against the unnarrowed pattern.
   - **Related, minor**: the explicit removal list for `t/versionrouter.t` names comments ~63–65 but not the subtest beneath them (~66–88). That subtest calls `detect_version('1')` in-process on a v2.0 fixture and asserts `v2.0` (~83, ~86). Step 1's grep will catch it, and the test process would exit 66 loudly anyway. Add it to the floor list so f- does not find it by breakage.

```cwf-review
state: findings
findings: 1
summary: the planned test that the version router never returns v2.0 can only use fixtures that are refused before the routing pattern runs, so it passes with or without the narrowing and leaves the defence-in-depth change untested
```