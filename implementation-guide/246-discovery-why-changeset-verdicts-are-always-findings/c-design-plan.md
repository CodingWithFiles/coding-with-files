# Why changeset verdicts are always findings - Design
**Task**: 246 (discovery)

## Task Reference
- **Task ID**: internal-246
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/246-why-changeset-verdicts-are-always-findings
- **Template Version**: 2.1

## Goal
Define the method for deciding whether the 100% `findings` rate is thoroughness or
under-calibration — and, per FR2, **pre-register the decision rule here**, in the phase
file whose checkpoint commit precedes any gated figure.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

---

## Verified This Phase (measured, not assumed)

Re-measured after the design review; an earlier draft of this section was wrong and is
corrected here rather than quietly amended.

**Live changeset-family artefacts in the D-b namespace — 47 across 8 directories:**

| task | 237 | 239 | 240 | 241 | 242 | 243 | 244 | 245 |
|---|---|---|---|---|---|---|---|---|
| artefacts | 7 | 7 | 7 | 3 | 7 | 7 | 2 | 7 |

- **`task-233` is absent from the namespace entirely; `task-234` holds one file and zero
  `*review-output*` artefacts.** Those two directories were the sole source of all twelve
  `no findings` observations in Task 245's corpus. **There is no surviving `no findings`
  row in the live namespace.**
- `task-235`, `236`, `238` exist and hold no report artefacts. `task-99999` is a test
  fixture and is excluded.
- `task-246` already holds 9 artefacts — this task's own MAPs, written while the corpus is
  being read. Confirms the D2 exclusion is not hypothetical.
- **Agent-definition changes inside the observation window are `95eddbc` (T242) and
  `cd403cb` (T243) only.** `95eddbc` changes no clean-condition line. `cd403cb` only
  reformats them (`- Use \`no findings\` when the diff is clean.` →
  `- \`no findings\` — the diff is clean.`). The substantive clean conditions are
  **stable across the whole window**. An earlier draft cited `d055de1` (T217) as an
  in-window change; it is not — T217 predates every observation.
- **`**State**:` is not a reliable census key.** `243-.../f-implementation-exec.md` holds
  eleven such blocks: two full review passes over the same five artefact filenames (Pass 2
  overwrites Pass 1's `.out` files) plus one `**State**: deferred` that is not a review
  verdict. An earlier draft claimed "48 blocks matching the 48 changeset artefacts
  exactly" — a false correspondence between two populations spanning different task
  ranges. Withdrawn.
- **Canonical rosters differ by phase and are partly conditional**: `implementation-exec`
  launches five reviewers; `testing-exec` launches security always and best-practice only
  when best-practice docs match. A fixed roster would manufacture `missing:` lines.

---

## D1 — THE CALIBRATION DECISION RULE (pre-registered, FR2)

**This section is the gated artefact. It is committed by this phase's checkpoint commit,
before any gated figure exists. The verdict in `f-implementation-exec.md` must cite it and
this commit's sha.**

### D1.1 Primary rule — contract comparison (the FR6 test)

A reviewer is judged against **the clean condition its own definition states**.

- **Under-calibrated** — returned `findings` on a changeset for which its own stated
  `no findings` condition was satisfied; the findings raised do not bear on that condition.
- **Thorough** — returned `findings`, and those findings bear on its stated clean
  condition, so the condition genuinely was not met.
- **Indeterminate** — the condition is not decidable from the record.

**Why this and not a rate threshold**: at this n, with no ground truth and (now) no
surviving contrast class, a numeric cliff would be decoration and retrofittable. The
contract comparison is falsifiable against a quoted source line.

**Definition version**: per "Verified This Phase", the clean conditions are stable across
the window, so **one quoted condition per reviewer** serves every row, with the stability
attestation above standing as the justification. Per-row version resolution is **not**
built. If a substantive change is later found inside the window, rows on the far side are
marked version-unresolved and the anachronism is stated as a limit.

### D1.2 Secondary measure — acceptance, with a pre-registered band

Corroborates; does not decide. Fixed **now**, before any count:

- **Unit**: one row per **review block** in a committed `f-`/`g-` review section — not per
  finding. The source records block-level prose ("Three findings, all applied"), so
  per-finding dispositions would be invented, which NFR5 forbids.
- **Disposition set**: `all applied | partly applied | none applied | not stated`.
- **Denominator**: findings in blocks where a count **is** stated. `not stated` is
  reported as its own category and is **excluded from the denominator**, never absorbed.
- **Applied per reviewer**, matching D1.4's granularity:

| Per-reviewer acceptance | Corroborates |
|---|---|
| ≥ 2/3 of counted findings applied | thorough |
| ≤ 1/3 applied | under-calibrated |
| between | indeterminate — reported as such, not rounded to a side |

If D1.1 and D1.2 disagree, **D1.1 governs** and the disagreement is itself reported.

### D1.3 Coverage floor

A reviewer with **fewer than 5 decidable rows** is recorded **not determinable** — never
*thorough*. Without this, two decidable rows and nine indeterminate ones would read the
same as eleven decidable ones.

### D1.4 What would refute "under-calibrated" outright

If every reviewer's findings bear on its stated clean condition **and** per-reviewer
acceptance is ≥ 2/3, the answer is "thorough, and the read rule needs a different remedy",
and this task recommends **no reviewer change**.

### D1.5 Scope of the verdict

Applied **per reviewer**. "The reviewer set is under-calibrated" is not a conclusion this
design can reach; "reviewer X is under-calibrated" is.

### D1.6 Frozen frame

The per-directory counts in "Verified This Phase" are the **expected frame**, frozen by
this commit. The f phase reports achieved against them and explains drift **in either
direction** — the namespace both grows (this task's MAPs) and shrinks (eviction).

---

## Key Decisions

### D2 — Sequencing: FR1 first, everything else conditional
- **Decision**: the FR1 re-derivation runs **first and alone**. D3's stratified analysis,
  D5's roster/capture-path diff and FR5(b)'s two-directory test are **conditional on its
  result**.
- **Rationale**: the pre-239 stratum has evaporated. Building three analyses ahead of a
  census that will likely show they have no input is waste, and it would surface the
  premise disagreement *after* the machinery rather than at the FR8 gate.
- **FR2 compliance**: FR1's re-derivation is explicitly **not** a gated figure, so running
  it first does not breach the pre-registration.

### D3 — Corpus membership (FR7)
- Denominator: changeset reviewer family (`implementation-exec` + `testing-exec`) in the
  D-b namespace, **excluding task-246's own artefacts** (reported separately, named) and
  excluding `task-99999` (fixture).
- `error` and `missing:` are **counted and reported as their own categories**; the rate is
  stated over the three-valued space with `missing:` alongside.
- **The pre-239 stratum is declared, in advance, likely unavailable.** Rows that cannot be
  re-derived live are taken from Task 245's committed record and marked **inherited, not
  re-derived**. FR5(b) and FR5(c) are then answerable only from that inherited record,
  with the limit stated. This disposition is fixed **now**, not after seeing the shortfall.

### D4 — `--expect` roster from the committed record
- **Decision**: the roster for each `(dir, phase)` is taken from the **committed exec
  file's recorded reviewer sections**, not from the directory listing and not from a fixed
  canonical list. Only `(dir, phase)` pairs with at least one artefact are enumerated.
- **Rationale**: deriving the roster from the directory listing guarantees every expected
  name is found, which is exactly why Task 245 found `--expect` contributed no signal. A
  fixed canonical roster would manufacture `missing:` lines, because `testing-exec`'s
  best-practice reviewer is conditional. The committed exec file is an **independent**
  source that records what actually launched, including `capture-absent`. This makes
  `missing:` a live control for the first time.
- **Limit**: a review whose exec file was never written is still invisible.

### D5 — Testing the instrument-change explanation (FR5c)
- Conditional on D2. Tested by asking whether the two strata share a **reviewer roster**
  and a **capture path**, not merely an era. `a4f3a65` (T210) introduced the exec-changeset
  reviewers; `812980c` (T239) changed the capture path; Tasks 233/234 — the sole source of
  every `no findings` row — are the capture pilot itself.
- **Disposition rule**: if roster or capture path differs, (c) is **retained** and the
  Task-239 hypothesis is reported as unfalsifiable with this corpus, not confirmed.

### D6 — Method: a committed script, not subagents
- **Decision**: **no subagents.** The verdict census is a small script committed under
  this task's directory that invokes `security-review-classify` per `(dir, phase)` and
  appends `task⇥phase⇥reviewer⇥token` to `verdict-census.tsv`. The parent reads only
  aggregates over that file. The acceptance census and the D1.1 judgement run **inline in
  the parent**, over the review sections of the committed `f-`/`g-` files, read with the
  markdown-reader `section` command.
- **Rationale**: this dissolves rather than patches the contradiction three reviewers
  found in the previous draft — a Read/Grep/Glob-only grant cannot run a Perl helper, and
  granting Bash+Write to an agent whose input is untrusted report prose would falsify the
  read-only claim while widening the injection blast radius. A committed script is
  deterministic, is *itself* the re-runnable derivation NFR3 asks for, and is auditable by
  reading twenty lines rather than by asserting a property of a grant. There is also no
  read-only enumerator agent to invoke: `.claude/agents/` holds exactly the ten reviewers,
  and a new definition would not be live this session.
- **Why the judgement is inline**: D1.1 is the judgement, and D1.1 declares judgement
  non-delegable. Twelve files' review sections are a few thousand tokens.
- **NFR1 compliance**: satisfied literally — per-artefact classification happens in the
  script, and the parent receives aggregates plus a path, never per-artefact rows.
- **Trade-off accepted**: introduces code into a read-only-discovery changeset, which
  someone must review. Cheaper than an agent definition that cannot take effect this
  session, and it buys determinism in a task about calibration.
- **Deviation recorded**: `b-requirements-plan.md` NFR3 words its measure around "the
  delegated unit". This design satisfies the *intent* (a committed, re-runnable working
  set) by a non-delegated route. Flagged rather than silently reinterpreted.
- **First-of-kind artefact**: `verdict-census.tsv` is the first non-`.md` file committed
  under a task directory (`implementation-guide/` currently tracks one non-`.md` file
  repo-wide, `cwf-project.json`). Recorded as a deliberate precedent, not a silent one.

### D7 — Namespace and injection boundary (NFR4)
- Enumeration is bounded to `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-*/`
  and in-repo `implementation-guide/**`. Sibling `cwf-*` namespaces are not read. Symlinks
  leaving the bound namespace are not followed.
- **`--dir` provenance**: constructed only by enumerating the literal D-b prefix; never
  taken from a report body, a config value, or an environment variable. Each candidate is
  rejected unless it string-prefix-matches the bound namespace. The helper documents
  `<DIR>` as *trusted*, so that precondition is discharged here rather than inherited
  unexamined.
- **TSV rows carry closed-set fields and a path only** — no text copied from report
  bodies.
- **Any report text quoted into `f-implementation-exec.md` is fenced and labelled
  data-not-instruction.** Quotations of *agent definitions* (trusted, in-repo) need no such
  marking — the rule is not over-applied.
- Paths named inside report text are never opened.

## System Design

### Data Flow
1. **FR1 census** (D2): script → `verdict-census.tsv` → parent reads aggregates.
2. **FR8 gate**: if the re-derived rate disagrees materially with the inherited figure —
   which "Verified This Phase" makes likely — **stop and surface to the owner**. Do not
   proceed to steps 3–5 on my own judgement.
3. Acceptance census inline (D1.2) over committed `f-`/`g-` review sections.
4. D1.1 contract comparison per reviewer; D1.3 coverage floor applied; D5 roster/capture
   diff if D2's result leaves it decidable.
5. Verdict written to `f-implementation-exec.md`, citing D1 and this commit's sha.

### Interface

**`verdict-census.tsv`** (one row per artefact), at the literal path
`/home/matt/repo/coding-with-files/implementation-guide/246-discovery-why-changeset-verdicts-are-always-findings/verdict-census.tsv`:
```
task    phase    reviewer    token    source_path
```
Plus a frame row set recording achieved-vs-expected per directory, so a run that
enumerates 40 of 47 artefacts cannot produce a well-formed-looking rate.

**Acceptance rows** (inline, one per review block):
```
task    phase    reviewer    pass    findings_count_if_stated    disposition
```

## Constraints
- Read-only with respect to the system under study; `security-review-classify` is the only
  sanctioned reader of report text.
- **This task ships no long-lived executable code**: FR4(a) shell construction, FR4(b)
  Perl git-output consumption and FR4(d) environment-variable surface are **inapplicable**
  — stated so the omission is auditable rather than ambiguous. FR4(c) is addressed by D7;
  FR4(e) does not arise. The census script is a task-local artefact, and its own
  construction is reviewed under (a) at implementation time.
- No ground truth; every calibration measure is a proxy, labelled as one.
- No live behavioural check is designed in: it would add rows to the corpus under study
  and the definitions are session-cached anyway.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No.
- [ ] **Risk**: high-risk components needing isolation? No.
- [ ] **Independence**: parts separable? No — D2 makes the later stages conditional on the
      first.

**Result**: 0 of 5 signals triggered. No decomposition.

## Validation
- [ ] D1 committed by this phase's checkpoint commit, before any gated figure exists
- [ ] FR2 ancestry asserted by `git merge-base --is-ancestor <D1-commit> <first-gated-figure-commit>`
      on the checkpoints branch, and the D1 commit confirmed not rewritten afterwards
- [ ] FR8 gate evaluated explicitly after step 1, with its outcome recorded either way
- [ ] Every FR in `b-requirements-plan.md` has a decision that satisfies it, or a recorded
      deviation (D6 carries the one deviation)

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 246
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
D1.1–D1.6 applied exactly as pre-registered; the commit carrying them (`85535a5`) was
verified an ancestor of the f-phase commit. D1.1 returned **thorough** for all five
reviewers against quoted clean conditions; D1.2 corroborated (92.9–100%), so D1.1's stated
precedence over D1.2 was never exercised. D1.3's five-row coverage floor was cleared by
every reviewer, with `improvements` and `robustness` sitting **exactly at** it. D1.4's
refutation condition was met in full. D1.6's frozen frame reconciled to the achieved counts
**exactly**, zero drift in either direction.

Two design decisions did not survive execution unchanged:
- **D4's roster mechanism was not implemented as designed.** The values the script encodes
  are the ones D4's method produced; the mechanism is the fixed-list one D4 rejected. Caught
  by the misalignment reviewer, recorded as a deviation rather than re-implemented, and
  mitigated by naming `.cwf/lib/CWF/Common.pm:302` as the roster to grep before widening.
- **D7 restated a shared agent rule more strictly than the rule holds**, dropping its
  repo-root carve-out. That drove a correct action to be recorded as a breach until the
  security reviewer pointed at `cwf-agent-shared-rules.md:72-77`. Booked to `BACKLOG.md`.

§ Interface's `kind=frame` rows were specified here and briefly drifted to a separate
`verdict-census.counts` file in `f`; the improvements reviewer restored the designed shape.

## Lessons Learned
- **Pre-registration is only load-bearing if the consequence is registered too.** D1.4 named
  what follows from meeting its refutation condition, which is why "no reviewer change" is a
  weighed outcome rather than a default.
- **Stating a precedence you then do not need is not wasted.** D1.1-over-D1.2 was written
  for the case where they disagreed. They agreed, and the record can say so — which is only
  meaningful because the tie-break existed beforehand.
- **A design that restates a shared rule should cite it and say what it is dropping.** D7 is
  the worked example: a restatement reads exactly like the original to everyone downstream,
  and the only signal it diverged was a test failing against a rule the project does not
  hold.
- **Freezing a frame in the design phase makes drift detectable.** D1.6 turned "did the
  corpus change between measurement and use?" from an assumption into a two-direction check.
