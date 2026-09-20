<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 278
     Review anchor: d5864a7ffa38100c3e259ebc551857b377873f53   Run key: d5864a7ffa38-1789916073
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

I reviewed the changeset against what already exists in the repo. Here is what I checked and concluded.

## What the diff actually adds

Stripping the 17 empty `new file` entries at the head (the sandbox's null-routed repo-root dotfiles — `.bashrc`, `.gitconfig`, `.mcp.json` and friends; not authored by this task), the real change is: eighteen one-line `Template Version: 2.0 → 2.1` edits, one `d-implementation-plan.md` line, a rewritten `e-testing-plan.md` TC-3/TC-4 pair, the `f-implementation-exec.md` record, and `+51/-13` in `/home/matt/repo/coding-with-files/t/task-reference-template-version.t`. The eighteen header edits are irreducible data — nothing to reuse there. The test amendment is the only new code, so that is where I looked hardest.

## Finding 1 — `warnings_from` is copied into a third private home, and the stated cost of avoiding that is overstated

The test adds a file-local `sub warnings_from` (`/home/matt/repo/coding-with-files/t/task-reference-template-version.t:84-90`). Its body is byte-for-byte the same four lines as the two that already exist:

- `/home/matt/repo/coding-with-files/t/tasklayout.t:43-49`
- `/home/matt/repo/coding-with-files/t/workflowfiles-v21.t:23-29`

That is the third occurrence — the Rule-of-Three threshold, reached exactly by this diff. The shared home already exists: `/home/matt/repo/coding-with-files/t/lib/CWFTest/Fixtures.pm` is `Exporter`-based with an `@EXPORT_OK` list at `:25-28`, and it is **not** registered in `.cwf/security/script-hashes.json` (I grepped it for `CWFTest`/`t/lib` — no matches), so adding an export costs no hash update and no permission clamp.

The deferral rationale in the diff (`f-implementation-exec.md`, Deferral Check: lifting "would rewire two unrelated test files and widen a header-only changeset") argues against a *convergence* of all three copies, not against the minimal move. The minimal move is: add `warnings_from` to `CWFTest::Fixtures`' `@EXPORT_OK`, and import it in the new test. That touches two files and rewires zero unrelated ones — `tasklayout.t` and `workflowfiles-v21.t` keep their private copies untouched until someone chooses to converge them.

The rationale is weakest against the file the copy was taken from. `t/workflowfiles-v21.t:11-13` already reads `use lib "$FindBin::Bin/lib";` and `use CWFTest::Fixtures qw(create_templates_tree);` — so the file whose `warnings_from` was copied is *already* wired to the shared module and still keeps a private duplicate beside its own import. That is the precedent this diff extended, not the obstacle it describes. The new test would need the same two lines it does not currently have (`use lib "$FindBin::Bin/lib"` is absent; see `:22-33`), matching the pattern used by `t/task-state.t:28,37`, `t/markdownparser.t:12,18`, `t/phase-set-consumers.t:42-43` and a dozen others.

This is an `R3` finding, and it is advisory: the backlog entry is a legitimate disposition. What I would correct is the reason recorded for it, since it describes a larger change than the one available.

## Finding 2 — the same rationale prose is authored three times in one changeset

Two explanations are each written out in full in three places in this diff:

1. The plan-count asymmetry (`3 * 3 + 2 * 4 = 17`, "no multiplier of `@CASES` expresses it") appears in `e-testing-plan.md` (the added `done_testing;` bullet), in the test's own comment at `t/task-reference-template-version.t:113-115`, and again in `f-implementation-exec.md` Step 1.
2. The "copy, not a call — `t/workflowfiles-v21.t:23` is a file-scoped sub, neither exported nor in `t/lib/CWFTest/`" note appears in the test comment at `:79-82` and is restated near-verbatim in `f-` Step 1.

The code comment earns its place: it sits next to the `done_testing;` it justifies. The plan bullet earns its place: it is the prescription the executor followed. The `f-` restatement is an echo of both, and a naming reference would carry the same information. `R2`/`R4`. Small, but it is three homes that can now drift, created in a single commit — and one of them (the `warnings_from` note in the test header) becomes wrong the moment finding 1 is acted on.

## What I checked and found no fault with

- **Reusing a shipped helper for the tree-wide diff.** The design and implementation plan-phase reviewers both flagged that the changeset-extent check "re-derives anchor-to-worktree diff construction that a shipped helper already owns". I looked: the candidate is `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset`, whose `list_changed_files` (`:1635-1641`) and `list_untracked_files` (`:1650-1663`) are private subs inside a CLI, not library functions, and its output shape is a review changeset with its own exclusion and cap machinery — not a `--numstat`. Invoking it to answer "is this 19 entries against `3baff304`" would be the larger construction, not the smaller one. Step 4's direct `git diff --numstat -z` is the right call here, and I would not carry that plan-phase finding forward into exec.
- **Fixture construction.** S7 builds each case with `make_path` plus a single `a-plan.md`; `CWFTest::Fixtures::create_task_dir` (`:152-179`) writes a full v2.1 file set with a fixed body, so it cannot produce the v2.0-set-with-custom-header shape S7 needs. Not a missed reuse.
- **The fourth `@CASES` column.** Derivable in principle from the third (`defined $want ? 5 : 0`), and the comment at `:41-45` argues explicitly against deriving it — a stated, reasoned decision to keep two independent records rather than a duplication to collapse. Correct as written.
- **Duplication removed by this diff, which is worth crediting.** TC-4's dedicated per-path `TaskPath.pm` diff was deleted and folded into TC-3's tree-wide check, replacing two commands with one that covers strictly more. And Step 3 parameterised `capture-baselines.pl` on its output leaf rather than retyping eleven invocations — reuse of the pre-edit capture path, which is what makes the baseline/after comparison meaningful.
- **`f-` Step Results reproducing the manifest table and diff hunks.** I considered flagging this as recoverable-from-artefacts, and rejected it: the captures live in a disposable scratch directory, so the wf file is the only durable record.

One observation, not a finding against this task: 17 of the 39 files the changeset put in scope are the sandbox dotfiles, so roughly 44% of the reviewed diff is noise a reviewer must recognise and skip. `list_untracked_files` has a `-f || -l` guard written for exactly this class (`:1654-1662`), but these bind mounts present as empty regular files, so the guard admits them by its own rule. That is a changeset-helper matter, not something this diff should carry.

```cwf-review
state: findings
summary: a warning-capture test helper is copied into a third private location when the shared test-helper module it belongs in is already imported by the file it was copied from, and two rationale paragraphs are each authored in three places in one commit
```