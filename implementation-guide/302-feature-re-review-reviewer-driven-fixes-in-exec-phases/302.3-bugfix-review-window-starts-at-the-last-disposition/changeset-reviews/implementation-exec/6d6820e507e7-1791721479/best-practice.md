<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 302.3
     Review anchor: 6d6820e507e79b9cd04b38bf6b86c557cd28a240   Run key: 6d6820e507e7-1791721479
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Best-practice review: implementation-exec, task 302.3**

**What I checked.** I read the whole changeset (2,519 lines) and every source listed in `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-302.3/best-practice-context-implementation-exec.out`.

- **Perl:** all 21 files were read. I compared the Perl changes against them: `CWF::Common::status_records` and `status_record_class`, `context_records_of` for `credited`, and in `CWF::TaskState` the functions `latest_end`, `_letter_tip`, `_review_run_names`, `review_runs_unaccounted`, `_wf_named_keys` and the waiver `reason` grammar. Also step 0 in `security-review-changeset`, `refuse_task_record_gaps` in `checkpoints-branch-manager`, the disposition CLI rewrite, and the four test files.
- **Claude Code:** all 24 files plus both explainers were read. I compared the three one-line SKILL.md links and the new `session-hygiene.md` section against them.
- **Go and Postgres:** these directories were readable. I opened entries in each and found no Go or SQL in the changeset, so neither applies.

**Consistent with the sources.**
- Each new file and script has `use strict` / `use warnings` / `use utf8`, plus the project shebang.
- Regexes are anchored with `\A`/`\z`, the ASCII patterns use `/a` or `/aa`, and named captures (`%+`) are read only after a match succeeds.
- Writes are checked with `or $fail` / `or die`. The `warn` + `exit 1` in place of `die` is justified in a comment.
- `Getopt::Long` + `Pod::Usage` POD has been updated: the retired exit 4 is documented and not reused, which matches command-line.md #190 and documentation.md #178.
- Tests are written first and include many negative cases. The control-character, symlink and mode-000 cases follow testing-debugging.md #232/#233.
- The one `tie` in a test is commented and confined, which is the exception miscellanea.md #246 allows.
- The SKILL.md additions delegate to a companion doc rather than inlining detail. They add a guard against rationalising past the rule, matching skill-smells.md (Rationalization Loophole, Undelegated Detail). The cost is one line per skill, which session-token-economics.md treats as negligible.

**Findings (advisory, all low severity)**

1. **A no-op expression in a test helper.** `t/cwf-record-code-review-disposition.t`, the TC-L3 `$waive` closure, contains `artefact($scratch, ..., ($a{body} ? () : ()))`. Both branches are empty, so the term does nothing. A reader would assume `body` affects how the artefact is built, but it is actually appended afterwards. Delete the term. Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/miscellanea.md` #247; `documentation.md` #96.

2. **A test that cannot fail.** Same file, end of TC-L3: "latest_end gives the same tip with and without a reason". It feeds `end_reason` into records, but `latest_end` never reads that key and `waiver_record` in the producer never sets it. The assertion therefore holds whatever the implementation does. To pin anything, it needs to test the producer path (a waiver that carries `reason` still credits its end), or be removed. Source: `testing-debugging.md` #232/#234.

3. **A placeholder-and-strip trick with no comment.** `CWF::TaskState::review_runs_unaccounted` builds the family directory as `preserved_rel(family => $family, phase => 'x') =~ s{/x\z}{}r`. This only works because `'x'` passes `preserved_rel`'s `[a-z-]+` phase check. If that check is ever narrowed to known phases, `preserved_rel` returns undef. `s///r` would then yield `''` with a warning, and `_review_run_names` would treat the task directory itself as the family level, producing false reports rather than a failure. Either name the derivation (for example a `preserved_family_rel` in `CWF::Common`, next to `preserved_rel`) or add a comment explaining the dependency, and refuse on undef. Source: `miscellanea.md` #247/#248; `documentation.md` #95.

4. **Hand-written list idioms where core `List::Util` says the intent, and one repeated lookup.** `List::Util` is core and already used in this repo (`max` in status-aggregator, `any` in plan-mechanical-check, `first` in cwf-manage).
   - In `review_runs_unaccounted`, `my ($newest) = sort { $b <=> $a } grep { defined } map {...}` is a `max` (`builtin-functions.md` #112).
   - In `_letter_tip`, `!grep {...} @$cands` and `grep { $_ eq $root } @$marks` are `none`/`any` boolean tests (`control-structures.md` #73).
   - `_letter_tip` runs the same `grep { $_->{end} eq $tips[0] } @$cands` twice, once for `$cur` and again for `$tip`. Take it once with `first`, keep it, then walk the chain.

5. **The decline-reason set is exported as a mutable array, and membership is tested in two different ways.** `@DECLINE_REASONS` is `our` and exported. `cwf-record-code-review-disposition` tests membership with `grep { $_ eq $why } @DECLINE_REASONS`, while `CWF::TaskState` tests it through a private `%DECLINE_REASON` in both the writer and the reader. `modules.md` #225 prefers exporting a predicate (for example `is_decline_reason`) over the variable. That would give the set one membership test, and no caller could alter it. Exporting arrays matches existing practice here (`@REVIEW_STATES`, `@REVIEW_FAMILIES`), so the substantive part is the second implementation of the test.

```cwf-review
state: findings
summary: one test can never fail (latest_end ignores the waiver reason it varies) and another passes a dead empty-list term; the reviews-tree walk derives its family directory by stripping a dummy 'x' phase, which would silently scan the task root if phase validation tightens; minor List::Util and duplicated-membership-test cleanups
```