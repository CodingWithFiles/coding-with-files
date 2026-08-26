<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 255
     Plan revision: 902a61f829823a03cfb498d77a58faa9f18f3f7b   Run key: 902a61f82982
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- F1 hash count: applied — five files, verified against the manifest.
- F2 CWF::Common roster authority: rationale recorded rather than moved — the roster is a lowercase agent-name allowlist for path validation, a different domain from canonical lens headings. NOTE: this finding also surfaced that the backlog entry carries a 'Candidate fixes (owner's call)' section that was not read when the design was written; that fork is being put to the owner.
- F3 D6 lands in only one of plan-review.md's two authorities: applied — Step 4 adds the section-block bullet.
- minor TaskState.pm:401 second five-lens claim: applied. // vs ||: applied. D1 change-size rationale stale: accepted.

## Misalignment review — implementation plan, task 255

Alignment set: 17 entries, `dropped 0 / defects 0` — no degradation. Checked where `applies-when` held: `hash-updates.md` (met → F1), `perl.md` (met — `Carp` is core, `use utf8;` already present at `.cwf/lib/CWF/TaskState.pm:5`), `cross-doc-references.md` (met — the D4 pointer uses the backticked-path-plus-identifier form, correct), `glossary.md` (unconditional — in the changeset, but see F1), `wf-phase.md` (met — keying on the validated `a`–`j` letter matches the abstraction and the idiom at `.cwf/scripts/command-helpers/cwf-checkpoint-commit`). `design-alignment.md` not triggered: a file lexical is not a named artefact. Remaining twelve entries not triggered.

Predecessor check: the prior design-phase misalignment report (`.../plan-reviews/design/20c5045173e1/misalignment.md`) is marked for my lens. Its F1 (record-side fix), F2 (glossary + POD in changeset) and F3 (reference form) are all carried into this plan. Not re-raised.

Dead-code plan-time heuristics: no config knob without an operator, no extension point without a consumer. `%PHASE_LENS_OVERRIDE` has one callsite but is a constant beside an existing constant, not a new abstraction — no flag. F2 below is the "parallel implementation" heuristic, not the single-callsite one.

Three findings.

### F1 — the hash-update count is wrong: five registered files are edited, not three

`.cwf/docs/conventions/hash-updates.md` (alignment set entry; `applies-when` met). "Files to Modify" says *"new digests for the three registered files edited above"* and Step 5 repeats *"sha256sum each of the three registered edited files"*. The plan edits **five** files that carry entries in `.cwf/security/script-hashes.json`:

| plan line | `script-hashes.json` |
|---|---|
| `.cwf/lib/CWF/TaskState.pm` | line 218 |
| `.cwf/docs/skills/plan-review.md` | line 82 |
| `.cwf/docs/skills/security-review.md` | line 77 |
| `.cwf/docs/glossary.md` | line 157 (`alignment-glossary`) |
| `.cwf/scripts/command-helpers/cwf-checkpoint-commit` | line 375 |

The glossary and `cwf-checkpoint-commit` are both missed. The glossary omission is inherited from the design's Constraints, which also said three and predates D7 adding the glossary to the changeset; `cwf-checkpoint-commit` was never counted at all even though it is a Primary Change. Under-counting here does not fail silently — it ships a persistent `cwf-manage validate` sha256 violation — but the plan's own Step 5 "validate clean" gate is what would catch it, and a plan that budgets three will read the two extras as unexpected drift. Fix: state five in both places. `cwf-checkpoint-commit` also carries a `permissions` key, so it is the file Step 5's mode-restore bullet most concerns.

### F2 — a third copy of the reviewer roster, in a repo where `CWF::Common` declares itself its authority

`.cwf/lib/CWF/Common.pm:295-307` owns `@CHANGESET_REVIEWERS` and says so explicitly: *"The roster is the authority ... when they were separate copies, widening one silently left the others behind."* `TaskState.pm`'s `@REVIEW_LENSES` is already the second copy in a different name form (`Best-Practice` vs `best-practice`); this plan adds a third list of the same names beside it. The backlog entry that spawned this task (`BACKLOG.md:6750`) named the alternative directly — *"A phase→reviewer map in `CWF::Common`, next to the roster it already owns, consumed by both `review_complete` and the skills ... collapses the two hardcoded copies into one source. The straightforward fix."*

Neither `c-design-plan.md` D1 nor this plan mentions `CWF::Common` or that backlog proposal at all. The divergence may well be right — the two name forms differ, so reuse needs a casing bridge, and this is a bugfix with a `%PHASE_LENS_OVERRIDE` of one entry — but as written the placement reads as unconsidered rather than chosen. Action: either add the phase map beside the roster in `CWF::Common`, or add one line to "Files to Modify" recording why `TaskState.pm` keeps it (name form, single consumer) so the next widening does not re-derive the question. This is the only place the plan diverges from a stated in-repo authority without saying so.

### F3 — the D6 instruction lands in only one of `plan-review.md`'s two authorities

Step 4 puts the always-record instruction at `.cwf/docs/skills/plan-review.md` § "Pre-MAP resolvers", the two skip branches (`:26-27`). But that file's § "The section block in the plan file" is the spec for *what to write*, and its state list at `:478-481` is phrased entirely around launched reviewers — *"A launched reviewer with no disposition at all is `error`, never `no findings`"*. After D6 the block gains a `### Best-Practice Review` for a reviewer that was **not** launched, which that bullet does not cover and an editor reading it would delete as spurious. The exec skills have no equivalent second authority, which is why mirroring their Prep-branch placement alone is not sufficient here. Add the counterpart bullet to § "The section block in the plan file". Related and worth checking while there: `:382` tells the caller `--expect` names *"exactly the reviewers you launched — four, or five when step 0a matched"*; that stays correct under D6 (the section is recorded without a report), but confirm the sentence still reads unambiguously once a five-section block can accompany a four-name `--expect`.

### Minor, non-blocking

- `.cwf/lib/CWF/TaskState.pm:401` also asserts *"every one of the five review lenses"*. Step 4 names only the `=head2` line and the `:412` paragraph. Step 4's closing grep should catch it; naming it avoids relying on that.
- The "After" code block uses `$PHASE_LENS_OVERRIDE{$phase_letter} || \@REVIEW_LENSES`; Step 3 and design D1 both say `//`. Behaviourally identical here (arrayrefs are truthy), but pick one.
- Design D1's change-size rationale — *"would force every existing `review_complete` call site in `t/checkpoint-anchor.t` to change"* — is void under D2, since the required third argument changes all 19 call sites regardless. This plan correctly says so; no action for implementation, but D1's stated justification is now stale if anyone reads back to it.

```cwf-review
state: findings
summary: hash-update budget says three registered files but five are edited (glossary.md and cwf-checkpoint-commit are both hash-registered and both missed); a third copy of the reviewer roster is added in TaskState without addressing CWF::Common's declared roster authority or the backlog's proposed placement; the D6 always-record instruction lands only in plan-review.md's Pre-MAP branch, leaving the section-block spec still phrased around launched reviewers only.
```