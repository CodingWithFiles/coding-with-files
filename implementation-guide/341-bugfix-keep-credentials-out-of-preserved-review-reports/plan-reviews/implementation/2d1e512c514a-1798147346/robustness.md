<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 341
     Window start: 2d1e512c514a864d8dffbad70bb92b5e321f76ef   Run key: 2d1e512c514a-1798147346
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; a placeholder whose kind is not in the table is reported as an unknown kind, so the notice survives; a case lists an issuer's name as a private term (Correct)
- robustness-2: applied — minor; the tests carry over every layout and near miss, and they and c- D3 are named as the authority; the prototype file measured is named (Correct)

I read the plan, its requirements and design, the changeset and last phase's robustness report. I traced the `fix_report` sketch against `fix_clear`, `_fix_args`, `normalise_paths`, `preserve_lens`, the loop in `review-report-preserve` and `cwf-privgrep redact`. I read the prototype in scratch but did not run it. Both findings below are traced from the code, not run.

Both of last phase's findings are carried into this plan:
- Every token must hold a capital or a digit after its prefix.
- Paths are shortened before the first credential pass.

These parts hold:
- **Settling:** the loop returns only when a credential pass changes nothing after a `fix_clear`. A report with a credential normally still costs one scanner run.
- **Refusal:** a credential fault, a broken scanner, or reaching the pass limit returns `(undef, $why)`. Both writers refuse on that before writing anything.
- **Leaks:** the fault's own text is dropped, so it cannot carry part of the report.
- **Existing callers:** `fix_clear` is unchanged for `fix_region`, `fix_file` and `cwf-history-scrub`.
- **Hashes:** all six changed shipped files are in the manifest, so "six changed files" is right.

## Findings

1. **A private term that is an issuer's name silently removes the rotation notice**

   Where: Step 3 (`fix_clear` runs after the credential step) and Step 4 (one notice "for each kind found").

   The placeholder is written first, then the scanner's `redact` runs over it. `redact` replaces each listed term that stands as a whole token. The kind names hold ordinary company names: AWS, GitHub, GitLab, Slack, Anthropic, OpenAI, Google and Stripe.

   Suppose an owner lists one as a private term, for example a client's name. `[credential removed: Stripe live secret key]` then becomes `[credential removed: <private> live secret key]`. The loop settles and the report is preserved. But `removed_kinds` returns only names from its table, so it finds nothing and Step 4 prints nothing. The credential is gone from the report, but the owner is never told to rotate it, which FR2a requires.

   Fix:
   - When a placeholder's kind is not in the table, have `removed_kinds` return a fixed word such as `unknown kind`. The notice is then still printed, and no report text reaches the output.
   - Add a case to `t/privacy.t` or `t/review-report-preserve.t` with an issuer's name as a listed term.

   Grade: Correct, minor

2. **Step 2 follows a prototype that the plan does not locate and that exists only in scratch**

   Where: Step 2, "following the prototype"; Step 1, the samples for `t/credentials.t`.

   The design's measurements (23 layouts, the near misses, the 70,000-line timing) come from a script in the task's scratch directory. That directory is outside git and can be cleared before the exec phase. Several copies are there, `proto.pl` to `proto4.pl` plus `proto4-old.pl`, and the plan does not say which one was measured. Some rules are spelt out only in that code, such as the exact form of the key's short last line with quotes, CRLF or escaped newlines. If it is lost or the wrong copy is used, the tested behaviour can regress unnoticed.

   Fix:
   - In Step 1, say that `t/credentials.t` carries over all the prototype's layouts and near misses, and its idempotence check.
   - In Step 2, name the prototype file. Say that c- D3 and those tests are the authority if it is gone.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: if a private scanner term is an issuer's name such as Stripe, it rewrites the credential placeholder and the rotate-this-credential notice is silently lost; and the key-matching code is to follow a prototype kept only in scratch, with several copies and none named, so its measured layouts should be carried into the shipped tests
```