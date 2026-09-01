<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 264
     Plan revision: 734c810c8ec5a6d36d9044c22c5c1a947bddcf9e   Run key: 734c810c8ec5
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- F1 the belt rule is in the wrong validator and has no documented home: applied in full. Moved from `Validate::PerlConventions` to `Validate::Consistency` — the reviewer is right that a usage rule for one module's contract is a cross-file consistency check, and that leaving it in a module scoped to `perl.md` would make that module's stated scope false. The rule is documented in `central-template-pool.md`, which FR8 already opens for other reasons, so it costs no new file.
- F2 the rename audit re-derives `design-alignment.md` §3 instead of invoking it: applied — D2 now names the procedure. The three missed references were verified before applying. Two of them (`central-template-pool.md:74`, `template-copier-v2.1:536`) survive into the final design and are named in Constraints and Validation. The third, `t/lib/CWFTest/Fixtures.pm:46`, was overtaken by the improvements finding: the backends keep their old names, so the fixture is untouched. It is still recorded in the design as a non-event, because under the earlier draft it was a hazard — a fixture tolerating `determined => 0` would have made every dependent gate test pass without a task tree.
- The reviewer's own applicability caveat on F2 (§1's artefact table lists skills and helpers, not module functions) is accepted and the finding taken anyway: §3 is the reusable procedure, and it caught references the design had not.
Predecessor check: the prior report's marker names `Reviewer: misalignment  Plan type: requirements  Task: 264` — my lens. Its F1/F1a/F2 were all applied in this design (eleven consumers, FR6 exception for `TemplateRefs`, `central-template-pool.md` in Constraints); I am not re-raising them.

Alignment set: 18 entries, `dropped: 0  defects: 0` — no degradation to declare. Conditions I judged met and checked: `hash-updates.md` (eleven recorded files, same-commit refresh — I verified the count: `SubtaskGate.pm`, `TaskState.pm`, `PerlConventions.pm`, `V20.pm`, `V21.pm`, `TemplateRefs.pm`, `central-template-pool.md`, `context-inheritance-v2.1`, `cwf-checkpoint-commit`, `status-aggregator-v2.1`, `security-review-changeset` are all in `script-hashes.json` — eleven, correct); `docs/conventions/perl.md`; `docs/conventions/design-alignment.md` (D2 is a rename plus a new validator rule); `central-template-pool.md`; `cross-doc-references.md`; `standing-requirements.md`. Others' `applies-when` not met by a design plan of this shape.

Positives on reuse: D4's refusal of a settable `$TEMPLATES_DIR` respects the rationale already recorded at `V21.pm:60-62` rather than overriding it; D2's belt rides the already-registered walker at `.cwf/scripts/cwf-manage:641` instead of adding a gate; D1 reuses Task 263's one-predicate/several-dispositions shape.

## Findings

**F1 — D2's belt rule is put in the wrong validator and has no canonical documented home.**

`CWF::Validate::PerlConventions` declares its own scope in its header: it "asserts the conventions in `docs/conventions/perl.md`" and `git-path-output.md`, and its three rules (source pragma, shebang, git `-z`) are all universal Perl/house rules applying to every file in the scan roots. "A file calling `phase_set` must also mention `determined`" is not a Perl convention — it is a usage rule for one CWF module's contract, i.e. a cross-file consistency check, which is what `CWF::Validate::Consistency` exists for (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Consistency.pm:3` — "Cross-file consistency checks"). Putting it in `PerlConventions` makes that module's stated scope false and leaves a future reader unable to predict from the module name what it enforces.

Second half of the same finding: `docs/conventions/design-alignment.md` §1 requires every named artefact to have one canonical location, and `PerlConventions`' documented rule source is a convention file. As designed, this rule exists only as code — nothing in `perl.md` or elsewhere states it, so `cwf-manage validate` would emit a violation whose stated rule the repo does not document.

What to do in `c-design-plan.md` §D2: either (a) move the belt to `CWF::Validate::Consistency` and name the convention/abstraction file that states the rule (`central-template-pool.md` is already being edited under FR8 and is the natural home for "consumers branch on `determined`"), or (b) drop the belt — its own text concedes it is defeatable by an alias or indirect call, and D2's deletion is the guard that actually holds. Do not leave it as an undocumented rule inside a module scoped to Perl conventions.

**F2 — D2's rename audit is stated as an ad-hoc checkbox, and misses at least three references.**

`docs/conventions/design-alignment.md` §3 is the repo's existing rename procedure (`git ls-files | grep -v ^implementation-guide/ | xargs grep -l '<old-name>'`, plus the hash refresh in the same commit, plus the output-level smoke test). The plan's Validation line "D2's rename leaves no reference to the old accessor names anywhere in the tree" reinvents the intent without invoking the procedure, and the design's inventory is one-short in three places I verified:

- `/home/matt/repo/coding-with-files/t/lib/CWFTest/Fixtures.pm:46` calls `CWF::WorkflowFiles::V21::get_workflow_files($type)` fully-qualified. D2's rationale says "the three sites that call the version backend fully-qualified"; this is a fourth, and being in the test harness it breaks every test that builds a fixture, not just the ones exercising the backend.
- `/home/matt/repo/coding-with-files/.cwf/docs/abstractions/central-template-pool.md:74` names `CWF::TaskState::expected_files` in a *second* bullet ("A refusal is transient…"). FR8/Constraints commit only to rewriting the leak entry at `:66-70`; `:74` goes stale from the rename alone and is in the same hash-recorded file.
- `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/template-copier-v2.1:536` mentions `expected_files` in a comment; harmless to run, but it is a hash-recorded file and a stale name in the one script whose behaviour the abstraction ties to the accessor.

What to do: replace the Validation checkbox with a reference to `docs/conventions/design-alignment.md` §3 as the audit to run, and extend the D2/Constraints inventory to name `t/lib/CWFTest/Fixtures.pm`, the second `central-template-pool.md` bullet, and the `template-copier-v2.1` comment. (Caveat stated plainly, as with F2 last phase: §1's artefact table lists skills, helpers, templates, rules and agents, not module functions, so the `applies-when` is met by analogy rather than literally — but §3 is the reusable procedure this design is otherwise re-deriving, and it caught references the design did not.)

```cwf-review
state: findings
summary: D2 places a CWF module-contract usage rule inside CWF::Validate::PerlConventions, whose documented scope is universal Perl conventions and whose rules all trace to a convention file, leaving the new rule undocumented and the module's stated scope false; and the rename's reference audit re-derives design-alignment.md §3 rather than invoking it, missing a fourth fully-qualified backend caller in the test fixtures, a second stale mention in the hash-recorded abstraction, and a comment in template-copier-v2.1
```