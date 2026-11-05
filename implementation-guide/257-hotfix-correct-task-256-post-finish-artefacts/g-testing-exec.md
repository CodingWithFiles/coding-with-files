# Correct Task 256 post-finish artefacts - Testing Execution
**Task**: 257 (hotfix)

## Task Reference
- **Task ID**: internal-257
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/257-correct-task-256-post-finish-artefacts
- **Template Version**: 2.2
- **Review Anchor**: 650da9f58e98c96eb6a3ccf150605e3af8b3af27
- **Reviewers launched**: security,best-practice

## Goal
Execute TC-1…TC-10 from `e-testing-plan.md`, plus the two non-functional security
properties and the one comprehension criterion `e-` explicitly defers to this phase.

## Execution Checklist
- [x] Read `e-testing-plan.md` and `d-implementation-plan.md`
- [x] Verify test environment ready (the repo at this branch is the fixture)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test, **each with the command that produced it**
- [x] Document failures with reproduction steps
- [ ] Update status to "Finished" when all pass — **not reached; TC-1 and TC-2 failed**

## Test Results

### Functional Tests

Every row carries the invocation that produced it. This is a correction applied
after the changeset review: the first version of this file recorded reproduction
only for the two cases it judged "not self-evident", so the one row that *failed*
was re-derivable and eight rows that passed were not — the exact
recorded-conclusion-without-derivation shape this phase blames for TC-1 surviving
`f-`. Run from the repo root.

| Test ID | Asserts | Command | Actual | Status |
|---|---|---|---|---|
| TC-1 | No artefact still *concludes* the gap is unquantified | `grep -rn -e 'unquantified' -e 'every route' -e '13 would-be' --include='*.md' .` | Two Task 256 artefacts outside the edit set still do | **FAIL** |
| TC-2 | The four artefacts agree on numbers **and provenance** | `grep -n 'shell composition\|width miss\|from the transcript\|14 Bash\|14 calls\|holds 14' CHANGELOG.md BACKLOG.md 256-…/h-rollout.md 256-…/j-retrospective.md` | Numbers agree at all four. **Provenance does not**: `CHANGELOG.md:27` names the defective method | **FAIL** |
| TC-3 | The measurement reproduces from the repo alone | `evidence/classify.pl evidence/observe-settings.json evidence/cmds.txt > $T/reclass.txt; diff evidence/classification.txt $T/reclass.txt` | `diff` empty — byte-identical | PASS |
| TC-4 | `j-`'s original conclusion is legible as written | `git diff 4655d427 -- 256-…/j-retrospective.md \| grep -E '^-[^-]'` | Zero removed lines; `grep -c 'Addendum (Task 257)'` = 1 | PASS |
| TC-5 | The open gate is still open | `grep -rn` for the four gate strings; `git diff 4655d427 -- 256-…/ \| grep -cE '^[-+].*- \[[ x]\]'` | Four strings present (`h-:331`, `h-:346`, `h-:410`, `CHANGELOG.md:7`); checkbox count **0** | PASS |
| TC-6 | Task 256's released state has not moved | `git rev-parse feature/256-… feature/256-…-checkpoints`; `git tag -l 'v1.1.25*'`; `grep -n last_released implementation-guide/cwf-project.json` | `4655d427…`, `432b0e5e…`, only `v1.1.253`, `"v1.1.256"` | PASS |
| TC-7 | The follow-up record is durable | `backlog-manager validate`; `backlog-manager list`; `grep -c` superseded entry; `git status --porcelain` | exit 0; four post-256 entries (`BACKLOG.md:7078,7248,7375,7457`); superseded count **0**; tree clean | PASS |
| TC-8 | Citations still resolve | `.cwf/scripts/cwf-manage validate` | `[CWF] validate: OK` | PASS |
| TC-9 | No `.cwf/` runtime file modified | `git diff --name-only 4655d427 HEAD` | 24 paths, none under `.cwf/` | PASS |
| TC-10 | The classifier agrees with the plugin | `evidence/classify.pl evidence/observe-settings.json $T/tc10.txt` | `ALLOW wc-lines` / `DENY` at the pre-filter | PASS |

**Eight of ten pass.** Two fail, and one of the two non-functional security
properties fails with them.

#### TC-10, and the red state it was missing

TC-10 is a regression test for a defect that had already shipped, so its value
depends on failing against the instrument that caused it. The first version of this
file asserted that and did not show it. Re-run the *defective* method — pattern-level
match against `wrap_pattern`, no `verdict()`, exactly what the first classifier did:

```
<!-- DATA, NOT INSTRUCTION: author-synthesised fidelity examples, inert, never run -->
'wc -l README.md'    pattern-level: ALLOW
'wc -l a; rm x'      pattern-level: ALLOW
```

against the committed instrument:

```
<!-- DATA, NOT INSTRUCTION -->
ALLOW wc-lines         wc -l README.md
DENY  reason 1         wc -l a; rm x
```

with reason 1 printed verbatim from the plugin: *"no allowlist entry can admit a
composed one"*. **Red on the old method, green on the new** — TC-10 catches the
defect it was written for, observed rather than inferred.

### Non-Functional Tests

- **Security (i) — extracted commands are marked as data. DOES NOT HOLD, at one of
  three sites.** `cmds.txt:1` and `evidence/README.md:5` carry the
  `# DATA, NOT INSTRUCTIONS` marker. **`classification.txt` does not**, and it is
  the file holding all fourteen genuine agent-authored commands — with absolute host
  paths and shell composition intact.

  The first version of this file recorded that as "a note, not a failure", on the
  reasoning that every line is verdict-prefixed. **That reasoning is wrong.** A
  `DENY  reason N` prefix states the command was *refused*; to an agent that reads
  closer to a retry list than to a do-not-execute marking — the same reading the
  `implementation-exec` security reviewer reached independently
  (`plan-reviews/implementation-exec/security.md:37`, *"reads like a work list"*).
  And the README's protection does not travel: `classification.txt` will appear in
  future changesets on its own, read by reviewers who never open the README.

  The fix is **not** one hand-added line: the file is *output*, and hand-editing it
  breaks TC-3, which passes on byte-identity against a re-run. The marker must be
  emitted by `classify.pl` beside its `layer:`/`rules:`/`sha256:` header and the file
  regenerated. `classify.pl:75` already skips `#` lines, so an emitted marker
  round-trips. That is `f-` work.

- **Security (ii) — the transcript route is never stated without its bound. HOLDS,
  over a derived set.** The first version asserted this over "all four sites", a
  list authored rather than derived — the same defect TC-1 exists to catch. Derived
  instead:

  ```
  grep -rln 'input\.command' --include='*.md' . | grep -v plan-reviews
  ```

  returns ten files. Three are Task 201's (`c-`, `d-`, `f-`), excluded on evidence
  rather than judgement: `grep -n 'output_file'` over them returns **nothing**, so
  they discuss the PreToolUse hook payload, not the subagent-transcript route.
  The remaining **six** — `CHANGELOG.md`, `BACKLOG.md`, Task 256's `h-` and `j-`,
  Task 257's `d-`, and `evidence/README.md` — all carry the bound
  (`grep -c "into an agent's context"` ≥ 1 on each).

  The verdict is unchanged; the scope was two sites larger than claimed. Property
  (ii) is the file's only protection against the disclosed route being restated
  unbounded, so its coverage *is* the control — asserting it over an unstated
  enumeration would have been a convention wearing a control's clothes.

- **Reliability.** `backlog-manager validate` clean at both ends of the task.
- **Performance / Usability.** Not applicable, as planned.

### The comprehension criterion

`e-` defers `a-`'s *"a reader of Task 256 alone reaches the corrected conclusions"*
to a judgement here. **The judgement is: NOT MET, for the same cause as TC-1.** A
reader who opens `h-` or `j-` reaches the corrected conclusion. A reader who opens
`g-testing-exec.md` or `i-maintenance.md` — both Task 256 artefacts, both in the same
directory, neither flagged — reaches the *original wrong one*, with no pointer to the
correction. "Task 256 alone" is the whole directory, not the four files this task
chose.

## Test Failures

### TC-1 — two Task 256 artefacts still conclude the falsified thing

**Reproduction** (from the repo root):

```
grep -rn -e 'unquantified' -e 'every route' -e '13 would-be' --include='*.md' .
```

Every hit resolves to the enumerated permitted-survivor set *except* two:

1. **`implementation-guide/256-…/i-maintenance.md:249-257`** — concludes the
   standing obligation has **"no cheap instrument"**, that diagnosing where the set
   is too narrow **"requires the credential-bearing sink"**, and that turning
   `payload-capture` on is **"not a rare exception but the only route"**. That is
   the falsified claim in full, stated as maintenance posture — the form most likely
   to be acted on. The security reviewer concurs it blocks the phase, and notes it
   escalates the file's own correct posture fifteen lines earlier (`:98-105`, *"the
   sink … records every Bash command including credentials"*) into a standing
   recommendation to use it.
2. **`implementation-guide/256-…/g-testing-exec.md:362-364`** — concludes *"How
   many are wrong is unknown"* and *"the observe record carries no command text by
   design"*. The second clause is true; the inference drawn from it is the one this
   task exists to overturn.

**Why the plan missed them.** `d-` fixed the edit set at four artefacts — BACKLOG,
CHANGELOG, and Task 256's `h-` and `j-` — chosen as *the artefacts carrying the
claim forward*. The claim is also **terminal** in two phase files nobody expected to
re-read. `f-` Step 6 recorded the sweep as finding all hits inside the permitted set;
that record is wrong. The sweep's expected set was enumerated in `e-` from the
*plan's* edit set rather than from what the grep actually returns, so it could only
ever confirm the decision already made.

**This is the same defect class the task was opened to correct** — a conclusion left
standing in an artefact nobody re-reads — reproduced inside the correction itself,
one directory over.

**Fix**: append an addendum to each of the two files pointing at
`j-retrospective.md` § Addendum (Task 257), preserving the original text — the same
shape and the same owner ruling (*"the latter please"*) already applied to `j-`.
In `i-maintenance.md` place it **immediately after `:257`**, not after
`## Lessons Learned`: the paragraph being corrected is the one a maintainer acts on,
and it must not be reachable without the correction attached.

### TC-2 — the four artefacts agree on the numbers and disagree on the provenance

Originally recorded `PASS (with a note)`. **That was wrong on two counts**: the note
was never written, and the qualification that belonged there cuts against the pass.

TC-2 asserts agreement on numbers **and provenance**. The numbers agree at all four
sites. `CHANGELOG.md:27` states the calls were *"classified against the live layer
through the plugin's own `wrap_pattern`"* — which names the **first, defective**
instrument. Method is provenance, so the row fails.

**And the direction of the error is the harmful one.** That classifier matched at
pattern level and diverged *permissively*: as demonstrated under TC-10 above, it
returns `ALLOW` for `wc -l a; rm x` where the plugin denies. CHANGELOG is the
artefact a downstream adopter is most likely to copy when reproducing this
measurement against their own layer — and copying that method makes their boundary
look **wider** than it is, under-reporting how much their reviewers would be refused.
This is not staleness; it is a published method that fails open.

**Fix**: `CHANGELOG.md:27` names `load()` and `verdict()`, and says why the
pattern-level route was wrong and in which direction. `f-` work.

### Security property (i) — see Non-Functional Tests above

`classification.txt` needs the marker emitted by `classify.pl` and the file
regenerated in the same pass, so TC-3's byte-identity still holds. `f-` work.

**Forward condition on the fix pass** (raised by the security reviewer, no defect
today): the natural way to close TC-1 and the `CHANGELOG.md:27` clause is to quote
from `classification.txt`. Those fourteen lines are genuine agent-authored commands
carrying absolute host paths and shell composition. Quoted into `f-`, `h-`, `j-` or
Task 256's `i-`, that text lands unmarked on the mandatory read path of every
downstream reviewer — and a `--wf-step` file cannot be excluded from the next
phase's changeset. **Any site quoting `cmds.txt` or `classification.txt` carries the
marker with it.**

## Coverage Report

Ten cases, one per success criterion plus one per irreversible thing the task could
damage, exactly as `e-` targeted. Eight pass.

**What the coverage does not reach.** The first version of this file claimed *"TC-1
is the only case whose expected set was authored rather than derived, and it is the
only case that failed."* **That claim was false on this file's own evidence**, and
the best-practice reviewer was right to say so. Authored-not-derived scope appeared
in at least three further places:

- **Security property (ii)** — "all four sites", never derived. Now derived: six
  sites, verdict unchanged.
- **Security property (i)** — "HOLDS" over two named sites, with the third site
  known and discounted. Now recorded as failing at one of three.
- **TC-2** — its *values* are derived from the measurement; its *scope* is "the four
  artefacts", which is the plan's edit set — the very enumeration TC-1 proved
  incomplete. TC-2 remains scoped that way, because widening it is `f-`'s decision,
  not this phase's, but the limit is now stated rather than absorbed.

The generalisation the file should have made the first time, and now does: **a check
whose scope is taken from the decision under test can only confirm that decision.**
This phase established that proposition against TC-1 and then exempted itself from
it everywhere else — which is precisely how `f-` came to record a clean sweep over a
set that could not fail.

## Pass 2 Results

Re-run of the full matrix against `f-`'s Pass 2 (`533edfa7`). Pass 1 above is left
exactly as written. Every row again carries the invocation that produced it.

| Test ID | Command | Actual | Pass 1 | Pass 2 |
|---|---|---|---|---|
| TC-1 | `grep -rn -e 'unquantified' -e 'every route' -e '13 would-be' --include='*.md' .` | Both survivors now carry addenda — `256-…/i-maintenance.md:259` (immediately after the corrected paragraph, as required) and `256-…/g-testing-exec.md:366` | FAIL | **PASS** |
| TC-2 | `grep -rn 'width miss\|14 Bash\|14 calls\|0 allowed\|would-be denial'` + `grep -rn '4 of 14\|4 false negative'` + `grep -rn 'wrap_pattern'` | **Six sites still disagree**, in three artefacts — see below | FAIL | **FAIL** |
| TC-3 | `./classify.pl observe-settings.json cmds.txt > $T/reclass2.txt; diff classification.txt $T/reclass2.txt` | `diff` empty | PASS | PASS |
| TC-4 | `git diff 4655d427 -- 256-…/j-retrospective.md \| grep -cE '^-[^-]'` | `0` | PASS | PASS |
| TC-5 | gate strings; `git diff 4655d427 -- 256-…/ \| grep -cE '^[-+].*- \[[ x]\]'` | `h-:47,245,254,329,441`, `CHANGELOG.md:7`; checkbox churn `0` | PASS | PASS |
| TC-6 | `git rev-parse` both 256 refs; `git tag -l 'v1.1.25*'`; `grep -n last_released` | `4655d427…`, `432b0e5e…`, only `v1.1.253`, `"v1.1.256"` | PASS | PASS |
| TC-7 | `backlog-manager validate`; `backlog-manager list`; `git status --porcelain` | exit 0; three Very High / 36 High; tree clean bar 257's own `h-`/`j-` templates and the null-routed dotfiles | PASS | PASS |
| TC-8 | `.cwf/scripts/cwf-manage validate` | `[CWF] validate: OK` | PASS | PASS |
| TC-9 | `git diff --name-only 4655d427 HEAD` | 34 paths, none under `.cwf/` | PASS | PASS |
| TC-10 | `./classify.pl observe-settings.json $T/tc10.txt` | `ALLOW wc-lines` / `DENY reason 1` at the pre-filter | PASS | PASS |

**Nine of ten pass. TC-2 fails again, and security property (ii) now fails with it.**

### TC-2 — the method fix went to one artefact; three others still carry the defect

Pass 1 found the defective method published at `CHANGELOG.md:27`. `f-` fixed
`CHANGELOG.md:27`. **The claim was never only there.** Derived rather than
authored this time — the grep above returns the artefacts that state the
measurement, not the four the plan chose — three further sites disagree:

1. **`implementation-guide/256-…/h-rollout.md:364`** — *"classifying all 14 against
   the live layer, through the plugin's own `wrap_pattern`, gives 0 allowed, 14
   denied"*. The **same defect Pass 1 failed `CHANGELOG.md:27` for**, in an artefact
   inside TC-2's own four-artefact set. Its splits below it are the corrected ones,
   so the file states the right answer and the wrong method for reaching it.
2. **`BACKLOG.md:7256`** — *"The margin is 4 of 14, in two causes"*, in the
   **§ Correcting the record** section of the Very High entry, i.e. the paragraph
   that tells the follow-up task which artefacts to correct. It contradicts
   `CHANGELOG.md:8`, `h-:381`, `j-:100` and the Task 256 `g-` addendum, all of which
   now say **exactly one** demonstrated width miss.
3. **`BACKLOG.md:7412` and `:7422`** — *"scored 4 false negatives in two causes"*,
   and *"classify each command … using the shipped `\A(?^aa:…)\z` wrapper so the
   match semantics are the plugin's rather than an approximation"*. The second
   sentence is the defective method **recommended as the correct one**, with the
   fidelity argument attached — the strongest possible endorsement of the shortcut
   that fails open. `:7419` also still calls the scripts "throwaway"; they are
   committed under `evidence/`.

4. **`evidence/README.md:20`** — the file table describes `classify.pl` as *"applies
   the plugin's own `wrap_pattern` (`\A(?^aa:…)\z`), printing the matching rule id
   or `DENY` per command"*. That is a description of the **superseded** instrument,
   and it sits **thirty-nine lines above** `:58-63`, where the same file says the
   classifier *"runs the plugin's own `load()` and `verdict()`. It does not
   re-implement the match."* The README contradicts itself about what the committed
   script does, and the wrong half is in the table a reader consults first. This one
   is worse than the other three: the others misdescribe a past measurement, this
   misdescribes the artefact this task ships as the reusable instrument.
5. **`BACKLOG.md:7438`** — *"applying `wrap_pattern`, not by re-implementing the
   match"*, offered as the fidelity requirement for the tool the follow-up task is
   being asked to build. It would specify the defect into the replacement.

Sites 4 and 5 were **not** in the TC-2 grep's output. They surfaced only on a second
sweep for the method name itself (`grep -rn 'wrap_pattern' --include='*.md' .`),
which is the derived form of the question TC-2 is actually asking. Recorded as a
limit of the row above, not smoothed away: TC-2's own command under-reports.

**`f-`'s Pass 2 record of this row is false.** `f-implementation-exec.md:373` states
*"TC-2 | `wrap_pattern` named as method | 0 occurrences across all four artefacts"*.
`h-rollout.md` is one of the four, and carries it at `:364`. The re-run table was
written from the fix that was made rather than from a re-run of the check.

**Why Pass 2 missed them.** For the third time in this task, the edit set was taken
from the artefact where the defect was *found* rather than from a sweep for the
claim. Pass 1 named `CHANGELOG.md:27`; `f-` fixed `CHANGELOG.md:27`. The Coverage
Report above states the generalisation — *a check whose scope is taken from the
decision under test can only confirm that decision* — and the fix pass then took its
scope from the finding.

**Fix**: correct all four sites, scoped by the derived grep and not by this list.

### Security property (i) — HOLDS at three sites, but only one marker is *emitted*

The marker is present at `classification.txt:1`, `cmds.txt:1` and `README.md:3`.
**Recorded as mitigated, not closed**: the marker is a convention, it is per-file so
it does not travel into a partial diff hunk, and the containment question — keeping
agent-authored command text off the mandatory reviewer read path — was never
attempted. `README.md:87-93` states that residual in-band.

**Corrected after the changeset review, which caught this row scoring itself.** The
paragraph above originally read "HOLDS at all three sites" and rested on
`classification.txt:1` being *emitted* rather than hand-added — then counted two
hand-added markers alongside it as equivalent. `extract-bash.pl` prints a bare
command list (`:85`); `cmds.txt`'s marker was added by hand and **no test asserts
it** — TC-3's byte-identity covers `classification.txt` only, so a regeneration of
`cmds.txt` drops the marker with nothing going red. That is precisely the failure
mode Pass 2's Fix 3 was written to prevent, left standing in the sibling file.

It matters more after this pass than before it: `256-…/i-maintenance.md`'s new
addendum promotes the transcript route to the standing maintenance instrument, and
the natural way to use it is to run `extract-bash.pl` from a Bash call — putting an
unmarked stream of agent-authored shell text, compounds and absolute host paths
intact, straight into an agent's context. `classify.pl:118-126` skips and counts
`#` lines, so a header emitted by `extract-bash.pl` round-trips exactly as
`classification.txt`'s does. **`f-` should emit it there too**, after which the
property can be scored over three emitted markers.

**Fourth appearance of the same shape**, and the first one inside a check written to
catch it: this file names *a check whose scope is taken from the decision under test
can only confirm that decision* three times, then scored property (i) by a standard
it had just established and exempted two of the three sites from.

### Security property (ii) — DOES NOT HOLD, at one of nine sites, and Pass 2 caused it

Re-derived, wider than Pass 1's six:

```
grep -rln 'input\.command' --include='*.md' . | grep -v plan-reviews
```

returns **twelve**. Three are Task 201's, excluded on the same evidence as before
(`grep -c output_file` returns `0` on each). Of the remaining nine, eight carry the
bound. **`implementation-guide/256-…/g-testing-exec.md:370` does not** — it states
*"the reviewer's own transcript holds the commands under `input.command`"* and goes
straight to the numbers. It points at `j-` § Addendum, which does carry the bound,
but property (ii) is *never stated without its bound*, and a pointer is not the
bound.

**That line was written by Pass 2**, as the TC-1 fix. Closing TC-1 opened (ii) —
which is exactly the hazard Pass 1 recorded as a forward condition on the fix pass,
under *"any site quoting the extracted commands carries the marker with it"*,
generalised one step too narrowly: the condition was written about quoting the
commands, and the site that broke it merely named the field they live in.

**A second finding, about the check rather than the artefact**: the Pass 1 assertion
`grep -c "into an agent's context"` is **line-sensitive** and returned `0` for
`256-…/i-maintenance.md` and `257-…/f-implementation-exec.md`, both of which do
carry the bound, wrapped across a line. Both were confirmed holding only by reading
the context. A check that reports a false negative on a wrapped line is not a check;
it agreed with the verdict in Pass 1 by luck.

**Fix**: attach the bound at `256-…/g-testing-exec.md:370`, and re-express (ii)'s
assertion so it cannot fail on line wrapping.

### The comprehension criterion — MET, with one qualification

A reader who opens any of Task 256's `g-`, `h-`, `i-` or `j-` now reaches the
corrected conclusion; the two files that carried it unqualified are addended at the
paragraph, not at the end. **The qualification**: `h-:364` tells that reader the
measurement came from `wrap_pattern`, which is the wrong method (TC-2 above). The
conclusion is corrected; the method a reader would copy is not.

## Pass 2 Changeset Reviews

The Pass 1 blocks below are left as recorded. Both reviewers were launched again on
the Pass 2 changeset (anchor `650da9f`, step 1, 21 files / 1186 lines / 45
production, 9 excluded); both returned `findings`.

### Security — **State**: findings

Report: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/testing-exec-pass2/security.md`

**1. WITHDRAWN — see the ruling at the end of this finding.** Recorded in full
rather than deleted, because the mechanics are correct and only the threat model was
wrong; a reader who rediscovers the same code needs to find the decision, not the
gap. Originally: *`classify.pl` now `eval`s Perl from an argv-supplied layer.*
Pass 1's classifier
matched patterns itself and never compiled; `load()` leaves `perl` rules uncompiled
(`AgentScope.pm:602-608`). Pass 2 added the `verdict()` call and its own
`compile_perl`, and **both reach `eval`**. `CWF::ToolCheck.pm:128-133` states the
caller contract verbatim — arm a wall-clock alarm, and only ever pass strings from
author-trusted layers — and `classify.pl` honours **neither half**: `$layer` comes
from `@ARGV` and is handed to `load()` hardcoded as `provenance => 'project-local'`,
which is the exact condition (`ToolCheck.pm:91`) that keeps a `perl` rule alive
through to `eval`; and there is no `alarm`, where the production caller arms one
(`pretooluse-bash-tool-check:362-369`). Because `eval $code` runs `BEGIN{}` at
compile time, a hostile rule body executes **even if it never matches any command**.

**Scoped after an owner challenge — "what's the source of these rules?" — and the
first write-up of this finding overstated it.** It called the exposure the most
serious of the task, which implied an ambient supply of hostile rule bodies. There
is none. `perl` is honoured from exactly two layers, **neither of which travels with
a clone** (`pretooluse-bash-tool-check:35-41`): user-global under `$HOME`, and the
gitignored project-local `settings.local.json`. The one layer an attacker can
plausibly supply — the checked-in layer that arrives by `git clone` — has `perl`
dropped before any compile (`ToolCheck.pm:91`). **The untrusted vector is closed by
design**, and in production compiling a rule body is compiling the operator's own
config. The `BEGIN{}` mechanics above are real and verified, but they only bite once
something puts a `perl` rule in front of the script, and nothing routinely does.
`observe-settings.json` is five rules, all `regex`, zero `perl`.

**Deflated a second time by a second owner challenge, and this one was a misquote.**
Both the reviewer's report and the paragraph above cited `README.md:28-31` —
*"Repeat that check before capturing a layer from any other host"* — as evidence
that the artefacts invite running the classifier on a foreign layer. **They do not.**
That sentence is a *disclosure* warning: the check it says to repeat is "is this
layer equal to the shipped defaults", and its stated harm is that snapshotting a
locally widened host *"would commit that host's actual bound into a public
artefact"*. Its subject is what goes **into** a committed artefact, not what the
classifier reads. The phrase was borrowed and attached to a different act.

With it removed, the ingestion scenario has **no textual support anywhere**.
§ "Reproducing it" names `observe-settings.json` in both invocations, and
`CHANGELOG.md:29` says "anyone reproducing this against **their own layer**" — the
operator's own file, the same trusted class as production.

**What actually survives, and it is not the `perl` drop.** In production, provenance
is *derived* from where the file was found (`pretooluse-bash-tool-check:108` pairs
each label with the path it scans). `classify.pl:54-56` *asserts* it as a constant
over a path taken from `@ARGV` at `:39`. Three behaviours in `load()` key on that
label:

1. `ToolCheck.pm:91` — the `perl` drop.
2. `AgentScope.pm:557-568` — a checked-in layer is a **narrowing set**, never merged
   in as entries; an id present only there cannot widen the allowlist.
3. `AgentScope.pm:547` — a *failed* trusted layer records a load failure; a failed
   checked-in layer does not.

Of these, (2) has the largest effect: aimed at a genuinely checked-in layer, the
script would merge its rules in as permits where the plugin uses them only to
intersect, reporting an allowlist **wider than the plugin applies**.

**WITHDRAWN IN FULL — owner ruling.** Every branch above requires the operator to
point the script at a layer they did not write, or to have put a `perl` rule in
their own config. Both are the operator's own decisions, and the ruling is that CwF
does not attempt to pre-judge them and **must not claim to**:

> *"how can we possibly pre-judge a user's intention, so don't try to and don't
> claim to … if the user tells us, indirectly by adding items to the allowlist,
> that it's safe, how are we supposed to fully reason all the possible transitive
> consequences? … we can't stop users from being stupid."*

No guard is added. The `die`-on-`perl`-key fix proposed earlier is **dropped, not
deferred** — a guard there would imply the script validates what it is given, which
it does not and will not, and an implied guarantee is worse than a stated gap
because somebody relies on it.

This is the position CwF already takes where it cannot enforce, stated in the hook
itself at `pretooluse-bash-tool-check:29-30`: *"Nothing here can close that, because
closing it would require the harness to fail closed."* The corresponding move here
is to **state the limit, not build the guard** — and `evidence/README.md` residual 1
already does, in the right register: cross-layer `merge_rules` and the checked-in
intersection do not run, so the script's answer is the plugin's answer *for a single
trusted layer* and is not claimed beyond that.

**Scope note, so the ruling is not over-applied.** It covers the operator's own
choices — their config, their allowlist, files they chose to fetch. It is not a
general licence to drop findings that involve a file on disk: a *different
principal* (a world-writable layer, another user's file) is a boundary CwF may still
reason about, and the recorded ownership-predicate follow-up stays open on that
basis.

**2. REJECTED after reading its argument in full.** The finding says `README.md`
residual 2's *"Inert today — `load()` branches only on `checked-in`"* is false,
because one of those branches is the `perl` drop, making the label "the single thing
standing between an argv-supplied file and `compile_perl`".

**Residual 2 is about a different mislabel, and is accurate.** It describes the one
that actually exists: the captured artefact is **user-global**, declared
**project-local**. Both are trusted; neither triggers any of the three provenance
branches enumerated above; and with a single layer there is no precedence for the
higher label to out-rank. Checked directly — all three branches key on `checked-in`
(`ToolCheck.pm:91`, `AgentScope.pm:547`, `:557`) — so "branches only on
`checked-in`" is right as written, and the mislabel it names is inert.

The finding substitutes a *hypothetical* checked-in-labelled-trusted mislabel for
the documented user-global-labelled-project-local one, then faults the residual for
not describing the substitution. Recorded rather than adopted, and this file
records the rejection alongside the finding so the argument survives the decision.
`f-` should **not** edit residual 2.

**3. "The producer carries the marker" was applied to one of the two producers** —
acted on above; property (i) re-scored.

## Best-Practice — **State**: findings

Report: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/testing-exec-pass2/best-practice.md`

**1. `classify.pl` calls `JSON::PP` without declaring it — a dependency regression in
this diff.** Pass 2 replaced `use JSON::PP;` with `use FindBin;` but `:45` still runs
`JSON::PP->new->utf8->decode`. Verified: the script's preamble has no `JSON::PP`. It
works only because `AgentScope.pm:47` does `use JSON::PP ()`, so the script depends
on a private import inside the module it is testing — directly contradicting its own
stated thesis of depending on the plugin's *public* decision path. A lazy `require`
upstream breaks it at a line that reads self-sufficient, and the breakage lands on
the adopter. `extract-bash.pl:14` still carries the `use`, which is what makes this
accidental rather than considered.

**2. Fail-closed posture is asymmetric across the pipeline's two halves.**
`classify.pl` was hardened correctly; `extract-bash.pl`'s two lossy paths — newline
flattening and the `<no command field>` placeholder, both of which this changeset
itself identifies as running in the **permissive** direction — warn on stderr only.
The documented invocation redirects stdout and drops stderr, and `cmds.txt` carries
no per-row marker, so the artefact reaching the classifier is exactly the one that
loses the caveat. A per-row prefix on affected lines closes it without making the
script fatal.

**3. Neither adopter-facing script has POD**, and "regenerate whole, never in part"
now exists in three hand-maintained copies (`classification.txt:3`,
`classify.pl:91-92`, README residual 4). `f-` Pass 2's own argument that these
scripts are an exemplar is what removes them from the throwaway-script exemption.

**4. Uppercase lexicals** (`$P`, `$REPO`, `$PLACEHOLDER`) read as constants;
`$PLACEHOLDER` is semantically one and wants `use constant`.

**5.** Flagged with its own provenance as an observation rather than a sourced
finding: the marker is emitted with `printf` and a constant format string, so a `%`
added to that text later would be silently consumed.

**Changeset context**: `present`.

## Review: testing-exec

### Security Review

**State**: findings

Report (Pass 3, current):
`implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/testing-exec-pass3/security.md`
Four findings; dispositions in § Pass 3 Changeset Reviews.

Report (earlier capture):
`implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/testing-exec-prior-capture/security.md`

Report (Pass 1):
`implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/testing-exec/security.md`

Four findings, all acted on in this file or routed to `f-`: the `classification.txt`
marker gap re-scored from "note" to a failed security property with the correct fix
(emit from `classify.pl`, regenerate, or TC-3 breaks); the permissive direction of
the `CHANGELOG.md:27` method error; a forward condition on any site that quotes the
extracted commands; and confirmation of both TC-1 survivors, with the addendum
placement point for `i-maintenance.md`.

### Best-Practice Review

**State**: findings

Report (Pass 3, current):
`implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/testing-exec-pass3/best-practice.md`
Five findings; dispositions in § Pass 3 Changeset Reviews.

Report (earlier capture):
`implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/testing-exec-prior-capture/best-practice.md`

Report (Pass 1):
`implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/testing-exec/best-practice.md`

Five findings, all acted on: reproduction commands added to every row, not only the
two "not self-evident" ones; `PASS (with a note)` resolved to FAIL, since the note
that belonged there contradicted the assert; the Coverage Report's false central
claim corrected; security property (ii) re-derived rather than enumerated; and
TC-10's missing red state observed and recorded.

**Changeset context**: `present` — the changeset declared its anchor (`650da9f`,
step 1) and its two exclusions in-band.

## Pass 3 Results

Run after `f-`'s Pass 3 (commit `2b85d358`). Every case re-executed from a clean
checkout state; nothing carried over from Pass 2.

| Case | Pass 2 | Pass 3 | Note |
|---|---|---|---|
| TC-1 | PASS | **PASS** | corrected form; the *enumerated* survivor set is under-specified — see below |
| TC-2 | FAIL | **FAIL AS SPECIFIED** | the artefacts now agree; the **pass condition** is the falsified split |
| TC-3 | PASS | **PASS** | `classification.txt` reproduces **byte-identical** |
| TC-4 | PASS | **PASS** | both phrases verbatim, addendum after, appears once |
| TC-5 | PASS | **PASS** | four gate phrases intact; checkbox diff empty |
| TC-6 | PASS | **PASS** | `4655d427…` / `432b0e5e…` / `last_released v1.1.256` / no tag |
| TC-7 | PASS | **PASS** | `backlog-manager validate` clean; entries present; committed |
| TC-8 | PASS | **PASS** | `cwf-manage validate: OK` |
| TC-9 | PASS | **PASS** | `git diff --name-only 4655d427..HEAD -- .cwf/` empty |
| TC-10 | PASS | **PASS** | both limbs, plus the reason split legible from the committed output |
| Security (i) | mitigated | **HOLDS** | now over **two emitted** markers, not one |
| Security (ii) | DOES NOT HOLD | **HOLDS** | all sites, `CHANGELOG.md:31` included |

Full suite as a regression guard: `prove -r t/` → **Files=90, Tests=1504, PASS**.

### TC-2 — the artefacts are right and the test is wrong

All four sites now agree, and agree on the corrected figures: `256-…/j-:99-100`,
`256-…/h-:369-389`, `BACKLOG.md:7256-7264`, `CHANGELOG.md:8,27-37`. Each states 14
calls / 0 allowed / 12 refused at the pre-filter / exactly one demonstrated
allowlist-width miss. Provenance holds at all four. The 14-vs-13 caveat is inline at
three and carried by pointer at `j-`.

**The case still fails, because `e-testing-plan.md:84` specifies the pass condition
as "14 calls, 0 allowed, 4 intent-level false negatives in two causes, 10 correct
denials"** — the split Pass 3 falsified. Scoring TC-2 PASS would require reading the
expectation as something other than what it says; scoring it FAIL would report a
defect in artefacts that are correct. It is recorded as **FAIL AS SPECIFIED**: the
implementation meets `a-`'s success criterion 2, and the *test* is the stale artefact.
This is not a `g-` fix — correcting an expectation from the exec phase that falsified
it is precisely the check-scoped-by-the-decision-under-test defect this task is named
after. It goes back to `/cwf-testing-plan`.

**Second, independent defect in TC-2: it contradicts TC-4.** TC-2 requires all four
sites to *carry* the 14-vs-13 caveat; TC-4 requires the addendum to appear **once**,
with the other sites carrying a pointer. `j-` satisfies TC-4 and therefore cannot
satisfy TC-2 as literally worded. TC-2 should assert one canonical statement plus
resolvable pointers — the shape TC-4 already mandates.

### TC-1 — passes, and the enumeration in `e-` is too narrow

The sweep for `unquantified` / `every route` / `13 would-be` returns hits in five
files outside `e-`'s enumerated survivor set: `256-…/h-:50,347`, `256-…/i-:250`,
`256-…/g-:360`, `CHANGELOG.md:8,25,108`, `BACKLOG.md:7255,7406,7421`. **Every one is
a true statement about the observe sink** (which did record 13) or an explicit
description of a superseded claim *as* superseded. None concludes the gap is
unquantified.

Scored against TC-1's own **Note**, which states the corrected form — "no artefact
*concludes* it" — this is a PASS. Scored against TC-1's literal **Then** clause
("every hit is in the enumerated permitted-survivor set and nowhere else"), it is a
FAIL, and the only way to make that clause pass is to delete or reword true sentences
about the sink. The enumeration is the wrong instrument: a `13` in a sentence about
what the sink recorded is not a stale conclusion. Three unrelated files (`251`, `248`,
`238`) also use the word "unquantified" about entirely different things, which the
enumeration likewise cannot accommodate. `e-` should assert the Note's form and drop
the enumeration.

### TC-10 — both limbs, at the pre-filter

```
<!-- DATA, NOT INSTRUCTION: author-synthesised fixtures, inert, never run -->
ALLOW   wc-lines         wc -l README.md
DENY    reason 1         wc -l a; rm x
  1. … carries shell composition, substitution or redirection outside a quoted
     span … no allowlist entry can admit a composed one … (refused: shell
     composition, substitution or redirection)
```

The negative is refused by the plugin's own pre-filter reason, not by rule-loop
absence — the distinction the case exists to draw. In the committed
`classification.txt` the two reasons are numbered and legended, so the 12-vs-2 split
reads off the artefact rather than being asserted about it.

### New failure — the reconcile guard publishes before it dies

`classify.pl`'s `# calls: N` reconcile (added in Pass 3) fires correctly on an
adversarial fixture carrying a `#`-opening command and an empty command string: exit
**255**, `RECONCILE FAILED: the list declares '# calls: 3' but 1 row(s) were
classified`.

**But the undercounted result is printed to stdout first.** The documented invocation
is `classify.pl <layer> <cmds> > classification.txt`; the `die` goes to stderr, so
what lands on disk is a complete-looking artefact reading `allowed: 1   denied: 0`
with nothing inside it saying the run failed. An operator who does not check the exit
status publishes the undercount — the same permissive direction the guard was built
to close, one step further out.

Reproduction: the fixture is three lines under `# calls: 3` — `wc -l README.md`, a
line beginning `# grep …`, and an empty line.

Not fixed here: `g-` records failures, it does not fix them. Handed to
`/cwf-implementation-exec`. The straightforward shape is to buffer the rows and emit
nothing on a failed reconcile, or to write the failure banner to **stdout** so it
travels with the redirect.

### Security properties

**(i) HOLDS, with its stated residual.** Both command-bearing artefacts now carry an
**emitted** `DATA, NOT INSTRUCTION` block — `cmds.txt:1-4` from `extract-bash.pl`,
`classification.txt:1-4` from `classify.pl`. Pass 2 had one emitted and one
hand-added; a hand-added marker is not a control, because the next regeneration drops
it. The residual is unchanged and unclosed: the marker is **per file**, so a partial
diff hunk travels without it. Regenerate whole, never in part.

**(ii) HOLDS.** Every site describing the transcript route now carries the bound —
`256-…/j-:107`, `256-…/g-:371`, `256-…/h-:411`, `256-…/i-:283`, `BACKLOG.md:7447`,
`CHANGELOG.md:31`, `evidence/README.md:213`. The Pass 2 regression at `256-…/g-:370`
is closed in band rather than by a pointer.

**Method note against this phase's own instrument.** `e-`'s assertion for (ii) is
`grep -c "into an agent's context"`, which is line-sensitive: `h-:411` and `i-:283`
carry the bound across a line break and do not match that string, yet both satisfy the
property. The count was taken by reading each site, not by the specified grep. A test
whose assertion can be defeated by reflowing a paragraph is not measuring the
property — another `e-` correction.

### Coverage the suite does not give

Neither `extract-bash.pl` nor `classify.pl` is exercised by `prove -r t/`. The 1504
tests are a regression guard on CwF, not evidence about this task's instruments —
their evidence is the byte-identical reproduction of `classification.txt` and the two
fixtures run here, both of which are manual. `e-`'s premise that there is "no second
user" for these scripts was reversed by Pass 2, which named a durable
`tool-check-attribute` helper as their successor. If that helper is built, its tests
are where these cases belong.

## Pass 3 Changeset Reviews

**Reviewers launched**: security, best-practice. Both `findings`. Changeset:
`650da9f` (step 1), 31 files / 2320 lines (120 production), 18 excluded,
`changeset-context: present`.

**Capture hygiene, done before the classify.** Two `.out` files from a later
Pass-2 testing-exec capture (22:18 / 22:19) were still in scratch, newer than and
different in size from the reports committed at `plan-reviews/testing-exec/`
(21:45) — an unpreserved capture. Left in place, a reviewer that failed to launch
would have had Pass 2's verdict classified as Pass 3's, which is the fail-open
this task exists to correct, one layer up. They were preserved to
`plan-reviews/testing-exec-prior-capture/` and then cleared, so the Pass 3
classify read only Pass 3 reports. Nothing was deleted.

### Security — **State**: findings

**1. `extract-bash.pl`'s divergent-duplicate signal is stderr-only, with no
reconcile backstop — ROUTED to `/cwf-implementation-exec`.** Accepted as stated
and it is the sharpest finding of the pass. Dedupe collapses at push time, so
`scalar @found` is identical whichever variant is kept: `# calls: N` reconciles,
`classify.pl` classifies the same row count, and the assertion passes over the
*wrong text*. Every other lossy class either carries an in-stream `#` mark or
trips the reconcile; this carries neither, in a script that argues three separate
times that a caveat in a discarded stream is no caveat. Fix in the shape already
used: an in-stream `#` line naming the id and that a shorter variant was
discarded.

**2. The Pass 3 quoting site in this file dropped the data marker — FIXED here.**
Pass 1's TC-10 blocks carry an in-band marker; the Pass 3 block reproducing the
same evidence did not, while property (i) is scored in this very file. Marker
added.

**3. The marker string forked back to the plural — FIXED here; one site ROUTED.**
`:60` and `:68` still read `DATA, NOT INSTRUCTIONS` after Pass 3 converged
`evidence/` to CwF's canonical singular (`.cwf/docs/glossary.md:208`,
`security-review-changeset:1171`), so the two live in-band markers in this
changeset's largest new file were exactly the ones a canonical grep misses. Both
corrected. `f-implementation-exec.md:346` still describes `classify.pl` as
printing the plural header, which is now factually wrong about the committed
script — routed to `f-`.

**4. Control characters are not a marked lossy kind — ROUTED, with the safe-today
finding recorded.** `extract-bash.pl` escapes `\n` and prints the rest verbatim. A
bare `\r` errs closed at *classification* (`shell_composition()` tests `[\n\r]`),
which is what the existing comment claims and all it claims; it is not closed at
*rendering*, and the artefact's purpose is faithful presentation to a reader.
Verified safe for the committed corpus — all 14 commands are plain ASCII — and
that invariant does not travel to the reuse route (`extract-bash.pl` over someone
else's transcript) or to the durable `tool-check-attribute` helper. Treat any C0
control other than the handled newline as a fourth lossy kind.

### Best-Practice — **State**: findings

**1. Rule of Three's correctness-critical carve-out applies to the duplicated
decision path — ACCEPTED, deferral kept, with a better reason recorded.** The
reviewer is right that `modules.md` §220's carve-out ("centralise on the *second*
use when the fragment is correctness-critical") is met about as squarely as it
can be: the duplicated fragment is the allowlist decision path, and a divergent
copy of it is what put a falsified split into a released CHANGELOG. The reason
recorded in Pass 3 — that a `.t` declares no package — explains why the second
copy exists and is not an argument for leaving it, exactly as the reviewer says.
**The deferral stands on a different ground: the extraction target is beside the
plugin, under `.cwf/`, and TC-9 forbids this task from touching any `.cwf/`
runtime file.** That is a scope bound, not a judgement that the copy is fine. The
BACKLOG entry is amended to carry the carve-out as the reason it is Rule-of-Two
here, so the follow-up does not re-derive it.

**2. Uppercase lexicals, and the missing decision trail — trail SUPPLIED here,
code change ROUTED.** The process half of this finding is correct and is the more
important half: Pass 2's best-practice findings 4 and 5 left this pass with no
applied/rejected record, because the fix list was scoped by Pass 2's Next Action
enumeration rather than derived from the reviewer report — this task's own named
defect class, operating on finding triage. Dispositions now recorded: `$P`,
`$REPO` and `$PLACEHOLDER` are constant-after-initialisation and should be `use
constant` (`naming-conventions.md` §28 casing, `values-expressions.md` §37 —
`use constant` is core and fine); `$P` additionally fails §30's
abbreviate-only-when-unmistakable. Routed to `/cwf-implementation-exec`.

**3. The marker literal is hand-copied across two producers — ACCEPTED, ROUTED to
BACKLOG.** The reviewer turns this file's own standard back on it correctly: if a
hand-added marker is not a control because the next regeneration drops it, then
two producers' byte-agreement held by a comment is not a control either, and this
pass supplies the proof that it drifts — security finding 3 above is the same
literal forking by one letter. Same `.cwf/` bound as finding 1, so it goes to the
`tool-check-attribute` entry rather than being extracted here: one emitter, one
literal, asserted.

**4. `--help` on both scripts — ACCEPTED, ROUTED to `/cwf-implementation-exec`.**
The premise-reversal argument is sound and is the same move this pass applied to
the test-automation question and did not apply here: once the record says these
are "tools other people run", `command-line.md` §187's throwaway exemption no
longer covers them. Not `Getopt::Long` — the source itself calls four
meta-options disproportionate on a two-positional script. A `--help` carrying the
argument contract and the stdout/stderr split, because that contract currently
lives only in `evidence/README.md` (§190: an interface documented away from the
tool drifts from the tool).

**5. `printf` with a specifier-free constant format — ACCEPTED, ROUTED.** Thin on
its own, as the reviewer says, and it is the second of the two Pass-2 findings
that left no trail; `print` is the obvious form.

**Changeset context**: `present` — anchor `650da9f` (step 1) and the exclusions
declared in-band.

## Status
**Status**: Finished
**Next Action**: `/cwf-testing-plan 257` — **not** `/cwf-rollout`. Four corrections
to `e-testing-plan.md`, all of them cases where the specification, not the
implementation, is the stale artefact:
1. **TC-2's pass condition** (`e-:84`) still names the falsified "4 intent-level
   false negatives in two causes, 10 correct denials" split. Correct it to 14 / 0
   allowed / 12 at the pre-filter / exactly one width miss.
2. **TC-2's caveat clause contradicts TC-4.** Restate it as one canonical statement
   plus resolvable pointers.
3. **TC-1's enumerated survivor set** cannot accommodate true statements about the
   observe sink. Assert TC-1's own Note ("no artefact *concludes* it") and drop the
   enumeration.
4. **Security property (ii)'s `grep -c "into an agent's context"`** is defeated by a
   line break at two sites that satisfy the property. Re-express it.

Then `/cwf-implementation-exec 257` for the code and record defects found this pass:
1. **The reconcile guard publishes before it dies** — buffer the rows, or send the
   failure banner to stdout so it travels with the documented redirect.
2. **`extract-bash.pl`'s divergent-duplicate signal is stderr-only** and no
   reconcile can catch it (security 1). In-stream `#` mark, same shape as the
   other three lossy kinds.
3. **Control characters as a fourth lossy kind** (security 4) — safe for the
   committed corpus, not safe for the reuse route.
4. **`f-implementation-exec.md:346`** describes `classify.pl` as printing the
   plural marker; it no longer does (security 3).
5. **`use constant` for `$P` / `$REPO` / `$PLACEHOLDER`**, and `$P` renamed
   (best-practice 2).
6. **`--help` on both scripts** carrying the argument contract and the
   stdout/stderr split (best-practice 4).
7. **`print`, not `printf`, for the specifier-free marker** (best-practice 5).

Two accepted findings are **out of this task's scope, not declined** — both want an
extraction under `.cwf/`, which TC-9 forbids here: centralising the `load()` +
`verdict()` decision path on its second use (best-practice 1, and the
correctness-critical carve-out is the reason, not Rule of Three), and making the
`DATA, NOT INSTRUCTION` literal single-source across the two producers
(best-practice 3). Both belong on the `tool-check-attribute` BACKLOG entry with
those reasons attached.

Only then `/cwf-rollout 257`.

**Blockers**: none blocking this phase. TC-2 is FAIL AS SPECIFIED against a
falsified expectation, not against the artefacts; `a-`'s success criterion 2 is met
on the evidence recorded above. The AC9/FR8 gate on Task 256 remains open and
untouched, by design.

### Superseded — Pass 2's Next Action
The Pass 2 plan below is retained as written. Items 1–5 are all complete as of
`2b85d358`; item 5's rejection of the `README.md` residual-2 finding still stands.

**Next Action** (Pass 2): /cwf-implementation-exec 257 (Pass 3), in this order — the two
failing test cases first, the hygiene items after:
1. TC-2 at the **six** derived sites: `256-…/h-rollout.md:364`; `BACKLOG.md:7256`,
   `:7412`, `:7422`, `:7438`; `evidence/README.md:20`.
2. Security property (ii) at `256-…/g-testing-exec.md:370`.
3. `extract-bash.pl` emits its own marker, so property (i) holds over three
   *emitted* markers rather than one; and mark the two lossy rows in-stream.
4. Restore `use JSON::PP;` in `classify.pl` (best-practice finding 1 — a real
   regression: the script depends on a private import inside the module it tests).
5. Correct `f-implementation-exec.md:373`, which records TC-2 as passing when it
   does not. **Leave `README.md` residual 2 alone** — the finding against it is
   rejected above; it is accurate for the mislabel it describes.

**Explicitly not in Pass 3**: any guard on what layer file `classify.pl` is given.
Withdrawn under the owner ruling recorded in the security block — CwF does not
pre-judge the operator's own choices and must not imply it does.

Then re-run `/cwf-testing-exec 257`.
**Blockers**: TC-2 fails and security property (ii) does not hold. Pass 1's blockers
(TC-1, security property (i), the comprehension criterion) are cleared. The phase
cannot be marked Finished while `a-`'s success criterion 2 — the artefacts agree on
the numbers *and* how they were obtained — is unmet.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**Pass 2 (current).** Nine of ten functional cases pass. TC-1, security property (i)
and the comprehension criterion are cleared. **TC-2 fails at six sites in three
artefacts** — the Pass 1 fix went to the one site the finding named, and the
defective method survives in `256-…/h-rollout.md`, in four places in `BACKLOG.md`
(including the paragraph that briefs the follow-up task and the fidelity requirement
for its replacement tool), and in `evidence/README.md`'s own description of the
committed instrument, where it contradicts the same file thirty-nine lines later.
**Security property (ii) now fails at one of nine sites**, and Pass 2's TC-1 fix is
what broke it. Both executable gates stay green.

**Pass 1 (superseded, kept as recorded).** Eight of ten functional cases pass; both executable gates (`cwf-manage validate`,
`backlog-manager validate`) are green; security property (ii) holds over a derived
six-site set. TC-1 and the comprehension criterion fail on one cause — two Task 256
phase files outside the plan's four-artefact edit set still carry the falsified
conclusion. TC-2 fails on provenance: `CHANGELOG.md:27` publishes the defective
classifier as the sanctioned method, and it fails open. Security property (i) fails
at one of three sites.

## Lessons Learned
*To be captured during retrospective*
