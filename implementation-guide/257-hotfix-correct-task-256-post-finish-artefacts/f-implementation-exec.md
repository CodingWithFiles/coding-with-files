# Correct Task 256 post-finish artefacts - Implementation Execution
**Task**: 257 (hotfix)

## Task Reference
- **Task ID**: internal-257
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/257-correct-task-256-post-finish-artefacts
- **Template Version**: 2.2
- **Review Anchor**: 944e9ea173dd6ef13f58e8366ae324c89c8be4eb
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute `d-implementation-plan.md`: correct the four Task 256 artefacts to the
measured result, preserve `j-`'s wrong conclusion rather than replacing it, and
leave the open gate open.

## Execution Checklist
- [x] Read `d-implementation-plan.md` and `e-testing-plan.md`
- [x] Prerequisites verified (subtask gate clean; anchors recorded before any edit)
- [x] Steps executed in plan order
- [x] Actual results recorded per step
- [x] Deviations documented below

## Actual Results

### Step 0a: Anchors recorded before anything was edited
- **Planned**: capture the state that must not move, re-assert after.
- **Actual**:

| Anchor | Before | After |
|---|---|---|
| `feature/256-…` | `4655d42749ff52940bcd8bb6ae8ca4c65798f345` | unchanged |
| `feature/256-…-checkpoints` | `432b0e5e0b0c55f82963c4262ed0dcd35b9bb2c7` | unchanged |
| `cwf-project.json` `last_released` | `v1.1.256` | unchanged |
| `v1.1.256` tag | absent | absent |

- **Deviations**: none. Worth noting the anchor set is *why* the mechanism changed:
  the plan's first draft would have run skills that bump, squash and tag, and the
  only protection was prose telling an agent not to.

### Step 0b: Evidence made durable and in-repo
- **Planned**: copy the extractor, classifier, command list and classification into
  the repo so the measurement outlives the session.
- **Actual**: `implementation-guide/257-…/evidence/` now holds `extract-bash.pl`,
  `classify.pl`, `cmds.txt`, `observe-settings.json` (the layer as it stood, 5
  rules), `classification.txt`, and a `README.md` carrying the data-not-instructions
  marker, the reproduction command, the 4/10 split and the provenance caveat.
  Re-ran the classifier to generate `classification.txt` rather than copying a
  remembered figure: **14 calls, 0 allowed, 14 denied**.
- **Deviations**: added `observe-settings.json`, not in the plan's list. Without the
  rule set the classification is not reproducible — `classify.pl` takes a layer as
  its first argument, so shipping the script without the layer would have shipped
  half a method.

### Step 1: BACKLOG committed first
- **Planned**: make the follow-up record durable before touching anything riskier.
- **Actual**: `git status --short --untracked-files=no` returned exactly one line,
  `M BACKLOG.md`. `backlog-manager validate` clean. All five entries present at
  intended priorities; the superseded "every route to the text is closed" entry
  absent (grep count 0). Committed alone as `c4a1611e`.
- **Deviations**: none.

### Step 2: `h-rollout.md` Outstanding Gate corrected
- **Planned**: replace the two false paragraphs; keep every gate sentence.
- **Actual**: "What is not yet known is which of the 13 are wrong" → the measured
  4/10 split with both causes named. "Both routes to that text are blocked" → three
  closed, a fourth overlooked, with the bound that makes the fourth safe. Closing
  clause "too narrow … by an unquantified margin" → "by a **measured** margin — 4 of
  14". Evidence directory cited.
- **Deviations**: none.

### Step 3: CHANGELOG Task 256 entry corrected
- **Planned**: four sub-sections.
- **Actual**: `### Impact`, `### AC3 was run live, and failed`, `### Known limits`
  and `### Backlog items recorded` all corrected; the backlog list replaced with the
  five entries actually recorded. `### Status: Complete — with an open gate`
  untouched.
- **Deviations**: **a fifth site, found by Step 6's sweep and not by the plan.** The
  retired-backlog-item note at `CHANGELOG.md:108` still read "too narrow for a real
  reviewer run by an unquantified margin" *and* cited a backlog entry — "Quantify
  and close the agent-scope permitted-set gap" — that this task's own Step 1 had
  deleted. Corrected. The plan enumerated the sections it expected to be wrong; the
  sweep is what found the one it did not. That is the sweep earning its place, and
  an argument for keeping such a step even when the edit list looks complete.

### Step 4: `j-retrospective.md` amended — recorded, not corrected
- **Planned**: preserve the original, add one addendum, point to it from three other
  sites.
- **Actual**: the executive-summary paragraphs are byte-unchanged, including "the
  margin cannot currently be quantified" and "The only sanctioned route … is the
  sink that records everything". A single `## Addendum (Task 257)` follows,
  recording what was wrong, why it was reached, what survives, how it was found, and
  what it cost. Three one-line pointers: Quality Metrics (a second post-close
  defect), Recommendation to the owner (option 2's ranking was made on a false
  cost), Archived Materials (the evidence directory).
- **Deviations**: none. The addendum states the transcript route's bound explicitly
  so the correction does not read as licence, or as evidence that DD11's withholding
  was pointless.

### Step 5: Verification
- **Actual**: all four anchors unchanged. Checkbox-filtered diff across Task 256
  **empty** — no success-criteria checkbox changed state. All gate sentences present
  (`AC9 / FR8 … NOT OBSERVED`, `AC3 … FAILED`, `This is a gate on the merge`, `Do not
  merge on this retrospective's recommendation alone`, `Status: Complete — with an
  open gate`). Preserved `j-` original present. `cwf-manage validate: OK`.
  `backlog-manager validate` clean at both ends.

### Step 6: Consistency sweep
- **Actual**: found the `CHANGELOG.md:108` miss recorded above. Remaining
  `unquantified` / `every route` hits are all in the enumerated permitted-survivor
  set — this task's own wf files, the preserved `j-` original, the BACKLOG entries
  that quote the old phrasing as history, and unrelated tasks 238/248/251.
- **Open Decision 2 answered: no.** `.cwf/docs/tool-check-rules.md` has zero hits
  for either phrase. It documents the rule set, not the AC3 result, so nothing in it
  is falsified. Checked rather than assumed.

## Deviations from plan — mechanism and scope

**1. The two Task 256 files were edited directly, not through `/cwf-rollout` and
`/cwf-retrospective`.** `d-` recorded this as blocking Open Decision 3, expecting an
owner ruling. The owner directed execution instead, and the reasoning stands on its
own: the skills' pre-steps demand Task 256's branch and stage its whole directory
(`retrospective-extras.md`, Verify Git Branch / Retrospective Checkpoint Commit), so
they cannot make this edit from this branch without doing damage. The rule exists to
keep wf files phase-authored; it does not exist to freeze a closed task's factual
errors. Task 257's own wf files went through their skills throughout.

**2. `a-task-plan.md` success criterion 1 was restated in place.** As written it
required that no artefact still *describe* the gap as unquantified — unpassable,
because Step 4 preserves that exact phrase deliberately, and the only way to satisfy
it was to delete the preserved original, which is `a-`'s own Risk 2. Restated to
*conclude*, with the preservation clause made explicit; the original wording is
retained in an HTML comment beside it. Four criteria were duplicated by the first
edit and the stale copies removed.

**3. Open Decision 1 (amend Task 256's squashed commit message): dropped, not
answered.** The plan had flipped its default to *amend* on an audit-fidelity
argument. The owner's ruling was that nobody digs out a squashed commit message for
a version that was never published, and that pursuing it was inventing an issue.
Correct: `4655d427` is unmerged, main is at `v1.1.255`, no `v1.1.256` tag exists, and
256 and 257 will merge together — so no reader ever encounters the uncorrected
artefacts. The message is left as it stands, with no note anywhere.

**4. Nothing was folded in from the backlog.** The `wc` widening and the plan-diff
inputs both stayed out, per `d-` Scope Completion. No `.cwf/` runtime file was
modified.

## Changeset review — and the correction it forced

**All five reviewers returned `findings`, and they were right about the thing that
mattered.** The evidence directory this task committed to make a security-boundary
claim *falsifiable* was itself wrong, in two compounding ways.

### 1. The committed reproduction could not run, and failed toward its own answer
Found independently by security and robustness. `extract-bash.pl` emitted header
lines and a `%2d| ` index prefix; the committed `cmds.txt` is bare. So the
documented `./extract-bash.pl … > cmds.txt` produced a file every anchored pattern
rejects — meaning a reader re-deriving the measurement got **`allowed: 0` whatever
the layer contained.** The break silently confirmed the recorded result. Both
scripts were also committed `100644` while the README invokes them as `./`.

Fixed: bare list on stdout, counts and diagnostics on stderr, both scripts `0700`.
Verified end to end against a fresh Bash-holding reviewer transcript — the repaired
pipeline returns **`allowed: 1`** (`wc-lines`), which the broken one could not
produce under any input.

### 2. The classifier modelled one gate of three, and the error reached four artefacts
Found by all five lenses; the best-practice lens carried it furthest. `classify.pl`
hand-copied `wrap_pattern` and matched at the **pattern level** — the exact
re-derivation `d-` and the BACKLOG entry both warn against. `verdict()` runs a
shell-composition pre-filter *before* any permit is consulted
(`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:711-721`).

Rewritten to run the plugin's own `load()` and `verdict()` via `use lib`, following
`t/agent-scope-lint.t`, and to print the `AgentScope.pm` sha256 so drift is visible.
Re-running it overturned the headline:

| | Refused by | Fixable by widening? |
|---|---|---|
| **12 of 14** | composition pre-filter | **No** — "no allowlist entry can admit a composed one" |
| **2 of 14** | the allowlist | one width miss (`cwf-markdown-reader sections` by absolute path); one correct denial (`sed -n`) |

So **exactly one** demonstrated allowlist-width miss, not four. Three of the four I
had recorded as width misses are compounds that no permit could ever admit. This is
the **third** revision of this number, and each revision came from a reviewer or the
owner rather than from a gate.

Corrected in `h-rollout.md`, `CHANGELOG.md` (three sites), `j-retrospective.md`, the
evidence `README.md`, `d-`'s table and — most consequentially — the **Very High
BACKLOG entry**, which proposed designing a `git diff <rev-range> <path>` permit on
the strength of calls 5 and 7. Both are compounds; that permit would not have
admitted either. The entry now says so.

### 3. A factual error of mine, caught by regenerating from source
Every corrected artefact briefly said "`wc` has no permit at all". False:
`wc-lines` is in `DEFAULT_RULES` (`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:330-335`) and `wc -l *.md` alone is
admitted. The BACKLOG entry written during the original interrogation had this
right; my rewrite introduced the error. Corrected everywhere.

### Smaller findings applied
- `classification.txt` recorded a `$TMPDIR` layer path — proving the committed
  output had not been generated from the committed input. Now prints the basename
  and was regenerated from the committed files (TC-3).
- Silent failure paths closed: undecodable transcript lines are counted and warned
  about (the "14" now carries a stated bound); duplicate `tool_use` ids are
  collapsed; the walk sorts hash keys, so the positional citations in `h-`, `j-`
  and the README are reproducible.
- `cmds.txt` carries the data-not-instructions marker in band; `classify.pl` skips
  `#` lines so it can.
- The layer snapshot was checked equal to `DEFAULT_RULES` before committing, and the
  README now tells the next person to repeat that check — capturing a *locally
  widened* host's layer would publish that host's real bound.
- Cross-task references converted from markdown links to backticked paths, per
  `docs/conventions/cross-doc-references.md:19`. The Task-253 supersession covers
  the `§ "Heading"` partial-read form, not whole-file references.
- The BACKLOG attribution entry now cites the committed prototypes, so whoever
  builds the helper starts from them instead of re-deriving.
- `e-testing-plan.md` corrected: it declared the task codeless while the task
  commits ~90 lines of Perl, and gained **TC-10**, the negative case
  (`wc -l a; rm x` must DENY at the pre-filter) that would have caught finding 2
  before it reached the CHANGELOG.

### Not applied
- **Routing `classify.pl`'s layer load through `CWF::ToolCheck::load_layer`.** State
  is built from one layer via `load()`, so the lint, lockout guard, pre-filter and
  over-cap check all run; what does not is cross-layer `merge_rules` and the
  checked-in intersection. That is stated in the README as residual divergence
  rather than closed, because closing it means modelling a layer hierarchy the
  evidence directory has no use for.
- **Pre-compiling rule patterns with `qr//`.** The plugin deliberately stores
  pattern strings (`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:469-471`); the classifier now inherits whatever
  `verdict()` does, so this no longer applies to it.
- **Redacting `/home/matt/…` from `cmds.txt`.** Accepted, not fixed: it is verbatim
  evidence, and editing it would falsify the artefact.

## Blockers Encountered
None. Open Decision 3 was resolved by direction rather than blocking.

## Deferral Check
- [x] All steps from `d-implementation-plan.md` executed
- [x] Success criteria from `a-task-plan.md` met, except the comprehension criterion,
      which `e-` assigns to a `g-` read-through by design
- [ ] `b-`/`c-` — absent from the enumeration for a `hotfix`; not applicable
- [x] No planned work deferred
- [x] No follow-up task needed for deferred work

## Review: implementation-exec

### Security Review

**State**: findings

Summary: the committed reproduction of a security-boundary measurement cannot run as documented and its failure mode silently confirms the recorded result, and the classifier applies rules the real loader would drop

Report: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/implementation-exec/security.md`

### Best-Practice Review

**State**: findings

Summary: classify.pl models one stage of a three-stage decision path, so 12 of 14 pre-filter refusals are attributed to allowlist width in four committed artefacts

Report: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/implementation-exec/best-practice.md`

### Improvements Review

**State**: findings

Summary: the committed classifier hand-copies the plugin's regex wrapper and matches at pattern level instead of calling the shipped load/verdict path the test suite already wraps, which is the exact re-derivation the plan and the new backlog entry both warn against

Report: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/implementation-exec/improvements.md`

### Robustness Review

**State**: findings

Summary: the documented reproduction pipeline does not work and breaks in the direction that reproduces the headline, and the classifier converts two distinct error states into "denied"

Report: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/implementation-exec/robustness.md`

### Misalignment Review

**State**: findings

Summary: three of the four corrected artefacts state that `wc -l` has no permit while the shipped set and this changeset's own evidence file both carry one

Report: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/implementation-exec/misalignment.md`

## Pass 2 Results

Pass 1's record above is left intact as an audit trail, including the sweep claim
that turned out to be false. `g-testing-exec.md` failed TC-1 and TC-2 and recorded
security property (i) as not holding; this pass closes all three. Everything below
is new work, not a rewrite.

### Why there was a Pass 2 at all

Pass 1 fixed **four** artefacts, chosen as the ones carrying the falsified claim
*forward*. The claim was also **terminal** in two Task 256 phase files nobody
expected to re-read, and Pass 1's Step 6 sweep recorded a clean result over a
permitted-survivor set that had been enumerated from the plan's own edit set. A
check scoped by the decision under test can only confirm that decision. `g-` caught
it; the changeset reviewers then caught the same shape three more times inside `g-`
itself.

### Fix 1 — TC-1: the two terminal survivors

- **Planned** (by `g-`): an addendum on each, pointing at `j-` § Addendum (Task 257),
  preserving the original text under the owner's standing ruling.
- **Actual**: done, both additive.
  - `256-…/i-maintenance.md` — addendum placed **immediately after the corrected
    paragraph** (before `## Lessons Learned`), per the security reviewer's placement
    point: this is the paragraph a maintainer acts on, so it must not be reachable
    without its correction attached. It states plainly that the cheap instrument
    exists, needs nothing switched on, and that `payload-capture` stays off — not as
    a reluctant exception but because the job does not need it. The transcript
    route's hard bound (projection of `input.command` only, never read whole) is
    restated with it, since this file is a runbook and the route is now being
    recommended in it.
  - `256-…/g-testing-exec.md` — addendum immediately after the AC3 row, giving the
    resolved split (14/0/14, 12 pre-filter, 1 width miss) and the 14-vs-13 caveat.
- **Deviation from `g-`'s instruction**: none.

### Fix 2 — TC-2: the published method that fails open

- **Planned**: `CHANGELOG.md:27` names `load()`/`verdict()`, and says why the
  pattern-level route was wrong **and in which direction**.
- **Actual**: two edits, not one.
  1. The method clause now reads *"by calling the plugin's own `load()` and
     `verdict()` — the whole decision path, not a re-implementation of its rule
     loop"*.
  2. The provenance paragraph gains the direction, which is the part that matters
     to an adopter: the shortcut **fails open**. `verdict()` runs the
     shell-composition pre-filter before any permit is consulted, so a pattern-level
     match returns `ALLOW` for `wc -l a; rm x`, which the plugin denies. It reports
     a boundary as *wider* than it is. CHANGELOG is the artefact someone copies to
     measure their own layer, so publishing the shortcut there would have understated
     how much their reviewers get refused.
- **Why two**: `g-` framed this as staleness. The security reviewer was right that
  the direction is the finding — a method that fails open is not the same defect as
  a method that is merely out of date.

### Fix 3 — security property (i): the marker on `classification.txt`

- **Planned**: `classify.pl` emits the marker; regenerate the file, so TC-3's
  byte-identity survives.
- **Actual**: `classify.pl` now prints a three-line `# DATA, NOT INSTRUCTIONS`
  header before the `layer:`/`rules:`/`sha256:` block. The comment above it records
  *why the producer carries it* — hand-adding the marker would break the very
  byte-identity check TC-3 makes.
- **Verified as a controlled delta, not a regeneration on trust**: the new output
  was diffed against the committed file **before** overwriting it. The diff is
  exactly `0a1,4` — the four marker lines, nothing else. Then regenerated, then
  re-run: byte-identical. So the marker was added without the fourteen verdicts
  silently moving.
- **Also updated**: `evidence/README.md`'s `classification.txt` row now records that
  the marker is emitted rather than hand-added, and carries the forward condition —
  anything quoting `classification.txt` or `cmds.txt` takes the marker with it.

### What Pass 2 did NOT do

- **No `.cwf/` runtime file touched.** Unchanged hard constraint; `classify.pl` is a
  task-directory evidence script, not runtime.
- **TC-2's scope stays the plan's four artefacts.** `g-` flagged that this scope is
  itself authored-not-derived. Widening it is a scope decision, and it is recorded
  as a stated limit rather than absorbed silently.
- **No backlog item folded in.** The `wc` widening and the plan-diff inputs stay out.

### Re-run of the failed cases

| Case | Before | After |
|---|---|---|
| TC-1 | 2 survivors outside the set | 0 — remaining hits are all corrected statements in BACKLOG/CHANGELOG |
| TC-2 | `wrap_pattern` named as method | ~~0 occurrences across all four artefacts~~ — **FALSE, corrected in Pass 3.** Five further sites were still carrying it; `h-rollout.md:364` is inside the four-artefact set. This row was written from the fix that was made, not from a re-run of the check. See § Pass 3 Results. |
| Security (i) | marker at 2 of 3 sites | 3 of 3 present, but only **1 emitted** — see § Pass 3 Results |
| TC-3 | byte-identical | still byte-identical after regeneration |
| TC-8 | `OK` | `OK` |

## Pass 2 Changeset Reviews

The Pass 1 blocks above are left as recorded. All five reviewers returned
`findings` on Pass 2, classified by
`security-review-classify --dir … --phase implementation-exec --expect
security,best-practice,improvements,robustness,misalignment`;
`changeset-context: present`. Reports preserved under
`implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/implementation-exec-pass2/`.

**They converged on one target.** The three prose fixes drew almost no fire; the
**evidence scripts** drew all of it. That is the right result — those scripts are
now an *exemplar*, because `CHANGELOG.md` and `evidence/README.md` both invite an
adopter to reproduce the measurement with them, so a defect in them propagates
further than a one-off task script's would.

### Security — **State**: findings
`…/plan-reviews/implementation-exec-pass2/security.md`

- **Backtick with an interpolated path** (`classify.pl`): ``sha256sum '$mod'`` —
  single quotes neutralise most metacharacters, but a checkout path containing `'`
  closes the span. Safe on this host; not safe as a published exemplar. **Fixed**:
  `CWF::ArtefactHelpers::compute_file_sha256`, core `Digest::SHA`, no subprocess.
  This also fixes the second-order defect the reviewer noted — `sha256sum` is
  absent on macOS, a hard portability constraint here, where the stamp degraded to
  a literal `unknown` in a committed artefact whose only job is making drift
  visible. *(Tension acknowledged: there is a recorded preference for the external
  binary on implementation-diversity grounds. That applies at a verifier/producer
  boundary; this is a provenance stamp emitted by the producer itself, so it is not
  that boundary. Recorded rather than assumed.)*
- **Uncounted input drops**: `classify.pl` skipped `#` lines with no tally, and the
  footer printed only `allowed`/`denied`. A dropped line lowers `denied`, and a
  smaller `denied` reads as "the allowlist is fine" — **failing toward the recorded
  answer**, for the third time in this task. **Fixed**: `markers skipped: N` and
  `(classified: N)` now print, and the total reconciles against the extractor's
  `Bash tool_use calls`.
- **The marker is positional** and does not survive a partial diff hunk. **Not
  closed — stated.** Recorded as residual 4 in the README with the operative rule
  (*regenerate whole, never in part*) and echoed in the emitted header itself.

### Robustness — **State**: findings
`…/plan-reviews/implementation-exec-pass2/robustness.md`

- **The one that mattered most**: `classify.pl` rendered *every* `abstain` as
  `ALLOW`, including the plugin's **lockout abstain**. A layer that is `{}`,
  mis-keyed, or fully dropped by the lint yields zero kept rules, and the script
  would have printed `ALLOW` for every command and reported the boundary **wide
  open at exit 0**. **Fixed two ways**: it now refuses to run on a zero-rule layer
  (verified — dies with a diagnostic), and an abstain that no kept rule accounts
  for prints as its own `ABSTAIN no-rule-hit` outcome counted as a denial, never
  folded into `ALLOW`.
- **Newline flattening flips a verdict, permissively**: `extract-bash.pl` escapes
  embedded newlines so one command occupies one line, but the plugin refuses a real
  newline as composition while the two-character `\n` sails past the pre-filter —
  `wc -l a\nrm x` then matches `wc-lines` end to end. **Fixed** by counting and
  warning; none of the 14 committed commands contains a newline, so the published
  result is unaffected, and the exposure was entirely in the reuse route.
- **Dead guard** (`next unless defined $r->{regex}` *after* the call it guards) —
  removed with the hand-rolled loop.
- **TC-3's sha coupling** — a legitimate `AgentScope.pm` change reddens TC-3 on the
  sha line alone. Real, and **not fixed here**: splitting the assertion is an `e-`
  change, and this pass is closing `g-`'s failures, not re-planning the test. Noted
  for the re-run.

### Improvements — **State**: findings
`…/plan-reviews/implementation-exec-pass2/improvements.md`

- **The ALLOW-attribution loop re-implemented `rule_matches`** — the precise
  re-derivation this task exists to condemn, one level down. Worse, it
  **double-wrapped**: `load()` writes the wrapped pattern back into `regex`, so
  `wrap_pattern($r->{regex})` produced `\A(?^aa:\A(?^aa:…)\z)\z`. It matched anyway,
  which is why nothing caught it. **Fixed**: `CWF::ToolCheck::rule_matches` with
  `compile_perl` for predicate rules — the same sub `verdict()` calls.
- **`FindBin`** replaces `dirname(__FILE__)` + `BEGIN`, matching every other Perl
  entry point in the repo including `t/agent-scope-lint.t`, the file this script
  says it follows.
- **Not taken**: replacing the layer read with `read_json_file`. The helper decodes
  raw bytes where this script uses `->utf8->decode`, so it is the weaker of the two
  on non-ASCII `guidance` strings. Reuse would be smaller code and worse behaviour.

### Misalignment — **State**: findings
`…/plan-reviews/implementation-exec-pass2/misalignment.md`

- **The mis-attribution survived into the entry that briefs the fix.** `BACKLOG.md`
  Issue A said *"anchoring is the control that currently excludes them"* and `d-`'s
  corrected table row said the compound *"defeats the `\A…\z` anchor"* — carrying a
  `*(Corrected in f-)*` marker, so it read as verified. Both are the pre-filter /
  allowlist confusion this whole task exists to correct. **Both fixed**, and `d-`'s
  marker now records that the row was corrected *twice*.
- **The glob was never a problem.** Issue A listed `Glob` as a shell-construct
  design question. `shell_composition()` tests `[\n\r]` and
  ``index(";|&<>()$`", $ch)`` — `*` is in neither — and `ARGS` admits `*.md`, so
  `wc -l *.md` passes both gates today. The follow-up task would have spent design
  effort on a non-problem. **Fixed.**
- **A second unmatched instructed form**: Issue A framed the width miss as the
  absolute-path form only, but the shipped instruction corpus mostly says
  `cwf-markdown-reader sections <file>` by **bare name**. Since the permitted set is
  defined as mirroring CwF's own instructions, both are in scope. **Added.**
- **The rule was documented before it was measured.** Four artefacts cited only
  source. `.cwf/docs/conventions/subagent-tool-selection.md:69-76` and
  `.cwf/docs/glossary.md` § "bounded agent" already state it in prose. **Now cited**
  in the README, `h-` and the BACKLOG entry, so the next person does not re-derive
  it a fourth time.
- **Bare-basename citations** promoted to repo-relative paths in the files this task
  authored. Pre-existing ones in Task 256's `h-`/`i-` left alone — out of scope, and
  churn there is diff noise.

### Best-Practice — **State**: findings
`…/plan-reviews/implementation-exec-pass2/best-practice.md`

- **The reviewer identity was wrong and undeclared.** `classify.pl` passed
  `agent_type => 'cwf-plan-reviewer-security'` while reproducing the
  `cwf-plan-reviewer-robustness` transcript. Inert today — `is_subagent_call` tests
  token shape, not value — but the plugin records `agent_type` as *"the field a rule
  set would ever want to discriminate on"*, so the README's claim to reproduce that
  run would have become false the moment a per-type rule landed, with nothing going
  red. **Fixed**, and listed as a stated residual.
- **The finding I am accepting rather than closing**: scoring security property (i)
  as *closed* by the marker treats a convention as a control. The real exposure —
  `classification.txt` reaching a reviewer's read path with no README beside it —
  is not addressed by a file-top comment, and a containment control (e.g. excluding
  `evidence/` from changeset construction) was never attempted. **The property is
  therefore recorded as mitigated, not closed**, and the containment question is
  named as open. `g-` used exactly this test against property (ii) and exempted
  property (i) from it; that asymmetry was the finding.

### What Pass 2's review did NOT change

The measurement is unchanged: **14 calls, 0 allowed, 14 denied, 12 at the
pre-filter, 1 demonstrated width miss.** Every fix above is to the instrument's
failure modes on *other* inputs, or to prose. `classification.txt` was regenerated
and diffed at each step; the fourteen verdicts never moved.

## Pass 3 Results

Pass 3 closes the two `g-` Pass 2 failures and the two hygiene items its Status block
ordered. Four items, one of them a code defect; the other three are wrong or missing
words.

**Scoped by a sweep, not by the finding list.** The g- Pass 2 record named six TC-2
sites and closed with *"correct all sites, scoped by the derived grep and not by this
list"* — because taking the edit set from where a defect was *found* is the failure
that made Pass 2 necessary, three times over. Pass 3 ran the sweeps first and edited
what they returned.

### Fix 1 — TC-2: the falsified split and the method that produced it

`grep -rn 'wrap_pattern' --include='*.md' .` plus a widened
`grep -rn '4 of 14\|4 false negative\|4 intent-level\|throwaway script'`. Six sites
corrected, all to the same shape CHANGELOG.md:27 already carries — *"by calling the
plugin's own `load()` and `verdict()` — the whole decision path, not a
re-implementation of its rule loop"*:

1. **`256-…/h-rollout.md:364`** — method corrected. The file already stated the right
   split below it; it now states the right route to it.
2. **`BACKLOG.md` § Correcting the record** — *"The margin is 4 of 14, in two
   causes"* → **exactly one of 14**, with the twelve pre-filter refusals and the two
   missing `git` permits named, and the old figure retained as a
   *superseded-and-why* sentence. This is the paragraph that tells the follow-up task
   what to fix, so it was the most load-bearing of the six.
3. **`BACKLOG.md`, the fourth-route paragraph** — *"scored 4 false negatives in two
   causes"* → the corrected split, with the method named.
4. **`BACKLOG.md` § Why this is still worth a task** — the `\A(?^aa:…)\z` wrapper was
   **recommended as the fidelity route**. That is the defective shortcut endorsed
   with a fidelity argument attached. Replaced with the decision path, and the
   dangerous half re-identified: re-deriving the *decision*, not the *matcher*.
   `"throwaway scripts"` corrected — both are committed.
5. **`BACKLOG.md` § Scope** — *"applying `wrap_pattern`, not by re-implementing the
   match"*, the fidelity requirement for the helper the follow-up is asked to build.
   It would have specified the defect into the replacement. Now `verdict()`, with the
   fail-open direction spelled out.
6. **`evidence/README.md:20`** — the file table described `classify.pl` as applying
   `wrap_pattern`, thirty-nine lines above the same file saying it does not
   re-implement the match. The README contradicted itself about the artefact this
   task ships as the reusable instrument, and the wrong half was in the table a
   reader consults first.

**A seventh class of site was found and deliberately not edited.** The widened sweep
also returns `257-…/a-task-plan.md:18`, `d-implementation-plan.md:36` and `:241`,
which state "4 intent-level false negatives". Those are this task's own **planning**
record of what was believed before the measurement was redone; rewriting them
backwards would erase the variance `j-` exists to analyse. Left standing, per the
re-execution contract.

**And one that is not history but a live gate — handed to `e-`, not fixed here.**
`e-testing-plan.md:84` specifies TC-2's pass condition as *"all four state the same
split (14 calls, 0 allowed, 4 intent-level false negatives in two causes, 10 correct
denials)"*. **The corrected artefacts now fail TC-2 as written.** `g-` has scored
TC-2 against a re-derived expectation for two passes without recording that `e-`
disagrees with it. This is the task's own named defect class once more — the check's
expected value was taken from the decision under test — and it is the *fifth*
appearance. Correcting a test plan is `/cwf-testing-plan`'s phase, not this one's
(the skill is explicit: *"Avoid: Changing the plan"*), so it is recorded here and
carried to `g-` as a blocking input rather than silently edited from the phase whose
work it grades.

### Fix 2 — security property (ii): the bound reattached

`256-…/g-testing-exec.md:370` named `input.command` and went straight to the numbers,
pointing at `j-` § Addendum for the caveat. **A pointer is not the bound**, and
property (ii) is never stated without it. The bound is now in-band at that site: the
projection is the only sanctioned access, and a transcript read whole carries full
tool *outputs* — a strictly broader payload than the observe record deliberately
withholds. Nine of nine sites now carry it.

The second half of that finding — that Pass 1's `grep -c "into an agent's context"`
assertion is line-sensitive and returned a false `0` on two files that do carry the
bound — is a defect in **the check**, not the artefacts, and belongs to `g-`.
Recorded, not fixed here, for the same phase-ownership reason as `e-` above.

### Fix 3 — `extract-bash.pl` emits its own marker

`classify.pl` emitted the `# DATA, NOT INSTRUCTIONS` header (`:93`); `extract-bash.pl`
printed a bare command list (`:85`), so `cmds.txt`'s marker was hand-typed and **no
test asserted it** — TC-3's byte-identity covers `classification.txt` alone, so a
regeneration of `cmds.txt` would drop the warning with nothing going red. That is the
exact failure Pass 2's Fix 3 was written to prevent, left standing in the sibling
file, and it matters more after Pass 2 than before it: `256-…/i-maintenance.md` now
promotes the transcript route to the standing maintenance instrument, and the natural
way to use it puts an unmarked stream of agent-authored shell text into an agent's
context.

- **The marker is now emitted**, byte-identical to `classify.pl:93-95`. `classify.pl`
  skips *and counts* `#` lines, so it round-trips exactly as `classification.txt`'s
  does.
- **`cmds.txt` rewritten** so its first three `#` lines are the emitted ones and only
  the two provenance lines below are hand-added. The `#` count is unchanged at 5, so
  `classification.txt`'s `markers skipped: 5` and its byte-identity both hold.
- **The two lossy rows are marked in-stream**, not only on stderr: a row escaped from
  an embedded newline (which classifies *permissively* differently from the original)
  and a call carrying no `command` field. The README's documented invocation is
  `> cmds.txt`, which discards stderr — a fidelity caveat in a discarded stream reads
  as no caveat at all.

Verified against a four-line synthetic transcript covering all three row kinds: the
marker is emitted, both lossy marks land immediately above their rows, and the whole
file feeds back through `classify.pl` cleanly (`markers skipped: 8`). The escaped
row classifies `ALLOW wc-lines` where the original would be denied — the documented
divergence, now visibly marked in the artefact rather than only in a stderr warning.

Property (i) can now be scored over **three emitted markers**. It remains
*mitigated, not closed*: the marker is per-file so it does not travel into a partial
diff hunk, and the containment question was never attempted. `README.md` states that
residual in-band.

### Fix 4 — `classify.pl`: the undeclared dependency

`classify.pl:45` calls `JSON::PP->new->utf8->decode`, and the `use JSON::PP;` line
was lost in Pass 2's rewrite. It works today only because `CWF::ToolCheck` imports
JSON::PP first — a private detail of a module this script merely consumes. **The only
real code defect in Pass 3**, and its failure mode is the worst-placed kind: it would
break for someone reproducing our published numbers from a different load order, not
for us. One line restored, with the reason recorded beside it.

### Verification

| Check | Result |
|---|---|
| `./classify.pl observe-settings.json cmds.txt` vs committed `classification.txt` | **byte-identical** (TC-3 holds; 14 calls, 0 allowed, 14 denied unmoved) |
| `extract-bash.pl` → `classify.pl` round trip on a synthetic transcript | marker emitted and skipped-and-counted; both lossy marks in place |
| `grep -rn 'wrap_pattern' --include='*.md' .` outside `plan-reviews/` and `g-` | 0 as a live method claim |
| `grep -rn '4 of 14\|4 false negative\|4 intent-level'` | remaining hits are this task's planning record and two explicit *superseded-and-why* sentences |
| `cwf-manage validate` | clean |
| `backlog-manager validate` | clean |

### What Pass 3 did NOT do

- **No guard on what layer file `classify.pl` is given.** Withdrawn in full under the
  owner ruling recorded in `g-`'s Pass 2 security block: CwF does not pre-judge the
  operator's own choices — their config, their allowlist, files they chose to fetch —
  **and must not claim to**. State the limit, do not build the guard; an implied
  guarantee is worse than a stated gap because somebody relies on it.
- **`README.md` residual 2 left alone.** The finding against it was rejected with
  reasoning in `g-`: all three provenance branches key on `checked-in`, so the
  documented mislabel really is inert and the residual is accurate as written.
- **No `.cwf/` runtime file touched**, no backlog item folded in, and AC9/FR8 remain
  recorded as unmet with the Outstanding Gate intact.
- **The measurement did not move.** 14 calls, 0 allowed, 14 denied, 12 at the
  pre-filter, exactly one demonstrated width miss.

## Pass 3 Changeset Reviews

All five launched in parallel; all five returned `findings`. Verdicts from
`security-review-classify --dir … --phase implementation-exec --expect
security,best-practice,improvements,robustness,misalignment`, never from what a
reviewer said. `changeset-context: present`.

### Security — **State**: findings
Report: `plan-reviews/implementation-exec-pass3/security.md`

**Finding 1 — APPLIED, and it is the most valuable of the round.** A Bash call whose
text *begins* with `#` is silently deleted from the measurement. `classify.pl` skips
any line matching `\A\s*#` and tallies it under `markers skipped`; nothing
distinguishes a producer-emitted marker from a command that opens with a comment —
and the newline-flattening introduced in Fix 3 turns a multi-line command starting
with a comment into exactly such a row. The reviewer reproduced it end to end on a
synthetic transcript: two calls in, one classified. **The lost row lowers `denied`**,
which is the direction this task names as dangerous three separate times, and it is
structurally the same undercount as the 14-vs-13 gap the instrument was built to
explain. The instrument had the defect it was diagnosing.

Fixed in band, as the reviewer proposed: `extract-bash.pl` emits `# calls: N` inside
the marker block and `classify.pl` **dies** if the classified row count disagrees.
The assertion had to live inside the artefact — the documented invocation is
`> cmds.txt`, which discards the stderr counts the old reconcile relied on. Verified
both ways: the committed list reconciles at 14, and an adversarial fixture (a
`#`-opening command plus an empty command string) fails loudly at exit 255 instead of
publishing `denied: 1`.

**Finding 2 — APPLIED.** The `use lib` three-level climb is a positional invariant
that nothing stated. Fails closed today; now commented.

### Robustness — **State**: findings
Report: `plan-reviews/implementation-exec-pass3/robustness.md`

**1 — APPLIED.** An empty-string `command` is *defined*, so it was not a placeholder:
counted by the extractor, dropped uncounted by the classifier, gone from every total.
Same signature as finding 1 above and covered by the same `# calls` assertion, plus
its own in-stream mark and stderr count.

**2 — APPLIED.** Duplicate `tool_use` ids collapsed **first-wins**, which under the
script's own stated premise keeps the *streaming partial* — and a truncated command
classifies permissively (`wc -l foo` is a prefix of `wc -l foo; rm x` and matches
`wc-lines` end to end). Now keeps the longest text and reports any disagreement. The
adversarial fixture demonstrates the fix in the safe direction: the kept row denies
where the discarded prefix would have been allowed.

**4 — APPLIED in part.** `activation` was loaded and never consulted, while
`README.md` closed its residual list with a completeness claim. `classify.pl` now
prints it with an explicit "recorded, not applied" qualifier, and it is residual 5.
The completeness sentence is downgraded to what was *checked*. Also applied: the
header comment documented two row kinds while the code emits three (`ABSTAIN
no-rule-hit`), and that row printed through a `%-5s` field so its columns overflowed.

**5 — APPLIED.** Fix 4's four inserted lines invalidated three `file:line`
self-citations in the same changeset. Removed rather than re-derived: a brittle
citation that `cwf-manage validate` cannot check is a liability, and this is the
task's own defect class reproducing itself in its final pass.

**3 — NOT APPLIED, recorded.** Neither script is exercised by `prove -r t/`, and the
`e-` rationale for that ("no second user") was reversed by Pass 2's own finding that
these scripts are now an exemplar. Correct, and it is an `e-` decision — carried
forward with the other two `e-` items rather than built here.

### Best-Practice — **State**: findings
Report: `plan-reviews/implementation-exec-pass3/best-practice.md`

**1 — APPLIED** (same as robustness 5, found independently). **3 — APPLIED**: the
extractor inferred decode failure from an undefined return, so a line that is the
literal `null` decoded cleanly and was still scored undecodable — widening the stated
confidence bound on a line that had no problem, in the one direction a bound-setting
counter must not err. Now branches on whether the decode threw.

**2 — NOT APPLIED, recorded.** `cmds.txt` is bare runnable shell under a per-file
marker where its sibling prefixes every row with a verdict column. The reviewer
explicitly does not call a recorded boundary a defect; the useful part is that the
structural alternative is demonstrated one file away. Folded into the BACKLOG entry
for the durable helper. **4 — NOT APPLIED**: POD, against a house pattern of 2-in-36.

### Improvements — **State**: findings
Report: `plan-reviews/implementation-exec-pass3/improvements.md`

**2 — APPLIED.** The emitted marker forked CwF's own marker string by one letter:
the repo's is `DATA, NOT INSTRUCTION` (singular), defined in `.cwf/docs/glossary.md`
and emitted by `security-review-changeset`. A repo-wide grep for the canonical form
returned **zero** hits in `evidence/` — missing the two files that most need to be
found by it, and the marker *is* the control property (i) is scored against.
Converged; `classification.txt` regenerated.

**4 — APPLIED as a BACKLOG addition.** The `load()`/`verdict()` pair is now a second
hand-copy of `t/agent-scope-lint.t`, and the follow-up entry would make it a third.
The entry now names the extraction, and the upstream fix that removes the
rule-renaming loop.

**3 — APPLIED as a BACKLOG addition.** The containment control recorded as "never
attempted" exists: `security-review-changeset` already reads
`security.review.exclude-paths.review`. Recorded with the reviewer's two caveats —
scope it to the data files, since excluding `evidence/*.pl` would have suppressed the
review that found the fail-open classifier, and keep the glob off the protected
floor. **Not** applied in this pass: it is a config change to the reviewer's own
input, and doing that in the phase whose review it would narrow is the wrong order.

**1 — NOT APPLIED, recorded, and it is the sharpest structural finding of the
round.** The split is restated in full at ten sites, `e-testing-plan.md:84`
**mandates** that duplication, and TC-2 has now failed twice chasing the copies. The
right shape — one canonical statement, every other site a pointer — is already stated
in the same plan for TC-4. This is the third independent argument this pass that
`e-` needs correcting, and it strengthens the handback rather than adding to it.

**5 — NOT APPLIED**, see misalignment 3.

### Misalignment — **State**: findings
Report: `plan-reviews/implementation-exec-pass3/misalignment.md`

**1 — APPLIED** (same as improvements 2). **4 — APPLIED**: `256-…/i-maintenance.md`
is a *runbook*, and its addendum pointed a maintainer at a task-directory artefact
with no signal that a proper helper is pending. One clause added.

**2 — APPLIED as a citation.** `.cwf/docs/fork-prompt-cache.md` already carries a
**stronger** bound on subagent transcripts — automation "must emit only the numeric
`usage` counters". Two positions on one corpus now exist and the newer did not know
the older was there. The addendum now cites it and states the scope distinction
(cross-project session tree read by a human, versus one named `output_file` from the
run under measurement) without relaxing either. `.cwf/` is untouched, per TC-9.

**3 — NOT APPLIED.** The `§` versus link citation form: the reviewer flags the
genuine conflict itself — `cross-doc-references.md` supersedes `§`, while
`subagent-tool-selection.md`, also in the alignment set, still prescribes it. Two
entries disagree and churning new prose on a contested rule mid-pass is not worth it.
Recorded.

### What Pass 3's review did NOT change

**The measurement is unchanged: 14 calls, 0 allowed, 14 denied, 12 at the pre-filter,
exactly one demonstrated width miss.** `classification.txt` was regenerated after the
marker and header changes and diffed row by row — the fourteen verdicts, their reason
numbering and their order are identical. Every fix above is to the instrument's
behaviour on *other* inputs, or to prose.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec 257 (Pass 3) — re-run the matrix. **Four inputs
are carried forward as `g-`/`e-` work, not `f-` work**, three of them converging on
the same file:

1. `e-testing-plan.md:84` still specifies TC-2's pass condition as the falsified
   "4 intent-level false negatives" split. **The corrected artefacts now fail TC-2 as
   written**, so the expectation must be corrected via `/cwf-testing-plan` before it
   can be scored honestly.
2. TC-2 as specified *mandates* restating the full split at every site, which is why
   it has now failed twice chasing copies. Restate it as **one canonical statement,
   every other site a pointer** — the shape `e-`'s own TC-4 already requires — which
   is both cheaper to satisfy and a check that cannot pass while a stale copy exists.
3. Property (ii)'s assertion `grep -c "into an agent's context"` is line-sensitive
   and returned a false `0` on two files that do carry the bound. Re-express it so it
   cannot fail on line wrapping.
4. Neither evidence script is exercised by `prove -r t/`. `e-` ruled that out on the
   grounds that there was no second user; Pass 2 established there is one. Revisit
   the automation decision on its corrected premise.
**Blockers**: None.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
