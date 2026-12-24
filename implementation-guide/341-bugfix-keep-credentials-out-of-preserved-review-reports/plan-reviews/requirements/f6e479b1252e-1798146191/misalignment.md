<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 341
     Window start: f6e479b1252e9734d760d7d6d3d752d9347a1ec9   Run key: f6e479b1252e-1798146191
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; the coverage list gets one home, the glossary entry, and the two documents that would contradict it are corrected; the cost is prose and two more recorded hashes (Correct)
- misalignment-2: applied — important; the report's own summary line joins the samples, and any copy CwF makes of report text must come from the cleaned text. The phase-file copy named here is the v2.1 review block; a v2.2 round writes none (plan-review.md, v2.2 step 6), so no second mechanism is needed. Corner case: stating it as "any copy comes from the cleaned text" covers a future copy without listing routes (Correct)
- misalignment-3: applied — minor; same change as improvements-1, and design lists the shared step's callers, history rewriting included (Correct)

I checked the requirements plan against the alignment set, the existing privacy and preservation code (`CWF::Privacy`, `CWF::ReportPreserve`, `review-report-preserve`), the glossary, `plan-review.md` § "3. Record" and `security-review.md` § Privacy.

**Alignment set:** the header shows `dropped: 0`, `defects: 1` (`central-template-pool`, `applies-when` truncated). That entry concerns templates and phase sets, which this plan does not touch, so I judge the effect to be nil.

**What is aligned**
- **No overlap.** A search of `.cwf/`, `t/` and `BACKLOG.md` for AWS, PEM, GitHub, Anthropic and Slack token shapes found nothing. The plan's claim that no existing step matches a credential holds as far as that search goes.
- **FR2 follows the existing pattern.** Replacing the value with a named placeholder is what `preserve_lens` already does through `CWF::Privacy::fix_clear`: locations become `<scratch>` or `~`, terms become their label.
- **FR5 fits that seam.** `fix_clear` replaces locations with or without a scanner configured, so the design can extend it without a second pass.
- **NFR4b matches current behaviour.** The preserve step already refuses with `location-undetermined` and `scanner-broken`.
- **The "same bytes" constraint is already recorded.** `review-report-preserve` states it: every body is "fixed one way".
- **Standing requirements.** The block reads the same as its source by eye, and the task's own trade-off sits below it, as `.cwf/docs/conventions/standing-requirements.md` asks.

## Findings

1. **FR7 updates one document, but two others own the statement it changes**

   FR7 and AC6 name only the privacy section of `security-review.md`. What a preserved report has replaced in it, and what is "Not covered", is defined in `.cwf/docs/glossary.md` § "preserved report", the entry this plan links as its own definition of "report". That entry says the bytes carry "one change: path normalisation" and lists "content private for other reasons" as not covered. `.cwf/docs/skills/plan-review.md` § "3. Record" says the committed bytes are unread "apart from one deterministic rewrite", and that anything a reviewer quoted is committed and published. The second is the text this task sets out to make untrue.

   As written, FR7 can pass while both shipped documents contradict it, and the coverage list gains a second home.

   Fix: have FR7 put the covered and not-covered list in the glossary entry, have `security-review.md` § Privacy point to it, and have `plan-review.md` corrected. Extend AC6 to all three. All are shipped documents; refresh the recorded hash of each one in the manifest in the same commit (`.cwf/docs/conventions/hash-updates.md`).

   Grade: Correct, important

2. **The review block's `Summary:` line is a second committed copy, and no criterion covers it**

   `plan-review.md` § "3. Record" says the existing rewrite also feeds the review block's `Summary:` line, which is committed in the phase file. A reviewer who quotes a credential in its summary therefore reaches git by two routes.

   The plan is unclear on the second route. FR1 covers only the report. "Not in scope" excludes phase files. NFR4a says nothing CwF commits contains the credential. AC4 tests only stdout, stderr and logs. A design could satisfy every AC with a check placed only on the report write, and lose the parity the existing mechanism has.

   Fix: say in FR1 or NFR4a that the reviewer's summary, wherever CwF prints or commits it, is cleaned the same way as the report. Narrow the exclusion to phase-file text the author writes. Add a sample in the verdict block's `summary:` line to AC1 and AC4.

   Grade: Correct, important

3. **FR7 fixes a reach that "Not in scope" leaves to the design**

   FR7 requires the document to say "the inspection covers reports only". The first "Not in scope" item lets the design's mechanism reach commits or phase files at no added cost, provided it says so. The second case is likely: `fix_clear` is shared by `fix_file` (which rewrites a round's files), `fix_region` (the Author Response) and `cwf-history-scrub`. Extending it, the obvious reuse, would make FR7's required sentence false.

   Fix: word FR7 as "and says what the inspection reaches". Also have the design list `fix_clear`'s callers and state the effect on each, history rewriting above all.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
security: 2
summary: a credential quoted in a reviewer's summary line is also committed in the phase file but no criterion tests it; the glossary and plan-review doc would still say quoted content is published unchanged; the required "reports only" wording may be false if the shared cleaning code is extended
```