# Nudge agents to use cwf-markdown-reader - Design
**Task**: 248 (feature)

## Task Reference
- **Task ID**: internal-248
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/248-nudge-agents-to-use-cwf-markdown-reader
- **Template Version**: 2.1

## Goal
Define architecture and design decisions for Nudge agents to use cwf-markdown-reader.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Measured Evidence

Two probes and two `wc -l` measurements were run this phase rather than assumed. Both
overturned parts of the first draft, so the numbers lead the design.

### Citation census (tracked tree, `implementation-guide/`, `BACKLOG.md`, `CHANGELOG.md` excluded)

| measure | value |
|---|---|
| total citations | 85 |
| anchor form `` `path.md#slug` `` | 62 |
| section form `` `path.md` § "Title" `` | 22 |
| numeric form `` `path.md` §1 `` | 1 |
| anchors resolving to a real heading | 57 |
| **anchors dangling** | **4** |
| `§` citations matching a heading **exactly** | 10 |
| `§` citations matching only by **substring** | 12 |
| citations matching **more than one** heading | 0 |
| citations inside fenced code blocks | 0 |
| citations outside CwF-owned paths (`.cwf/`, `.claude/`, `docs/`) | 0 |

### The finding that reshaped the design

The 12 substring-only citations are **not** defects. They are a house idiom: cite the
heading's leading phrase, omit its trailing parenthetical.

- `` `cwf-agent-shared-rules.md` § "Report contract" `` → `Report contract (all reviewer agents)` (10 sites)
- `` `security-review.md` § "Classification" `` → `Classification (deterministic, single source of truth)` (2 sites)

The idiom **works** in the `§` form because `cwf-markdown-reader` matches a
case-insensitive substring (`:470,485`). It **cannot** work in the `#anchor` form, because
a GitHub anchor is an exact slug — which is exactly why the four dangling anchors dangle.
They are the house style expressed in the one form that cannot carry it.

**Consequence for the design**: requiring `--exact` at converted sites, or checking
exactly, would flag 12 conformant citations as violations. Rejected on evidence.

### Conversion saving, measured

`cwf-markdown-reader section "<Title>" <target> --no-line-numbers | wc -l`:

| target | whole | named sections | saved |
|---|---|---|---|
| `security-review.md` | 400 | 169 + 136 = **305** | 95 (24%) |
| `best-practice-review.md` | 192 | 60 + 14 = **74** | 118 (61%) |
| **per site** | **592** | **379** | **213 (36%)** |

Two sites carry this (`cwf-implementation-exec/SKILL.md:55`, `cwf-testing-exec/SKILL.md:49`),
each trading two `Read` calls for four reader invocations.

## Corrections to the first draft

Recorded rather than quietly overwritten, because each was a claim this design rested on.

1. **"No third citation variant found" was false.** `.cwf/docs/glossary.md:185` uses a
   numeric `§1` form. Disposition: out of scope for the checker, stated rather than implied.
2. **AD3's rationale was false.** It claimed `plan-mechanical-check` covers path
   correctness. That helper checks exactly one file under `implementation-guide/`
   (`:111`) — the very tree the checker excludes. Nothing checks paths in `.cwf/docs/**`
   or `.claude/**`. The gap is now stated as a gap.
3. **AD5's worked example did not hold.** No site in the convert set fetches
   § "Threat categories", and § "The disclosure block" is nested inside § "Changeset
   coverage", which the set already fetches. The trust-framing rule survives; the example
   justifying its cost does not.
4. **The convert set was six; it is four.** § "Deferred code review (over-cap)" is nested
   under § "Changeset coverage", so `cwf-implementation-exec/SKILL.md:72` and
   `cwf-testing-exec/SKILL.md:66` point at material the same skill already fetched.
5. **"A large saving" was unquantified and overstated.** Measured: 36% per site.

## Key Decisions

### AD1 — The citation form is the marker. No registry, no new syntax.
- **Decision**: A cited portion is identified by the forms already in the tree. No registry
  of converted sites.
- **Rationale**: A registry is a second source of truth that drifts from what it describes
  — the failure this task exists to prevent, one layer up. The forms are already written at
  85 sites.
- **Trade-offs**: Coverage is defined by a regex over prose, so an unanticipated form is
  invisible — measured: one such form (`§1`), one occurrence. An unparseable citation is
  out of scope, never "clean". Same bargain `TemplateRefs` already makes.

### AD2 — Checker semantics must equal fetch semantics: substring, not exact.
- **Decision**: The checker matches the way the reader matches — case-insensitive
  substring. It reports a citation that matches **zero** headings, and separately one that
  matches **two or more**.
- **Rationale**: An exact checker would flag the 12-site idiom. A substring checker
  mirrors what an agent actually receives, which is the only property worth gating on.
  The multi-candidate report closes the real hazard: under substring matching a *new*
  heading can silently widen what a converted site fetches (adding
  `## Threat categories (deprecated)` would make a site citing § "Threat categories"
  receive both). Currently 0 sites; the check keeps it 0.
- **Trade-offs**: A citation naming a substring of the wrong heading passes. Accepted —
  it is what the agent would fetch, so the instruction is accurate by construction.

### AD3 — The deterministic checker is narrow, and its gap is named.
- **Decision**: Emit a violation only when the target resolves *and* the citation matches
  zero or ≥2 headings. An unresolvable target emits nothing, and the **count of skipped
  citations is printed even on a clean run** so a coverage collapse is visible.
- **Rationale**: `cwf-manage` has one severity and exits 1 on any violation, so every
  emitted violation must be worth stopping for. Bare-filename references are a deliberate
  style (`.cwf/docs/glossary.md:10`), and flagging them would make the gate unusable.
- **Known gap, stated plainly**: nothing else checks path correctness in `.cwf/docs/**` or
  `.claude/**`. The first draft claimed `plan-mechanical-check` did; it does not. Renaming
  a cited *file* therefore turns its citations from checked to skipped — visible only in
  the skipped count, which is why that count is printed.

### AD4 — Fail loudly on reader failure.
- **Decision**: A non-zero exit from `cwf-markdown-reader` (other than "nothing matched"),
  a missing helper, or a non-executable one → `die` with the helper's stderr. Never a
  violation, never a silent pass.
- **Rationale**: The model this follows already does exactly this — `TemplateRefs.pm:108-111`
  dies when its known-set looks under-populated, on the stated ground that an enforcement
  gate must fail loudly rather than silently pass everything. Treating exit 2 as an empty
  heading set would flag every citation to that target; treating it as a skip would
  silently disable the gate.

### AD5 — Scope the checker to CwF-owned paths.
- **Decision**: Scan `.cwf/`, `.claude/`, `docs/` only.
- **Rationale**: `` `path.md#anchor` `` is ordinary Markdown cross-linking. Unscoped, an
  installed CwF would fail `cwf-manage validate` on a user's own README with a stale
  anchor — with no advisory tier, no suppression, no opt-out. That is not the
  `TemplateRefs` bargain, whose `[a-j]-[a-z-]*\.md` token is CwF-shaped and near-absent
  from user prose. Measured cost of the scoping: **zero** — all 85 citations are already
  in CwF-owned paths.

### AD6 — Strip fenced code blocks before matching.
- **Decision**: Fenced regions are removed before the citation regex runs.
- **Rationale**: Documentation that *teaches* the citation form necessarily contains
  example citations in fences, and a blocking gate with no dismissal path would turn red on
  its own documentation. Currently 0 occurrences, so this is prophylaxis — and the irony
  is the point: the helper exists because `#` inside a fence must not read as a heading.

### AD7 — Convert four sites, and check trust framing before each.
- **Decision**: Convert `cwf-implementation-exec/SKILL.md:55` and
  `cwf-testing-exec/SKILL.md:49`, each naming two sections. The `:72`/`:66` sites are
  **not** converted — they cite material nested inside a section already fetched.
  Before each conversion, confirm the named section is self-contained with respect to its
  trust framing; if not, fetch the governing section too.
- **Rationale**: measured above. The rule stays because FR2(c) requires it and it costs one
  line; the first draft's justifying example was wrong and has been withdrawn.
- **Trade-offs**: 36% per site, two extra Bash turns. Whether that clears the turn cost is
  genuinely arguable — see Open Questions. This is the owner's call, not design's.

### AD8 — Converted sites reference the mechanism; they never restate it.
- **Decision**: A converted site names the portion in the existing citation form and
  nothing about how to fetch it. The invocation, fallback, no-Bash carve-out and trust
  posture stay in `subagent-tool-selection.md`.
- **Rationale**: That block already exists near-verbatim at four sites; replicating it
  would prescribe a command sequence per site and spend the context this task saves.
- **Load-bearing property, stated rather than left implicit**: the citation form is
  actionable to a **Bash-less** reader too — `` `path.md` § "Title" `` tells a `Read`-only
  agent exactly which file and which section to look at. AD8 depends on that; a future edit
  making a converted instruction mechanism-dependent would break Bash-less readers
  silently, in the direction that looks clean.

### AD9 — Retitle and rescope the rule's home; do not rename the file.
- **Decision**: `.cwf/docs/conventions/subagent-tool-selection.md` keeps its filename; its
  H1 and `## Index Entry` widen to cover main-loop skills, templates and `.cwf/docs/**`.
  The widened `Applies-to` must satisfy `alignment-review.md`'s superset test, or
  exec-phase filtering hides the rule.
- **Rationale**: `alignment-resolve` reads the Index Entry, not the filename. Renaming
  costs a `script-hashes.json` re-registration plus every referencing site, for no
  behavioural change.
- **Trade-offs**: the filename then under-describes the scope. Filed as a **backlog item**
  this phase — a wf-step file is archived with the task and is not a durable record.

## System Design

### Component Overview
- **`CWF::Validate::SectionRefs`** *(new, `.cwf/lib/CWF/Validate/`)* — same
  `validate($git_root)` contract and violation hashref shape as `TemplateRefs`.
- **`cwf-manage validate`** *(existing, one call site added)*.
- **`subagent-tool-selection.md`** *(existing, rescoped)* — single home of the rule and
  the mechanism block; its Index Entry is the judgement guard.
- **Four converted sites**; **four duplicated mechanism blocks collapsed to references**.
- **No measurement script.** The deterministic delta is the table above, produced by two
  `cwf-markdown-reader … | wc -l` invocations recorded verbatim in the plan. A component
  would earn its keep against a growing inventory; the convert set is frozen at four.
- **No enumerate-all mode.** FR1's inventory half is satisfied by the one-shot
  `inventory-summary.md` already committed. Recorded here so implementation does not build
  an enumerator back to satisfy AC1.

### Data Flow
1. `cwf-manage validate` → `CWF::Validate::SectionRefs::validate($git_root)`
2. `git ls-files -z` (list-form, NUL-separated) → `*.md`/`*.md.template` under
   `.cwf/`, `.claude/`, `docs/` (AD5), minus `implementation-guide/`, `BACKLOG.md`,
   `CHANGELOG.md`
3. strip fenced regions (AD6), then match → `(target, needle, kind)` named captures
4. resolve target: repo-relative → sibling → **canonicalise, require containment under
   `$git_root`, do not follow symlinks** → else skip and increment the skipped count
5. per **canonicalised** target path, `cwf-markdown-reader sections --json` → heading set,
   memoised on the resolved path (not the cited string: two citing directories can spell
   the same target differently, and one file's headings must never be served for another's)
6. `§` needle → case-insensitive substring count; 0 or ≥2 → violation.
   `#anchor` → compare against each heading's GitHub slug; 0 → violation
7. violations → `cwf-manage`'s existing printer → exit 1; skipped count printed regardless

### Interface Design

Call convention matches every sibling validator (`.cwf/scripts/cwf-manage:30-38,608-617`) —
empty import list, fully qualified call, because ten sibling modules each define
`sub validate` and importing the name is a collision by construction:

```perl
use CWF::Validate::SectionRefs ();
my @violations = CWF::Validate::SectionRefs::validate($git_root);
```

Violation hashref (unchanged shape, so no printer change):

```
category => 'SECTIONREF'
file     => '.claude/skills/cwf-retrospective/SKILL.md'
field    => 'section citation (line 35)'
actual   => 'retrospective-extras.md#verify-git-branch'
expected => 'a heading present in .cwf/docs/skills/retrospective-extras.md'
fix      => 'Update the citation to name an existing heading, or restore the heading.'
```

**Subprocess contract**: list-form `open` with `--` before operands — the reader parses
with `GetOptionsFromArray`, so a path beginning with `-` would otherwise be eaten as an
option. `sections --json` is used rather than the human-facing `sections`, so `validate`
depends on a machine-stable contract, not a display format.

**Pattern discipline**: `/xms`, negated character classes (`[^"]*`, never `.*`) so the
scanner is not itself a ReDoS surface, named captures for the triple, and an explicit
`/a` decision on slug comparison (`\w` is Unicode by default since 5.14; GitHub's slugger
is Unicode-aware, so `/a` is **not** used for the slug transform).

**Heading-scan reuse**: the reader is shelled out to rather than re-implemented.
`BACKLOG.md` already records seven heading/fence scanners in-tree and asks that no eighth
be derived; `CWF::MarkdownParser` has no tilde-fence handling and is not a substitute.

**Accepted coupling, named**: `cwf-manage validate` gains a runtime dependency on
executing a script whose hash and permissions `validate` is itself responsible for
checking. If the reader is tampered with, `validate`'s answers come from the tampered
binary. Accepted because the reader is hash-tracked and `validate` checks it in the same
run — but adopted deliberately, not for convenience.

## Constraints
- `cwf-manage` has one severity and exits 1 on any violation — shapes AD2, AD3, AD5.
- No non-core Perl modules; `use utf8;`; `#!/usr/bin/env perl` with `PERL5OPT=-CDSLA`.
- `git ls-files -z` for path output.
- A new `.pm` is keyed in `script-hashes.json` by **package name with `path` + `sha256`
  only — no `permissions` key** (`.cwf/security/script-hashes.json:236`). Recording a mode
  on a module would diverge from every sibling.
- Edited 0444 docs need `chmod u+w` → edit → sha256 update → clamp back.
- No converted site uses `--title-pcre` (bounds an accepted ReDoS disposition).
- No site converts by acquiring a Bash grant; the changeset adds no new grant.
- The `§ "Heading"` form must be added to `docs/conventions/cross-doc-references.md`'s
  form table — it is about to be machine-enforced while that convention does not list it.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ concerns? Yes — checker, rule rescope, conversions.
- [ ] **Risk**: components needing isolation? No.
- [x] **Independence**: separable? **Yes — changed from the earlier phases.** The checker
      gates nothing and no conversion depends on it; the rule gates the conversions, the
      checker does not. See Open Questions.

**Verdict**: 2 signals — at the decomposition threshold. Not a recommendation to split
unilaterally, because the split is a scope decision the owner owns; surfaced below.

## Validation
- [ ] `SectionRefs` reproduces the census exactly: 4 anchor violations, 0 `§` violations,
      0 multi-candidate, 1 skipped target — **before** the `cwf-manage validate` call site
      is added, so main cannot go red on merge
- [ ] GitHub-slug transform tested against all 62 anchor-form citations, including
      backticked and punctuated headings and the duplicate-heading `-1`/`-2` rule
- [ ] `alignment-resolve` emits the rescoped Index Entry and it passes the superset test

## Owner Decisions (settled this phase)

All three questions below were put to the owner and answered. Recorded with their
reasoning intact, because the design deliberately argued *against* parts of what was
chosen and that argument should stay visible to the implementer.

1. **Conversions: keep all four.** The measured 36% per-site saving stands as the cost of
   record; the owner accepts the two extra Bash turns per site. The task therefore
   delivers a literal nudge, not only a rule.
2. **Checker: build it in Task 248.** Not split out. The task carries
   `CWF::Validate::SectionRefs` and its justification rests on the 85 tree-wide citations
   and their four live defects, not on the four converted sites.
3. **Scope narrowing: confirmed** (explicitly, in a later turn — it had been recorded as
   assumed rather than answered). Enumerate all 147 read-sites; convert only what the rule
   selects. Full wording in `b-requirements-plan.md` § "Open Questions for the Owner".

**Consequence for decomposition**: the Independence signal above was the argument for a
split, and the owner declined it. Two signals remain triggered but the split question is
closed — do not reopen it in implementation planning.

## The questions as they were posed

Retained so the reasoning behind the decisions is not lost to a one-word answer.

1. **Split the checker into its own task?** It gates nothing here. Its population is 85
   citations tree-wide; the conversions contribute four. Its four live defects predate this
   task. Without it, a target-side heading rename costs one wasted turn and today's
   whole-file read — the rule already makes "nothing matched" fall back to `Read`, so the
   failure is fail-safe, not silent. Against that: ~150 lines plus test, a hash entry, and
   a permanent blocking gate maintained forever. For four citations that is a poor
   exchange; for 85 with four live defects it is a good one — which is the argument that it
   deserves its own task and its own justification.

2. **Do the conversions clear their cost?** Measured 36% per site (592 → 379 lines) for two
   extra Bash turns per site. On a cost model where context is comparatively cheap and turns
   are expensive, that is arguable rather than obvious. If the answer is no, this task is
   the rule plus the checker, and the conversions drop — which would leave the original
   request satisfied by the enumeration and the rule, not by converting anything.

3. **Scope narrowing** (carried from requirements, still unconfirmed): enumerate all 147
   read-sites, convert only what the rule selects.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None — all three owner questions settled this phase (see Owner Decisions)

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All nine architecture decisions were implemented as designed and none was reversed under
review. AD2 (substring, not exact) and AD4 (fail loudly on reader failure) both had to be
defended during `f-` and `g-`, and both held.

AD4 is the one that paid. It named "fail loudly" as a decision, which is why two reviewers
were looking for fail-open paths at all — and they found two the design had not anticipated:
`open '-|'` returning a pid on fork success rather than exec success, and the same defect
sitting unfixed in `TemplateRefs.pm`, the sibling this module's own header cites.

AD5 (scope the checker to CwF-owned paths) is the one decision that shipped with a defect.
Its path list is right and its reasoning is right; it reasoned about paths without checking
their on-disk shape in an installed project, where `.claude/skills/cwf-*` are directory
symlinks. Filed at High. See `h-rollout.md` § "Deferred Check 1".

`## Corrections to the first draft` and `## The questions as they were posed` both earned
their place — the first by recording what the design got wrong before it shipped, the second
by keeping the owner's questions in their original wording rather than in the answered form.

## Lessons Learned

**Naming a decision recruits reviewers to it.** AD4 did not itself prevent any bug; the two
fail-open defects were both live in the code that AD4 was supposed to govern. What it did was
tell five reviewers which property mattered, and they went looking. A design decision is an
instruction to the review, not only to the implementation.

**"Checker semantics must equal fetch semantics" was the load-bearing decision.** AD2 looks
like an implementation detail and is actually the whole feature: a checker that validated a
stricter grammar than the reader accepts would have been a machine for generating false
failures on 12 correct citations. Stating the equality as a decision is what stopped a later
phase from "tidying" substring matching into exact matching.

**A correct path list is not a correct scope.** AD5 answered "which paths does CwF own?" when
the question was "what does CwF own, on an installed machine?" The two coincide in the
development repository and diverge everywhere else, which is the only place the answer
matters.
