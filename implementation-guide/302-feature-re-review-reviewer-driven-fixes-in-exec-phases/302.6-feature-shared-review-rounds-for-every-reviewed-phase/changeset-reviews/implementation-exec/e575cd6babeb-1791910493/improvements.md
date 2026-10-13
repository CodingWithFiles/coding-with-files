<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 302.6
     Review anchor: e575cd6babebd90cf5da5f129033e11cfed330b2   Run key: e575cd6babeb-1791910493
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

No prior-round report for this lens was supplied, so I reviewed the changeset as it stands.

What I checked:
- `.cwf/lib/CWF/Common.pm`: `@REVIEW_FAMILIES` (line 922), `$REPORT_TAIL_RE` (lines 988–991) and the new `$ARGV_BATCH` (line 516).
- `.cwf/scripts/command-helpers/security-review-changeset`: `argv_batches` (lines 1159–1164) and the script's `use CWF::Common` import list (line 154).
- The closure gate's scoping pattern in `.cwf/lib/CWF/TaskState.pm` (around lines 5465–5469).
- `changed_paths` in `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` (lines 434–477).

What reuses existing code and needs no change:
- **Review-family pattern.** The migration now builds its pattern from `@CWF::Common::REVIEW_FAMILIES` instead of hard-coding `plan|changeset`. `$REPORT_TAIL_RE` builds the same `join '|', map { quotemeta }` alternation. That is two uses of the idiom over one source list, under the Rule of Three. `$REPORT_TAIL_RE` itself can't be reused here, because the migration has to match everything under a review directory (including `round` files), not just report paths. Not a finding.
- **The "status shows it unchanged" message and `%in_status`.** These are new behaviour with no existing equivalent. `%in_status` is the least that stops a path being listed twice. Not a finding.
- **Test split.** The split into a separate fixture is the separate-assertions change from last round's best-practice review, and it adds no helper. Not a finding.

Finding:

1. **The argv batch size now has two homes (R2, R3).** This diff adds `my $ARGV_BATCH = 256;` to `.cwf/lib/CWF/Common.pm` (line 516), plus a comment pointing at `argv_batches` in `.cwf/scripts/command-helpers/security-review-changeset` (line 1162), which hard-codes the same 256. A comment that points at another copy is the sign of duplication: nothing but the comment keeps the two values in step. `security-review-changeset` already imports from `CWF::Common` (line 154). So `argv_batches` (4 lines) could move into `CWF::Common` as an exported sub:
   - `paths_differing_from_head` would loop over `argv_batches(@$paths)` and drop both `$ARGV_BATCH` and the cross-reference comment.
   - The script would add `argv_batches` to its import list and delete its private copy.

   The total line count barely changes and the rule ends up in one place. The cost is one more hashed file (`security-review-changeset`) needing a hash refresh. The f- file records this option as declined last round (imp2) on that cost. I'm raising it again because this diff is the one that creates the second named copy. The owner decides whether the extra hashed file is worth it.

```cwf-review
state: findings
summary: the 256-path argv batch size is now defined twice, in CWF::Common and in security-review-changeset's argv_batches, kept in step only by a comment; moving argv_batches into CWF::Common would give it one home
```