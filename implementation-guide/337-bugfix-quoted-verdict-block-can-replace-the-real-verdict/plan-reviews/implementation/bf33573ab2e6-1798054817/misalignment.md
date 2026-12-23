<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 337
     Window start: bf33573ab2e6dc536ef854091467bee31d289c94   Run key: bf33573ab2e6-1798054817
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: declined — minor; as robustness-1 (Efficient). f- also changes the "Monotonic refusal" bullet in `security-review.md` and searches for "monotonic"

**Misalignment review: Task 337, d-implementation-plan.md**

The plan matches the existing abstractions. I read it whole and checked it against the changeset, `c-design-plan.md`, `SecurityReview.pm`, `ReviewCapture.pm`, the stop hook, and part of the hand-back hook and the classifier. I did not open the eight source-history artefacts, because the current files settled each question.

**What I checked**
- **Reuse:** no parallel implementation. `_read_verdict` replaces `_valid_verdicts` and keeps its opener pattern and its closing and state rules. `holds_verdict_fence` and `verdict_fault` rest on it. Both have specified callers in the capture gate, the stop hook and `classify_dir`.
- **Deletions:** a search of `.cwf`, `.claude`, `docs` and `t` found no live production caller outside the files the plan changes. (A few `.claude` paths were unreadable in the sandbox.)
  - `classify_message` is called only by `ReviewCapture.pm`, the stop hook and `t/security-review-module.t`.
  - `verdict_summary` has no caller.
  - `$CLASSIFIER` is otherwise named only in a `Common.pm` comment, which the plan covers.
- **Conventions that apply:**
  - `.cwf/docs/conventions/hash-updates.md`: hashes are refreshed in the same commit, and `fix-security` is used for permissions only.
  - `docs/conventions/perl.md`: the proposed `split /\n/, ..., -1` differs from the `split /^/` rule, but `SecurityReview.pm` is on the recorded exemption list in `CWF/Validate/PerlConventions.pm`.
  - `docs/conventions/cross-doc-references.md`: one home for the rule, with links from the other documents.
- **Parser independence:** staying separate from `CWF::MarkdownParser` is the recorded design, and the plan keeps the comment that explains it.

**Degradation:** the alignment set reports one defect, `central-template-pool (applies-when-truncated)`. This plan changes no template or phase set, so it does not affect the result.

## Findings

1. **The Step 5 search misses existing statements of the old rule**

   Where: Step 5, second item, and the `security-review.md` entry under "Supporting Changes".

   The search is the plan's check that nothing contradicting FR1 is left. Its pattern `last[- ](valid[- ])?block` does not match emphasised text, and both documents that state the old rule emphasise the word:
   - `./.cwf/docs/skills/security-review.md:951`: "the `**last**` valid block wins"
   - `./.cwf/docs/skills/cwf-agent-shared-rules.md:206`: "the `**last**` block is read as the verdict"

   Both are in sections the plan already lists, so they should be edited anyway, but the search would pass if either were missed.

   One further statement is neither clearly listed nor matched. `security-review.md:1000`, the "Monotonic refusal" bullet, says a report is refused when it would replace "a better one". Under D2 the test is whether a verdict fence is present, not which report is better: a stored report with a malformed block is kept over a later valid one.

   Fix: allow optional `*` around "last" in the pattern, add "monotonic" to the search terms, and name the "Monotonic refusal" bullet in the `security-review.md` entry.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the final search for leftover statements of the old last-block rule misses the ones written with bold text, and a bullet saying a stored report is kept because it is better is not listed for change
```