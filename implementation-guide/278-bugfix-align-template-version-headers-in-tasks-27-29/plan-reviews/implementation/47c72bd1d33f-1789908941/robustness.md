<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 278
     Plan revision: 47c72bd1d33f5d48de410b9e8aa382971e8b6df3   Run key: 47c72bd1d33f-1789908941
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

All six applied. Findings 1 and 2 were the ones that mattered.

**Finding 1** — step 13's `git diff -- .cwf/lib/CWF/TaskPath.pm` was the bare form whose
trap this task's own FR3 names in terms, and which the neighbouring step 16 already
avoided. AC4's "asserted, not assumed" would have rested on the single check in the plan
that cannot fail, and blind to a staged edit as well. Now `git diff 3baff304 -- …`.

**Finding 2** — step 18's whole-tree `git status --untracked-files=all` was unsatisfiable
as written: the `f-` phase legitimately creates `f-implementation-exec.md`,
`g-testing-exec.md` and the plan-review records, so "no new file this task created" fails
on the task's own artefacts and collapses into a judgement call. Scoped to the three
directories, where it is both checkable and what FR3 means. A whole-tree `git status`
still runs before each commit, with unexpected entries reported rather than staged.

**Finding 3** — the stop condition is promoted out of step 5 into a standing rule
covering every comparison from step 8 onward, and the exit-status test is redefined as
"differs from the manifest value". The 1 → 3 case you name is the realistic one and the
old wording ("non-zero where baseline was zero") would have missed it, since
`task-context-inference` already exits 1.

**Finding 4** — the whole-tree scope of a single `hierarchy` invocation is now stated in
step 12 along with its consequence: two of the three stderr checks are confirmatory
rather than independent, and a warning naming a directory outside 27/28/29 is new
information to report. The design recorded this; the implementation plan, which is what
the executor works from, had dropped it.

**Finding 5** — step 4 now specifies what the collected list contains: five elements, the
first built from the per-case `$dir` because it interpolates `$full_path`, and the note
that the fifth warn ends `\n\n` so a split-on-newline construction yields six. The
handler stays `local` to the iteration so it cannot leak into S8. The improvements lens
independently argued against pinning all five lines as exact text, so the assertion is
length plus identifying line rather than the whole block.

**Finding 6** — both `2.0`-pinned helpers are now named in step 15 with FR2's guard
attached, so an executor who runs one mid-verification does not read its complaint as a
regression this change caused.

Verified the plan's concrete claims by measurement before assessing them.

## What I checked

Read the plan, the design-round robustness report and its author response, and the worktree diff (the whole file is new this round — the template stub was replaced). Then measured against the repository: the eighteen target files and their header counts, the seven S7 fixtures in `t/task-reference-template-version.t:33-55`, `detect_format`'s warn block at `.cwf/lib/CWF/TaskPath.pm:645-652`, a live `context-manager hierarchy 27` run, the captured baseline manifest, and a fresh `cwf-manage validate`.

Confirmed sound, so not re-raised: 18 files carry exactly one anchored `2.0` header (5/8/5 across 27/28/29), 6 already read `2.1`, so step 11's **24** and **0** are right; the unanchored `Template Version.*2\.0` count in those three directories is also exactly 18, so step 11's anchored check does discharge FR1's unanchored acceptance wording. S7's predicate is correct — the fixture dir holds only `a-plan.md`, so `file_version` is `2.0` and cases 1, 2 and 5 mismatch while 3, 4, 6, 7 do not. Baselines are complete per `manifest.txt` (both status forms, three `hierarchy` runs, `task-context-inference` at exit 1, `validate`), which closes the design round's finding 2. `cwf-manage validate` stdout is still byte-identical at 914 bytes after this phase's own writes, so AC6 is not hostage to the task's own artefacts. Step 13's diff-form reasoning is right.

## Findings

**1. Step 12 uses the bare `git diff` form the requirements explicitly forbid.** FR3's acceptance names the trap in terms — a bare diff "is empty after the checkpoint commit and would pass trivially at exactly the point it should be binding" — and step 13 honours it. Step 12's `git diff -- .cwf/lib/CWF/TaskPath.pm` is that same bare form, and it is additionally blind to a *staged* change. AC4's "unmodified, asserted not assumed" therefore rests on the one check in the plan that cannot fail. Use `git diff 3baff304 -- .cwf/lib/CWF/TaskPath.pm`, which holds either side of the commit and catches a staged edit.

**2. Step 15's pass condition is unscoped and unsatisfiable as written.** `git status --untracked-files=all` covers the whole tree, and the `f-` phase legitimately creates new files — `f-implementation-exec.md`, later `g-testing-exec.md`, and the plan-review records. "No new file this task created" fails on the task's own workflow artefacts, so the executor is left with "anything unexpected is reported to the owner", which is a judgement call rather than a criterion. Scope it: `git status --untracked-files=all -- <the three directory paths>`, where "no added file" is both checkable and what FR3 means.

**3. The stop-condition response is attached to Step 5 only.** FR5's trigger set (empty or malformed output, a non-zero exit where the baseline exited zero, a phase reported absent that exists on disk) is equally reachable at steps 9 and 10, but step 19 sits inside Step 5 and the AC5 line maps it to steps 16/18/19. Two consequences: an empty `hierarchy` stdout at step 9 would read as "stderr empty, pass" rather than as a stop; and because `task-context-inference` exits **1** at baseline, the rule says nothing about an exit that *changes* while staying non-zero (1 → 3 is the realistic case, since `context-manager.d/version` exits 3 on a `2.1` header). Promote step 19 to a standing rule covering every comparison from step 9 onward, and define the exit-status test as "differs from the manifest value", not "non-zero where baseline was zero".

**4. Step 9's "stderr empty" is a tree-wide assertion presented as a per-task one.** Measured now: `context-manager hierarchy 27` emits mismatch blocks for 27, **28 and 29** — 18 stderr lines from a single invocation. The three are currently the only mismatching directories, so empty stderr is achievable, but the check is hostage to every other task directory. The design records this after last round's finding 4; the implementation plan, which is what the executor works from, drops it. Add the sentence: stderr-empty is whole-tree, and a warning naming a directory other than 27/28/29 is new information to report, not this change breaking something.

**5. Step 3's "assert the whole collected list" under-specifies what the list contains.** `detect_format` issues five `warn` calls, so five array elements — but the first interpolates `$full_path`, so the expectation has to be built from the per-case `$dir` rather than written as a literal, and the fifth ends `\n\n`, so a split-on-newline construction yields six, not five. The collecting handler must also stay `local` to the loop iteration or it leaks into the S8 subtest below it. Say so in step 2/3; otherwise the instruction becomes three rounds of trial and error at exec, against a test whose whole point is precision.

**6. AC2's "the two `2.0`-pinned helpers excluded by name" maps to steps 9 and 10, which name neither.** `context-manager.d/version` and `validate-migration.sh` do not appear anywhere in this file, nor does FR2's warning that their output for 27–29 changes from silent to complaining and "must not be 'fixed' here by reverting a header". That guard exists only in `b-`/`c-`. Add both names and the one-line expectation to step 10, so the executor who runs one of them mid-verification does not treat the complaint as a regression this change caused.

```cwf-review
state: findings
summary: the detector-unmodified check uses a bare diff that goes empty once anything is staged or committed, the untracked-file check is unscoped and trips on the task's own workflow artefacts, and the blocking stop-condition response is attached to only one of the four verification steps that can trigger it
```