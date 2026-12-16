<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 325
     Window start: 0f73ea49ff5187f6d96e30047a6b5dd18ebfa6f7   Run key: 0f73ea49ff51-1797421166
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; the post-seal exception is the existing review-record mask, not a second rule (Correct)
- misalignment-2: applied — minor; `versioning.last_released` named; the check reads it through `CWF::Versioning` (Simple)

## Misalignment review: Task 325 b-requirements-plan.md (requirements), round 2

**What I checked:** the plan; the alignment set (18 entries, `defects: 1`: the `central-template-pool` applies-when is truncated, which doesn't matter here because the plan doesn't touch templates or phase sets); and the changeset. Apart from round output, the changeset holds only this plan file, so the FR4 code rubric had nothing to apply to. I also read the glossary `seal` entry, `checkpoint-commit.md` § "The closure gate", `security-review.md` § "The window", `%PHASE_LENS_OVERRIDE` and `review_record_masked` in `.cwf/lib/CWF/TaskState.pm`, and `cwf-version-bump`.

**Prior round:** the marker names misalignment. All three findings are applied in the current file:
- The Terms paragraph now defines work under review and the squash set using the glossary's exec-chain wording, and adds a separate j- bookkeeping set. The f-/g- set is unchanged, so FR6 holds.
- FR7 names the glossary entries and both skill docs.
- FR2 and FR4 use "the exec chain's tip" and the flag/owner routes.

**What already aligns:**
- FR1 fits the existing per-phase lens table (`%PHASE_LENS_OVERRIDE`).
- FR4's `capture-absent`, round limit and owner routes are existing terms.
- NFR4 relies on the existing privacy step.
- The Standing Requirements block is verbatim.

**Inputs:** three plan-source histories were refused (path shape), so I read those sources directly. The phases.md history wasn't needed. The `cwf-project.json` history confirms the version bump arrives with each task's squash.

## Findings

1. **FR5's post-seal exception duplicates an existing mask, and only partly**
   FR5 allows exactly one change after j-'s seal: "j-'s own Status line". The closure gate already has one shared definition of the phase-file lines a post-seal change may touch: `review_record_masked` in `.cwf/lib/CWF/TaskState.pm` (about lines 2252–2300, with the v2.2 strict `**Next Action**:` form at about line 2356). It removes the Status line, the strict-form Next Action line and the review-record lines; its POD calls it "the one mask and the one hash". A separate one-line exception would be a second, narrower rule next to it. If closing j- also rewrites Next Action, or j- writes record lines after its round, FR5 as written would refuse its own close.
   **Fix:** write FR5's exception as "j-'s phase file under the existing review-record mask (`review_record_masked`)". Extend FR5's acceptance to include setting j- Finished through the normal close path, with whatever lines that path writes.
   Grade: Correct, minor

2. **FR3's "version field" isn't named, and an existing module owns it**
   FR3 and the Terms paragraph say "the version field of `implementation-guide/cwf-project.json`". The field is `versioning.last_released`. `cwf-version-bump` writes it through `CWF::Versioning` (`read_config`, `next_version`, `bump_to`), and only when `phase_config.retrospective.bump_version` is true. Left unnamed, "version field alone" invites a new JSON key comparison that duplicates what `CWF::Versioning` already knows.
   **Fix:** name `versioning.last_released` in the Terms paragraph, and require the "version field alone" check to use `CWF::Versioning`'s reading of the config rather than a new parser. Add `bump_version: false` (the file doesn't change) to FR2's empty-window acceptance case.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: the after-seal exception allows only the Status line, while the closure gate already has a shared mask that also covers Next Action and review-record lines; and the version-field check should name versioning.last_released and reuse the existing versioning module
```