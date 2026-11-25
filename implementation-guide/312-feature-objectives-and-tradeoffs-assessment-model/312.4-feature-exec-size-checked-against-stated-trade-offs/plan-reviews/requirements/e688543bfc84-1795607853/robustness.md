<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 312.4
     Window start: e688543bfc847388c21b5e7135836bc15fd78841   Run key: e688543bfc84-1795607853
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — FR1 ends at the f- end tree just before the closing commit, counts what the cap counts (cap and review exclusions out) and excludes f-'s own file; AC1 uses the cap count's basis (Correct)
- robustness-2: applied — FR1 uses f-'s recorded anchor only, no fallback and no credit narrowing; anything else is `no comparison` (Correct)
- robustness-3: applied — FR1 makes measuring read-only (no round, marker, ref) and numbered at any size; AC1 adds an over-cap fixture checking the round count (Correct)
- robustness-4: applied — one behaviour: a measurement failure is `no comparison: measurement failed: <cause>`, exit 0; NFR5 and AC2/AC3 cover it (Correct)
- robustness-5: applied — FR2 covers duplicate lines and the placeholder as `no comparison`, and bounds the copied reason (Correct)
- robustness-6: applied — the owner kind is narrowed to review waivers, which the status walk prints as `WAIVED` lines (Useful)

## Robustness review: 312.4 b-requirements-plan.md

What I checked: the plan, `implementation-planning.md` "Trade-offs and size", the d- template's `**Expected size**` slot, and how `security-review-changeset` resolves its anchor, builds its end tree, counts production lines and exits. The changeset window holds only sibling tasks' (312.1–312.3) already-reviewed work, and none of it bears on this plan's robustness. The three outcomes are well specified. The 1.5 boundary is tested on both sides, expected=0 is covered, and AC3's never-refuse rule is clear. The gaps all come from how FR1 reuses the helper's count: what it measures, from which anchor, and what running the helper has as side effects.

## Findings

1. **The measurement window's end and exclusions are underspecified, and AC1's test oracle disagrees with the helper.**
   FR1 ends the window at "the commit that closes f-". But the record is written into f-'s own phase file, which goes into that same commit. So the number has to be measured before the commit exists. The helper measures the end tree (working tree plus untracked files). It never counts the `--phase-stem` file, and it resets review-excluded paths to the anchor. AC1's oracle is "numstat less the cap-excluded paths", which leaves out both of those. A test written to AC1 will either fail or pin a second counting basis, which contradicts NFR3.
   Fix: state that the end is the f- end tree at close, and that the f- phase file and review-excluded paths are not counted. Phrase AC1's oracle as "equals the helper's production count over the whole-phase window" plus the two-round check.
   Grade: Correct, important

2. **The helper's anchor fallbacks contradict NFR5 and would inflate the number.**
   `security-review-changeset` treats an unusable recorded anchor as a fallback, not an error. It falls back to a wider window (Baseline Commit, then merge-base with trunk) and only notes this in-band. A size measured over that window is too large and gives a spurious `over`. NFR5 says a bad anchor gives "an error, never a number", and NFR3 says the helper's count is reused. As written, both cannot hold. Step 0 (credited previous-round end) also narrows the window to the last round by default, which is the failure AC1 guards against.
   Fix: require the measurement to use f-'s recorded Review Anchor only, with no credit narrowing and no fallback. Any other anchor step should give `no comparison: <reason>` or an error, never a number. Add an AC for a fixture with a stale or missing anchor.
   Grade: Correct, important

3. **The size measurement could disturb review state, and past the cap it gets no number.**
   A normal run of the helper writes a run marker and a `refs/cwf/<task>/<run-key>` ref, and may own a review round. Above `max-lines` it exits 2. The Constraints say review rounds are unchanged, but no requirement says the measurement writes no round or marker state. Nothing says what happens when the count is over the cap, and large changes are exactly when `over` matters. An extra phantom round would count against the round limit.
   Fix: add an NFR that the measurement writes no round, marker or ref state, and still returns a number above the cap. Add an AC that runs it on a fixture over the cap and checks the round count before and after.
   Grade: Correct, important

4. **NFR5 has no acceptance criterion and conflicts with AC3.**
   NFR5 says a git failure gives "an error". AC3 says no outcome refuses closure or exits non-zero. It is unclear whether a measurement error blocks f- from closing or is recorded as `no comparison: measurement failed: <cause>`. No AC covers NFR5 either way.
   Fix: choose one behaviour, state it, and add an AC with a fixture for a bad anchor or a repo with no commits.
   Grade: Correct, minor

5. **Parsing d-'s value has edge cases FR2 does not cover.**
   FR2 does not say what happens when d- has two `**Expected size**` lines, or still holds the unfilled template placeholder (it should map to `no comparison`, but say so). The `unknown: <reason>` text is copied verbatim into the f- record. A long reason, or one containing markup, breaks NFR2's four-line limit or puts unvalidated text into a phase file.
   Fix: say that the first or only match counts and a duplicate gives `no comparison`. Cap the copied reason at one line of bounded length, and add both cases to AC2.
   Grade: Correct, minor

6. **FR3's "owner decision against the model" has no record anyone can look up.**
   AC4 makes "none" an answer checked against named sources. For owner decisions the source is only "the phase files", and nothing marks such a decision there. A j- author therefore cannot actually confirm "none" for that kind, and it will be dropped silently.
   Fix: name the marker or section that records an owner decision against the model, or narrow AC4's check to the two kinds that can be looked up and say so.
   Grade: Useful, minor

```cwf-review
state: findings
findings: 6
summary: whole-phase size measure inherits the review helper's widening anchor fallbacks, end-tree exclusions, round side effects and over-cap exit, so the number can be inflated or missing
```