<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 260
     Plan revision: afa11629cd489c549c646dbcfe81af2109b24601   Run key: afa11629cd48
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- F1, the `%WORKFLOW_FILES` edit is retroactive and D6's no-retrofit does not contain it:
  **applied**, and this is the most valuable finding of the run. Verified independently —
  `expected_files` is keyed by type alone, `SubtaskGate` terminality condition 1 is
  completeness, and `_blocking_phases:173-176` pushes `missing` for an absent expected
  file, so a *finished* legacy subtask of an affected type becomes permanently
  non-terminal and its parent is refused `f g h i j` with `exit 3`, with the only remedy
  being the retrofit D6 forbids. Your framing that D6 governs the files and not the
  expectation is what the plan was missing.
  Both halves are now in: a Findings paragraph enumerating the retroactive scope by
  consumer (fail-closed, fail-wide, unaffected), and a D6 disposition carrying the
  degradation rule you named — a missing `b-` is non-blocking in a `bugfix`/`chore`/`hotfix`
  directory that holds **no** `b-` at all and is otherwise terminal, while a partially
  written `b-` still blocks. This adds `CWF::SubtaskGate.pm` to the change set and takes
  the recorded-file count from eight to nine (`script-hashes.json:205`).
  One correction to the magnitude, not the finding: the blast radius **in this repo is
  zero** — `git ls-files 'implementation-guide/*/*/a-task-plan.md'` returns nothing, so
  there are no subtask directories at all, and v2.0 tasks route to the unedited `V20.pm`.
  The "157 directories" figure counts top-level tasks, which `SubtaskGate` never gates.
  The exposure is entirely in installed projects, which is enough to require the rule.
  Your point that the plan understates `cwf-checkpoint-commit` as "only a comment" is
  taken and recorded: its behaviour changes for legacy directories even though its code
  does not.
- F2, two existing tests assert the inverse and are unnamed: **applied** — misalignment
  and best-practice found the same pair independently. `t/workflowfiles-v21.t` (inverted,
  not deleted) and `t/checkpoint-anchor.t` TC1 (retargeted at a type that still has a
  phase gap) are both in the Component Overview with their intended new assertions, and
  Validation now pins the expected-red set at exactly three, naming a fourth red as a
  defect rather than something to absorb. `t/plan-mechanical-check.t:248` is recorded as
  stale-but-passing. The implementation plan already carried all of this; `c-` did not,
  which is the desync worth fixing.
- F3, `**Template Version**` is a routed format version, not a template revision counter:
  **applied** — improvements F1 reached the same conclusion by a different route, and it
  is the largest design change in this revision. Verified: `TaskPath::detect_format:416-436`
  treats the header as authoritative and `VersionRouter::route_to_version:21-42` splices
  the value into `exec(...)` and dies when no such script exists. D5's second bound is now
  the presence of the `## Standing Requirements` heading, the whole bump-and-bound
  paragraph is gone, and the reasoning for the rejection — including your point that a
  hazard silent because of glob ordering is worse than one that fires — is recorded so it
  is not re-proposed. What the heading gate gives up (deletion vs pre-change file) is
  stated, and it is the case D5's own trade-off paragraph had already declined to rely on.
- F4, `hotfix` gains a phase with no named fast path: **put back to the owner, not
  decided here.** Improvements raised the same point independently, which is why it is
  recorded as an OPEN item under D2 rather than folded in: D2's shape is a recorded owner
  decision and the alternative — `Skipped` as a documented task-type pattern, block
  resident but not authored against — is weaker on the goal even though it is better on
  latency. The mechanism you named is written down in full, including that
  `status_is_terminal` already treats `Skipped` as terminal so it costs nothing
  downstream, so the decision is cheap to take either way.
- Your minor rider — a b-file reworded during a *later* phase is never re-checked, so the
  rewording claim holds only for rewording done before the b-phase review: correct, and
  the D5 trade-off paragraph is now bounded by the OPEN deterministic-detection item,
  which is where that gap would be closed if it earns its cost.


I read the plan, the shared rules, and verified its load-bearing claims against `V21.pm`, the template symlink sets, `TaskState`, `SubtaskGate`, `cwf-checkpoint-commit`, `security-review-changeset`, `status-aggregator-v2.1`, `TaskPath::detect_format`, `VersionRouter`, and the test suite. Confirmed sound: the two-sources-of-truth claim (D2), the `status --workflow` validation item genuinely discriminating (`status-aggregator-v2.1:94-105` intersects the V21 list with existence, so a symlink-only change would not list the file), and the step sets in D2 matching the current symlink dirs (`hotfix` correctly has no `c-`).

Four findings.

## 1. The `%WORKFLOW_FILES` edit is retroactive, and D6's "no retrofit" does not contain it

`%WORKFLOW_FILES` is keyed by task type alone, and `CWF::TaskState::expected_files` (`.cwf/lib/CWF/TaskState.pm:308-314`) selects v2.1 by probing for `f-implementation-exec.md`. So the moment `V21.pm` gains `b-requirements-plan.md` for `bugfix`/`chore`/`hotfix`, **every already-existing v2.1 task of those types is retroactively expected to hold a file it does not have** — 157 such directories in this repo, and in an installed project every historical task of those types. D6 says existing directories are not rewritten; that governs the files, not the expectation, and the plan's only stated consequence is task 260's percent dip.

What actually changes, by consumer:

- **Fail-closed, and the one that matters — `CWF::SubtaskGate`.** Terminality condition 1 is "every workflow file its task type expects is present" (`.cwf/lib/CWF/SubtaskGate.pm:49-64`), and `_blocking_phases` (`:163-183`) pushes `[ $file_name, 'missing' ]` for an absent expected file. A *finished* legacy `bugfix`/`chore`/`hotfix` child becomes permanently non-terminal, so its parent is refused entry to `f g h i j` (`%GATED_PHASES`, `:69`) with `exit 3`. D6 forbids the only remedy. There is no degradation path and no override; the parent is stuck until someone hand-creates a b-file, which is exactly the retrofit D6 rules out.
- **Fail-wide, but undisclosed.** `cwf-checkpoint-commit`'s `next_wf_file` (`:243-275`) will resolve `b-` as the successor to `a-` in a legacy in-flight task, `phase_files` finds zero, and it warns `expected 1 wf file for phase 'b', found 0` and records no anchor. `security-review-changeset`'s `resolve_wf_step_file` (`:781-791`) will return a `b-` path that does not exist, dropping to the `no-wf-step-file` fallback. Both supply more rather than less, so they are tolerable — but the plan states it touches `cwf-checkpoint-commit` "only to correct a comment", which understates it.
- **Not affected, so do not spend effort here**: completeness percentages. Both `_get_all_statuses` (`TaskState.pm:933-938`) and `list_v21` skip files that do not exist, so `state_done` and `status --workflow` are unchanged for legacy directories.

**Do**: state the retroactive scope explicitly as a decision, and pick a degradation rule for the fail-closed case. The cheapest is to make absence non-blocking for a directory whose `b-` was never expected — e.g. `SubtaskGate` treating a missing `b-requirements-plan.md` in a `bugfix`/`chore`/`hotfix` dir as non-blocking when the dir predates the change (the same `**Template Version**`-style discriminator D5 already wants, or simply "no `b-` on disk and every other expected file terminal"). Whatever is chosen, D6 needs to say that the no-retrofit position has a cost borne by parents of legacy subtasks, rather than being cost-free.

## 2. Two existing tests assert the inverse of D2 and are not named anywhere in the plan

D2 says the existing rubric test "is the right kind of control and it is already built — nothing here should duplicate it", and the Component Overview lists only `t/task-type-inference-rubric.t` and `t/lib/CWFTest/Fixtures.pm`. Two further tests will go red:

- `t/workflowfiles-v21.t:40-45` — subtest `get_workflow_files() - bugfix omits b-requirements-plan.md`, asserting `bugfix has no b-requirements-plan.md`. Direct contradiction; the subtest must be inverted, not deleted.
- `t/checkpoint-anchor.t:799-811` — TC1 seeds the fixture *from* `get_workflow_files($type)` (`:764-770`), so after the change it will create `b-requirements-plan.md` itself and then assert `ok(!-e "$task_dir/b-requirements-plan.md", 'no b- file is created for a bugfix')`. Its premise comment at `:802` ("`bugfix` has no b-") also becomes false, and the test needs a type that still lacks a phase to keep testing what it is for.

Also stale as a premise though it may still pass: `t/plan-mechanical-check.t:248` ("chore has no b-").

**Do**: add these to the Component Overview file list. The Validation `prove -r t/` item is correct but is not a substitute for knowing which files must change — the implementation plan will otherwise meet them as surprises and be tempted to "fix the test" rather than restate the intent.

## 3. D5's version discriminator is not free — `**Template Version**` is a routed format version, not a template revision counter

D5 asserts "The version field already exists in every wf file header and is parsed by `CWF::WorkflowFiles.pm:104`, so the discriminator is free." It is not, and the plan never states the bumped value.

That field is the *file-format* version and it is dispatched on. `CWF::TaskPath::detect_format` (`.cwf/lib/CWF/TaskPath.pm:416-466`) takes the first `**Template Version**` it finds across the directory's `*.md`, treats the header as authoritative, and returns it. `CWF::VersionRouter::detect_version` feeds that straight into `route_to_version`, which does `exec("$script_dir/$base_name-$version")` and `die`s if no such script exists (`.cwf/lib/CWF/VersionRouter.pm:21-42`). A b-template stamped `2.2` — or `2.1.1`, the regex `[0-9.]+` accepts it — is a value for which no `status-aggregator-v2.2` / `template-copier-v2.2` exists, and it will also trip the `WARNING: Version mismatch` block at `:456-462` against the file-based detection that still says `2.1`.

Today this is masked only by glob ordering: `a-task-plan.md` sorts first and still says `2.1`, so `detect_format` usually never reads the b-file's header. A hazard that is silent because of alphabetical ordering is worse than one that fires, not better — it will surface on the first directory where the a-file is absent, renamed, or its header changes shape.

**Do**: do not overload `**Template Version**`. The reviewer's actual question is "did this file come from a template that ships the block", which the block is already able to answer about itself — the fixed HTML comment in the Interface Design contract (`<!-- Fixed text. Do not reword… -->`) is a self-describing marker with no collision surface. Bound the D5 check on that, or on a separate, unrouted field. If a format bump is genuinely wanted, it needs the routing targets to exist and belongs in its own task.

## 4. `hotfix` gains a requirements phase and a five-lens plan review with no named fast path

D2 gives `hotfix` `a,b,d,e,f,g,h,j`. `hotfix` is the incident type; the D2 trade-off treats the added phase uniformly across the three types and records the owner's acceptance, but it does not address that for `hotfix` specifically the added latency lands on the path where latency is the failure. The system already has the degradation path — `.cwf/docs/workflow/workflow-steps.md:37` names skipping as both a per-task decision and a *task-type pattern* — but the plan does not use it.

**Do**: name `**Status**: Skipped` in `.cwf/docs/workflow/workflow-steps/requirements.md` as the documented disposition for a `hotfix` b-phase under time pressure (and note that `status_is_terminal` already treats `Skipped` as terminal, so it costs nothing downstream). Without that, the first urgent hotfix improvises the exit.

Minor, folded in here rather than as its own finding: D5's check is bounded to `{plan_type} == requirements`, so a b-file whose `R3` block is reworded during a later phase is never re-checked by the plan reviewers. The changeset diff would show it, which is probably sufficient — but the trade-off paragraph claims rewording detection as what the line buys, and that claim is true only for rewording done before the b-phase review.

```cwf-review
state: findings
summary: making the requirements phase universal silently changes what every pre-existing bugfix/chore/hotfix directory is expected to contain, permanently blocking parents of already-finished subtasks with no remedy the plan allows; two existing tests assert the inverse and are unlisted; and the proposed version discriminator reuses a field that is dispatched on to select per-version helper scripts
```