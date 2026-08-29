# Cluster code with HDBSCAN to find refactor targets - Implementation Execution
**Task**: 258 (discovery)

## Task Reference
- **Task ID**: internal-258
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/258-cluster-code-with-hdbscan-to-find-refactor-targets
- **Template Version**: 2.1
- **Review Anchor**: 469bff6da5e49f63cfb610dd8de4ae5d45fc6875
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

All eight files created under `evidence/`, nothing under `.cwf/`, `.claude/` or `t/`,
so no hash-manifest or permission registration was incurred (D1 holds).

## Actual Results

### Step 1: Scaffolding and shared module
- **Planned**: `Corpus.pm` with tracked-file enumeration, UTF-8 handle factory, checked
  atomic JSONL writer, `path:line:name` id, stage stamp; scratch via
  `CWF::Common::scratch_dir(258)`.
- **Actual**: Done as planned. `write_jsonl_atomic` checks every `print`, the `close`
  and the `rename`, unlinking the temp file on any failure. `stage_stamp` is the one
  definition of the format (sha256 over raw bytes) and the Python stages compute the
  identical thing over the same bytes. `run_capture` decodes exit status with
  `POSIX::WIFEXITED`/`WEXITSTATUS` and distinguishes death-by-signal from a failed exec;
  the forked child uses `POSIX::_exit`, never `exit()`, so an inherited `File::Temp`
  END block cannot rmtree the parent's tempdir.
- **Deviations**: none.

### Step 2: Perl extraction
- **Planned**: hand-rolled stateful scanner; reconciliation against an in-process
  baseline with a trip point; fixtures for the five hard constructs.
- **Actual**: 176 files, 54,064 lines, **2,100 units (933 named + 1,167 anonymous)**.
  The five hard constructs are handled correctly against
  `evidence/fixtures/hard-constructs.pl`: POD bodies, heredoc bodies and everything past
  `__END__` contribute nothing (decoy `sub` declarations in all three are not
  extracted), a `#` inside a regex character class does not start a comment, and the
  nested anonymous sub is recorded in the outer sub's `contains[]`.

  **The reconciliation earned its keep.** It fired four times, and each failure was a
  real defect that had silently deleted a contiguous tail of a file:

  | Construct | Mis-read as | Effect |
  |---|---|---|
  | `$q = 1` | `q` with delimiter `=` | rest of file blanked |
  | `!/^\s*$/` | `s` with delimiter `*` | rest of file blanked |
  | `qr{...}m,` | `}` then a fresh `m` delimited by `,` | rest of file blanked |
  | `$sub eq 'seed'` | a sub named `eq` | spurious unit |

  This is exactly the failure mode D3 predicted for a hand-rolled scanner over PPI:
  silent, and shaped like a file simply ending early. After the fixes the residual is
  **0** — 933 named units against a 933-sub baseline — with **zero files diverging** out
  of 176.
- **Deviations**: two, both recorded in the file.
  1. The trip point compares **named** units to the baseline, not total units. The
     baseline counts `\A\s*sub\s+[A-Za-z_]` lines and is structurally incapable of
     seeing the 1,167 `subtest ... => sub {` anonymous units, so gating the total
     against it was not a reconciliation at all. Anonymous units are reported beside
     the residual, not gated by it.
  2. A `--dump-mask` debug mode was added. Not in the plan, but the masker's failure
     mode is invisible by construction and this was the difference between diagnosing
     it in minutes and bisecting the corpus by hand.

### Step 3: Markdown extraction
- **Planned**: batched `cwf-markdown-reader sections --json --`, multi-file shape,
  headings-empty (not exit 1) for a headingless file, fail-closed on exit 2, per-file
  exact line reconciliation.
- **Actual**: 100 files, 27,474 lines, **3,531 units (3,495 sections + 36 preambles)**,
  **5 headingless files** — matching the robustness reviewer's prediction exactly. The
  per-file identity holds for all 100 files.
- **Deviations**: one, recorded in the file. D4 says a section ends at "the next
  same-or-higher-level heading", which nests a parent around its children and counts
  the child's lines twice. That is incompatible with D4's **own** reconciliation, which
  is an exact identity, and it would make every parent/child pair a containment cluster
  in D7. Sections therefore end at the next heading of **any** level: a flat partition,
  under which the identity is exact arithmetic and any mismatch is a bug rather than
  variance.

### Step 4: Embedding (unsandboxed stage)
- **Planned**: literal loopback endpoints, no path arguments, no environment reads,
  reachability probe, endpoint-agreement probe, `/tokenize`, 246/150/48 windowing,
  384-dim validation, length-weighted mean, `vectors.npy` + `ids.json` + `tokens.jsonl`.
- **Actual**: Done as planned. **The sandbox premise was verified directly rather than
  assumed**: `curl http://127.0.0.1:8082/health` exits 7 (connection refused) under the
  Bash tool's sandbox and returns HTTP 200 unsandboxed. All six endpoints were live and
  the agreement probe returned a worst pairwise cosine of **1.00000000** — the six
  instances are serving an identical model and pooling mode.

  | | Perl | Markdown |
  |---|---|---|
  | units | 2,100 | 3,531 |
  | windows embedded | 4,081 | 5,418 |
  | over-length units | 935 | 738 |
  | wall clock | 8.6 s | 12.1 s |

  Well inside NFR1's 15-minute target. Window texts come back through `/detokenize`, so
  the model sees exactly the tokens the window names; under-length units are embedded
  as their original text, avoiding a round trip for the majority.
- **Deviations**: none. `embed.py` takes a corpus selector (`perl`|`markdown`), which is
  not a path — the security constraint is that it accepts no *path* arguments, and it
  does not.

### Step 5: Clustering
- **Planned**: stamp verification, id set equality, exact-duplicate collapse, cosine →
  core distance → mutual reachability → Prim MST → single linkage → condensed tree →
  EOM selection, three oracles, degeneracy check with a fixed sweep grid.
- **Actual**: All three oracles pass and gate every run. Results:

  | | Perl | Markdown |
  |---|---|---|
  | units → representatives | 2,100 → 2,045 | 3,531 → 2,822 |
  | exact duplicates collapsed | 55 | 709 |
  | clusters | 153 | 116 |
  | noise | 56.4% | 73.6% |
  | degenerate? | no | no |

  **One real bug, found by the degeneracy sweep rather than by the oracles.** The first
  full run returned **0 clusters and 100% noise** on the Perl corpus, and the sweep grid
  showed clusters at exactly one of twelve parameter pairs — the shape of a bug, not a
  property of the data. Cause: the **root** node was included in excess-of-mass
  selection. The root cluster is the whole dataset, so its excess of mass beats almost
  any partition of itself; it won, deselected every child, and was then discarded at the
  end, leaving nothing. The root is now excluded from the selection loop rather than
  merely dropped afterwards.

  Worth recording that the three oracles did **not** catch this: the planted-blob oracle
  passes because at n=100 with four tight blobs the root loses. A correctness gate that
  passes on easy inputs is not proof of correctness on the real one, and the degeneracy
  threshold — a *plausibility* check on the output, not a correctness check — is what
  actually caught it.
- **Deviations**: none.

### Step 6: Ranking and report
- **Planned**: `stability × log(1 + distinct_files)`, containment clusters flagged and
  excluded, shingle cross-check, full report with fenced `DATA, NOT INSTRUCTION`
  excerpts, FR7 reuse carried by reference to D9.
- **Actual**: Done as planned, plus one exclusion (below). The shingle cross-check earns
  its place: several clusters have mean cosine ~0.79 against a Jaccard of ~0.10, and the
  report marks those as resting on the embedding alone — that is what an embedding is
  *for*, but it is a different kind of claim and the report says so rather than
  presenting both as equivalent.
- **Deviations**: one. The plan makes containment the only exclusion. The first full run
  ranked a cluster of **eleven one-line anonymous subs above a nine-file duplicated
  `_slurp` by a factor of five**, because stability is a sum of `1/distance` and grows
  without bound as members approach identity. That is a defect in the ranking, not a
  finding about the code. Clusters whose median member is under 3 lines are now excluded
  on the same mechanism as containment — flagged, scored zero, and **counted in the
  report** (10 Perl, 36 markdown) rather than silently dropped.

### Step 7: Run, check, record
- **Planned**: three-invocation procedure, self-test gate, NFR4 sweep baked into `run`,
  manual backlog de-duplication, new findings via `backlog-manager add --body-file`,
  corroborations recorded in `report.md` by name.
- **Actual**: All done. The NFR4 sweep passes (24 fenced excerpts, all marked) and is a
  failing assertion inside `run`, not a checklist item.

  **The sweep also caught a real defect in itself.** Its first run flagged `CHANGELOG.md`
  and `BACKLOG.md` as untracked. Both are tracked — `git ls-files` reports paths relative
  to the *current* directory, and the sweep ran with cwd = `evidence/`. The same
  anchoring bug had already produced a silently **empty corpus** in both extractors when
  `run` invoked them from `evidence/`; both now chdir to the repository root first. A
  path-relative helper that returns nothing and exits 0 is the quietest failure in this
  whole pipeline.

  **Backlog outcome.** One new entry added: *Versioned command-helpers duplicate their
  Core module: template-copier and status-aggregator both carry three implementations*
  (~1,800 lines carrying two logical helpers). Three entries corroborated and recorded
  in `report.md` by title rather than appended to `BACKLOG.md`, per the plan's stated
  reasoning. `backlog-manager validate` passes.
- **Deviations**: none.

## What the run actually found

The headline Perl result is **test-helper duplication across the suite**: `run` in 7
files, `_slurp` in 9, `_violation` in 8, `git_in` in 6, `slurp` in 5, `write_md` in 4,
`write_tmp` in 3 — seven distinct helpers, each independently reimplemented. Two
existing backlog entries already name this problem, but both scope it to a single test
file or a single fixture. The finding is not new; its **extent** is.

The second is production duplication: the versioned command-helper families each carry a
full implementation per version *alongside* a Core module.

The markdown run's top clusters are shared `Context` / `Workflow` / `Scope & Boundaries`
sections across 11–19 skill files. These were considered and **not** recorded: those
files are generated from a common template and are meant to share that structure. A
boundary is not a defect.

## Blockers Encountered

None. Five defects were found and fixed during execution (three scanner mis-reads, the
EOM root inclusion, and the cwd-anchoring bug in three places); all are recorded above
with their evidence.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed, except the two deviations
      recorded above (markdown flat partition; triviality exclusion), each stated in the
      source file that implements it
- [x] No planned work deferred without user approval
- [x] If work deferred: n/a

## Changeset Review — implementation-exec

Changeset: 15 files, 3,917 lines (37 production), anchor `469bff6`, includes
uncommitted, 2 excluded. `changeset-context: present`.

All five reviewers returned `findings`, and the findings were good — five of them
identified defects that the pipeline's own gates had passed. **Every finding below was
verified and fixed in this phase**; none is deferred.

### Security Review

**State**: findings

Summary: corpus text containing a bare code fence escapes the report's
data-not-instruction containment — live instance in the committed `report.md`, and the
leak sweep's own regex cannot detect it.

Report: `<scratch>/security-review-output-implementation-exec.out`

**Finding 1 was the serious one and it was reproduced exactly as described.** The
excerpt of `.claude/skills/cwf-new-subtask/SKILL.md:98` contains a ```` ```bash ````
block; its closing fence terminated the *outer* excerpt fence early, put four lines of
corpus text outside any fence and outside the marker's reach, and left an orphaned
fence that opened a block swallowing the next cluster's heading **and its protective
HTML comment**. So cluster 10 lost its marker too. The sweep passed anyway, because
`re.findall(r"```text\n(.*?)```", …)` is non-greedy: it stopped at the inner backtick
run and found the marker on the captured first line every time. A substring check
standing in for a structural property cannot see a container that broke — and this is
the control for the instruction boundary, the boundary with no other control.

Fixed: `fence_for()` opens with one more backtick than the longest run in the body
(CommonMark permits N≥3), `walk_fences()` replaces the regex with a structural walk that
reports both a too-short fence and an unterminated one, and `test-sweep.py` asserts the
sweep **fails** on the exact shape that shipped. Verified: the regenerated excerpt now
carries a four-backtick fence containing the nested block.

Findings 2–6 all fixed: AC12's endpoint and output-path guards are now enforced
assertions in `embed.py` rather than properties of the source text (`assert_loopback`,
`assert_inside`) and redirects are refused outright; `report.py` sweeps the rendered
string and refuses to write on failure, instead of publishing and then judging; the
sweep's username comes from `pwd.getpwuid` with `$USER`/`$HOME` checked as corroborating
sources and *disagreement between them treated as a violation*; `run` creates the
scratch leaf `0700` and every stage asserts owner-and-mode on it before reading; and the
symlink test now precedes the suffix match in `extract-perl.pl` and exists at all in
`extract-markdown.pl`.

### Best-Practice Review

**State**: findings

Summary: a committed report excerpt whose text contains a code fence breaks out of its
DATA-NOT-INSTRUCTION container and the leak sweep still reports green; plus hand-rolled
`@ARGV` parsing where core `Getopt::Long` is the standard.

Report: `<scratch>/best-practice-review-output-implementation-exec.out`

Independent confirmation of the security reviewer's finding 1, from a different source
and with the additional observation that a closing fence carries no info string, so the
desynchronisation propagates past the next excerpt. All eight applied: `Getopt::Long`
with `--opt=value`, `--help` and proper missing-value diagnostics in both extractors;
POD on `Corpus.pm`'s seven-function interface; named captures in the heredoc scanner
(`$ID` is an interpolated `qr//`, so positional captures could silently renumber in the
one file whose failure mode is documented as invisible) and `$&` eliminated;
`slurp_lines`'s comment corrected — it described a return value the sub does not return
and that both callers recompute; braced `print {*STDERR}` throughout; `_scan_body`'s
dead second return value replaced with a bare `return`; and `use re '/xmsa'`, since this
is a tokeniser for ASCII source grammar and `$ID` already carried `/a` while everything
around it did not.

### Improvements Review

**State**: findings

Summary: the pipeline hand-rolls an atomic writer and a file-sha256 that `.cwf/lib`
already exports and tests, and carries four copies of one scratch-path formula plus two
of one hash function.

Report: `<scratch>/improvements-review-output-implementation-exec.out`

The sharpest observation in any of the five: **`report.md` ranks `atomic_write_text` as
Perl duplication cluster #12, and the pipeline was adding a fourth member to the very
cluster it was reporting.** The comment justifying the hand-rolled writer cited the
unchecked-`close` hazard — which is exactly what the shared helper already checks, so
the stated reason did not hold. Fixed: `write_jsonl_atomic` and the new
`write_json_atomic` both delegate to `CWF::ArtefactHelpers::atomic_write_text`;
`stage_stamp` delegates to `compute_file_sha256` (promoting its `''`-on-unreadable to a
croak, since a stamp is load-bearing); `run_capture` is now the repository's settled
`open '-|'` pipe idiom rather than fork + `File::Temp` + read-back; the reconcile JSON
goes through the atomic writer instead of being the one unchecked write; and the four
copies of the scratch derivation collapse into `evidence/common.py`, which `run` now
*asks* for the path rather than deriving its own.

Finding 6 checked and not acted on: the two blank-line deletions in `BACKLOG.md` are
`backlog-manager add`'s round-trip, not a hand edit.

### Robustness Review

**State**: findings

Summary: the Perl extractor writes `units.jsonl` before exiting on its own
reconciliation trip and `run` never unlinks it, so a corpus the scanner refused to
certify is what the next stage reads; the endpoint-agreement gate normalises without a
zero-norm check so a NaN comparison passes it; and a zero cosine distance yields an
infinite lambda that turns cluster stability into NaN with nothing asserting finiteness.

Report: `<scratch>/robustness-review-output-implementation-exec.out`

Finding 1 is the one that stings: the trip point's message — "Halting rather than
embedding a corpus the scanner has demonstrably mis-read" — **was false at the moment it
printed**. The mis-read corpus was already at the exact path `embed.py` reads, `embed.py`
checked only that the file existed, and `run`'s unlink list omitted `units.jsonl`. The
markdown extractor had the order right; only the Perl side inverted it. Fixed: the trip
fires before the write and unlinks any previous copy, and `units.jsonl` is in the unlink
list. Findings 2 and 3 fixed with explicit finiteness and zero-norm checks (`LAMBDA_MAX`
replaces `np.inf`, and a non-finite stability now aborts); 4 makes the member-set
mismatch fatal as it is everywhere else; 5 drops the extension filter from the
trackedness check, which contradicted the corpus's own premise that filenames do not
classify; 6 checks `vectors_stamp`, which was computed, stored and never read — half the
stamp chain was decorative; 7 gives every Python write the same temp-fsync-rename
discipline the Perl side already had, `report.md` included.

Advisory items also applied: `PerlIO::encoding` fallback pinned to `FB_CROAK` rather
than left to an unstated default, `HTTPError` no longer retried (it subclasses
`URLError`, so the broad clause was retrying exactly what the docstring said it must
not), and `probe()` catches connection classes instead of bare `Exception` so a
programming error cannot masquerade as an *unavailable* verdict.

### Misalignment Review

**State**: findings

Summary: a pipeline built to report code duplication adds a fourth
same-dir-temp-plus-rename atomic writer beside the shared one, and four hand-rolled
copies of the canonical scratch-path derivation that resolve the worktree root instead
of the main tree.

Report: `<scratch>/misalignment-review-output-implementation-exec.out`

Findings 1 and 2 overlap the improvements review and are fixed with it — but this
reviewer identified the part the other missed: all four copies used
`git rev-parse --show-toplevel`, which returns the **linked worktree** root, while
`CWF::Common::find_git_root` deliberately resolves the main tree. Run from a worktree,
the Perl and Python halves would have addressed different directories. `common.py`
now mirrors `find_git_root` exactly, and its docstring says why.

Finding 3 is recorded as a backlog entry rather than fixed here: `tmp-paths.md`'s
`Applies-to` glob excludes `implementation-guide/**`, so the convention that would have
caught finding 2 at review time was withheld from the alignment set of the changeset
that violated it. Finding 4 (backticked intra-task references in source comments)
applied. Finding 5 is corroboration for the evidence, not a defect in this changeset.
Finding 6: the dead-code-audit column shape is a superseded plan claim — D7 specifies
the report's own column set and the design was reviewed on that basis.

## Backlog entries added

Two, both via `backlog-manager add --body-file`, `backlog-manager validate` clean:

1. *Versioned command-helpers duplicate their Core module* — from the clustering.
2. *Convention `Applies-to` globs fail the superset test* — from this phase's own
   review, recorded because the review is part of the task's evidence.

## Correction to a figure in c-design-plan.md

D6 records the dense distance matrix as "~8 MB", computed for a ~1,000-unit corpus
before either corpus was measured. The markdown run is n=3,531 representatives → 2,822
after collapse, so the matrix is ~64 MB float64, not 8 MB. Still comfortably in memory
and the dense choice stands, but the recorded figure was an order of magnitude low. It
is corrected in `cluster.py`'s `prim_mst` docstring and in `report.md`.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
Every defect in this phase was found by a guard, not by reading the output. The four
Perl scanner mis-reads each blanked a contiguous tail of a file and were invisible in
the corpus; the reconciliation trip caught all four. The excess-of-mass root bug
produced a plausible-looking "no clusters found" that only the parameter sweep exposed.
The `git ls-files` cwd bug returned an **empty corpus with exit 0** — success on nothing
is the worst failure shape a pipeline stage can have.

Making the reconciliation trip refuse to write, and unlink any previous corpus, is the
part that matters. A trip that only warns leaves the next stage consuming stale input.

The `common.py` consolidation came from a reviewer, not from writing the code. Four
copies of one path formula accreted because each program was written on its own; nobody
decided to duplicate anything.
