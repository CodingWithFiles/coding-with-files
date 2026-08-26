<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 255
     Plan revision: 7fb75ca661465f66df28d5beda6bcd95cdeb4222   Run key: 7fb75ca66146
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- F1 %lens_of already exists; drop the Common.pm bridge, pin with a test: applied in full, including the two-list agreement assertion. Common.pm leaves the changeset.
- F2 preference is not composition; union: applied — same finding as robustness 1 and security F5.
- F3 scope excludes the plan shape: applied — the record step extends to plan-review.md, which D6 is editing anyway.
- Not-findings on D1's continued value and on rejecting 'denominator = sections present': agreed and unchanged.

I have what I need. Confirmed against the codebase.

## Files read

- **In full**: `/home/matt/repo/coding-with-files/implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/c-design-plan.md`; `/home/matt/repo/coding-with-files/implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/a-task-plan.md` (declared written); `/home/matt/repo/coding-with-files/implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/design/20c5045173e1/improvements.md` (marker confirms `lens: improvements`).
- **`b-requirements-plan`**: reported as **absent from the enumeration** — not "no requirements", simply not given. Reviewed without it.
- **Read in part** (codebase confirmation, via `Read` with offset/limit and `grep`; I did not use `cwf-markdown-reader` — the reads were line-ranged and grep-shaped, not section-shaped): `.cwf/lib/CWF/TaskState.pm:1–20, 438–469, 550–565` plus a symbol grep; `.cwf/lib/CWF/Common.pm:302–364` (grep); `.cwf/scripts/command-helpers/security-review-classify` (`--expect` grep); `.claude/skills/cwf-testing-exec/SKILL.md` and `.claude/skills/cwf-implementation-exec/SKILL.md` (Prep/reconcile/catch-all lines); `.cwf/docs/skills/plan-review.md` (greps); `BACKLOG.md:6712–6756` (the source entry, including the candidate-fixes section D8 cites).

Prior-report check: F1–F4 are all applied in the current text; none re-raised below.

## Findings

### F1 — D8's "casing bridge" already exists, in the file that needs it (D8 "Vocabulary", Component Overview `CWF::Common.pm`)

D8 proposes that `CWF::Common.pm` "gains the lowercase-name → canonical-lens-heading bridge if one does not already fit there". One already exists, one screenful from the code that will consume it:

`/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm:556`
```perl
my %lens_of = map { lc($_) => $_ } @REVIEW_LENSES;
```

`lc` of each of the five lens headings is exactly `CWF::Common`'s `@CHANGESET_REVIEWERS` (`security`, `best-practice`, `improvements`, `robustness`, `misalignment`) — confirmed name-for-name at `Common.pm:302`. So the bridge is an identity on the vocabulary D8 wants, and it is already a lexical in `_collect_review_states`.

**Named alternative** (origin: the existing line above, not a new mechanism): hoist `%lens_of` to file scope beside `@REVIEW_LENSES` and let `review_complete` use it for both jobs — mapping a recorded roster name to its heading, and validating it (`exists $lens_of{$name}` is the roster check). That deletes the `Common.pm` edit from the changeset entirely: no new export, no new inter-module dependency (`TaskState.pm:1–11` does not currently `use CWF::Common`), no third artefact.

**The cost of doing that**, stated honestly: it makes `@REVIEW_LENSES` the validation authority rather than `CWF::Common`'s roster, which is what the misalignment reviewer asked D8 to fix and what `a-task-plan.md` success criterion 5 asks for. Two copies of the same five names remain (`TaskState.pm:442` and `Common.pm:302`) — the BACKLOG entry names this explicitly at `BACKLOG.md:6737–6742` and makes collapsing them part of candidate (1)'s value.

Cheaper way to get the single authority than a bridge: a test in `t/checkpoint-anchor.t` asserting `[sort map { lc } @REVIEW_LENSES]` equals `[CWF::Common::changeset_reviewers()]`. One assertion, no runtime coupling, and it converts D4/R3's "convention, not a check" into an actual check for the roster half. Deriving `@REVIEW_LENSES` from `changeset_reviewers()` by re-casing is the other option and I'd reject it: the headings are a parsing surface, and `Best-Practice` ceasing to appear literally in the file that parses it costs more in grep-ability than the deduplication is worth.

**Action**: drop the `Common.pm` bridge from the changeset; reuse `%lens_of`; add the two-list agreement assertion to `t/checkpoint-anchor.t` and say in D8 that this is where the shared authority is enforced.

### F2 — D8's precedence is override, not composition, and its only behavioural delta over D1 is a narrowing (D8 "Decision", R4, Validation § "Recorded denominator")

D8 says `review_complete` "prefers that recorded set as the denominator and falls back to D1's map". The entry it cites says something weaker: *"the map gives the expectation, the recorded line gives the evidence"* (`BACKLOG.md:6754`). Preference is not composition — under preference the evidence overwrites the expectation.

Trace what that preference can actually change. Every reviewing skill already records a `## <Lens> Review` section for every reviewer it *decided about*, launched or not:
- `.claude/skills/cwf-testing-exec/SKILL.md:79–80` and `.claude/skills/cwf-implementation-exec/SKILL.md:85` — bp not launched still records `error:` / `no findings: no applicable best practices`.
- both skills, `:100`/`:121` — a `missing:` line records `capture-absent`.
- both skills, `:130`/`:159` — the catch-all records `error`.
- D6 extends the same rule to the plan shape.

So for a skill that reaches its REDUCE, the recorded roster and the recorded section set agree, and both agree with the map. The recorded roster can therefore differ from the map in exactly one way: it omits a lens for which no section exists — which happens only when a skill deviated from its own instructions or died mid-record. In that case D1 alone reads the file **incomplete** and D8-as-written reads it **complete**. That is the whole delta, it is a narrowing, and the design already names it as R4 while calling it a residual rather than the mechanism's only effect.

**Named alternative, compatible with the owner's both-mechanisms ruling**: make the roster corroborate rather than override. Denominator = `map ∪ recorded roster`. A roster that is a strict subset of the map does not shrink the denominator; the file simply reads incomplete, because roster/map disagreement is evidence of a partial run. Malformed/empty line ⇒ incomplete, unchanged. Absent line ⇒ map, unchanged.

Checked against the cases the design must pass: `g` — map `[Security, Best-Practice]`, roster the same, union identical, still completes (the fix survives). `f` with bp unlaunched — roster four, map five, union five, and the recorded bp section is terminal (`no findings: no applicable best practices`), so it still completes. `b`/`c`/`d` post-D6 — same. Union costs nothing on any case in § "Validation" and deletes R4.

**Trade-off**: under union, D8 can never silently correct a map that has gone stale — a future skill that genuinely narrows its MAP without updating the map produces incomplete files until the map is edited. That is the fail-wide direction, and it surfaces the drift instead of absorbing it. Under preference the same mechanism silently absorbs both a stale map and a broken run, and the predicate cannot tell them apart. For a predicate that gates a security review window, visible fail-wide beats silent self-correction. This also lets D8 keep the evidence value the owner wanted while removing the one property that makes the recorded line self-certifying.

**Action**: restate D8's decision as union-with-the-map, delete R4 (or reduce it to "a roster naming *more* than the map widens the denominator", which is harmless), and amend the Validation block — the two subset cases become "incomplete", not "complete on the recorded two".

### F3 — D8 is scoped to the two exec skills, excluding the one shape where the roster is genuinely conditional and unexplained (Component Overview lines 252–254, R3)

Component Overview gives the D8 record step to `cwf-testing-exec` and `cwf-implementation-exec`. `.cwf/docs/skills/plan-review.md` is listed as gaining D6 only, and D8's text does not say why `b`/`c`/`d` are excluded. Those phases have the same conditional fifth reviewer (`plan-review.md:379` already computes the `--expect` list, and `b`/`c`/`d` files already carry a `## Task Reference` block — confirmed in this plan file at lines 4–9), so the exclusion is not a structural one.

Consequence for R3: "Narrowed by D8 … drift is possible only for phases relying on the map fallback" overstates the coverage. Three of the five review-bearing phases rely on the fallback permanently under the current scope.

**Action**: either add the record instruction to `plan-review.md` — it is one line in a file D6 already edits, so it rides the sanctioned hash update already budgeted in Constraints, i.e. near-zero marginal cost — or state in D8 that plan phases deliberately keep the map only, and correct R3 to say drift persists for `b`/`c`/`d`.

## Not findings

- **D1's map earns its place alongside D8.** It is the only expectation available for every wf file written before this task, and for any run that dies before its REDUCE writes anything. Neither case has a roster line, and neither can be judged by evidence that does not exist. Keeping it is correct.
- **The one-entry override map** is still the smaller change and the rationale is now correctly rested on change size, not fail direction. No further reduction available: a phase→lens map in `CWF::Common` (BACKLOG candidate 1's literal wording) would be a larger change for the same behaviour, and it is not needed to get the shared-name authority — F1's assertion gets that more cheaply.
- **"Denominator = the sections present"** is the obvious smaller alternative to both mechanisms and it loses: `BACKLOG.md:6733–6735` and `t/checkpoint-anchor.t` TC8 pin that a phase which died before writing any section would score 0-of-0 = complete. The design is right to keep the denominator external to the measured file, and D7 is right to protect that sentence in the POD. Not proposed.
- **D6** remains the right place to fix the plan-shape gap — record side, not denominator side.

```cwf-review
lens: improvements
state: findings
summary: D8's casing bridge already exists as %lens_of at TaskState.pm:556 (lc of the lens headings is exactly CWF::Common's roster), so the Common.pm edit can be dropped and replaced by a two-list agreement assertion in t/; D8's "prefers the recorded set" is override rather than the entry's composition, and its only behavioural delta over D1 is to narrow a record whose skill deviated — union-with-the-map costs nothing on any Validation case and deletes R4; and D8 is scoped to the exec skills only, leaving b/c/d on the fallback despite plan-review.md already computing --expect and being edited by D6 anyway.
```