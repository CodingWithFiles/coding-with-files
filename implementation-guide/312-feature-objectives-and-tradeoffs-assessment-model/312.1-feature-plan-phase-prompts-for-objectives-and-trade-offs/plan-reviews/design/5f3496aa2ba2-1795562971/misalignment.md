<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 312.1
     Window start: 5f3496aa2ba2320e26951c4014828d6110cd341f   Run key: 5f3496aa2ba2-1795562971
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review: 312.1 design plan

I found one minor finding. Otherwise the design reuses what is already there.

- **Hashing and skills:** the prompt wording goes in the four phase docs. Those are recorded in `script-hashes.json` and the pool templates are not, so the design's split holds. Every plan skill already reads its phase doc at Step 5, so the claim that no skill needs changing is correct.
- **d- for chore and hotfix:** neither type has a c- symlink, so routing their existing-code answer through d- is right. Writing one line in the single pool d- that says which types it applies to keeps "selection, not specialisation" (`.cwf/docs/abstractions/central-template-pool.md`). A d- per type would break that.
- **b- `## Trade-offs`:** it is a separate section, so the splice and `plan-mechanical-check`'s `md_section` comparison of the standing block are not affected. It is also where the convention's "A task's own factors" bullet says such factors belong: in the task's requirements, below the block (`.cwf/docs/conventions/standing-requirements.md`).
- **Size basis:** DD5 reuses the edit-lines basis from `security-review.md` ("Counting basis and cap value") rather than defining a new one.
- **Tests:** DD6 extends `t/template-copier-standing-requirements.t` and reuses its existing `create_task` (which already takes `type`) and `section_of`. No other test or helper already checks for the banned strings, so nothing is duplicated.
- **Plan-time heuristics** (`.cwf/docs/dead-code-audit.md`): each new slot has a reader, either the author, the reviewers or 312.4's exec step. No consumer is missing and nothing duplicates existing code.
- **Supplied inputs:** the history for the first cited source was refused ("path shape"). It looks like the phase-docs directory, and I read those four files directly as they stand, so the review does not depend on it. The alignment set's `central-template-pool` entry has a truncated `applies-when`. I treated it as applying, because this change edits pool templates.

## Findings

1. **DD3 leaves `requirements.md`'s placement sentence out of date.** `.cwf/docs/workflow/phases/requirements.md` lines 12–18 say the standing block sits "above `## Functional Requirements`" and that "Your task's own requirements go beneath it, starting at `FR1`". Once DD3 adds `## Trade-offs` between the two, the second half of that is no longer true. DD3 only adds a new paragraph, and the "Existing code (from a-)" list says only that each phase doc "gains one paragraph". The result is two passages in the same doc that disagree about what follows the block. Fix: in DD3 and in the "Existing code (from a-)" entry for `requirements.md`, say that this sentence is amended to name `## Trade-offs` as the first section after the block. Do not leave it alongside the new paragraph.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: design reuses the hashed phase docs, the single template pool, the edit-line counting basis and the existing test helpers; one gap is that the requirements phase doc still says task requirements start right after the standing block, which the new Trade-offs section makes untrue
```