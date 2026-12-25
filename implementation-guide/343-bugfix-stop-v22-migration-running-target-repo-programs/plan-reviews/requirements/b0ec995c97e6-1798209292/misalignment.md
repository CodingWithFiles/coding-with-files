<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 343
     Window start: b0ec995c97e6e48155e68fd1b8a4cfb57c7e2df4   Run key: b0ec995c97e6-1798209292
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; both cases are in FR4's table: an untracked file is refused, and a mode-only change that is not staged is accepted, as the write keeps the mode on disk and no work can be lost (Correct)

I checked the plan as it stands now against the alignment set, the backlog entry, `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`, `.cwf/lib/CWF/Common.pm`, `t/migrate-v21-to-v22.t` and `README.md`.

**Alignment set:** 18 entries, 0 dropped, 1 defect (a truncated `applies-when` on `central-template-pool`). The plan touches no template, so the defect does not affect the result.

**Previous round:** the fixes for all three of last round's findings are in the plan.
- FR3 now covers a local repository that is read.
- FR4 says it extends the byte comparison that already exists.
- The git range is cited to `README.md`, whose Prerequisites line states it.

**What aligns:**
- `.cwf/docs/conventions/standing-requirements.md`: the block, the trade-offs and the strikes line are present.
- The plan's new terms ("target program", "surveyed call") clash with no glossary heading.
- FR4 extends `paths_differing_from_head` rather than adding a second mechanism. That helper always reports a committed symlink as differing. The existing test at `t/migrate-v21-to-v22.t` lines 271-276 requires such a link to be accepted, and AC5 keeps that test, so this case is covered.
- FR1 to FR3 repeat no existing helper. The per-call hook and file-system-monitor overrides elsewhere are precedents for design, not a shared facility.

## Findings

1. **FR4 and AC5 do not cover two refusals that only `git status` provides today**
   - Where: FR4, "judged by the committed bytes" and "changes today's behaviour in two cases"; AC5.
   - What is wrong: `changed_paths` (`migrate-v2.1-to-v2.2` lines 655-704) also refuses an untracked file that is not ignored, and a tracked file whose only change is its executable bit. Both come from the status records. The byte comparison that FR4 extends sees neither: `paths_differing_from_head` takes a list of tracked paths and treats modes 100644 and 100755 alike. If design replaces the status call with that comparison, both refusals disappear. FR4 says only two cases change, so this would break it. No test would fail, because the dirty-tree test covers edits, index flags, a link and a staged rename, but neither of these. I read the code and tests for this; I did not run them. The untracked case matters more, because `--write` creates `migrated` and `blank` records and could meet a file already at that path.
   - What to do: in FR4, say that an untracked, non-ignored file is still refused, and say whether a mode-only change is. Add a case for each to AC5.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: Extending the raw-byte comparison to all tracked files could silently drop two refusals that only git status gives today, for untracked files and for executable-bit changes; neither the requirement nor its tests mention them.
```