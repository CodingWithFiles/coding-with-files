# Namespace reviewer captures per run - Design
**Task**: 277 (bugfix)

## Task Reference
- **Task ID**: internal-277
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/277-namespace-reviewer-captures-per-run
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define architecture and design decisions for Namespace reviewer captures per run.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## What this task is actually fixing

Stated first, because the task title and both backlog entries point somewhere else and the
evidence moved the target.

**Multi-round preservation already works.** The preserved side is already namespaced per
run — `<task_dir>/<family>-reviews/<phase>/<rev12>-<epoch>/<lens>.md`. Measured over the
committed record: **129 preserved rounds across 83 task-phases; 28 of the 83 (34%) carry
two or more rounds** (16×2, 7×3, 4×4, 1×5). Re-running a wf step after editing the plan
file changes `rev12`, so the new round lands in its own directory and every earlier one
survives. None of that needs fixing and this task does not touch it.

**The break is one window**: between the MAP finishing and `review-report-preserve`
copying the reports out of scratch. In that window the reports exist *only* in the scratch
leaf, at a per-phase path with no run identity in it. Re-run either helper there and
`begin_review_run` deletes them, and the round never reaches the committed structure at
all — leaving no artefact, which is why the 129 cannot show the losses. Task 276 is
exactly this shape: five reports, `classify` reporting `missing:` ×5, `preserve` recording
`preserved 0 of 5`.

So there are two independent things to do, and the ordering matters:

1. **Close the window** — preservation happens as part of completing the run, not as a
   prose step (DD0). This is the primary fix.
2. **Make the window non-fatal while it is open** — the boundary stops deleting (DD1–DD3).

Scratch-side namespacing is a third way to harden the same window, and it is **deferred**
(DD6) rather than adopted: with the window closed it protects only a re-run that lands
*during* the MAP, which is neither natural nor encouraged, and it costs a new directory
level under a world-writable `/tmp` lineage with its own symlink and retention surface.

## Key Decisions

### DD0 — Preservation becomes part of run completion, not an advisory prose step.

- **Decision**: preserving a round's reports stops depending on an author remembering to
  run `review-report-preserve`. The invocation moves into the deterministic path that
  completes a review round, so a round that finished its MAP is preserved whether or not
  the session goes on to do anything else.
- **Rationale**: `.cwf/docs/skills/plan-review.md` § "Stated limits" already concedes this
  in its own words — the copy is deterministic and refuses with named causes, but
  *invoking* it "stays advisory", and "a round that recorded nothing at all is still a
  round nobody ran". Every observed loss fell into that gap. In Task 276 the helper was
  not skipped; it simply ran *after* the re-run had already destroyed its inputs. Closing
  the window is worth more than making the window survivable, because it removes the
  ordering rule rather than making it cheaper to get wrong — and this project's own
  standing guidance is that work which must not be skipped goes into a script, not into
  prose an agent may judge low-value.
- **Trade-offs**: preservation then happens before the author has written the Author
  Response block, so that block is filled in on an already-preserved file. That is already
  the case today (the helper writes a `# Author Response` stub and the author fills it
  afterwards), so it is not a new constraint — but see Risks: the phase-b checkpoint of
  *this very task* committed the pre-response version of all five reports, because the
  helper stages the file and later edits to it are not re-staged. Whatever carries the
  invocation must not make that worse.
- **The carrier must satisfy all of these.** Only the choice *among* qualifying components
  travels to `d-implementation-plan.md`; the criterion is settled here, because it is
  security and contract reasoning and belongs with the decision it constrains.
  1. **Runs exactly once per round, after the roster is known complete.** This disqualifies
     `subagentstop-changeset-review-capture` outright: it fires once per reviewer and
     cannot know whether the round is finished, so preserving from it would be a judgement
     about whether to run — and a hook is appropriate only for an action that must run
     every time and requires no judgement. It is also deliberately fail-open and
     deliberately mutates nothing in the repository, and `review-report-preserve` both
     writes into the committed tree and mutates the git index (`git add`, with
     `stage-failed` / `not-staged` / `stage-unverified` in its cause set). Hosting that in
     a fail-open hook turns every refusal into a diagnostic line nobody reads.
  2. **Must not turn a read-only consumer into a committing one.** The classify step is
     named in § Component Overview as the discovery consumer with no change; making it
     invoke the committing consumer inverts that boundary. If the implementation plan
     chooses a fold, it must go preserve-subsumes-classify (preserve already calls
     `classify_dir` internally), never the reverse — and note `security-review-classify`
     also has a stdin mode used by the hook and by `best-practice-review.md`, which must
     never trigger staging.
  3. **The helper's stdout must remain reachable by the skill that transcribes it.**
     `plan-review.md` requires the `Report:` pointers to be taken from that stdout, forbids
     composing a run key because it "comes from `review-report-preserve`'s stdout", and
     requires the preserved-count line to be copied from its summary. A carrier that
     swallows stdout removes the sole sanctioned source of all three.
  4. **Must not weaken `security-review-classify`'s published exit contract** (exit 0 on
     shortfall, exit 1 on a wrong call). A preserve refusal has no exit code to occupy
     there, so the carrier must surface it some other way — see the disposition below.
- **Disposition of a preserve refusal at round completion** — settled here, not deferred,
  because three of the closed causes become routine once the invocation is automatic:
  - `source-missing` for a lens that errored and produced no report would make an ordinary
    "four good, one error" round exit non-zero. **Partial preservation is an accepted
    outcome**: what was preserved is kept and staged, and the round is not rolled back.
  - `destination-exists` on a retry after a partial preserve must remain the documented
    re-run behaviour (a re-run under the same marker reuses the run directory and writes
    only the lenses still missing), or a retry can never succeed.
  - `no-rev` — a round begun without a `rev` now fails preservation with nobody reading the
    exit code. It must be surfaced as a named diagnostic, not an unattended exit.
  In all three cases the refusal must reach the phase record rather than only an exit
  status, because the thing it blocks — the review anchor advancing — is invisible at the
  moment it happens.
- **How the Author Response reaches git** — a design decision, not an implementation
  surprise. Preserve copies *and stages*, and `destination-exists` refuses a second copy to
  the same run-key path, so once DD0 preserves before the response exists there is **no
  second-preserve route** by which the response can be committed. Something other than
  preserve must re-stage the edited file. The implementation plan chooses the mechanism
  (the checkpoint commit re-staging the run directory is the obvious candidate); what is
  settled here is that the mechanism must exist and cannot live inside the helper. The
  related staging papercut — the phase-b checkpoint of this task committed the pre-response
  version of all five reports — is recorded as its own backlog entry, since it predates
  this change.
- **Open, for the implementation plan**: which qualifying component carries the invocation.
  Candidates worth weighing, including two that need no new component: folding the Record
  step's preserve into the REDUCE step's classify invocation (preserve already does
  classify's work internally, so this halves the number of skippable steps and removes the
  *ordering* rule Task 276 broke); a `Stop` hook, which is an existing registered family
  rather than a new class, though preserve needs `--family` / `--task-num` / `--expect` and
  the marker carries neither family nor the lens roster; or a new round-end counterpart to
  `begin_review_run`, which is the most expensive answer and should be justified against
  the other two rather than assumed.
- **Honest framing of what FR8 then gets**: only a hook is fully non-skippable. A fold
  reduces two skippable prose steps to one. That is a reduction, not elimination, and the
  implementation plan should say which of the two it is buying.

### DD1 — A report is DATED, not DELETED. The sweep is removed outright.

- **Decision**: `CWF::ArtefactHelpers::begin_review_run` stops unlinking
  `*-review-output-<phase>.out`. Freshness becomes a read-side property enforced by every
  consumer against the run epoch, which is where it already mostly lives.
- **Rationale — the sweep is already redundant.** The staleness property it exists to
  provide is *already* implemented, by Task 273's run-epoch dating in
  `CWF::SecurityReview::classify_dir`: a report whose mtime predates the run epoch is
  skipped and becomes a `missing:` line. The comment at `.cwf/lib/CWF/SecurityReview.pm`
  (the dating branch) says so in as many words — "it survived the sweep, or the marker
  rotated under it". So the deletion is a second, destructive answer to a question the
  dating already answers non-destructively, and it is the answer that loses evidence.
  Removing it is a **reduction**, not a replacement: no new directory level, no new
  identity scheme, no new deleter, no path relocation, and therefore none of the
  documentation drift, symlinked-parent surface, or reaping lifetime that a per-run
  namespace would introduce.
- **Trade-offs**: a previous run's report now lingers in scratch until the same lens of a
  later run overwrites it (see DD2) or the OS clears the scratch tree. That is bounded by
  one file per lens per phase — the path is per-phase, so leftovers do not accumulate per
  run.
- **Confidentiality invariant, now load-bearing.** With FR7 forbidding new removal code and
  the sweep gone, **nothing in CwF will ever remove these reports** — "until the OS clears
  the scratch tree" is an OS property, not a CwF one. This is safe here *because* the
  scratch leaf is created `0700` through the mkdir-then-lstat-recheck triad and each report
  is written `0600`, so exposure is same-uid only. Previously the sweep also bounded their
  lifetime; that mode invariant is now the sole bound on reviewer prose sitting in `/tmp`.
  Any later change to the scratch layout — DD6's deferred per-run directory included —
  inherits this rather than rediscovering it.
- **What this does NOT do, stated plainly**: on its own, DD1 saves the bytes but not the
  round. After a re-run the marker carries a new epoch, so the surviving reports predate it
  — `classify` reports them `missing:` and `preserve` refuses them `source-stale` (DD3).
  The round still does not reach git. That is why DD0 is the primary fix and this is the
  secondary one: DD1 makes the window non-fatal to *evidence*, DD0 removes the window.

### DD2 — The monotonic gate becomes run-scoped.

- **Decision**: in `subagentstop-changeset-review-capture`, the existing-report branch of
  the monotonic gate treats a report whose mtime predates the current run's epoch as
  **absent**: the write proceeds, and a `diag` line records the overwrite of a stale
  report. Within a run the gate is unchanged — an existing report of the current run is
  still protected, and still upgradeable only `error` → verdict.
- **Rationale**: without this, DD1 alone converts destruction of the *old* round into
  refusal of the *new* one. The gate reads "already holds 'findings'" and refuses, so
  every reviewer of the new run is silently dropped — the failure mode
  `b-requirements-plan.md` FR1 forbids in its second half. The gate's purpose is to stop a
  reviewer's own later, emptier stop from clobbering its verdict (which is *within* one
  run); it was never meant to protect a round that has already been preserved and
  committed.
- **Trade-offs**: an unpreserved previous round's report is overwritten when the same lens
  runs again. This is the pre-existing behaviour of the whole subsystem (the path is
  per-phase) and is strictly better than today, where the same report is destroyed at the
  boundary whether or not a new reviewer ever runs.
- **Mechanism note**: the mtime must come from the descriptor `read_existing` already
  opened, not from a fresh `stat` of the path — an lstat-then-open pair here would be
  check-then-use on the one decision that licenses an overwrite. `read_existing`'s return
  contract therefore widens from `($state, $text)` to carry the mtime; the Interface
  Design section below says so, because "one new branch" understated it.
- **The gate stays THREE-way, and the third arm is now on the normal path.**
  `read_existing` returns `(-1, $why)` for a target that exists but cannot be read (ELOOP
  under `O_NOFOLLOW`, an encoding failure), and its own comment records that "absent is the
  only state that licenses a write, so 'could not tell' must NOT collapse into it". DD2
  adds a *second* write licence, so the same rule must be restated for it: **an
  undeterminable mtime falls to NOT stale**, i.e. today's monotonic refusal. Before this
  change the `-1` arm was rare, because the sweep meant the gate usually met no file at
  all; afterwards the gate meets an existing file on every re-run, so this arm sits on the
  normal path. A refusal there is a silent per-lens loss of the *new* run's report, which
  is exactly what FR6's `[CWF] WARNING:` obligation must cover.
- **Invariant this rests on, named rather than assumed**: the marker's epoch bound is
  already two-sided (`CWF::Common::_finish_marker` refuses a future-dated epoch, and the
  `ttl => 'exempt'` waiver drops only the upper half, precisely because the epoch becomes a
  committed directory name). DD2 is the first consumer to turn that epoch into a
  *destruction* licence rather than an attribution one, so a planted far-future marker must
  not be able to widen it. It cannot, and that is why.

### DD3 — The dating is hardened in ONE place: `classify_dir`. Preserve gains nothing.

An earlier draft of this design added a `source-stale` cause to `review-report-preserve`.
That was wrong, and the correction matters more than the decision: **preserve is already
dated.** `review-report-preserve:288` calls
`classify_dir($scratch, $phase, \@expect, run_epoch => $marker->{epoch})` and maps every
`missing` lens to `capture-absent`, and the copy loop skips any lens whose state is not
`findings` or `error`. A leftover from a previous round is therefore never opened, never
`fstat`ed and never copied — today, and with the sweep gone. Adding a token to a closed
cause vocabulary to re-check what the classifier already checked would have been new
surface for nothing.

So the whole guard lives in one branch, and that branch has three defects the sweep was
masking. All three are fixed here.

- **D3a — an undeterminable mtime must be STALE, not current.** The branch is
  `my @st = stat "$dir/$file"; if (@st && $st[9] < $run_epoch) { … next }`. An empty `@st`
  — a failed `stat` — falls through and the report is counted as this round's. That is
  safe only while the sweep guarantees no cross-run file can be present. It fails open on
  the one decision that now separates a current verdict from a previous round's.
- **D3b — the mtime must come from the `O_NOFOLLOW` descriptor, not a preceding bare
  `stat`.** The current pair is a path `stat` followed three lines later by a
  `sysopen(... O_NOFOLLOW)`: the `stat` follows symlinks and the pair is check-then-use on
  the freshness decision. `fstat` the descriptor the branch already opens. This is the same
  discipline DD2 demands of the capture hook.
- **D3c — the predicate is pinned, with the tie-break stated.** mtime is second-granular
  and the boundary is reachable, so `<` versus `<=` is not cosmetic once the sweep is gone.
  **A report is current only if strictly newer than the marker epoch — `mtime <= epoch` is
  stale.** The asymmetry decides it: dropping a genuinely current report costs a `missing:`
  line, which is loud, blocks the anchor and is recoverable by re-running the lens;
  admitting a previous round's report costs a wrong verdict committed as this round's
  evidence, silently. The equal case must be fabricated in a test, not waited for.
- **D3d — no attribution must REFUSE, not silently skip dating.** `classify_dir` dates only
  `if (defined $run_epoch)`, and `run_attribution` yields none for `marker-expired`,
  `task-mismatch`, `phase-mismatch`, `marker-malformed` or `dir-not-task-scoped`. With the
  sweep gone, a standalone `security-review-classify --dir` on any of those paths presents
  the *previous* round's verdicts as this round's. `b-requirements-plan.md` FR3's second
  half already requires this to be a non-zero `[CWF] ERROR:`, not a set of `missing:` lines
  and certainly not undated verdicts. **Note this is only reachable for the standalone
  classify invocation**: `review-report-preserve` always passes `run_epoch` explicitly and
  reads its marker `ttl => 'exempt'`, which is why the two parties' postures differ and why
  FR5 required each to be stated.

- **Consequence for scope**: this is a fourth edited file (`CWF::SecurityReview`), and the
  "no change" the earlier draft claimed for it was wrong. The Decomposition Check below is
  updated accordingly.

### DD4 — The helpers' own scratch outputs keep being swept.

- **Decision**: `extra_sweep` stays exactly as it is, and
  `plan-mechanical-check-<plan-type>.out` continues to be overwritten by a re-run.
- **Rationale**: these are deterministically re-derived by the same invocation that
  replaces them, so a re-run reproduces them. A reviewer report cannot be reproduced
  without re-running the reviewer. Recorded as an owner decision in
  `b-requirements-plan.md` § Constraints rather than left to inference.

### DD6 — Scratch-side namespacing is deferred, with the evidence for revisiting it.

- **Decision**: the capture path keeps its per-phase shape. A per-run scratch directory is
  **not** built in this task; a backlog entry records it with the measurements below.
- **Rationale**: it hardens the same window DD0 closes. With preservation part of run
  completion, the surviving exposure is a helper re-run that lands *between* the MAP
  launching and its reviewers finishing — not the encouraged "re-run to confirm a fix",
  which happens after the round. Against that narrow residue it costs a new mutable
  directory level under a world-writable `/tmp` lineage that the producer and both
  consumers must each lstat-reject (a symlinked parent would otherwise be copied through
  into the committed tree by `review-report-preserve`), a retention lifetime and
  eventually a directory deleter, and an undefined key when `rev` is absent at the
  boundary.
- **The condition for revisiting it**, so this is a deferral and not a dismissal: if a
  loss is observed *after* DD0 lands, the window is not closed and namespacing is the next
  move. The measurement to re-run is the rounds-per-task-phase distribution above — a
  round that dies before preservation leaves no directory, so a *drop* in rounds-per-phase
  against the rate of re-runs is the signal, not an absence of complaints.

### DD5 — No new run-identity vocabulary, because no new path component.

- **Decision**: nothing new is minted. `run_key`, `$RUN_KEY_RE`, `preserved_report_path`
  and `review_report_path` are untouched; `$RUN_ID_RE` stays private.
- **Rationale**: the requirements' instruction to reuse the existing grammar rather than
  mint a second one is satisfied *vacuously* by DD1 — there is no new path component to
  name. This also resolves the rev-absent gap FR4 flags: `run_key` needs a `rev`, `rev` is
  optional at the boundary, and a scratch key keyed on it would have had an undefined
  branch. The epoch, which every marker carries unconditionally, is the only identity this
  design consumes.

## System Design

### Component Overview
- **`CWF::ArtefactHelpers::begin_review_run`** — the run boundary. After this change it
  has two jobs, not three: compact the ledger, write the marker. It performs no deletion
  of reports. `extra_sweep` remains for the helpers' own outputs (DD4).
- **`subagentstop-changeset-review-capture`** — the producer. Unchanged except for the
  run-scoped monotonic gate (DD2). Stays fail-open, and gains a `[CWF] WARNING:`-shaped
  obligation on failure per FR6.
- **`CWF::SecurityReview::classify_dir`** — the discovery consumer, and after DD3 the
  **single place the freshness guard lives**. An earlier draft said "no change"; that was
  wrong. Its dating branch carries all four fixes in DD3 (fail-closed on an undeterminable
  mtime, `fstat` on the `O_NOFOLLOW` descriptor, a pinned predicate, and a refusal rather
  than silently undated verdicts when attribution is unavailable). It stays read-only: it
  must not become a committing consumer (DD0 criterion 2).
- **`review-report-preserve`** — the committing consumer. Gains the epoch guard (DD3), and
  its *invocation* moves from prose into the round-completion path (DD0). The helper's own
  contract — flags, closed cause vocabulary, exit 3, run key on stdout — is unchanged.
- **`CWF::Common`** — unchanged. Named here because the design deliberately touches
  nothing in it.

### Data Flow

Per run, for one phase:

1. The helper (`plan-mechanical-check` or `security-review-changeset`) calls
   `begin_review_run`: ledger compacted, marker written with a fresh run id and epoch.
   **Any report left in the scratch leaf from a previous run stays there.**
2. The MAP launches. Each reviewer's SubagentStop fires the capture hook, which reads the
   marker, checks the launch ledger (`belongs_to_run`), and forms the per-phase target
   path. If a report is already there: same run → monotonic gate as today; older than the
   run epoch → treated as absent and overwritten (DD2).
3. `security-review-classify --dir <scratch leaf>` enumerates, dates every report against
   the run epoch, skips the ones that predate it, and reconciles against `--expect`.
   Unchanged.
4. **As part of completing the round** (DD0), `review-report-preserve` reads the marker
   `ttl => 'exempt'`, and for each lens opens the source `O_NOFOLLOW`, refuses it if its
   mtime predates the epoch (DD3), and otherwise copies it to
   `<task_dir>/<family>-reviews/<phase>/<run-key>/<lens>.md`.

**A re-run of the helper mid-phase** re-enters step 1 only. The round it follows has
already been preserved at step 4, nothing is deleted, the previous round's reports remain
readable in scratch, and the next MAP's reviewers can still write.

### The three observed incidents, against this design

| Incident | Today | After DD1–DD3 alone | After DD0 |
|---|---|---|---|
| Task 253 g-testing-exec: re-ran `security-review-changeset` to verify an exclusion | both reports gone, one unread | both readable, neither preservable | already preserved before the re-run |
| Task 260 design: five reports lost | five gone | five readable, none preservable | already preserved |
| Task 276 implementation (2026-09-18): re-ran `plan-mechanical-check` after fixing a flagged path | five gone, `classify` `missing:` ×5, `preserve` 0 of 5 | five readable, still 0 of 5 preserved | 5 of 5 preserved before the re-run |

The middle column is why DD1 is not the fix on its own, and it is worth being explicit
about rather than glossing: after a re-run the marker carries a **new** epoch, so reports
written under the previous one correctly do not count as this run's. The bytes survive and
can be read by hand; the round still does not reach git, because `preserve` reads the
current marker and the previous run's epoch went with the one it replaced. Losing
attribution is better than losing bytes, but it is not the same as keeping the round —
which is what DD0 does.

## Interface Design

### `CWF::ArtefactHelpers::begin_review_run`
Signature unchanged. Behaviour: step 1 no longer removes `*-review-output-<phase>.out`;
`extra_sweep` entries are still removed. Return contract `($run_id, undef)` /
`(undef, $reason)` unchanged, so both callers' exit-1 posture and `t/artefacthelpers.t`
TC-35 are untouched.

### `subagentstop-changeset-review-capture`
No new inputs. The gate gains one branch:

```
existing report present
  └─ mtime < marker epoch  → stale: diag, allow the write
  └─ otherwise             → today's monotonic rule (error → verdict only)
```

### `review-report-preserve`
**No change to the helper.** No new flags, no new cause token, and the closed cause
vocabulary is untouched — its freshness already comes from the `run_epoch` it passes to
`classify_dir`, and the stale case surfaces through the existing `capture-absent` state.
What changes is *who invokes it* (DD0), not what it does. The one diagnostic cost worth
recording: a stale leftover reports `nothing to preserve (capture-absent)`, which reads as
"the reviewer produced nothing" rather than "I found something older than this run". That
is accepted rather than fixed by widening a closed set that callers match on.

### `CWF::SecurityReview::classify_dir`
The dating branch changes shape:

```
for each matching report:
  open O_NOFOLLOW            → unreadable: state `error` (unchanged)
  fstat that descriptor      → no mtime: STALE (skip → `missing:`)
  mtime <= run epoch         → STALE (skip → `missing:`)
  otherwise                  → classify as today

run epoch unavailable        → refuse: non-zero, `[CWF] ERROR:` naming the
                               attribution reason; no `missing:` lines
```

The open moves ahead of the dating so the mtime comes from the descriptor, which also
removes the path `stat` that followed symlinks.

## Constraints
- Perl core only; `use utf8;`; `#!/usr/bin/env perl` with `PERL5OPT=-CDSLA`.
- **Hash refresh covers every edited file recorded in `.cwf/security/script-hashes.json`,
  not just the code.** That is `CWF/ArtefactHelpers.pm`, `CWF/SecurityReview.pm`,
  `subagentstop-changeset-review-capture` — **and** the docs below, which are recorded too:
  `.cwf/docs/skills/plan-review.md`, `.cwf/docs/skills/security-review.md`,
  `.cwf/docs/glossary.md`. Restore each file's **recorded** permissions after editing (a
  ceiling, not a floor).
- Tests drive the boundary under a localised `$CWF::Common::SCRATCH_BASE`; no test invokes
  a live helper against the real task scratch.
- **Documentation — the path does not move, but the sweep and the invocation both do, so
  the design-alignment relocate audit runs over BOTH.** The six prose spellings of the
  report *location* stay correct. These do not:
  - *The sweep is being removed.* `.cwf/docs/glossary.md` § run marker states the helper
    "is the owner of the run boundary — the same call sweeps the previous run's reports for
    its phase", and that no reader could tell a fresh report "from one that survived the
    sweep". That is the terminology source of truth, and it becomes wrong.
    `.cwf/docs/skills/plan-review.md` § 0b tells the reader the ordering is load-bearing
    *because* the sweep deletes the previous run's reports — also wrong. Plus the sweep
    comments in `ArtefactHelpers.pm` and both helpers.
  - *The invocation is moving (DD0).* Four prose sites **are** that invocation —
    `.cwf/docs/skills/plan-review.md` § "Preserving the reports",
    `.cwf/docs/skills/security-review.md`, `.claude/skills/cwf-implementation-exec/SKILL.md`
    and `.claude/skills/cwf-testing-exec/SKILL.md`. Two of those are agent-steering skill
    files, so a stale one keeps being executed. Each must be resolved explicitly as deleted
    or as a documented no-op re-run; silence leaves a second invocation.
  - *Three steps consume that invocation's stdout* — the `Report:` pointers, the
    prohibition on composing a run key ("it comes from `review-report-preserve`'s stdout"),
    and the preserved-count line. DD0 criterion 3 binds the carrier to keep them reachable;
    these are the sites that must still resolve afterwards.
- `.cwf/docs/conventions/tmp-paths.md` needs no change — the scratch layout does not
  deepen.

## Alternatives considered

- **Namespace the capture path per run** — what both backlog entries propose. **Deferred,
  not rejected**; the reasoning and the condition for revisiting it are DD6.
- **Gate the sweep** — refuse to sweep when unpreserved captures exist, or add
  `--scan-only`. **Rejected**: it preserves the old round by refusing the new one (the
  monotonic gate sees an existing verdict), which is loss by the other route. The
  improvements reviewer identified this at requirements; FR1's second half now forbids it
  outright.
- **Reap stale reports at the boundary instead of deleting unconditionally.** Rejected as
  a deleter by another name, and FR7 forbids new directory-removal code.

## Decomposition Check
- [ ] **Time**: >1 week? No. Corrected after review: **four** code files, not three —
      `ArtefactHelpers.pm` (sweep removed), `SecurityReview.pm` (the dating branch, DD3),
      the capture hook (DD2), and whatever carries DD0 — plus the documentation set above.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? Two: freshness becomes a read-side property
      (DD1–DD3), and preservation becomes automatic (DD0). They are separable in principle
      but share the same reviewers, files and tests.
- [ ] **Risk**: components needing isolation? No; the design removes the risky component.
- [ ] **Independence**: separable? DD0 and DD1–DD3 could ship independently, but DD1
      without DD2 breaks new-run capture, and DD1 without DD3 opens the fail-open dating
      path — so those three are one unit.

**Verdict**: 0 of 5 — no decomposition. Noted for the implementation plan: if DD0's carrier
turns out to be large, DD1–DD3 is a coherent first commit and DD0 a second.

## Risks

- **DD0 changes when preservation happens relative to the Author Response block.** The
  block is the one part of a review that cannot be reconstructed — it is what distinguishes
  a finding rejected from one silently dropped. Observed in this task's own phase b: the
  helper staged the five reports, the Author Response blocks were written afterwards, and
  the checkpoint commit captured the pre-response version, leaving the responses unstaged.
  *Mitigation*: whichever component carries the invocation must leave the responses
  stageable afterwards, and the implementation plan must say how. A backlog entry records
  the staging papercut independently, since it predates this task.
- **The owner decision is recorded against measurements taken on 2026-09-19.** The
  rounds-per-phase distribution is the evidence for deferring DD6; it is a point-in-time
  measurement over the committed record and says nothing about rounds lost before
  preservation, which leave no artefact.

## Owner decision, recorded
The task is titled "Namespace reviewer captures per run" and both backlog entries propose
namespacing. **The owner directed on 2026-09-19: auto-preserve first, remove the sweep,
defer namespacing.** That is DD0 + DD1–DD3, with DD6 recording the deferral and the
condition for revisiting it. The title and the entries are left as they are; the
retirement note will record that the fix took a different shape from the proposal.

## Validation
- [ ] Design review completed (5-lens plan review, recorded below)
- [ ] Integration points verified: producer (capture hook), discovery consumer
      (`classify_dir`, unchanged), committing consumer (`review-report-preserve`)
- [x] Owner decision on namespacing vs dating recorded (above)

## Plan Review — design

Plan revision reviewed: `6824d8ffd2776c16c437167f049fa919ced6b9d9`
Run key: `6824d8ffd277-1789823161`

Round note: all five reports were first captured as 17–100 byte post-hand-back
acknowledgements and classified `error` ×5. Each reviewer was resumed and asked to re-emit
its report as a final message, which recovered all five as `findings`; the cost is
`run-attribution: ledger-absent`. This is the known defect recorded in `BACKLOG.md` as
"the review capture hook stores a reviewer's post-hand-back acknowledgement instead of its
report", and this is its fourth and fifth observation.

### Security Review

**State**: findings

Summary: removing the run-boundary sweep makes an mtime-vs-epoch comparison the only guard against committing a previous round's report as this round's evidence, and the one consumer declared unchanged fails open when that comparison cannot be made

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/design/6824d8ffd277-1789823161/security.md`

### Best-Practice Review

**State**: findings

Summary: a new refusal cause is added without listing the header catalogue that publishes it as a doc site to edit, and the deferred carrier for automatic preservation has no stated admissibility criterion excluding the per-reviewer stop hook

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/design/6824d8ffd277-1789823161/best-practice.md`

### Improvements Review

**State**: findings

Summary: the proposed preserve-side staleness guard duplicates a dating check the helper already performs through the classifier it calls, and the auto-preservation carrier list omits the two existing mechanisms that need no new component while including one that does

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/design/6824d8ffd277-1789823161/improvements.md`

### Robustness Review

**State**: findings

Summary: dropping the sweep makes the report-dating comparison the only guard, but the classifier skips dating entirely whenever the run marker is expired or mismatched, so a previous round's verdicts can be reported as the current round's; the second-granularity tie-break is undefined; and moving preservation into round completion leaves its refusals, including the one that makes an author's response uncopyable, with no defined disposition

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/design/6824d8ffd277-1789823161/robustness.md`

### Misalignment Review

**State**: findings

Summary: moving preservation into the automatic path leaves four skill docs still instructing the agent to invoke the helper by hand and three steps still reading its stdout, and the glossary plus two hash-recorded skill docs still define the run boundary as a sweep that is being removed

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/design/6824d8ffd277-1789823161/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design held through implementation with one change, and it was a significant one:
the ordering of preservation relative to the classify. The design put preservation after
the classify; the `f`-phase robustness and security lenses independently showed that
makes a round unrecoverable when the classify refuses, and preservation was moved to run
first. Everything else shipped as designed — the sweep deleted, the staleness property
carried by the run-epoch comparison already present in `classify_dir`, no per-run scratch
directory, no new run-identity scheme, no new deleter.

## Lessons Learned
The design's central judgement was right and worth restating: the problem the title named
(no run namespace) was not the problem that existed. Task 273's marker epoch and Task
274's run-keyed preserved directory already carried run identity; adding a third place to
spell it would have been the fourth mechanism for one fact. Choosing subtraction over
addition is what made the change small enough to review properly.

What the design missed is a class, not an instance: it did not ask, for each step that
can refuse, what becomes unrecoverable if it does. That question would have caught the
preservation ordering at design time rather than in review. It belongs in the design
checklist, not in this file.
