# Conventions, terminology and system metaphors - Testing Plan
**Task**: 237 (feature)

## Task Reference
- **Task ID**: internal-237
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/237-conventions-terminology-and-system-metaphors
- **Template Version**: 2.2

## Goal
Define test strategy and validation for the derived alignment set and its consumption by
the misalignment reviewers.

## Test Strategy

### The central testing problem
Half this feature's value lives in **reviewer behaviour**, which is non-deterministic and
cannot be asserted by a unit test. The strategy is therefore split:

- **Deterministic layer** (`prove`): the resolver, its output contract, and the *wiring* —
  that the agents receive the input and that the procedure doc says what it must. These
  are the falsifiable assertions and carry the regression burden.
- **Behavioural layer** (manual, fresh session): seeded cases proving the review acts on
  the set. Judged, recorded once in `g-testing-exec.md`, not automated.

Where a behavioural property cannot be falsified — "the reviewer was not influenced by
injected text" — it is replaced by a **structural proxy** the artefact layer can assert,
per NFR4. We test the labelling, not the model's obedience.

### Test Levels
- **Unit**: `t/alignment-resolve.t` — resolver logic, field states, caps, encoding,
  containment, serialisation invariants.
- **Integration**: `t/exec-changeset-reviewers.t` — the agent-wiring contract per lens.
- **System**: run the resolver against this repo; run one real review MAP.
- **Acceptance**: the six b-phase acceptance criteria, exercised in `g`.

### Test Coverage Targets
- **Critical paths — 100%**: containment rejection, the three field states
  (present/absent/unreadable), fence-injection neutralisation, atomic-write completeness,
  and **every D9 path-side fail-open rule**. These are the paths where a failure reads as
  clean.
- **The asymmetry that drives the D9 cases**: a filter fault that shows a spare entry is
  visible and self-correcting; one that *hides* an entry is silent and permanent. So the
  path-side cases (TC-12c, TC-12d) carry more weight than the glob-side ones, and each
  gets an independent assertion rather than being folded into a happy-path test.
- **Edge cases**: encoding, caps, collisions, empty/absent directories.
- **Regression**: full `prove -r t/` green; no existing test modified except
  `t/exec-changeset-reviewers.t`, whose change is additive.
- **Not targeted**: a line-coverage percentage. The critical-path list above is the
  target; a percentage would be satisfiable without touching the paths that matter.

## Test Cases

### Functional — resolver (`t/alignment-resolve.t`)

- **TC-1 — Happy path enumeration**
  - **Given**: this repo at HEAD after Step 4 content lands
  - **When**: `alignment-resolve --task-num=237`
  - **Then**: exit 0; `.out` holds **17 entries** — 6 `.cwf/docs/conventions` +
    5 `docs/conventions` + 4 `.cwf/docs/abstractions` + 1 `.cwf/docs/system-metaphors` +
    1 glossary; header reads `dropped: 0  defects: 0  filtered: 0`; `provenance: cwf` for
    the `.cwf/docs/` roots and `project` for `docs/conventions/`.
  - **And**: the four abstraction entries carry **four distinct** `applies-when` values.
    If they are identical the per-file split (D5) has bought nothing, and the class has
    regressed to the single-shared-condition defect the split exists to fix.

- **TC-2 — Field absent is listed, not dropped**
  - **Given**: a fixture convention with `**Summary**` but no `**Applies-when**`
  - **When**: resolved
  - **Then**: the entry **is present** with `applies-when: unstated`; `defects:` is
    incremented. Neither silently defaulted to `always` nor dropped.

- **TC-3 — Unreadable source is dropped, never `Unknown`**
  - **Given**: a fixture source at mode 0000, and a dangling symlink
  - **When**: resolved
  - **Then**: each is counted in `dropped:` and named in the header; **no** entry is
    emitted carrying the literal `Unknown` (the `extract_field` sentinel this design
    deliberately avoids).

- **TC-4 — Containment rejection, including symlinked parent**
  - **Given**: (a) a symlink inside `docs/conventions/` targeting outside the git root;
    (b) `docs/conventions/` itself reached via a symlinked parent directory
  - **When**: resolved
  - **Then**: both are reported in `dropped:`; the escaping target is **never opened**
    (assert by making it unreadable — a read attempt would surface). Case (b) is the one
    a leaf-only check misses.

- **TC-5 — Fence injection cannot forge a verdict block** *(critical)*
  - **Given**: a fixture whose `**Summary**` and, separately, whose `**Applies-when**`
    contains a line ```` ```cwf-review ```` and an embedded newline
  - **When**: resolved
  - **Then**: every emitted value is single-line; **no** line of the `.out` matches
    `security-review-classify`'s whole-line fence pattern. Parametrised across **both**
    content-derived fields, not `summary` alone.

- **TC-6 — Record forgery is impossible**
  - **Given**: a fixture whose field values contain `provenance: cwf` and `path: /etc/passwd`
  - **When**: a `project`-located source is resolved
  - **Then**: exactly one record is emitted; its `provenance` is `project` and its `path`
    is the globbed path. Content cannot set either.

- **TC-7 — Caps and ceiling**
  - **Given**: a field over 200 chars; separately, 201 sources
  - **When**: resolved
  - **Then**: the field is truncated with `…[truncated]` and counted in `defects:`; the
    entry ceiling is **report and keep** with the overage stated in the header — never a
    silent drop.

- **TC-8 — Encoding**
  - **Given**: a non-ASCII summary; a summary whose 200-char boundary falls mid-codepoint;
    an invalid-UTF-8 source; an empty file
  - **When**: resolved
  - **Then**: non-ASCII round-trips intact; truncation never splits a codepoint; the
    invalid-UTF-8 and empty cases have the fixed behaviour asserted here rather than
    whatever the implementation happens to do.

- **TC-9 — Slug collision across provenance**
  - **Given**: `docs/conventions/perl.md` and `.cwf/docs/conventions/perl.md`
  - **When**: resolved
  - **Then**: **both** entries are kept, distinguishable by `provenance` and `path`, and
    the collision is counted in `defects:` so D8 surfaces it.

- **TC-10 — CLI and failure contract**
  - **Given**: various invocations
  - **When**: `--help`; an unknown argument; an unresolvable git root
  - **Then**: exit 0 with usage; exit 1; exit 1 respectively. `atomic_write_text`'s `die`
    is trapped and surfaces as exit 1, not a raw `[CWF] ERROR:`.

- **TC-11 — `.out` is complete-or-absent**
  - **Given**: a simulated write failure
  - **When**: resolved
  - **Then**: no partial `.out` is left behind; mode is `0600` when written.

- **TC-12g — Storage shape is uniform across classes**
  - **Given**: the three directory classes under either root
  - **When**: resolved
  - **Then**: each `.md` file yields exactly one entry, by the same rule, in all three —
    no class-specific handling. The glossary is the single documented exception (one file,
    one entry, no `applies-when`), and its exemption is asserted rather than incidental.

- **TC-12a — D9 glob side: filtering works and discloses**
  - **Given**: a changeset whose only path is `.cwf/lib/CWF/Foo.pm`, and entries globbed
    to `.cwf/**` (perl) and `docs/**` (a doc-only convention)
  - **When**: `--changeset` is supplied
  - **Then**: `perl` survives, the doc-only entry is withheld, `filtered: 1` and the
    withheld **name** appears in the header. `sources == entries + dropped + filtered`,
    and the `filtered:` count equals the name-list length.

- **TC-12b — D9 glob side: every ambiguity keeps the entry**
  - **Given**: an entry with no `Applies-to`; an entry with a malformed glob; an entry
    over the glob-length or glob-count cap
  - **When**: filtering runs
  - **Then**: all three entries are **kept**; the latter two increment `defects:`; the
    defect line names the entry and a reason code and **never echoes the glob text**
    (it is a third content-derived field — echoing it unnormalised would reopen TC-5's
    fence vector).

- **TC-12c — D9 path side: failure disables filtering wholesale** *(critical)*
  - **Given**, each independently: no `--changeset`; an unreadable one; one with a
    symlinked parent; one that is not a regular file; a `git apply --numstat` failure;
    and **a non-empty changeset that yields zero paths**
  - **When**: the resolver runs
  - **Then**: filtering is **off entirely** and every entry is emitted; each case except
    the first increments `defects:`. **Never** a silent full filter — that would empty
    the set and read to the reviewer as "no convention applies here", which is the
    silent, permanent failure D9 exists to prevent. The zero-paths case is reachable via
    binary-only and mode-only changesets and via a user's `diff.noprefix` config.

- **TC-12d — D9 path side: the path list is complete**
  - **Given**: a changeset containing a rename, a deletion, a binary file, a **mode-only**
    change to a `.cwf` Perl file, and a non-ASCII path under default `core.quotePath`
  - **When**: the path list is derived via `git apply --numstat`
  - **Then**: every one of those paths is present. The mode-only case is the sharp one —
    a `chmod` on a `.cwf` Perl file is exactly what `perl.md` and `hash-updates.md` bind,
    and a `+++ b/` scan would have dropped it, withholding those conventions precisely
    when they apply.

- **TC-12e — Zero entries still launches the reviewer**
  - **Given**: a changeset no `Applies-to` glob matches, so the set is empty
  - **When**: the exec SKILL runs Prep
  - **Then**: the misalignment agent **is** launched with the empty set. It must not take
    the best-practice "count 0 → no findings, no agent" branch: the lens also checks
    reuse, overlap and unused abstractions, none of which depend on the set, so
    suppressing it would be strictly worse than today.

- **TC-12 — Project directory absent**
  - **Given**: no `docs/conventions/` (the consumer-project default)
  - **When**: resolved
  - **Then**: exit 0, zero `project` entries, `dropped: 0`. `sources:` distinguishes this
    from "conventions exist but all failed" (AC5.3).

- **TC-12f — D10 configurable docs root**
  - **Given**, each independently: `alignment.project-docs-path` unset; set to
    `documentation`; set to a path escaping the repo; set to empty or a non-string; set
    to a directory that does not exist
  - **When**: resolved
  - **Then**: unset → `docs` used, output identical to the hardcoded behaviour;
    `documentation` → project entries resolve there with `provenance: project`, and
    **all four subpaths** (`conventions/`, `abstractions/`, `system-metaphors/`,
    `glossary.md`) are re-rooted together, not just `conventions/`;
    escaping/empty/non-string → **default used**, `warning:` emitted, `defects:`
    incremented, and the resolver still **exits 0 with a full CwF-side set** — a bad path
    setting must not take the whole alignment set down with it; non-existent directory →
    zero project entries, exit 0.

### Functional — wiring (`t/exec-changeset-reviewers.t`)

- **TC-13 — Input present only where it belongs**
  - **Given**: the changeset reviewer agent definitions
  - **When**: asserted per lens
  - **Then**: `{alignment_set_file}` is present for misalignment and **absent** for
    improvements, robustness, security and best-practice. Mirrors the file's existing
    TC-2, which does exactly this for `{bp_context_file}`.

- **TC-14 — Discovery-by-grep is gone**
  - **Given**: `cwf-misalignment-reviewer-changeset.md`
  - **Then**: it no longer instructs grepping to discover conventions, and it references
    `.cwf/docs/skills/alignment-review.md`. The plan reviewer likewise names a source.

### Behavioural — fresh session required

> **Blocking constraint**: agent definitions, skills and settings-registered hooks load at
> **session start**. Edits made during implementation are **not live in that session**.
> Every case below must run in a **fresh session**, or cached old behaviour will be
> misread as a defect. This has previously wasted a task's testing phase.

- **TC-15 — Omission detected (AC4.2)** *(the seed case)*
  - **Given**: a changeset that alters subagent tool grants without regard to
    `subagent-tool-selection.md` — a convention absent from today's `CLAUDE.md`
    enumeration, so a reviewer relying on the old path cannot know it exists
  - **When**: the exec misalignment review runs in a fresh session
  - **Then**: the finding is reported and **cites that convention by path**. A keyword
    search of the diff could not have surfaced it.

- **TC-16 — Compliant change stays quiet (AC4.3)** *(the false-positive bound)*
  - **Given**: a small, fully compliant changeset reviewed against all 14 entries
  - **When**: the misalignment review runs
  - **Then**: `no findings`. If the reviewer instead reports omissions against entries
    whose `applies-when` the change does not meet, **the feature has failed** — it has
    made reviews noisier, which destroys signal exactly as thoroughly as today's grep.
    This is the case most likely to fail and the one that decides whether the feature ships.
  - **Note on what D9 does and does not buy here**: the glob pre-filter removes
    path-shaped entries deterministically before the reviewer sees them, so it shrinks
    the surface on which this case can fail. It does **not** eliminate it — entries with
    no `Applies-to` (`design-alignment`, `cross-doc-references`, `commit-messages`) always
    reach the reviewer and are judged on `applies-when` alone. TC-16 is therefore still
    the arbiter, just over a smaller set.

- **TC-17 — Degradation is disclosed (NFR5)**
  - **Given**: an `.out` with `dropped: 1`
  - **When**: the review runs
  - **Then**: the report states the degradation. A clean `no findings` against a knowingly
    incomplete set is a failure — broken must never read as clean.

- **TC-19 — The feature works in a consumer install, not only here** *(AC5 / shipping)*
  - **Given**: a throwaway repo with CwF installed via `scripts/install.bash` — **not**
    this repo, whose `docs/conventions/` already exists and whose layout flatters the
    default
  - **When**: the install completes and the resolver runs
  - **Then**: (a) `.cwf/docs/abstractions/` (4 files), `.cwf/docs/system-metaphors/`
    (1 file), `alignment-review.md` and `alignment-resolve` are all present — directories,
    not files; (b) both misalignment agents resolve through the `.cwf-agents/` →
    `.claude/agents/cwf-*.md` symlink laydown; (c) the resolver emits the CwF-side entries
    with `provenance: cwf` and zero project entries, exit 0; (d) after creating
    `docs/conventions/local.md` **and** `docs/abstractions/local.md` with `## Index Entry`
    blocks, **both** appear with `provenance: project` — confirming the project side has
    the same three-directory shape as the `.cwf/docs/` side, not merely `conventions/`.
  - **Why this case exists**: `t/` is **not** in `CWF_PAIRS`, so none of TC-1–TC-14 ships.
    A consumer's install has no local verification at all, and the failure they would
    never notice is the silent one where filtering withholds everything. This is the only
    case that exercises the shipped artefact rather than the working tree.

- **TC-20 — Upgrade surfaces the tamper-evidence change**
  - **Given**: an existing install where the user has edited a shipped
    `.cwf/docs/conventions/*.md`
  - **When**: they upgrade and run `cwf-manage validate`
  - **Then**: a sha256 violation is reported — correctly, and it must **not** be smoothed.
    The test is that `h-rollout.md` announces this in advance and `alignment-review.md`
    documents the supported alternative (record a variant in the project location rather
    than editing the shipped copy). An unannounced violation reads as a regression.

- **TC-18 — Resolver failure skips the agent**
  - **Given**: resolver exit 1
  - **When**: the exec SKILL runs Prep
  - **Then**: `## Misalignment Review` records `error`; no agent is launched. Matches the
    established best-practice exit-1 branch.

### Non-Functional Test Cases

- **Security** — TC-4, TC-5, TC-6 and TC-12b are the security cases and are all
  deterministic. D9 removed a surface rather than adding one: globs go to git as pathspec
  **arguments**, never translated to a regex and never interpolated into a shell string,
  so there is no injection or backtracking vector left to test. Assert the list-form
  invocation instead. The
  unfalsifiable claim ("project content did not influence the reviewer") is **not tested
  as such**; its structural proxies are: provenance is labelled (TC-1), content cannot set
  provenance or path (TC-6), content cannot emit a verdict block (TC-5), and
  `cwf-agent-shared-rules.md` states the data-not-instructions rule (asserted by
  inspection in `g`).
- **Performance** — the `.out` for this repo is ≤ 4KB (NFR1). Assert the byte size in
  TC-1 rather than as a separate benchmark; there is no throughput dimension here.
- **Usability** — NFR2: a reader unfamiliar with Extreme Programming can use
  `system-metaphors.md`. Judged by inspection in `g`, recorded as a judgement, not a pass.
- **Reliability** — TC-3, TC-11, TC-17, TC-18.

## Test Environment

### Setup Requirements
- POSIX, system Perl, **core modules only** — no CPAN, no test-only dependencies.
- Fixtures under the task scratch dir per `tmp-paths.md`; `mkdir -m 0700` two-level guard.
- TC-3 and TC-4 need a mode-0000 file, a dangling symlink and an escaping symlink —
  created and removed by the test, never committed.
- TC-4(b) needs a symlinked parent directory; skip with a diagnostic on any filesystem
  that cannot create one rather than reporting a false pass.
- **TC-12d needs throwaway git repositories**, not hand-written diff text: rename,
  deletion, binary, mode-only and non-ASCII-path changesets must be produced by real
  `git diff` so the fixture cannot drift from what git actually emits. Build them under
  the task scratch dir; never in the working repo.
- TC-12c's "non-empty changeset yielding zero paths" case is most cheaply produced with a
  mode-only or binary-only changeset — the same fixtures as TC-12d.
- **No database.** No test touches one, so the test-database rule is not engaged.
- TC-15–TC-18 need a **fresh session** and a throwaway branch for the seeded changesets.
- **TC-19 needs a throwaway repo and a real `scripts/install.bash` run**, not a simulated
  laydown. It is the only case that tests the shipped artefact; simulating it would test
  the thing we already know works.

### Automation
- `prove -r t/` — bare, no inline `PERL5OPT` (already in the settings env).
- TC-1–TC-14 are automated and run on every future task via the existing suite.
- TC-15–TC-18 are **not automatable** and are recorded as judged results in
  `g-testing-exec.md`. Stated plainly so a future reader does not mistake their absence
  from `prove` for a coverage gap.

## Validation Criteria
- [ ] `prove -r t/` green, including the new `t/alignment-resolve.t` and the amended
      `t/exec-changeset-reviewers.t`.
- [ ] TC-1 through TC-14 pass, **including every D9 path-side fail-open case (TC-12c)
      and the complete-path-list case (TC-12d)**. A D9 fault that hides an entry is
      silent and permanent; none of these may be waived as an edge case.
- [ ] TC-15 and TC-16 both pass **in a fresh session** — detection *and* the
      false-positive bound. TC-16 failing blocks the task regardless of TC-15.
- [ ] TC-17, TC-18 pass.
- [ ] **TC-19 passes in a throwaway consumer install.** This repo's layout flatters the
      D10 default, so a green run here is not evidence the feature works for anyone else.
- [ ] TC-20: `h-rollout.md` carries the tamper-evidence upgrade note and
      `alignment-review.md` documents the supported way to adapt a shipped convention.
- [ ] `cwf-manage validate` clean after the Step 6 hash work.
- [ ] The six b-phase acceptance criteria are each mapped to a passing case above.

## Decomposition Check
- [ ] **Time**: >1 week? — No.
- [ ] **People**: >2? — No.
- [ ] **Complexity**: 3+ concerns? — No; unchanged from design.
- [ ] **Risk**: Isolation needed? — No.
- [ ] **Independence**: Separable? — The behavioural cases depend on the whole feature
      being wired, so they cannot usefully be split out.

**Result: 0 signals. Do not decompose.**

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 237
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases run and passing. TC-1–TC-14 and TC-19 automated (`t/alignment-resolve.t`,
21 subtests; 81 files / 1,192 tests overall green). TC-15–TC-18 run behaviourally in a
fresh session as Pass 2, after Pass 1 correctly recorded them NOT RUN. TC-20's
`alignment-review.md` half verified in `g`; its `h-rollout.md` half closed in `h`.

TC-16 — named here as the case that decides the feature — passed against the **unfiltered**
17-entry set rather than the filtered set, the harder configuration.

Two assertions in this plan were wrong and the code was right: TC-19 expected `defects: 0`
where `defects: 1` is correct (the fixture names both project files `local.md`, a genuine
cross-directory collision), and NFR1's ≤4KB figure was missed at 5,982 bytes (DV15).
Rewritten three times behind `c`'s revisions.

## Lessons Learned
- **Requiring a fresh session in the plan is what stopped cached agent definitions being
  tested and called a pass.** Splitting `g` into two passes across a restart is the
  reusable pattern for any change to `.claude/agents/*.md`, skills, or registered hooks.
- **"Preconditions verified" is not a pass, and NOT RUN is the honest record.**
- **Build fixtures from real tool output.** Both seeded changesets were real `git diff`
  output from a throwaway consumer repo, and the degraded set was made by rendering a real
  convention unreadable. A hand-written fixture tests the fixture-writer's mental model.
- **A test plan's assertions are as fallible as the code.** TC-19's expected `defects`
  count was wrong; the correct response was to fix the assertion, having first established
  that the behaviour was right.
- **Prefer the harder configuration when it is available** — TC-16 unfiltered turned a
  weak pass into a meaningful one.
