<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 305
     Window start: 72a414c8e6c9bf6a99fa8f0c5a9294bd20683d21   Run key: 72a414c8e6c9-1794476532
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- best-practice-1: dropped — cosmetic comment placement with no effect on behaviour or a reader's understanding of either block; moving it would edit a hashed script after the round and reopen review for a comment.

Lens: best-practice. Wf step: implementation-exec. Prior round: `014aa7f73d4d-1794472026`. I read that report in full, and its marker names this lens.

**Sources.** I enumerated and read all six listed directories. This window changes three Perl files (TaskState, Common, ArtefactHelpers), the changeset producer, the hash manifest, the f- wf file and one test.
- perl: I read `error-handling.md` 140–219 and `code-layout.md` 30–44. I also grepped `documentation.md` and `code-layout.md` for comment guidance.
- claude-code, golang, postgres, requirements: listed but not applicable. The window has no skill or agent prose, no Go, no SQL and no requirements text.

**Prior round.** best-practice-1 is fixed. `_at_limit_die` (TaskState.pm line 239) now uses a plain `die` with no trailing newline, so the TaskState location is kept. That is the remedy `error-handling.md` 153–159 prescribes for a module's own invariant. Precedence is correct: the inner `die` takes only its string inside the parentheses.

**Checked and consistent:**
- The ArtefactHelpers and Common comment edits now match the new behaviour (HEAD is read before E is built). Neither comment is stale.
- The producer reads `head_commit` once into `$round_head` and passes that value to the marker. One read, one name.
- The new test assertion follows the style of its subtest: `in_repo(...)[0] == 0 or die`, then `is(... undef, ...)`. It tests the E-filter exemption that the move relies on. Calling the private `_committed_since` again is acceptable, because last round added a check through the public `limit_decision`.
- The `// die` inside `die(...)` keeps a one-line idiom that `code-layout.md` (12) allows.

## Findings

1. **The HEAD-read block separates the private-index lead comment from the code it describes.**
   - Where: `.cwf/scripts/command-helpers/security-review-changeset` lines 559–567. The existing comment "The probe has its own name, so it can never replace a real run's index." was the lead comment for `my $private_index = ...`. The new `$round_head` comment and statement now sit between the two. Read top-down, the probe comment now heads the HEAD read.
   - The new block also sits inside the "The private index (Task 295)" banner section, though it is not about the private index. Its position (before the copy) is required, but its grouping is not.
   - Source: perl `code-layout.md` (13), "Code in paragraphs … optionally a lead comment per paragraph", and `documentation.md` (91), "Group comments to match the code's structure".
   - Suggestion: move the probe comment down to directly above `my $private_index`. Optionally, put the HEAD read just above the banner, which keeps it before the copy.
   - Low priority, cosmetic.

Files reviewed:
- /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-305/security-review-changeset-implementation-exec.out
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset

Sources cited:
- /home/matt/analysis/perl-best-practices/best-practice-analysis/error-handling.md
- /home/matt/analysis/perl-best-practices/best-practice-analysis/code-layout.md
- /home/matt/analysis/perl-best-practices/best-practice-analysis/documentation.md

```cwf-review
state: findings
findings: 1
summary: the new HEAD read in the changeset producer was inserted between the private-index lead comment and its code, so the probe-name comment now heads the wrong paragraph; last round's croak-for-own-invariant issue is fixed
```