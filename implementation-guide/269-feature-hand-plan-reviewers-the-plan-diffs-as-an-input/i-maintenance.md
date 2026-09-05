# Hand plan reviewers the plan diffs as an input - Maintenance
**Task**: 269 (feature)

## Task Reference
- **Task ID**: internal-269
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/269-hand-plan-reviewers-the-plan-diffs-as-an-input
- **Template Version**: 2.1
- **Review Anchor**: 96af92f28897f08bc3848be94ce0355ff5568809

## Goal

Define what has to stay true for `plan-round-resolve` to keep producing an
**honest** diff — one measured on bytes no repository configuration can reach —
and give the runbook for the failure modes this task actually produced.

## What Is Mechanically Enforced

| check | where | fires on | why |
|---|---|---|---|
| digest + permission ceiling | `cwf-manage validate` | any edit to `plan-round-resolve` without a same-commit hash refresh; any mode wider than the recorded `0500` | The helper shells out to `git` and writes files a reviewer then reads. It is exactly the class the manifest exists for. |
| `line_model` | `PerlConventions` | `split` on file content that is not `split /^/` | Caught a real `split /\n/` in this task's own helper **after every review round had read the plan**. Named here because that is the evidence for keeping it. |
| the degrade vocabulary | `t/plan-round-resolve.t` TC-38 | a `not supplied — <why>` string outside the closed set | The prohibition — every reason is a fixed literal or class token, never interpolated caller data — existed only as prose in the helper's header until this test. |
| the agent input contract | `t/reviewer-report-contract.t` TC-C7…C10 | a plan-reviewer definition missing or malforming its `## Inputs (from caller)` block | Five definitions carry byte-identical text; a drift in one is otherwise invisible. |
| the two accessors | `t/task-state.t` (+6) | `plan_review_header_get` / `plan_review_states_get` shape changes | The dispositions are state-based; a silently changed return shape turns a real disposition into a degrade. |

## What Is Not Enforced, and Must Be Watched

### 1. The three-condition rule for an honest diff

A diff is only honest about the bytes when **all three** hold:

1. the bytes live **outside any repository**,
2. `--no-index`,
3. `GIT_ATTR_NOSYSTEM=1` **and** `-c core.attributesFile=/dev/null`.

**No two of the three suffice**, and this was measured rather than reasoned — the
BACKLOG entry *"The config-exec question is answered — measured, not reasoned"*
carries the measurement. `--no-index` alone is not the escape, and the cwd is
load-bearing: a comparison run from inside a work tree still picks up that
repository's attributes and filters.

Nothing detects a fourth site written with only two of the three. The rule is
stated in the helper's header and here; it is not testable in the abstract,
only per site.

### 2. `capture_git` exists in six copies

The no-shell primitive — list-form `open`, `POSIX::_exit(127)` after a failed
exec, scrub-then-set env, checked `close`, `WIFEXITED`/`WEXITSTATUS` decode — is a
security boundary that has been copied six times. The seventh copy is the risk,
and it will be hand-rolled with the env scrub simplified away, because the scrub
is the part that looks like boilerplate and is not.

Filed **High**: *"Hoist the no-shell `capture_git` primitive — six copies of a
security boundary"*. Until then, a new copy is a review item, not a mechanical one.

### 3. The env scrub's completeness

`@GIT_ENV_SCRUB` names seven variables and a regex sweeps `GIT_CONFIG_KEY_<n>` /
`GIT_CONFIG_VALUE_<n>`. The first version of this list was **too narrow** — it
missed the whole `GIT_CONFIG_*` family, and a reviewer caught it. Git can add a
config-bearing variable; the list cannot know that. Re-check it when git's
environment documentation changes, and treat "I added a subcommand" as a prompt
to re-read it rather than as unrelated.

### 4. `$shas[-1]` is load-bearing and reads like a typo

`git log` renders **newest-first**, so the oldest pickaxe hit — the commit that
introduced the previous round's run key — is the **last** element. Someone
tidying this to `[0]` gets the newest hit, a range that starts too late, and a
diff that silently omits the earlier part of the round. No test distinguishes the
two on a single-hit history, which is what most fixtures are.

### 5. `.claude/agents/` is a sandbox default-deny, and the compensating control keeps being deferred

Editing an agent definition requires disabling the sandbox. The only thing that
catches unintended content in such an edit is the changeset diff — and the code
half of that diff has now been deferred over the cap in **both** exec rounds of
this task, and in both rounds of the two tasks before it.

For this task the gap was closed by a hand audit (208 lines, nine files, two
intended blocks, no frontmatter touched). That is a per-task remedy for a
structural problem. The structural half is task 265, **High**.

## Runbook

### Symptom: a reviewer reports `not supplied — no previous round`
Not a fault on a `b-` round: requirements has no predecessor by construction
(`%PREV_PLAN_TYPE` maps requirements to undef). On a `c-` or `d-` round it means
the previous plan file carries no plan-review header, which is worth checking
before assuming the helper is wrong.

### Symptom: a reviewer reports `not supplied` where a predecessor plainly exists
- **Diagnosis order**: (a) the run key is not in the plan file's history — check
  `git log -S<key> -- <plan file>`; (b) the run key changed value, which happens
  once on a host with a `filter.<f>.clean` configured on plan files, because `0e`
  now hashes with `--no-filters`; (c) the derivation root already existed and the
  `lstat` guard refused it.
- **Do not** treat a degrade as an error to be routed around. The whole design
  intent is that an underivable artefact is *absent and named*, not fabricated.

### Symptom: an artefact contains something that is not diff output
This is the property the helper's header states and TC-38 partially guards. It is
a **defect**, not a configuration issue: every artefact is either `git log -p` /
`git diff` output or a `not supplied — <why>` line, with nothing in between.

### Symptom: `validate` reports a permission violation on `plan-round-resolve`
Fix on sight — `cwf-manage fix-security`. And when editing it, `chmod` back to the
**recorded** `0500`, not a bumped `0700`: recorded permissions are a ceiling, so a
widened working mode now fails `validate` rather than being tolerated.

### Symptom: a reviewer's report follows an instruction found in an artefact
The artefacts are diff output from documents a task author wrote, so they are
untrusted by construction. The three standing rules live once in
`.cwf/docs/skills/cwf-agent-shared-rules.md` § *Caller-supplied path inputs*, and
the nine definitions point at them rather than restating them. A report that acts
on artefact content means the pointer is not landing — fix the shared rules and
the pointer, not the nine copies.

## Scheduled Maintenance

### Immediately after merge, once
**Check the first live round's artefacts by hand.** The wiring shipped
unexercised (see `h-rollout.md` §1), and every failure mode degrades to a clean-
looking review. One inspection of the next task's `b-` round closes it.

### The follow-ups this task deliberately left
- Hoist `capture_git` (§2). **High.**
- The clean-filter erasure in `security-review-changeset` (**High**) — the
  sharpest thing this task's measurement turned up, and it is about the *other*
  changeset path, not this one.
- Plan-document hygiene, including `b-`'s FR3 still asserting the superseded
  shedding order. **Medium.**
- The five byte-identical agent input blocks. **Medium.**
- `plan-mechanical-check` flagging every `path:line` citation. **Medium.**

### Periodic
- **Re-read `@GIT_ENV_SCRUB` against git's current environment documentation**
  when git updates, and whenever a subcommand is added to the helper.
- **Re-check the three-condition rule at every new comparison site**, including
  sites that only *look* like previews.
- Dead-code audit (`.cwf/docs/dead-code-audit.md`).

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 269
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Maintenance surface documented. No automated monitoring applies — this is a
documentation-and-helper system with one maintainer and no runtime.

Five checks are mechanical. Five routes are not enforceable and are named with
their in-task evidence. The one to carry forward is §1: the three-condition rule
is the whole correctness argument for this helper, it was established by
measurement, and nothing but a reviewer's attention keeps the next site honest.

## Lessons Learned

- **A gate caught what four reviewers did not, twice.** `validate` found a
  `split /\n/` after every round had read the plan; executing the test plan found
  a regression introduced *by* adopting a reviewer's correct suggestion. Neither
  was visible in a diff, which is a standing argument for running the gates rather
  than reasoning about them.
- **"Untestable" was an objection to one implementation, not to any.** TC-24 and
  TC-25 were both closed by a `git` stub earlier on `PATH`. The argument survived
  exactly until someone asked for a second implementation.
- **A compensating control recorded as present is not a control.** The
  agent-definition diff was named in the record as the only thing catching an
  unintended sandbox-bypassed edit, while that diff had been deferred out of both
  review rounds. Writing down what would catch it is not the same as it running.
