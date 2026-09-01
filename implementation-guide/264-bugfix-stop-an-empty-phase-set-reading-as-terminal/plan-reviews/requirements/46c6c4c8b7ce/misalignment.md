<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 264
     Plan revision: 46c6c4c8b7cec5b904a2c5906e1d3237b00370eb   Run key: 46c6c4c8b7ce
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- F1 the inventory is eleven, not eight: applied, and verified independently before applying. The author's original search keyed on `expected_files`/`template_phase_entries` and structurally could not see a consumer calling the version backend directly. FR3 now carries the full table; FR5, NFR3, AC2 and the decomposition check are restated against eleven.
- F1a FR6 collides with TemplateRefs' deliberate die: applied — FR6 is scoped to the eleven phase-set consumers and names TemplateRefs as an argued exception whose fail-closed behaviour is stronger than a blocked return.
- F2 central-template-pool.md's leak entry becomes false: applied as FR8's acceptance and AC9. The reviewer's own applicability caveat is accepted and the finding taken anyway: the entry names the exact code under change and records a rationale this task destroys. The file is hash-recorded — confirmed against script-hashes.json — and is added to the Constraints list.
## What I checked

I read the plan, the 18-entry alignment set (`sources: 18 entries: 18 dropped: 0 skipped: 0 defects: 0 filtered: 0` — no degradation to declare), and then went to the code to verify the plan's central empirical claim: that there are exactly eight consumers of the derived phase set, seven of which already discriminate correctly.

Entries whose `applies-when` I judged met, and the result:

- `.cwf/docs/conventions/standing-requirements.md` — met. The four R1–R4 blocks are verbatim against the convention file; no drift.
- `.cwf/docs/conventions/hash-updates.md` — met. Constraints names the seven hash-recorded files and the same-commit refresh rule correctly.
- `docs/conventions/perl.md` — met. Constraints states core-modules-only and `use utf8;`.
- `.cwf/docs/abstractions/central-template-pool.md` — see F2 below.
- `docs/conventions/cross-doc-references.md`, `design-alignment.md`, `git-path-output.md`, `commit-messages.md`, `shell-hygiene.md`, `tmp-paths.md`, `worktree-process.md`, `subagent-tool-selection.md`, `session-hygiene.md`, the three remaining abstractions and `task-nesting.md` — conditions not met by a requirements plan of this shape; not checked further.

Positive on reuse: NFR2 explicitly adopts the "one predicate, several deliberately different dispositions" shape Task 263 established with `duplicate_phase_letters` rather than inventing a second shape, and FR1 routes everything through the existing `CWF::TaskState::expected_files` seam instead of a new one. That is the right existing abstraction.

## Findings

**F1 — The consumer inventory is wrong: there are at least eleven, not eight. FR3, FR5 and NFR3 are all built on the count.**

The plan's eight are all consumers of `CWF::TaskState::expected_files`, and I verified every cited line number is accurate. But three further **production** consumers derive the phase set by calling the version backend directly, bypassing `expected_files` entirely:

- `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/status-aggregator-v2.1:94` — `list_v21()`. An empty set yields no files, so the unknown-status warning loop guarded at `:119` (`if ($files && @$files)`) is skipped in silence. Exactly the "arrives at a disposition by accident of iterating zero elements" shape the Goal names.
- `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/context-inheritance-v2.1:183` — an empty set emits a structural map with no entries, so the child is told its parent has no content rather than that the parent could not be read.
- `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/TemplateRefs.pm:110-111` — `_known_names()`, an enforcement gate.

This is not a nitpick about arithmetic. FR5 is worded as "a **ninth** consumer must not be able to obtain the set and ignore the undeterminable case" — the ninth, tenth and eleventh already exist and are unaddressed, so FR5's stated hazard has already materialised. NFR3's "eight sites consume it. The count of hand-rolled emptiness guards in the tree goes to zero" is unachievable as scoped. And AC2's "all eight sites obtain the set through one contract" would pass while three sites still do not.

What to do: extend FR3's inventory to the three sites, or record an explicit, reasoned scope exclusion for them in the plan (they are v2.1-only paths, which may be a defensible line) — but not leave them uncounted, because FR5 and AC4 are the requirements whose whole job is to stop precisely this omission recurring.

**F1a — FR6 collides with an existing deliberate `die` at one of the uncounted sites.** `TemplateRefs.pm:121-127` already discriminates fail-closed and **dies** on an under-populated set, with a stated rationale ("refusing to run (would pass everything)"). FR6 says "No condition in FR1 causes a `die`, an `exit`, or an abort in **any consumer**", and Constraints records non-fatality as "fixed, not open … so design does not rediscover `die` as an option". If TemplateRefs comes in scope, FR6 as written would require weakening an existing, argued fail-closed control — which cuts against NFR4. Resolve this at requirements time rather than letting design discover the contradiction: either bound FR6 to the eight `expected_files` consumers explicitly, or state that an enforcement gate is a permitted exception.

**F2 — The plan falsifies a recorded abstraction and carries no requirement to update it.**

`.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks" (lines 66-70) records as a live design constraint: the enumerator "only *warns*: it must still return the full set, because an empty phase set reads as 'terminal' to `CWF::SubtaskGate` and would open the gate it is meant to hold." FR2 removes that reason, so this text becomes false the moment the fix lands. The same file at lines 74-77 names `status-aggregator-v2.1` by name as an affected phase-set consumer, and lines 24-27 name "status, enumeration, the subtask gate, the checkpoint anchor" as the consumers going through the reader — which is the independent corroboration for F1.

Applicability caveat, stated plainly: this entry's `applies-when` is "a change adds, removes or edits a workflow-file template, or alters which files a task type receives", and this task does neither literally. I raise it because the entry's body names the exact code under change and records a rationale this task destroys — a stale abstraction record is the misalignment my lens exists to catch. Add a requirement (or an AC alongside AC2) to update `central-template-pool.md`'s leak entry; note it is hash-recorded, so `hash-updates.md` applies to that edit too and the Constraints list of hash-recorded files should grow to include it.

Neither finding touches the owner's goal or the OD-6 exclusion; both are inventory/consistency corrections within the stated scope.

```cwf-review
state: findings
summary: the plan's "eight consumers" count misses three live phase-set consumers that bypass the expected_files seam, so the requirement forbidding a future silent omission does not cover omissions that already exist; one of them holds a deliberate fail-closed die that the non-fatality requirement would contradict
```