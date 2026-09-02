<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec (PASS 2)   Task: 266
     Subject: the Pass 2 code delta only -- base 393b17a6 (the g- checkpoint)
     to the working tree, task-document markdown excluded. The helper's own
     window was over-cap (1647 production lines) solely because the review
     anchor had not advanced across two deferrals; the code inside that window
     was reviewed manually earlier this pass by nine reviewers, preserved under
     changeset-reviews/deferred-code-{production,tests}/.
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

## What I checked

I read the changeset, then went to the live sources it touches: `CWF::TaskState::_task_reference_set` and its two helpers (`_task_reference_insert_point`, `_task_reference_key_scan`), `_read_normalised_for_write`/`_write_normalised`, `status_set` for the terminator rule the new code claims parity with, the two evidence harnesses end-to-end, and each edited `.t` file plus its siblings for the failure classes the diff names.

**The `_task_reference_set` splice fix is correct.** `_task_reference_insert_point` can only ever return a value in `0 .. scalar @$lines` (it is always `$i + 1` for `$i <= $#$lines`), so `$insert >= scalar @$lines` is exactly the end-of-array case and nothing wider. Only the last element of a `split /^/` list can lack a terminator, so the guard fires precisely when the weld would happen and the `@$lines` non-empty check is belt-and-braces rather than load-bearing. The "move the absence, don't manufacture a terminator" behaviour keeps `_read_normalised_for_write`'s stated contract intact. TC-48's fixture (`## Task Reference` last, no trailing `\n`, `write_wf` writing bytes verbatim) does reach the defect, and its fifth assertion — a second `anchor_set` finding rather than duplicating the key — tests the actual consequence rather than the symptom. `status_set` only ever replaces, never inserts, so it needs no equivalent.

The `PerlConventions.pm` change is comment-only (the `plan-mechanical-check` entry was already present; only the misfiled `%PHASE_SET_OWNER` header moves to sit above the hash it describes). The `MarkdownParser.pm` mode drop to `100644` matches the lib-module convention. Both `script-hashes.json` sha256 updates correspond to the two files with content changes, and `MarkdownParser.pm` correctly has no digest change.

The BACKLOG addition is a documented deferral with a named fix shape, including the honest note that this task hardened one writer and added a consumer to the unfixed one. Deferred-with-a-plan is a disposition, not a fragile path, so I am not treating it as a finding.

## Findings

**1. The evidence gate records `DIED` and `|skipped` but never asserts on them — the diff's own "recording is not asserting" reasoning is applied to one value out of five.**

`compare-capture.pl:87-89` states the principle plainly ("recording it alone did not make an empty corpus visible, because 0 == 0 across two passes is not a delta") and `compare-run.pl:151-177` acts on it with a hard floor. But the four other new sentinels added in the same diff are only *recorded*:

- `compare-capture.pl:188,235,281,282,298` — `'DIED'` in place of a count
- `compare-capture.pl:267` — `5-templaterefs planted|skipped git-unavailable`
- `compare-capture.pl:367` — `5-apply-artefacts <case>|skipped git-unavailable`
- `compare-capture.pl:406` — `5-backlog-add <case>|skipped git-unavailable`

`compare-run.pl:194-207` has exactly two blocking rules (`3-review-complete 0->1`, `1-field -> Unknown`). Neither matches a `DIED` or a `|skipped`. So on a machine without a usable `git`, or with a validator that dies for an environmental reason, both passes record the identical sentinel, `@delta` is empty, and the driver prints "no blocking-class deltas" and exits 0 — with three fixture families and axis 5 never having run. That is the same vacuous-pass shape the corpus floor was added to close, and `compare-capture.pl:174-177` names it verbatim ("identical across both passes whenever the cause is environmental, which yields no delta and reads as a passing gate") immediately before implementing only the distinguishability half. The sentinels make it *visible to a human reading the TSV*; they do not make it visible to the gate. A rule in `compare-run.pl` alongside the two existing ones — any value `eq 'DIED'`, or any key ending `|skipped`, in either pass — would close it at the same cost the corpus floor did.

**2. The `plan tests` → `plan skip_all` hard-failure class is fixed in two files and left standing in five other sites.**

`t/fence-convergence.t:438-446` and `t/gitattributes-entry.t:78-82` both now state the rule as general ("Test::Builder croaks 'You tried to plan twice' once a plan is set… the degraded-environment fallback becoming the thing that breaks"). The identical ordering survives elsewhere in the suite, where a filesystem without symlink support turns a graceful skip into a croak:

- `/home/matt/repo/coding-with-files/t/task-state.t:396` (`plan tests => 3`) with `plan skip_all` at `:412`
- `/home/matt/repo/coding-with-files/t/task-state.t:437` with `plan skip_all` at `:448`
- `/home/matt/repo/coding-with-files/t/tasklayout.t:215` with `plan skip_all` at `:227`
- `/home/matt/repo/coding-with-files/t/phase-set-consumers.t:361` with `plan skip_all` at `:383`
- `/home/matt/repo/coding-with-files/t/phase-set-consumers.t:476` with `plan skip_all` at `:512`

These are outside the diff, so this is a sweep-completeness observation rather than a defect the diff introduces — but the diff is where the class was identified and where the general rule is now written down, and leaving five live instances means the next person to hit it learns nothing from the comment.

**3. Minor — the loose-branch terminator fix at `TaskState.pm:987-988` has no test.**

The diff changes two write sites ("All four write sites in this sub now carry it; two of them did not"). TC-48 covers the splice site and, incidentally, the strict replacement site. The `$loose` branch — a malformed in-section key line that is also the unterminated last line — is not exercised anywhere I could find in `t/`. It is a small surface and the code is a verbatim copy of the strict branch's expression, so the risk is low; but it is the one of the two changed sites with no red-then-green evidence behind it.

**4. Minor — `compare-capture.pl:36` unshifts `$o{root}/t/lib` onto `@INC` after the only thing that needed it was removed.**

`require CWFTest::Fixtures` is deleted at `:44` in this diff, and `t/lib` contains nothing but `CWFTest/Fixtures.pm`, so there is no shadowing hazard today. But it leaves a live-tree directory ahead of the pass-specific `--lib` on `@INC` — the precedence the comment at `:34` ("--lib FIRST") exists to protect — for no remaining purpose. Removing the line with the `require` would have been the tidier half of the same edit.

Nothing in the changeset inverts the correctness > maintainability > performance ordering, and the two harness changes that *do* fail closed (`compare-capture.pl:84-85` checking the `git ls-files` close, `nfr1-measure.pl:45-52` checking child exit status) are both correct and are the anti-fragile direction: a broken invocation now aborts loudly instead of being timed as a fast run.

```cwf-review
state: findings
summary: the comparison gate records "DIED" and "skipped" sentinels for validators and fixtures that never ran but asserts on none of them, so an environment without git yields identical empty captures in both passes and exits 0 as a clean gate
```