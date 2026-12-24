# Versioning Standard

CwF projects use [Semantic Versioning](https://semver.org/) of the form
`v{major}.{minor}.{patch}`. The standard ships with a deterministic helper
script triplet that runs in the retrospective phase of each task, gated by
per-project configuration in `cwf-project.json`.

## Ownership

| Field | Owner | Where |
|-------|-------|-------|
| `major.minor` | **Human** | `cwf-project.json` → `versioning.major_minor` |
| `patch`       | **Helper script** | derived from the task number passed to the script |
| `last_released` | **Helper script** | `cwf-project.json` → `versioning.last_released` |

Humans bump `major_minor` deliberately (breaking changes → major; new
user-visible features → minor). Scripts only ever write `last_released`;
they never modify `major_minor`.

## Configuration

`implementation-guide/cwf-project.json`:

```json
{
  "versioning": {
    "major_minor": "v1.0",
    "last_released": "v1.0.113"
  },
  "phase_config": {
    "retrospective": {
      "bump_version": true,
      "tag_version":  false
    }
  }
}
```

`phase_config` was called `wf_step_config` before Task 306. The old key is still read in
v2.0 and removed in v2.1 (`v2.0.314` is the last release that reads it), and
`cwf-manage validate` reports it (not a violation). When both are present they are
merged setting by setting, with `phase_config` winning.

| Field | Required | Default | Effect |
|-------|----------|---------|--------|
| `versioning.major_minor` | yes — `cwf-manage validate` reports it absent; `/cwf-init` seeds it | none — error | Base for `next`/`bump`/`tag` computation |
| `versioning.last_released` | no | absent | Last version written by `cwf-version-bump` |
| `phase_config.retrospective.bump_version` | no | `true` | Whether `cwf-version-bump` writes `last_released` |
| `phase_config.retrospective.tag_version` | no | `false` | Whether `cwf-version-tag` creates a git tag |
| `phase_config.review.max_review_rounds` | no | `3` | v2.2 tasks: review rounds a reviewed phase may run before another needs the owner's choice |
| `phase_config.<stem>.max_review_rounds` | no | the `review` value | The same for one phase: `requirements-plan`, `design-plan`, `implementation-plan`, `implementation-exec`, `testing-exec` or `retrospective` |

`max_review_rounds` is a JSON integer of at least 1 (`"3"`, a string, is invalid). An invalid
value, under any phase (or under either key), stops every review round until it is fixed, and is a `cwf-manage
validate` violation through the same rule (Task 302.6). v2.1 tasks keep their fixed stop at two
`d-`/`g-` rounds. What happens at the limit is the glossary's [round
limit](../glossary.md#round-limit).

## Format versions

A task's **format version** is the `Template Version` header its phase files carry (`2.1`, or
`2.2` for tasks created since Task 302.6); its **layout version** is what its file names and
phase set follow (`2.2` keeps the v2.1 layout). New tasks take the pool's version, and a
subtask's parent must be at it. v2.1 is deprecated: `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`
moves a task's phase files to v2.2 (CwF's `INSTALL.md`, "Format v2.2: migrating phase files").

`major_minor` must match `\Av[0-9]+\.[0-9]+\z` (ASCII digits, nothing after them), and
the version helpers apply the same rule. `last_released` must match
`\Av[0-9]+\.[0-9]+\.[0-9]+\z`. The schema validator
(`.cwf/lib/CWF/Validate/Config.pm`) enforces both — `cwf-manage validate`
catches malformed entries.

## Helper Scripts

All three live under `.cwf/scripts/command-helpers/`. Each takes
`--task-num=N` as a required positive integer; the retrospective skill
passes the current task number explicitly so the result is unambiguous.
A **subtask** number (decimal, e.g. `3.2`) is a clean no-op — see
"Top-Level Tasks Only" below.

| Script | Purpose | Honours flag | Side-effects |
|--------|---------|--------------|--------------|
| `cwf-version-next` | Print `{major_minor}.{N}` | none | None — read-only |
| `cwf-version-bump` | Write `last_released` | `bump_version` | Atomic update of `cwf-project.json` |
| `cwf-version-tag`  | Create annotated git tag | `tag_version` | `git tag -a` on the main branch only; refuses on existing tag |
| `cwf-version-seed` | Seed `major_minor` at `/cwf-init`: next minor after the highest `vX.Y.Z` tag, else `v0.1` | none | Writes only with `--fresh` and only when `versioning` is absent; takes no `--task-num` |

Output contracts and exit codes are documented in
`implementation-guide/114-feature-add-retrospective-version-bump-and-tag-settings-w/c-design-plan.md`
under "Interface Design".

## Retrospective Phase Sequence

The `cwf-retrospective` skill invokes the helpers in this order:

1. Write `j-retrospective.md`
2. **`cwf-version-bump --task-num={current_task_num}`** — mutates `cwf-project.json` (or no-op if disabled / idempotent)
3. Privacy round: one privacy reviewer reviews j-'s work, including the
   `cwf-project.json` change, and its seal closes j
   ([Privacy round](../skills/retrospective-extras.md#privacy-round-step-9a)); then the
   checkpoint commit
4. Squash the task's checkpoint commits into the final commit on the checkpoints
   branch. The squash refuses until the privacy round, or the owner's waiver, covers
   j-'s work
5. **`cwf-version-tag --task-num={current_task_num} --message="Task {N}"`** — tags the squashed commit (or no-op if disabled)
6. Suggest the merge to the parent (parent task branch for subtasks; trunk for top-level tasks) — human action

`bump` runs **before** the squash so the `last_released` change is part of
the final commit. `tag` runs **after** the squash so the tag points at the
final commit, not a transient pre-squash one.

## Top-Level Tasks Only

Version actions are release events keyed to an integer task number — the
patch component of `v{major}.{minor}.{patch}`. A **subtask** (decimal
number such as `3.2`) cannot form a valid patch and merges to its parent
task branch, not trunk, so nothing is released when it completes.

All three helpers therefore treat a decimal `--task-num` as a deterministic
no-op: they print `skipped: version actions apply to top-level tasks only
(subtask {N})` and exit 0 **before** reading config or touching git. The
retrospective skill invokes the helpers unconditionally; the skip keeps a
subtask retrospective flowing without a version bump or tag. Malformed
values (e.g. `3.`, `..`) still error. The guard is enforced in the scripts
(via `CWF::Versioning::is_subtask_num`), not in skill prose, so it holds
regardless of how the retrospective is driven.

## Publishing a Release

A release is published when its `v{major}.{minor}.{patch}` tag is pushed. CwF's
`pre-push` hook then runs the [release check](../glossary.md#release-check), which refuses
a release with a known security issue of medium or high impact. A tag with another form of
name is not checked; run `cwf-release-check --release=<rev> --last=<rev>` by hand for one.

## JSON Formatting

`cwf-version-bump` writes `cwf-project.json` via canonical pretty-print
(`JSON::PP->new->pretty->indent_length(2)->canonical`). The first bump on
a project may produce a one-time formatting diff alongside the value
change; subsequent bumps produce value-only diffs.

## Idempotency

`cwf-version-bump` compares the would-be next version with `last_released`.
If they match, the script reports `already at v{X}` and exits 0 without
writing. Re-running the retrospective for the same task is safe.

If a human edits `major_minor` between two retrospective runs for the same
task, the second bump will write a fresh `last_released` under the new
`major_minor`. This is by design — humans changing `major_minor` is a
deliberate semver event.

## Why Tag Defaults to False

CwF itself sets `tag_version: false` because tagging, pushing tags, and
creating GitHub releases are CwF-internal human-only actions (see
`CLAUDE.md`). External CwF adopters should set `tag_version: true` (and
make sure `cwf-version-tag` runs on their main branch) if they want
automatic tagging at retrospective time.

## See Also

- `.cwf/lib/CWF/Versioning.pm` — module API
- `.cwf/lib/CWF/Common.pm` — `parse_semver`, `version_cmp` utilities
- `.cwf/lib/CWF/Validate/Config.pm` — schema validation rules
- `.claude/skills/cwf-retrospective/SKILL.md` — workflow integration
