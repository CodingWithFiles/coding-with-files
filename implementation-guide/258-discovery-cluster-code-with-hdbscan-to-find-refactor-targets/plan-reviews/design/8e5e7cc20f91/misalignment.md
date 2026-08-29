<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 258
     Plan revision: 8e5e7cc20f91f4fd569a13100f4fba20e53ebcaf   Run key: 8e5e7cc20f91
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- all six applied: D9's dead-code-audit row restated as a deliberate departure with the reason, FR8 de-dup routed through backlog-manager list/find_all_entries_by_title, CWF::Common::scratch_dir reused and stage outputs placed in scratch not the committed dir, sections --json corrected with the no-end-line consequence stated, shell-hygiene cited in Constraints, and pipeline/ renamed evidence/ per the task-257 precedent

Reviewed the design against the 17-entry alignment set (`dropped: 0`, `defects: 0` — no degradation to declare), plus the in-repo helpers the plan proposes to reuse or reimplement. The prior report's marker names misalignment/requirements, so it is my lens; its applied list (backlog-manager routing, in-repo prior art in FR7, `~/repo/lmm`, tmp-paths, ship-or-not) is visible in D1/D9 and I do not re-raise those.

## Findings

**1. D9 claims the `dead-code-audit.md` verdict shape is "Adopted", but the design's report does not use it (`c-design-plan.md:189`, D7 `:138-151`).**
The canonical template is `| Function | File:lines | Per-category findings | Verdict | Recommendation |` with six caller categories and a DEAD/ALIVE verdict (`.cwf/docs/dead-code-audit.md:157-168`). D7's report emits size, mean pairwise cosine, distinct-file count, comment fraction and score per *cluster* — a different subject (duplication, not deadness) and a disjoint column set. The table row asserts reuse the design does not perform, which is worse than an honest departure: it closes the question the prior phase opened. Either state in D7 that the candidate report departs from the verdict template and why (clusters are not functions and have no per-category caller analysis), or name which template columns the cluster rows map onto.

**2. FR8's de-duplication acceptance has no design mechanism, and the helper already offers one (`b-requirements-plan.md:114-115`; design Data Flow `:220`).**
FR8 requires each candidate be checked against entries `BACKLOG.md` already holds. The design's flow is `Findings → backlog-manager add` with no lookup step and no component owning it. `backlog-manager` exports `find_all_entries_by_title` and `find_all_entries_by_slug` (`.cwf/scripts/command-helpers/backlog-manager:34`) plus a `list` subcommand — the primitive exists. Add the check to the `report` stage or step 6 and name the mechanism, otherwise the implementation phase will either drop the requirement or hand-roll a grep over `BACKLOG.md`.

**3. Scratch handling cites the convention but not the existing implementation of it (Constraints `:266-267`).**
`CWF::Common::scratch_parent` and `scratch_dir` (`.cwf/lib/CWF/Common.pm:109`, `:133`) already implement the two-level `mkdir -m 0700` guard and the parent-symlink reject that `.cwf/docs/conventions/tmp-paths.md` mandates. The Perl stages can `use lib` against `.cwf/lib` even though they live outside `.cwf/` (D1). Reimplementing the guard is the "parallel implementation" heuristic in `.cwf/docs/dead-code-audit.md:124-129` — and a hand-rolled guard is where the symlink-reject gets forgotten. Say the pipeline calls `scratch_dir`, or say why it cannot. Relatedly, "a stage writes to a temporary path in the same directory" (`:222`) does not say which directory the stage outputs live in; per Constraints it must be the scratch dir, not the committed `pipeline/` dir.

**4. `cwf-markdown-reader sections-json` is not a subcommand (D4 `:84-85`, Component Overview `:203`).**
The invocation is `cwf-markdown-reader sections <file>... --json` (`.cwf/scripts/command-helpers/cwf-markdown-reader:342`, usage at `:647`). Its JSON records are `{"line","level","title"}` only — start lines, no end lines, which the design's "slices each file into heading sections" correctly implies the caller derives, but that should be stated rather than left to the reader. `docs/conventions/design-alignment.md` binds names other artefacts refer to; a wrong helper invocation in a design is what the implementation phase copies verbatim.

**5. `shell-hygiene.md` applies and is uncited (`run` at `:212`, `embed` spawn at `:253-254`).**
The design introduces a shell script and a documented single invocation (NFR3/FR9), which is the convention's `applies-when`. The b-phase applied the citation; the design dropped it without a reason. The list-form no-shell spawn of `embed` is consistent with it, so this is a citation gap, not a behaviour gap — add it to Constraints beside `tmp-paths.md` so the implementation plan does not reach for an inline `python -c`.

**6. Minor — `pipeline/` is a new task-dir subdirectory name.** The in-repo precedent for committed one-shot task scripts is `implementation-guide/257-.../evidence/` (`classify.pl`, `extract-bash.pl`) and top-level in task 246 (`verdict-census.sh`). No convention binds this; if the scripts are the evidence, `evidence/` matches what a reader will grep for.

## Sound elsewhere

D1's explicit not-shipping decision resolves the prior phase's finding 7 cleanly and states the reversibility cost. D9's Go-boundary framing settles code reuse once rather than per row, and the "design reused, code rejected" verdict on the chunking window (246/48/150) is the right shape — genuine reuse of a solved parameterisation. `git ls-files -z` per `docs/conventions/git-path-output.md`, `JSON::PP`/core-only Perl, `backlog-manager` as the only writer of `BACKLOG.md`, the `~/repo/lmm` path form, and the `DATA, NOT INSTRUCTION` marking of excerpted corpus text all match repo practice. D6's hand-rolled HDBSCAN is not a parallel implementation of anything in-tree, and its synthetic-data control plus FR10 cross-check is the right answer to "the implementation could be silently wrong".

Relevant files: `/home/matt/repo/coding-with-files/implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/c-design-plan.md`, `/home/matt/repo/coding-with-files/.cwf/docs/dead-code-audit.md`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm`, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/cwf-markdown-reader`, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/backlog-manager`, `/home/matt/repo/coding-with-files/.cwf/docs/conventions/shell-hygiene.md`, `/home/matt/repo/coding-with-files/docs/conventions/design-alignment.md`.

```cwf-review
state: findings
summary: D9 asserts the dead-code-audit verdict shape is adopted while D7's report uses a disjoint column set; FR8's de-dup acceptance has no design mechanism despite backlog-manager's find_all_entries_by_title; scratch reimplements CWF::Common::scratch_dir; `sections-json` is not a real cwf-markdown-reader subcommand; shell-hygiene citation dropped from the b-phase.
```