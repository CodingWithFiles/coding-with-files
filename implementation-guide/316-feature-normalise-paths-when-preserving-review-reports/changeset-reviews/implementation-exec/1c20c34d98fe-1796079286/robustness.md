<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 316
     Window start: 1c20c34d98fe054084dc33ea51a1e0b828f245b8   Run key: 1c20c34d98fe-1796079286
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- robustness-1: applied — the rewrite now repeats until nothing changes (capped at 8 passes), so it is idempotent: a location glued to the scratch parent is rewritten on the first call, and the raw-copy check cannot falsely refuse a normalised copy. The stated exception is gone; its test now asserts the full rewrite (Correct)

## Robustness review: Task 316 implementation-exec changeset

**What I checked**

- **`private_locations` fails closed.** It refuses `location-undetermined` when there is no root or the root is `/`, when the scratch parent cannot be derived, when there is no passwd home or it is relative, and when realpath fails. Empty literals are skipped. A home of `/` warns and skips rather than adding a dashed `-` literal that would match everywhere.
- **The rewrite works on bytes throughout.** `capture_cmd` returns raw bytes and `getpwuid` gives bytes, so a non-ASCII root cannot slip past an octet match.
- **Rule order in `normalise_paths`.** Rules are sorted longest first, with repo before scratch on a tie, so at any start position the longest literal wins. The scratch literal starts before the dashed home inside it, so it is taken whole. The boundary rules let the `-` follow a dashed home, which is the over-match the plan already accepts. Trailing-slash homes are covered by the realpath spelling.
- **Helper flow.** `@to_preserve` uses the same findings/error filter as the main loop. So `$locs` is always defined where the `preserved` branch and `preserve_lens` use it, and the optional argument cannot skip the rewrite. `body_bound` returning undef refuses `source-diverged` without dying. A zero-length region is handled.
- **Hook path.** In `_preserve_at_capture`, `location-undetermined` becomes a one-line warning and the REDUCE preserves the lens later. It never blocks hand-back.
- **Summary length.** `<repo>` is longer than a very short root such as `/app`. But it is used only when nothing follows the root, and any over-cap result falls back to "report path, no summary". That is fail-safe.
- **`encode_project_dir` move.** No caller still imports it from `CWF::ActiveHours`.
- **The rest of the diff** is redaction of historical prose (BACKLOG, CHANGELOG, old phase files). It has no robustness impact.

## Findings

1. **The raw-copy check re-normalises text that is already normalised, but the code says no call site does this.** In `review-report-preserve`, the new `preserved` branch compares `normalise_paths($region, $locs) ne $region`. `$region` comes from a hand-back copy that `preserve_lens` has already normalised, so this is a second pass. `normalise_paths` is not idempotent in one case, and `t/report-preserve.t:360` pins it: a scratch parent immediately followed by another `/`-leading location. On the first pass the second location is blocked because the lookbehind sees a name character. On the second pass it follows `<scratch>`, and `>` is not a name character, so it matches. The test description at line 360 says "which no call site makes", but the helper's check is exactly such a call site. When it fires, a correctly normalised hand-back copy is refused `source-diverged` with "holds a path that is not normalised". The suggested fix, a new round, repeats the refusal if the reviewer quotes the same text again. The trigger is rare and the outcome fails closed, not a leak. Even so, the code contradicts its own stated invariant. A later change that relies on that invariant would inherit the gap. Two fixes would work:
   - make the lookbehind treat a preceding `>` from `<scratch>` like a name character, which makes the function idempotent;
   - or correct the test description and the helper comment to name this call site, and record the false refusal as accepted.

Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the check that refuses an unnormalised hand-back copy re-normalises text already normalised, and the one pinned non-idempotent case (a scratch path directly followed by another private path) then falsely refuses a clean copy, contrary to the test's claim that no call site makes a second pass
```