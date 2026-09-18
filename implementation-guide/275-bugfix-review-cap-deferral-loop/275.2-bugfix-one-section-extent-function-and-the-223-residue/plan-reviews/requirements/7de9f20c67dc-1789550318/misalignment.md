<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 275.2
     Plan revision: 7de9f20c67dcde6a13e351468aab853f8ba5ec5e   Run key: 7de9f20c67dc-1789550318
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

**Harness neutralisation notice.** The injection detector fired on this report in the
parent's channel, matching pattern `settings-json`. The passage it fired on is finding 1's
observation that `context-inheritance-v2.0` is "hash-registered in `script-hashes.json` and
present in `.claude/settings.json`" — a factual citation establishing that the copy is live,
not a directive. Recorded here because the preserved bytes are the **pre-neutralisation**
form and carry no notice of their own. No action was taken on the passage beyond verifying
the claim.

- 1, a third live `extract_headers` copy at `context-inheritance-v2.0:90`: **applied** —
  verified; FR2 names it, and the measurement section records the reader's own roster
  (`cwf-markdown-reader.md:355`) as already saying "the two script copies".
- 2, a fourth heading match at `Backlog.pm:479`: **applied** — named in FR2's
  fold-in-or-exclude-with-a-reason list.
- 3, FR5 misses `Validate/Consistency.pm:198-199`, plus `template-copier-v2.1` and
  `plan-mechanical-check:392,430`: **applied** — all three added, and the last pair is
  flagged as the highest-consequence `md_section` path because it guards the
  standing-requirements block itself.
- 4, FR1 does not name the existing converged home: **applied** — FR1 is now explicitly a
  change to `section_bounds` in `CWF::MarkdownParser`, and Open Decision 3 is narrowed to
  the exported *name* rather than the home.
- 5, FR9 under-scopes what the `.cwf/lib` dependency falsifies: **applied** — the
  security-audit bullet (`:238-239`) and the transitive-capability table (`:247-254`) are
  both named alongside the self-containment claim.
- 6, FR7 borrows a rename checklist it has excluded rename-style matching from: **applied** —
  the citation is narrowed to step 5 with the limitation stated, and the enumerated
  candidate set becomes the acceptance's denominator.

On the reported alignment-set degradation (`central-template-pool (applies-when-truncated)`,
`defects: 1`): noted and not acted on. The reviewer's judgement — that the abstraction
governs the templates rather than per-task instances — matches how `a-task-plan.md` already
carries an `Open Decisions` section, so the added non-template headings are not a deviation.
Recorded because the judgement rested on a truncated predicate.

I read the plan, the alignment set, the worktree diff of this round's edits, and verified the plan's site claims against HEAD.

**Alignment-set degradation.** The header shows `defects: 1` — `central-template-pool (applies-when-truncated)` (`.cwf/docs/abstractions/central-template-pool.md`). I judged that entry on a truncated condition: the plan adds two non-template `##` sections (`What was measured at HEAD…`, `Open Decisions`) to a pool-derived file, and I read the abstraction as governing the templates rather than per-task instances (and `a-task-plan.md` already carries `Open Decisions`), so no finding — but that judgement rests on a partial predicate. `dropped: 0`.

What I checked positively: the standing-requirements block is byte-identical to `.cwf/docs/conventions/standing-requirements.md` § Standing Requirements; the duplicated triple is confirmed at `TaskPath.pm:629`, `WorkflowFiles.pm:507`, `migrate-v2.1-file-order:93`; `hash-updates.md` is honoured by FR9/AC13; `perl.md` (core-only, `use utf8;`) by Constraints; `design-alignment.md` § 3 step 5 is cited accurately.

Findings:

1. **FR2's set omits a third live copy of the heading match.** `extract_headers` exists three times, not twice: `.cwf/lib/CWF/ContextInheritance/Core.pm:40`, `.cwf/scripts/command-helpers/context-inheritance-v2.1:94`, **and `.cwf/scripts/command-helpers/context-inheritance-v2.0:90`** (`/^(#{1,6})\s+(.+)$/` at `:99`). v2.0 is live — hash-registered in `script-hashes.json` and present in `.claude/settings.json`. The reader's own roster at `.cwf/docs/reference/cwf-markdown-reader.md:355` records the deferred set as "`Core.pm` **and the two script copies**"; FR2 folds in one of the two. Because AC4 scopes its search to "the enumerated files", the gap cannot fail the AC, while NFR3 claims "exactly one implementation … of the heading match". Add `context-inheritance-v2.0` to FR2, or state the exclusion and narrow NFR3's claim.

2. **A fourth independent heading match is unaccounted for.** `.cwf/lib/CWF/Backlog.pm:479` carries `/^#{1,6}[ \t]/`. Backlog.pm already converged its *fence* rule onto `fence_map` (roster, `.cwf/docs/reference/cwf-markdown-reader.md:350`), so it is a known convergence site with the heading half left behind. Either name it in FR2 or record it as an explicit exclusion with a reason; NFR3's "exactly one implementation of the heading match" is false otherwise.

3. **FR5's consumer list misses a direct `section_bounds` consumer.** `.cwf/lib/CWF/Validate/Consistency.pm:198-199` calls `extract_field` (→ `find_field_line` → `section_bounds`) for `**Task**` and `**Branch**` inside `## Task Reference`. It is not `has_section`, not the anchor read, not the Status read, and not `md_section`, so AC7's frozen-fixture check would not cover it. Add it. Also worth naming explicitly under FR5: `template-copier-v2.1` (splices the standing-requirements block via `md_section`) and `plan-mechanical-check:392,430` (compares the two sides via `md_section`) — both reach `extract_section`, and they are the pair that guards the standing-requirements block itself, so a silent extent change there is the highest-consequence `md_section` path.

4. **FR1 does not name the existing converged home, so design may re-decide it.** The codebase already declares one: `.cwf/docs/reference/cwf-markdown-reader.md:347` records `.cwf/lib/CWF/MarkdownParser.pm` as the "converged home" for both the fence rule and section scoping, and `MarkdownParser.pm:230-248` documents `section_bounds` as "the ONE section-scoping rule", fence-aware already (it takes the fence map as an argument) and lacking only level-awareness. FR1's "A single function determines where a markdown section ends" reads as a new artefact. State that FR1 is a change to `section_bounds` in `CWF::MarkdownParser` — Open Decision 3 is about whether the *exported name* survives, not about which module is the home. Cite `docs/conventions/design-alignment.md` § 1 (single source of truth).

5. **FR9 under-scopes what the `.cwf/lib` dependency falsifies.** The Constraints entry retires the reader's self-containment, but FR9 names only "the reader's documented self-containment claim". Two further passages in the same hash-registered file are falsified: the security-audit bullet at `.cwf/docs/reference/cwf-markdown-reader.md:238-239` ("**No `$0` or `@INC` manipulation**, no `use lib`, no `FindBin`" — asserted as an *audited* property, not a note), and the "Transitive: what the modules can do" table at `:247-254`, which enumerates every `use`d module's spawn/`%ENV` capability and is authored as exhaustive; `use lib` + `CWF::MarkdownParser` and its own imports add rows to it. Name both in FR9 and extend AC14.

6. **FR7 borrows a rename checklist for a sweep it has excluded rename-style matching from.** FR7 scopes the sweep to "every recorded argument that rests on the doc review, not only text containing the string '223'", then makes its acceptance "the sweep follows `docs/conventions/design-alignment.md` § 3". That checklist's step 1 is `git ls-files | … xargs grep -l '<old-name>'` — precisely the method FR7 says is insufficient; only step 5 (re-run a skill, grep generated output) transfers. As written, AC10 and AC11 can only confirm passages already found, and no method is stated for finding the rest. Either restrict the citation to steps 1 and 5 with the string-match limitation acknowledged, or state the enumeration method (e.g. the artefact set derived from Task 223's own changeset, plus the parent 275 plan's recorded site list) as the sweep's basis.

```cwf-review
state: findings
summary: requirements enumerate two of three live heading-match copies and miss a direct section-rule consumer, so the "exactly one implementation" claim cannot be checked by its own acceptance criteria
```