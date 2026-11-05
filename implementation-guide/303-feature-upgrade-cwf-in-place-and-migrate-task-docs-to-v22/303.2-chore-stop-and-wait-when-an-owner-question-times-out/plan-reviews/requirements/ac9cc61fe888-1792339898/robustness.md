<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 303.2
     Window start: ac9cc61fe8885c26fb0fd615cf3e8ae264ee87a6   Run key: ac9cc61fe888-1792339898
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Robustness review: 303.2 b-requirements-plan.md (round 2)

**What I checked.** I read the current plan, last round's robustness report, the install and upgrade laydown for `.claude/rules` (INSTALL.md:198-207 and the regenerate-symlinks step in `cwf-apply-artefacts` at :935-974), and how `cwf-manage` validate handles a recorded file that is a symlink (`cwf-manage`:1558-1560 hashes through the link, so a rule file registered at `.claude/rules/…` validates in an install).

**Round 1 findings, checked against the current text:**
- #1 (subagent and inform-only lines counted as sites) and #2 (inform-only ambiguity): fixed by FR3's ask-site definition.
- #3 (wrapped text): fixed by FR4's whitespace-insensitive matching and AC3's wrapped case. Where the rule sits relative to each ask no longer matters because the full rule lives in the always-loaded file.
- #4 (tool error or no tool): fixed by FR2's "No answer" clause.
- #5 (empty scan): fixed by NFR5 and AC3, which fail on an empty site list.
- #6 (phrasings with no search pattern): moot. The plan no longer finds sites by phrase search; d- lists them.

**New findings:**

1. **FR5 / NFR4: the hook is only required to fail closed. Nothing requires it to let an answered question through.** "Fails closed toward stopping" plus a hook that misreads the tool response (a schema change, a parse error, an empty-but-answered multi-select) would stop the agent after every answered question too. That breaks every ask site in the workflow, which is an R1 failure. Fix: add to FR5 that an answered question (including an explicit decline) passes through unaffected. AC4 should require the shipped hook's test to cover both cases: unanswered stops, answered passes.

2. **FR5 has no outcome for an inconclusive run.** The investigation depends on causing a real timeout, empty return or denial in a live session. If none can be produced, the run shows neither "can see" nor "cannot see", and AC4 cannot be met. Fix: state that if the condition cannot be reproduced, the result counts as "cannot". The evidence is recorded and the BACKLOG.md entry is written.

3. **FR1 / AC1: the rule file's name is not pinned, but install and upgrade only pick up `cwf-*.md`.** Both install paths (INSTALL.md:207, :299) and the upgrade step (`regenerate-symlinks` over `.cwf-rules/cwf-*.md`) link only files with the `cwf-` prefix. A rule file named any other way ships in the source tree but is never loaded in an install, and FR4's test, which runs in this repo, still passes. AC1 also covers only a fresh install, while parent task 303 is about upgrading in place. Fix: FR1 should require a `.claude/rules/cwf-*.md` name. AC1 should also cover an existing install upgraded through `cwf-manage`.

4. **FR3 / FR4: what counts as one site is not defined, so a file with several tempting ask sites passes with a single copy of the short form.** "A site on the FR3 list lacks the short form" reads naturally as a check per file. Fix: say whether the d- list and the test work per file or per site. If per site, the test should check that the short form appears at least as many times as the list has sites in that file, or tie each listed site to an anchor such as a section heading.

The rest is sound for robustness. FR2's trigger is complete, the owner-reply rule shuts out non-owner text, NFR5 fails on unreadable files and on an empty list, and FR6 with AC5 limits each ask-site edit to the added sentence.

```cwf-review
state: findings
summary: a fail-closed question hook has no requirement to let answered questions through, the hook investigation has no outcome when a timeout cannot be reproduced, the rule file name is not pinned to the cwf- prefix that install and upgrade link, and one short form can cover several ask sites in a file
```