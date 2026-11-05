# Normalise copier phase filter, unique letters - Testing Plan
**Task**: 263 (hotfix)

## Task Reference
- **Task ID**: internal-263
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/263-normalise-copier-phase-filter-unique-letters
- **Template Version**: 2.2

## Goal
Define test strategy and validation approach for Normalise copier phase filter, unique letters.

## Test Strategy
### Test Levels
- **Unit** — `duplicate_phase_letters` called directly. Multiplicity, name filtering
  and return ordering are properties of the predicate and are cheapest to pin here.
- **Integration (copier harness)** — `t/template-copier-symlink-refusal.t`, which forks
  the real helper against a synthetic repo (`make_repo`/`create_task`, `:60-119`). Only
  cases that turn on *which input set the copier feeds the predicate*, or on message
  formatting decided at the emit site, belong here.
- **Integration (`validate`)** — `t/validate-templates-classify-entry.t`.
- **System** — the AC-C five-type creation diff against the Step 0 baseline.

There is no acceptance level: the deliverable has no user-facing surface beyond the
diagnostics, which the integration cases assert directly.

### Test Coverage Targets
- **Every AC in `b-requirements-plan.md` maps to at least one case below**, and the
  mapping is stated per case. An AC with no case is a gap, not a judgement call.
- **Critical paths, 100%**: the collision refusal (FR3), the enumerator's
  return-the-full-set behaviour (FR5 — the gate-bypass regression), and the escaping of
  untrusted names in both new messages (NFR4).
- **Regression**: the whole of `t/template-copier-symlink-refusal.t` must stay green
  apart from TC-9, whose assertion inverts by design.
- **`plan tests => 42`** at `t/template-copier-symlink-refusal.t:38` must be updated to
  the new count. A stale plan count is a silent pass.

### What already covers part of this
`TC-10` and `TC-11` (`:372-397`) already fire crafted entry names — a newline and a `;`
— through the refusal path and assert escaping and the absence of command text. Both
names end in `.md.template`, so they pass today's prefilter and reach `classify_entry`
unchanged by this task; they need no edit and must keep passing. The genuinely new
hostile case is a crafted name that does **not** end in `.template` (TC-16 below):
today the prefilter drops it in silence, so nothing exercises the escaped path for it.

## Test Cases

Numbering continues the existing file's series (TC-1..TC-12 are in place) so a case
number means one thing across the repo. New cases are TC-13 onward.

### Unit — `duplicate_phase_letters` (new file, `t/workflowfiles-duplicate-phase-letters.t`)

- **U-1 — empty input.** *Given* no entries. *When* called. *Then* returns the empty
  list; in scalar context, `0`. (AC6.1)
- **U-2 — all letters unique.** *Given* the real feature set (a–j, one each). *When*
  called. *Then* the empty list. This is the case that must never regress: it is what
  makes AC4.2 and AC-C true.
- **U-3 — names failing `phase_entry_name` are ignored, not grouped.** *Given*
  `README`, `a-task_plan.md.template` (underscore), `k-out-of-range.md.template`, and a
  single valid `a-task-plan.md.template`. *When* called. *Then* the empty list — the
  non-conforming names are not grouped under `a` or `k`. Pins that the predicate filters
  through the shared definition rather than on a leading letter. (FR6, AC3.5)
- **U-4 — one letter claimed three times.** *Given* three valid `d-*` names. *When*
  called. *Then* one pair, letter `d`, all three entries, inner list sorted. Pins
  AC3.2's "every colliding entry", not two.
- **U-5 — two letters colliding, ordering.** *Given* two `d-*` and two `b-*` names in
  `readdir`-hostile order. *When* called. *Then* two pairs, `b` before `d`. Pins the
  sorted-pair-list return; a hash return would make this flaky. (Step 1)
- **U-6 — scalar context.** *Given* U-5's input. *When* evaluated in scalar context.
  *Then* `2` — the number of colliding letters, not `4`.

### Integration — copier harness (`t/template-copier-symlink-refusal.t`)

- **TC-9 (INVERTS)** — *Given* a `README` in the type directory. *When* a task is
  created. *Then* `rc == 0`, **exactly one** warning line, and it names `README`; no
  `README` file in `$dest`. Replaces the current assertion that a non-candidate entry
  warns nothing. The test's comment must carry the OD-1 reason — the copier and
  `validate` now agree on this entry — not merely the new expectation. (FR2, AC2.1,
  AC2.2)
- **TC-4, TC-5** — delete the "PROVISIONAL — … OD-1" comment at `:207-213`; assertions
  unchanged. (OD-5)
- **TC-13 — single collision refused.** *Given* the feature set plus a valid extra
  symlink `d-alternate-plan.md.template` into a pool file of that name. *When* a task is
  created. *Then* `rc != 0`; stderr carries `[CWF] ERROR:` naming letter `d` and both
  entries; `!-d $dest`. (FR3, AC3.1, AC3.2, AC3.3)
- **TC-14 — two letters colliding.** *Given* an extra `d-*` and an extra `b-*`. *When* a
  task is created. *Then* two `[CWF] ERROR:` lines, one per letter. Asserted
  order-independently or against the predicate's sorted order — never against
  `readdir` order. Kept at this level because "one line per letter" is decided at the
  emit site and is invisible to U-5. (AC3.2)
- **TC-15 — mixed valid+invalid collision.** *Given* a valid `d-implementation-plan`
  symlink beside a **regular file** named `d-alternate-plan.md.template`. *When* a task
  is created. *Then* it is refused as a collision — not silently accepted because the
  second entry would have been refused anyway. The single case that pins AC3.5's choice
  of input set, and the reason the collision check runs before the classification loop.
- **TC-16 — hostile name with no `.template` suffix.** *Given* an entry named
  `a-x\n[CWF] ERROR: forged` (no suffix). *When* a task is created. *Then* `rc == 0`,
  exactly one warning line, the control byte rendered as `\x0a`, and **no** forged
  `[CWF] ERROR:` line. Today the prefilter drops this in silence; after FR1 it reaches
  the escaped reporting path for the first time. (NFR4)
- **TC-17 — dotfile and subdirectory.** *Given* a `.DS_Store` file and a `sub/`
  directory in the type directory. *When* a task is created. *Then* `rc == 0` — creation
  still **succeeds** — and one refusal line each. Pins OD-7 and, importantly, that the
  stray-entry path stays a warning rather than becoming an abort. (AC2.3)
- **TC-18 — `nextAction` is a skill name.** *Given* the unmodified feature set. *When* a
  task is created. *Then* `a-task-plan.md` contains `**Next Action**: /cwf-requirements-plan`
  — not `/cwf-requirements-plan.md`. Nothing pins `nextAction` today, which is why the
  plan-review lenses could catch Step 5's `.md` bug only by reading. (FR1, AC1.1)

### Integration — `validate` (`t/validate-templates-classify-entry.t`)

- **TC-19 — collision reported.** *Given* a tree with two `d-*` entries. *When*
  `CWF::Validate::Templates::validate` runs. *Then* a `TEMPLATES` violation with field
  `phase-letter`, naming `d` and both entries. (FR4, AC4.1)
- **TC-20 — real tree is clean.** *Given* the actual repository. *When* `validate` runs.
  *Then* no `phase-letter` violation. (AC4.2)
- **TC-21 — mixed collision agrees with the copier.** *Given* TC-15's tree. *When*
  `validate` runs. *Then* it also reports the collision. Same input set in both tools —
  the property AC1.2/AC3.5 exist for, and the one a divergence would hide.

### Integration — the enumerator

- **TC-22 — collision warns but returns the full set.** *Given* a type directory with
  two `d-*` entries. *When* `CWF::WorkflowFiles::template_phase_entries` is called.
  *Then* it emits one diagnostic **and returns every phase name it derived** — the
  returned list is not empty. This is the regression test for the gate bypass traced in
  AC5.2; if it ever returns empty, `SubtaskGate::_blocking_phases` reads the child as
  terminal. (FR5, AC5.1)
- **TC-23 — existing empty-list triggers unchanged.** *Given* a missing type directory.
  *When* called. *Then* an empty list and a `carp`, exactly as today. Pins AC5.3 — this
  task adds a diagnostic path, not a fourth empty-return path.

### Non-Functional Test Cases
- **Security** — TC-16 (escaping of an untrusted name newly reaching the report path),
  TC-13/TC-14 (the collision message must carry no `ln -sfn` or other copy-pasteable
  command text: assert `unlike($err, qr/ln -sfn/)`, matching TC-11's shape). A grep of
  the diff for `rmtree`/`remove_tree` returning nothing satisfies AC3.4.
- **Reliability** — TC-13's `!-d $dest` is the atomicity assertion; TC-3 (existing) and
  TC-7 (existing) must still pass, so the three no-partial-task paths agree.
- **Usability** — every new message names the offending entry; TC-13 asserts the letter
  *and* both names appear, which is what an operator needs to act.
- **Performance** — not tested. NFR1's claim is one extra `classify_entry` call per
  stray file over a ~10-entry directory and one in-memory pass; there is nothing here a
  benchmark would resolve, and asserting a timing would be a flaky test measuring the
  test host.

## Test Environment
### Setup Requirements
- **Synthetic repo per case.** `make_repo` (`t/template-copier-symlink-refusal.t:60-71`)
  copies the live `.cwf` tree into a `tempdir(CLEANUP => 1)`, `chmod -R u+w`s it (copies
  inherit the source's read-only modes) and `git init`s it. Every fixture mutates that
  private copy — **no test may touch `.cwf/templates/` in the working repo**.
- **New fixture helper**: `add_entry($repo, $type, $name, $how)`, the constructive
  sibling of the existing destructive `break_entry` (`:124-152`). Needed for the
  collision cases, which add a valid extra symlink rather than breaking an existing
  entry; `how` covers `symlink` (creating the pool file too), `regular`, `directory`.
- **No commit in the synthetic repo**, so `HEAD` does not resolve — every
  `create_task` passes `--baseline-commit=` + `('0' x 40)` (`:116`).
- **`t/validate-templates-classify-entry.t` calls the module directly**, so it needs a
  temp tree and `$git_root`, not the helper fork.
- Perl core modules only. No mock framework: the helper is forked for real and
  `CWF::WorkflowFiles`/`CWF::Validate::Templates` are called directly.
- **`cwf-manage validate` cannot be pointed at a temp directory** — it resolves the git
  root internally. TC-20 therefore runs against the actual repository, read-only.

### Automation
- `prove -r t/` — bare, no inline `PERL5OPT` (it is already in the session env).
- New file `t/workflowfiles-duplicate-phase-letters.t` is picked up by the recursive
  run; no registration step.
- Update `plan tests => 42` (`:38`) to the new count when cases land.

## Validation Criteria
- [ ] Every AC in `b-requirements-plan.md` is named by at least one case above, and no
      case is named by an AC that does not exist.
- [ ] `prove -r t/` green, including the inverted TC-9 and the new TC-13..TC-23.
- [ ] The pre-existing cases TC-1..TC-8, TC-10..TC-12 pass **unchanged**. Any edit to
      one of them is a scope change and must be argued, not made to fit.
- [ ] `cwf-manage validate` clean against the real tree — no violations, and the four
      re-recorded hashes and their permissions consistent.
- [ ] AC-C: the five-type creation diff against the Step 0 baseline is empty, for the
      file set **and** stderr.
- [ ] `plan tests =>` counts match actual.

## Decomposition Check
Unchanged: 0 of 5. Twenty-odd cases across four files, but one subject.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned case executed and passing; suite 1604 → 1657.

- `t/workflowfiles-duplicate-phase-letters.t` — new file, U-1..U-9. U-6 is a true
  scalar-context call; U-8 asserts derived `.md` names are **ignored, not fatal** (its
  assertion was inverted in `g-` when the `croak` came out); U-9 covers a wide character.
- `t/template-copier-symlink-refusal.t` — 42 → 76 assertions. `break_entry` and
  `add_entry` folded into one `plant_entry` with a `valid` arm; `error_lines` helper
  added; TC-9's assertion **inverted** (the entry is now reported, not silently skipped);
  TC-4/TC-5's "provisional on OD-1" comments deleted now that OD-1 has landed; TC-13..TC-20
  added.
- `t/validate-templates.t` — TC-V13 (collision reported), TC-V14 (mixed valid+invalid
  still a collision), TC-V15 (the real shipped tree is clean).
- `t/workflowfiles-v21.t` — the enumerator returns the **full** set on a collision, which
  is a subtask-gate regression test, not a cosmetic one.

Beyond plan: TC-19 (the `readdir`-reachable path for a derived `.md` name) and TC-20 (the
wide-character refusal) were added in `g-` in response to review findings.

## Lessons Learned
`plan tests => N` earned its keep. A miscount of 69 against 68 actual failed loudly and
immediately; `done_testing` would have passed silently. In a file that gets edited by a
later phase — as this one was, twice — the declared count is a free cross-check on
"did I add what I thought I added".

The plan's split between *predicate* tests and *consumer* tests held up, and it is why
the `croak` removal in `g-` needed only one assertion inverted rather than a rewrite: the
predicate's contract was tested in one file, and the three dispositions built on it were
tested separately in three others.
