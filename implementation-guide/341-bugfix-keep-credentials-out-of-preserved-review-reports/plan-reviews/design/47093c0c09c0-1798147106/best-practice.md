<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 341
     Window start: 47093c0c09c0a3c9604d39cc086cd2377755adc4   Run key: 47093c0c09c0-1798147106
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; the same change as robustness-1; the names join the near misses (Correct)

I reviewed `./implementation-guide/341-bugfix-keep-credentials-out-of-preserved-review-reports/c-design-plan.md` as it stands now.

**What I read**
- Whole: `regular-expressions.md` in `~/analysis/perl-best-practices/best-practice-analysis/`, and `simplicity.md` and `validation.md` in `~/analysis/software-design-best-practice/best-practice-analysis/`.
- Code: `fix_clear` and `fix_region` in `./.cwf/lib/CWF/Privacy.pm`.
- Requirements: only FR4 to FR6 and the acceptance criteria near AC2, in `b-requirements-plan.md`.
- Not opened: every other file in the listed sources (including Go, Postgres, requirements, product development, agentic-saas and the Claude Code material). This is not a review against them.
- Not read: the supplied history of `phases.md`, which the plan cites only for status values.

**Earlier findings, checked in the current text**
- Last round's finding (a file path counting as a key run) is applied in D3: a key run must now also hold a digit. The new near-miss sample is mentioned only through "no near miss" in the measurements, so the testing plan needs to name it.
- The requirements-phase finding (the END-line near miss) is in AC2.

**Consistent with the sources**
- D3 keeps a single forward pass, and the constraints keep run time in proportion to length (`regular-expressions.md` #169).
- Dropping the escape list from D2 removes a part (`simplicity.md`, "The Best Part Is No Part"). The finding below is about the claim that replaced it.
- `fix_report`'s bounded repeat has a stated reason, and it refuses when the limit is reached.

## Findings

1. **Three more prefixes occur inside ordinary identifiers**
   - **Plan:** D2 now matches a prefix anywhere. It says an ordinary word can hold only `sk-admin-`, so only the four `sk-…-` kinds must also hold a capital and a digit.
   - **Problem:** that claim is wrong for at least three other rows of the table. Each of these lower-case names meets its row's minimum:
     - `weighs_against_the_other_option` holds `ghs_` plus 24 allowed characters.
     - `disk_live_deployment` holds `sk_live_` plus 10. Words ending in `rk`, such as `network_live_…`, reach `rk_live_` in the same way.
     - `nginxapp-deployment-production` holds `xapp-` plus 21.
   - **Effect:** part of the name is replaced in the kept report, and D4 tells the owner to rotate a credential that does not exist. If the name is in the Author Response, a re-run of the preserve step refuses the report.
   - **Why the measurement misses it:** I searched this repository for these prefixes directly after a letter or digit, at the table's minimum lengths, and found no match. The 4501 baseline reports therefore cannot show the problem. Other projects' code names can.
   - **Conflict:** `regular-expressions.md` #159 (be specific about what must not match) and #170 (an unanchored match also hits longer words); `validation.md`, "Trace the Highest-Priority Scenarios Through the Design Before Building It".
   - **Fix:** for `ghs_`, the Stripe prefixes and `xapp-`, require a capital or a digit after the prefix. Correct the "only one of them" sentence, and add the three names to the near misses. "Or" is safer than "and" here: assuming random characters, about 1 in 70 Stripe secrets of 24 characters has no digit, but almost none lacks both. A name with a digit or capital after the prefix would still match. This needs no boundary or escape list.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: token prefixes now match anywhere, but ordinary lower-case names such as weighs_against_the_other_option, disk_live_deployment and nginxapp-deployment-production contain GitHub, Stripe and Slack prefixes and would be removed with a false rotate notice; requiring a capital or digit after those prefixes avoids it
```