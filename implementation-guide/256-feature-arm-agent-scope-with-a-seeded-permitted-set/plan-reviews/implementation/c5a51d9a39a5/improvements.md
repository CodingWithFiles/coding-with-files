<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 256
     Plan revision: c5a51d9a39a50b4e7dd8c6cfe40d687082e25664   Run key: c5a51d9a39a5
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- `Digest::SHA` is unnecessary: applied — cut. Step 5 compares the seeder's own three-key projection field by field.
- The exclusive-create mechanism is an unmade either/or, and the direct-open option is the worse one: applied — `link($tmp, $file)` under an opt-in `atomic_write` flag, decided here rather than in `f-`, with the `EEXIST` behaviour named as something to assert rather than assume.
- Five `HOME` conditions collapse to three under `Cwd::abs_path`: applied, including the note that `abs_path` resolves symlinks and the collapse of the refusal tests into one table-driven subtest.
- Weighed-and-not-raised, carried forward deliberately: the fallback if Step 5 slips (cut to FR6's prose branch, do not ship a half-built comparator) is now written into Scope Completion.

## What I read

- `/home/matt/repo/coding-with-files/implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/d-implementation-plan.md` — in full (artefact under review).
- `a-task-plan.md` — in full via `Read`. `b-requirements-plan.md` and `c-design-plan.md` — structurally via `.cwf/scripts/command-helpers/cwf-markdown-reader sections` then `Read` on the load-bearing ranges (`b-:36-195` Functional Requirements; `c-:35-346` DD1–DD12). All three were labelled written; they are the only entries in `{prior_plan_files}`.
- `plan-reviews/design/70674bc78f93/improvements.md` — in full. Marker names the improvements lens, plan type `design`, task 256.

Codebase confirmation this run: `.cwf/scripts/command-helpers/tool-check-seed:120-294`, `.cwf/scripts/hooks/pretooluse-payload-capture:62, 88-123`, `.cwf/scripts/hooks/pretooluse-bash-tool-check:130-158`, `.cwf/lib/CWF/ToolCheck.pm:41`, `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:490-549`, `scripts/install.bash:269-303`, `t/tool-check-seed.t:266`, `t/` listing.

## Predecessor findings

All five of my design-lens findings are applied in `c-` and carried into `d-`: DD9's drift moved to the seeder's exit-3 branch (Step 5), DD4's no-drift claim narrowed (Step 4), DD6's `->utf8` fix (Step 6), DD10 reusing `$l->{path}` (Step 6), and TC-A2's stderr assertion named as a planned edit (Step 4). Nothing was dropped without a reason. Not re-raised.

## Premise

Build it. Nine files for one behaviour change is more than I'd like, but I could not find a file in the list that comes out: the seeder must change for FR5's exit contract, the hook must change for the em-dash regression, `install.bash` is the one call site, and the manifest follows mechanically. `.cwf/scripts/hooks/pretooluse-payload-capture:62` already does `use CWF::ToolCheck qw(cap_text)`, so DD5's hoist adds no dependency to the hot path — that one is cheap and stays. My findings are three places where the *inside* of a step is larger than the requirement it discharges.

## Findings

**1. Step 5 does not need a digest at all — `Digest::SHA` and the digest helper come out.**
Step 5 line 3 specifies "`sha256sum`-style digest via core `Digest::SHA`". The digest is never printed, never stored and never compared across processes: DD9 mandates *counts only*, and the comparison happens inside one invocation with both sides in memory. The seeder also writes a fixed three-key projection (`id`, `guidance`, `regex` — `tool-check-seed:274-276`), so "content differs" for a shared id is `$mine->{regex} ne $ship->{regex} || $mine->{guidance} ne $ship->{guidance}`. That is the whole comparison.
**Trade-off, both directions**: a digest would earn its place if the count ever became a stable token an operator could quote across upgrades, or if the projection grew to nested structure — neither is in this plan or in DD9, and if the projection grows, `encode_settings`'s existing `JSON::PP->new->canonical` (`tool-check-seed:183`) is already the canonicalising step, still without a hash. Cutting it removes a `use`, a helper and the paragraph explaining why a hash is safe here. **Do**: delete the third bullet of Step 5 and state the field comparison in its place.

**2. Step 3's exclusive-create bullet is an unmade decision, and neither of the two options it offers is the best one.**
Step 3's last bullet says "`atomic_write` gains an opt-in exclusive mode, **or** the seeder opens the final path with `O_CREAT|O_EXCL` directly — whichever keeps `cmd_seed`'s use byte-identical". Leaving this to `f-` is how it gets decided by whichever is quicker to type. The direct-open option is the one that looks smaller and is worse: `atomic_write` (`:165-176`) exists precisely so a crash mid-write leaves nothing at the target, and opening the *final* path with `O_CREAT|O_EXCL` reinstates the partial-file window — on a create-once path, a truncated file is the permanently-inert, never-re-seedable state DD5 and DD4's unlink are both built to prevent. DD4's unlink only covers a verification failure, not a signal.
**Named alternative**: keep `atomic_write`'s temp write and make the *final* step `link($tmp, $file)` instead of `rename`, under the opt-in flag. `link` fails `EEXIST` if the target exists — including a planted symlink — so create-once becomes the filesystem property DD5 asks for, with no partial-file window and no second writer. Cost: one `unlink($tmp)` after the successful link, and `cmd_seed`'s three existing calls keep the `rename` path byte-identical. **Do**: pick one in `d-` rather than `f-`; if it is the `link` variant, assert the `EEXIST`-on-existing-target and `EEXIST`-on-symlink behaviour in the Step 3 tests rather than assuming it — I have not exercised it in this tree.

**3. Step 3's refusal list is five conditions where canonicalisation leaves three, and the test list shrinks with it.**
Step 3 enumerates `HOME` unset / relative / containing `..` / not owned-and-private, then separately each pre-existing component and the target file. If `cmd_seed_agent_scope` canonicalises first with core `Cwd::abs_path`, "relative" and "contains `..`" stop being separate rules — `abs_path` returns an absolute, `..`-free path or `undef`, and `undef` is the refusal. The ownership limb is then one `owned_and_private($home, 1)` call, which also subsumes "exists and is a directory I own". Three conditions: unset/empty, `abs_path` returned undef, predicate failed.
**Trade-off**: `abs_path` also resolves symlinks, so a `HOME` reached through a symlink is checked at its referent — which is what you want for an ownership assertion, but it is a behaviour worth one sentence in the header rather than a silent property. **Do**: fold the four `HOME` bullets in Step 3 into that, and make the corresponding refusal tests one table-driven subtest over (setup, expected exit) rather than seven separate ones — same fixture (fake `HOME` + explicit `chmod`) for every row.

## Weighed and not raised

- **Cutting Step 5 entirely.** FR6 (`b-:136-147`) explicitly allows discharge in prose — "records the staleness as a known limitation that `--check` can surface and `h-` states plainly" — and says so is the one criterion dischargeable that way. So the whole drift report is optional against the requirement. I am not recommending the cut: DD9's push-not-pull argument is sound, the exit-`3` branch is where the affected population already lands, and after finding 1 the step is a set-difference and two string compares. **But if Step 5 slips in `f-`, cut it to FR6's prose branch and say so — do not ship a half-built comparator.**
- **The `owned_and_private` hoist and its new `t/tool-check.t` coverage.** The predicate has *no* test today (grep across `t/` finds no reference), so Step 2 is net-new coverage that the move creates rather than inherits. That is real added cost, and it is the right cost for a security predicate crossing files.
- **Merging `t/tool-check.t` and `t/tool-check-seed.t` work into one file** — considered and rejected; they test different units and both files already exist.

```cwf-review
state: findings
summary: Step 5 specifies a Digest::SHA content digest that is never printed or persisted, where a two-field string compare over the seeder's own id/guidance/regex projection does the whole job; Step 3 leaves the exclusive-create mechanism as an unmade either/or and the direct O_CREAT|O_EXCL option reinstates the partial-file window that link($tmp,$file) under atomic_write's opt-in flag avoids; Step 3's five HOME refusal conditions collapse to three under core Cwd::abs_path, taking the test list with them
```