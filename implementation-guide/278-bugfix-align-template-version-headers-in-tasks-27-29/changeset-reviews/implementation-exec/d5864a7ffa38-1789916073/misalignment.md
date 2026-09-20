<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 278
     Review anchor: d5864a7ffa38100c3e259ebc551857b377873f53   Run key: d5864a7ffa38-1789916073
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review — task 278, implementation-exec

I read the shared rules, the changeset, the alignment set, and the consumption rule in `.cwf/docs/skills/alignment-review.md`, then checked each alignment entry whose `applies-when` the change actually meets.

### Degradation

The set header reads `sources: 18 entries: 11 dropped: 0 skipped: 0 defects: 1 filtered: 7`, with `defects: central-template-pool (applies-when-truncated)`. I repaired that one rather than reviewing around it: I read `/home/matt/repo/coding-with-files/.cwf/docs/abstractions/central-template-pool.md` directly and recovered the full condition (template edits; which files a task type receives; **or reading/passing on/acting on a task's phase set**), which is the clause the truncation cut and the clause this change actually touches. The seven `filtered:` entries were withheld by the glob pre-filter, which is disclosure rather than fault; I spot-checked the two that looked load-bearing. `perl` is correctly out of scope (its own `Applies-when` is scoped to `.cwf/`, and the changed Perl file is `t/task-reference-template-version.t`). `git-path-output` was withheld, but the shipped form of its rule survives in `shell-hygiene.md`, so the NUL-separation check below was still performable.

### What is aligned

The eighteen header rewrites are pure data edits matching the `- **Template Version**: X.Y` idiom the six already-2.1 files in the same directories carry; no template pool file is touched, so "selection, not specialisation" is not disturbed. On the phase-set clause of `.cwf/docs/abstractions/central-template-pool.md`: retyping tasks 27–29 as v2.1 does change how phase-set consumers read those directories, and `.cwf/docs/glossary.md` § phase stem records that phase *letters* are not stable across formats (v2.0 `f-` is rollout, v2.1 `f-` is implementation-exec). None of the three directories holds an `f-` or `g-` file, so that instability cannot bite here — the `status --workflow` output growth documented in Step 3 is the expected and benign consequence.

Two prior-round misalignment findings are visibly discharged in this diff: no newly authored citation uses the retired `§ "Heading"` form (all new intra-repo references are `inline-backtick × path` or `path:line`, per `docs/conventions/cross-doc-references.md`), and both *gating* git commands now carry `-z` (`git diff --numstat -z`, `git status --porcelain=v1 -z -uall`). Scratch use conforms to `.cwf/docs/conventions/tmp-paths.md` — literal `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/…` leaves created with an all-literal `mkdir -m 0700 -p`, no `$TMPDIR` derivation. `capture-baselines.pl after` is the chmod-and-execute form and `prove -r t/` is bare, both per `.cwf/docs/conventions/shell-hygiene.md`.

### Findings

**1. `warnings_from` is a third verbatim copy where a shared test library already exists** — `.cwf/docs/conventions/standing-requirements.md` (R3 Simple).
The new `sub warnings_from` at `t/task-reference-template-version.t:84-90` is byte-identical to `t/tasklayout.t:43-49` and to `t/workflowfiles-v21.t:23`. `t/lib/CWFTest/Fixtures.pm` is the existing home and already holds non-fixture test utilities (`mode_guard`, `permissions_enforced`, `sealed_disposition`), so the reuse target is not a stretch. The decline is disclosed in the f- file and recorded in `BACKLOG.md:12175`, which is the right shape — but the stated cost is overstated in both places. The new test file's `@INC` additions stop at `.cwf/lib` (`t/task-reference-template-version.t:30`); adding the helper to `Fixtures.pm` and consuming it here costs two lines in this one file and requires **no** change to `t/workflowfiles-v21.t` or `t/tasklayout.t`. "Rewiring two unrelated test files" is the cost of the full de-duplication, not the cost of not adding a third copy.

**2. The changeset-shape verification re-derives anchor-to-worktree diff construction a shipped helper owns, with no recorded decline** — `.cwf/docs/conventions/standing-requirements.md` (R3).
Step 4 in `f-implementation-exec.md` hand-builds `git diff --numstat -z <baseline> -- . ':(exclude)…'` plus an untracked sweep. `.cwf/scripts/command-helpers/security-review-changeset` already owns that construction — `count_production_lines` (`:1742-1746`, the same `diff --numstat <anchor> -- <included> <exclude>` shape), `list_changed_files` (`:1635`), `list_untracked_files` (`:1650`), `doc_pathspec`/`_builtin_review_excludes` for the exclusion pathspecs. The design-round misalignment report raised this same class and the exec step carries no reuse decision either way. A decline is defensible here — the helper is anchored on a Review Anchor and emits a changeset artefact, whereas this check wants a plain numstat against the branch baseline `3baff304` — but that reasoning is nowhere in the file, so the next reader cannot tell a considered decline from an unnoticed duplication.

**3. `capture-baselines.pl`'s `mkdir` carries no mode, and the fix was to route around it** — `.cwf/docs/conventions/tmp-paths.md` § Threat model.
Step 3 edits that script (argv-driven output leaf, `POSIX::_exit` after failed exec) and explicitly notes its `mkdir` "still carries no mode, so it is deliberately not the thing that creates `after/`". `mkdir -m 0700 -p` is the mandatory first-use guard in that convention; the script is a scratch-path writer that does not implement it, and the response was to pre-create the directory externally rather than to add the mode. Advisory: the script is untracked scratch and outside the changeset, so it is not a defect *in* the diff — but a mode-less mkdir left in a scratch writer is a guard that silently does not hold the next time that script runs first.

**4. Minor — one path-emitting git call drops `-z`** — `.cwf/docs/conventions/shell-hygiene.md` § "NUL-separate git path output".
The whole-tree `git status --untracked-files=all` in Step 4 is used to enumerate paths (it yields the count of modified files and "seventeen `??` dotfiles"), without `-z`, while the scoped sibling two lines earlier correctly uses `--porcelain=v1 -z -uall`. Mitigating: it is explicitly framed as an eyeball observation rather than a gate, so nothing parses it downstream.

**5. Minor — two reference-form divergences** — `docs/conventions/cross-doc-references.md`.
In `e-testing-plan.md`, the new line "`b-` FR4 deleted the dedicated per-path diff" names a sibling wf file by phase letter alone; the intra-task row asks for the backticked filename (`b-requirements-plan.md`), and `.cwf/docs/glossary.md` § phase stem is the reason — letters are not stable across formats, the stem is. Weak, since letter shorthand has precedent in `.cwf/docs` prose (`glossary.md:383`, `central-template-pool.md:149`). Separately, `…/task-278/baseline/prove-inverted.out` (e-) and `mkdir -m 0700 -p .../task-278/after` (f-) cite scratch paths through an undefined ellipsis, which the § "Citation precision" rule's "precise locator" intent argues against; the best-practice reviewer flagged the same ellipsis in the implementation-plan round.

None of the five is blocking, and findings 1 and 2 are the ones with real content — both are reuse declines rather than oversights, and both would be fully answered by recording the decision rather than by changing the code.

```cwf-review
state: findings
summary: a warning-capture helper is copied verbatim into a third test file although a shared test library already holds comparable utilities, and the changeset-shape check hand-builds an anchored numstat diff a shipped helper already owns, in neither case recording why reuse was declined
```
