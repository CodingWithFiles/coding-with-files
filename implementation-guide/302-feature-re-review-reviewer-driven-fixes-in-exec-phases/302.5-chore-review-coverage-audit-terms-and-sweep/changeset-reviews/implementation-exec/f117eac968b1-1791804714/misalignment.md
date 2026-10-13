<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 302.5
     Review anchor: f117eac968b1e74421691f0e49aa4dee2d5e1f4c   Run key: f117eac968b1-1791804714
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied [new code; same finding as security-1] — the manual delete now lists `%(objectname) %(refname)` under `refs/cwf/`, keeps only `refs/cwf/<task-re>(\.[1-9][0-9]*)*/` (the sweep's scope), and deletes with the old value; run against hand-made refs it keeps `302.backup`, `302.x/k`, `302.05/k`, `3020/k` and deletes the nested `302.5/a/b` and a symref without its branch.
- misalignment-2: applied [new code] — the two new section references use the link form (`#101-create-checkpoints-branch`, `#the-changeset-context-block`).
- misalignment-3: applied in part [new code] — the local `commit_all` is gone (imports the Fixtures one); the shared round writer and git shim span files outside this task: backlog `gWK8XfgOA6XZzHTTzb2vYQ`.
- misalignment-4: applied [new code] — `ROUND_TERMINAL` constant; the four comparisons and `round_shape` use it.

**Misalignment review: Task 302.5 implementation-exec changeset**

I read the whole changeset (2538 lines) and the alignment set.

**Degradation in the alignment set.** The header shows `defects: 1`: the `central-template-pool` entry has `applies-when-truncated`. I read the full field from `.cwf/docs/abstractions/central-template-pool.md`. It covers anything that "reads, passes on or acts on a task's phase set", so I checked `sweep_refs` against it (below). No entries were dropped. One entry, `wf-phase`, was filtered out by its glob.

**Checked and aligned with conventions:**
- **`hash-updates.md`:** all nine edited hash-recorded files have their sha256 refreshed in the same change, and no recorded modes change.
- **`central-template-pool.md`:** `sweep_refs` finds the `j-` file through `CWF::TaskLayout::compare`, which is the one owner of the phase set. An undetermined set gives an empty `present` list, so the sweep declines rather than treating it as finished.
- **Reuse in the production code:**
  - `ref_in_task` is built on the existing anchored `validate()`, as the plan-phase misalignment finding asked.
  - `round_shape` puts three hand-rolled tallies onto the shared `%REVIEW_TERMINAL` set. Renaming `none` to `evidence-free` removes a clash with `ROUND_NONE`, which already means something different.
  - The new code reuses `capture_git`, `git_failed`, `printable` and `nonterminal_children` (now with a base directory), and `owner_round_record` is shared through `_flags_owed_round` rather than copied.
- **`docs/conventions/perl.md`:** satisfied: `capture_git` everywhere new, no new backticks, core modules only.
- **`git-path-output.md`:** does not apply. `for-each-ref` emits ref names, which cannot contain a newline, not file paths.
- **`worktree-process.md`:** the raw `git worktree add` calls are in throwaway test repos, which matches existing tests. Not a finding.
- **Glossary:** the new terms are indexed, `keepalive ref` is added as an alias, and the "not yet built" notice is removed along with its inbound links.

**Findings**

1. **The manual delete command in the docs states the ref scope a second time, and its scope is wider than the code's.** `ref_in_task` in `.cwf/lib/CWF/TaskPath.pm` calls itself "the one statement of that scope". The "What this exposes" paragraph in `.cwf/docs/skills/security-review.md` (changeset lines 380–389) restates it as the patterns `refs/cwf/<task>/` and `'refs/cwf/<task>.*/*'`. Git matches these patterns with fnmatch, so `refs/cwf/302.x/k`, `refs/cwf/302.05/k` and `refs/cwf/302.backup/x` all match. `t/taskpath.t` asserts that `ref_in_task` refuses `302.x/k` and `302.05/…`. The doc says the command "mirrors the sweep's protections" but only mentions the narrower side (refs nested under a subtask). It also leaves out the old-value guard that `sweep_refs` passes to `update-ref`. Either state the wider match and the missing guard, or narrow the command. The pairing is kept in step only by hand: a comment in `sweep_refs` asks for the two to be checked together.

2. **New cross-references use the retired `§` form.** `docs/conventions/cross-doc-references.md` says to "Author new references in the link form". The diff adds `§` references in two places:
   - the glossary's new `cwfref` "See" line (`security-review.md` § "The changeset context block" ("What this exposes") and `retrospective-extras.md` § 10.1);
   - `security-review.md` ("`retrospective-extras.md` § 10.1").
   
   `§ 10.1` is a bare section number, not even the quoted-heading form. The glossary already uses the link form for a skills-doc reference (`[The **Reviewers launched** roster](skills/security-review.md#…)`, glossary line 541). Use `[…](skills/retrospective-extras.md#101-create-checkpoints-branch)` and the link form for the security-review reference too.

3. **New test helpers duplicate existing ones.**
   - `t/checkpoints-branch-manager.t` defines its own `sub commit_all`, although `CWFTest::Fixtures` already exports `commit_all` (`t/lib/CWFTest/Fixtures.pm:584`). The Fixtures version adds fixed dates and `--allow-empty` and returns the commit sha.
   - The "fake `git` first on `PATH`" wrapper is written twice in this changeset (`failing_git`, and inline in the `t/status-aggregator-walker.t` keepalive subtest). A third copy already exists at `t/security-review-changeset.t:3930`.
   - A compose-round-and-write-it helper now exists in four test files: `put_round` in the walker test, `t/security-review-changeset.t` and `t/cwf-record-code-review-disposition.t`, plus `rewrite_round` in `t/closure-gate.t`.
   
   The wrapper and the round writer have passed the rule of three, so they are candidates for `CWFTest::Fixtures`. Advisory and low priority, since per-file test helpers are common in this repo.

4. **Minor: `round_shape` mixes constants and a string literal.** It returns `ROUND_PARTIAL` and `ROUND_EVIDENCE_FREE` as constants but `'terminal'` as a literal. Callers compare against the literal `'terminal'` at four sites (`TaskState.pm` around lines 1779, 2776, 2816 and 3024). A `ROUND_TERMINAL` constant next to the others would keep the shape values in one place. The POD's reason for not reusing `ROUND_COMPLETE` stands, and this is about naming only.

```cwf-review
state: findings
summary: the manual ref-delete command in security-review.md matches refs like 302.x/k and 302.05/k that the code's ref_in_task refuses, yet the doc says it mirrors the sweep; new cross-references use the retired section-sign form; new tests duplicate commit_all and other fixture helpers
```