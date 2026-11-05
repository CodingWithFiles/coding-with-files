# Exclude reviewed wf files from exec changesets - Testing Execution
**Task**: 244 (feature)

## Task Reference
- **Task ID**: internal-244
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/244-exclude-reviewed-wf-files-from-exec-changesets
- **Template Version**: 2.2

## Goal

Execute `e-testing-plan.md`, and evaluate the measurement bar it stated in advance —
including the possibility of failing it.

## Test Results

`prove -r t/` bare, 86 files, **1375 tests** (final count, after the testing-exec review
fixes).

### Unit — the classifier (`t/changeset-reduction.t`, 23 subtests)

`e-` numbered these TC-U1…U19 against a design that had not been built yet; the file
numbers them by guard order. The mapping is one-to-one except where noted.

| `e-` case | Where | Status |
|---|---|---|
| TC-U1 `\|L\|==2` clean ⇒ `unchanged-since`, W = L[1] | TC-U7 | PASS |
| TC-U2 `\|L\|==3` ⇒ `changed-after`, W = L[1] | TC-U8 | PASS |
| TC-U3 `\|L\|==1` ⇒ `never-authored` | TC-U6 | PASS |
| TC-U4 no history entry ⇒ `untracked` | TC-U5 | PASS |
| TC-U5 dirty tree ⇒ `uncommitted-modification` | TC-U9 | PASS |
| TC-U6 absent from tree ⇒ `deleted` | TC-U3 | PASS |
| TC-U7 non-regular ⇒ `not-regular-file` | TC-U2 | PASS |
| TC-U8 `$ok` false ⇒ **every** candidate `unresolvable-history` | TC-U4, TC-U16 | PASS |
| TC-U9 newline in path ⇒ `unsafe-path` | TC-U1 | PASS |
| TC-U10 control char ⇒ `unsafe-path` | TC-U1b | PASS — **added during this phase**, see below |
| TC-U11 `\|L\|==2` + clean + newline ⇒ `unsafe-path` | TC-U11 | **PASS** — the highest-weight row |
| TC-U12 `\|L\|==2` + clean + symlink | TC-U12 | PASS |
| TC-U13 `\|L\|>2` + dirty ⇒ precedence-defined | TC-U15 (`changed-after`) | PASS |
| TC-U14 `\|L\|==2` + clean + deleted ⇒ `deleted` | TC-U3 | PASS |
| TC-U15 empty candidate list ⇒ empty list, not `undef` | TC-U17 | PASS |
| TC-U16 `--wf-step=a`: nothing lettered earlier | TC-244-10 (integration) | PASS — see deviation |
| TC-U17 missing named key ⇒ croak | TC-U19 | PASS |
| TC-U18 unrecognised named key ⇒ croak | TC-U19 | PASS |
| TC-U19 `render_block` shape | TC-U20, TC-U21, TC-U22 | PASS |
| — | TC-U10, TC-U13, TC-U14, TC-U18 (further precedence/boundary rows) | PASS |
| — | **TC-U23** — `render_block` on an *unsafe-path record* | PASS — **added after review** |

**TC-U1b added during execution.** `e-` asked for a control-character row and the file had
only the newline row. A newline is the character that breaks the block open; a bare control
character does not, so it would have been easy to call the newline row sufficient. It is
not — the guard's contract is a closed safe *set*, not a blocklist of today's dangerous
character, and only a second row proves the code implements the former.

**TC-U23 added after the changeset review**, covering the `render_block` defect the
robustness reviewer found: the classifier deliberately emits a record for an `unsafe-path`
candidate, so the renderer is *guaranteed* to see that input, and every existing row
rendered only safe paths. `e-`'s TC-U19 asked for "record lines carry basenames" and did
not think to ask what a basename could contain.

### Unit — collectors

| `e-` case | Result |
|---|---|
| TC-C1 — git failure on the history pass returns `({}, 0)`, not a bare `return;` | **NOT DIRECTLY TESTED** — see Gaps |
| TC-C2 — the working-tree probe runs before `git add -N` | PASS — `TC-C2` in `t/security-review-changeset.t`, **added during this phase** |

TC-C2 is worth a note because it is the one ordering constraint in the change that a diff
comparison cannot see. `git add -N` makes an untracked file look tracked-and-modified, so a
probe running after it reports `uncommitted-modification` for a file that is actually
`untracked`. Both verdicts *supply* the file, so the changeset is byte-identical either
way — only the disclosure block records which the collector saw. The test asserts on the
block.

### Integration — synthetic repos (`t/security-review-changeset.t`)

| `e-` case | Where | Status |
|---|---|---|
| TC-244-1 earlier phases written once ⇒ absent, `unchanged-since` | TC-244-1 | PASS |
| TC-244-2 amended phase ⇒ present, anchored at `W(f)` | TC-244-2 | PASS |
| TC-244-3 non-wf portion byte-identical to the pre-change helper | TC-244-3 | PASS — mechanism changed, see below |
| TC-244-4 production count, exit code, `wrote <N>` == `wc -l` | TC-244-4 | PASS |
| TC-244-5 `-docs.out` omits the same set, carries the block | TC-244-5 | PASS |
| TC-244-6 symlink + deletion both reach the block | TC-244-6 | PASS — fixture corrected, see below |
| TC-244-7 `-z` log parser vs an embedded-newline path | TC-244-7 | PASS |
| TC-244-8 anchor cannot conceal drift | **REPLACED** — TC-244-8 now proves the review point may predate the anchor | PASS |
| TC-244-9 unknown task type cannot widen the omitted set | TC-244-9b | PASS — **added during this phase** |
| TC-244-10 merge commit ⇒ true `\|L\|` | **TC-244-14, and it FAILED first** | PASS after fix |
| TC-244-11 drift diff fails ⇒ file returns to the primary diff | — | **NOT DIRECTLY TESTED** — see Gaps |
| — | TC-244-10 — a phase absent from the task type reduces nothing | PASS |
| — | TC-244-11 — uncommitted modification supplied from `W(f)` | PASS |

**TC-244-10 (`e-`) is the case that earned its place.** `e-` asked for a merge fixture
because default path-limited simplification can prune an intermediate modification. The
real defect was worse and adjacent: `git log --name-only` emits **no paths at all** for a
merge commit, and `--full-history` does not change that — it governs simplification, not
merge diff emission. A file whose content arrives *in* the merge kept `|L| == 2` and was
**omitted unreviewed**. Two changeset reviewers found it independently; I reproduced it on a
fixture before acting, and reproduced the fix. `--diff-merges=first-parent` added,
`TC-244-14` pins it. Without `e-` naming this fixture class at all, nothing in the suite
built non-linear history.

**TC-244-3's mechanism had to change twice.** `e-` specified `git show <base>:<path>`. Two
problems, both found by running it: the fetched helper dies on `use CWF::Common` unless it
sits in a `<root>/scripts/command-helpers/` shape (and a helper that dies emits an empty
changeset that compares equal to anything, so the test would have passed while testing
nothing); and once the change is committed, `HEAD:<path>` *is* the changed helper, so the
test compares a run against itself. It now walks the helper's own history for the newest
revision that predates the reduction — self-maintaining, no sha to update.

**TC-244-8 was replaced rather than fixed.** `e-` describes it as "the proof of the
unbounded-history decision: bounding classification by an anchor read out of a candidate
file would let a tampered `a-` conceal its own tampering." Building it showed the premise
does not hold: advancing the anchor removes the file from the changeset via `git diff`,
before the reduction is consulted at all, and — more importantly — bounding history at the
anchor would be *fail-safe* for omission, because a shorter commit list means `|L| < 2`
means supplied. The decision to read history unbounded is right; `c-`'s stated reason for it
was not. TC-244-8 now proves what unbounded history actually buys and what a bounded read
could not do: a file authored **before** the anchor and drifted after it is still anchored
at its own authoring commit. Both `c-`'s copy of the rationale and the module POD were
corrected to the claim that is true.

### Consumer

| `e-` case | Where | Status |
|---|---|---|
| TC-244-12 — reduced artefact still parses, no new `defects:` | `t/alignment-resolve.t` | PASS |
| TC-244-13 — degraded token when the block is absent | `t/security-review-classify.t` | PASS, extended |

TC-244-12 also verified live before the test was written:
`alignment-resolve --changeset=<reduced artefact>` returns `defects: 0  filtered: 3`, so
`git apply --numstat` tolerates the leading comment run and the `Applies-to` filter is
**not** disabled wholesale. `e-`'s recorded fallback (append the block after the diff) was
not needed.

TC-244-13 grew four cases beyond the plan, three of them from review findings: marker
must be at the head, not anywhere; an unreadable artefact reports `unreadable` rather than
degrading to the one state that prints nothing; an over-cap run inspects the doc-scoped
artefact; an empty or absent artefact says nothing at all.

## Non-Functional Tests

**NFR1 (performance) — PASS, and the plan's claim needed correcting.** Measured with
`GIT_TRACE=2` rather than by timing. The reduction adds exactly **two** git processes —
one `git log --full-history --diff-merges=first-parent … -- <task-dir>` and one
`git diff --name-only -z HEAD -- <task-dir>` — both independent of candidate count, as `e-`
claimed. But it also adds one `git diff <W> -- <path>` **per drifted candidate**, which `e-`
did not account for ("one log pass and one diff pass, regardless of candidate count"). The
true cost is `2 + |drift|`, bounded by the number of earlier phases (at most nine), and
zero in the common case where nothing drifted. Recorded as a correction to `e-`, not as a
pass on the sentence as written.

**NFR3 (maintainability) — FAIL, one test modified, deliberately.** `e-` set the bar as
"`prove -r t/` green with **no existing test modified**", with the reasoning that a
pre-existing test needing an edit means the narrowing reached beyond task prose. That signal
fired, and it was right the first time: making the new `reduction:` stdout line
unconditional broke **six** assertions in `t/security-review-classify.t`. The line is now
emitted only when a changeset artefact exists, which returned five of the six to green
untouched.

The sixth — TC-D2 — was edited. Its fixture writes a non-empty changeset artefact carrying
no reduction block, so `reduction: absent` is the *correct* report; its exact-stdout
assertion simply predates the line. Suppressing a correct signal to preserve a string
literal would have been the wrong trade. Recorded as a **failed** NFR3 with the reason,
rather than as a pass with a footnote — the bar said "no existing test modified", and one
was.

**NFR4 (security) — PASS.** TC-244-8 (rewritten, above), TC-U1/U1b/U11/U23 (no forged
records — U23 closes the hole the original set left open), TC-244-3 (production coverage
intact). `cwf-manage validate` reports **zero** sha256 violations, with four entries
refreshed in the phase-f commit: both helpers, `CWF::ChangesetReduction`, and the glossary.
The module entry is the one `e-` singled out as undetectable by a validate that is
allowlist-based — it is present, sha256-only with no `permissions` key, matching every
sibling in `.cwf/lib/CWF/`.

**NFR5 (reliability) — PASS, and directly observed rather than inferred.** The `GIT_TRACE`
run above shows it in one place: the primary `git diff` lists only the un-omitted files,
while `git diff --numstat` on the very next line still lists `a-` through `e-`. The
production count provably runs over the unreduced set, so the cap cannot move in either
direction. Confirmed numerically in the measurement below: **855 production lines before
and after**, identically.

Degradation paths: TC-U4/TC-U16 (`$ok` false ⇒ all supplied), TC-244-9b (a wrong type can
only widen the *candidate* set), TC-244-10 (an inapplicable phase reduces nothing).

## The Measurement Bar

`e-` stated both conditions before any figure was taken. Both are evaluated here.

**Method.** The pre-change helper is retrievable from git, deterministic, and takes repo
state as input, so both helpers were run over the **same repo state** at the same commit —
which is a stronger comparison than the live-baseline-vs-later-run design `e-` specified,
because it removes session position, cache state, model and effort as variables entirely
rather than controlling for them. The pre-change revision is derived by walking the helper's
history for the newest blob without the reduction (`812980c`), not by a hardcoded sha.

| | pre-change | post-change | change |
|---|---|---|---|
| changeset lines | 4424 | 2283 | **−48.4%** |
| changeset bytes | 235,013 | 109,826 | **−53.3%** |
| production lines | 855 | 855 | **0** |
| files reported | 21 | 21 | 0 |

**Condition 1 — line count of earlier-phase wf prose, bar ≥ 60%: PASS.** Measured on the
task's own earlier-phase files from the anchor: **1802 → 19 lines, a 98.9% fall** (98.3%
counting the 11-line disclosure block). The margin is explained rather than celebrated: four
of five earlier phases here were written exactly once, which is precisely the shape the
`|L| == 2` rule is built for. A task whose phases were revised repeatedly would reduce far
less — `b-` is supplied in this very task because `c-` amended it.

**Condition 2 — per-reviewer input cost, bar ≥ 30% normalised per production line: PASS,
by an artefact-size proxy, and the proxy's limit is stated.** Production lines are identical
(855) in both runs, so the normalisation is a no-op and the raw figure stands. The changeset
artefact is what each reviewer Reads into context, and it is **53.3% smaller** — 125,187
bytes saved, roughly 31k tokens per reviewer at ~4 bytes/token, about **156k tokens across a
five-reviewer MAP**.

**What this figure is not.** It is not a measured live-MAP token delta. A reviewer's input
also carries its prompt and its own tool reads, which this change does not shrink; observed
per-reviewer totals in this task's own implementation-exec MAP ranged 99k–167k tokens, so
the artefact is a large fraction of the cost but not all of it. `e-` asked for a live
pre-change MAP at a matched session position; that was not run, because taking it would have
required a duplicate five-agent MAP whose only purpose was measurement. The substitute is
stated here rather than presented as the thing `e-` asked for.

### Reported alongside, not subject to the bar

**Net, including adjudication (`a-` Risk 4).** Real and measurable this time. The
implementation-exec MAP returned five reports totalling roughly 35,000 characters (~9k
tokens), all five of which I read in full because all five carried findings. Against ~156k
tokens saved on the changeset, adjudication cost is under 6% of the saving. But the honest
form of this risk is not token accounting: two of those reports contained a **live
wrongly-omit defect in this very change**, so the adjudication cost was not overhead — it
was the point. One task is not evidence either way about the steady state.

**Second data point, and it is the stronger one.** The testing-exec MAP also ran against a
reduced changeset and found **three further defects of the same class** the implementation
MAP found twice — each an anomaly path that dropped information onto the omitting value.
Across two reduced MAPs the reviewers have now found seven real defects in this change,
which is the best available evidence that the omission is not blinding them. It is not
proof: a reviewer cannot report a finding it never had the context to form.

**Findings lost (`a-` Risk 3), sized.** Zero identifiable. All five exec reviewers ran
against the reduced changeset with `a-`, `c-`, `d-`, `e-` omitted. None reported being
unable to judge something for want of omitted context; the misalignment reviewer explicitly
read the disclosure block and recorded what it declared, and the security reviewer reasoned
about `f-`'s recorded deferral, which was supplied. Between them they produced four defects
in the new code — including two nobody had found in three plan-review MAPs. Sizing on a
single task with `n=1` is weak evidence and is reported as such.

**A finding about the measurement itself.** The reduction was live for its own review, so
the exec MAP that scrutinised this change is also the first data point for it. That is
convenient but not independent: a reviewer cannot report a finding it never had the context
to form, and the only test of that is future tasks. `a-` assigns the standing measurement to
the maintenance phase; nothing here discharges it.

## Changeset Reviews

Two reviewers, launched in parallel against the reduced testing-exec changeset. Reconciled
from disk; `reduction: present`.

### Security Review
**State**: findings
Report: `<scratch>/security-review-output-testing-exec.out`

### Best-Practice Review
**State**: findings
Report: `<scratch>/best-practice-review-output-testing-exec.out`

### Acted on

The security reviewer found **three more instances of the same class the f- MAP found
twice** — each one a place where an anomaly caused information to be *dropped*, and each
drop able to land on `|L| == 2`, the omitting value.

1. **A non-sha commit-header token silently discarded a whole commit's paths.** The parser
   set `$cur = undef` and every remaining path in that record was skipped by
   `next unless … defined $cur`. An undercount from 3 to 2 flips a file from
   `changed-after` (supplied from `W`) to `unchanged-since` (omitted). This was the one
   place in the reduction that answered an anomaly by removing information rather than
   supplying it. Now `return ({}, 0)` → `unresolvable-history` → everything supplied.
2. **The drift diff passed a path as a pathspec without `:(literal)`** — two screens above
   the `-docs.out` code whose comment explains exactly why that matters. A task directory
   containing `[`, `*` or `?` makes the pathspec fail to match its own file: git exits 0
   with empty output, `$ok` is true, and the file lands in neither `@primary` (removed as
   drift) nor the hunks — while the block asserts it was supplied from its review point.
   The reviewer noted, correctly, that this is a hazard I had *written the comment about*
   and then not applied to the adjacent new code.
3. **A dangling symlink reported `no-changeset`**, the one state that prints nothing.
   `-e` follows symlinks, so a missing target fell through to the bottom of the loop —
   defeating the `unreadable` token added only hours earlier for precisely this reason, and
   contradicting that function's own comment. Fixed with `-e || -l`, plus a dangling-target
   row in TC-244-13; the existing chmod-0 row never reached that branch.

Also fixed: the block header was scrubbed to printable ASCII while `security-review.md`
tells the reviewer every field comes from a closed set — true of record lines, false of the
header, which permitted spaces and therefore prose. Header now scrubbed to the same closed
set (TC-U25). And `--phase` is charset-validated at parse time: it reaches a filesystem
path in `reduction_state`, is safe today because both exec SKILLs supply it from a fixed
pair, and is the site that would turn an argument-derived phase into a file probe.

From the best-practice reviewer, all applied: `/a` on `\d+` in the detector (the handle is
decoded, so a bare `\d` matches any Unicode digit — and the same file already gets this
right 100 lines above); `//=` rather than `||=` for the record-list default; `AUTHOR` and
`LICENSE` POD sections, which every sibling module carries; and the removal of the
`our $HELPER` package global — `local` is dynamic scoping and only makes sense for a
variable that already exists elsewhere, so the binary is now threaded through
`run_helper_binary` as an argument and `$HELPER` is a file lexical again.

Three defensive defaults it identified as unexercised — `render_block`'s undefined-directory
and undefined-records paths, and `_classify_one`'s absent-`kind` default — now have TC-U24.
The test file's own `inputs()` helper had been filling all three in before the module saw
them, so every default in the module was untested by construction.

### Recorded, not acted on

- **The primary `git diff` has the same fnmatch exposure as finding 2.** The reviewer scoped
  it as pre-existing parity, and it is: that invocation was deliberately left structurally
  untouched so "production coverage unchanged" is a structural property rather than a
  reviewed one (`d-` Step 6). Changing it here would trade that guarantee for a fix to a
  bug this task did not introduce. Recorded for a follow-up rather than folded in.
- **Upper-case single-letter lexicals** (`$L`, `$W`, `$A`/`$B`/`$C`). Raised by the
  best-practice reviewer explicitly *for completeness, not because it should change* —
  `$L` and `$W` mirror the `|L(f)|` / `W(f)` notation the POD defines directly above them.
  Left alone.
- Two source conflicts the reviewer resolved without raising: unconditional `use utf8;`
  (project rule overrides the source's ASCII-only advice) and the three-part `$VERSION`
  (the house form; flagging it would flag every sibling).

## Test Failures

Three test files are red, **identically before and after this change** — verified by
stashing the helper edit and re-running the same six files.

| File | Failing | Cause |
|---|---|---|
| `t/cwf-manage-fix-security.t` | 1, 9–10 | pre-existing |
| `t/exec-changeset-reviewers.t` | 13 | pre-existing |
| `t/security-review-changeset.t` | 38 (TC-VALIDATE) | pre-existing |

All three trace to one cause: ten `.claude/agents/*.md` files sit at `0600` against a
recorded `0444`, and `cwf-manage fix-security` cannot clamp them —
`chmod failed: Read-only file system`, because `.claude/agents/` is a read-only mount in
this session's sandbox. They are the entirety of `validate`'s remaining output.

**Surfaced, not smoothed.** This is a genuine permission-drift signal that simply cannot be
cleared from inside the sandbox. Clearing it needs `cwf-manage fix-security` run outside the
sandbox, or the mount made writable. It must not be read as this task's regression, and
equally must not be read as green.

## Gaps — planned cases with no test

Recorded rather than quietly dropped.

- **TC-C1** (`collect_wf_history` returns `({}, 0)` on git failure). Not directly tested.
  The sub lives in a `#!` script and cannot be `require`d, and forcing a `git log` failure
  needs a corrupt object store — which `c-` already ruled untestable, and which is why the
  classifier was made pure in the first place. The *consequence* is covered at unit level
  (TC-U4, TC-U16: `$ok` false ⇒ every candidate supplied under `unresolvable-history`);
  the two-value return shape itself rests on inspection.
- **TC-244-11** (a drifted candidate whose own `git diff W(f)` fails returns to the primary
  diff). Not directly tested. `W(f)` comes from a `git log … HEAD` pass, so it is
  necessarily a valid commit containing the file, and no fixture can make that diff fail
  without corrupting the object store. The fallback is implemented, including clearing
  `review_point` so the block cannot claim a review point for content shipped in full, and
  it is exercised by inspection only.
- **`b-` FR4's second AC** (`git commit --amend` leaves `|L| == 2`). Deferred at plan time,
  recorded in `d-` § Known Gap, and now escalated: the changeset review showed this is one
  instance of a three-instance defect, and it is recorded in `BACKLOG.md` at High priority.

## Coverage Report

- **Nine reason codes**: all nine have at least one table row. Met.
- **Guard-precedence pairs that can co-occur**: seven overlap rows. Met.
- **Every `b-` AC**: named test each, except FR4's second AC (above). Met with the one
  stated exception.
- **Existing suite unmodified**: **not met** — one assertion edited, see NFR3.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: Ten pre-existing `.claude/agents` permission violations, unfixable in-sandbox

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

*To be captured during retrospective*
