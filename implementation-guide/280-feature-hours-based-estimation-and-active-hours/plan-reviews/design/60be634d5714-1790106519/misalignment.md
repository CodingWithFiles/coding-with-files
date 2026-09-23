<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 280
     Plan revision: 60be634d571450c0a507055becc02538475f1d8c   Run key: 60be634d5714-1790106519
     Over cap: n/a
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 Stem-to-letter with no named primitive: applied — `TaskLayout::index_of` + `WorkflowFiles::phase_letter_of`; the subject format's three readers named.
- 2 Third git-worktree parser: applied differently — robustness finding 2 replaced worktree listing with encoded-root prefix discovery, so no parser is added.

Misalignment review: design plan for Task 280

Predecessor: the requirements-phase misalignment report (its marker names this lens) raised two findings, and the design applies both. D-D gives the harness encoding its own mapping and says why `scratch_parent` is not reused, and the Component Overview adds an "Active hours" glossary entry that the templates and guidance point to. Alignment set: 18 entries, 0 dropped, 1 defect (the `central-template-pool` applies-when text is truncated, so I checked it by its summary). Source history: 1 of 8 in-scope paths was supplied (the design step doc). The other seven were refused on path shape. My checks below went to the tree directly, so I relied on none of the missing histories.

What I checked and found aligned:
- The reused primitives exist as named: `CWF::TaskPath::parse_branch` (handles `280.1`), `validate`, `resolve_num`, `TaskLayout::resolve`/`clamp_name`, `TaskState::status_get`/`status_is_terminal`, and `Common::path_contained`/`capture_git`.
- The pure-lib-plus-wiring-helper split follows existing precedent.
- `opendir`/`readdir` and core-only modules follow `docs/conventions/perl.md`, and `-z` on the worktree listing follows `docs/conventions/git-path-output.md`.
- `git worktree list` is read-only, so `.cwf/docs/conventions/worktree-process.md` P1–P3 are not engaged.
- Of the files touched, only the glossary is recorded in `script-hashes.json`, and the design re-hashes it. The new `.pm` and helper registrations follow `.cwf/docs/conventions/hash-updates.md`.
- The template edits land in the single pool copy (`.cwf/docs/abstractions/central-template-pool.md`).

Findings:

1. **D-C maps checkpoint-subject stems to letters with no named primitive, where one already exists.** The plan says only "Stem to letter through the task's phase set from `CWF::TaskLayout::resolve`". The subject is produced at `.cwf/scripts/command-helpers/cwf-checkpoint-commit:128-129` as `phase_stem_of(basename)` with `-` changed to space. The inverse lookup already exists as `CWF::TaskLayout::index_of($layout, $stem)` (`.cwf/lib/CWF/TaskLayout.pm:293`). It also accepts a full name, and each result's letter comes from `CWF::WorkflowFiles::phase_letter_of`. `.cwf/lib/CWF/WorkflowFiles.pm:142-145` records that five call sites once hand-rolled this inverse and were consolidated. Without a named function, the implementation plan is likely to write a sixth. Fix: specify that the stem is taken as the captured subject group with spaces changed back to hyphens, then looked up with `index_of` (`{unknown}` is counted as `unknown_stems`), and that the letter comes from `phase_letter_of`. Also say that this subject format is now read at a third site: it is written by `cwf-checkpoint-commit:130` and already matched by `.cwf/scripts/command-helpers/task-workflow.d/delete:223`. A change to the format must then update all three.

2. **This would be the third hand-written `git worktree list` parser (a parallel implementation).** One already exists at `.cwf/scripts/command-helpers/task-workflow.d/delete:143-150` (porcelain, no `-z`) and another at `.cwf/lib/CWF/TaskContextInference.pm:314` (a backtick call). D-D adds a third, which meets the Rule of Three. Fix: either add a small `CWF::Common` worktree-path lister (`-z`, through `capture_git`) and have the new helper use it, or state in the design that it is deliberately a local copy and give the reason. Migrating the two existing callers can go to the backlog. Whether to do that is the owner's decision; this review does not decide it.

Nothing else diverges from project conventions or abstractions.

```cwf-review
state: findings
summary: checkpoint-subject stem-to-letter mapping names no primitive although TaskLayout::index_of and WorkflowFiles::phase_letter_of already do it, inviting a sixth hand-rolled inverse; worktree-path listing would be a third hand-written git worktree parser with no shared helper or stated reason
```