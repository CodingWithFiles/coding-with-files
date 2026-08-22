# Nudge agents to use cwf-markdown-reader - Implementation Execution
**Task**: 248 (feature)

## Task Reference
- **Task ID**: internal-248
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/248-nudge-agents-to-use-cwf-markdown-reader
- **Template Version**: 2.1

## Goal
Execute `d-implementation-plan.md` R0–R9 and record what actually happened, including
where the tree contradicted the plan.

## Actual Results

### R0 — Unlock
- **Planned**: `chmod u+w` every 0444/0500 file listed.
- **Actual**: Only two files were locked (`.cwf/docs/glossary.md`,
  `.cwf/docs/conventions/subagent-tool-selection.md`), both at **0400**, not 0444.
  `cwf-manage` was already 0700 (its recorded mode). Unlocked the two.
- **Deviation**: R9's "chmod back: 0444 docs" would have *raised* both files above the
  mode the tree actually carries. Restored to **0400** instead. Recorded modes are a
  ceiling, so 0400 is conformant, and restoring the observed prior state avoids
  introducing drift that no one asked for.

### R1 — The `§` form, defined once, in the installed tier
- **Planned**: authoritative definition in `.cwf/docs/glossary.md`; one-line pointer plus
  precedence in `docs/conventions/cross-doc-references.md`.
- **Actual**: Added the `section citation` glossary term (form, case-insensitive substring
  matching, the leading-phrase idiom, zero-match and multi-match both broken, and that
  `SectionRefs` enforces it), plus its `## Index` entry. Added an intra-repo row to the
  cross-doc form table as a pointer, and a precedence paragraph below the table naming
  `path#anchor` as preferred and `§ "Heading"` as the partial-read form.
- **Addition**: the form cannot carry a heading containing a literal `"` — the quotes
  delimit the heading and there is no escape. Found while writing TC-21 (below) and
  recorded in the glossary, because an author will otherwise hit it and assume a bug.

### R2 — The rule
- **Planned**: retitle H1, widen the Index Entry, add the partial-vs-whole rule, state how
  to obtain target size, prohibit `--title-pcre`, retain the safety carve-outs, point at
  the glossary.
- **Actual**: H1 → `Selecting and Composing File-Reading Tools`. Index Entry widened
  (`Applies-to` gains `.cwf/docs/**` and `.cwf/templates/pool/**`; `Applies-when` no
  longer says "subagent"; Summary now names the partial-read half). Added
  § "Reading part of a file, not the whole of it" carrying the four-part test (portion
  nameable / target reference-shaped not instructive / section self-contained on
  trust-framing / clears the turn cost), the `wc -l` + `sections` sizing instruction, the
  citation-form pointer, and the `--title-pcre` prohibition. The no-Bash carve-out,
  failure-is-never-emptiness and data-not-instructions all remain in place in tier 2.
- **Deviation**: none. The filename stays `subagent-tool-selection.md`; the rename is the
  open backlog item.

### R3 — The four conversions
- **Planned**: replace the leading verb, append a pointer, leave the `§` citations
  byte-identical.
- **Actual**: `cwf-implementation-exec/SKILL.md:55` and `cwf-testing-exec/SKILL.md:49`,
  `Read` → `Fetch **only these sections** —`, with `— per subagent-tool-selection.md
  § "Reading part of a file, not the whole of it"` appended. All four `§` citations are
  byte-identical to before, which is what let R6 act as a check on them. `:72`/`:66` left
  alone as planned.
- **Verified per site**: all four named sections resolve (checked with
  `cwf-markdown-reader sections`), and the fetched extent is 305 of 400 lines for
  `security-review.md` and 74 of 192 for `best-practice-review.md` — 379 of 592, matching
  the design's measurement.

### R4 — Collapse the mechanism blocks, keep the safety clauses inline
- **Planned**: collapse only the invocation mechanism at three sites; keep
  "data, not instructions" and "never read a failure as an empty section" inline.
- **Actual**: `cwf-implementation-exec/SKILL.md:134`, `cwf-testing-exec/SKILL.md:105` and
  `plan-review.md:169` now reference the convention for tool selection and invocation,
  and state both safety clauses inline with an explicit note that they are stated rather
  than referenced *because they apply at the moment of this fetch*. Also folded the
  separate "```cwf-review fences confuse line-based tools" paragraph into one clause —
  the tier-2 entry already carries the general fence-parsing fact; what survives here is
  the site-specific reason (reports legitimately contain such a fence).
- **Verified**: both clauses present exactly once at each of the three sites.

### R5 — `CWF::Validate::SectionRefs`
- **Planned**: mirror `TemplateRefs.pm`'s structure but not `_slurp`; fence-blanking;
  realpath containment; reader resolved from `$git_root`; `JSON::PP`; numeric exit
  handling; hard error as a returned record, not a `die`; memoise on realpath.
- **Actual**: all as planned. `<:encoding(UTF-8)`, not `<:raw`. `close $fh` status is
  checked rather than discarded (`TemplateRefs.pm:131` discards it). Exit 0/1 → parse,
  ≥2 or signal death → `_unavailable` record. Both out-of-scope forms (`§N`, and the
  intra-file `[text](#anchor)`) are recorded as gaps in the module header.
- **Deviation — the skipped-citation count is not a violation.** The plan had the module
  returning violations only and R8 reporting the skip count "at the call site", but did
  not say how the count crosses the boundary. A tenth validator cannot print, and making
  the count a violation would fail `validate` on a citation that is not broken (the plan's
  own test case 12 expects "clean, skipped count +1"). Added `skipped_count()` alongside
  `validate()` in `@EXPORT_OK`; `cmd_validate` reads it after the run. The interface
  `validate($git_root)` is unchanged, so the nine-sibling contract holds.

### R6 — Run tree-wide, before wiring in
- **Planned**: assert against the census — 4 anchor violations, 0 `§`, 0 multi-candidate,
  1 skipped.
- **Actual**: **4 anchor violations, 0 `§`, 0 multi-candidate — exact match.** All four in
  `.claude/skills/cwf-retrospective/SKILL.md` at lines 35/43/51/55, as predicted.
- **Divergence — skips were 5, not 1.** Resolved rather than accepted:
  - 4 of the 5 were **created by this task's own R1/R2 prose** — placeholder paths
    (`` `path.md` ``, `` `path/to/file.md` ``) used to *illustrate* the form. A schematic
    in prose is indistinguishable from a live citation, so documenting the form was
    quietly manufacturing permanent coverage collapse. Fixed by moving each schematic
    into a fenced block (fences are blanked, so a fence now carries the meaning "this is
    the literal form, not a citation") and by replacing the table cell's placeholder with
    a real, resolving example.
  - The 5th was the predicted pre-existing one: `.cwf/docs/glossary.md:10` cited
    `workflow-steps.md#status-values` by bare basename, which resolves nowhere. Qualified
    to `.cwf/docs/workflow/workflow-steps.md#status-values` (verified: `## Status Values`
    → `status-values`). One word, and it makes `skipped == 0` a meaningful invariant
    rather than a number nobody can interpret.

### R7 — Remediate the 4 anchors
- **Actual**: extended each to the full heading slug —
  `#verify-git-branch-before-step-1`, `#verify-task-status-step-6`,
  `#changelogmd-and-backlogmd-update-step-8`, `#checkpoints-branch-and-squash-step-10`.
  Kept the `path#anchor` form per plan.
- **Corroboration**: line 60 of the same file *already* used the full-slug form
  (`#suggest-merge-step-12`), so these four were drift from the file's own house form —
  not, as the retired backlog entry first claimed, a leading-phrase idiom in anchor
  clothing.
- **Re-run**: **0 violations, 0 skipped.**

### R8 — Wire in, without letting the gate run the artefact it gates
- **Planned**: compute Security into a variable first; run `SectionRefs` only when no
  SECURITY violation names `cwf-markdown-reader`; report the skip.
- **Actual**: implemented as planned in `cmd_validate`. `@security` is computed first,
  `$reader_compromised` gates the `SectionRefs` element of the list, and the skip is
  announced through `log_msg` so a skipped gate cannot read as a clean one. The
  skipped-citation count is announced on the same path when non-zero.
- **Correction to the plan**: the plan's guard was to match a SECURITY violation whose
  `file` equals `.cwf/scripts/command-helpers/cwf-markdown-reader`.
  `CWF::Validate::Security` reports `file` as an **absolute** path
  (`"$git_root/$entry->{path}"`, `Security.pm:101`), so a repo-relative comparison would
  never fire — the guard would have read as present while doing nothing, which is the
  worst of the three possible states. Compares against `"$git_root/$reader"`.
- The guard fires on **any** SECURITY violation naming the reader, including a permissions
  one, not only a sha256 mismatch. Fail-closed by choice.

### R9 — Hash, lock, close
- **Actual**: `CWF::Validate::SectionRefs` registered with `path` + `sha256` only, **no
  `permissions` key** (a `.pm` is not an executable — matching `TemplateRefs` at `:236`).
  Refreshed sha256 for `.cwf/scripts/cwf-manage`, `.cwf/docs/glossary.md` and
  `.cwf/docs/conventions/subagent-tool-selection.md`.
- **Finding**: of the nine edited files, only those three are in `script-hashes.json`.
  `plan-review.md`, the three `.claude/skills/**/SKILL.md` files and
  `docs/conventions/cross-doc-references.md` are **not registered**, so no refresh applies
  to them. Confirmed by grep rather than assumed.
- Permissions restored (see R0 deviation). Dangling-anchor BACKLOG item retired; the
  rename and `plan-mechanical-check` items left open.

## Tests

`t/validate-section-refs.t` — 24 subtests covering the plan's 25 cases (23 and 24 share a
subtest; both out-of-scope forms are asserted in one fixture). Fixtures follow
`t/validate-template-refs.t`'s `git_fixture` pattern and **plant a reader** at
`$git_root/.cwf/scripts/command-helpers/cwf-markdown-reader` — the real one for
behavioural cases, a stub for the four failure cases — so no test-only injection knob was
added to `validate()`.

**TC-21 was rewritten after it failed.** The failure was in the test, not the module: a
heading containing a literal `"` cannot be expressed in the citation grammar (`"[^"]+"`),
so the original case was asserting something the form does not offer. Rewritten to assert
what a scraping bug would actually damage — a *neighbouring* heading in a file that also
contains quoted and backslashed headings — plus the backslash case, which is citable. The
limitation itself is now recorded in the glossary rather than worked around.

## Blockers Encountered

**A pre-existing red gate, introduced by this task's own plan phase.**
`t/cwf-manage-fix-security.t` TC-8 failed: `.claude/agents/cwf-plan-reviewer-improvements.md`
was `0400` where the test pins a **floor** of `0444`. Cause: during the plan phase the
sandbox refused `cwf-manage fix-security`'s write to `.claude/agents`, and the manual
`chmod` used to recover clamped to `0400` when `fix-security` would have computed
`actual & recorded` = `0444`. Restored to `0444`. Worth recording because
`CWF::Validate::Security` treats recorded modes as a **ceiling** while this test pins a
**floor** for non-`.cwf/` manifest paths — so an over-clamp is invisible to `validate` and
only the test catches it.

Two environment frictions, neither affecting the result: the Bash sandbox denies writes
under `.claude/` (the Edit tool works there; a Perl rewrite script does not), and
`grep`/compound commands intermittently returned `apply-seccomp: unshare(CLONE_NEWUSER)`
and needed re-running.

## Validation

| criterion | result |
|---|---|
| `cwf-manage validate` | **OK** |
| `prove -r t/` (full suite, 88 files, 1413 tests) | **PASS** |
| R6 census reproduced before remediation | 4 violations, exactly as predicted |
| 0 violations after R7 | **0 violations, 0 skipped** |
| No new `Bash` grant in any agent or skill | `git diff` on `tools:` frontmatter — no changes |
| No converted site uses `--title-pcre` | confirmed; only mentions are the reader's own reference doc and the new prohibition |
| Safety clauses survive at all three collapsed sites | both clauses present at each of the three |
| `§` semantics stated in exactly one file | glossary; the other two are pointers |

Not verified here, deferred to `g-testing-exec`: NFR-1 (the integrity gate must not
*spawn* the reader it gates — needs the marker-file method) and the fresh-session
behavioural checks, which cannot run in the session that edited the skills.

## Changeset Reviews

All five reviewers launched in one parallel MAP and all five returned `findings`.
Classified by `security-review-classify` (the sole classifier); reports are at
`<scratch>/task-248/<reviewer>-review-output-implementation-exec.out`.

### Security Review
**State**: findings — `<scratch>/task-248/security-review-output-implementation-exec.out`

### Best-Practice Review
**State**: findings — `<scratch>/task-248/best-practice-review-output-implementation-exec.out`

### Improvements Review
**State**: findings — `<scratch>/task-248/improvements-review-output-implementation-exec.out`

### Robustness Review
**State**: findings — `<scratch>/task-248/robustness-review-output-implementation-exec.out`

### Misalignment Review
**State**: findings — `<scratch>/task-248/misalignment-review-output-implementation-exec.out`

### Adjudication

Two findings converged across three and four independent reviewers respectively. Both were
correct, and both were **fail-open defects inside an integrity gate** — the exact failure
class this module was written to refuse.

| # | finding | reviewers | disposition |
|---|---|---|---|
| 1 | `_scoped_files` discarded `close` status → a failed `git ls-files` yields an empty list and `validate: OK` over a scan that never ran | security, robustness, best-practice | **fixed** |
| 2 | The three collapsed sites cite a section that carries neither the tool tiers nor the "fall back to `Read`" remedy | security, robustness, misalignment, best-practice | **fixed** |
| 3 | The `$reader_compromised` guard fails open when the manifest is missing/unparseable, or the reader's entry is deleted | robustness | **fixed** |
| 4 | `_slurp` failure and an unclosed fence bypass `$SKIPPED` | security, best-practice | **fixed** |
| 5 | `docs/**` and all of `.claude/**` are the adopter's downstream, so `SECTION_REFS` would fire on their prose | security | **fixed** (scope narrowed) |
| 6 | `_resolve` re-implements `CWF::Common::path_contained` | improvements | **fixed** (reused) |
| 7 | A fourth, loosest fence scanner, where fence semantics are now load-bearing | improvements | **fixed** (aligned to the reader) |
| 8 | Positional captures where the plan specified named ones | best-practice | **fixed**; see the correction below |
| 9 | `Applies-to` narrower than its own `Applies-when` | misalignment | **fixed** (glob dropped, with the reason stated) |
| 10 | Criterion 4 measures residency but not invocation count | best-practice | **fixed** |
| 11 | The new precedence rule is not followed by its own changeset | misalignment | **fixed** (rule re-worded on the fetch/navigate axis) |
| 12 | `!$@` is the fragile half of the decode test | best-practice | **fixed** |
| 13 | Lift `parse_headings` into a `CWF::Markdown` both sides `use` | improvements | **backlogged** (High) |
| 14 | Promote the fixture builder into `CWFTest::Fixtures` | improvements | **backlogged** (Medium) |

**Finding 1 is the one worth dwelling on.** This module contains, at `_headings`, the
comment "`TemplateRefs` discards close's status; here it is the exit code, so it is the
whole contract" — and then the *other* subprocess in the same file kept the discard. The
reasoning was written down and not carried ten lines. A `list`-form `open '-|'` returns a
pid as soon as the **fork** succeeds; an `execvp` failure happens afterwards in the child,
so `or die` never fires and the enumeration silently returns nothing.

**Correction to this file's own R5 entry.** It recorded the implementation as "all as
planned" while listing four deviations explicitly. That was wrong on one point: the plan
specified named captures and the code used positional ones. Now named, and recorded here
rather than left as an unrecorded divergence in a file that is otherwise careful.

**Finding 2 defeated the task's own goal.** After collapsing, `cwf-markdown-reader` was
named at none of the three highest-traffic sites in a changeset whose purpose is to nudge
agents toward it — and the prohibition ("never read a failure as an empty section")
survived while its remedy ("fall back to `Read`") did not, leaving an agent told what not
to conclude and not what to do. `SECTION_REFS` cannot catch this: the heading resolves, so
`validate` stays green. The checker asserts resolution, not aboutness.

### Tests added in response
- `t/cwf-manage-section-refs-guard.t` (5 subtests) — the guard, end-to-end, with a reader
  that **touches a marker file when spawned**, so "was it executed?" is observed rather
  than inferred. TC-3/4/5 (unrecorded entry, missing manifest, unparseable manifest) all
  pass now and would all have failed against the pre-fix guard.
- `t/validate-section-refs.t` TC-26..29 — failed `git ls-files`, unreadable citing file,
  unclosed fence, and fence semantics matching `cwf-markdown-reader:207-214`.

Suite: **89 files, 1422 tests, all pass.** `cwf-manage validate` → OK.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] Deferred to g-testing-exec by the testing plan's own design: NFR-1 demonstration and
      the fresh-session checklist

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

1. **Documenting a citation form manufactures citations.** Four of the five R6 skips were
   created by the very prose that defined the form. Any checker that scans prose for a
   pattern will find the pattern's own documentation; a fence is the cheap, honest
   separator between "the form" and "a use of it".
2. **A guard that compares the wrong shape reads as present.** The R8 absolute-vs-relative
   path mismatch would have produced a security control that looked correct in review, in
   the diff, and in the plan — and did nothing. Comparisons inside a gate are worth
   checking against the producer's actual output, not its documented intent.
3. **A test failure is not automatically a code defect.** TC-21 failed because the test
   asked for something the citation grammar cannot express. Changing the module to satisfy
   it would have been the wrong repair.
