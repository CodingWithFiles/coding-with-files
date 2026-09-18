<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 275.2
     Plan revision: 7de9f20c67dcde6a13e351468aab853f8ba5ec5e   Run key: 7de9f20c67dc-1789550318
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- 1, the triple converges on `find_field_line`, not the extent function: **applied**, and
  this was the round's most consequential correction. Verified `MarkdownParser.pm:310` and
  the parent's `d-implementation-plan.md:125-134`. The first revision of this plan inherited
  the parent's **`c-`** site list and missed that the parent's **`d-`** had already reduced
  it — re-widening a recorded scope reduction. FR2 now has two targets and the measurement
  section states the reduction rather than citing it.
- 2, FR2 requires a second function no requirement names: **applied** — FR1 now states two
  exports as the deliverable.
- 3, the context-inheritance convergence is smaller and misses a copy: **applied** —
  verified three `extract_headers` definitions; `context-inheritance-v2.1:94` is deleted in
  favour of the module rather than converged, and `v2.0:90` is named.
- 4, `create_fence_fixtures` already exists and "committed fixtures" contradicts its
  recorded reason: **applied** — verified at `t/lib/CWFTest/Fixtures.pm:408`. FR4 now names
  the generator and makes "committed" mean the expected *outputs*, frozen in the test file.
- 5, hash-refresh policy stated three times: **applied** — FR9's clause and the separate AC
  are cut; the Constraints bullet is the single restatement, kept for the recorded Task 147
  reason.
- 6, acceptance content has three homes: **partly applied** — `## Acceptance Criteria` is
  now stated as the single testable home and the FR-level lines point to it; NFR5's
  restatement list is removed. Not fully normalised: several FRs still carry a sentence of
  acceptance context where cutting it would leave the requirement unreadable. The remaining
  duplication is smaller but real, and is left rather than claimed closed.
- 7, FR6's four-case table: **applied** — restated as one predicate with disjoint triggers.
  The reviewer's note that `yes`-on-unparsable should survive is honoured; only the branch
  count changed.

Prior context read: `275.2/a-task-plan.md` in full; parent `a-`, `b-`, `c-` via `cwf-markdown-reader sections` (heading maps only) plus `c-design-plan.md:663-758` (D14) in full — I did not read the parent `b-requirements-plan.md` body. **Deviation to disclose**: my codebase grep surfaced the parent `d-implementation-plan.md`, which is *not* in the closed `prior_plan_files` list, and I read `:110-149` of it. That file turns out to carry the correction Finding 1 rests on, so its omission from the enumeration is itself worth reporting — this task is defined as that file's S4/S5. The two refused history inputs (`#3`, `.cwf/lib`) cost nothing: I read the library sources directly. I did not read the four supplied source-history artefacts; no finding below turns on history.

No premise finding: FR1–FR5 exist because parent design D14 is a recorded owner decision taken against two reviewers' advice, and FR6–FR8 are owner-assented scope. I am not proposing to cut any of that.

**1. FR2 names the wrong convergence target for the duplicated triple, and the parent already found the cheaper one.** `TaskPath.pm:629`, `WorkflowFiles.pm:507` and `migrate-v2.1-file-order:93` are streaming `Template Version` reads, not extent computations. `CWF::MarkdownParser::find_field_line($file, $section_re, $key_re)` (`.cwf/lib/CWF/MarkdownParser.pm:310`) already answers exactly that question, is already exported, is already fence-aware, and takes a **path** — confirmed in source. Routing these three at the new extent function instead forces each to slurp its file into an array to answer a question the module answers from a path. The parent's own `d-implementation-plan.md` § 2 (`:125-134`) states this reduction explicitly ("They converge onto `find_field_line` instead… a reduction in scope"), and 275.2's FR2 silently re-widens it. **Action**: FR2 should enumerate two targets, not one — the extent function for `section_bounds`/`extract_section`/`_disposition_locate`, and `find_field_line` for the triple. AC4 ("no independent heading-termination regex remains") is already target-neutral and needs no change.

**2. FR1 defines one function; FR2 requires a second one that no requirement names.** `ContextInheritance::Core::extract_headers` computes no extent (the plan says so itself at § "What was measured"). Converging it "on the heading-parsing half" needs a library heading-collector, and there is none: `parse_headings` exists only inside `cwf-markdown-reader` (grep over `.cwf/lib` returns no definition). So FR2 commits the task to a second new export that FR1's "a single function", NFR3's "exactly one implementation … and one of the heading match" and the goal sentence all obscure. **Action**: say in FR1 that the deliverable is two exports (extent + heading scan) over one fence map, or drop the heading-parsing half from FR2 and leave `extract_headers` fence-unaware with that recorded. Trade-off: the second export is genuinely cheaper than one function serving both shapes, but it must be a stated deliverable, not a consequence discovered in `d-`.

**3. The context-inheritance convergence is smaller than FR2 assumes, and misses a copy.** `context-inheritance-v2.1:28` already carries `use lib "$FindBin::Bin/../../lib"`, and `Core.pm` is on that path — its `extract_headers` at `:94` is a straight duplicate of `Core.pm:40`, not an independent site. Deleting it and calling `CWF::ContextInheritance::Core::extract_headers` leaves **one** site to converge instead of two. Separately, there is a fourth byte-identical copy at `context-inheritance-v2.0:90` that FR2 does not enumerate, so AC4's "enumerated files" search passes with an unconverged copy standing — the exact divergence the task exists to remove. **Action**: rewrite FR2's context-inheritance clause as "the script's duplicate is deleted in favour of the module", and either add v2.0 or record its exclusion in FR7's explicit-exclusions style.

**4. FR4/FR5's "committed fixtures" duplicate an existing generator, and contradict its recorded reason.** `t/lib/CWFTest/Fixtures.pm:408` `create_fence_fixtures` already builds the corpus these requirements describe — fenced heading, nested four-backtick, tilde, CRLF, lone-CR, no-final-newline, BOM — and its own header comment (`:403-407`) records **why a committed `t/fixtures/` tree cannot carry them**: git normalisation and editors rewrite the byte properties, and 69 of 86 `t/*.t` build inputs in a temp dir for that reason. FR4 and FR5 both say "committed fixture set". **Action**: name `create_fence_fixtures` as the corpus (extending it with AC1's `###`-under-`##` nesting case, which it lacks), and make "committed" mean the *expected outputs* frozen in the test file, not committed fixture documents. This is a reuse gain and removes a requirement that would be implemented against a recorded-bad pattern. Precedent for placement: `t/fence-converged-sites.t` already gathers per-site convergence assertions in one file.

**5. FR9's manifest clause, AC13 and the Constraints bullet are three copies of standing project policy.** `.cwf/docs/conventions/hash-updates.md` § Convention already binds same-commit refresh for every task, with its own plan-time-disclosure and pre-refresh-verification sections. **Action**: keep one restatement (the Constraints bullet, given the recorded Task 147 failure) and cut the other two; FR9 then carries only its actual content, the single-home records. Trade-off stated: restating a convention does help an implementer, which is why I recommend keeping one rather than none — but three homes for one rule is three places to drift.

**6. Acceptance content has three homes.** NFR3's acceptance *is* FR2's acceptance *is* AC4. NFR5 restates FR1a, FR3, FR6 and FR8 with no new obligation. AC1–AC12 largely restate FR-level acceptances. **Action**: make the `## Acceptance Criteria` list the single home and reduce the FR/NFR acceptances to references, or the converse — but pick one. At 9 FRs / 15 ACs for a 2–3 day task, the duplication is the bulk of the length, and each copy is an independent drift surface (R2, R3).

**7. FR6 maps two "cannot parse" cases to two different values on a distinction the requirement does not carry.** "Missing or malformed source ⇒ `unknown`" and "duplicated or unparsable record ⇒ `yes`" both mean the code could not read a trustworthy fact, and the split invites four ad hoc branches in `review-report-preserve`. **Action**: state one rule — a clean anchored whole-line match in the `# changeset-context:` block yields its value; anything else yields `unknown`; the breach record present yields `yes`. Trade-off: `yes`-on-unparsable is the more conservative flag and I am not asking for it to be dropped — I am asking for one predicate rather than a four-case table, because the table is what gets implemented inconsistently.

Nothing here argues the task should not be built, and I found no simpler alternative to the convergence itself; the findings are that the plan converges three sites onto a heavier mechanism than the parent already chose, builds fixtures that exist, and states its hash and acceptance obligations two or three times each.

```cwf-review
state: findings
summary: three Template-Version readers should converge on the existing path-taking find_field_line rather than the new extent function, the fence fixture corpus already exists in the test lib, one heading-parser copy is unenumerated and another is a deletable duplicate, and the hash-refresh and acceptance obligations are each stated three times
```