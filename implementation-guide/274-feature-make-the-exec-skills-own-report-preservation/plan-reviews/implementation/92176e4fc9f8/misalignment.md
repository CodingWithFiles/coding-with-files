<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 274
     Plan revision: 92176e4fc9f8378762381839a1e4dd00944267cd   Run key: 92176e4fc9f8
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 (the `plan-review.md` edit inventory names two sections; six other passages carry the
  rules being handed over, including a live instruction stating the old run-key grammar):
  applied in full. Step 5 now enumerates eight passages, with the disposition per passage.
  I verified four of the six directly — the § 0e degrade string, the § "section block"
  grammar, the § Gotchas regex copy, and the `report not preserved` occurrences. The §
  "section block" one is the finding that mattered most: step 0f treats that recorded line as
  the sole source of the key, so a stale grammar there records a key naming no directory, and
  nothing fails loudly.
- 2 (the run-key grammar gains a second home rather than one): applied. Your point that Step 7
  supplies the second composer is what settles it — improvements raised the same split and
  offered composing in the helper as the alternative, which that second caller rules out.
  Both halves now live in `CWF::Common`.
- 3 (Step 7 requires tracked-ness but `TaskState.pm` has no git access at all): applied.
  Verified — the module imports `WorkflowFiles`, `TaskLayout`, `MarkdownParser` and
  `ArtefactHelpers`, and not `Common`. Step 7 now names `capture_git`, the exact
  `git ls-files -z --error-unmatch --` form, one batched call rather than five, the new
  dependency, and the fail-closed disposition robustness also asked for.
- Note (the plan branch is still `findings`-only): applied as an explicit line — the
  asymmetry is now recorded as a decision rather than left to read as an oversight.
- Note (the stale `TaskState.pm:882,885` citation in both exec skills): applied — replaced
  with a symbol reference while those paragraphs are being edited, not re-pinned.
- Degradation recorded, not resolved: `central-template-pool (applies-when-truncated)` for the
  third round running. That is now a pattern rather than an incident and warrants a backlog
  entry in its own right.

Read the shared rules, the plan, the alignment set (`sources: 18 entries: 18 dropped: 0 defects: 1`), the worktree change record (the whole plan written over the template stubs), and the predecessor design-phase report for this lens.

**Predecessor check.** The marker at `/home/matt/repo/coding-with-files/implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/plan-reviews/design/986913e5a23c/misalignment.md` names `Reviewer: misalignment`, plan type `design`, task 274 — my lens. All four of its findings are visible as carried into this file and none dropped silently: Step 3 names `review_report_path`, `scratch_dir` and `path_contained`; Step 2 is the `CWF::SecurityReview` move; Step 4 treats the `Report:` shape as a contract edit in its own right; Step 6 adds the shipped-template exclusion default. It reviewed `c-design-plan.md`, not this file — what follows is about this file.

**What I checked.** The plan whole; `c-design-plan.md` §§ D3–D6; and the existing code the plan proposes to extend or consume: `.cwf/lib/CWF/Common.pm` (`%RUN_MARKER`, `run_marker_text`/`parse_run_marker`/`read_run_marker`/`_finish_marker`, `review_report_path`, `scratch_dir`, `path_contained`, `capture_git`, `mint_run_id`), `.cwf/lib/CWF/ArtefactHelpers.pm` (`atomic_write_text` mode contract, `begin_review_run`), `.cwf/lib/CWF/TaskState.pm` (`_lens_corroborated`, the `Report:` parse), `.cwf/scripts/command-helpers/plan-round-resolve` (`$RUN_KEY_RE`), `.cwf/docs/skills/plan-review.md` in full, both exec `SKILL.md` files, `.cwf/docs/glossary.md` section map, and `.cwf/security/script-hashes.json`. Verified rather than assumed: `parse_run_marker` already returns `epoch`, so the `<rev12>-<epoch>` key needs no new derivation; `atomic_write_text` really does require `mode` and replaces the destination, so Step 3's separate `destination-exists` refusal is necessary; `.claude/skills/*/SKILL.md` are *not* recorded in `script-hashes.json`, so the plan's same-commit refresh claim is correctly scoped to the files that are (`plan-review.md`, `glossary.md`, the `.pm` files, the helpers).

Applicable entries: `hash-updates.md` (met — Supporting Changes registers the new helper and refreshes every recorded edited file in the same commit), `perl.md` (met at Steps 2–3: `use utf8;`, core-only, `#!/usr/bin/env perl`, `capture_git` over a backtick; gap at Step 7, finding 3), `git-path-output.md` (met at Step 3's `git status --porcelain -z`; gap at Step 7), `design-alignment.md`, `cross-doc-references.md`, `glossary.md`, `standing-requirements.md`, `tmp-paths.md` (met via `scratch_dir` reuse), `subagent-tool-selection.md`, `shell-hygiene.md`, `wf-phase.md`, `session-hygiene.md`. Dead-code plan-time heuristics applied: no config knob without an operator (`ttl => 'exempt'` and `rev` both have named consumers), no parallel implementation left standing (Step 5 deletes the prose allocator rather than duplicating it) — the single-callsite question is folded into finding 2.

**Degradation**: the set reports `defects: 1` — `central-template-pool (applies-when-truncated)`. I judged it inapplicable (Step 6 edits `.cwf/templates/cwf-project.json.template`, a config template, not a workflow-file template under `.cwf/templates/pool/`, and no task type's phase set changes), but against a cut-off condition. Third round in a row this entry has arrived truncated.

## Findings

**1. The `plan-review.md` edit inventory names two sections, but at least six other passages in that same file carry the rules the helper takes over — including the degrade branch Step 5 exists to delete, and a run-key grammar that the change makes wrong (`docs/conventions/cross-doc-references.md`; `.cwf/docs/glossary.md` § "run key"; `docs/conventions/design-alignment.md` § 1).** "Files to Modify" and Step 5 scope the edit to §§ "Preserving the reports" and "Staging is part of this step". Step 5's own second bullet says leaving both forms is "the specific failure this step guards against" — these are exactly that, and they sit outside the scope the plan sets:

   - **§ 0e, `plan-review.md:135-142`** prescribes the retired degrade string verbatim: on a `git hash-object` failure, "skip preservation entirely, degrade every State to `<token>: report not preserved (no plan revision)`". Delete the branch in one section and it survives here, in a *different* failure path.
   - **§ "The section block in the plan file", `:610-619`** is the sole instruction for the recorded `Run key:` line, and it states the grammar as "`<rev12>` **or a suffixed `<rev12>-2`, `<rev12>-3`**". D3 replaces that with `<rev12>-<epoch>`. Step 0f then treats this line as the *sole* source of the key, so a stale grammar here does not fail loudly — it records a key that names no directory.
   - **§ Gotchas item 3, `:523-524`** ("On any preservation failure the pointer line is omitted") describes a non-fatal disposition the helper's refusal replaces.
   - **§ Gotchas item 6, `:528-529`** is a prose copy of `^[0-9a-f]{12}(-[0-9]+)?$`. The file already settled this class of question against itself at `:209-215`, when `plan-round-resolve` took ownership: "a prose copy of a Perl regex would bind nobody and drift from the thing that does bind." The same argument now applies to the write side. Follow the precedent rather than leaving a second grammar behind.
   - **`:531-533`** — "Two further rules bind the copy itself and are argued in § 'Preserving the reports'" — is an intra-file reference to a section Step 5 deletes.
   - **§ "Post-write self-check" `:829-834` and § "Stated limits" `:850-858`** reason about the retired allocator (the run-key-collision detector at `:829-831`), tell the author to "record the preservation failure against that reviewer", and assert that "a preserved report that was written but never staged produces no warning" — which Step 3's `git add` plus staging verification is precisely what closes.

   **Action**: extend Step 5's inventory to these six, saying per passage whether it is deleted, re-pointed at the helper's contract, or (for § "Stated limits") re-argued now that staging is verified. The run-key grammar bullet at `:610-619` is the one that must not be missed: it is a live instruction, not commentary.

**2. The run-key grammar acquires a second home rather than one (`docs/conventions/design-alignment.md` § 1; `R3`).** Step 1's last-but-two bullet puts run-key composition — "`<rev12>-<epoch>`, with the charset rule asserted at the point of composition" — in `CWF::Common`, while the recogniser stays a private lexical at `.cwf/scripts/command-helpers/plan-round-resolve:292` (`my $RUN_KEY_RE = qr/\A[0-9a-f]{12}(?:-[0-9]+)?\z/`). The design verified the two agree today; the plan is what decides whether they can disagree tomorrow, and an asserted-in-one-file, matched-in-another pair is the drift shape the convention names. This is not a Rule-of-Three objection about a single caller, because Step 7 supplies the second: corroborating "under this task's own reviews tree at the marker's run key" means `TaskState.pm` must compose the same key. **Action**: put both halves in `CWF::Common` — the composer and the `$RUN_KEY_RE` it asserts against — export the regex, and have `plan-round-resolve` consume it instead of holding its own copy; or state in Step 1 why two homes are accepted.

**3. Step 7 requires tracked-ness but names no mechanism, and `TaskState.pm` today has no git access at all (`docs/conventions/perl.md`; `docs/conventions/git-path-output.md`).** `_lens_corroborated` (`TaskState.pm:1320-1345`) is pure `-f`/`-e` plus parsing, and the module does not `use CWF::Common` anywhere — the only mention of it is a comment at `:557`. "Corroboration requires the path to be **tracked**, not merely present" therefore adds a git invocation, a new inter-module dependency, and a per-lens subprocess on a path the closure gate takes on every phase close. Left unspecified, the natural implementation is an interpolated backtick, which `docs/conventions/perl.md` bans and which Task 272 has already had to sweep out once. **Action**: in Step 7, name `CWF::Common::capture_git` as the invocation route and the exact form (`git ls-files -z --error-unmatch -- <path>`, `-z` per `docs/conventions/git-path-output.md`), state the new `TaskState` → `Common` dependency in "Files to Modify", and say whether one call per lens is acceptable or the five are batched.

## Notes, not findings

- `_lens_corroborated`'s **plan** branch is still `findings`-only (`TaskState.pm:1326` returns 1 for any non-`findings` terminal state, so a plan-side `error` corroborates with no report). Step 7's "Cover `error` as well as `findings`" reads as scoped to the exec shape. Since Step 3 makes the helper preserve `error` on both sides, worth one line in Step 7 saying explicitly whether the plan branch is left as is.
- Step 4 edits the paragraph at `.claude/skills/cwf-implementation-exec/SKILL.md:137` (and its twin in `cwf-testing-exec`), which cites the parser as `TaskState.pm:882,885`. That citation is already stale — the `Report:` parse is at `TaskState.pm:1861`, and 882/885 are POD. Per `docs/conventions/cross-doc-references.md`, fix it to a symbol reference while the surrounding lines are being edited rather than re-pinning a line number.
- `docs/conventions/hash-updates.md` is met and correctly scoped: the plan claims a same-commit refresh for recorded files, and the two exec `SKILL.md` files are not recorded, so no obligation is being quietly widened or dropped there.

```cwf-review
state: findings
summary: the skill document that the change is meant to hand over to the new helper is only partly in the edit list — the retired failure-branch wording and the old directory-name grammar survive in six other passages of the same file, one of them the live instruction telling the author what name to record; the name grammar also gains a second home in a library while the matching pattern stays private to a script; and the new must-be-tracked check adds a git call to a module that today has none, with no stated invocation route
```