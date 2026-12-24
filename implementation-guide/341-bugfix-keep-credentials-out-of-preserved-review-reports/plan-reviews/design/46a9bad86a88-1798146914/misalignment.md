<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 341
     Window start: 46a9bad86a8821df3c5987c18f8235e772182468   Run key: 46a9bad86a88-1798146914
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; `fix_report` repeats both steps until the text settles, and a sample crosses the distance only once its paths are shortened (Correct)

**Scope checked.** I read the design as it stands against:
- the requirements
- `CWF::ReportPreserve::preserve_lens`
- `CWF::Privacy::fix_clear` and `fix_region`
- the record step and the POD of `review-report-preserve`
- the glossary's "preserved report" entry
- the affected parts of `plan-review.md` and `security-review.md`

The alignment entries whose condition is met are `docs/conventions/perl.md`, `docs/conventions/design-alignment.md`, `docs/conventions/cross-doc-references.md`, `.cwf/docs/conventions/hash-updates.md`, `.cwf/docs/conventions/standing-requirements.md` and the glossary.

**Set degradation.** The alignment set reports one defect: the `applies-when` of `central-template-pool` is truncated. Its visible part concerns templates and phase sets, which this design does not touch.

**Source history.** One of the three cited sources was supplied, `phases.md`. I did not open it, because the plan cites it only for status values. `CWF::Credentials` is new, so it has no history. The third was refused for its path shape. No finding depends on them.

**Last round's three findings are resolved in the current text**
- D5 now widens the meaning of `scanner-broken` in the message, the help entry and the comment. It correctly leaves the pre-loop scanner message alone.
- `copy-not-normalised` gains the credential reason and the new-round recovery in all three places that define it.
- `$fixed` is removed. A search still finds no call to it.

**What aligns**
- I found no existing credential matcher to reuse. `fix_report` wraps `fix_clear`, keeps its return contract and has two real callers.
- Leaving `fix_clear` unchanged is right, because `cwf-history-scrub`, `fix_region` and `fix_file` depend on it.
- D3's distance rule removes the per-layout list and adds no parallel of an existing helper.
- Reading the notice from the kept report fits the existing rule that the preserved copy is the authority.
- Hashes, core-only Perl and the glossary as the single home for coverage are all handled.

## Findings

1. **`fix_report` does not keep `fix_clear`'s idempotence contract, because path replacement shortens the gaps D3 measures**

   Where: Interface Design ("Idempotent as a whole"), with the order set in Component Overview (credentials first, then `fix_clear`) and D3's limit of 160 characters.

   `fix_clear` is documented as idempotent, and the preserve step relies on that: it cleans the kept report again and refuses any change. The new order breaks this. Credentials are matched on the raw text, then `fix_clear` replaces the repository root with `./` and the home with `~`, which shortens the text between key lines.

   Take a key quoted with an absolute `path:12:` prefix on each line, as grep prints it. This repository's task paths are long enough for such a prefix to pass 160 characters. If the prefix is just over 160 before replacement and under it afterwards, the first pass finds no group and the second pass does. There are two results:
   - **Placed by the hook:** the key is written to the task directory, then the preserve step refuses the copy as `copy-not-normalised` and the round is lost. FR2 is there to prevent that loss.
   - **First written by the preserve step** (an `error` lens): the report is staged with the key in it, because that route has no second pass.

   I derived this from the stated rule and the code; I did not run it. "Every sample is tested for it" would miss the case unless a sample has such a prefix.

   Fix: have `fix_report` run the credential function again on `fix_clear`'s output. The first pass still protects a token that contains a private term, and the second sees the final distances. Add a sample whose absolute-path prefix crosses 160 only before replacement.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: The design reuses the existing report-cleaning route well and last round's fixes hold, but matching credentials only before private paths are shortened breaks the cleaning step's idempotence: a key quoted with long absolute-path prefixes can be missed on the first pass and caught on the second, refusing the round
```