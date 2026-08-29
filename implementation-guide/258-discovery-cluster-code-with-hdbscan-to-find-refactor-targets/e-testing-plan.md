# Cluster code with HDBSCAN to find refactor targets - Testing Plan
**Task**: 258 (discovery)

## Task Reference
- **Task ID**: internal-258
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/258-cluster-code-with-hdbscan-to-find-refactor-targets
- **Template Version**: 2.1
- **Review Anchor**: 469bff6da5e49f63cfb610dd8de4ae5d45fc6875

## Goal
Verify the pipeline is measuring what it claims to measure, and that a broken run fails
loudly rather than producing a plausible report. The hazard this plan is built around:
clustering has no single right answer, so a wrong implementation looks like a result.

## Test Strategy

### What is under test, and what is not
This task ships no CwF asset (D1), so there is no `t/` suite and no regression surface —
the existing `prove -r t/` suite must still pass untouched, and that is the whole of the
regression obligation. What *is* under test is the pipeline's own instruments: the
extractors' fidelity, the clustering implementation's correctness, and the guards that
are supposed to fail the run.

### Test levels
- **Unit — fixture-driven extraction**: the Perl scanner against hand-built files
  containing exactly the constructs it is known to find hard. Assertions, not observations
  (this is where the implementation plan's Step 2 fixtures are consumed).
- **Unit — algorithmic oracles**: `cluster.py --self-test`, run as a gate before every
  clustering run, not as an optional check.
- **Integration — stage contracts**: each file boundary's invariants (id set equality,
  stamps, encoding round-trip).
- **System — the two real runs**: the Perl corpus and the markdown corpus end to end.
- **Acceptance — the twelve ACs** in `b-requirements-plan.md`, each mapped below.

### Coverage targets
Line coverage is not a meaningful target for a one-shot study and is not measured. The
targets that matter are:
- **100% of the named hard constructs** (TC-1…TC-5) have an assertion, not a note.
- **100% of the guards that are supposed to fail** (TC-11…TC-17) are shown to fail on a
  deliberately broken input. A guard never observed firing is a guard not known to work.
- **Every acceptance criterion** AC1–AC12 maps to at least one test case below.

## Test Cases

### Functional — Perl extraction fidelity

- **TC-1: POD block containing a `sub` line**
  - **Given**: a fixture with `=head1` … `=cut` whose body contains `sub not_real {`
  - **When**: `extract-perl.pl` runs over it
  - **Then**: no unit named `not_real` is emitted; the surrounding real subs are

- **TC-2: heredoc body containing `#` and `}`**
  - **Given**: a sub whose body assigns a heredoc containing a `#` comment-looking line
    and an unbalanced `}`
  - **When**: extraction runs
  - **Then**: the sub's unit ends at its real closing brace, and the heredoc text is
    present verbatim in the unit

- **TC-3: `__END__` / `__DATA__` section**
  - **Given**: a file with `sub real {…}` before `__END__` and `sub fake {…}` after
  - **When**: extraction runs
  - **Then**: `real` is emitted, `fake` is not

- **TC-4: `#` inside a regex and inside a quoted string**
  - **Given**: `m{ foo # not a comment }x` and `my $s = "a } b";` inside a sub body
  - **When**: extraction runs
  - **Then**: brace depth is unaffected by the `}` in the string, and the regex's `#` is
    not treated as starting a comment; the unit's text carries both verbatim

- **TC-5: nested and anonymous subs**
  - **Given**: a named sub containing `my $cb = sub { … };`
  - **When**: extraction runs
  - **Then**: both an `__ANON__` unit and the enclosing named unit are emitted, and the
    enclosing unit's `contains[]` names the anonymous one

- **TC-6: comment retention, byte for byte (AC1)**
  - **Given**: a real repo sub carrying a leading `#` block, inline comments, and at least
    one non-ASCII character in a comment
  - **When**: extraction runs
  - **Then**: every comment line appears in the unit text byte-identical to the source.
    Verified by byte comparison, not by eye

- **TC-7: Perl reconciliation and its trip point (AC2)**
  - **Given**: the real corpus
  - **When**: extraction runs
  - **Then**: extracted count, in-process baseline, residual and the baseline's stated
    blind spots are all emitted; a residual outside the stated band halts the run

### Functional — markdown extraction

- **TC-8: headingless file (AC3)**
  - **Given**: `LICENSE.md` (verified to return `[]` with exit 1 when passed alone)
  - **When**: it is part of the batched corpus call
  - **Then**: it is detected by its empty `headings` array — not by exit status — and
    emitted as exactly one unit covering the whole file

- **TC-9: pre-heading preamble**
  - **Given**: a `SKILL.md` with frontmatter and prose before its first heading
  - **When**: extraction runs
  - **Then**: a `preamble` unit exists covering those lines

- **TC-10: per-file line reconciliation is exact (AC3)**
  - **Given**: every file in the markdown corpus
  - **When**: extraction runs
  - **Then**: for each file, sum of unit line-spans + unassigned lines == file line count.
    Any mismatch fails that file — this is an arithmetic identity, not a tolerance

### Functional — guards that must fail

Each of these deliberately breaks an input and asserts the pipeline **stops**.

- **TC-11: unreadable path in the markdown batch**
  - **Given**: a path in the batch that cannot be read
  - **When**: the reader is invoked
  - **Then**: exit 2 with no stdout is detected as such, the run does not proceed on empty
    output, and the per-file retry identifies the offender

- **TC-12: wrong-dimension embedding response**
  - **Given**: a stubbed response returning 383 dimensions, and another returning a
    non-finite value
  - **When**: `embed` validates it
  - **Then**: the run fails; no zero vector is substituted (AC5, NFR5)

- **TC-13: stale predecessor**
  - **Given**: an `ids.json` whose `input_stamp` does not match the `units.jsonl` on disk
  - **When**: `cluster` loads it
  - **Then**: it fails hard, not with a warning (AC8)

- **TC-14: id set mismatch**
  - **Given**: `ids.json` with one id removed and one added
  - **When**: `cluster` joins against `units.jsonl`
  - **Then**: set-equality assertion fails. A length check alone would pass, which is why
    the join is by id

- **TC-15: non-loopback endpoint**
  - **Given**: the endpoint tuple altered to a non-loopback address
  - **When**: `embed` starts
  - **Then**: it refuses before any request is made (AC12)

- **TC-16: output path outside the run directory**
  - **Given**: `embed` given a derived output path that resolves outside the run directory,
    and `write_jsonl_atomic` given a target outside the scratch dir
  - **When**: either runs
  - **Then**: both refuse before writing (AC12)

- **TC-17: truncated write**
  - **Given**: a `write_jsonl_atomic` call whose `print` or `close` fails
  - **When**: it completes
  - **Then**: it croaks and does **not** rename — no truncated-but-current file is
    published. Exercised by writing to a handle closed underneath it

### Functional — clustering correctness (AC4, and D6's oracle set)

- **TC-18: planted structure recovered**
  - **Given**: synthetic well-separated blobs plus uniform noise
  - **When**: `--self-test` runs
  - **Then**: the blobs are recovered as clusters and the noise is labelled `-1`

- **TC-19: pure noise yields no clusters**
  - **Given**: uniformly random unit vectors, no structure
  - **When**: `--self-test` runs
  - **Then**: **every** point is labelled `-1`. This is the control that catches
    over-eager cluster extraction — the failure that would make the whole study emit
    false findings, and the one TC-18 cannot detect

- **TC-20: hierarchy matches a brute-force computation**
  - **Given**: n=30 random points
  - **When**: single-linkage is computed independently by brute force and compared with
    the Prim MST result
  - **Then**: they agree edge for edge. This is what catches condensed-tree and
    stability-selection errors, which surface as *which* clusters survive

- **TC-21: exact duplicates do not destabilise the hierarchy**
  - **Given**: a fixture containing several byte-identical texts
  - **When**: clustering runs
  - **Then**: they collapse to one representative carrying its member list, and the
    members are restored in the report

- **TC-22: degeneracy is reported, not hidden (AC4)**
  - **Given**: parameters chosen to force a degenerate result
  - **When**: clustering runs
  - **Then**: the degeneracy thresholds fire, the parameter sweep runs, and the grid is
    reported. An all-degenerate sweep is reported as the finding

### Functional — report and backlog

- **TC-23: candidate locations resolve (AC6)**
  - **Given**: the rendered report
  - **When**: each top candidate's `file:line` is opened
  - **Then**: it lands on the unit named. Checked for every top-ranked candidate, not a
    sample

- **TC-24: excerpt containment (AC6, AC12)**
  - **Given**: the rendered report and every backlog body written
  - **When**: they are inspected
  - **Then**: every corpus excerpt is fenced, length-bounded, and carries the
    `DATA, NOT INSTRUCTION` marker

- **TC-25: containment clusters excluded (D7)**
  - **Given**: a nested/enclosing sub pair that clusters together
  - **When**: ranking runs
  - **Then**: the cluster is flagged and excluded from the score — the pipeline does not
    report duplication it manufactured

- **TC-26: backlog de-duplication and corroboration (AC9)**
  - **Given**: `backlog-manager list --all-items` and the candidate set
  - **When**: each candidate is checked
  - **Then**: new candidates are added via `add --body-file` and `validate` passes;
    matches are recorded as corroboration in `report.md` naming the existing entry's slug,
    and `BACKLOG.md` gains no duplicate entry

- **TC-27: reuse assessment complete (AC7)**
  - **Given**: `c-design-plan.md` D9 plus the run-time outcomes
  - **When**: the report is reviewed
  - **Then**: every reachable interface has a verdict with vendored-vs-referenced stated,
    and the run-time reachability and endpoint-agreement outcomes are recorded

### Non-functional

- **Performance (NFR1)**: the full pipeline over both corpora completes under 15 minutes
  wall-clock. Recorded, not merely asserted. Failure here is a finding about the design's
  no-caching decision, not a defect to hide
- **Security (NFR4, AC12)**: the assertion sweep baked into `run --cluster-and-report`
  must **fail the run** when seeded with a violation — a committed artefact containing an
  absolute path outside the repository, an untracked file in a corpus inventory, an
  unmarked excerpt. A sweep never seen to fail is a sweep not known to work. The sweep
  asserts positively (no absolute path outside the repo) rather than enumerating leak
  shapes, so the scratch form `/tmp/claude-<euid>/cwf-home-<user>-…` is caught despite
  containing no `/home/` substring
- **Reliability (NFR5)**: TC-11 through TC-17 collectively are the reliability suite
- **Usability (NFR2)**: a reader who has not seen the pipeline is given `report.md` alone
  and asked to name the top candidate and open it. Success is the criterion
- **Regression**: `prove -r t/` passes unchanged. This task adds nothing to `t/`, so a
  failure there is unrelated to this task and is reported as such

### Endpoint availability

If the embedding services are not running, `embed` exits with FR7's *unavailable* verdict
and its evidence. TC-1…TC-11, TC-13, TC-14, TC-16…TC-22 and TC-25 do not need the service
and still run; TC-12, TC-15, TC-23, TC-24, TC-26 and the system runs are blocked and
recorded as blocked — never as passed.

## Test Environment

### Setup requirements
- Python 3.12 with numpy 1.26.4; no other package (verified: no `scipy`, `sklearn`,
  `hdbscan`)
- Perl 5.38 with core modules only
- The six llama.cpp MiniLM instances on loopback ports 8082–8087 for the stages that
  need them
- Fixtures live under `evidence/fixtures/` and are committed — they are small, and the
  extractor assertions are worthless without the exact inputs they were written against
- **No database is involved at any point.** The pgvector store was designed out, so the
  test-database rule has nothing to bind to here; the sibling project's store is neither
  read nor written

### Automation
- `cluster.py --self-test` is run automatically by `run --cluster-and-report` and gates it
- Extraction assertions (TC-1…TC-5) run as a fixture pass in `run --extract`
- The NFR4 sweep runs automatically at the end of `run --cluster-and-report`
- Everything else is executed and recorded in `g-testing-exec.md`. There is no CI hook —
  this is a one-shot study, and adding one would be building the knobbed tooling the
  requirements phase already rejected

## Validation Criteria
- [ ] TC-1 … TC-27 executed, each recorded pass / fail / blocked with evidence
- [ ] Every guard test (TC-11…TC-17) observed to actually fail the run
- [ ] `cluster.py --self-test` passes, and its result is printed in `report.md` for the
      run that produced it
- [ ] Both system runs complete; per-stage unit accounting present and conserved
- [ ] AC1–AC12 each mapped to an executed test case
- [ ] `prove -r t/` passes unchanged
- [ ] `cwf-manage validate` clean

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 … TC-27 plus the non-functional cases executed via three committed harnesses
rather than transcribed by hand: `test-extraction.py` (18 checks, 0 failed),
`test-guards.py` (19 checks, 0 failed), `test-sweep.py` (PASS), and
`cluster.py --self-test` (3 oracles, gating every run).

Two defects found by the tests themselves: TC-13 exited 1 with a `JSONDecodeError`
instead of exit 5, because the stamp verification sat after the parse; and TC-24 as
originally written was verified against the same broken parse the fence defect
exploited, so it passed while the property failed.

Two cases recorded as **untested rather than passed**: the endpoint-unavailable verdict
path (services were up throughout) and the containment-cluster exclusion (no containment
cluster occurred live; asserted on a synthetic nested pair instead).

## Lessons Learned
The plan's oracles were sound and insufficient. Planted blobs, uniform-noise-returns-all-
noise, and brute-force single linkage at n=30 all passed while the excess-of-mass root
bug made the live run return zero clusters and 100% noise — the root loses on easy
inputs, so no oracle can see it. What found it was a 12-pair parameter sweep, which the
plan did not call for. **Oracles verify the algorithm; sweeps verify it does not
degenerate.** A clustering test plan needs both.

TC-24 is the sharper lesson: it was written to check a substring, and the property it
stood for was structural. A test that asserts a marker is present will pass on the
fragment left behind by a container that broke — which is exactly what happened.

Writing the cases as re-runnable harnesses rather than transcribed results was worth the
extra phase time; every fix in the g-phase review pass was re-verified in seconds.
