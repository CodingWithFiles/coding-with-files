<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 283.1
     Plan revision: 54120c09c315d8f75ecf520cd1ba7db81d029db1   Run key: 54120c09c315-1790326030
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 message-safety rule contradicts naming parts: applied — NFR4 now says only names that pass the part rule are printed; "by position" removed.
- 2 NFR5 bullets duplicate acceptance cases: applied — the stdin case moved into FR1, the dangling case into FR2's skip list; NFR5 keeps the reachability rule with its own acceptance.
- 3 design-sourced additions lack attribution: applied — the Goal names the parent's D10/D11 and TC-D/TC-I as sources, each lifted line is marked, and a narrowing is allowed where a contradiction is not.
- 4 NFR1 states no bound: applied — once-per-event bounds stated.

**Improvements review: 283.1 b-requirements-plan.md**

**Inputs.** I read the whole of the 283.1 `a-task-plan.md`. From the parent's structural map I read part of two files: `b-requirements-plan.md` L148-278 (FR8-FR10, NFRs, Constraints, AC) and `c-design-plan.md` L161-221 (D10, D11). There was no prior-round review and no change record, since this is the first round. For the plan-source histories, I judged I didn't need them for this lens and didn't read them. Source #2 was refused by the caller ("path shape"), and none of my findings depend on it.

**Codebase checks.**
- The repository has no `.githooks/`, `hooksPath` or run-parts code outside `implementation-guide/`.
- `CWF::Validate::Security::verified_paths` (Security.pm:205) and `CWF::ArtefactHelpers::compute_file_sha256` (ArtefactHelpers.pm:233) both exist, so NFR3's reuse claim holds.
- Local git is 2.43.0. Its `git hook run` executes a single hook per event, so git itself offers nothing that runs several ordered parts. I found no simpler mechanism already in the repository or git that the plan misses.
- The premise stands: the owner asked for the dispatcher by name.

**Findings**

1. **The message-safety rule in NFR4 is already guaranteed by FR1, and it contradicts FR1.** The bullet is "a part name is reported by its position, with control characters never echoed".
   - FR1 only lets through names matching two digits, a hyphen and `[A-Za-z0-9_-]`, and NFR4 only accepts git's own hook names. So every name the dispatcher could print is already free of control characters.
   - Reporting a part by its position also conflicts with FR1's "naming each one" and with the parent's FR8.
   - It carries the parent's NFR4 stack-line rule over to input that the part rule has already cleaned. It costs a test and a reporting path that nothing needs (R3).
   - **Fix:** delete the bullet, or change it to "only names that pass the part rule are ever printed". Under the plan's own rule ("where the two differ, the parent wins"), "by its position" is a defect as written.

2. **Two NFR5 bullets repeat acceptance cases that already exist.**
   - "A dangling or non-regular hook stops the install before any setting changes" is FR2's "dangling link → no change, warning".
   - "A part that exits without reading its input does not stop the dispatcher or the parts after it" is covered by FR1's "every part runs … later parts still run". The EPIPE detail is D10's mechanism, not a separate requirement.
   - **Fix:** fold both into the FR1/FR2 acceptance lists, as one added case each if they need to be tested explicitly. Keep only NFR5's first bullet (the old hook stays reachable until the new setting is written), which is genuinely new.
   - Trade-off: the requirements get shorter with no loss of coverage. AC1 already tests every FR acceptance case.

3. **Design detail has leaked into the requirements, and the plan's stated precedence doesn't cover it.** The goal says FR1-FR3 restate the parent and "where the two differ, the parent wins". Yet NFR4 and NFR5 add rules the parent requirements do not contain, all taken from D10/D11:
   - refusing a part with no manifest entry or an unreadable manifest;
   - accepting only git's own hook names;
   - the hostile-branch limit;
   - NFR5's reachability ordering.

   These are reasonable narrowings, but the plan says nothing about where they come from. As written, a later phase could read each one as a "difference" and therefore a defect.
   - **Fix:** cite the source inline, e.g. "(D10)" or "(D11 step 6)", so it is clear they narrow the parent rather than diverge from it. Alternatively, leave them in D10/D11, which already hold them, and have the NFRs point there. The inline citation is the cheaper option.

4. **Minor: NFR1 is not a requirement.** "Nothing is measured" states no constraint that could be violated. Either state a bound, e.g. "no part is run twice; each CwF part is hashed once per invocation", or drop the section.

Otherwise the plan is already close to minimal. FR1-FR3 match the parent's FR8, FR9 and the dispatcher half of FR10 almost word for word, and the scope follows the owner-signed decomposition.

```cwf-review
state: findings
summary: message-safety rule is already guaranteed by the part-name rule and contradicts naming failed parts; two reliability items repeat existing acceptance cases; design-sourced additions lack attribution
```