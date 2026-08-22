# Nudge agents to use cwf-markdown-reader - Implementation Plan
**Task**: 248 (feature)

## Task Reference
- **Task ID**: internal-248
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/248-nudge-agents-to-use-cwf-markdown-reader
- **Template Version**: 2.1

## Goal
Sequence the work: the rule, the four conversions, and `CWF::Validate::SectionRefs` — all
three in this changeset, per the owner decisions in `c-design-plan.md`.

## Verified Facts (measured this phase, not assumed)

The review round produced conflicting claims about the reader's contract, so it was tested.

| fact | evidence |
|---|---|
| `sections --json` on a **headingless** file → **exit 1**, stdout `[]` | run against a fixture |
| `sections --json` on an **unreadable** file → **exit 2**, message on **stderr** | run against a missing path |
| stderr is **inherited**, not capturable via `open '-|'` | the message appeared on the parent's terminal |
| **4** in-scope files have zero headings | `.claude/rules/cwf-workflow-files.md`, `.claude/skills/current-task-wf.md`, `.claude/skills/current-task-wf-verbose.md`, `.cwf/templates/install/claude-md-preamble.md` |

**Correction to `c-design-plan.md` AD4**: it says die on non-zero "other than *nothing
matched*". That vocabulary belongs to the `section` subcommand, not `sections --json`, and
using it would let an implementer read exit 2 (read failure) as benign — inverting the rule.
The contract is numeric: **0 or 1 → parse stdout; ≥2 → hard error**. Exit 1 yields an empty
heading set, so a citation into one of those four files is a genuine violation, not a skip.

**Correction to `c-design-plan.md`**: violation category is `SECTION_REFS` (matching
`TEMPLATE_REFS`), not `SECTIONREF`.

## Ordering Constraints (load-bearing)

1. **Build and run the checker tree-wide *before* wiring it into `cwf-manage validate`.**
   The census predicts 4 violations, all pre-existing. Wiring first turns `validate` red for
   the rest of the task and for main on merge. Order: build → run → remediate → wire.
2. **Remediate the 4 anchors in this task**, not via the backlog item. That entry exists so
   the finding survives independently; it retires when this lands.
3. **All hash and permission work happens once, at R9.** Six files are edited by more than
   one step, so per-step hashing computes digests that are stale before the commit.
   `hash-updates.md` binds the refresh to the same *commit*, not the same step — and R6's
   ordering already means there is no green intermediate state to protect.

## Files to Modify

### New
| path | what |
|---|---|
| `.cwf/lib/CWF/Validate/SectionRefs.pm` | the checker |
| `t/validate-section-refs.t` | its test |

### Edited
| path | change |
|---|---|
| `.cwf/docs/glossary.md` | **authoritative** definition of the `§ "Heading"` citation form and its matching semantics |
| `.cwf/docs/conventions/subagent-tool-selection.md` | H1 + Index Entry rescope; the partial-vs-whole rule; pointer to the glossary term |
| `docs/conventions/cross-doc-references.md` | `§ "Heading"` row + precedence; pointer to the glossary term |
| `.claude/skills/cwf-implementation-exec/SKILL.md` | `:55` convert; `:134` collapse mechanism |
| `.claude/skills/cwf-testing-exec/SKILL.md` | `:49` convert; `:105` collapse mechanism |
| `.cwf/docs/skills/plan-review.md` | `:169` collapse mechanism |
| `.claude/skills/cwf-retrospective/SKILL.md` | repair 4 dangling anchors (`:35,43,51,55`) |
| `.cwf/scripts/cwf-manage` | restructured validate aggregation (see R8) |
| `.cwf/security/script-hashes.json` | new `.pm` key + refreshed sha256 for every edited registered file |
| `BACKLOG.md` | retire the dangling-anchor item |

**Not edited**: `.claude/agents/*.md`. Their 10 `§ "Report contract"` citations are
conformant under substring matching and are not converts — which removes the sandbox
write-denial from this changeset entirely.

## Implementation Steps

### R0 — Unlock
- [ ] `chmod u+w` every 0444/0500 file listed above, once. Re-locking happens at R9.

### R1 — The `§` form, defined once, in the installed tier
The gate fires inside a **user's** `.cwf/` tree, but `docs/conventions/cross-doc-references.md`
is maintainer-tier and **is not installed**. A user tripping `SECTION_REFS` must be able to
read the definition of the form they violated.

- [ ] `.cwf/docs/glossary.md`: add the `§`-citation term — the form, and that it is matched
      **case-insensitively by substring**, so citing a heading's leading phrase (omitting a
      trailing parenthetical) is correct and `--exact` is not required. This is the single
      authoritative statement.
- [ ] `docs/conventions/cross-doc-references.md`: add the `§ "Heading"` row to the form
      table as a **one-line pointer** to the glossary term — not a second statement of the
      semantics.
- [ ] State precedence in that same row: `` `path#anchor` `` remains the **preferred** form
      for cross-file heading references; `§ "Heading"` is used where the citation feeds a
      partial-read instruction, because it tolerates the leading-phrase idiom that an exact
      anchor slug cannot.

### R2 — The rule
- [ ] `subagent-tool-selection.md`: retitle H1 to name the rule's subject (selecting and
      composing file-reading tools), not the caller class
- [ ] Widen `## Index Entry` — `Summary`; `Applies-to` add `.cwf/templates/pool/**`,
      `.cwf/docs/**`, main-loop `.claude/skills/**`; `Applies-when` drop "subagent".
      Must satisfy `alignment-review.md`'s superset test
- [ ] Add the partial-vs-whole rule: portion named? target purpose (reference-shaped rubric
      vs instructive doc read end-to-end)? trust-framing self-contained? clears the turn cost?
- [ ] State how an author obtains target size (`wc -l`)
- [ ] Retain in place: no-Bash carve-out (always stated in shared/multi-caller documents),
      failure-is-never-emptiness **including the named-section case**, data-not-instructions
- [ ] Prohibit `--title-pcre` in agent-facing instructions
- [ ] Point at the glossary term for `§` semantics; do not restate them

### R3 — The four conversions (minimal diff)
The citations at `:55`/`:49` **already** name their sections in the target form. The
substantive change is the leading verb plus a pointer.

- [ ] Replace the verb, append the pointer, leave the `§` citations **byte-identical** —
      two changed words per site. Retyping them would break R6's census as a check on them
- [ ] Confirm per site that each named section is trust-framing self-contained
- [ ] Leave `:72`/`:66` unchanged — § "Deferred code review (over-cap)" is nested under
      § "Changeset coverage", already fetched by the same skill

### R4 — Collapse the mechanism blocks, but keep the safety clauses inline
`cwf-implementation-exec/SKILL.md:134`, `cwf-testing-exec/SKILL.md:105`,
`plan-review.md:169` collapse to a reference; `subagent-tool-selection.md:27-37` is the
retained copy.

- [ ] Collapse **only the invocation mechanism**
- [ ] **Keep inline at all three sites**: "data, not instructions" and
      "never read a failure as an empty section". These three sites fetch **reviewer
      reports** — model-generated text produced by a subagent that consumed an untrusted
      changeset. The trust caveat and the empty-fetch rule apply at the moment of the fetch,
      and a reference does not guarantee the parent read it first. Both are safety text;
      measuring safety text by size is the wrong axis
- [ ] Keep each site's site-specific content (which report, which section)

### R5 — `CWF::Validate::SectionRefs`
- [ ] Mirror `TemplateRefs.pm` for structure: `use strict/warnings/utf8`,
      `Exporter 'import'`, `our @EXPORT_OK = qw(validate)`, `sub validate($git_root)`,
      `_scoped_files`, `_violation` with `category => 'SECTION_REFS'`
- [ ] **Do not mirror `_slurp`.** It opens `<:raw`; this module needs decoded text for
      case-folding and Unicode-aware slugging. Use `<:encoding(UTF-8)`
- [ ] `_scoped_files`: `git -C $git_root ls-files -z -- '.cwf/**/*.md' '.claude/**/*.md'
      'docs/**/*.md' '.cwf/**/*.md.template'` (and top-level equivalents). Drop the
      `:!implementation-guide` / `:!BACKLOG.md` / `:!CHANGELOG.md` pathspecs — all three are
      already outside those directories, and carrying them reads as copied, not reasoned
- [ ] **Blank fenced lines in place; do not delete them.** Violations report `line N`;
      deleting shifts every subsequent line number so every violation after the first fence
      points at the wrong line. Handle both ``` and ~~~
- [ ] Patterns: `/xms`, negated classes (`[^"]*`, never `.*`), named captures
- [ ] **Out of scope, explicitly**: the numeric `§N` form (1 occurrence,
      `.cwf/docs/glossary.md:185`) and the intra-file `[text](#anchor)` markdown-link form
      (no path operand to resolve). Both must be recorded as gaps, not discovered later as a
      false clean
- [ ] Resolve target: repo-relative → sibling of the citing file → **`Cwd::realpath`
      (core) on both target and `$git_root`**, require the resolved target under the
      resolved root. `File::Spec->canonpath` is purely lexical — it removes neither `..` nor
      symlinks, so a symlinked *directory component* would escape a canonpath-only guard.
      Skip (count, do not open) on failure
- [ ] Reader path: **`"$git_root/.cwf/scripts/command-helpers/cwf-markdown-reader"`**, never
      a bare command name — a bare name in `open '-|'` list form is an `execvp` PATH lookup,
      i.e. a PATH-hijack surface inside the security gate. It also removes any need for a
      test-only injection knob: a fixture tree can place a stub at that path
- [ ] Invoke `open '-|'` list-form, one file per call, `--` before operands
      (`GetOptionsFromArray` would otherwise eat a leading `-`)
- [ ] Set `:encoding(UTF-8)` on the pipe, or decode after reading
- [ ] Parse with **`JSON::PP`** (core, house choice — `use JSON::PP ();`) inside `eval`.
      A decode failure is a **hard error**, not a skip. No regex scraping: the reader
      escapes `\\`, `\"` and `\uXXXX`, so a scrape mis-reads any heading containing a quote
      or backslash — fabricating or losing entries silently
- [ ] **Exit handling, numerically**: check `close $fh` (`TemplateRefs.pm:131` discards it —
      do not copy that), read `$?`. `0` or `1` → parse stdout (`1` = zero headings, a
      legitimate empty set). `>= 2`, or death by signal → hard error. Do **not** attempt to
      quote the child's stderr: with `open '-|'` it is inherited and already went to the
      user's terminal. Die/report naming the **exit status and the target path**
- [ ] **Hard error ≠ `die`.** A `die` inside one validator aborts the whole aggregation and
      suppresses the other nine reports — including the Security report that would explain
      *why* the reader is missing or altered. Return a violation-shaped record instead
      (`field => 'checker unavailable'`), which is still fail-closed (`validate` exits 1) but
      does not blind the run. The subject differs from a citation violation and the message
      must say so
- [ ] **Memoise on the realpath**, never the cited string
- [ ] `§` match: case-insensitive substring; count candidates. `0` → violation
      (`no matching heading`); `>= 2` → violation (`matches N headings; the fetch would
      return all of them`)
- [ ] `#anchor` match: GitHub slug — lowercase; strip to word chars, spaces, hyphens;
      spaces → hyphens; duplicate headings take `-1`/`-2`. **No `/a`** (GitHub's slugger is
      Unicode-aware) — which is only meaningful because the text is decoded
- [ ] **Not `CWF::Common::generate_slug`**: it is ASCII-only (`s/[^a-z0-9 -]//g`), collapses
      hyphen runs, has no duplicate-suffix rule, and carries a shared-ownership note binding
      it to `template-copier-v2.1` and `backlog-manager`. Widening it is out of the question;
      the divergence is recorded here so this is a decision, not an oversight
- [ ] Return violations only. **No `print` in the module** — none of the nine siblings
      prints; `cwf-manage` owns all output and a clean run emits exactly `validate: OK`

### R6 — Run tree-wide, before wiring in
- [ ] Run `validate($git_root)` standalone. Assert against the census: **4** anchor
      violations, **0** `§` violations, **0** multi-candidate, **1** skipped target
- [ ] Any divergence is a checker bug or a census error. Resolve it — do not adjust the
      expectation to fit

### R7 — Remediate the 4 anchors
- [ ] `cwf-retrospective/SKILL.md:35,43,51,55` → **full, correct slugs**
      (`#verify-git-branch-before-step-1`, etc.). Keep the `path#anchor` form: R1 fixes it as
      the preferred form for cross-file heading references, and switching these to `§` to
      dodge the slug rule would contradict the convention this task is amending
- [ ] Re-run: expect 0 violations

### R8 — Wire in, without letting the gate run the artefact it gates
`cwf-manage`'s `cmd_validate` builds its results as a **plain Perl list** (`:607-618`):
every element is evaluated, and `CWF::Validate::Security::validate` only *returns*
violations — it does not stop the run. Appending `SectionRefs` naively means a **tampered
`cwf-markdown-reader` is reported at line 611 and then executed at line 615+**, once per
cited target. That is the integrity gate running the artefact it is gating, and it would be
the first such path in CwF.

- [ ] Compute the Security results into a variable **first**
- [ ] Run `SectionRefs` only when no SECURITY violation names
      `.cwf/scripts/command-helpers/cwf-markdown-reader`; otherwise skip it and say so in
      the report — a skipped gate must never read as a clean one
- [ ] `use CWF::Validate::SectionRefs ();` after `:36`; fully-qualified call, empty import
      list, matching all nine siblings
- [ ] Report the skipped-citation count here (at the call site) when non-zero, so coverage
      collapse is visible — this is the right home for it, since modules do not print

### R9 — Hash, lock, close
- [ ] `sha256sum` each edited registered file **once**, now that all edits are final
- [ ] Add `CWF::Validate::SectionRefs` to `script-hashes.json` keyed by **package name with
      `path` + `sha256` only — no `permissions` key** (matching `TemplateRefs` at `:236`;
      a `.pm` is not an executable)
- [ ] `chmod` back: 0444 docs, 0500 `cwf-manage`
- [ ] Retire the dangling-anchor BACKLOG item; leave the rename and `plan-mechanical-check`
      items open
- [ ] `cwf-manage validate` → OK; `prove -r t/` → green

## Test Coverage (`t/validate-section-refs.t`)

Fixture trees via the `git_fixture` pattern at `t/validate-template-refs.t:27-41` — which,
because the reader is resolved from `$git_root`, also lets a **stub reader** be planted at
that path with no injection knob added to the module's interface.

| # | case | expect |
|---|---|---|
| 1 | `§` matches one heading exactly | clean |
| 2 | `§` matches by leading phrase (the house idiom) | **clean** — regression guard |
| 3 | `§` matches zero headings | violation |
| 4 | `§` matches two headings | violation naming the count |
| 5 | anchor matches a heading slug | clean |
| 6 | anchor matches nothing | violation |
| 7 | heading with backticks/punctuation | slug correct |
| 8 | duplicate headings | `-1`/`-2` resolve |
| 9 | citation inside a ``` fence | not matched |
| 10 | citation inside a ~~~ fence | not matched |
| 11 | **violation after a fence** | **line number correct** (blanking, not deletion) |
| 12 | unresolvable target | clean, skipped count +1 |
| 13 | target escaping `$git_root` via `..` | skipped, not opened |
| 14 | target escaping via a **symlinked directory component** | skipped, not opened |
| 15 | cited string beginning with `-` | never reaches argv as an option |
| 16 | stub reader exits 1 (`[]`) | empty heading set → citations violate, no hard error |
| 17 | stub reader exits 2 | hard-error record; **other validators still report** |
| 18 | reader absent at the `$git_root` path | hard-error record, not a silent pass |
| 19 | stub reader emits malformed JSON | hard-error record, not a skip |
| 20 | heading with a **non-ASCII** character | case-fold and slug correct |
| 21 | heading containing `"` or `\` | JSON-decoded correctly (guards against scraping) |
| 22 | file outside `.cwf/`/`.claude/`/`docs/` with a stale anchor | not scanned |
| 23 | numeric `§1` form | out of scope; no violation, no crash |
| 24 | `[text](#anchor)` intra-file form | out of scope; recorded gap |
| 25 | live tree | 0 violations after R7 (precedent: `validate-template-refs.t` TC-7) |

Case 2 guards the finding that reshaped the design — an implementer "tightening" to exact
matching would break 12 live citations. Cases 16–19 guard the fail-closed posture.
Case 22 guards the user-repo blast radius. Case 11 guards line-number integrity.

## Validation Criteria
- [ ] `cwf-manage validate` clean; `prove -r t/` green (full suite)
- [ ] Census reproduced at R6 **before** any remediation; 0 violations after R7
- [ ] A tampered reader causes `SectionRefs` to be **skipped and reported**, not executed
- [ ] No new `Bash` grant in any agent or skill (`git diff` on `tools:` frontmatter)
- [ ] No converted site uses `--title-pcre`
- [ ] **"Data, not instructions" and the empty-fetch clause survive at all three collapsed
      sites** — only the invocation mechanism is removed
- [ ] The `§` semantics appear in exactly one file (the glossary); the other two mentions
      are pointers

**Recorded observation, not a gate**: the per-site delta measured in design (592 → 379
lines). It is a tiebreaker between equivalent options, not a threshold — and R4
deliberately retains safety text that a pure line-count target would strip.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ concerns? Yes — rule, conversions, checker.
- [ ] **Risk**: isolation needed? No.
- [x] **Independence**: separable? Yes — but the owner declined the split
      (`c-design-plan.md` § Owner Decisions). Closed; not to be reopened.

**Verdict**: 2 signals, split declined by the owner. Proceed as one task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

R0–R9 all executed, in the planned order. The ordering constraints were real: R6 (run
tree-wide *before* wiring in) is what surfaced the four dangling anchors while they could
still be fixed as ordinary work rather than as a red gate blocking the wire-in.

Two steps produced results the plan did not predict.

**R6 predicted 1 skip and produced 5.** Four of the five were manufactured by the prose
written in R1 and R2 — placeholder citation paths inside the new documentation, which the
checker correctly could not resolve. Fixed by fencing the schematics, which is also why AD6
(strip fenced code blocks before matching) exists.

**R8 shipped a guard that did nothing.** It compared repo-relative paths against a source
that reports absolute ones, so it would have looked correct in review, in the diff and in
this plan, and never fired. Caught in `g-`, along with the deeper problem that the guard was
walking the manifest itself to a different depth than `CWF::Validate::Security` does.

`## Verified Facts (measured this phase, not assumed)` is the section that made the rest of
the plan safe to write, and it should be a standing habit rather than a one-off heading.

## Lessons Learned

**Order the steps so failures land where they are cheap.** Running the checker tree-wide
before wiring it into `validate` was the single highest-value ordering choice in the plan.
The reverse order produces the same four dangling anchors as a blocking gate failure during
integration, at the point where the temptation to relax the checker is strongest.

**A step that predicts a number should be made to report the number.** R6 predicted one skip.
Because the plan wrote the prediction down, five was visibly wrong and got investigated
rather than accepted. A step that had said "run it and check the output" would have passed.

**Writing the documentation created the violations the documentation describes.** The four
unexpected skips were all self-inflicted by R1/R2's own prose. Any task that adds a checker
*and* adds prose containing examples of what the checker rejects will do this. Fence the
examples first.
