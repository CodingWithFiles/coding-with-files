<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 302.6
     Review anchor: 748f231c37a964c0082a602dda673dc38c6b7cb4   Run key: 748f231c37a9-1791909881
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Improvements review of the round-6 fix diff (`paths_differing_from_head` in `CWF::Common`, the migration's `changed_paths` filter, a test, and hash refresh). No `prior_round_lens_review` input was supplied, so I had no previous round to compare against.

**What I checked**
- The rewritten `paths_differing_from_head` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm`, lines 515–540), compared with `staged_as_on_disk` and `argv_batches` in `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset`.
- The new `@read` filter in `/home/matt/repo/coding-with-files/.cwf/scripts/migrations/migrate-v2.1-to-v2.2` (line 440), compared with the shared layout constants in `CWF::Common` and the phase-name helpers in `CWF::WorkflowFiles`.
- The test addition in `/home/matt/repo/coding-with-files/t/migrate-v21-to-v22.t`. It reuses the existing `fixture`, `commit_all` and `run_m` helpers, with no duplication.

I did not re-raise the declined round-6 imp1 (sharing the hash-and-compare with `staged_as_on_disk`). The stated reason holds: the two compare against different baselines.

**Findings (advisory)**

1. **The migration hard-codes the review family set.** At line 440, `m{/(?:plan|changeset)-reviews/}` repeats the list that `CWF::Common::@REVIEW_FAMILIES` (Common.pm line 919) owns. `preserved_rel` and `$REPORT_TAIL_RE` (Common.pm lines 964–988) build their patterns from that list, and this script already calls `CWF::Common::preserved_rel(family => …)` at line 351. If a third family is added, its files would quietly drop out of the byte check. That check is exactly the gate this round narrowed to "files the migration and its closure gate read".
   - Reuse: build the alternation from `@CWF::Common::REVIEW_FAMILIES`, the same way `$REPORT_TAIL_RE` does (`join '|', map { quotemeta } …`).
   - The phase-file half of the same line could use `CWF::WorkflowFiles::phase_letter_of`, which the script already calls at line 283. But lines 265 and 279 open-code the same regex, so that half matches local practice. The family list is the part with drift risk (R1, R3).

2. **A second argv batcher with a different size.** `paths_differing_from_head` adds its own `splice @rest, 0, 200` loop. `argv_batches` in security-review-changeset (lines 1156–1164) already does this job for the same ARG_MAX concern, with a documented size of 256 ("256 paths at PATH_MAX stays inside Linux's ARG_MAX").
   - The repo now has two batch sizes for one limit, and only one of them is justified.
   - Cheapest fix: move `argv_batches` into `CWF::Common` (no net new code) and call it from both places. At minimum, use 256 and point to the documented rationale.
   - The counter-argument is that there are only two consumers, but the helper already exists, so this is reuse rather than a new abstraction (R3).

Nothing else in the diff adds avoidable code. The test and the hash refreshes are the minimum the change needs.

```cwf-review
state: findings
summary: the migration's byte-check filter hard-codes the plan/changeset review families instead of using CWF::Common's shared family list, so a new family would escape the check; the new 200-path batching repeats security-review-changeset's argv_batches, which uses a documented 256
```