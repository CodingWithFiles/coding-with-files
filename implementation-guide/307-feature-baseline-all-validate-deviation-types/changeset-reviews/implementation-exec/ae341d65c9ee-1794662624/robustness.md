<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 307
     Window start: ae341d65c9ee01e76352473deb34339a63923c25   Run key: ae341d65c9ee-1794662624
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — OD2/P6: same fix as security-1 (`_escape` walks components, `..` past a missing directory is lexical); `nodir/../…` test added.

Robustness review: Task 307 implementation-exec changeset, round 2

Inputs: I read the whole changeset at /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-307/security-review-changeset-implementation-exec.out. I also read the prior round's robustness report, /home/matt/repo/coding-with-files/implementation-guide/307-feature-baseline-all-validate-deviation-types/changeset-reviews/implementation-exec/11a1f45a2a26-1794661434/robustness.md. Its marker names the robustness lens, so it is the right input. To check the diff's assumptions I read:
- `CWF::Common::path_contained`, which resolves both sides with `Cwd::abs_path`
- `CWF::Validate::SectionRefs::_resolve` and its helpers
- `PhaseSetHistory::check` and `load_approvals` (approvals state is one of ok, none or unreadable, filled in at check() line 159)
- `CWF::CommittedStore` (its states)
- cwf-manage `_validate_tree` (the lookup and naming traps) and `_reader_gate`
- the `File::Basename` import in security-review-changeset

## Round-1 findings: fixed

- **robustness-1 (wrong "every warning is shown" line):** fixed. After a lookup fault, `$pb_partial` short-circuits every later `$is_covered` call to uncovered and prints stderr once. The run now says "applied only in part", which is true. A naming fault leaves coverage alone and claims nothing about it. Both new traps pass a broken tree on through `rethrow_if_broken`, as the `report()` trap does.
- **robustness-2 (refusal with no reason):** fixed. `$gate->{why}` reaches `_gaps`, and for every unverified case that string is defined and is a single line.
- **robustness-3 (unreadable approvals file):** fixed. `unreadable` is the only failing state `CommittedStore::load` can return, so the `eq 'unreadable'` test is complete. `_complete` then treats `approved` entries as not stale, and `source_gaps` makes the update refuse.

## Other changes: hold up

- **`record_for` / `_adapt`:**
  - Every rejection ends in undef, so the row is uncovered and prints. That covers: an unknown kind, an outside citation, a P6 unscanned reason, a non-scalar `why`, and a Config file that does not match `config_path()`.
  - `_retired` returns false for an undeclared kind, and `%TEST_RETIRED` can only take coverage away.
- **`rows_of` dying on an unknown kind:** this fails safe in both callers. In validate, `report()` is trapped, so the baseline is not applied and everything prints. In the update, it refuses. `records()` never passes an `unscanned-*` kind, and nothing else calls `rows_of`.
- **`_link_contained`:** the rewrite is equivalent to the old code, because `path_contained` itself calls `abs_path`.
- **Review floor:** the `basename` change is equivalent, and `File::Basename` is imported (line 168).

## Findings

1. **A `../` escape that runs past a missing directory is still classed `absent`.** Location: `CWF::Validate::SectionRefs::_ancestor_contained` (changeset lines 386–396), called from `_resolve` (lines 368–372).
   - The function strips path components until `-e` holds. But the kernel resolves `..` one component at a time, so it cannot get past a component that does not exist.
   - Take a target like `missing-dir/../../x.md`. Every ancestor below `$git_root` fails `-e`, so the walk stops at `$git_root`, which is contained. The citation is classed `absent`, and so it can be baselined, even though lexically it points outside the repository.
   - That contradicts the new comment ("Lexical `..` is resolved by abs_path on that ancestor"), and it is narrower than what the test name claims ("a ../ escape … is outside").
   - It fails safe, because the class is re-derived on every run. If `missing-dir` is later created, the path either finds an outside file (`path_contained` false) or an outside ancestor, so it flips to `outside` and prints. That makes this low severity: the stated rule has a gap, but a target it can actually reach outside is never hidden.
   - Fix options:
     - Collapse `seg/..` pairs on the joined string before the ancestor walk, and class the citation `outside` if the result leaves `$git_root`.
     - Or class any unresolved target that contains a `..` segment after a missing component as `outside`. That direction only ever prints more.
   - Either way, add a `missing/../../x.md` case to the new test in `t/validate-section-refs.t`.

```cwf-review
state: findings
findings: 1
summary: round-1 robustness fixes hold; one residual gap: a citation escaping through ../ past a directory that does not exist is still classed absent and baselinable, though re-classification each run means a reachable outside target is never hidden
```