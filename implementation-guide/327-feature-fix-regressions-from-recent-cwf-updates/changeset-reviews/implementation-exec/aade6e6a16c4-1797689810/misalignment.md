<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 327
     Window start: aade6e6a16c4d1be2860dba688f1adc32b58267f   Run key: aade6e6a16c4-1797689810
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: no — the round-1 fixes hold (security clean); round 2 finds only local polish on them; reversal: none
- misalignment-1: applied — minor; `_closed_by_squash` reads the j- status with `CWF::TaskState::status_of_lines`, the shared at-commit reader (Correct)

## Misalignment review: Task 327, implementation-exec (fix round after ed6d60732bad-1797688836)

**Alignment set degradation.** The set's header shows `defects: 1`, because the `applies-when` for `central-template-pool` was cut short. `dropped: 0`. That entry matters only to `control`, which still works out the next phase through the existing `CWF::TaskLayout::next_phase` and is unchanged here. So the cut-short condition does not affect this review.

**Prior round.** I read the preserved report. Its marker names the misalignment lens. All five findings in it are fixed in this changeset:
- The agent-close texts now say "the next reviewed phase" throughout, and the wf-phase sentence now has the fixes as its subject and is wrapped like the rest of the file.
- The glossary `flag` entry and the POD and comment in `cwf-record-finding-resolution` now state the D1 rule for g-.
- `phase_closed` now takes the phase file name its callers already hold. It uses `CWF::WorkflowFiles::phase_letter_of` and `phase_stem_of`, with no hand-made directory listing. Both callers (`cwf-checkpoint-commit:111`, `control:158`) and `t/phase-closed.t` are updated, and a search found no other callers.
- The exec-size message uses `"$e"`, the same form as its two siblings, so the refusal's route is kept.
- The section on the old task-number rule is gone. No reference to it, to the cutover keys or to `_lens_corroborated` is left in shipped files (`CHANGELOG.md` and one test fixture aside).

**Checks that found nothing:**
- **Hash entries** (`.cwf/docs/conventions/hash-updates.md`): all 12 edited hash-tracked files have refreshed entries.
- **Reuse in the new subject check** (`cwf-checkpoint-commit:218-219`): it uses the existing `CWF::Common::capture_git` the same way `resolve_head_sha` does, and builds the expected subject with `CWF::TaskLayout::checkpoint_subject`, as the message on line 154 does.
- **`_closed_by_squash` (`Seal.pm`):** it reuses `_squash_mark`, `_blob` and `checkpoint_stem`. The hard-coded `j-retrospective.md` matches `Seal.pm:829`.
- **CHANGELOG:** the retired entry uses the `<!-- Note: ... -->` form that `backlog-manager` writes and parses.
- **Tests:** `git -C`, `core.hooksPath` and `XDG_CONFIG_HOME` are already used widely in `t/`.
- **`ActiveHours`:** the `// (... ? ... : next)` form reads fine and breaks no convention in `docs/conventions/perl.md`.
- **Other entries:** `git-path-output.md` does not apply, since `log -1 --format=%s` emits no paths. Nothing applicable in `cross-doc-references.md` or `design-alignment.md` is broken.

**Not counted:** `.cwf/docs/skills/security-review.md:1182` is now one line of about 135 characters, while the rest of the file wraps at about 85.

## Findings

1. **`_closed_by_squash` parses the phase status by hand instead of using `CWF::TaskState::status_of_lines`**
   `.cwf/lib/CWF/Seal.pm:738` decides whether the retrospective is Finished by searching for `/^\*\*Status\*\*: Finished[ \t]*$/m` anywhere in the file.

   The project already has a reader for exactly this case: `CWF::TaskState::status_of_lines` (`TaskState.pm:491-496`), whose comment says it is for files read at a commit rather than from disk. `cwf-exec-size:136` and the v2.1-to-v2.2 migration already use it.

   The shared reader looks only inside the `## Status` / `## Current Status` section (`$STATUS_SECTION_RE`). The hand-made regex accepts a `**Status**: Finished` line anywhere in the file. Since this check stands between a hand-made first commit and "closes every phase", it should read the status the way every other reader does.

   `Seal.pm` already calls into `CWF::TaskState`, so switching adds no new dependency. Fix: compare `CWF::TaskState::status_of_lines([split /^/m, $blob])` with `'Finished'`.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the squash-closure check finds the retrospective's Finished status with its own whole-file regex instead of the shared section-scoped status reader that other at-commit readers use
```