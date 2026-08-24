# Define what belongs in a reviewer changeset - Design
**Task**: 252 (feature)

## Task Reference
- **Task ID**: internal-252
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/252-define-what-belongs-in-a-reviewer-changeset
- **Template Version**: 2.1

## Goal
Design the membership rule for a reviewer's changeset and the mechanism that honours it.
Resolves the open decisions `a-task-plan.md` named. Does not restate requirements.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## The rule

> **A changeset contains what changed since that reviewer's predecessor last looked, minus what
> the project declares is not worth reviewing. Prior reviews cross the boundary as their
> summaries, never as their bodies.**

Everything below follows from that sentence.

## D0 — Root cause: the diff window is the whole task, not the phase

`security-review-changeset` anchors every exec changeset at the **task baseline** — the
`**Baseline Commit**` recorded in `a-task-plan.md` at branch creation
(`.cwf/docs/skills/security-review.md:37`, helper § `resolve_anchor_from_baseline`). The
changeset is then `git diff <task-start> -- @included` (`:468`).

So every exec changeset re-ships **everything the task has written since it began**: `b-`, `c-`,
`d-`, every preserved review report, every earlier phase's work. Not because a filter is missing
— because the window says they are new.

This is the single cause of every symptom the backlog entry measured:

| Symptom | Measured | Cause |
|---|---|---|
| 111,274 bytes of preserved report × 7 reviewer-events ≈ 195k tokens/task | Task 251 | window |
| ~60% of an exec changeset with no review surface; 315 of 524 added lines | Task 245 | window + untracked stubs |
| `CWF::ChangesetReduction` (296 lines, 9 reason codes, unbounded `git log`) | Task 244 | **compensation** for the window |

The Task 244 ladder computes "has this file changed since it was reviewed?" — a question the diff
window answers for free once the window is correct. It is not deleted for tidiness; it becomes
unreachable.

## D1 — Anchor at the previous phase's checkpoint

- **Decision**: the changeset anchor is the checkpoint commit that ended the **previous** wf
  phase, not the task baseline.

### D1.1 Where the record lives — the following phase's file

**A commit cannot contain its own sha.** `cwf-checkpoint-commit` stages the phase's own wf file
and commits it (`:61-68`), so a sha written into that file before the commit is stale by
construction, and one written after leaves the file dirty or needs an amend — which produces a
*different* sha, so the recorded value names an unreachable commit, D1.4 fires on **every** phase,
and the window silently reverts to today's task-baseline behaviour while every test passes. That
failure is invisible, which is what makes it worth designing around rather than patching later.

**So the record goes forward, not backward**: after committing phase N, the helper writes
`**Review Anchor**: <sha>` into phase **N+1**'s wf file, which is untracked at that moment and is
committed by N+1's own checkpoint.

This is not a new pattern — it is the one `**Baseline Commit**` already uses, written into
`a-task-plan.md` *before* the commit that contains it. Same `**Key**: Value` idiom, same
reviewable-diff property, no template placeholder and therefore no template-pool surface.

**Rejected: `git notes`.** Survives rebase worse and is invisible in review. An in-file record is
itself a reviewable diff, which is the property that bounds D1's new trust surface.

**Write preconditions**, because none of them holds by default:

| Condition | Rule |
|---|---|
| target resolution | the next entry of `expected_files($task_dir, $type)` — **not** the a–j alphabet. `bugfix` has no `b-`; `hotfix`/`chore` have neither `b-` nor `c-` (`CWF::WorkflowFiles::V21:62-97`). Same `== 1` glob guard the helper already applies at `:48-52` |
| no successor | `j-`, or a type whose set ends earlier: silent no-op, not a failure |
| target already tracked | **do not write.** `cwf-checkpoint-commit` is re-runnable and the workflow is a non-linear state machine, so re-checkpointing phase N after N+1 is committed would overwrite a tracked file with a *later* sha and anchor N+1's re-review after its own content. Warn and leave the older, wider value |
| idempotency | single-key replacement, never append. Two `**Review Anchor**:` lines would let first-wins and last-wins pick different anchors |

**Reuse, not a fourth parser.** `**Baseline Commit**` is already parsed by three separate inline
regexes (`security-review-changeset:849`, `alignment-resolve:561`, `task-workflow.d/delete:186`).
This is the third copy, which is where the Rule of Three says extract: the field read goes through
`CWF::MarkdownParser::extract_field` and the write through `CWF::TaskState`, which
`cwf-checkpoint-commit` already imports and uses (`:9`, `:55`).

### D1.2 Recorded, not derived — and the reason is under-supply

Deriving the anchor as `git rev-list -1 HEAD -- <prev phase file>` looks equivalent and is not.
A later phase's commit can touch an earlier phase's file — Task 251's `07b0a57` touches both `b-`
and `c-` — so last-touch can sit **after** some of the current phase's content, dropping it from
the window. Under-supply is the one direction nothing here may resolve toward.

Deriving from `git log --grep` on commit-message shape is separately rejected: a parser over
prose, which this codebase avoids everywhere else. That was the original justification and it is
the weaker of the two.

### D1.3 Completeness is decided at write time, not read time

The anchor may only advance past a phase whose review actually happened. The naive design
computes that at **read** time: every changeset build walks back across earlier phases, opens each
wf file, and aggregates five lens states from author-editable markdown. That puts a **narrowing**
decision on a cross-file read of model-written prose — the largest new trust surface in the
design, and one whose failure direction is under-supply.

**Instead, decide once, at checkpoint time, and carry it forward.** `cwf-checkpoint-commit` runs
*after* the phase's review record is written into that phase's own file, so at checkpoint time for
phase N it can evaluate N's completeness and write into N+1's stub either:

- **N complete** → the new `HEAD`; or
- **N not complete** → the anchor value N's own file carries, unchanged.

By induction the recorded field always equals the walk-back result, and the changeset helper
collapses to: **read one field → validate → fall back**. No cross-file aggregation, no
"last block wins" precedence anywhere in the narrowing path.

**Trade-offs, stated because this one is close.** The completeness logic moves rather than
disappears, and lands in a hash-registered script that reads no markdown today (mitigated by
`CWF::MarkdownParser`, D1.1). And a later re-run that fixes a failed lens no longer retroactively
advances the anchor, so the next window stays wider — fail-safe, in the mandated direction, but a
behaviour difference rather than a pure refactor.

**It also fixes a hole the read-time design has.** The review record that decides the anchor is
sealed by its own phase's checkpoint, so under a per-phase window it appears in **no** changeset,
ever — the design would remove review coverage from precisely the record controlling what gets
reviewed. Under write-time evaluation the artefact that matters is the `**Review Anchor**` field
in phase N+1's file, which *is* inside N+1's window. The claim becomes reviewable.

### D1.4 What "complete" means, per record shape

CwF does not have one review-record shape, and a rule written over only the plan-phase shape
would silently fail on the phases the measurement is about.

| Phases | Record | Complete when |
|---|---|---|
| `b`, `c`, `d` | last `## Plan Review — <type>` block (`plan-review.md:497-502`) | all five lenses terminal |
| `f`, `g` | top-level `## <Lens> Review` sections carrying `**State**:` (`cwf-implementation-exec/SKILL.md:56,121,129,157`) | all five lenses terminal |
| `a`, `e`, `h`, `i`, `j` | none — no review concept | **never complete**: copy the inherited anchor forward |

- **Terminal means `no findings` or `findings`.** Everything else — `error`, `capture-absent`,
  `<token>: report not preserved (…)`, a missing section, and **`deferred`** — is incomplete.
  `deferred` matters specifically: `## Changeset Review — Code (Deferred)` with
  `**State**: deferred` (`security-review.md:155-160`) means *the code was not reviewed*, and it
  does not look like an error, so omitting it from this list would drop unreviewed code out of the
  window. That is the one forbidden direction.
- **The denominator is the fixed five-lens set** (`plan-review.md` § "The fixed lens set"), not
  the sections present. A lens that died before its section was written must read as a missing
  state, not as an absent lens.
- **Corroborate against disk.** A block records a `Report:` pointer to a preserved file. A lens
  counts terminal only if its recorded state is `findings`/`no findings` **and**, for `findings`,
  the preserved report exists. One `stat` per lens over data already held; anything else ⇒
  incomplete ⇒ the anchor does not advance ⇒ the window widens.
- **`e` never completes**, which is intent, not a defect: it has no review concept, so its content
  stays in the next window. It is small, and widening is the safe direction.

### D1.5 Validate before narrowing — and ancestry alone is not enough

A recorded value **narrows** the window, so resolvability is not a sufficient check.

```
format:      \A[0-9a-f]{40}\z
lower bound: git merge-base --is-ancestor <sha> HEAD
upper bound: <sha> touches the previous phase's wf file
             (git diff-tree --no-commit-id --name-only -r -z <sha>)
```

The upper bound is the one that matters and the one a plausible design omits: **ancestry is a
lower bound only.** A sha that is *too new* — a later phase's checkpoint, recorded by mistake or
by edit — is still an ancestor of `HEAD`, passes format and ancestry, and narrows the window past
the current phase's own content. That is the single under-supplying failure in the design, so it
gets its own check rather than being covered by the two that cannot see it.

Any check failing is a **fallback trigger, not an error**.

### D1.6 Fallback chain, and it says which step it used

Each step strictly wider than the last, so every failure over-includes:

1. `**Review Anchor**` recorded in this phase's file (new)
2. `**Baseline Commit**` (today's behaviour — in-flight tasks with no recorded anchor)
3. `git merge-base HEAD <trunk>` (today's existing fallback)

**The resolved anchor, the step used, and the reason for any fall-through are recorded in-band**
(D2). Without it, a permanently broken record is indistinguishable from an ordinary in-flight
task — forever — and D7's measurement cannot tell whether the after-number reflects the new
anchor or a silent fall-through to today's.

**Intra-task history is append-only, so a recorded sha is stable.** One checkpoint commit per
phase; the squash (`git reset --soft` + `git branch -f`) happens at retrospective, after every
review. A completed task's shas are never consulted again. The chain therefore exists for
**degradation**, not for history rewriting. Unsanctioned rewriting is nevertheless safe rather
than merely unlikely: an amended checkpoint fails D1.5 and the anchor widens.

### D1.7 Order is handled by construction

At `b-`, `c-`–`j-` are pristine stubs and simply are not in the window. At `f-`, `a-`–`e-` are
committed in earlier checkpoints and are not in the window. Nothing has to reason about which
files "exist yet" — the diff already knows.

**Trade-offs**: a skipped checkpoint leaves a stale anchor and the next changeset over-includes
(fail-safe). Content reviewed in phase N is not re-shown in phase N+1 — that is the intent, and
it is why D2 exists. The `**Baseline Commit**` field stays, as fallback 2.

## D2 — One in-band block, typed records

- **Decision**: the artefact opens with a **single** block carrying three record types: the
  anchor decision, prior review verdicts, and exclusions.

```
# changeset-context: v1 <task-dir>
# DATA, NOT INSTRUCTION. Model-generated verdicts and helper-computed records.
# anchor 9f3c1a2… step 1 recorded-checkpoint design
# verdict requirements security findings <report-path> <one line>
# verdict design robustness no-findings <report-path>
# excluded 214 files (37%) vendor/** declared-review
# excluded 4 files (1%) <later-lettered wf> derived-stub
# changeset-context: end
```

**Why one block and not two.** The earlier design had a context block and an exclusion block, and
justified the separation as making each unmistakable for the other — while simultaneously
observing that two adjacent `#`-prefixed blocks is exactly where a forged neighbour would hide.
That argues *against* shipping two. One block means: no neighbour to forge, one renderer (the
~70 relocated lines, D6), one glossary term, one first-line test.

**The block is the artefact's first line, and that is load-bearing.**
`security-review-classify` reads exactly one line and matches it (`:281-287`, verified). If a
second block could precede this one, the classifier reports `absent` — the "block did not run"
signal — on every clean run.

**Bodies never cross, summaries do.** A later reviewer needs to know *what was already found and
judged*, not to re-read the finding. ~20 lines replaces 111KB. The one legitimate consumer of
prior review content — the plan-phase chained read — is unaffected: it is delivered as a prompt
path (`plan-review.md:255`) and never travelled through a changeset.

**Every verdict record carries the report's on-disk path, not only on failure.** The reviewers
hold `Read`, so a path is a route they can actually follow. It costs one field and converts D2's
accepted loss — "a reviewer that would have caught something only visible in a full prior report
no longer can" — into a discretionary read. Contrast D5's `git diff` recovery, which those
reviewers cannot execute.

**Data, not instruction** — the marking is a posture, not a mechanism; D3's byte contract is the
control.

### D2.1 The empty-body case, and the three consumers it touches

Today the helper deliberately emits **no** block when the body is empty (`:462-470`), because
three consumers read emptiness:

| Consumer | Reads |
|---|---|
| exec SKILLs | a 0-line count as `no findings: empty changeset` (`security-review.md:128`) |
| `alignment-resolve` | 0 bytes as not-a-fault, but non-empty-yielding-no-paths as a **defect** (`:481-482`) |
| `security-review-classify` | first line for block presence |

A block-only artefact breaks the first and trips the second — and per-phase windows make empty
and near-empty changesets routine rather than rare.

**Decision: the block is emitted always, and the three consumers are updated in the same commit.**
The alternative — suppress the block on an empty body — loses disclosure in exactly the case where
it matters most: an all-excluded changeset with no record of why is the review-evasion outcome
D4.3 exists to bound. The count moves to the confirmation line; `alignment-resolve` gains a
block-only-is-not-a-defect clause. All three are named in § Components.

## D3 — Summaries become load-bearing, so the contract splits three ways

The summary is now the only prose crossing a phase boundary. Its **quality** cannot be gated by a
script; its **bytes** can, and conflating the two is how a design claims enforcement it does not
have.

| Layer | Enforced by | Content |
|---|---|---|
| Prose contract | authoring rules only | one line; self-contained; substance not label; plain register |
| Byte contract | **capture *and* assembly** | single line (newline/CR collapsed), length cap, no block delimiter, no record-line syntax |
| Failure path | the consumer | fails the byte contract, absent, or empty ⇒ the record carries the report path and no summary text |

**The byte contract must be applied at assembly, not only at capture.** The bytes do not travel
from the reviewer to the helper directly: reviewer → hook writes the verbatim `.out` →
`security-review-classify` parses → **a model transcribes `State:`/`Summary:` into the wf file**
(`plan-review.md:456-474` — the block is skill-authored, not helper-written) → the helper reads
that line → it lands in every later reviewer's prompt. A scrub at capture does not bind the
transcription hop, and the wf file is neither hash-registered nor write-protected. So the helper
re-applies the contract to every value it reads. The same applies to the `<state>` field: it is
validated against the closed token set, and anything else counts as unreviewed (D1.4).

This is the reasoning D5.1 already applies to rule text, whose provenance is *stronger* — a
committed config file. A model-written line in an editable markdown file does not deserve looser
treatment.

- **`summary:` becomes mandatory.** Today `cwf-agent-shared-rules.md:111` reads
  `summary: <optional one-line note>`. Optional was fine when nothing consumed it.
- **Self-contained** means resolvable without opening the artefact it reviewed. A summary naming
  `FR5`, `§ 3.2` or "the second finding" is not.
- **Substance, not label**: name what is wrong, not where it is written.
  - ✗ `FR5 silently inverts the never-authored supply code and widens past the strictly-earlier
    letter bound` (real, from this task's own superseded review — dense and unresolvable a phase
    later)
  - ✓ `excluding template stubs would turn a supplying reason code into an omitting one —
    under-supply risk`
- **Single home, and it is one edit.** `cwf-agent-shared-rules.md` § "Report contract" already
  states it is the single copy and that agent bodies link rather than restate — and all ten
  reviewer agent definitions already carry that link, none mentioning `summary` (verified by
  grep). So the ten agent files are **not** a surface of this change; the edit is
  `cwf-agent-shared-rules.md:111`. `security-review.md` § "Verdict container" refers to it.
- **Recorded**: the review record gains a `Summary:` line per lens, which is what D2 reads.

## D4 — Exclusions: two lists, one mechanism, git does the matching

- **Decision**: two declared glob lists, one parser, git's pathspec engine — the engine already
  used by `count_production_lines` (`:497`).

```
security.review.exclude-paths.review    # not handed to reviewers
security.review.exclude-paths.cap       # not counted toward the cap
```

- **`max-lines-exclude-paths` becomes a deprecated alias** for `.cap`, honoured with a warning
  when the new key is absent — the treatment `test-paths` already received
  (`security-review.md:124`). Per `docs/conventions/design-alignment.md` § 4 the alias is removed
  in the next minor.
- **Derived rule: not-reviewed ⇒ not-counted.** The cap list is the union of the declared cap
  globs and the whole review list. A file nobody reviews cannot contribute to "how much is there
  to review". Derived, so the two lists cannot drift.
- **The converse does not hold**: tests are reviewed and discounted, deliberately. Unchanged.
- **The always-on layers survive unchanged** and are named here because a "two lists" framing
  hides them: the `<base-path>/**/*.md` markdown discount (`security-review.md:126`, Task 223) is
  independent of any config and is **not** part of either declared list; the over-cap doc-scoped
  changeset (`$doc_body`, `:537`, written to `…-<step>-docs.out`) still builds its own
  separately-pathspec'd diff, which is what the exit-2 contract depends on.
- **Fail-safe directions are opposite and both are already in-tree**: an unmatched or malformed
  value means *count it* for the cap (`security-review.md:130`) and *review it* for membership.
- **Why globs and not a classifier**: selecting files from a repo by path is solved — `make`,
  `tar --exclude`, `.gitignore`, `rsync`. Consumers already know the syntax and git already
  implements it.

### D4.1 `(top)` applies to the new keys only

`(top)` re-anchors relative patterns to the repo root regardless of cwd, which is the semantics a
rule needs — the helper does not control its working directory. But the shipped construction is
`:(glob,exclude)` (`:487`, `:995`), so applying `top` to the **deprecated alias** would silently
change what an existing config matches — in the *review* direction, which is the evasion direction
D4.3 spends a section bounding, and in the one key that exists precisely so nothing breaks on
upgrade.

**So: `(top)` on `.review` and `.cap`; the alias keeps the construction it ships with.** One `if`,
removed with the alias next minor. A legacy value stays cwd-anchored and the deprecation warning
says so.

### D4.2 The construction is a safety property, not an inherited accident

The `:(…,glob,exclude)` prefix is built by the helper and rules are passed **list-form after
`--`**. That is what makes a leading-`-` rule inert as an argument. It is true of the code being
copied; stating it makes it a property that survives the next edit.

### D4.3 A floor the review list cannot cross — and the mechanism, not just the claim

Two paths are never excludable:

| Path | Why |
|---|---|
| the `--wf-step` file | the difference between "adding a glob is a reviewable diff" and "adding a glob turns this phase's review off" |
| `cwf-project.json` | closes self-exclusion: the whole first bound on this feature's evasion risk is that the config is committed and therefore reviewable, which fails if a rule can hide the config that declares it |

**The obvious mechanism does not work, and this was verified rather than assumed:** git's exclude
magic beats a positive pathspec, so re-including a protected path cannot undo a rule that excluded
it.

```
git diff --name-only HEAD -- ':(top,glob,exclude)**' 'wf.md'   → (empty)
```

**The mechanism that does work is a call the design already makes.** D5 needs a per-rule
`git diff --name-only -z <anchor> -- ':(top,glob)<rule>'` to compute each rule's file count. That
same output *is* the rule's match set. If it contains a protected path, the rule violates the
floor. Git still owns every glob match; Perl does a set-membership test over paths, which is not
path classification, so § Constraints holds.

**Direction on violation: drop the offending rule only, and disclose it.** Widening, consistent
with everything else, and narrower in blast radius than dropping all exclusions for the run.

**Evasion, stated**: a declared review exclusion can hide an author's own changed code. Three
properties bound it — the config is committed, so adding a glob is itself a reviewable diff; the
floor above keeps that bound from being self-defeating; and every exclusion is disclosed in-band
with its breadth (D5).

**The committed-config property is pinned as an invariant, not observed.** It holds today —
`CWF::Versioning::config_path` resolves only `implementation-guide/cwf-project.json` and
`read_config` merges no local overlay — but stated as an observation it would not survive the next
config-layering change. `security.review.exclude-paths.review` is read **only** from the committed
project config; no local-overlay source may be added for it.

### D4.4 The one derived exclusion CwF ships

Untracked later-lettered wf files. Git cannot distinguish "untracked and unchanged since task
creation" from "untracked and new" — an untracked file has no recorded state — so pristine stubs
land in every window regardless of the anchor. This is the only part of the a–j problem the
window does not solve, and it is a glob: the `expected_files` entries lettered later than
`--wf-step`.

An *edited* later-lettered file is excluded too, and that is safe rather than lucky: when it
becomes the current step it is supplied in full, so it is reviewed one phase later, never never.

**If `--wf-step` is absent or unrecognised the class is empty and everything is supplied.** The
opposite reading — treat unknown as late, exclude everything earlier — is the under-supplying one.

## D5 — Disclosure, per rule, and legibly

Every exclusion is declared in-band, as `excluded` records in D2's block. Non-negotiable — it is
the existing contract and the entry names it as the one property the implementation may not trade.

- **Per rule, because per file does not scale.** 214 records is disclosure nobody reads, which is
  not disclosure. The rule is what a reviewer would judge.
- **Sufficient for a reader with no `Bash`.** The file list is recoverable with
  `git diff --name-only <anchor> -- '<rule>'` — but the reviewers hold `Read, Grep, Glob` and
  cannot run it. Substance parked behind a command the reader cannot execute is substance it never
  sees. So: the record is self-sufficient for the reviewer; the `git` recovery is for a human
  auditing afterwards.
- **Breadth is stated, because breadth is what the disclosure is relied on to bound.** A line
  reading `**` and a count is the shape that makes a broad rule *least* visible. The excluded
  fraction makes it legible without recomputation.

### D5.1 `$SAFE_RULE` — a literal pattern, not a prose table

`$SAFE_PATH = qr{\A[A-Za-z0-9._/-]+\z}` (`ChangesetReduction.pm:101`) admits **no glob
metacharacter**. Reusing it verbatim would make D4 unimplementable: every realistic glob (`t/**`,
`docs/*.md`) would fail the scrub and exclude nothing, while the `#`/newline/quote negative tests
all still passed — a feature dead on arrival with green tests. It would also **regress** existing
configs, since `max_lines_exclude_paths` today accepts any non-empty NUL-free string (`:990-996`).

The value domain changed from a **path** to a **pattern**, so the class changes with it:

```perl
my $SAFE_RULE = qr{\A[A-Za-z0-9._/*?\[\]-]+\z};
```

Written as a pattern rather than an admit/exclude table, deliberately: a prose table is how an
allowlist becomes a denylist at implementation time without a diff that looks like a weakening.
The earlier draft's table said "excluding … a **leading** `:`", which was incoherent — under an
allowlist `:` is not admitted anywhere, so the positional qualifier described a mechanism the
pattern did not have. **`:` is excluded outright**, which is stricter and simpler, and it is what
stops a rule supplying its own pathspec magic to escape the prefix D4.2 constructs.

`\A…\z` anchoring is retained deliberately — `^…$` is porous to a trailing newline, which is a
validation-security distinction rather than a style one.

**The guarantee is preserved by the exclusion set, not by identity of the regex.** Record lines
stay unforgeable because `#`, newline, CR, NUL and quote remain outside the class; that is the
property, and "reuse the constant" was never the property.

## D6 — Delete `CWF::ChangesetReduction`, relocate what survives

**The argument is unreachability, not correctness.** The module computes "has this file changed
since it was reviewed?" Once the window is the phase, the diff answers that question, so nothing
calls the module.

**Explicitly NOT the argument**: the `|L| == 2` known gap (§ "Known gap") — that amend and
interactive rebase rewrite content while leaving the count at 2. Intra-task history is
append-only, so that gap is **largely unreachable in the sanctioned workflow**; rebasing happens
at retrospective, after every review. It would be dishonest to justify the deletion by a bug the
workflow does not reach, and this paragraph exists so a later reader does not resurrect that
reasoning.

**Not all 296 lines die.** `$SAFE_PATH` and `render_block` (`:101`, `:231-276`) are what D2 and D5
need — roughly 70 lines move into `security-review-changeset`, their single non-test consumer
(`:460`). The ~220 lines of reduction ladder, the nine reason codes and the unbounded per-task
`git log` go. The saving is sized against the ladder, not against the file.

### D6.1 The name outlives the module

A source grep for `ChangesetReduction` does not find `# changeset-reduction:`. Verified consumers:

| Site | What breaks |
|---|---|
| `security-review-classify:287` | hard-matches `/\A# changeset-reduction: v\d+ /a` on the first line |
| `docs/conventions/cross-doc-references.md:20` | cites glossary § "changeset reduction" as its **worked example**; `CWF::Validate::SectionRefs` checks section citations, so a bare rename turns `cwf-manage validate` red |
| `t/security-review-classify.t`, `t/security-review-changeset.t`, `t/alignment-resolve.t` | carry the literal token |

**There is no "keep the header" option.** D2 renames the block to `# changeset-context: v1`, so
all four sites change regardless — the earlier draft's open decision was already closed by its own
D2 and is withdrawn.

`design-alignment.md` § 3 "Rename audit checklist" is applied to the **token**, including step 5's
output-artefact grep — the step a source-level grep is precisely what misses.

### D6.2 Backlog entry 244 is closed by obsolescence, not merged

The entry told this task not to absorb it, on the grounds that it is the inverse (under-supply)
failure. That is honoured: nothing here changes how the ladder decides. The ladder stops
existing, so its gap stops being reachable. **Flagged for the owner** — closing another entry by
deletion is their call, not this task's.

## D7 — The measurement is part of the design, not an afterthought

D0's table asserts the before-number. A design justified by a saving that never measures the
saving is the anti-pattern its own sources name, and the earlier draft dropped it — keeping the
before-number and losing the after-number.

- **Method**: Task 251's `g-testing-exec.md` § TC13, re-run on this repo after the change.
- **Stated inputs**, so the run is reproducible: the bytes-per-token constant, the accounting
  basis, and whether the residency-turns multiplier is included or deliberately excluded (making
  the figure an explicit lower bound).
- **The FR4 fallback step is read off D2's `anchor` record for every measured event.** Without it
  the after-number cannot be distinguished from a silent fall-through to today's window — which
  is the specific failure D1.6's in-band record exists to make visible.
- **Also produced**: the lens × file matrix diff, every removed cell mapped to the rule condition
  that removed it.
- **If the after-number shows no improvement**, that is surfaced to the owner as a decision, not
  absorbed.

## System Design

### Components

| Component | Change |
|---|---|
| `cwf-checkpoint-commit` | evaluates its phase's review completeness (D1.4) and writes `**Review Anchor**` into the next phase's file (D1.1/D1.3), via `CWF::TaskState` |
| `security-review-changeset` | reads one anchor field; validates (D1.5); builds two glob lists; enforces the floor; absorbs `$SAFE_PATH`/`render_block`; emits the context block |
| `CWF::ChangesetReduction` | **deleted**, minus the ~70 relocated lines |
| `security-review-classify` | first-line header match; the `summary:`-absent disposition |
| `alignment-resolve` | block-only artefact is not a defect (D2.1) |
| exec SKILLs (`cwf-implementation-exec`, `cwf-testing-exec`) | empty-changeset signal moves from line count to the confirmation line (D2.1) |
| `security-review.md` | the rule; corrected narrowing statements; verdict container defers to shared rules |
| `cwf-agent-shared-rules.md:111` | `summary:` mandatory + the three-layer contract — **one edit**, the ten agent definitions already link here |
| `plan-review.md` | records `Summary:` per lens |
| `glossary.md` | § "changeset reduction" and § "review point" retired/replaced; `changeset context` added |
| `t/` | anchor write/read/validation/fallbacks, completeness per record shape, glob lists, floor, derived cap rule, disclosure, `$SAFE_RULE`, summary byte contract at both hops |

### Data flow

1. Resolve the anchor: read `**Review Anchor**` → validate (D1.5) → `**Baseline Commit**` →
   merge-base. Record the step.
2. `git add -N` the untracked files (unchanged — see note below).
3. **Body**: `git diff <anchor> -- ':(top,glob,exclude)<review rule>' …`
4. **Cap count**: `git diff --numstat <anchor> -- ':(top,glob,exclude)<cap rule>' …`
5. **Candidate total**: `git diff --name-only -z <anchor>`
6. **Per rule** (R calls): `git diff --name-only -z <anchor> -- ':(top,glob)<rule>'` — supplies
   both the disclosure fraction (D5) and the floor check (D4.3)
7. Prepend the context block (D2); build the doc-scoped artefact if over cap (unchanged).
8. Write, print the confirmation, apply the exit 0/1/2 contract — unchanged.

**The honest call count is `4 + R`, not two.** Steps 3 and 4 are the identical invocation with a
different list, which is what "two lists, one mechanism" means; steps 5 and 6 are what disclosure
and the floor cost. Still far cheaper than today's per-candidate unbounded `git log --full-history`,
but the sizing is stated because `d-` implements against it.

**Every path-emitting call takes `-z`.** `docs/conventions/git-path-output.md` requires it and
`CWF::Validate::PerlConventions` **enforces** it for captured `diff`/`status`/`ls-files` — an
un-`-z`'d enumeration turns `cwf-manage validate` red, which § Constraints requires green in the
same commit. Counting is over NUL-split `--name-only` output, so git still owns the matching.

**Verified empirically in a scratch repo, not assumed:**

- An **exclude-only** pathspec needs no positive pathspec.
- `(top)` makes the patterns **repo-root-relative regardless of cwd**.
- **Excludes apply to untracked files** once intent-to-added, and `--numstat` accepts the
  identical pathspec.
- **Exclude magic beats a positive pathspec** — which is why D4.3's floor rejects rules rather
  than re-including paths.

**`list_untracked_files()` survives, for a different reason.** It is no longer needed to build a
diff pathspec, but the END block resets exactly the paths it intent-added
(`@UNTRACKED_TO_RESET`). That is cleanup safety, not filtering, and `git add -N .` would widen
what the reset has to undo.

### Degradation is distinguishable, by a stated discriminator

| Outcome | Signal |
|---|---|
| clean run | artefact written, context block present, exit 0 |
| everything excluded | artefact written, context block present with **non-zero `excluded` records**, confirmation line reports 0 changed files, exit 0 |
| construction failure | **no artefact**, exit non-zero |
| anchor fell back | the `anchor` record names the step and the reason |
| floor violated | the offending rule is dropped and disclosed as such |

## Constraints
- Every exclusion disclosed in-band, with its breadth.
- `$SAFE_PATH` for **paths**; `$SAFE_RULE` for **patterns**.
- Git owns all glob matching; no Perl path classification (set membership over git's output is
  not classification).
- `-z` on every path-emitting git call.
- Perl core only; `use utf8;`; POSIX.
- Hash-registered surfaces: the helper, `cwf-checkpoint-commit`, `security-review-classify`,
  `alignment-resolve`, both exec SKILLs, `security-review.md`, `plan-review.md`,
  `cwf-agent-shared-rules.md`, the glossary, plus the deletion. **Not** the ten agent definitions.
  Digest refresh in the same commit; `cwf-manage validate` green — including section citations.
- Order of work: doc → tests → code.

## Open decisions resolved

| Open decision | Resolved |
|---|---|
| Per-lens membership? | **No.** Both exclusion classes have no surface for any lens |
| production vs doc: counting or membership? | **Counting.** Membership is the glob lists |
| authored vs instantiated? | **Dissolved.** The window answers it for tracked files; one derived glob covers untracked stubs |
| When is "already reviewed" evaluated? | **At checkpoint time**, once, carried forward as an inductive invariant (D1.3) |
| Helper, module, or both? | **Helper only.** The module is deleted, ~70 lines relocated |
| Form of the in-band declaration? | **One** block, typed records (D2) |
| Untracked files? | Included, minus the derived later-lettered glob |
| Where does the checkpoint sha live? | The **following** phase's file — a commit cannot contain its own sha (D1.1) |
| Block header name? | Renamed to `changeset-context`; no keep-it option exists (D6.1) |

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ concerns? Yes — anchor, exclusions, summary contract.
- [x] **Risk**: Yes — anchor change alters what every reviewer sees.
- [ ] **Independence**: **No, deliberately** — a chain; the entry forbids splitting.

**Verdict**: not decomposing. Unchanged from `a-`/`b-`.

## Validation
- [ ] Design review completed
- [ ] Anchor fallback chain verified to widen monotonically
- [ ] Upper-bound anchor check verified to reject a too-new sha (D1.5)
- [ ] Completeness verified for **both** record shapes, including `deferred` (D1.4)
- [ ] `$SAFE_RULE` verified to admit the globs D4 depends on (positive test, not only negatives)
- [ ] Floor verified against a `**` rule (D4.3)
- [ ] D7 measurement run, after-number recorded with its inputs
- [ ] Deletion of `CWF::ChangesetReduction` confirmed with the owner
- [ ] Backlog: 244 closed-by-obsolescence (owner's call), 245/251 entries retired

## Plan Review — design

Plan revision reviewed: `d19b9b77cddce72c57a025e17a6373b4eb23f6df`
Run key: `d19b9b77cddc`

### Security Review

**State**: findings

Summary: A rule that excludes everything cannot be countered by re-including the protected paths, because git's exclude magic beats a positive pathspec — so the stated bound on exclusion-evasion had no mechanism; and the record asserting that a phase was reviewed is sealed by that phase's own checkpoint, so under a per-phase window nothing ever reviews the claim that decides what gets reviewed.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/design/d19b9b77cddc/security.md`

### Best-Practice Review

**State**: findings

Summary: The design kept the before-number that justifies it and dropped the after-number that would falsify it, citing a measurement section that does not exist; and the pattern class was given as a prose admit/exclude table whose "leading colon" clause cannot mean anything under the allowlist shape its anchoring implies.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/design/d19b9b77cddc/best-practice.md`

### Improvements Review

**State**: findings

Summary: The classifier reads exactly one line of the artefact, so which of two blocks comes first decides whether every clean run reports the block as absent — and one typed block removes both that question and the forgeable-neighbour risk the two-block split was justified by; separately the ten agent definitions already link the shared report contract, so listing them as a surface invents work that does not exist.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/design/d19b9b77cddc/improvements.md`

### Robustness Review

**State**: findings

Summary: Requiring the anchor to be an ancestor of HEAD is a lower bound only, so a recorded commit that is too new passes every check and narrows the window past the current phase's own content; and emitting the disclosure block unconditionally contradicts the shipped empty-changeset contract that three separate consumers read.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/design/d19b9b77cddc/robustness.md`

### Misalignment Review

**State**: findings

Summary: Completeness was defined only over the plan-phase review record, but the exec phases record their lenses in a different shape and carry a `deferred` state meaning the code was not reviewed — so the phase with the largest diff never counts as reviewed, the feature does not fire where the measurement was taken, and deferred code would drop out of the window entirely.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/design/d19b9b77cddc/misalignment.md`

### Mechanical check

1 `path-advisory` finding: `.cwf/docs/skills/security-review.md:37` "does not exist". Adjudicated
as a false positive — the checker does not strip a `:<line>` suffix before testing existence. The
path resolves. No action.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None. D6 is **decided by the owner** — the module is deleted as dead code, and
entry 244 closes by obsolescence with it.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**The design shipped essentially as decided.** D1.1–D1.4 held through implementation without
revision; the anchor chain, write-time completeness, and the always-emitted context block are
all in the delivered code and in `security-review.md`.

**§ D1.5 is superseded and states a guard that was wrong twice.** Its upper bound —

> `upper bound: <sha> touches the previous phase's wf file`

— rejects every carried-forward anchor, because a carried-forward anchor by definition does
*not* touch the immediately previous phase's file. Implemented as written, the window silently
reverted to the task baseline on every phase, D1.3 became dead code, and the first
re-measurement came back **20.2% worse than before the change**. Nothing errored and no test
failed: failing wide is fail-safe, which is exactly why it was invisible.

The first correction — "touches NO wf file at or after the current step" — is **fail-open**: a
code-only commit satisfies it vacuously. Two of the five lens reviewers on `f-` found that
independently. The shipped rule has both halves:

```
format:      \A[0-9a-f]{40}\z
ancestry:    git merge-base --is-ancestor <sha> HEAD
not too new: <sha> touches NO wf file of this task lettered at or after <step>
is a ckpt:   <sha> touches AT LEAST ONE wf file lettered strictly earlier
```

`security-review.md` § "The anchor" is the normative surface and carries the corrected form.
Whether this section is written back is an open owner decision, recorded at `g-` and `i-`.

**D1.3 foreclosed NFR3 and nobody noticed.** This section says the completeness logic "moves
rather than disappears", and it was right that the logic had to live somewhere. But it was
moving between two *candidate* designs, neither of which existed — nothing was relocated, and
~143 lines of review-record parser were added. `b-` NFR3 had asked for net code to shrink. The
contradiction survived a five-lens plan review over this file and fired at `g-` as a gate
failure on correct code.

**D1.4 is the decision that proved itself.** The `f-` checkpoint carried `f2b150e` forward
rather than advancing, because `f-` records `## Changeset Review — Code (Deferred)` and a
deferred code review is decisive. The mechanism fired on its own author's changeset, unprompted.

## Lessons Learned

**A rule written as prose in a design doc is code, and it needs the same adversarial reading.**
Both defects here were in four lines of a table. Neither was a coding error; both would have
been caught by someone asking "what commit satisfies this vacuously?" — which is what the two
`f-` reviewers eventually did.

**"Moves rather than disappears" is a claim about two things that both exist.** Between two
candidate designs, nothing moves; something is chosen and something is built. Describing a
net-new mechanism as a relocation is what let ~143 added lines fail to register against a
shrink requirement one phase earlier.

**Ancestry is a lower bound, and this section knew that.** D1.5 correctly identified that
resolvability is insufficient and that a too-new sha passes format and ancestry. It got the
*shape* of the problem right and the *statement* of the fix wrong, twice. Being right about
where the danger is does not mean the guard you write for it is sound.

**Fail-safe failure modes are the hardest to find.** Every wrong version of this guard produced
correct reviews from a wider window. There is no alarm to raise, no test to fail, and no user
complaint. Only deliberate measurement distinguishes "working" from "silently doing nothing" —
which is why `i-maintenance.md` opens its schedule with "compare two numbers on purpose".
