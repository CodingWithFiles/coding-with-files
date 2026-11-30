<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 315
     Window start: 479e29b70227e2c8b2f110c27c930acc9a03afe7   Run key: 479e29b70227-1795972509
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — `&` beside `<` or `>` no longer splits; the fixture has the four forms; e- TC-7 names them; full re-extract and re-analysis; bash:other fell from 11,153 to 3,545 and the primary candidates did not change (Correct)
- robustness-2: applied — the reference now holds both `workflow-manager gate` calls and `cwf-set-status` (15 calls); pass 2 re-run; the unmeasured explanation is removed (Correct)
- robustness-3: applied — Finding 1 quotes the prescribed chain and marks the `cwf-manage validate` in two rows as observed, not prescribed; the currency paragraph says the same (Correct)
- robustness-4: applied — work-gap N = 3 was run and tabled (Correct)
- robustness-5: applied — each sequence is split at its own helpers' date (the cbm-only rows predate the corpus); the `git log -S` method is recorded as a deviation with its limit (Correct)
- robustness-6: applied — Finding 2 now lists skill calls (Correct)
- step-back: no — the findings correct the record and the splitter; the method, the primary gap rule and the recommendation stand; reversal: none

## Robustness review: Task 315 exec changeset (fix round)

**What I checked.** I checked the rewritten f- record against its stated method and counts. For context I read the scratch `extract.pl`, `analyse.pl`, `reference.tsv`, `names.tsv`, `make-fixture.pl` and the aggregate `sensw-1.txt`. I also read the skill text the record cites: `retrospective-extras.md` and `cwf-retrospective/SKILL.md`. I created no files.

**What holds up:**
- All seven prior-round robustness findings are applied as stated.
- Every candidate-table rate reconciles: rate = occurrences × median turns saved / skill runs.
  - `cwf-retrospective` has 227 runs (209 + 18). For example, 166×2/227 = 1.46, 24×10/227 = 1.06 and 76×3/227 = 1.00.
  - `cwf-new-subtask` has 26 runs: 13×2/26 = 1.00 and 23×1/26 = 0.88.
- The Share column fits median turns of 20 and 4 for those two skills.
- 5,804 + 19,576 = 25,380, which is 22.9%.
- The six threshold rows match the sensitivity row "6 (794)".
- `sensw-1.txt` confirms 3 passing at work-gap N = 1, and they are the cbm core rows.
- The caller-audit claims check out: `checkpoints-branch-manager` is named in `session-hygiene.md`, `glossary.md` and `security-review.md`, and `context-manager inheritance` in `tools.md`, `plan-review.md` and `workflow-preamble.md`.
- The glue table matches `retrospective-extras.md` lines 206–252.
- The BACKLOG `$FIELD_CAP` reference (line 101, 200 characters) is correct.
- The 5,804 filter count marks a filter as "after a helper" when any earlier stage of the call is a helper, joined by `|` or `&&` (`analyse.pl:219-222`). So it is an upper bound on filters of helper output. The record's conclusion ("most filter other commands' output") holds in that direction.

## Findings

1. **The new lone-`&` split also breaks redirections, which inflates the shell figures; e- TC-7 will not catch it**
   - **Where:** `extract.pl:98` splits on any `&` that is not `&&`. So `cmd 2>&1 | tail` gives segments `cmd 2>`, `1` and `tail`, and `echo x >&2` and `&>file` split the same way. Each stray segment's head becomes `bash:other`, which `cls` classes as shell (`analyse.pl:169`).
   - **Effect:**
     - It inflates the opaque count (11,153) and the shell component shares.
     - It inflates Finding 3's "shell commands appear in 45.5% of turns": a turn whose only Bash call is `helper … 2>&1` counts as containing shell.
     - It adds a spurious gap unit per redirect in the all-component sweep, the contrast column Finding 2 cites ("nothing passes at N = 0–4").
     - The primary work-gap result is unaffected, because shell does not count toward that gap.
   - **Size unknown:** extract keeps head words only, so the size cannot be measured without a re-extract.
   - **Missing test:** the f- Step 3 deviation records the `&` split but not this effect. The fixture has no `&` or redirect case, and the amended TC-7 adds only "a lone `&`".
   - **Fix:** do not split on `&` next to `>` or `<`. Add `2>&1`, `>&2` and `&>` cases to TC-7, then re-run. Or state the inflation as a known bias on Finding 3 and the all-component column.

   Grade: Correct, important

2. **The adherence reference leaves out prescribed helper calls, so "no retrospective run follows the prescribed order exactly" may be an artefact**
   - **Where:** the `cwf-retrospective` reference in `reference.tsv` has no `cwf-set-status`, and has only one `workflow-manager gate`.
   - **Why it matters:** the j- commit chain prescribes `workflow-manager gate --phase=j && cwf-set-status …` (`retrospective-extras.md:123-124`), and `cwf-set-status` is in the helper name set (`names.tsv:22`). A run that complies exactly would still score as extra or substituted.
   - **Unsupported:** the record's explanation ("the reference is long (13 calls), so small differences accumulate") is asserted, not measured.
   - **Fix:** complete the reference from the skill text and re-run pass 2, or label the adherence row as resting on a partial reference.

   Grade: Correct, minor

3. **"All of these are live in the current skill text" does not hold for the two threshold rows that contain `cwf-manage validate`**
   - **Where:** the 1.06 and 1.00 rows, and the chain quoted in Finding 1, run `cwf-version-bump > cwf-manage validate > cbm create`.
   - **Why it does not follow:** the skill places validate after the j- commit, before Step 8 (`retrospective-extras.md:141`). Step 9's bump is followed directly by Step 10's `create`. The record's own reference has the same order. So these rows record a validate re-run that the text does not prescribe at that point.
   - **Contradicts the glue table:** the controller glue table goes straight from `cwf-version-bump` to 10.1.
   - **Fix:** say these two rows include an unprescribed validate. Quote the chain in Finding 1 without it, or note that it is observed rather than prescribed.

   Grade: Correct, minor

4. **Finding 2 says the chain passes at "every work-gap N from 1 to 4", but N = 3 was not run**
   - **Where:** Finding 2 versus the sensitivity table (work gap N = 3: "not run"). There is no `sensw-3` output in scratch.
   - **Why it does not follow:** occurrences can only grow with N, but the median turns saved, and so the rate, need not. The rates already move with N: at N = 1 the core rate is 1.22, against 1.30 at N = 2.
   - **Fix:** write "at N = 1, 2 and 4", or run N = 3.

   Grade: Correct, minor

5. **The currency split applies one date per skill, and the dating method departs from d- without being recorded**
   - **Where:**
     - `reference.tsv` gives `cwf-retrospective` a single change date, 2026-04-26.
     - The record itself says the `checkpoints-branch-manager` calls are unchanged since 2026-02-14. Yet the cbm-only sequences are split at 2026-04-26 (155 and 141 runs "since the change").
     - d- Step 5 dates changes "from the checkpoints branch, or from the squash commit, with that caveat". f- used `git log -S`, which finds when a string's count changed, not when the prescribed order changed. Steps 5 and 6 list no deviation.
   - **Fix:** split each sequence at the date of its own helpers. Record the `git log -S` method as a deviation, with that limit.

   Grade: Correct, minor

6. **Finding 2 and the Method give different gap classes**
   - **Where:** Finding 2 says work components are "reads, edits, agents, questions". The Method bullet, and `analyse.pl:240`, also count skill calls.
   - **Fix:** add skill calls to Finding 2's list.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 6
summary: splitting Bash on a lone ampersand also splits 2>&1-style redirections into spurious shell components, inflating the reported shell turn share and the all-component sweep, untested by the amended case; the adherence reference omits prescribed helper calls; two passing retrospective rows contain an unprescribed validate yet are called live in the skill text
```