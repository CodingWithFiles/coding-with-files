<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 302.3
     Review anchor: 4fca795c87f8ada464b719f320a9dcabed5e4041   Run key: 4fca795c87f8-1791724092
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

One advisory finding: the "is this lens's report kept?" rule is now copied in a fourth place. Apart from that, the round-4 changeset follows every alignment entry that applies to it.

**Set degradation.** The set's header shows `defects: 1`: the `central-template-pool` entry's applies-when text was cut off at the length cap (`.cwf/docs/abstractions/central-template-pool.md`). The part that survives (templates, which files a task type receives, phase sets) is not met by this diff. I can't rule out that the cut-off tail would have applied, so a clean verdict on that entry would be incomplete.

**Entries checked (those whose condition is met)**
- `.cwf/docs/conventions/hash-updates.md`: three hash-recorded files changed (`security-review.md`, `CWF/TaskState.pm`, `security-review-changeset`). All three entries in `script-hashes.json` are refreshed in the same diff, and no permissions changed. Followed.
- `docs/conventions/perl.md`: the Perl edits add no non-core modules, backtick git calls or line-splitting idioms. `_round_agrees` now passes the `$lines` arrayref straight through instead of copying it, and nothing else in the function still uses the dropped `@lines`. Followed.
- `docs/conventions/design-alignment.md` (applies because `wf_run_key` became `_wf_run_key`): outside `implementation-guide/`, the only references left are the three in `TaskState.pm`. It is gone from `@EXPORT_OK`, its POD block became a `#` comment, and that matches how other private subs in the module (e.g. `_round_agrees`) are documented. Followed.
- `.cwf/glossary.md`: no new terms clash with it.
- Not applicable: shell-hygiene, tmp-paths, worktree-process, subagent-tool-selection, session-hygiene, the abstractions and metaphors, and cross-doc-references. The new comment names a helper and quotes its output; it is not a link to a document.

**Finding (overlap with existing functionality, advisory)**

1. `.cwf/scripts/command-helpers/security-review-changeset`, in `round_records`: the new `grep { $rec->{lenses}{$_} eq 'findings' || ... eq 'error' }` that decides which lens reports are owed is the fourth inline copy of the rule "a report is kept only for `findings`/`error`". The other three are:
   - `.cwf/scripts/command-helpers/review-report-preserve:211`, which owns the rule;
   - `.cwf/scripts/command-helpers/plan-round-resolve:594`;
   - `.cwf/lib/CWF/TaskState.pm:3757`.

   No shared predicate exists to reuse, so this doesn't reinvent a utility. But the bug this round fixes was exactly this rule drifting: step 0 assumed every launched lens's report is kept, while preserve never keeps a `no findings` one. Another unlinked copy keeps that risk alive. The new comment does name `review-report-preserve` as the authority, which helps a reader but won't catch the next drift. A small exported predicate next to `preserve_lens`/`preserved_state` in `.cwf/lib/CWF/ReportPreserve.pm`, or next to `@REVIEW_STATES` in `.cwf/lib/CWF/Common.pm`, used by all four call sites, would make preserve's rule the only copy. Whether that is worth it for this task, or belongs in the backlog, is the owner's call (R2/R3).

The test fixture change in `t/security-review-changeset.t` (`put_round` skips writing `no findings` reports) matches preserve's behaviour and follows the existing fixture style.

```cwf-review
state: findings
summary: which lens reports are kept (findings/error only) is now hand-copied in four places with no shared check, the drift that caused this bug; set degraded by one truncated entry
```