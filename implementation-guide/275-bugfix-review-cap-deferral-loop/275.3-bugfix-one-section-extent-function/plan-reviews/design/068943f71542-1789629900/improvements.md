<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 275.3
     Plan revision: 068943f71542dc021362f4b524cd98a2c88631ff   Run key: 068943f71542-1789629900
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- 1, three structural-map adapters where one will do: applied. S4 and S5 delete their local copies and call Core.pm's pair.
- 2, roster pointers at converged sites duplicate the call: applied. Pointers go only at S12, S13 and S15, with b- FR10 reworded to match.
- Considered-not-raised (croak instead of `$why`): the design now does both. List context carries `$why` for the four callers, and scalar context croaks, following the security and best-practice findings. This keeps the `$why` shape and closes the scalar fail-open.

**Improvements review: design plan for 275.3 (`c-design-plan.md`)**

**What I read:** the plan in full, `b-requirements-plan.md` in full, and my own requirements-phase report in full. Its marker names the improvements lens. I did not read `a-task-plan.md`, although it was listed as written, and I did not read the parent's D14 section. The requirements file restates both closely enough for this lens. There was no prior round on this file and no committed change record. I did not open the worktree change record. Of the four source-history artefacts, three were refused for path shape and the fourth (`design.md`) was not needed. None of the missing ones decided a finding.

**How the author handled my last report:** every point was either applied or rejected with a stated reason, so I am not raising any of them again.

**What I checked in the code:**
- `context-inheritance-v2.1:94-153` and `-v2.0:90-152` against `ContextInheritance/Core.pm:40-111`.
- `TaskState.pm:650`, `:2736-2889`.
- The four `anchor_get` call sites.

Most of the design already reuses what exists: `find_field_line` for S6–S8, `fence_map` in the reader, the existing `_refuse`/`_marker` shapes, and the existing incomplete/unusable states for S11. Merging S9 and S10 into one locator also removes a scan. Splitting the module work into three subs is justified by the quadratic concern.

**Findings**

1. **D2, rows S4/S5: two of the three structural-map adapters are unneeded.**
   - **What is wrong:** `extract_headers` and `calculate_boundaries` are identical in Core.pm, in `context-inheritance-v2.1` and in `-v2.0`. I confirmed this by diff; the only difference is a comment. Both scripts already `use lib "$FindBin::Bin/../../lib"`. D2 converges Core.pm and then rewrites the same two subs again, as separate adapters, inside each script. That is three copies of the adapter to maintain and review.
   - **Fix:** converge Core.pm only. Delete the script-local subs and call `CWF::ContextInheritance::Core::extract_headers` and `::calculate_boundaries`. Their names and return shapes are the ones D2 already keeps, so the renderer below them is untouched either way. D9's byte-for-byte structural-map comparison covers the change. D10's in-code pointers and the roster rows for S4 and S5 then collapse to one.
   - **Trade-off:** each script loads one more in-tree module. Neither script has a pinned load set the way the reader does, so nothing else has to change. The b- constraint is only that Core.pm is not deleted, and this keeps it.

2. **D10: in-code roster pointers at converged sites (S3–S8, S11) restate what the call already says.**
   - **What is wrong:** once a site calls `headings`, `heading_extent` or `find_field_line`, that call is the pointer to the one rule. A one-line roster comment beside it is a second record that can drift, spread across up to eight sites. NFR3 asks for pointers at carve-outs, not at converged sites.
   - **Fix:** put pointers only at the sites that do not converge: S12, S13 and S15. After finding 1, S4 and S5 have nothing to point from.
   - **Note:** b- FR10 does say "in-code pointers at converged sites", so this also needs FR10 reworded. It is the owner's call; the roster keeps the full record either way.

**Considered and not raised:** making `anchor_get` croak on a cut-short section instead of adding a list-context `$why`. None of the four callers wraps it in `eval`, so a croak would refuse with fewer caller edits. It loses on two counts:
- `cwf-checkpoint-commit` would die partway through its run rather than warning and returning.
- It would break the `$why` shape that `reviewers_launched_get` and `off_record_evidence_get` already use.

The design's choice is the better trade-off.

```cwf-review
state: findings
summary: the two context-inheritance scripts carry byte-identical copies of Core.pm's heading subs and already load .cwf/lib, so converge Core.pm once and call it rather than rewriting three adapters; roster pointer comments at converged call sites duplicate the call itself and should be kept to carve-outs only
```