# Cluster code with HDBSCAN to find refactor targets - Testing Execution
**Task**: 258 (discovery)

## Task Reference
- **Task ID**: internal-258
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/258-cluster-code-with-hdbscan-to-find-refactor-targets
- **Template Version**: 2.2
- **Review Anchor**: f4476a55745ea3d43e7be5bf5be68a93fc0a93dd
- **Reviewers launched**: security,best-practice

## Goal
Execute `e-testing-plan.md` and record results. The plan's organising hazard —
"clustering has no single right answer, so a wrong implementation looks like a result" —
governs what counts as a pass here: a guard is only tested when it is *seen to fail*.

## Test Harnesses

Three committed harnesses, so the results are reproducible rather than transcribed:

| Harness | Covers | Result |
|---|---|---|
| `evidence/test-extraction.py` | TC-1…TC-10, TC-21…TC-23, TC-25, TC-27 | 18 checks, 0 failed |
| `evidence/test-guards.py` | TC-11…TC-17, NFR4 seeded violations | 19 checks, 0 failed |
| `evidence/test-sweep.py` | the NFR4 sweep's own negative test | PASS |
| `evidence/cluster.py --self-test` | TC-18…TC-20 (gates every run) | 3 oracles PASS |

`test-guards.py` works on a backup-and-restore of the live run directory rather than a
test hook: `cluster.py` derives its own paths and takes no override, deliberately, and
adding a test-only environment hook to a stage whose contract is "reads nothing from the
environment" would weaken the property in order to test it.

## Results

### Perl extraction fidelity — TC-1 … TC-7

| TC | Assertion | Result |
|---|---|---|
| TC-1 | `sub not_a_real_sub` inside POD is not extracted; the subs either side are | **PASS** |
| TC-2 | heredoc body verbatim, unbalanced `{` inside it does not extend the sub | **PASS** |
| TC-3 | `after_end` past `__END__` is not extracted | **PASS** |
| TC-4 | `[#]` in a regex and `}` in a pattern do not move brace depth (unit spans its real 9 lines) | **PASS** |
| TC-5 | nested anonymous sub emitted, and named in the parent's `contains[]` | **PASS** |
| TC-6 | every unit's text byte-identical to its source span — all 6 fixture units, plus a real repo unit with non-ASCII comments (`.cwf/lib/CWF/Backlog.pm:129`) | **PASS** |
| TC-7 | reconciliation emits count, baseline, residual, band and blind spots | **PASS** — residual **0** in band [-46, 46], **0 of 176 files diverging** |

TC-6 is a byte comparison against the source file, not an inspection.

### Markdown extraction — TC-8 … TC-10

| TC | Assertion | Result |
|---|---|---|
| TC-8 | each headingless file is exactly one whole-file unit | **PASS** — 5 headingless files, each 1 unit |
| TC-9 | a `SKILL.md` with pre-heading content has a `preamble` unit | **PASS** — 21 such preambles |
| TC-10 | per-file line identity holds | **PASS** — 100 files, 0 mismatches, **recomputed independently** rather than trusting the extractor's own claim to have checked it |

### Guards that must fail — TC-11 … TC-17

Every one observed failing. This is the section the plan cares most about.

| TC | Broken input | Observed |
|---|---|---|
| TC-11 | unreadable path in the markdown batch | exit 4, "exited 2" — halts rather than proceeding on empty output |
| TC-12 | 383-dimension response | `RuntimeError: expected 384 dims, got (383,)` |
| TC-12 | non-finite value in an embedding | `RuntimeError: non-finite value in embedding` |
| TC-12 | all-zero embedding | caught by the aggregate norm check — asserted behaviourally, not by grepping the source |
| TC-13 | `units.jsonl` altered after embedding | exit 5, `STALE VECTORS` |
| TC-14 | one id swapped, **count identical** | exit 5, `id set mismatch` — a length check would have passed |
| TC-15 | endpoint `8.8.8.8` | exit 9, refused before any request |
| TC-15 | endpoint `example.com` | exit 9, refuses to resolve a hostname at all |
| TC-16 | output path `/etc/passwd` | exit 9, refused |
| TC-16 | `write_jsonl_atomic` target outside scratch | croaked, no file written |
| TC-17 | write into a directory that cannot take a temp file | croaked, **and the previous file's content was intact** |

TC-17 is the one that matters most and is asserted precisely: not merely that the write
failed, but that the *prior* file survived. A rename firing anyway would publish a
truncated-but-current file that no stage stamp could detect, because a stamp records the
input's identity, not the output's completeness.

**TC-13 failed on first execution and found a real ordering defect.** It exited 1 with a
`json.JSONDecodeError` traceback instead of exit 5 with the `STALE VECTORS` diagnostic:
the stamp verification sat *after* `units.jsonl` was parsed, so a corrupt file crashed
before its identity was ever checked. An identity check that only runs on files intact
enough to parse is not an identity check. Both stamps are now verified over raw bytes
before anything is parsed, and a malformed line inside a stamp-matching file is its own
diagnosed error. Re-run: **PASS**.

### Clustering correctness — TC-18 … TC-22

| TC | Assertion | Result |
|---|---|---|
| TC-18 | planted blobs recovered | **PASS** — 4 of 4, pure, 0 noise |
| TC-19 | pure uniform noise yields **all** `-1` | **PASS** — 0 of 120 points clustered |
| TC-20 | MST merge heights match a brute-force single linkage | **PASS** — 29 edges, `atol=1e-7`, no shared code |
| TC-21 | exact duplicates collapse, members restored | **PASS** — 55 collapsed, 14 clusters carry restored members |
| TC-22 | degeneracy thresholds fixed in advance and evaluated | **PASS** — live run not degenerate (noise 0.567, largest 0.030) |
| TC-22 | **degeneracy forced** so the threshold is seen firing | **PASS** — `min_cluster_size=1200` triggers it, 12-point sweep grid reported |

TC-22 is recorded as two rows deliberately. The live run is not degenerate, so the first
row tests only that the mechanism is present and evaluated. The plan's rule — a guard
never seen to fire is a guard not known to work — applies to it as much as to TC-11…17,
so the condition is forced and the grid observed.

### Report and backlog — TC-23 … TC-27

| TC | Assertion | Result |
|---|---|---|
| TC-23 | every cited candidate `file:line` resolves to the unit named | **PASS** — **159 citations checked, 0 unresolved**; every one, not a sample |
| TC-24 | every excerpt fenced, bounded, marked | **PASS** — see below |
| TC-25 | containment clusters flagged and excluded | **PASS** — mechanism reports its count (0 this run); exclusion asserted directly on a synthetic nested pair, which is flagged and scored 0.0 despite a stability of 500.0 |
| TC-26 | backlog de-duplication and corroboration | **PASS** — 2 new entries added via `add --body-file`, 3 corroborated in `report.md` by title, `backlog-manager validate` clean, no duplicate entry |
| TC-27 | reuse assessment cites D9 plus both run-time outcomes | **PASS** — reachability and endpoint agreement both recorded |

TC-25, like TC-22, is recorded honestly: no containment cluster occurred in this run, so
the live check only proves a counter exists. The exclusion itself is exercised on a
synthetic cluster whose members really are nested.

**TC-24 is where the exec-phase review found a live defect, now fixed and tested.** The
committed report contained an excerpt whose text carried a ```` ```bash ```` block; its
closing fence terminated the outer excerpt fence early, four lines of corpus text landed
outside any fence and outside the marker's reach, and the orphaned fence swallowed the
next cluster's heading and its protective comment. The sweep passed anyway, because its
non-greedy regex stopped at the inner backtick run and found the marker on the captured
first line. TC-24 as originally written was verified *against that same broken parse*, so
it passed while the property failed.

Fixed: fences are opened one backtick longer than the longest run in the body, the sweep
walks fences structurally, and `test-sweep.py` asserts the sweep **fails** on the exact
document shape that shipped. Verified in both directions.

### Non-functional

- **Performance (NFR1)** — target: under 15 minutes. Measured, not asserted:

  | Stage | Wall clock |
  |---|---|
  | `run --extract` (both corpora) | 1.1 s |
  | `embed.py perl` + `embed.py markdown` | 37.6 s |
  | `run --cluster-and-report` | 1.9 s |
  | **total** | **~41 s** |

  Two orders of magnitude inside the target, over 5,664 units and 9,564 embedded
  windows. The no-caching decision costs nothing at this scale.

- **Security (NFR4, AC12)** — the sweep was seeded with six distinct violations and
  **failed on every one**: an absolute repository path, the euid-derived scratch base,
  the dashed scratch form, an unmarked excerpt, a broken fence, and an untracked path in
  the inventory. It then passed the artefact as published. The dashed form is the case
  that matters: `cwf-home-<user>-repo-…` contains no `/home/` substring and would sail
  through the obvious grep while carrying both the username and the euid.

- **Reliability (NFR5)** — TC-11…TC-17, all observed failing. See above.

- **Usability (NFR2)** — `report.md` opens with "How to read this", which states the
  unit of extraction per corpus, the ranking formula, and both exclusion rules with
  their reasons, before any result. The top candidate is `#### 1.` under
  "Top candidates — perl" with its members listed as clickable `file:line`. TC-23
  confirms all 159 such citations resolve.

- **Regression** — `prove -r t/`: **Files=90, Tests=1504, Result: PASS**, 72 wallclock
  seconds. This task adds nothing to `t/`, and nothing there changed.

- **`cwf-manage validate`** — `[CWF] validate: OK`.

### Endpoint availability

Not exercised as a blocked path: all six endpoints were live for every run, with a worst
pairwise agreement of 1.00000000. The *unavailable* verdict path (exit 7, verdict
recorded in `endpoints.json`) is therefore **not observed firing** — the machine's
services were up throughout. Recorded as untested rather than passed.

## Coverage against the plan's own targets

- **100% of the named hard constructs (TC-1…TC-5) carry an assertion** — met, in
  `test-extraction.py`, against a committed fixture.
- **100% of the guards that are supposed to fail (TC-11…TC-17) observed failing** — met,
  in `test-guards.py`, 11 distinct broken inputs.
- **Every acceptance criterion AC1–AC12 maps to an executed case** — met:
  AC1→TC-6, AC2→TC-7, AC3→TC-8/TC-10, AC4→TC-18…TC-22, AC5→TC-12, AC6→TC-23/TC-24,
  AC7→TC-27, AC8→TC-13, AC9→TC-26, AC10→TC-23, AC11→NFR1 timings, AC12→TC-15/TC-16/NFR4.

## Test Failures

Two in the pipeline, both found by the tests and both fixed in this phase — plus a
third class, found by this phase's own review, in which **the harnesses themselves were
the defect** (see the Changeset Review below):

1. **TC-13 — the stamp check ran after the parse** (described above). A corrupt
   `units.jsonl` produced a traceback and exit 1 instead of the `STALE VECTORS`
   diagnostic and exit 5. Fixed by verifying both stamps over raw bytes before anything
   is parsed. This defect survived five reviewers; the test found it.
2. **TC-24 — the fence containment defect**, found by the exec-phase review rather than
   by the test, because the test was verified against the same broken parse the defect
   exploited. Fixed, and the sweep now has its own negative test.

No failure was left outstanding, and none was reclassified as acceptable.

## Changeset Review — testing-exec

Changeset: 6 files, 1,107 lines (0 production), anchor `f4476a5`, includes uncommitted,
1 excluded. `changeset-context: present`. This phase runs the two-reviewer MAP by
design — the review anchor's denominator is per-phase, and the two-lens set is the
correct one here.

Both reviewers returned `findings`, and both found the same thing independently: **the
test harnesses were held to a lower standard than the code they test.** Every finding
was verified and fixed in this phase.

### Security Review

**State**: findings

Summary: the NFR4 harness routes the exact leak triple through an unswept channel — the
seeded-violation suite printed the strings NFR4 exists to keep out.

Report: `<scratch>/security-review-output-testing-exec.out`

**Finding 1 is the one worth reading twice.** `report.sweep` interpolated the offending
needle into its own stderr diagnostic, so running the guard suite printed the absolute
repository root, the euid-derived scratch base, the dashed `cwf-home-<user>-repo-…`
form and the username to the console — the console whose output an operator transcribes
into *this file*, which is committed and which nothing sweeps. The check that exists to
keep those strings out of committed text was the thing emitting them. CWF already has
the rule (name the field and the class, never echo the line), and it now applies here:
a violation reports the class and the needle's length, never its value. The seeded calls
also capture stderr, belt to that brace.

Findings 2–6 fixed: `tc13_tc14`'s module docstring claimed an isolation property the
file did not have, so the docstring now describes the backup-and-restore the code
actually performs, the backup lives beside the run directory rather than in a temp dir
this process deletes on exit, restoration is a directory *rename* rather than
rmtree-then-copy, and SIGINT/SIGTERM are handled; the re-stamp write goes through
`common.atomic_write` like every other write in the pipeline; both harnesses call
`common.assert_private_dir` on the scratch chain they create (`os.makedirs(mode=…)` is
ignored entirely when the directory already exists, which is exactly the pre-created
predictable path `common.py` names as the threat); the generated Perl takes its paths
from `@ARGV` instead of interpolating filesystem paths into single-quoted source, where
one quote or backslash would have been code injection; and TC-12's zero-vector check is
now behavioural rather than a substring grep — a grep is satisfied by `np.zeros_like`,
`[0.0] * DIM` or an assignment, and the property matters *because* it degrades quietly,
a zero vector being finite, 384-dimensional, and indistinguishable from noise.

### Best-Practice Review

**State**: findings

Summary: the generated Perl programs have no `use strict; use warnings;`, and
`eval { … }; exit($@ ? 0 : 1)` asserts that something died rather than that the guard
fired.

Report: `<scratch>/best-practice-review-output-testing-exec.out`

Finding 2 is the sharpest: TC-16's evidence was one bit weaker than its claim. A
permission error, an encoding failure or a mistyped path all produced the same PASS,
and the harness was internally inconsistent about it — the Python-side guards already
discriminated on the actual message (`"STALE" in r.stderr`, `"id set mismatch"`, a
type-checked `RuntimeError`) while only the Perl half accepted a bare exit code. The
generated scripts now carry `use strict; use warnings;`, check the eval's return value
rather than testing `$@` for truth, and **match the expected message**, exiting 2 on a
wrong failure so it cannot read as a pass. TC-17 keeps a permissive matcher, correctly:
its real assertion is that the prior file survived, which no unrelated failure can fake.

Findings 3 and 4 fixed with the security reviewer's 2 and 3: the contradicting
docstring, the unguarded `labels.json` mutation in TC-22b (now in a `finally` — without
it a failed forced run would leave a deliberately degenerate clustering as the live
result that `report.py` renders into the committed report), the dead `copy_run_dir`
helper deleted, the unused `tmp` parameter removed, and both leaked scratch directories
cleaned up.

### Re-verification after the fixes

`test-sweep.py` PASS · `test-guards.py` 19 checks, 0 failed · `test-extraction.py`
18 checks, 0 failed · `run --cluster-and-report` clean with the sweep passing before
and after the write · `cwf-manage validate: OK`.

## Deferral Check
- [x] TC-1 … TC-27 executed, each recorded pass / fail / blocked with evidence
- [x] Every guard test (TC-11…TC-17) observed to actually fail the run
- [x] `cluster.py --self-test` passes, and its result is printed in `report.md`
- [x] Both system runs complete; per-stage unit accounting present and conserved
- [x] AC1–AC12 each mapped to an executed test case
- [x] `prove -r t/` passes unchanged
- [x] `cwf-manage validate` clean

One item is **recorded as untested rather than passed**: the endpoint-*unavailable*
verdict path, because the services were running for every run in this phase.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
The harnesses were initially held to a lower standard than the code they test — both
reviewers found that class independently. The sharpest instance: `report.sweep`
interpolated the offending needle into its own stderr, so running the seeded-violation
suite printed the absolute repo root, the euid scratch base, the dashed scratch form and
the username to a console an operator transcribes into a committed workflow file that
nothing sweeps. **A detector must never quote its needle** — name the class, never the
value.

TC-13's failure gave the ordering rule: an identity check that only runs on files intact
enough to parse is not an identity check. Both stamps are now verified over raw bytes
before anything is parsed.

Recording two cases as untested rather than stretching them to passes leaves an accurate
statement of what this run actually demonstrates. A suite that reports 100% by counting
cases it could not exercise is worth less than one that says so.
