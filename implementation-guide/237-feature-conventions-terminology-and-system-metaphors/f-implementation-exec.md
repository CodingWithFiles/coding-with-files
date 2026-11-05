# Conventions, terminology and system metaphors - Implementation Execution
**Task**: 237 (feature)

## Task Reference
- **Task ID**: internal-237
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/237-conventions-terminology-and-system-metaphors
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Actual Results

### Step 1: Patterns first
- **Planned**: Read the sibling helper and its test as templates; verify the reused
  library surfaces; empirically confirm `git apply --numstat` covers the change kinds a
  `+++ b/` scan drops; confirm list-form invocation.
- **Actual**: Read `best-practice-resolve`, `t/best-practice-resolve.t`,
  `CWF::MarkdownParser`, `CWF::Options`, `CWF::Common`, `CWF::ArtefactHelpers`, and
  `security-review-changeset`'s anchor/pathspec sections. Two empirical probes were run
  in throwaway repos rather than reasoned about:
  1. **`git apply --numstat` completeness** — confirmed it lists a rename (as the
     destination path), a deletion, a binary (`-\t-`), and, critically, a **mode-only
     change**. `-z` yields `<add>\t<del>\t<path>\0` records. Renames arrive as ordinary
     records, *not* the `\0src\0dst\0` shape `git diff --numstat -z` uses.
  2. **Pathspec semantics** — `:(glob)` is **cwd-relative**. From a subdirectory,
     `:(glob)sub/**` matched nothing while `:(top,glob)sub/**` matched correctly. The
     sibling gets away with plain `:(glob)` only because it always runs from the repo
     root. The resolver therefore uses **`:(top,glob)`**, which is not what `c`/`d`
     specified. Also confirmed: a malformed glob (`[` unclosed) exits **0** with no
     output, so git cannot report malformedness — hence the syntactic pre-check.
- **Deviations**: `:(top,glob)` instead of `:(glob)` (above). `_escapes_src` was not
  extracted, per plan.

### Step 2: Test first — `t/alignment-resolve.t`
- **Planned**: assertion groups covering the three field states, containment, caps,
  encoding, collisions, and every D9 fail-open rule.
- **Actual**: Written and driven red-then-green. 21 subtests. Changeset fixtures are
  produced by real `git diff` in throwaway repos (never hand-written diff text), per the
  `e` § Test Environment requirement.
- **Deviations**: two, recorded below as DV10 and DV13.

### Step 3: Minimal implementation
- **Planned**: `path_contained` into `CWF::Common`; the resolver; the D9 filter stage;
  D10 root resolution.
- **Actual**: All done. `CWF::Common::path_contained` is a bare boolean that never dies
  and treats an unresolvable path as **not** contained (absence of proof is failure, not
  permission). The resolver follows the planned pipeline exactly: glob → containment →
  readability probe → index-section probe → `find_field_line` → decode → normalise →
  records → filter → header → encode → `atomic_write_text(mode => 0600)`.
- **Deviations**: three additions forced by the changeset review — DV11, DV12, DV13.

### Step 4: Content
- **Planned**: `## Index Entry` on 11 conventions + the glossary; 4 abstractions; 1
  system metaphor; `alignment-review.md`.
- **Actual**: All written. `Applies-to` authored to the superset test:
  - `perl.md` → `.cwf/**` (**not** `**/*.pm` — the command-helpers are extensionless)
  - `git-path-output.md` → `.cwf/**, scripts/**` (`install.bash` also consumes git paths)
  - `hash-updates.md` → `.cwf/**, .claude/**`
  - `subagent-tool-selection.md` → `.claude/agents/**, .claude/skills/**, .cwf/docs/skills/**`
  - `tmp-paths.md` → `.cwf/**, .claude/**, scripts/**, t/**, docs/**`
  - `commit-messages`, `cross-doc-references`, `design-alignment`, `session-hygiene`,
    `shell-hygiene`, `worktree-process` → **no glob**, each stating in its body why the
    honest superset is unstatable. Omission costs only that the semantic check does the
    work; a narrow-but-plausible glob would hide the convention permanently.
  - The four abstractions carry **four distinct** `Applies-when` values, which is the
    whole point of the D5 per-file split.
- **Deviations**: DV14 — the rationale for each glob decision was initially written
  *inside* the `Applies-when` field and blew the 200-character cap, producing
  `defects: 8` on the first real run. The rationale moved to the body; the field now
  carries the condition alone. This is exactly the failure the cap exists to catch, and
  it caught it.

### Step 5: Wiring
- **Planned**: both agent definitions; the trust boundary in `cwf-agent-shared-rules.md`;
  `plan-review.md` § 0c and a misalignment template; the exec SKILL Prep branch and MAP
  line; `t/exec-changeset-reviewers.t`; `CLAUDE.md` demotion.
- **Actual**: All done. `plan-review.md` § 0 now says three helpers and carries a full
  exit-code branch table for 0c; the exec SKILL Prep #3 carries the equivalent table and
  the explicit "**zero entries still launches the reviewer**" rule.
  `t/exec-changeset-reviewers.t` gained TC-13 (per-lens presence/absence, plus an
  assertion that the SKILL hands the input to *exactly one* reviewer) and TC-14
  (discovery-by-grep gone from both misalignment agents). `CLAUDE.md` § Conventions is
  now a pointer.

### Step 6: Integrity
- **Planned**: record 12 files; refresh the 2 agents, `cwf-agent-shared-rules.md`,
  `CWF::Common`, and conditionally `Validate/Config.pm` and the template.
- **Actual**: **13** records added, not 12 — the plan's own list enumerates
  1 + 6 + 4 + 1 + 1 = 13 and totals it as 12. Arithmetic slip in `d`, corrected here.
  Recorded: `alignment-resolve` (0500), the 6 `.cwf/docs/conventions/*.md`, the 4
  `.cwf/docs/abstractions/*.md`, `.cwf/docs/system-metaphors/task-nesting.md` and
  `.cwf/docs/glossary.md` (all 0444, and clamped on disk to match).
  Refreshed: both agent definitions, `cwf-agent-shared-rules.md`, `CWF::Common`,
  `CWF::Validate::Config` and — unplanned — `CWF::MarkdownParser` (see DV11).
  `.cwf/templates/cwf-project.json.template` is **not** hash-recorded, so no refresh.
  Per-file `git log`/`git diff` verification ran before the refresh: all five
  previously-recorded files showed uncommitted working-tree deltas belonging to this
  task, last committed under Task 235.

### Step 7: Validation
- `prove -r t/` — **green**, 81 files, 1192 tests.
- `cwf-manage validate` — **OK**.
- `alignment-resolve --task-num=237 --phase=plan` against this repo:
  `sources: 17  entries: 17  dropped: 0  skipped: 0  defects: 0  filtered: 0`, with
  `provenance: cwf` for the 12 `.cwf/docs/` sources and `project` for the 5
  `docs/conventions/` ones. **Exactly the planned 17.**
- **Seed case (AC4.2)**: `subagent-tool-selection` is present in the derived set. It was
  absent from the old `CLAUDE.md` enumeration, so a reviewer on the old discovery path
  could not have known it existed.
- **Filtered run** against this task's own changeset:
  `sources: 17  entries: 7  filtered: 10`. The ten withheld are every glob-bearing
  entry. **This is correct for what was reviewed and is not evidence the globs are
  wrong**: the changeset breached the production-line cap, so the artefact under review
  was the *deferred-docs* `.out`, which contains only `implementation-guide/**` markdown.
  No `.cwf/**` path is in it, so `.cwf/**` globs correctly match nothing. The seven
  survivors are precisely the seven no-glob entries — the fail-open rule working.

## Deviations from plan

DV1–DV8 are recorded in `d-implementation-plan.md`. These are additional.

- **DV9 — `:(top,glob)`, not `:(glob)`.** Pathspecs are cwd-relative without `top`
  (verified this turn). `c`/`d` specified plain `:(glob)`, copying the sibling, which is
  correct only because the sibling always runs from the repo root. Since the resolver's
  paths come from `git apply --numstat` (always root-relative), the two sides must agree.
- **DV10 — a JSON number is not rejected as a "non-string" `project-docs-path`.**
  `e` TC-12f listed `42` among the values to reject. Core `JSON::PP` does not preserve
  the number/string distinction for a plain scalar on decode, so that rule is not
  implementable without leaving core — and it would be wrong anyway, since `42` is a
  legal directory name. The implementable and correct rule, which is what is tested, is
  "must be a usable relative path": non-scalar, empty, absolute, `..`-bearing, and
  `.cwf/`-overlapping values are rejected.
- **DV11 — `CWF::MarkdownParser` gained `has_section`.** `d` promised "zero new parsing
  code". This is 12 lines and it was forced by a review finding: `find_field_line`
  returns an empty list for *no such section*, *no such key*, and *unopenable file*
  alike, so the resolver could not distinguish "this file is not an index entry" from
  "this index entry is missing a field". Without the distinction, every ordinary markdown
  file in a consumer's `docs/conventions/` became an entry with `unstated` fields and two
  defects — making `dropped > 0 || defects > 0` permanently true and turning the
  degradation disclosure into a cry-wolf signal. It reuses the existing code-block-aware
  scan and lives in the module that owns that concern.
- **DV12 — every emitted value is sanitised, not only the content-derived ones.**
  `d` Step 3 narrowed `c`'s invariant to "content-derived" fields. `path:`, `skipped:`,
  `dropped:` and `filtered:` are **filename**-derived, and POSIX permits a newline in a
  basename — so a file planted in the project-owned docs root could open a
  ` ```cwf-review ` fence by the back door that `normalise()` closes at the front.
  `c`'s wording was right and `d`'s was a regression; `c` is restored. Covered by TC-5b.
- **DV13 — a `skipped:` disposition was added.** Four dispositions now, not three, and
  the arithmetic invariant is `sources == entries + dropped + skipped + filtered`.
  `skipped` is explicitly **not a fault**: it means the file has no `## Index Entry`, so
  it is not an index entry at all. This is what makes pointing `project-docs-path` at a
  pre-existing `docs/` directory safe.
- **DV14 — glob rationale moved out of `Applies-when`** (see Step 4).
- **DV15 — the `.out` is 5,982 bytes, not the "≤ 4KB" `e` predicted.** Summaries and
  conditions are full sentences, which is what makes them useful to a reviewer. Still
  roughly a tenth of reading the 65 KB convention corpus, so NFR1's intent holds even
  though its stated number does not. Recorded rather than quietly re-scoped.

## Changeset Reviews

All five ran in parallel on the deferred-docs `.out`. The PostToolUse interceptor hook
did **not** redact the results (agent and settings definitions load at session start, so
the Task 234 hook is not live in this session), so the documented fallback was used:
`security-review-classify --dir <scratch> --phase implementation-exec`, which is the sole
classifier. All five returned `findings`.

**Note on what these reviews saw**: the code changeset breached the production-line cap
(1475 > 1000), so the reviewers were given the docs portion — task 237's own wf files —
and code review is deferred. Their findings are therefore against the *specification*,
which is why several report defects the shipped code does not have. Each is adjudicated
below rather than accepted or dismissed wholesale.

### Security Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-237/security-review-output-implementation-exec.out`

1. **Unvalidated `git diff` anchor → arbitrary file write.** Correct about the plan text,
   which leaves `<anchor>` undefined. **Not present in the code**: `resolve_anchor()`
   matches `^- \*\*Baseline Commit\*\*:\s+([0-9a-f]{40})\s*$` and then confirms the object
   with `rev-parse --verify`, so no value beginning `-` can reach git. Recorded so the
   plan's silence is not mistaken for the implementation's.
2. **Two path-emitting git calls missing `-z`.** Correct about the plan text; the code
   passes `-z` on both. Sharp because it is this task's *own* convention
   (`git-path-output.md`) — noted, and the code is right.
3. **Normalisation narrowed to content-derived fields.** **Valid and fixed** — DV12.
4. **`diff.noprefix` misclassified.** Investigated empirically: `git apply` **refuses**
   a noprefix diff outright ("diff header lacks filename information when removing 1
   leading pathname component"), so it lands on the existing `numstat-failed` fail-open
   rather than yielding wrong paths. The underlying concern — a *wrong but parseable*
   path list fails closed — is real, so a cross-check was added anyway: if the derived
   list agrees with **nothing** in the anchor's own diff, filtering is disabled.
5. Pattern-risk notes on `--` positioning and `git apply`'s argv: acknowledged, no change.

### Best-Practice Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-237/best-practice-review-output-implementation-exec.out`

1. **Contract kept in step by manual audit rather than POD.** Fair, and it lands on this
   task's own NFR3. **Deferred deliberately**: converting one helper to `Pod::Usage` while
   28 siblings use `CWF::Options` would trade a documentation duplication for a
   consistency divergence, and consistency is the higher-value property here. Repo-wide
   posture question, not a Task 237 one.
2. **Unenumerated defect reason codes.** **Valid and fixed** — `alignment-review.md` now
   carries the full reason-code table, beside the numeric constants it already pinned.
   The reviewer is right that a code set consumed by a program is an API.
3. **Hand-rolled parser vs `Getopt::Long`.** Pre-existing repo-wide decision this task
   inherits. No change; noted.

### Improvements Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-237/improvements-review-output-implementation-exec.out`

1. `d` Step 2 restates `e`'s test cases; 2. D9/D10 rationale repeated across `c`/`d`/`e`.
   Both correct. **Not acted on**: those are committed planning files, and rewriting them
   after the fact would destroy the record of what was actually decided when. Carried into
   the retrospective as a wf-authoring lesson.
3. **A second containment implementation left uncollapsed.** Correct — `delete`'s
   `check_realpath_contained` is now duplicated by `CWF::Common::path_contained`. `d`
   Step 1 explicitly scoped repointing out of this task. **Backlog item added** rather
   than silently left, since un-flagged duplication is precisely the drift this feature
   exists to surface.

### Robustness Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-237/robustness-review-output-implementation-exec.out`

1. **No specified behaviour for a file with no `## Index Entry`.** The sharpest finding
   in the MAP and the one with the worst consumer impact. **Valid and fixed** — DV11+DV13.
2. **`project-docs-path` not rejected when it overlaps `.cwf/`.** **Valid and fixed**:
   such a value would relabel hash-tracked shipped sources as untrusted `project` content
   and double the set. Now rejected with `project-docs-path-overlaps-the-shipped-tree`.
3. **Fixed counts contradict AC1.1's anti-fragility rationale.** Correct about the plan
   text. `t/alignment-resolve.t` asserts **no** fixed count — it uses synthetic repos
   throughout — so no fragile test was written. The `17` lives only in `d`/`e` prose and
   in this file's Step 7 record, where a point-in-time number is appropriate.
4. **`<anchor>` unowned in the D9 matrix.** Correct that `c`/`d`/`e` never define it.
   The code closes it (baseline-commit only, deliberately **no** merge-base fallback: a
   wrong anchor fails *closed*, whereas no anchor merely disables filtering, so guessing
   would buy a failure mode for nothing). The rule and its rationale are recorded in the
   helper's own comment and in `alignment-review.md`'s fail-open matrix.
5. **NFR5's "never fails the phase" superseded unrecorded.** Correct. Resolver exit 1 →
   `error`, no agent — matching the best-practice sibling and the "broken must never read
   as clean" rule. This *is* an inversion of NFR5 as written, recorded here so the
   requirement is not read as still binding.

### Misalignment Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-237/misalignment-review-output-implementation-exec.out`

1. **Documented git calls omit `-z`** — same as security #2; plan text only.
2. **The pre-filter withheld the conventions this changeset violates.** The most
   interesting finding: the reviewer noticed it caught finding 1 only because
   `shell-hygiene` (no glob) duplicates the rule, while `git-path-output` and `perl` had
   been filtered out. Adjudicated: on this run the withholding was **correct**, because
   the artefact under review was the docs-only deferred portion containing no `.cwf/**`
   path. The general concern — a wf file specifying code is not matched by code-shaped
   globs — is real but narrow: the plan phase does not filter at all, and a normal exec
   run contains the code. Widening `perl.md` to `implementation-guide/**` would make it
   match every task and defeat D9 entirely. Recorded for `g` to judge, not patched.
3. **`design-alignment.md` still points at the removed `CLAUDE.md` enumeration.**
   **Valid and fixed** — that section now points at the directories and the index block.
   A genuine dangling reference created by this task's own D6.
4. **New terms not added to the glossary.** **Valid and fixed** — the sharpest instance,
   on a task whose goal names terminology. Added: *abstraction*, *alignment set*,
   *applies-to / applies-when*, *index entry*, *provenance*, *system metaphor*.
5. **Citation form** in the plan files. Correct; committed planning text, not amended.
6. **`cwf-` prefix contradiction.** `design-alignment.md` requires the prefix on every
   helper; 18 of 28 helpers lack it and `glossary.md` scopes the prefix to `.claude/`
   artefacts. The new helper follows sibling practice. The contradiction is pre-existing
   and repo-wide. **Partly fixed**: the canonical-location table gained rows for
   conventions, abstractions and system metaphors, which was a real gap this task created.

## Blockers Encountered

None. Two self-inflicted defects were found and fixed during execution:
- `sort glob_quoted(...)` parses as `sort SUBNAME LIST`, so the source globs were never
  expanded and every source was reported "dropped". Caught by the tests failing on the
  first run.
- The `Applies-when` fields initially carried their own rationale and breached the
  200-character cap (DV14).

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed — except NFR5, whose
      "never fails the phase" clause is deliberately superseded (Robustness #5), and
      NFR1's 4 KB figure (DV15). Both recorded, neither smoothed.
- [x] All design guidance in c-design-plan.md followed, with DV9–DV15 recorded
- [x] No planned work deferred without approval — the one scoped-out item (repointing
      `delete` at `path_contained`) was `d`'s own decision and is now a backlog entry
- [x] If work deferred: backlog item created

**Not done here, by plan**: the `h-rollout.md` tamper-evidence upgrade note (a `h`
deliverable), and the behavioural cases TC-15–TC-20, which require a **fresh session**
because agent definitions load at session start. That constraint is why TC-13/TC-14 are
asserted against the files rather than against live agent behaviour.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec 237
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- **The cap caught its own author.** Writing rationale into a capped one-line field
  produced `defects: 8` on the first real run. The mechanism worked on the person who
  designed it, which is the strongest evidence it will work on someone else.
- **`find_field_line`'s three-way ambiguity is a trap worth naming.** `d` had already
  identified that `extract_field` returns `Unknown` for three different conditions and
  routed around it — and the *same* ambiguity in `find_field_line` (empty list for no
  section / no key / unopenable) still produced the worst consumer-facing defect in the
  task. Identifying a hazard in one function does not immunise you against it in its
  sibling.
- **A docs-only over-cap deferral is a genuinely different review.** Every reviewer
  correctly noticed it was reviewing a specification rather than code, and several
  reported defects the code does not have. That is the system working, but it means an
  over-cap exec review needs its findings adjudicated against the artefact, not accepted
  at face value.
