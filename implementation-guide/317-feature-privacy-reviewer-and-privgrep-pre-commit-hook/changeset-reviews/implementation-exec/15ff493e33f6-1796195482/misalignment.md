<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 317
     Window start: 15ff493e33f6ccbe9f38bf0f6d25b86a8701120d   Run key: 15ff493e33f6-1796195482
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — implementation-exec's direct-record paths, heading and invariant cover the Privacy section; test titles updated (Correct)
- misalignment-2: applied — testing-exec describes the three-lens set (Security, Best-Practice, Privacy) throughout, including its direct-record paths and classifier map (Correct)
- misalignment-3: applied — review_wf_file replaces _phase_file (Correct)
- misalignment-4: applied — code_review_disposition_get replaces the regex (Correct)
- step-back: no — round 3 reviewed the round-2 fixes and Part 3; the owner's security-1 decision scopes the acceptance ledger per project and adds revocation, extending the ledger design rather than reversing it; reversal: none

## Misalignment review: implementation-exec, Task 317 (round 2 fixes and Part 3)

I read the whole changeset and the alignment set. I checked these entries, whose `applies-when` this change meets: `hash-updates.md`, `perl.md`, `git-path-output.md`, `shell-hygiene.md`, `subagent-tool-selection.md`, `design-alignment.md`, `cross-doc-references.md`, `wf-phase.md`, `standing-requirements.md` and the glossary.

**Degradation:** the set's header shows `defects: 1` because the `central-template-pool` entry's `applies-when` was truncated. This changeset adds no template and does not touch the phase-set contract, so the truncation hides no check here.

**Prior round.** The previous misalignment report names this lens, and all five of its findings are applied:
- `sandboxing.md` now states the trust-file deny exception.
- `INSTALL.md` §4 describes both privacy hook parts.
- `cwf-privacy-check` validates through `project_privacy`/`_privacy_block` and reads blobs through `committed_blob`.
- `$ACCEPTANCE_LINE_RE` is now used by `acceptance_ledger_read`, and `acceptance_lines` is the one grammar the check, the accept tool and `cwf-privgrep` use.
- `end_guard_undo` decides and pushes under one `with_lock` using `checked()->{frame}`.

**What is aligned:**
- Every edited hash-tracked file has a refreshed entry, and the new agents and `cwf-review-round-discard` are registered.
- The agent names follow the `cwf-<lens>-reviewer-changeset` / `cwf-plan-reviewer-<lens>` patterns, and their grants and `effort` match their sibling agents.
- `confirm_typed` now replaces all three typed-confirmation copies; `read_tty_line` has no other caller left.
- `read_verdicts` uses `is_changeset_reviewer` instead of its own regex.
- The discard record reuses the migrated-record shape through a `kind`, and `discarded` rounds count in `_round_count`.
- The privacy step reuses `list_changed_files`/`list_untracked_files`.
- The test fixtures use `@REVIEW_LENSES` and the shared `copy_tree`.
- The new glossary anchors resolve, and the new Perl follows `perl.md`.
- Ref deletion matches the existing `checkpoints-branch-manager` form.

What remains: the two exec skills were only partly updated for the new lens, and the discard code rebuilds two `CWF::TaskState` readers.

## Findings

1. **implementation-exec Step 8 Prep still decides and records only four sections; the Privacy section is never recorded off the launch path**
   In `.claude/skills/cwf-implementation-exec/SKILL.md`, only the MAP bullet (line 119) and the on-main line (59) were updated. The rest of the step still covers the old set:
   - The heading (line 54) still reads "security + best-practice + three lens reviewers".
   - Prep #1 (lines 71–74, 88) is "the source of truth for **four** sections". Its count-0, unparseable and other-non-zero branches record Security plus Improvements, Robustness and Misalignment, and never `## Privacy Review`.
   - The Invariant (line 111) still says "every one of the five sections is always emitted".

   Why it matters: `expected_lenses` puts Privacy in the f set from Task 318 on, and `_judge_round` judges the union of the expected set and what was recorded. So for every later task, an f- phase that follows these branches as written reads partial, and its anchor does not advance. `t/exec-changeset-reviewers.t` TC-3 is still titled "names five reviewers". (alignment: `.cwf/docs/abstractions/wf-phase.md`, `docs/conventions/design-alignment.md`)
   Grade: Correct, important

2. **testing-exec still describes a two-reviewer phase, which contradicts the new g lens set**
   `%PHASE_LENS_OVERRIDE{g}` is now Security, Best-Practice and Privacy, but `.claude/skills/cwf-testing-exec/SKILL.md` was changed only by adding the exit 5/6 bullet and the MAP privacy bullet. It still says:
   - Gotcha 1 (line 16): "this phase's two-reviewer MAP is deliberate", "the two-lens set is the correct denominator", and that `implementation-exec` "launches five". It tells the model not to add sections, so it now argues against the very section the anchor needs.
   - Step 8's heading and opening (lines 52–54): "Two independent reviewers".
   - The on-main branch (line 57): appends only Security and Best-Practice.
   - Prep #1's empty and error branches (lines 71–72, 85): record only `## Security Review`.
   - The MAP count (line 98): "(0, 1, or 2 calls)".
   - The `--expect` note (line 137): "not both by default".
   - The classifier map (line 139): has no `privacy` entry.

   As with finding 1, a g- phase of Task 318 or later that follows these branches leaves Privacy unrecorded and reads partial. `t/exec-changeset-reviewers.t` TC-4 is still titled "testing-exec stays two reviewers". (alignment: `.cwf/docs/abstractions/wf-phase.md`)
   Grade: Correct, important

3. **`CWF::Privacy::_phase_file` re-implements `CWF::TaskState::review_wf_file` but drops its symlink refusal**
   `discard_plan` finds the phase file with its own `opendir` and the regex `/\A$letter-[a-z-]+\.md\z/`, then `read_bytes` it. `review_wf_file($task_dir, family =>, phase =>)` already does this job: it finds the wf file whose review MAP the family and phase name. It goes through `CWF::TaskPath::list_md_files`, and it refuses a symlinked file (`wf-symlink`) and an ambiguous match. The copy has neither guard, so a symlink named like the phase file is followed. `discard_plan` already holds `family` and `phase`, so the existing call fits as it is.
   Grade: Correct, minor

4. **The "an owner decision names this round" guard greps the phase file instead of using the disposition reader**
   `discard_plan` refuses with the regex `/^round \Q$key\E digest-of-round /m` over the whole phase file (f- deviation 3). `CWF::TaskState::code_review_disposition_get` is the parser for owner records. It returns `round`, a `verified` flag, and the `superseded` entries with their own `round`. The grep differs from it in three ways:
   - It misses a superseded waiver or re-review, because those lines start `superseded … round <key> digest-of-round`, not `round`.
   - It misses a re-review line with no `digest-of-round`. `$ROUND_LINE_RE` makes the digest optional, and `owner_round_record` accepts a digest-less re-review.
   - It matches the same text quoted anywhere in the file.

   Reading `round` and `superseded[].round` from the parser would keep exactly the rounds the owner's records name.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 4
summary: both exec skills still tell the orchestrator to record only the old lens sections on empty-changeset, on-main and error paths, so from Task 318 the now-required privacy section goes unrecorded and the phase reads partial; the round-discard code re-implements the phase-file finder without its symlink refusal and greps for owner decisions instead of using the disposition parser, missing superseded and digest-less ones
```