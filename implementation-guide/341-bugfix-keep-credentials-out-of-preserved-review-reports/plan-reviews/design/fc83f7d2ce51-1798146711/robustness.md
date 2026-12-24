<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 341
     Window start: fc83f7d2ce5109888b66012592a2f46a631cdec0   Run key: fc83f7d2ce51-1798146711
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; each run of key text is judged by its own distance to a marker, so the part after a gap is joined to END by itself; idempotence is claimed for the whole of `fix_report` and tested on every sample (Correct)
- robustness-2: applied — important; no list of headers is kept: anything short may stand between a marker and key text, which takes in any header, a carriage return and the checksum line (Correct)
- robustness-3: applied — minor; the boundary now applies only to the short prefixes, with the escapes accepted (Correct)

I read the design, its requirements, the changeset, and the code it plugs into: `fix_clear` and `fix_region` in `CWF::Privacy`, `preserve_lens`, the hand-back path in `CWF::ReviewCapture`, and the loop in `review-report-preserve`.

These parts hold:
- Both writers refuse before writing when the cleaning function returns undef, so D5's failure route is real.
- A fault that escapes at hand-back is caught, and the preserve step retries from scratch.
- Reading the notice from the kept report survives a re-run.
- D1's rejection of putting this inside `fix_clear` is correct: `cwf-history-scrub` calls that function in three places.

The problems are in the private-key walk (D3) and in the idempotence claim that the preserve step depends on.

I did not run anything. The findings are traced from the design's stated rules and the existing code.

## Findings

1. **An elided private key leaks its tail, and the second pass then refuses the round**

   Where: D3 "From BEGIN" and "From an END with no BEGIN before it"; Interface Design, "Idempotent: no placeholder matches a format".

   Take a key quoted with a gap: BEGIN, key lines, a line such as `...` or `[snip]`, more key lines, END. Reviewers often quote a key this way.
   - First pass: the BEGIN walk stops at the gap and is replaced. The END does have a BEGIN before it, so by the stated rule no backward walk runs. The lines joined to END stay in the report. FR3 covers them ("key material joined to a BEGIN or an END marker").
   - Second pass: the first pass has removed the BEGIN, so the END is now an orphan. The backward walk runs and changes the text.

   The preserve step makes that second pass. It re-cleans the kept copy's body and refuses `copy-not-normalised` if anything changes (`review-report-preserve`, lines 354-375). So the secret is on disk after hand-back, and the round is refused, against FR1 and FR2. The refusal text blames the Author Response, which is not the cause.

   "No placeholder matches a format" does not prove idempotence, because the walk depends on which other markers are present.

   Fix:
   - Define an orphan END as one not consumed by a BEGIN walk, rather than one with no BEGIN before it, and walk back from every such END.
   - State idempotence as a property of the whole of `fix_report`, credentials then `fix_clear`, since the preserve step re-runs that composition.
   - Have e- test `f(f(x)) eq f(x)` on every sample, including an elided key and two adjacent keys.

   Grade: Correct, important

2. **An unlisted header line after BEGIN leaves the whole key in place**

   Where: D3 "Pieces", the header lines `Proc-Type:`, `DEK-Info:`, `Version:`.

   If that list is the full set, a PGP private key block with a `Comment:` header stops the walk before any strong piece. OpenPGP also defines `Hash:`, `Charset:` and `MessageID:`. "With no strong piece, nothing is replaced" then keeps the complete key, and the END is not walked because a BEGIN precedes it. This fails open, silently, on an ordinary layout.

   Two nearby cases are also unstated:
   - A real carriage return at the end of each line (CRLF text) is not among the things "set aside", so it could stop a line from counting as a piece.
   - The PGP checksum line begins with `=`. It must count as a weak piece, or the walk stops just before END.

   Fix:
   - Pass over any `Name: value` line between a marker and its first material, instead of a fixed list. The strong-piece requirement already protects a BEGIN followed by prose.
   - Set aside a trailing carriage return, and say that a weak piece may start with `=`.
   - Add a `Comment:` key and a CRLF key to the samples.

   Grade: Correct, important

3. **The boundary rule misses a token that follows a percent or unicode escape**

   Where: D2 "Boundary".

   The character before a prefix may not be a letter or digit, except at the end of `\n`, `\t` or `\r`. In `token%3Dghp_…` or `\u003dghp_…` the preceding character is `D` or `d`, so an unencoded, full-length token is kept. FR7's "encoded value is not caught" does not cover this, since the token itself is not encoded.

   The boundary exists for short prefixes such as `sk-`. Long ones such as `ghp_`, `github_pat_`, `glpat-` and `sk_live_` hardly need it.

   Fix: either extend the exception to `%XX` and `\uXXXX`, or apply the boundary only to the prefixes that collide with ordinary words. If neither is worth it, name the miss in the glossary's list of limits.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
security: 1,2
summary: a private key quoted with a gap keeps the lines next to its END marker, and the second cleaning pass then changes the kept copy and refuses the round; a PGP key with a Comment header is not replaced at all
```