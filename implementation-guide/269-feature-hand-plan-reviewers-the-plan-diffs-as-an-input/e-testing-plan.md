# Hand plan reviewers the plan diffs as an input - Testing Plan
**Task**: 269 (feature)

## Task Reference
- **Task ID**: internal-269
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/269-hand-plan-reviewers-the-plan-diffs-as-an-input
- **Template Version**: 2.2
- **Review Anchor**: 96af92f28897f08bc3848be94ce0355ff5568809

## Goal
Define the test strategy and validation approach for the three round-to-round reviewer
inputs: the previous round's own-lens report, and the two parts of the provenance-carrying
change since that round.

## What changed since round 1 of this plan
Round 1 was written against the retention design. Retention, the `revisions/` directory,
the snapshot re-use hard error, the shipped size bound with truncation-by-default and the
config validator are all gone, and with them TC-3 to TC-8, TC-16, TC-21, TC-22 and TC-29
of that round. Two new case classes replace them, both from defects the design round found:

- **Range endpoints** — the committed part is `<from>~1..HEAD`, and the previous round's
  own commit must be *inside* it. This is the defect the design round caught, so it gets a
  regression case rather than a passing mention.
- **The filter route** — a configured `filter.<f>.clean` executes regardless of flags, and
  the off-repo derivation is the only thing that closes it. The test must assert the
  derived bytes, because every exit status on this path is a success.

## Test Strategy

### What is testable here, and what is not
- **Mechanically testable** — everything `plan-round-resolve` does: argument bounds,
  predecessor resolution, range location, derivation, dispositions, exit codes. This is
  where the coverage goes.
- **Structurally testable** — that the five agent definitions and four templates all carry
  the three inputs, and that the three standing rules live in the shared-rules file and
  **nowhere else**. An assertion over the files, not a behaviour test.
- **Not testable in this task** — whether a reviewer *uses* the inputs well. A live MAP is
  non-deterministic and its cost is a full round. `b-requirements-plan.md` AC4's positive
  half is therefore a **single observed round**, recorded as evidence in
  `g-testing-exec.md`, not automated coverage. Stated so it is not mistaken for coverage.

  **This task has already produced three such observations** — the requirements, design and
  implementation round 2s were each run with the feature supplied by hand. The design round
  is the strongest: a reviewer found the range-endpoint defect *inside the supplied diff*.
  These are recorded as evidence, and they are also the reason the AC4 observation is worth
  making rather than a formality.

### Test Levels
- **Unit**: `CWF::TaskState`'s range extraction and header accessor (`t/task-state.t`).
- **Integration**: `plan-round-resolve` end to end against fixture repositories
  (`t/plan-round-resolve.t`) — the bulk of the work, and the level at which every exit
  branch and disposition is reachable.
- **Contract**: cross-artefact agreement between the five agent definitions, the four
  prompt templates and the shared-rules file (`t/reviewer-report-contract.t`, extending
  `TC-C2: ten definitions, one contract`).
- **System**: one real plan-review round using the new resolver, run during
  `g-testing-exec` on this task's own `f-implementation-exec.md`.
- **Regression**: `prove -r t/` whole suite, plus `cwf-manage validate`.

### Test Coverage Targets
- **Every exit branch reachable and asserted**: exit 2, exit 1, and exit 0-with-degrade.
  The last is the one the design turns on and the one an implementer most easily gets
  wrong by copying `alignment-resolve:712-720`.
- **Every declared disposition produced by a test**: `supplied`, `supplied — no change`,
  `supplied — bounded at <n> bytes`, `none — first round on this plan file`,
  `not supplied — <why>`.
- **Every program-executing config route**: `diff.<d>.command`, `diff.<d>.textconv`,
  `filter.<f>.clean` (repo-local **and** via a global `core.attributesFile`), `text eol=lf`.
- **Both halves of every alias the design forbids** — an empty result that means "nothing
  changed" and an empty result that means "there was nothing to compare" must be produced
  by separate cases and asserted to differ.
- **Regression**: no existing test changes behaviour; `_collect_review_states`' contract
  asserted unchanged.

### Test environment discipline
Fixture repositories under scratch, built with `t/lib/CWFTest/Fixtures.pm`
(`create_git_repo`, `create_task_dir`, `create_config`) and the chdir-into-fixture pattern
at `t/alignment-resolve.t:123-136`. **The config-exec cases in particular never run
against this repository** — they configure a `filter.*.clean` and a `diff.*.command` that
execute, and they must execute only inside a throwaway tree.

Perl core only; no network; no writes outside the fixture and the scratch dir.

## Test Cases

### Functional — argument bounds (FR5, D9)
- **TC-1**: A `--plan-type` outside the enum is refused before any path is built.
  - **Given**: a fixture task; `--plan-type=../../etc`.
  - **When**: `plan-round-resolve` runs.
  - **Then**: exit 2; nothing written under the task directory; the message names the
    argument, not a missing file.
- **TC-2**: A malformed `--task-num` is refused the same way.
  - **Given**: `--task-num=1;rm`.
  - **Then**: exit 2; no path constructed from the value.

### Functional — the committed read and the first round (FR1, D3)
- **TC-3**: A plan file absent from `HEAD` is a first round, not a failure.
  - **Given**: a task whose plan file exists on disk and has never been committed.
  - **When**: the helper runs.
  - **Then**: **exit 0**; `none — first round on this plan file`. Explicitly **not** exit 1.
- **TC-4**: An untracked plan file's vacuous comparison is not reported as "no change".
  - **Given**: the same fixture as TC-3, whose working-tree/`HEAD` comparison is empty
    because there is no `HEAD` side at all.
  - **Then**: `not supplied — plan file not tracked at HEAD`, **never**
    `supplied — no change`. The two produce identical bytes and opposite meanings; this
    case exists because only the tracked-ness test distinguishes them.
- **TC-5**: The predecessor block is read from the committed copy, not the working tree.
  - **Given**: a committed plan file carrying a block, whose working-tree copy has had the
    block stripped (the state a re-run leaves).
  - **Then**: the previous round is resolved from the committed block — **not**
    `none — first round`. This is the defect this task's own requirements round 2
    demonstrated on itself.
- **TC-6**: A path present in `HEAD` but unreadable is exit 1.
  - **Given**: a committed plan file whose loose object is made unreadable (`chmod 000` on
    `.git/objects/<xx>/<rest>`). Stated because without a construction this branch is
    skipped and ships untested.
  - **Then**: exit 1, distinguishing a genuine read failure from TC-3's absence.
  - **Note**: `git cat-file blob` exits 128 for *both* cases, so the discriminator is the
    two-probe form — measured: `cat-file -e` returns 0 here and 128 for TC-3.
- **TC-6a**: A **tracked** plan file carrying no review block is a first round, not a
  degrade.
  - **Given**: a plan file committed by a prior phase, with no `## Plan Review` block.
  - **Then**: `none — first round on this plan file`, **not** `not supplied — <why>`.
    This is the ordinary case that falls through when the resolver branches on pickaxe
    hits before branching on block-presence; it is a third distinct first-round shape,
    held apart from TC-3 and TC-4.

### Functional — range location and endpoints (FR2, D2)
- **TC-7**: The previous round's own commit is **inside** the committed part.
  - **Given**: a fixture whose plan file was created and blocked in a single commit
    `<from>`, then edited in a later commit.
  - **When**: the committed part is derived.
  - **Then**: `<from>`'s own diff is present in the output. **This is the regression case
    for the round-2 defect**: with `<from>..HEAD` the output is empty or near-empty and the
    round reports no change on a file that was rewritten. Assert on content, not on size.
- **TC-8**: `<from>` as the repository root commit does not fail.
  - **Given**: `<from>~1` does not resolve.
  - **Then**: the whole-history route is used; the committed part is non-empty; exit 0.
- **TC-8a**: The **oldest** hit is taken when the pickaxe matches more than once.
  - **Given**: a history where the run key is introduced at C1 and its occurrence count
    changes again at a later C2 — the ordinary case, since `-S` fires on any count change
    and the key appears several times in a block.
  - **Then**: the range starts at C1. `git log` emits newest-first, so a naive first-line
    pick takes C2 and starts the range too late — the round-2 defect with no error.
- **TC-9**: A previous run key present in no commit degrades, never guesses.
  - **Then**: `not supplied — previous round not committed`; no range constructed.
- **TC-10**: The pickaxe is not deceived by a textconv driver.
  - **Given**: a `diff.<d>.textconv` that rewrites content, bound to the plan file.
  - **Then**: the range start is located identically to the unconfigured run. Without
    `--no-textconv` the key can be hidden, which produces an **over-narrow** range — the
    failure direction the design explicitly rules out.

### Functional — derivation and the filter route (FR5, D4, D5)
- **TC-11**: A `filter.<f>.clean` cannot rewrite the derived working-tree part.
  - **Given**: a fixture repo with `*.md filter=evil` and a `filter.evil.clean` that
    rewrites a line and prints a sentinel to stderr.
  - **When**: the uncommitted part is derived.
  - **Then**: the artefact contains the **true on-disk bytes**; the rewritten form is
    absent. **Assert on content**: every exit status on this path is a success, so a
    status-only assertion passes while the reviewer reads fabricated bytes.
- **TC-12**: The same filter cannot make a changed file vanish.
  - **Given**: a `filter.evil.clean` that reprints the committed content verbatim, and a
    real on-disk change.
  - **Then**: the change is present in the artefact. This is the erasure case — the one
    that fails silently in the direction that reads clean.
- **TC-13**: A **global** `core.attributesFile` cannot bind the derivation either.
  - **Given**: the filter named only via a global attributes file, with the repo's own
    `.gitattributes` empty.
  - **Then**: the artefact still carries the true bytes. This case exists because moving
    the comparison outside the repository is **not** sufficient on its own.
- **TC-13a**: The off-repo guard fires rather than emitting filtered bytes.
  - **Given**: the derivation cwd forced inside a work tree with a clean filter armed —
    the two-of-three condition, measured to produce a well-formed diff of bytes that are
    not on disk.
  - **Then**: `not supplied — derivation directory is inside a work tree`. The guard is
    what turns an inherited property of `$SCRATCH_BASE` into a checked one.
- **TC-13b**: **Fixture hygiene, asserted rather than assumed.** In every case from TC-11
  to TC-13a, the throwaway repo must not be an ancestor of the scratch directory.
  `$SCRATCH_BASE` is `our` and tests override it; an overlapping fixture makes these cases
  pass or fail for reasons unrelated to the code under test.
- **TC-13c**: A plan file containing diff-shaped prose survives derivation unaltered.
  - **Given**: a plan file whose body contains `diff --git`, `---` and `+++` lines inside
    a fenced block — which design and implementation plans routinely do.
  - **Then**: those lines appear in the artefact unmodified. This is the case that would
    have caught the withdrawn label-rewrite step, and nothing in the round-2 list covered
    it.
- **TC-14**: A `diff.<d>.command` does not execute during derivation.
  - **Then**: the artefact is a real unified diff; the sentinel is absent.
- **TC-15**: A `diff.<d>.textconv` does not rewrite the derivation.
  - **Then**: content matches the inputs as written. **The case `--no-ext-diff` alone does
    not catch**; it fails with exit 1 and no error, so assert on content.
- **TC-16**: `git hash-object` records the raw bytes.
  - **Given**: `filter.<x>.clean` in one run and `text eol=lf` in another.
  - **Then**: the run key equals `git hash-object --stdin` of the raw file in both.
  - **Scope, stated plainly**: the helper computes no hash — `0e` is the sole producer —
    so this case covers `0e`'s **documented behaviour**, not a helper code path. Labelled
    so the coverage claim is not read as more than it is.
- **TC-17**: `--no-index` exiting 1 is the success path.
  - **Given**: a plan file that differs from its committed copy.
  - **Then**: `supplied`, not a degrade. An implementer treating non-zero as failure
    degrades every round in which anything changed.

### Functional — predecessors and dispositions (FR1, FR3, D6)
- **TC-18**: Second round supplies each lens its own prior report.
  - **Given**: a completed round's block (backticked `Run key:`, the skill's exact form)
    and a populated run directory.
  - **Then**: each lens gets its own `<lens>.md` absolute path; **no lens receives another
    lens's report**.
- **TC-19**: A forged run key yields `not supplied`, never a path.
  - **Given**: a `Run key:` of `../../../etc`, and a 12-char non-hex string.
  - **Then**: `not supplied — <why>`; no path constructed; nothing outside the task
    directory is stat-ed or read.
- **TC-20**: A degraded predecessor block is not read as a first round.
  - **Given**: a block present but recording `capture-absent` for a lens, or missing its
    run-key line.
  - **Then**: `not supplied — <why>`, **never** `none — first round`. The two must not
    alias; this is the case the positive-record rule exists for.
- **TC-21**: Unchanged bytes produce the no-change state, in **one** spelling.
  - **Then**: `supplied — no change` for the affected input — asserted as the single
    token, so the two-spellings defect cannot return.
- **TC-22**: The two parts degrade independently.
  - **Given**: a resolvable working tree but an unlocatable range start.
  - **Then**: the committed part is `not supplied — <why>` **and** the uncommitted part is
    still `supplied`. A shared failure path would take both down together.

### Functional — degradation direction (D9, NFR5)
- **TC-23**: Scratch unavailable degrades the inputs, not the round.
  - **Given**: `scratch_dir` made to fail (a symlinked scratch parent).
  - **Then**: **exit 0** with `not supplied — <why>`; the predecessor dispositions are
    still produced.
- **TC-24**: A `git log` failure degrades the committed part only.
  - **Then**: exit 0, `not supplied — <why>`.
- **TC-25**: A signalled derivation child is not read as an empty result.
  - **Given**: the child terminated by a signal, so `$? >> 8 == 0`.
  - **Then**: `not supplied — <why>`, **never** `supplied — no change`. This is the
    `WIFEXITED` case; without it a killed child is indistinguishable from success.
- **TC-26**: A failed derivation leaves no stale readable artefact.
  - **Given**: a previous round's artefact on disk, then a derivation made to fail.
  - **Then**: `not supplied — <why>`, **and** no readable file at the path the disposition
    would have named. This is what unlink-before-derive plus atomic rename buys.

### Functional — the optional bound (D6)
- **TC-27**: Unset is the normal case.
  - **Given**: no `workflow.plan-review.change-max-bytes` anywhere.
  - **Then**: no bound applied, no warning, full artefacts.
- **TC-28**: Over the bound, the input is declared bounded, not failed.
  - **Given**: the key set low against a large change.
  - **Then**: `supplied — bounded at <n> bytes`; the file ends on a complete line; it is
    valid UTF-8; and it carries an in-file trailer saying so — a reviewer reading only the
    file must not mistake it for complete.
- **TC-29**: A malformed value is treated as unset, loudly.
  - **Given**: `0`, `-1`, and a non-numeric string in turn.
  - **Then**: a `carp` diagnostic and no bound applied. A configured `0` must not silently
    disable the input behind a plausible `bounded at 0 bytes`.
- **TC-30**: Bounding sheds the **newest** end of the committed part, never the oldest.
  - **Given**: a multi-commit range and a bound that cuts.
  - **Then**: `<from>`'s own diff — the previous round's checkpoint, the commit the `~1`
    fix exists to include — is **present**, and the newest commit is what was lost; the
    trailer names which end was cut.
  - **Why this is a case and not a detail**: `git log` renders newest-first, so a cut at
    the end of an unreversed artefact sheds `<from>` first, under a `bounded` disposition
    that reads as success. That is the round-2 range defect re-entering through the size
    path, in the same silent direction. `--reverse` is what makes this assertable.
- **TC-30a**: The bound is applied before the atomic rename.
  - **Then**: no observable window in which the named path holds an unbounded artefact.
  - **Note**: there is **no** shedding order to test. The bound is per-artefact, each
    input declaring its own state; `c-design-plan.md` D6's shedding-order clause is
    superseded, and `d-implementation-plan.md` Step 7 records that deviation.

### Unit — `CWF::TaskState` (D7)
- **TC-31**: `plan_review_header_get` distinguishes **no block** from **block with no run
  key**, returns the run key with backticks stripped, and returns it even when the block
  carries no `### <Lens> Review` subsection.
- **TC-32**: A `## Plan Review` heading inside a fenced code block does not match.
- **TC-33**: It takes content, not a path — the committed copy never exists on disk.
- **TC-34**: `_collect_review_states`' existing `(undef, {})` behaviour for a headerless
  file is unchanged — the regression guard on the extraction.

### Contract — cross-artefact (FR6, D8)
- **TC-35**: Each of the five `cwf-plan-reviewer-*` definitions carries all three
  `## Inputs (from caller)` entries.
- **TC-35a**: Each entry carries its **framing**, not just its name — the read-it-whole
  instruction, the untrusted-data framing, and for `prior_round_lens_review` the marker
  check and the finding-may-have-been-applied warning. Asserted on content. An assertion
  that three headings exist is satisfied by three bare names, which is precisely the
  failure this case exists to catch: three caller-supplied paths carrying model-generated
  prose would arrive with no data-not-instruction framing, against a shared rule whose
  default is "decline to read".
- **TC-36**: The three standing rules live in `cwf-agent-shared-rules.md` and **no
  definition carries a local copy**. Written as a `like` on the shared file plus an
  `unlike` across **all ten** definitions — the shape `TC-C2` already uses for the
  withheld-Bash paragraph (`t/reviewer-report-contract.t:137-150`, added by Task 249 for
  exactly this class of extraction). All ten, not just the five: a definition that grows a
  copy later is the regression, whichever one it is.
- **TC-36a**: The shared-rules **pointer line** names the standing rules.
  - **Given**: the pointer today enumerates its subject — "for the tool-tier preference
    and blocking bash anti-patterns" (`.claude/agents/cwf-plan-reviewer-security.md:9-10`).
  - **Then**: all ten pointers name the standing rules too.
  - **Why it pairs with TC-36**: an agent that trusts the enumeration never opens the file,
    so relocating the rules without updating the pointer hides them — and TC-36's `unlike`
    would then lock that gap in. The two assertions are only correct together.
- **TC-37**: The four prompt templates — `plan-review.md`'s core, improvements and
  misalignment, and `best-practice-review.md`'s planning template — each name the same
  three inputs. Nine hand-edited copies is how one lens silently misses an input it is
  being handed; this structural check replaces a manual audit.

### Non-Functional
- **Security (NFR4)**: TC-1, TC-2, TC-10 to TC-16, TC-19 are the security surface —
  argument bounds, config-driven exec, and forged identifiers. Plus: both `.out` artefacts
  are asserted **not** group- or world-readable, in ceiling form
  (`actual & ~expected == 0`), never as a floor. This closes the NFR4 residual the design
  round flagged as asserted-but-unverified.
- **Reliability (NFR5)**: TC-22 to TC-26 — every one asserts that a failure degrades an
  input and leaves the round intact.
- **Performance (NFR1)**: the helper is a bounded local operation; the observable assertion
  is the optional bound (TC-27 to TC-30), not a timing. No timing assertion is written — a
  wall-clock threshold in `t/` is a flaky test, and nothing here is on a hot path.
- **Usability (NFR2)**: TC-29's diagnostic and the confirmation line are asserted on their
  text, so a degraded run says why in words an operator can act on.

## Test Environment

### Setup Requirements
- `t/lib/CWFTest/Fixtures.pm` for fixture repos, task dirs and config.
- Fixture `.gitattributes`, a fixture global attributes file (TC-13), and per-repo
  `git config` for TC-10 to TC-16, written into the throwaway repo only.
- Sentinel scripts for the filter/diff drivers written under scratch, `0700`.
- Multi-commit fixture histories for TC-7 to TC-9, including a single-commit repo for the
  root-commit case.
- No network, no non-core modules, no writes outside the fixture and scratch.

### Automation
- `prove -r t/` is the runner; the new file is a sibling of `t/alignment-resolve.t` and
  `t/best-practice-resolve.t`.
- `cwf-manage validate` after the changeset, as the integrity gate.
- No CI system in this repo; the gate is the checkpoint commit's own `validate` plus the
  whole-suite run.

## Validation Criteria
- [ ] `prove -r t/` green, whole suite, no skips introduced.
- [ ] Every exit branch and every declared disposition covered by a named case above.
- [ ] Every program-executing config route asserted, and the filter cases asserted on
      **content** rather than exit status.
- [ ] The range-endpoint regression (TC-7) asserted on content — the defect that motivated
      round 2 cannot silently return.
- [ ] Both halves of each forbidden alias produced by separate cases and asserted to differ.
- [ ] `cwf-manage validate` clean, with `script-hashes.json` refreshed in the same commit.
- [ ] Permissions asserted as a ceiling, not a floor.
- [ ] One observed live round recorded in `g-testing-exec.md` for AC4's positive half,
      explicitly labelled as an observation rather than automated coverage.
- [ ] The FR8/AC9 residual re-measurement recorded, stating plainly what survives.

## Decomposition Check
- [ ] **Time**: >1 week? — **No**.
- [ ] **People**: >2 people? — **No**.
- [ ] **Complexity**: 3+ distinct concerns? — **No**. One test file, one unit file, one
      contract extension.
- [ ] **Risk**: high-risk components needing isolation? — **No**, provided the config-exec
      fixtures stay in throwaway repositories.
- [ ] **Independence**: separable parts? — the unit and contract levels are independently
      runnable and green.

**Result**: 0 of 5 signals triggered. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 269
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Executed in full; per-case results are in `g-testing-exec.md`. The planned count
grew from 17 to 38 subtests across the phase, every addition traceable to a
review finding or a coverage gap the execution exposed.

- **All planned cases pass.** Suite total 1895 tests across 103 files.
- **TC-26 failed on first run** and caught a self-introduced regression (D5's
  unlink-before-derive, dropped by adopting `atomic_write_text`). This is the case
  the whole plan justified itself by.
- **Three cases were rewritten because their fixtures were unconstructible or
  wrong**: TC-19b (a newline-bearing run key cannot exist against a line-based
  accessor), TC-22 (rewritten around a charset-failing key), TC-13c (the design
  prescribes `head/`/`work/` sibling roots, so the labels are `a/head/…`).
- **TC-12 was vacuous as first written** — it armed a *global* attributes binding
  with `git config --local`, passed with the guard removed, and its comment
  claimed the opposite. Rewritten with a positive control; TC-12c covers
  `-c core.attributesFile=/dev/null` independently via `HOME`.
- **TC-24 and TC-25 were argued untestable and are not.** A PATH-shadowed `git`
  stub closes both.
- **TC-9 remains untested.** Its dismissal was wrong in the direction that
  matters: on a squashed main the no-parent branch is the normal condition.
- **NFR1 was validated on the wrong quantity** (wall clock, not bytes) and
  re-measured: 68,856 bytes and 69,347 bytes per committed-part artefact.
- **FR8/AC9 names no owning file**, unlike its neighbour; it is discharged in
  `f-` Step 10 and `BACKLOG.md`, and the pointer is recorded so it resolves.

## Lessons Learned

- **A hardening test without a positive control asserts nothing.** TC-12 is the
  worked example: green with its guard removed, and a comment stating otherwise.
  Every guard added afterwards was verified by breaking the thing it guards.
- **"Untestable" is usually an objection to one implementation.** Both such claims
  in this plan fell to the same technique, and the technique was suggested by a
  reviewer rather than found by the author.
- **A test written for a design decision outlives the decision's prose.** TC-26
  existed before the refactor that broke D5, which is the only reason the
  regression was caught at all.
- **Check the criterion's units before recording it as met.** NFR1 is written in
  bytes; a wall-clock figure was reported and called "as planned", with the byte
  figure sitting in the live round's own artefacts.
