# The 223 residue and the two live defects - Requirements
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

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Scope, after the split

This file was written for the combined task and revised after the owner took OD-C. The
section-extent convergence — its requirements, its call-site roster, its oracle and consumer
pinning, and the records it falsifies — **moved to 275.3 intact**. It was reviewed and found
sound; it is relocating, not being corrected, and 275.3 inherits OD-A (`section_extent` is
not built) as a decision already taken.

What remains here: the `Over cap` correction (FR1), the diagnostics fix (FR2), the
doc-review sweep (FR3), and the records those three falsify (FR4).

## Functional Requirements
### Core Features

- **FR1 — The over-cap fact is recorded by the producer and read once, never inferred.**
  `review-report-preserve:356` derives `$over_cap` from the existence of an artefact Task
  275.1 stopped writing, so `:777` stamps `Over cap: no` onto every preserved report,
  over-cap ones included.
  - **Producer**: `security-review-changeset` emits one **unconditional** record into the
    `# changeset-context:` block it already assembles (`:1393-1425`, alongside the existing
    unconditional `# excluded …` and `# dropped-rule …` records): the production count, the
    cap, and whether the cap was breached. No second write — it is the same block, built by
    the same function.
  - **Consumer**: `review-report-preserve` matches that one record. **Absence of the record
    is never evidence of within-cap.**
  - *Why the inference had to go*: reading `no` from the absence of a breach record means
    that if the producer ever stops emitting, renames, or reformats that record, every run
    silently reads `no` — which is this task's own defect, one value over. Recording the fact
    positively deletes the deduction, leaving only a grammar.
  - *Acceptance*: AC1–AC4.

- **FR1a — Three values, disjointly triggered, and `no` is a measurement.**
  | Condition | Value |
  |---|---|
  | the cap record is present and well-formed | its recorded value (`yes` / `no`) |
  | the block is present and readable but carries no cap record | `unknown` |
  | the block is absent, unreadable, or the record is malformed or duplicated | `unknown` |
  | plan family | `n/a` |
  - `unknown` means *we could not read the fact*. It is not the modal value: a well-formed
    block from a current producer always carries the record. An artefact from an older
    producer correctly reads `unknown`, which is true of it.
  - `n/a` is a fourth value because "there is nothing to measure" and "we did not measure"
    are different; the `$opt{family} eq 'changeset'` guard stays.

- **FR1b — The read is bounded and does not trust the artefact's shape.**
  - The context block is **anchored at the artefact's first line, not searched for**.
    `.cwf/docs/skills/security-review.md` makes "one block, and it is the artefact's first
    line" load-bearing on the stated ground that "two adjacent `#`-prefixed blocks is
    precisely where a forged neighbour would hide", and `security-review-classify:262`
    already reads exactly line 1. A second reader that locates the block by searching
    re-opens the case that invariant closes.
  - The record match is **anchored and whole-line** (`\A…\z`), so the block's own legend line
    — which sits *inside* the block at `security-review-changeset:1332` — cannot satisfy it.
    **Block-scoping does not exclude the legend; only the anchored grammar does.**
  - A **symlinked** `.out` is refused, mapping to `unknown`, matching the subsystem's
    existing rule that a symlinked report is never followed.
  - The artefact read is the **primary** `security-review-changeset-<phase>.out`; the breach
    record is emitted only there.
  - *Non-requirement*: this task adds a third delimiter of the `# changeset-context:` block
    (`alignment-resolve:560-579` and `security-review-classify:262` are the other two). That
    is a knowing exception to the one-implementation principle, **recorded at the line** with
    the hoist into `CWF::Common` filed as a follow-up — not silently accepted.

- **FR2 — A diagnostic reaches a destination or its loss is signalled, and it never leaves
  the repository the hook fired in.** `$DIAG_LOG`
  (`subagentstop-changeset-review-capture:93-97`) resolves against the git root, so in a git
  repository without `.cwf/` the open fails, `append_diagnostic` returns 0, and every
  diagnostic at `:187`–`:327` vanishes.
  - **The obvious fix is refused, and the reason is on the record at the defect.** The hook's
    comment (`:91-92`) states the log is rooted at the stop's repo because "t/ runs the real
    hook against throwaway repos, and a script-relative path logged their fixtures into this
    one". Treating "root without `.cwf/`" as "no root" selects *exactly* that case and routes
    it into this checkout — an unrecorded file in a hash-registered tree, carrying
    reviewer- and task-derived strings from a foreign repo into a file agents read.
  - **Two tiers, walked at append, not resolved once at load**: the firing repo's `.cwf/`
    when it is a CwF project, else the EUID-derived scratch base. A tier is **unavailable**
    (falls through) when its parent is absent, a symlink, or not a directory, **or when the
    append itself returned false** — never a silent zero-return that reads like a write. The
    write's own return value is authoritative; a pre-flight test of the parent cannot see a
    symlinked log file, a full filesystem or a read-only mount.
  - **The scratch base is EUID-derived and never `$TMPDIR`**
    (`.cwf/docs/conventions/tmp-paths.md`, Task 229): a hook is exactly the mode-straddling
    caller that rule exists for. Use the existing constant and the existing
    `mkdir 0700` + `lstat` symlink-reject guard; do not re-spell either.
  - **`append_diagnostic` is not modified.** Its recorded "never dies, never warns" contract
    (`CWF::Common:575-582`) is shared by four hooks, two of them `PreToolUse`; the tier walk
    and the signal are the capture hook's.
  - **There is no exhaustion signal.** An earlier revision required its visibility to be
    measured; the owner has since taken the "does not surface" branch, because the only
    available method is reading the session transcript — a dependency this subsystem has
    already rejected (`glossary.md:490-493`) — and the hook's header requires exit 0. With
    both tiers unavailable the line is **lost, and that loss is accepted and recorded** in
    [c-](c-design-plan.md) D5. Its trigger is bounded: it requires the scratch base itself to
    be unusable, in which state no report was captured and the phase already reads
    `capture-absent`.
  - *Acceptance*: AC5–AC8.

- **FR3 — No committed argument reaches its conclusion through the withdrawn doc-review
  premise.** Scope is every recorded argument resting on it, across all five artefact classes
  — not text containing "223".
  - **The enumeration is the acceptance's denominator.** A semantic sweep with no denominator
    has no pass condition. It is derived from Task 223's own changeset plus the parent's
    recorded site list, and recorded as path + line + disposition. Known members:
    `security-review.md:429/431/433`; `TaskState.pm:1442-1445`; both exec skills' half-swept
    best-practice routing branches; `security-review-changeset:641-642` and `:1282`.
  - **`design-alignment.md` is cited for its generated-output step only.** Its first step is
    a grep for a known old name — the method this sweep declares insufficient — and the
    checklist excludes `implementation-guide/`. Borrowing the whole checklist would import a
    string-matching method under a requirement that rejects it.
  - **The two inverted passages are corrected, not marked stale**: both argue a round is not
    evidence-free *because* the doc review supplies terminal lens sections. With no doc review
    the round *is* evidence-free and the gate does bar it. **Their conclusions survive; their
    stated reasons do not.** This is the class a generated-output grep cannot detect, which is
    why the enumeration exists.
  - **Explicit exclusions**, stated in full because an exclusion reduced to a pointer reads as
    permission:
    - **`doc_pathspec` stays.** It discounts task-doc markdown from the production cap count —
      cap arithmetic, unrelated to who reviews what. Only its stale comment and its one dead
      key are in scope.
    - **`extra_sweep` stays**, with its reason recorded at the line: it removes a stale
      `…-docs.out` left by a pre-275 run, which a later reader — or a later
      `review-report-preserve` — could take for a live signal.
    - **The window-optional rule in `TaskState.pm` stays and is correct.** Only the false
      premise given as its reason is rewritten. A comment defending a safety rule with a false
      premise is how the rule gets deleted by the next reader who checks it.
  - *Acceptance*: AC9–AC11.

- **FR4 — The records this task falsifies are corrected with it.**
  `.cwf/docs/skills/plan-review.md:733-745` documents the preserved-report header legend
  **literally, including `Over cap: no`**, in the skill governing the plan family that FR1a
  gives `n/a`. Without this the new values ship with the legend still showing the old one, to
  exactly the readers the legend serves. The producer's own legend gains the new record.
  - *Acceptance*: AC12.

### User Stories
- **As a reviewer reading a preserved report** I want its `Over cap` header to reflect the run
  that produced it **so that** an unreviewed changeset is not filed as a reviewed one.
- **As someone debugging a capture failure** I want the diagnostic to exist somewhere, or to
  be told it was lost **so that** a degraded run is distinguishable from a quiet one.
- **As the next reader of the code** I want no comment defending a live safety rule with a
  premise I can disprove **so that** I do not delete the rule.

## Non-Functional Requirements
### Performance (NFR1)
No performance requirement. The changed paths run once per preserved report and once per
captured diagnostic. **R4 carries no gate on this task**, stated rather than dressed as an
unfailable criterion.

### Usability (NFR2)
A preserved report's header is read by humans and by the next phase's reviewer; the four
values are self-explanatory without consulting the skill. *Withdrawn this revision*: the
clause obliging the exhaustion signal to name the destinations it tried — there is no signal
(FR2).

### Maintainability (NFR3)
Each retired or corrected claim is fixed **at the line that used to make it**, not only in
this plan. The third context-block delimiter carries its exception at the line.

### Security (NFR4)
- **No change may permit an unreviewed phase to read as reviewed.** FR1a's defaults and FR3's
  preserved conclusions both serve this; it is the task's security requirement.
- **No write crosses a repository boundary** (FR2), and no destination is environment-derived.
- **Artefact content is untrusted input**: the context block is authored by a process that
  consumed a changeset. It is parsed with an anchored grammar, read from a fixed position, and
  never followed through a symlink.
- *Non-requirement*: forgery resistance is not extended beyond Task 275.1. Lens sections
  claiming a review happened remain unbound — named so its absence is not read as a claim.

### Reliability (NFR5)
Fail closed at each boundary: an unreadable block reads `unknown`, and a tier that is
unavailable **or whose append returned false** falls through rather than silently succeeding.
Exhaustion of both tiers loses the line; that is an **accepted, recorded** loss, not a
signalled one — the one boundary on this task where the outcome is acceptance rather than a
fallback.

## Constraints
- Perl core only; POSIX-only; `use utf8;` in every Perl file under `.cwf/`.
- Every hash-registered file touched is re-hashed in the same commit
  (`.cwf/docs/conventions/hash-updates.md`) — restated once, here, for the Task 147 reason.
- `append_diagnostic`'s contract is unchanged.
- Forward-only; single-developer tooling on linear git.

## Decomposition Check
No signals fire after the split. Two small defect fixes and a documentation sweep.

## Acceptance Criteria
- [ ] **AC1** (FR1): A preserved report from an over-cap run reads `Over cap: yes`; from a
      within-cap run, `no` — **as the value the producer recorded**, not as an inference.
      Checked in generated output.
- [ ] **AC2** (FR1): A committed test, **demonstrated failing at `be711925`**, covers the
      defect: before the fix a preserved over-cap report reads `no`.
- [ ] **AC3** (FR1a): A block with no cap record reads `unknown`; an absent or unreadable
      block reads `unknown`; a plan-family run reads `n/a`. Absence never yields `no`.
- [ ] **AC4** (FR1b): The legend line inside the context block does not satisfy the record
      grammar; a diff body containing the literal record does not change the value; a second
      `#`-prefixed block later in the artefact is not read as the context block; a symlinked
      `.out` reads `unknown` and is not followed.
- [ ] **AC5** (FR2): A committed test, **demonstrated failing at `be711925`**, shows a
      diagnostic surviving in a git repository with no `.cwf/`.
- [ ] **AC6** (FR2): A hook run against a throwaway repo writes **nothing** into this
      checkout. Run against a genuine temp repo, not a mock.
- [ ] **AC7** (FR2): With a tier's parent absent, a symlink, or not a directory, that tier is
      unavailable and the walk continues; **and with its parent a good directory but its log
      file a planted symlink — so the append returns false — the walk also continues** and the
      line lands in the next tier.
- [ ] **AC8** (FR2): With both tiers unavailable, **nothing is written and nothing is
      emitted** — asserted as the absence of a write. *Amended this revision*: the earlier
      criterion obliged measuring the exhaustion signal's visibility "whichever way it falls";
      the owner took the "does not surface" branch, so there is no signal to measure and the
      loss is accepted per [c-](c-design-plan.md) D5.
- [ ] **AC9** (FR3): Every passage in the recorded enumeration is dispositioned and the
      enumeration is closed.
- [ ] **AC10** (FR3): Both inverted passages state a reason that survives the doc review's
      removal, conclusions intact; both exec skills' routing branches agree with themselves;
      `doc_pathspec`, `extra_sweep` and the window-optional rule are still present.
- [ ] **AC11** (FR3): A representative skill run's **generated output** carries no text
      asserting a doc review.
- [ ] **AC12** (FR4): `plan-review.md:733-745` and the producer's legend describe the shipped
      values.
- [ ] **AC13** (R1): `prove -r t/` green — nothing disabled, skipped or marked TODO to achieve
      it. `cwf-manage validate` reports no sha256 violation at the phase checkpoint.

## Open Decisions
**None open.** OD-A, OD-B and OD-C are answered and recorded in
[a-task-plan.md](a-task-plan.md). Two questions are deferred with their answers recorded
rather than left implicit: whether `max-lines: 2000` stands as standing policy (inherited from
275.1, not blocking), and the `RealBin`/`Bin` fleet question (belongs to 275.3).

## Plan Review — requirements

Plan revision reviewed: `7de9f20c67dcde6a13e351468aab853f8ba5ec5e`
Run key: `7de9f20c67dc-1789550318`

**This block records the round run against the pre-split revision**, and is retained as
evidence rather than refreshed. The round's findings were applied in full; the material they
touched that has since moved to 275.3 moved **with its findings applied**. Every `**State**:`
below is the state that round recorded.

### Security Review

**State**: findings

Summary: refusals are specified at the parser but not at the gates that consume them, so an undeterminable or fence-suppressed extent reads as "no disposition record" and closes an unreviewed phase; plus an unbounded new lib dependency and a diagnostics fallback that writes across repo boundaries into a hash-registered tree

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/requirements/7de9f20c67dc-1789550318/security.md`

### Best-Practice Review

**State**: error

error: capture holds only the reviewer's one-line acknowledgement, not its report

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/requirements/7de9f20c67dc-1789550318/best-practice.md`

### Improvements Review

**State**: findings

Summary: three Template-Version readers should converge on the existing path-taking find_field_line rather than the new extent function, the fence fixture corpus already exists in the test lib, one heading-parser copy is unenumerated and another is a deletable duplicate, and the hash-refresh and acceptance obligations are each stated three times

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/requirements/7de9f20c67dc-1789550318/improvements.md`

### Robustness Review

**State**: error

error: capture holds only the reviewer's one-line acknowledgement, not its report

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/requirements/7de9f20c67dc-1789550318/robustness.md`

### Misalignment Review

**State**: findings

Summary: requirements enumerate two of three live heading-match copies and miss a direct section-rule consumer, so the "exactly one implementation" claim cannot be checked by its own acceptance criteria

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/requirements/7de9f20c67dc-1789550318/misalignment.md`

**Two lenses are `error` for a capture reason, not a review reason.** Both completed and
returned substantive reports — six and ten findings — which were received in-session and
applied. The capture holds only their acknowledgement. Filed in `BACKLOG.md` (High).
Hand-copying is refused: a hand-written copy carries no run attribution.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 275.2
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every FR is met and verified by the cases in [g-](g-testing-exec.md).

## Lessons Learned
This file said the context-block hoist follow-up had been filed, but it had not been. The
exec misalignment review caught it, and it was filed then.
