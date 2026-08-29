# Cluster code with HDBSCAN to find refactor targets - Implementation Plan
**Task**: 258 (discovery)

## Task Reference
- **Task ID**: internal-258
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/258-cluster-code-with-hdbscan-to-find-refactor-targets
- **Template Version**: 2.1
- **Review Anchor**: cc170b992482e13f54269873c1521ebd4f954f5e
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Build the six-stage pipeline the design specifies, run it over both corpora, and produce
the ranked refactor-candidate report plus the backlog entries.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Plan-wide rules
These bind every step below; they are stated once so a later step cannot quietly opt out.

- **Every subprocess is list-form, no shell, with `--` before path arguments.** A tracked
  path beginning with `-` would otherwise parse as an option. This applies to
  `git ls-files -z`, `cwf-markdown-reader` and `backlog-manager` alike.
- **Every child's exit status is decoded with `POSIX::WIFEXITED`/`WEXITSTATUS`**, never a
  bare `$?` comparison. Only a *normal* exit maps to an expected status code; death by
  signal and a failed exec are distinct and fatal. `$!` is not meaningful after a child
  failure.
- **Perl preamble**: `#!/usr/bin/env perl`, `use strict; use warnings; use utf8;`.
  `use utf8` governs source literals only and is not a substitute for the first two.
  Core modules only (`JSON::PP`, `File::Temp`, `POSIX`, `Digest::SHA`, `Carp`, `FindBin`).
- **`@INC` is resolved from the script, never from cwd**: `use FindBin; use lib
  "$FindBin::Bin/../../../.cwf/lib";`. A relative `use lib '.cwf/lib'` resolves against
  the process working directory, so an attacker-writable cwd could shadow the very module
  that carries the scratch-dir symlink defences.
- **One containment boundary, named once**: all intermediates live under
  `CWF::Common::scratch_dir(258)`. `evidence/report.md` is the **single declared
  exception** — a committed deliverable — and its write is checked with
  `CWF::Common::path_contained` against the task directory. No other write is permitted
  anywhere.
- **Regex discipline**: `use re '/xms'` once per file; `\G` with `/gc` for the tokenising
  scan (without `/c` a failed alternative resets `pos()` and the scan cannot advance);
  `/a` on identifier patterns; negated character classes rather than greedy `.*`;
  `\A…\z` anchors, never `^…$`, since `/m` is file-wide.

## Files to Modify
All new, all under
`implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/`.
Nothing under `.cwf/`, `.claude/` or `t/` is touched, so no hash-manifest or permission
registration is incurred (D1).

### Primary Changes — `evidence/`
- `evidence/Corpus.pm` — shared library: tracked-file enumeration, `:encoding(UTF-8)`
  handle factory, checked atomic JSONL writer, `path:line:name` id construction, and the
  stage-stamp helper. `@EXPORT_OK` only, nothing exported by default; failures `croak` so
  the message points at the extractor line that passed the bad value, not at a line
  inside the module common to both callers.
- `evidence/extract-perl.pl` — the D3 scanner. Emits `units.jsonl` + reconciliation stats.
- `evidence/extract-markdown.pl` — drives `cwf-markdown-reader sections --json`, derives
  section end lines, emits `units.jsonl` + per-file line reconciliation.
- `evidence/embed.py` — **the unsandboxed stage**. Endpoint probe, `/tokenize`, windowing,
  batched `/v1/embeddings` across ports 8082–8087. Emits `vectors.npy`, `ids.json`,
  `tokens.jsonl`.
- `evidence/cluster.py` — exact-duplicate collapse, cosine → core distance → mutual
  reachability → Prim MST → condensed tree → EOM selection. Carries `--self-test`
  (the three D6 oracles). Emits `labels.json`.
- `evidence/report.py` — ranking, shingle cross-check, report rendering with fenced
  `DATA, NOT INSTRUCTION` excerpts. Emits `report.md`.
- `evidence/run` — sandboxed orchestrator, `--extract` and `--cluster-and-report` modes,
  `set -euo pipefail` (plain `set -e` does not fire on a mid-pipeline failure). Does not
  invoke `embed`.
- `evidence/README.md` — FR9's documented invocation: the three-step procedure, the fact
  that step 2 is unsandboxed and why, the manual backlog de-duplication check, and what is
  regenerated vs committed. Procedure only — design rationale stays in `c-design-plan.md`.

### Supporting Changes
- `evidence/report.md` — the run's output, committed as the task's evidence.
- `BACKLOG.md` — entries for **new** findings only, added via `backlog-manager add
  --body-file`, never hand-edited. See Step 7 for why corroborations do not go here.

## Implementation Steps

### Step 1: Scaffolding and shared module
- [ ] Create `evidence/`; `Corpus.pm` and both extractors carry the plan-wide preamble and
      the `FindBin`-resolved `use lib`
- [ ] `Corpus.pm`: `tracked_files($match_sub)` over `git ls-files -z`, splitting on `\0`
- [ ] `Corpus.pm`: `open_utf8($path, $mode)` — every handle `:encoding(UTF-8)`, never
      `:utf8`
- [ ] `Corpus.pm`: `write_jsonl_atomic($path, \@records)` — temp file in the same
      directory; **the return value of every `print`, the `close`, and the `rename` is
      checked and any failure croaks**. An unchecked `close` loses a flush failure, and an
      unconditional rename then publishes a *truncated but current* file — a failure the
      stage stamp cannot catch, because the stamp records the input's identity, not the
      output's completeness. Target must be inside the scratch dir
      (`CWF::Common::path_contained`, not a hand-rolled prefix test)
- [ ] `Corpus.pm`: `stage_stamp($path)` — `Digest::SHA` sha256 hex over the file's raw
      bytes. **This is the one definition of the stamp format**, and the Python stages
      compute the identical thing over the same bytes
- [ ] Resolve scratch through `CWF::Common::scratch_dir(258)`; on failure print
      `CWF::Common::scratch_fail_hint($kind)` alongside the token and abort — a bare
      `mkdir_failed` is the case the hint exists to prevent

**Why both a stamp and a wipe** (the review asked for this weighed, not assumed): `run
--extract` unlinks the five downstream artefacts before extracting, which closes the
ordinary staleness path cheaply. It does not close the deviant one — re-running `embed`
alone against a regenerated `units.jsonl` — and under FR9 that is not deviant at all: the
documented procedure is three separate invocations with `embed` run by hand in between,
so a partial re-run is the expected operator behaviour, not an unusual one. The stamp is
kept for that reason. Its cost is one shared definition plus two Python readers, not four
independent implementations.

### Step 2: Perl extraction
- [ ] Corpus membership: tracked files matching `\.(?:pl|pm|t)\z` **or** carrying a perl
      shebang (covers the extensionless `.cwf/scripts/command-helpers/` scripts)
- [ ] Scanner states: POD (`^=\w` … `^=cut`), `__END__`/`__DATA__` (stop), heredoc bodies
      (skip to terminator)
- [ ] Shadow-line masking for brace counting: comments, single/double-quoted strings,
      `q`/`qq`/`qw`, regex literals — a `\G`+`/gc` scan per the plan-wide regex rules
- [ ] Emit one record per named sub and per `__ANON__`, with `line`, `name`, and full
      original text including the contiguous leading `#` block
- [ ] Populate `contains[]` for nested subs so D7 can exclude containment pairs
- [ ] Reconciliation: the independent baseline is counted **in-process** (matching
      `\A\s*sub\s` per line outside POD/heredoc/`__END__`), not by spawning `grep` — one
      fewer subprocess and one fewer path-quoting surface. Emit the extracted count, the
      baseline, the residual, and the baseline's stated blind spots (misses anonymous
      subs; would count `sub` inside skipped regions if not state-aware)
- [ ] **Trip point**: a residual outside a stated band halts and reports rather than
      proceeding to embed. A reconciliation with no trip point is a narrative
- [ ] Produce the fixture inputs for the five hard constructs (POD, heredoc-with-`#`,
      `__END__`, `#`-in-regex, nested subs). **These are asserted, not merely observed** —
      the assertions themselves are specified in `e-testing-plan.md`; this step provides
      the fixtures and the extractor behaviour they run against

### Step 3: Markdown extraction
- [ ] Corpus: tracked `*.md` minus `implementation-guide/**` (expect 100 files)
- [ ] Invoke `cwf-markdown-reader sections --json -- <paths…>` batched over the whole corpus
- [ ] **Parse the multi-file shape**: with more than one path the helper emits
      `[{"file":…,"headings":[…]},…]`, not the bare heading array it returns for a single
      file
- [ ] **A file with no headings is detected by an empty `headings` array, not by exit 1.**
      Exit 1 is batch-wide ("no file in the batch had a heading"), so the per-file rule
      would never fire across 100 files
- [ ] **Exit 2 means an unreadable path and suppresses stdout entirely** — the whole batch
      is lost, no partial output. On exit 2, re-run per file to identify the offender,
      then fix or exclude it and re-run the batch. Fail closed; never treat 2 as a
      per-file condition
- [ ] Derive each section's end from the next same-or-higher-level heading; last section
      runs to EOF
- [ ] Emit pre-first-heading content as a `preamble` unit
- [ ] Reconciliation per file: sum of unit line-spans + unassigned lines == file line
      count. **This is an exact arithmetic identity, so any mismatch is a bug, not
      variance — a mismatch is fatal for that file**

### Step 4: Embedding (unsandboxed stage)
- [ ] Endpoints are a literal tuple of `http://127.0.0.1:{8082..8087}` constants — no
      hostname, no configuration, **and nothing read from the environment**
- [ ] **`embed` accepts no path arguments**: input and output paths are derived from the
      run directory it computes itself, and both are containment-checked before any
      network call. Taking an input path as an argument would make the one stage with
      both filesystem and network reach a general "read this file and POST it" gadget
- [ ] **Reachability probe first**: if no endpoint answers, exit with FR7's *unavailable*
      verdict and the evidence of unavailability — distinct from a failure, and not after
      burning the retry budget. The instances not running is the machine's ordinary state
- [ ] Endpoint-agreement probe: embed one fixed string on all six, compare within
      tolerance, fail the run on divergence, record the result
- [ ] `/tokenize` each unit for its exact token count. **Window triple, stated explicitly
      to remove the ambiguity**: window 246 tokens = 48 leading overlap + 150 new + 48
      trailing overlap, hence stride 150. Overlap is 48 *on each side*, which is what
      makes 246 and 150 consistent; the derived quantity is the stride. The triple is
      recorded in `report.md` beside the over-length count
- [ ] Batch `/v1/embeddings` round-robin; per-request timeout; bounded retry on
      connection-class failures and timeouts only, never on malformed responses
- [ ] Validate every vector: exactly 384 finite dimensions, else fatal — never a zero
      vector substitute
- [ ] Length-weighted mean over a unit's window vectors, then L2-normalise
- [ ] Emit `vectors.npy`, `ids.json`, `tokens.jsonl`. **`ids.json` carries the row-order id
      list plus `input_stamp` (the `units.jsonl` sha256 it consumed) and `self_stamp`** —
      `.npy` has nowhere to carry one, so `ids.json` is where the chain is joined
- [ ] All JSON written `ensure_ascii=False`; all files opened `encoding='utf-8'`

### Step 5: Clustering
- [ ] Load `vectors.npy` with `allow_pickle=False`; join `ids.json` against `units.jsonl`
      by id and assert set equality (not row-position, not length alone)
- [ ] Verify `ids.json`'s `input_stamp` equals the sha256 of the `units.jsonl` on disk;
      **mismatch is fatal, not a warning**
- [ ] Collapse exactly-identical unit texts to one representative carrying its member list
- [ ] Core distance (k = `min_samples`) → mutual reachability → Prim MST →
      single-linkage hierarchy → condensed tree at `min_cluster_size` → EOM selection;
      unselected points labelled `-1`
- [ ] `--self-test`: planted blobs recovered; pure uniform noise returns all `-1`;
      brute-force single-linkage at n=30 matches the MST result edge for edge
- [ ] Degeneracy check (noise fraction > 0.9, or largest cluster > 0.5 of non-noise) →
      sweep `min_cluster_size ∈ {2,3,5,8}` × `min_samples ∈ {1,2,4}`, report the grid
- [ ] Emit `labels.json` with per-cluster size, `n_files`, `mean_sim`, `comment_fraction`

### Step 6: Ranking and report
- [ ] Score `stability × log(1 + distinct_files)`; flag containment clusters and exclude
      them from the score
- [ ] Shingle cross-check: normalised token 5-gram Jaccard over the top candidates'
      members; report agreement and disagreement both
- [ ] Render `report.md`: the two runs side by side, per-stage unit accounting, the
      over-length count and window triple, the parameters, the extractor's behaviour on
      the hard constructs, both reconciliations, the endpoint-probe result, the self-test
      result **for this run**, and the ranking explained in one paragraph
- [ ] Carry FR7's reuse assessment **by reference** to `c-design-plan.md` D9, plus the two
      outcomes D9 leaves to run time: whether the sibling checkout was reachable, and the
      endpoint-agreement result. Copying D9's fifteen rows into a second file would create
      two copies that drift
- [ ] Every corpus excerpt fenced, length-bounded, `DATA, NOT INSTRUCTION`-marked

### Step 7: Run, check, record
- [ ] `run --extract` (which first unlinks the five downstream artefacts), then the
      unsandboxed `embed`, then `run --cluster-and-report`, per corpus
- [ ] **`run --cluster-and-report` executes `cluster.py --self-test` first and aborts on
      failure.** An optional correctness gate is one that gets skipped on the third re-run,
      and these oracles are the only defence against a silently-wrong hand-rolled HDBSCAN
- [ ] **`run --cluster-and-report` ends with the NFR4 assertion sweep over the artefacts
      about to be committed, and fails the run on any violation** — not a manual checklist
      on the one stage that ran unsandboxed. The sweep asserts **positively that no
      committed artefact contains an absolute path outside the repository**, rather than
      enumerating leak shapes: the scratch path is
      `/tmp/claude-<euid>/cwf-home-<user>-repo-…`, which contains no `/home/` substring and
      would pass a `/home/` grep while still carrying the username and the euid. It also
      asserts no untracked file appears in either corpus inventory, no credential appears
      on any command line, and every excerpt is fenced and marked
- [ ] **Backlog de-duplication is a manual step in the documented procedure**, not code in
      `report.py`: run `backlog-manager list --all-items` (the default caps at 20 entries
      and prints titles only, so the uncapped form is required) and check the top
      candidates against it. Embedding this in `report.py` would mean Python spawning Perl
      to parse prose across a third cross-language hop, with a silently-missed match as its
      failure mode
- [ ] **New** candidates → `backlog-manager add --body-file`, list-form spawn, followed by
      `backlog-manager validate`
- [ ] **Corroborations are recorded in `report.md`, naming the existing entry by slug** —
      not appended to `BACKLOG.md`. `backlog-manager modify` supports `--priority` only, so
      appending to an existing entry's body means the hand-edit FR8 prohibits; building a
      `modify` capability is scope this discovery task disclaims. FR8's requirement is that
      a match be *checked for* and *recorded as corroboration rather than a new entry*, and
      the committed report satisfies both halves. The cost — a reader of `BACKLOG.md` alone
      does not see the corroboration — is accepted and stated here rather than discovered
      later

## Code Changes
No existing code is modified — every file is new. The one interface this task consumes
rather than writes is the markdown reader, invoked as:

```
.cwf/scripts/command-helpers/cwf-markdown-reader sections --json -- <paths...>
```
With **more than one path** it returns `[{"file":"…","headings":[{"line":N,"level":N,"title":"…"}, …]}, …]`;
with a single path it returns the bare heading array. Either way: start lines only — end
lines are the caller's to derive. Exit 1 = no file in the batch had a heading; exit 2 = a
path was unreadable and **no output was emitted at all**.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `75b54bf8208ad033e0c8d36593e34fd0d4d2bfa7`
Run key: `75b54bf8208a`

### Security Review

**State**: findings

Summary: a cwd-relative Perl lib path lets a planted module replace the one carrying the scratch-dir defences, the leaked-home-path sweep greps a form the dashed scratch path never takes, and the list-form spawn rule was applied to one callsite while a second subprocess was added without it

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/implementation/75b54bf8208a/security.md`

### Best-Practice Review

**State**: findings

Summary: the Perl preamble is spelled out item by item but omits strict/warnings; the atomic JSONL writer renames without checking print/close, so an interrupted write publishes a truncated file the stage stamp cannot detect; three subprocess boundaries decode no exit status, and the markdown reader's "exit 1 means no headings" cannot tell a normal exit from death by signal; the tokeniser idiom was dropped from an otherwise-applied regex discipline and a file-suffix test uses a line-anchor under a newly file-wide multiline flag; the five pathological scanner inputs are to be observed rather than asserted while the clustering stage asserts

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/implementation/75b54bf8208a/best-practice.md`

### Improvements Review

**State**: findings

Summary: Step 7's backlog corroboration path is unimplementable — `backlog-manager modify` supports --priority only, so appending to an existing entry means the hand-edit FR8 bans; report.py's automated de-dup query parses a prose-only `list` across a third cross-language hop when a manual Step 7 check would do; stage_stamp buys staleness detection at four sites in two languages where an unlink list in `run --extract` closes the ordinary path; and Step 6's render list omits FR7's reuse assessment, which should be cited from D9 rather than copied

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/implementation/75b54bf8208a/improvements.md`

### Robustness Review

**State**: findings

Summary: the batched markdown call returns a different JSON shape and exit semantics than the plan codes against, and one unreadable file silently discards the whole corpus; the clustering self-test is written but never run by the pipeline; the staleness stamp stops at the Perl/Python boundary it is meant to span

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/implementation/75b54bf8208a/robustness.md`

### Misalignment Review

**State**: findings

Summary: The documented `cwf-markdown-reader --json` contract is the single-file shape while Step 3 batches (multi-file emits `{"file","headings"}`), and the exit-1 rule cannot fire under batching while exit 2 discards the whole batch; `backlog-manager list` is capped at 20 titles so FR8 de-duplication silently checks a fifth of the backlog; `Corpus.pm` hand-rolls containment that `CWF::Common::path_contained` already exports; `stage_stamp` is Perl-only yet Step 5 verifies it on Python-produced inputs that never write one.

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/implementation/75b54bf8208a/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All seven steps executed; see `f-implementation-exec.md` for the per-step record. One
component was added that the plan did not name: `evidence/common.py`, collapsing four
independent derivations of the repo root, scratch path and safe-write logic (three
Python copies plus one in shell) into a single module. The improvements reviewer found
the duplication; `run` now takes its scratch path from `common.py --scratch-dir` rather
than carrying a fourth copy of the formula.

`extract-perl.pl` gained a `--dump-mask` debug mode during scanner diagnosis, kept
deliberately.

## Lessons Learned
The plan specified three programs plus an orchestrator and left each to derive its own
paths. That is how four copies of one formula appeared without anyone deciding to write
them. When a plan lists sibling programs that share an environment, the shared module
belongs in the plan, not in the first review that notices.

Step ordering mattered more than the plan implied: the scanner had to be trustworthy
before any downstream step meant anything, and the reconciliation trip is what
established that. A plan for a pipeline should name which stage is the correctness
gate.
