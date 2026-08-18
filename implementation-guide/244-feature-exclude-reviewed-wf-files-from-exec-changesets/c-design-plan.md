# Exclude reviewed wf step files from exec changesets - Design

**Task**: 244 (feature)

## Task Reference

- **Task ID**: internal-244
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/244-exclude-reviewed-wf-files-from-exec-changesets
- **Template Version**: 2.1

## Goal

Specify how `security-review-changeset` decides that an earlier-phase wf step file is
already-reviewed-and-unchanged, and what it emits in place of the content it omits.

## Design Priorities

Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences

Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — A file is unchanged-since-review iff it has been written exactly once

**Decision.** For a candidate wf step file `f`, take its full commit list oldest-first,
`L(f)`. Let `A(f) = L[0]` (the commit that added it) and `C(f) = L[-1]` (its last touch).

```
f is unchanged-since-review  <=>  |L(f)| == 2  and  f has no uncommitted modification
review point W(f)            =   L[1]          # the commit that authored it
```

Nothing else. No successor phase, no written-ness test, no branch-order comparison, no
position map, no ancestry check between two different files' commits.

**Rationale.** CWF creates all ten template files in one commit and the checkpoint-commit
rule then commits each phase's file once, in its own commit, *after* that phase's review
has run. So a file with exactly two commits — created, then authored — is a file whose
current content is its reviewed content. A third commit is, by construction, a touch
after the phase that owned it closed: post-review drift.

The whole rule is a count and an equality on one file's own history. That is the
property that makes it testable (BP-1) and that removes four classes of failure the
first draft carried, listed under "Rejected" below.

**Superseded first draft.** The reviewed design derived the review point from *other*
phases — "the later phases are the clock", `R(f)` = earliest last-touch among written
later-lettered files. It is replaced, not adjusted, because it had a structural gap the
improvements review found: the immediately-preceding phase never has a committed
successor at the moment the helper runs, so it could never be omitted. At
`testing-exec` that means `f-implementation-exec.md` is always supplied — and the folded
backlog item names exactly that file as the emblematic waste ("its `f-` record is long
because it documents every reviewer adjudication, and `g-`'s changeset then included that
record in full"). A rule that cannot omit the single largest item it was built to omit is
the wrong rule. Under D1 it is omitted like any other.

**Trade-offs.**
- A file legitimately revised twice inside its own phase reads as drift and is supplied.
  Over-inclusion, the safe direction (FR8), and rare.
- Where task creation is folded into the a-phase commit — as it was on this very task,
  `9a06de0` created all ten templates *and* carried `a-task-plan.md`'s authored content —
  `A(f)` also carries content, so `|L| == 2` reads as "created then authored" when the
  truth is "authored then amended". This affects only `a-`, which no earlier-lettered file
  depends on. Detectable if it ever matters: the creation commit touches every wf step
  file at once. Recorded rather than handled.
- Depends on the checkpoint-commit-per-phase convention. Where it was not followed, the
  rule degrades to inclusion, never to a wrong omission.
- Does not distinguish "reviewed" from "committed". A phase file committed but never
  reviewed counts as reviewed. Accepted: the plan MAP runs before the checkpoint commit in
  every plan-phase skill, so the two coincide by construction.

**History is read unbounded, not `<anchor>..HEAD`.** This is deliberate and load-bearing.
`$anchor` is read from the `**Baseline Commit**:` field *inside* `a-task-plan.md`, which
is itself a candidate for omission. Bounding the classification by the anchor would make
the omission decision depend on the content of a file it can omit — a self-concealing
redaction primitive, and precisely the NFR4 violation the requirements forbid. Advancing
the recorded baseline would shrink the range, empty out `L(f)` for a genuinely drifted
file, and hide the tampered line itself. Reading full per-file history removes the anchor
from the classification path entirely; the anchor keeps its existing role in the *diff*,
where it is not a trust boundary.

**Rejected — the two-anchor mechanism.** `b-` § "Design Input Carried Forward" recorded
it: diff production files from the existing anchor and task-doc markdown from a later
anchor, so unchanged prose falls out for one extra `git diff` and no per-file state. It is
materially smaller than D1 and it is rejected on correctness, not size. A single doc
anchor cannot detect an earlier-phase file amended between its own phase and the anchor
phase — which is `b-` FR3's AC verbatim, "drift in a file the current phase did not touch
is still caught". Correctness outranks the saving.

**Rejected — commit-message parsing.** The checkpoint-commit subject shape is not stable
in practice (this repo's history carries both `Task 244 (a): …` and older
`Task <n>: Complete <phase> phase` forms), and a rule keyed on a message is one an author
defeats by typing.

**Rejected — a recorded review marker.** `b-` narrowed this: existing repository state
already answers the question, so new state needs a justification it does not have.

### D2 — The candidate set comes from `get_workflow_files()`, not a literal list

**Decision.** Candidates are this task's own wf step files lettered strictly earlier than
the current `--wf-step`, present in `@included`, and regular files. The filename set and
its letter ordering come from `CWF::WorkflowFiles::get_workflow_files($task_info->{type})`
— the existing per-type a–j source of truth. `resolve_num()` already returns `type`; the
helper currently reads only `full_path` from it.

**Rationale.** A literal list in the helper would be a third copy of the a–j names, and a
hand-rolled step→letter map would sit alongside the existing `%WF_STEP`. Reusing
`get_workflow_files` also supplies the letter ordering for "strictly earlier" for free, as
an array index, and handles per-type subsets (a `bugfix` has no `b-`) without a table.

`directory-structure.base-path` is a discount pathspec, not a classifier. Using it to
decide omission would be a whole-tree bypass — the Task 223 lesson.

**v2.0 tasks.** `get_workflow_files` routes v2.0 to `a-plan.md … h-retrospective.md`. The
routing is followed, so v2.0 tasks classify normally. If routing yields nothing, no file
matches and everything is supplied — safe, and now stated rather than accidental.

**Scope.** The resolved task directory only. A parent's or child's wf step files are never
candidates; cross-task drift is out of scope and inclusion is the default.

**Non-regular files.** Handled in the classifier, not by pre-filtering (see D5): a symlink
or dangling symlink at a wf-step path is *classified* as `not-regular-file` and supplied,
so the disposition appears in the record. Pre-filtering it out of the candidate set, as
the first draft did, made the reason code unreachable and the disposition invisible.

**Deletion and rename.** A deleted candidate is classified `deleted` and supplied. A
rename is a deletion of the old path plus an unmatched new path, so both halves are
supplied. Both are drift under `b-` FR3 and both now carry their own record line rather
than being absorbed under a code that reads as "symlink".

### D3 — Drift is supplied as a post-review diff, anchored at `W(f)`

**Decision.** A drifted `f` is supplied as `git diff W(f) -- f`, not as part of the
anchor-wide diff. The changeset artefact contains, in order: the disclosure block (D5),
the anchor-wide diff over every included path except omitted and drifted candidates, then
one `git diff W(f) -- f` hunk per drifted candidate.

**Rationale.** The reviewed content is `f` as it stood at `W(f)`; the reviewer needs what
changed since, not the file's whole task history. Where `W(f)` is unresolvable the file
falls back into the anchor-wide diff.

**Consequence for `b-` FR2 AC2 — the AC is wrong and is being corrected.** It reads
"minus exactly the lines of the omitted files". Re-anchoring drifted files at `W(f)`
shrinks their hunks too, so the count also falls by the pre-review portion of every
drifted file. The AC as written is unsatisfiable by the better design. `b-` FR2 AC2 is
restated as "minus the omitted files' lines, minus the pre-review portion of each drifted
file", so the reduction stays a checkable number. That edit to `b-` is itself made in this
phase and will show as drift on `b-` at the next exec MAP — which is the feature working.

### D4 — The reduction governs both artefacts, at the call site

**Decision.** The omitted-path set is excluded from the cap-breach `-docs.out` artefact by
appending `:(exclude,literal)<path>` pathspecs **at the `-docs.out` call site**:

```
capture_git('diff', $anchor, '--', $doc->{include}, @omit_specs)
```

`doc_pathspec()` is not modified. Its signature, its single-config-read invariant, and the
cap path are structurally untouched.

**Rationale.** `doc_pathspec()` returns one hashref feeding two consumers: `{exclude}`
into `count_production_lines()` and `{include}` into the doc diff. Threading the omitted
set through the sub would put the reduction one mistake away from moving the production
count, contradicting NFR5. Excluding at the call site makes "the production count is
untouched" structural rather than reviewed.

`literal` is required, not decorative: omitted paths come from git output, not from a
validated allowlist, so a path containing `*`, `?` or `[` under a bare `:(exclude)` would
be fnmatch-expanded and over-exclude — content silently dropped from the doc review, the
direction FR8 forbids. The helper already distinguishes these deliberately, using
`:(glob,exclude)` only where the pattern genuinely is a glob.

Leaving `-docs.out` alone was the alternative and is rejected: it is written precisely on
cap breach, when the full earlier-phase prose would return on exactly the largest
changesets.

### D5 — One disclosure block, prepended to both artefacts

**Decision.** The helper prepends a disclosure block to the primary artefact **and to
`-docs.out`**. One vocabulary throughout: the verdict is `omitted` or `supplied`, and every
reason code maps onto exactly one of the two.

```
# changeset-reduction: candidates=5 omitted=3 supplied=2
# omitted   a-task-plan.md            unchanged-since W=763436d
# omitted   b-requirements-plan.md    unchanged-since W=1f2c3d4
# omitted   c-design-plan.md          unchanged-since W=1f2c3d4
# supplied  d-implementation-plan.md  changed-after W=9ab8c7d
# supplied  e-testing-plan.md         uncommitted-modification
```

**Reason codes** (closed set; every code but the first resolves to *supplied*):

| Code | Meaning |
|---|---|
| `unchanged-since` | `\|L(f)\| == 2`, clean working tree — the only omitting code |
| `changed-after` | `\|L(f)\| > 2` — post-review drift, payload anchored at `W(f)` |
| `never-authored` | `\|L(f)\| == 1` — template stub, never reviewed |
| `untracked` | no commit history at all — authored but never committed |
| `uncommitted-modification` | working tree differs from `HEAD` |
| `deleted` | candidate absent from the working tree |
| `not-regular-file` | symlink, dangling symlink, or other non-regular file |
| `unresolvable-history` | a git query for `L(f)` failed |
| `unsafe-path` | path contains a newline or control character (see below) |

Every field is helper-derived — path, count, sha, code from the table. No prose is ever
quoted out of an omitted file; quoting would reintroduce the injection surface the
omission removes.

**Path safety.** "Helper-derived" guarantees the field *values* are not attacker prose; it
does not guarantee the record *structure* survives them. The block is line-oriented with
`#` as the record marker, so a candidate path containing a newline could inject a forged
`# omitted … unchanged-since` record into a block the reviewer trusts. A candidate whose
path contains a newline or control character is therefore never omitted, is classified
`unsafe-path`, and its path is emitted git-C-quoted.

**Non-fatal git for the classification path.** `capture_git` exits 1 on any non-zero git
status, so a genuinely unreadable history would produce no changeset rather than today's
changeset — smaller than smaller, against NFR5. The `L(f)` queries therefore use a
non-fatal capture that returns a failure indication, mapped to `unresolvable-history` and
a supplied verdict. D6's predicates already use `git_check` correctly; this extends the
same discipline to the `git log` pass.

**Cost, stated accurately.** The block is *not* free — it is prefill input the reviewer
reads and carries for the rest of its context. It is bounded at one line per candidate,
against the full earlier-phase diff it displaces, which is the trade that makes it worth
having. The first draft claimed "zero reviewer tokens"; that was false and it was doing
rationale work.

**Format note.** The `#` prefix is a deliberate divergence from
`.cwf/scripts/command-helpers/alignment-resolve`'s render (unprefixed counts line, YAML-ish
records): this block is prepended to a git diff, where `#` is inert. The shape borrowed is
the *contract* — disclose every withholding, with a closed reason-code set — not the
punctuation.

### D6 — Silence is detected, not merely distinguishable

**Decision.** Absence of the disclosure block is checked at the changeset handoff in the
two exec skills, and reported as a degraded run in the REDUCE alongside `missing:` and
`error` reviewers. An absent block is never read as "nothing was omitted".

**Rationale.** The first draft asserted absence was "distinguishable" and named no
consumer that detects it. `b-` FR6's AC is that silence is never read as consistency,
which needs something that fails on silence. This is that something.

**Assumption — owner decision 1.** `b-` § "Owner Decisions Required" item 1 is unresolved.
This design takes reading **(a)**: the disclosure block discharges FR6 on every run, and
the semantic reviewer obligation ("does the implementation match the plan") fires only
when the block reports drift. Reading (b) — every exec reviewer emits a semantic answer
every run — is a one-line change to the reviewer instruction docs on top of this design;
nothing here forecloses it. Flagged rather than assumed silently because it is
goal-adjacent.

### D7 — Unconditional, in the existing helper, no new CLI surface

**Decision.** No new option, no new config key, no new module. `--wf-step=<step>` keeps its
exact call shape; exit codes `0`/`1`/`2` keep their meaning.

**Deferred — owner decision 2.** Lever 2 (per-lens payload differentiation) is not designed
here. `b-` recommends gating the split on FR9's post-reduction figures; deciding it now
would mean five payload artefacts and five ways for the cap and `-docs.out` contracts to
diverge, against NFR3.

## System Design

### Component Overview

Three subs. The split is justified by testability (priority #1), not by reuse — and the
two collectors are single-callsite by design, which
`.cwf/docs/dead-code-audit.md` § "Plan-time heuristics" asks to be justified explicitly:

- **`collect_wf_history($task_dir)`** — one `git log --format=%H --name-only -z -- <task_dir>`
  pass over the task directory, parsed into `{ path => [shas oldest-first] }`. Replaces the
  two-`git-log`-per-file scheme of the first draft (~21 invocations for ten files) with
  one. In-idiom: the helper already parses `git diff --name-only -z` and `--numstat`.
  Non-fatal on git failure.
- **`collect_wf_state($task_dir, \@candidates)`** — per-candidate filesystem and
  working-tree facts: regular-file test (`-l` then `-f`), existence, and
  `git diff --quiet HEAD -- <path>`. Returns a plain hash.
- **`classify_wf_files(%args)`** — **pure**. Takes the two collected structures plus the
  candidate list and the task type; returns one record per candidate:
  `{ path, verdict, review_point, reason_code }`. No git, no filesystem. Named arguments,
  because it exceeds three parameters.

**Testability, which drove the shape.** The first draft made the classifier call the git
collectors itself, which meant every one of nine reason codes needed a fixture repository
shaped to produce it — and `unresolvable-history` needed a corrupt object store, i.e. it
was untestable. With the facts injected as data, all nine codes and the `|L| == 2` rule are
table-testable with literal inputs, and the collectors shrink to thin, separately-tested
readers. Boundary cases that become cheap: empty candidate set, `--wf-step=a` (no earlier
letters), `|L|` of 1/2/3, and a path with an embedded newline.

**Return conventions.** `classify_wf_files` returns a list of hashrefs; on nothing to
classify it returns an empty list, never `undef`. The collectors return `(\%data, $ok)`;
on failure `$ok` is false and `%data` is empty — a bare `return;` is used for the failure
path, never `return undef`, since with eight of nine codes resolving to *supplied* the
failure path is a common path rather than an exceptional one.

### Data Flow

1. `@included = (@changed, @untracked)` — unchanged.
2. Candidates derived (D2) from `@included` and `get_workflow_files($type)`.
3. `collect_wf_history` + `collect_wf_state` gather facts.
4. `classify_wf_files` partitions into omitted / supplied, with a review point for each
   `changed-after`.
5. Primary diff over `@included` minus omitted minus drifted; one `git diff W(f) -- f`
   appended per drifted file.
6. Disclosure block prepended; artefact written atomically as today.
7. Production count runs over the **unreduced** `@included` — deliberately unchanged, so
   the cap cannot move (NFR5).
8. On cap breach, `-docs.out` diff with `:(exclude,literal)` per omitted path, and the same
   block prepended (D4, D5).

**Ordering constraint.** The working-tree cleanliness probe in step 3 must run **before**
the existing `git add -N` intent-to-add, which changes what an index-based test sees for
untracked paths. It sits with the existing dirty probe, which is already placed before the
intent-to-add for the same reason.

### Interface Design

No public interface changes. Observable deltas:

- **Artefacts**: both gain the leading `# changeset-reduction:` block; the primary loses
  the omitted files' hunks; drifted files' hunks are anchored at `W(f)`.
- **stdout**: unchanged.
- **stderr**: the existing summary line gains `, reduced <K> wf files`; `--verbose` gains
  one line per candidate in the D5 format.
- **Exit codes**: unchanged.

## Constraints

- Perl, core modules only. Git is the only source of historical state.
- **Encoding**: `use utf8;` governs source encoding only. This change reads `git log`
  output and re-emits task-doc paths into the artefacts, so the git-output handles and the
  artefact write handle must carry `:encoding(UTF-8)`. The helper's existing handles are
  reused unchanged where they already do; this is stated because the constraint list
  otherwise reads as if `use utf8;` discharged the question.
- `security-review-changeset` and the five `cwf-*-reviewer-changeset.md` agent definitions
  are hash-recorded — entries refreshed in the same commit, permission drift clamped on
  sight (`.cwf/docs/conventions/hash-updates.md`).
- Both copies of the contradicted invariant are updated in this change: the helper header
  banner, and `.cwf/docs/skills/security-review.md:35`.
- Agent-definition edits are session-cached; end-to-end verification needs a fresh session.
  `classify_wf_files` is fully verifiable in-session.

## Known Degradations

Recorded so a future reader does not diagnose them as bugs:

- After this repo's squash-onto-task-branch step, every wf step file has `|L| == 1` and
  every candidate classifies `never-authored` → supplied. Correct direction, full
  inclusion, no saving. The reduction is a mid-flight-task optimisation by nature.
- A task whose creation commit also carried a-phase content reads `a-` ambiguously (D1
  trade-offs).

## Decomposition Check

- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No — D1 is one rule; D3/D4/D5 are its output
      sites. The borderline signal carried since planning is now closed.
- [ ] **Risk**: high-risk isolable components? No.
- [ ] **Independence**: separable parts? No.

**Outcome**: 0 signals triggered. No decomposition.

## Validation

- [x] Design review completed — 5/5 reviewers reported findings; D1 replaced as a result
- [x] D1 rule verified against this task's own commit history
- [ ] Integration points verified: `@included` assembly, the `-docs.out` call site, the cap
      count, `get_workflow_files` routing

## Status

**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

D1 (`|L(f)| == 2` and clean tree) shipped unchanged, with the guard ladder expanded from
the sketch here to nine ordered reason codes. The purity decision — classifier takes
literal inputs, caller collects the facts — shipped as designed and is what made the
ladder exhaustively testable at `g-`.

One rationale in this file was **corrected during execution**: the "self-concealing
anchor" argument for reading history unbounded overstated the threat. Bounding history to
the anchor would in fact be fail-safe for the omit decision (a shorter list means
`|L| < 2` means supplied). The real reason is the review *point*: a file authored before
the anchor and drifted after it must be anchored at its own authoring commit, which an
`<anchor>..HEAD` read cannot name. Corrected here and in the module POD.

## Lessons Learned

Choosing purity for a testing reason paid twice — once at `g-` (nine codes and seven
precedence overlaps became a table rather than nine fixture repos) and again at `i-`,
where the diagnosis path for a suspected misclassification starts with a table row. The
price was one extra argument-collection layer in the caller.

The design under-specified merge behaviour. It reasoned about `L(f)` as though
`git log --name-only` reports every commit that touched a file; it does not report merges
at all. Two independent reviewers found this at `f-`. A design that depends on a tool's
output shape should state the flags that produce that shape.
