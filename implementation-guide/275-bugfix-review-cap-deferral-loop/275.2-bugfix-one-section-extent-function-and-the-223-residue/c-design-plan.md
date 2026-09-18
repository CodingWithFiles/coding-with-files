# The 223 residue and the two live defects - Design
**Task**: 275.2 (bugfix)

## Task Reference
- **Task ID**: internal-275.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.2-one-section-extent-function-and-the-223-residue
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Correct the two defects the withdrawn Task 223 doc review left behind — a preserved report
that misreports whether its changeset was reviewed, and a diagnostics path that fails
silently — and sweep every recorded argument that still rests on that withdrawn review.

## How to read this file
**Point, do not restate.** Where [b-requirements-plan.md](b-requirements-plan.md) settles a
predicate, this file records only the *delta* — except prohibitions, which are stated in full
because a prohibition reduced to a citation reads as permission. (Round 2 dropped this rule
and the restatement came straight back; it is restored.)

This file has been through three revisions: its own review round, the OD-C split, and this
round. The section-extent convergence moved to **275.3** with its findings applied, carrying
two decisions already taken: **OD-A** (`section_extent` is not built — `CWF::MarkdownParser`
already owns section handling) and the finding that the anchor-write sites need a
**truncation** signal, not a refusal.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility, subordinate to `R1`–`R4`
in [b-](b-requirements-plan.md). **R1 before R3** throughout: D2's reason tokens and D4's
availability rule both cost simplicity and are kept, because collapsing them is how a gate
reads clean when it is not.

## Key Decisions

### D1 — The over-cap fact is produced, not deduced — and what it is actually for

**Reachability first, because without it the record reads as dead code and the next reader
deletes it.** `security-review-changeset` exits 2 on breach, and
`.cwf/docs/skills/security-review.md:404-408` is explicit: "On exit 2, launch nothing. Not
the five reviewers, not the two, not a doc-scoped subset." No reviewers run, so no reports
exist, so `review-report-preserve` has nothing to preserve. **On the sanctioned path the
changeset-family value is `no` by construction.** The "always `no`" behaviour is currently the
right answer reached through a broken derivation.

So the field is not a cap report. **It is a skipped-halt detector.** The halt is enforced by
prose addressed to a model (`security-review.md:482-484`); `review-report-preserve` has no
interlock. The one way a preserved changeset report can carry `yes` is that the documented
halt was *not honoured* — a round run by hand or skipped over a breached changeset — and
nothing else in the system detects that. That is the justification, and it is stated here
because the previous revision's justification ("a wrong fail-open beats a visible unknown")
does not survive a reader who checks reachability.

**Producer** — one unconditional record in the block `render_context_block` already assembles:

```
# cap production %d cap %d breach %s      # %s is the scrubbed token yes|no
```

- **Derived from `$over_cap` (`security-review-changeset:662`), never from `defined $breach`.**
  These are different facts. `$breach` is populated **only** `if defined $phase_letter`
  (`:681-687`), and the comment at `:672-680` records that as deliberate ("NO LETTER, NO
  RECORD"). An implementer writing `$breach ? 'yes' : 'no'` emits a confident `breach no` on a
  genuine over-cap run whose wf step did not resolve — this task's own defect, re-shipped
  inside its own fix. `t/security-review-changeset.t:2229-2236` pins that path.
- **`render_context_block`'s signature changes**, and that is named here rather than
  discovered in `f-`: it receives `$breach` and neither `$production` nor `$opt{max_lines}`
  (`:1295-1297`), so both are passed in.
- **Rendered like `# breach`**: `%d` for the counts and the closed `yes|no` token through the
  same `$scrub`. The block's header comment (`:1290-1293`) claims every field is scrubbed and
  `# breach` passes its integers through anyway with the reason recorded at `:1416-1418` —
  "its absence would be the exception a later field inherits". This *is* that later field.
- **The precedent is `# anchor` (`:1340`), the block's only unconditional variable record.**
  The previous revision cited `# excluded …` and `# dropped-rule …` as unconditional; **they
  are not** — `next unless $r->{count}` (`:1391`) and `next unless $r->{dropped}` (`:1397`),
  and the comment at `:1386-1390` explains why. That claim was asserted without checking, in a
  file that elsewhere corrects unchecked claims; it is corrected here rather than quietly
  dropped.
- **The two integers are kept deliberately.** The consumer reads only the boolean, and on a
  breach run `# breach …` carries the same counts two lines up. They stay because on a
  **within-cap** run this is the only place the margin is disclosed to a human reading the
  block. Both records are emitted from the same variables in the same scope, so they cannot
  disagree — stated so the duplication is a deliberate redundancy rather than an unexamined
  one.
- **`# breach …` is unchanged**: a single copyable token that
  `cwf-record-code-review-disposition --window` consumes verbatim.

**What this deletes**: the strict/loose probe pair, the duplicate-match branch, and the
absence-inference — the fragile half, because absence of a *conditional* record is not
evidence of anything.

### D2 — Four values, with a reason token, and one cross-check

Delta from [b-](b-requirements-plan.md) FR1a: `unknown` gains a reason, and a `# breach`
cross-check row is added.

| Condition | Value |
|---|---|
| cap record well-formed, no `# breach …` in the block | its recorded value — `yes` or `no` |
| cap record says `no` **but** a `# breach …` record is present | `yes` |
| block readable, no cap record | `unknown (no-record)` |
| cap record malformed or duplicated | `unknown (malformed)` |
| artefact's anchor does not match the round being preserved | `unknown (stale)` — see D3 |
| block absent or unreadable | `unknown (unreadable)` |
| plan family (`$opt{family} ne 'changeset'`) | `n/a` |

- **The `# breach` cross-check closes the last route to a wrong `no`.** Two records in one
  block now carry the same fact; D1 argues they cannot disagree because they share scope, but
  an artefact is a file and files are edited. Intra-artefact skew is invisible to everyone
  because nobody cross-checks — so this row makes something check it, and it resolves toward
  `yes`.
- **The reason token is why `unknown` is not a catch-all.** A benign pre-upgrade artefact
  (`no-record`) and a malformed or tampered one (`malformed`) are different things a reader
  must act on differently; folding them into one token is the collapse this decision exists to
  prevent. The value stays `unknown` so the header's vocabulary does not grow; the reason
  rides with it.
- **`absence never yields `no`** is the residual fail-closed property, and it survives every
  row.

### D3 — The read is positioned, bounded, chomped and anchored

Delta from [b-](b-requirements-plan.md) FR1b, which settles first-line positioning, symlink
refusal and the primary artefact. Four things FR1b does not fix:

- **The scan is bounded.** It begins at line 1 (the header) and **terminates at
  `# changeset-context: end`** (`security-review-changeset:1427`), or at the first non-`#`
  line, whichever comes first. A block with no terminator inside that bound yields
  `unknown (malformed)`. Without this the reader scans on into the **diff of the changeset
  under review** — content authored by whoever wrote the changed files. That a unified-diff
  body line cannot match (every one carries a ` `/`+`/`-`/`@` prefix, so `\A#` fails) is
  **incidental, not designed**; it is recorded at the line so a later reader does not rely on
  the grammar alone.
- **Matched against a chomped copy.** A positioned `readline` retains `\n`, and `\z` is the
  absolute end, so an unchomped match would find nothing — on every run — routing every
  report to `unknown (no-record)` and making `unknown` the modal value, which contradicts D1's
  whole argument. The previous revision carried this reconciliation and the split dropped it
  while keeping the anchoring claim.
- **The literal pattern is stated, because the shape is not the pattern**:
  ```perl
  qr{\A\# cap production (\d+) cap (\d+) breach (?:(yes)|no)\z}a
  ```
  Transcribing the record shape directly as `\A# cap … breach yes|no\z` yields
  `(\A…yes)` **or** `(no\z)` — alternation binds loosest, so it matches *any* line ending in
  "no". The alternation is grouped, and **`/a` is required**: `use utf8;` is universal here and
  a bare `\d` accepts Arabic-Indic digits, so `# cap production ١ cap ٢ breach no` would
  otherwise satisfy the grammar.
- **Run identity is compared.** `review-report-preserve` today tests a **run-scoped** artefact
  (`:351-357` says so: the doc artefact "is swept at each run boundary"). The primary
  `.out` is **not** swept — it is overwritten only when the helper re-runs for that phase. So
  a preserve in a round where `security-review-changeset` did not re-run would read a previous
  round's artefact and report its cap fact as this round's, confidently. **The cap record
  carries the anchor sha**, as `# breach` already does (`:1420-1424`), and a mismatch against
  the round being preserved maps to `unknown (stale)`.

**On the "third delimiter" exception, which the previous revision overstated.** Checked:
`security-review-classify:262` is a one-line first-line *presence probe*;
`alignment-resolve:560-579` is an emptiness test that walks to the terminator and extracts
nothing. Neither reads records. The new reader is the first record **extractor**, so the only
genuinely shared fragment is the `\A# changeset-context: v\d+ /a` first-line test — one line,
duplicated twice. **The filed hoist is narrowed to that one line**, and the alignment
exception is withdrawn: it was being paid for a duplication that is mostly rhetorical. If a
fourth reader appears, hoisting then costs no more than hoisting now. The natural home, when
it comes, is `CWF::SecurityReview` — already imported by both
`review-report-preserve:118` and `security-review-classify:112` — not `CWF::Common`.

### D4 — Diagnostics: two destinations, public API, and a guard that works outside a repo

`$DIAG_LOG` (`subagentstop-changeset-review-capture:93-97`) resolves against the git root, so
in a git repository without `.cwf/` the open fails, `append_diagnostic` returns 0, and every
diagnostic vanishes.

**The obvious fix is refused, and the objection is quoted.** The hook's comment (`:91-92`):
"Rooted at the stop's own repo: t/ runs the real hook against throwaway repos, and a
script-relative path logged their fixtures into this one." Treating "root without `.cwf/`" as
"no root" selects *exactly* that case and routes it into this checkout.

**Destinations, first available wins, evaluated at append — not resolved once at load:**
1. `<root>/.cwf/changeset-review-capture.log` — the firing repo is a CwF project.
2. `$SCRATCH_BASE/changeset-review-capture.log` — **everything else**, including a git repo
   without `.cwf/` and no git root at all.

**Three corrections to the previous revision, all of which it got wrong:**
- **It named `_scratch_levels`, which is private, unexported, and returns the per-project
  parent — and which calls `scratch_parent()` first, so it returns `not_a_repo` in exactly the
  no-root case its tier existed to serve.** The previous revision therefore had **no
  destination outside a repository**: the walk exhausted and every diagnostic vanished, which
  is the silent loss this task exists to close, relocated.
- **A middle `scratch_parent()` tier is refused for the same reason, one level up.** That
  helper is **pure string derivation** (`Common.pm:120-126`, and `:130` says "no filesystem"),
  so nothing has ever created `$SCRATCH_BASE/cwf<dashed-root>` in a repo where no CwF helper
  has run — the tier would be permanently unavailable in precisely its own case. This is the
  same error as the bullet above, which is why it is recorded rather than quietly fixed.
  Collapsing to the base removes it, and removes the unnamed-production-path question with it.
- **The public API is already imported.** `scratch_dir` is in the hook's own import list
  (`:85`) and used at `:277`; `scratch_parent` is exported beside it. **Destination 2 needs no
  `CWF::Common` change**: it is an inline `mkdir($SCRATCH_BASE, 0700)` plus `-l` reject and
  `-d` test — three lines, hook-local, because `_scratch_levels` is repo-scoped by construction
  and promoting a private sub to public API would make "`CWF::Common` unchanged" false.
- **Diagnostics stay outside the swept task leaf.** The hook's comment (`:89-90`) puts them
  there so the run-boundary sweep cannot eat the record of why a capture failed. Destination 2
  sits **above** the `task-<num>` leaf.

**Availability, not silence, and the write's own verdict is part of it**: a destination whose
parent is absent, a symlink, or not a directory is *unavailable* and the walk continues — and
so is one whose `append_diagnostic` **returned false**. That return value is authoritative:
`append_diagnostic` returns 0 on a failed `sysopen`, `binmode`, `print` or `close`
(`Common.pm:583-607`), so a planted symlink at the log **file**, a full filesystem or a
read-only mount are invisible to any pre-flight test of the parent. Never a zero-return that
reads like a write — which is what a pre-flight-only predicate would have been.

**EUID-derived, never `$TMPDIR`** (`.cwf/docs/conventions/tmp-paths.md`, Task 229) — a hook is
exactly the mode-straddling caller that rule exists for.

**The destination-2 line carries the firing repo root**, because a single shared file under the base
merges every repository's diagnostics and a reader could not otherwise attribute a line.

**`append_diagnostic` is not modified.** Its "never dies, never warns" contract
(`Common.pm:575-582`) is shared by four hooks, two of them `PreToolUse`, and
`t/subagentstart-changeset-review-ledger.t` asserts it. It also cannot know every destination
failed — it receives one `$file`.

*Accepted, recorded rather than closed*: `_scratch_levels` rejects a symlinked level but checks
neither owner nor mode of an existing `$SCRATCH_BASE`, and `append_diagnostic`'s
`O_NOFOLLOW|O_CREAT|0600` opens an already-existing file whoever owns it. On a shared host a
pre-created `/tmp/claude-<uid>` would receive diagnostics carrying task, phase and path
strings. This is pre-existing and shared with the whole scratch subsystem — which already
writes full changeset diffs there — so it is not this design's to close.

### D5 — There is no exhaustion signal: the loss is accepted and recorded here

**Decided by the owner (was OD-D).** The earlier revision made the signal conditional on
measuring whether a hook's stderr reaches the session transcript. That measurement is not
taken, and no signal ships.

**Why the measurement was refused, not merely skipped.** Its only method is to read the
session transcript, and `glossary.md:490-493` already records "parsing the session transcript
depends on an undocumented file format" as a **rejected** alternative elsewhere in this
subsystem. The hook's own header (`:74`) requires exit 0 because "a non-zero exit surfaces an
error to the user", and no CwF hook uses `STDERR` as a channel. A result recorded here would
have looked durable while being true of one Claude Code build.

**Why losing the signal costs little.** Its trigger is bounded: both destinations unavailable
requires `$SCRATCH_BASE` itself unusable, and in that state `scratch_dir` has already failed,
so no report was captured and the parent already reads `capture-absent`. The signal would have
explained a failure the operator can already see.

**Residual disposition**: when every destination is unavailable the diagnostic line is
**lost, and the loss is accepted and recorded here** — there is no third channel a
`SubagentStop` hook owns. A revision before last hid this behind "the last tier becomes
unconditional", which is not a property a filesystem write can have: by D4's own rule a
destination whose parent is a symlink or not a directory is unavailable, and `$SCRATCH_BASE`
under world-writable `/tmp` is precisely such a level. Saying so is the honest answer;
describing it as unconditional was not.

### D6 — The sweep's denominator

Scope, method, the generated-output step and the three explicit exclusions (`doc_pathspec`
stays, `extra_sweep` stays, the window-optional rule stays with only its false premise
rewritten) are settled in [b-](b-requirements-plan.md) FR3 and not restated — except the
prohibition: **`design-alignment.md` is cited for its generated-output step only**, because its
first step is a grep for a known old name, the method this sweep declares insufficient.

**Known members**, with one added this round:
- `security-review.md:429/431/433` — `:431` and `:433` **inverted**.
- `TaskState.pm:1442-1445` — the same withdrawn premise as the recorded reason for the
  window-optional rule. **The rule is correct and stays**; only its reason is rewritten.
- Both exec skills' half-swept best-practice routing branches.
- `security-review-changeset:641-642` and `:1282`.
- **`security-review-classify:242-243` — new, and it is a live defect, not a stale comment.**
  `context_state` probes `security-review-changeset-<phase>-docs.out` **first**, ahead of the
  primary. That artefact is the one Task 275.1 stopped writing, so the loop order is itself an
  argument resting on the withdrawn review — and a stale `-docs.out` left by a pre-275 run
  decides the context state from the wrong changeset. This is the hazard `extra_sweep`'s own
  exclusion describes, in a file the previous denominator never listed.
  `t/security-review-classify.t:527/530` pins the current order and changes with it.

### D7 — The records this change falsifies

All hash-registered; each corrected in the commit that changes the behaviour.

- `.cwf/docs/skills/plan-review.md:733-745` — the preserved-report header legend, which
  documents `Over cap: no` **literally**, in the skill governing the plan family that D2 gives
  `n/a`.
- `security-review-changeset:1326-1332` — the producer's legend gains the new record.
- `security-review-changeset:1282` — "ONE block, three record types", already wrong at six.
- **`.cwf/docs/skills/security-review.md:289-313`** — says "three record types" **and carries a
  literal example block**, which is where a reader learns the grammar and which would silently
  lack the new record. The producer's legend sends readers here (`:1333`).
- **`.cwf/docs/glossary.md:344-351`** — "three typed record types", enumerated. It is the
  alignment set's terminology source with no applicability condition, so a new record type
  shipping without a definition there is a divergence by construction.

## System Design

### Component Overview
- **`security-review-changeset`** — emits the unconditional cap record (from `$over_cap`);
  `render_context_block` signature extended; legend and record-count comment corrected.
- **`review-report-preserve`** — positioned, bounded, chomped, anchored read; seven-row value
  table; anchor comparison for staleness.
- **`security-review-classify`** — D6: stops preferring the withdrawn `-docs.out`.
- **`subagentstop-changeset-review-capture`** — two-destination append-time walk, advancing on
  a false `append_diagnostic` return as well as on unavailability; inline base guard for
  destination 2. No exhaustion signal (D5).
- **`CWF::Common`** — **unchanged**. `scratch_dir`/`scratch_parent` are *used* via the public
  interface; `append_diagnostic` and `_scratch_levels` are untouched.
- **Docs** — the five records in D7, plus `TaskState.pm:1442-1445`'s comment and both exec
  skills.

### Data Flow
```
security-review-changeset
  └─ render_context_block  (one function, :1295-1433)
       ├─ # anchor …                      (unconditional — the precedent)
       ├─ # excluded … / # dropped-rule …  (CONDITIONAL — not the precedent)
       ├─ # breach …          (on breach AND phase letter — UNCHANGED, copyable token)
       ├─ # cap production %d cap %d breach %s   (NEW, unconditional, from $over_cap)
       └─ # changeset-context: end        (:1427 — the read's terminator)
                    │
                    ▼  line 1 → terminator, chomped, /a-anchored, no symlink follow
          review-report-preserve ──► yes | no | unknown (<reason>) | n/a

subagentstop-changeset-review-capture   (append-time walk)
  <root>/.cwf/  ──unavailable or append false──►  $SCRATCH_BASE/  ──exhausted──► lost (D5)
```

### Interface Design
- **`render_context_block`** — gains `$production` and the cap. The only signature change.
- **The cap record grammar** — D3's literal pattern; a sibling of `# breach …`, not a
  replacement.
- **`review-report-preserve`'s header field** — gains `unknown (<reason>)` and `n/a`; D7's
  legend corrections are the consumer-side change.
- **`append_diagnostic`, `_scratch_levels`** — unchanged, and not called cross-module.

## Constraints
- Perl core only; POSIX-only; `use utf8;` in every Perl file under `.cwf/`.
- **The cap-record grammar carries `/a` and anchors `\A…\z` against a chomped copy**, with any
  alternation grouped (D3).
- Hash-registered files re-hashed in the commit that changed them
  ([hash-updates.md](../../../.cwf/docs/conventions/hash-updates.md)).
- `append_diagnostic`'s contract and its other three callers are out of scope.
- Forward-only; single-developer tooling on linear git.

## Alignment re-assessment
The previous revision recorded a "third delimiter" exception to the one-implementation
principle. **It is withdrawn** (D3): the other two readers probe and test, they do not extract,
so the shared fragment is a single first-line regex. Nothing in this design now diverges from
the principle; the narrowed hoist is filed, not excused.

## Decomposition Check
No signals fire after the split: two defect fixes and a documentation sweep, sharing no code
with 275.3.

## Validation
- The cap record is derived from `$over_cap`; a fixture with a breach and **no resolvable
  phase letter** yields `breach yes` with no `# breach …` record present.
- A cap record saying `no` beside a `# breach …` record resolves to `yes`.
- The read stops at the terminator; a block without one reads `unknown (malformed)`; the
  legend line and a diff-body copy do not satisfy the grammar; a non-ASCII digit does not; a
  stale artefact reads `unknown (stale)`.
- A hook in a repo without `.cwf/` writes a diagnostic; outside any repo it writes one; a
  throwaway repo writes nothing into this checkout; an unavailable destination falls through,
  and so does one whose `append_diagnostic` returned false (a symlinked log **file**).
- With both destinations unavailable, **nothing is written and no signal is emitted** — D5's
  accepted loss, asserted as the absence of a write rather than left untested.
- `security-review-classify` no longer prefers `-docs.out`; every D6 member is dispositioned;
  the two inverted passages keep their conclusions and lose their reasons.
- `prove -r t/` green; `cwf-manage validate` clean.

## Plan Review — design

Plan revision reviewed: `e3c4553c6213b88dc9d33ee52609db64e327df16`
Run key: `e3c4553c6213-1789562855`

Round 2 on this file, against the post-split revision. The round-1 block is superseded and not
retained: its material moved to 275.3 with its findings applied, and a retained block carrying
live `**State**:` lines would put the superseded-run hazard back on the channel the resolver
trusts.

### Security Review

**State**: findings

Summary: the new positively-recorded over-cap fact is matched with no stated end of the block it lives in, so the scan can run into the reviewed diff and relies on diff-prefix accident; nothing reconciles it with the breach record beside it, leaving one route to a wrong "no"; and the diagnostics fallback names a directory whose creation guard refuses outside a repository, so the no-repo case exhausts silently again

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/design/e3c4553c6213-1789562855/security.md`

### Best-Practice Review

**State**: findings

Summary: the new cap-record grammar is claimed to be whole-string anchored but the design never says the line is chomped first (so it would match nothing on every run), spells the record with a bare yes/no alternation that transcribes into a pattern matching any line ending in "no", and drops the ASCII-scoping constraint the requirements phase added; the single unknown value also merges a benign old artefact with a malformed or tampered one

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/design/e3c4553c6213-1789562855/best-practice.md`

### Improvements Review

**State**: error

error: capture holds only the reviewer's one-line acknowledgement, not its report

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/design/e3c4553c6213-1789562855/improvements.md`

### Robustness Review

**State**: findings

Summary: the new always-emitted over-cap record has no stated source for its yes/no value while the producer has a live breach path that leaves the breach identity unset — writing a confident "not over cap" on a real breach — the reader loses the per-run scoping the code it replaces had so a stale artefact reports as current, the scratch guard it reuses refuses outside a git repo which is the only case its fallback destination exists for, and two published copies of the record-type count and the example block are left stale by the doc sweep

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/design/e3c4553c6213-1789562855/robustness.md`

### Misalignment Review

**State**: findings

Summary: the residue sweep's enumerated list omits a live helper that still prefers the withdrawn doc-review artefact, the new block reader duplicates an existing artefact-open/symlink-refusal/header-grammar that a shared module already both callers import could hold, and the diagnostics tier calls a private unexported scratch helper whose no-git-root failure is exactly the case that tier exists for

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/design/e3c4553c6213-1789562855/misalignment.md`

**This round changed the design substantially, and three findings were defects in the fix
itself** — not in what it was fixing. The record would have been derived from `$breach` rather
than `$over_cap`, re-shipping a confident "not over cap" on a genuine breach; the two-tier
diagnostics walk had **no destination outside a git repository**, which is the only case its
fallback existed for; and the anchoring claim survived the split while the chomped-copy
reconciliation that makes it work did not, so the grammar would have matched nothing on every
run. Improvements separately established that the field's value is reachable **only** when the
documented halt was not honoured, which is now D1's stated justification.

One lens is `error` for a capture reason, not a review reason: it completed and returned seven
findings, all applied. Filed in `BACKLOG.md` (High). 4 of 5 captured this round against 3 of 5
and 1 of 5 previously.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 275.2
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Implemented as designed. D5 took the "does not surface" branch (OD-D). After review,
`render_context_block` moved to named arguments on an owner decision.

## Lessons Learned
Recording the fact positively (OD-B) turned the consumer into a grammar rather than an
inference, and closed R1 by construction.
