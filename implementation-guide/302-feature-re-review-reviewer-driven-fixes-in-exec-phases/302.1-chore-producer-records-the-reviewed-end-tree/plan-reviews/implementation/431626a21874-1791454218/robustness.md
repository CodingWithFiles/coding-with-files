<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 302.1
     Plan revision: 431626a2187492395b026dc06985ed25cec6bcc3   Run key: 431626a21874-1791454218
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Owner chose re-review (round 5) for this round's fixes.

- 1 Ignored on-disk path aborts the add: applied via improvements 1 — no explicit tracked-path list reaches `add`; verified `git rm --cached` + `.gitignore` exits 0 and the path is a deletion in E. TC-1.4 case added.
- 2 Exclusion globs miss staged-then-reverted paths: moot — under bare `add -u` E holds no index-only content.
- 3 "One direct call" inaccurate: applied — both direct calls carry the prefix.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.1-chore-producer-records-the-reviewed-end-tree/d-implementation-plan.md` (implementation, round 4).

All five round-3 robustness items are now in the plan:
- the add set drops paths in neither the index nor the worktree;
- membership in the configured set is the only filter test, so a driver named `set` is caught;
- index-only paths are appended after `write-tree`;
- the helper `chdir`s to `--show-toplevel` first;
- the stub detail in Step 5 is fixed.

I checked the plan against `.cwf/scripts/command-helpers/security-review-changeset`: the private index (L403–438), the dirty probe and `add -N` (L460–479), the rules and floor (L563–608), `derived_stub_rules` and `rule_matches` (L1182–1231), and `list_changed_files` and `list_untracked_files` (L1632–1660).

**Findings**

1. **An ignored file that is in the worktree but not in the index aborts the helper** (Files to Modify, Order bullet: "minus paths in neither the private index nor the worktree"). The new filter keeps any `@changed` path that passes `lstat`. Take `git rm --cached secret.env` followed by adding the file to `.gitignore`, the usual way to untrack a file committed by mistake:
   - `git diff --name-only <anchor>` still lists the path, as a deletion against the anchor.
   - The file is still on disk, so `lstat` passes.
   - `git add -- ':(top,literal)secret.env'` then refuses with "paths are ignored by one of your .gitignore files" and exits 1. `capture_git` turns that into exit 1 for the helper.
   - The path differs from the anchor for the rest of the task, so every exec review fails closed until the anchor moves past it.
   - It would also stage a secret into E if `-f` were ever added "to fix" this.
   - Not run here: the no-file-creation rule stopped me building a scratch repo. To confirm: `git rm --cached f; echo f >.gitignore; git add -- ':(top,literal)f'`. The exit code is the claim to check; the reader would be authorising that command.
   - **Fix:** make the add set `(@changed paths present in the private index) ∪ @untracked`, and drop the `lstat` test. A `@changed` path missing from the index is a deletion relative to the anchor, so E is already correct without it. A non-ignored worktree file outside the index is already in `@untracked` (`ls-files --others --exclude-standard`). This is simpler than the current rule and cannot hand `add` an ignored path.
   - **Test:** add a TC-1.4 case for `git rm --cached` plus `.gitignore`: no exit, the path is absent from E, and it is counted as a deletion.

2. **Minor: an index-only change that matches an exclusion glob stays in E and in the body** (Order: "rules (`rule_matches` unchanged …)" together with "index-only paths … appended"). `rule_matches` (L1227) diffs the anchor against the **worktree**. Take a path matched by a declared glob whose change was staged and then reverted in the worktree:
   - The glob does not match it, so it is not reset.
   - E keeps its staged content.
   - The new append step adds it to `@included`.
   - The body no longer applies `@body_specs`, so the excluded content is reviewed, and the rule's disclosed count misses it.

   This errs toward supplying, so it is not a safety defect, but the disclosure no longer describes E. **Fix:** rules now run after the add, so `rule_matches` can diff the anchor against the private index (`diff --cached --name-only -z <anchor> -- :(top,glob)…`). Its match set is then exactly what E holds before the reset. This also removes one worktree stat refresh.

3. **Minor (accuracy): the hooks bullet says there is "the one direct `CWF::Common::capture_git` call"**, meaning the new `git config` call. There is already one at L1616 (`merge-base`). `merge-base` writes neither the index nor refs, so no hook can fire and there is no exposure. But the claim that "no call site can lose it by omission" is only true if the code comment counts both direct calls. Either give L1616 the prefix too, or word the claim as "every index- or ref-writing call".

The rest holds up:
- the `:(top,literal)` add/reset specs, and bare paths for `check-attr`;
- resolved stub rules are always present untracked paths, so the reset always matches;
- the stale marker on a pre-boundary exit 1 is safe;
- a failed keepalive only adds a note;
- TC-1.5 runs only in the synthetic-repo harness;
- the error codes of the `config --get-regexp` branch;
- an over-long argument list fails closed.

```cwf-review
state: findings
summary: the new add-set filter keeps a path that exists on disk but is untracked and gitignored (git rm --cached then ignored), so git add refuses it and every exec review exits 1 for the rest of the task — add only index-present changed paths plus the untracked list; also glob exclusions miss staged-then-reverted paths now carried into the end tree
```