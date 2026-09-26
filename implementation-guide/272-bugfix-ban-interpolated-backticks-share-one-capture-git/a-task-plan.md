# Ban interpolated backticks, share one capture_git - Plan
**Task**: 272 (bugfix)

## Task Reference
- **Task ID**: internal-272
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/272-ban-interpolated-backticks-share-one-capture-git
- **Baseline Commit**: 4de80891672dca14d5e1108f276f998900a64c5e
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Ban interpolated backticks, share one capture_git

**Why (intent):** Three git invocations in the scan roots build a shell command
string by interpolating a variable into backticks. Two single-quote the value,
which is not escaping — a value containing `'` breaks out — and one does not quote
it at all. That is the same defect class Task 271 fixed for `glob`: a value that
carries whitespace or a metacharacter is re-parsed by a shell that was never meant
to see it. Separately, the correct list-form idiom has been copy-forked at least
five times and the copies have diverged in their status decoding, so one of them
already misreads a signalled child as success — a divergence recorded in a comment
rather than fixed.

**Explicit request:** From the conversation that produced this task, the user chose
the scope "Rule + sites + shared capture_git", described as: "All of the above plus
hoisting one `capture_git` into `CWF::Common` (WIFEXITED decode, optional chdir/env
scrub) and migrating the five diverged forks", where "the above" is "Add the
backtick/qx interpolation row to `PerlConventions.pm`, and fix the three
interpolating sites (`Versioning.pm:278`, `task-workflow.d/delete:167`,
`TaskPath.pm:933`) in list form so the rule ships with `exempt => sub { 0 }` and no
grandfather entries."

The user also set two **exclusions**, which are decisions and are restated here in
full rather than cited:

- **A git pre-commit hook is NOT in this task.** The user's words: "if it persists
  then we make it a gate in a proper git pre-commit hook that can run locally".
  Blocking at commit time is a later task, conditional on the detector proving
  insufficient.
- **GitHub Actions is NOT in this task, and is deferred without a date.** The
  user's words: "we'll postpone GH actions for later as GH actions has had multiple
  issues in the last several months, it's a constant and ongoing problem with GH".

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] No git invocation under the scanned Perl roots passes a variable's value
      through a shell — a branch name, tag or ref containing whitespace, a quote or
      a metacharacter reaches git as one argument, unchanged.
- [ ] A newly written command capture that interpolates a value is reported by the
      project's own validation run, and the report names the file and the fix; no
      pre-existing site needs an exemption entry for that report to be clean.
- [ ] A git child that dies on a signal is distinguishable by its caller from one
      that exited zero. (Today at least one helper cannot tell them apart.)
- [ ] The helpers that each carried their own copy of the capture idiom obtain it
      from one place, and each caller's observable behaviour — including which
      failures are fatal — is unchanged.
- [ ] The project's full verification passes: `prove -r t/` green and
      `cwf-manage validate` reporting OK, with recorded hashes updated in the same
      change as the files they cover.

## Original Estimate
**Effort**: 1 day
**Complexity**: Medium
**Dependencies**: None external. Builds on the Task 271 precedent for both the
defect class and the detector shape.

## Major Milestones
1. **One capture, with the strongest semantics**: a single git-capture entry point
   whose status decoding does not lose a signalled child, available to the helpers
   that need it.
2. **Call sites converted**: the three interpolating invocations no longer construct
   a shell command, and the forked copies are retired in favour of the shared one.
3. **The defect cannot return silently**: the project's validation reports a new
   interpolating capture, with no site grandfathered.
4. **Gate green**: tests and validation pass, hashes and permissions consistent.

## Risk Assessment
### High Priority Risks
- **Retiring a fork changes a caller's failure semantics.** The copies are not
  interchangeable: one aborts the program on a non-zero git exit while others treat
  the same condition as "carry on with a degraded answer", and at least one caller
  reasons explicitly about which. Absorbing them into one function could silently
  convert a hard failure in a security-facing helper into a soft one.
  - **Mitigation**: Treat fatality as the caller's decision, never a default of the
    shared function; enumerate each existing call site's current behaviour before
    changing it, and cover the fatal-path callers with tests that assert the abort
    still happens.
- **The detector fires on prose rather than code.** The scan roots include files
  whose warning and guidance strings contain command examples in backticks, and the
  enforcing file is itself inside the roots. A pattern matched loosely over a line
  will report message text, and the rule can be written so that its own fix message
  violates it.
  - **Mitigation**: Run the candidate pattern across the whole scan roots and read
    every hit before landing; require the match to be code-shaped rather than
    anywhere-on-the-line; keep the rule's own messages free of a matching form.

### Medium Priority Risks
- **Environment handling becomes a behaviour change.** If the shared function
  scrubs git environment variables for everyone, callers that never did so acquire
  new behaviour as a side effect of a refactor.
  - **Mitigation**: Any environment or working-directory handling is opt-in per
    call, defaulting to what that caller does today.
- **Some sites cannot reach the shared code.** Several backtick users run before
  library resolution is possible and do not load the common library at all.
  - **Mitigation**: Leave those on their current form; they take no interpolated
    value today, and the criterion is the absence of interpolation, not the absence
    of backticks.
- **Integrity manifest drift.** Editing files under the tracked tree without
  updating their recorded hashes in the same change leaves the gate red.
  - **Mitigation**: Update recorded hashes in-diff, per the standing convention;
    never absorb drift at a later phase.

## Dependencies
- No external or team dependencies; single-maintainer, single-branch work.
- Depends on the existing validation entry point continuing to be the place the
  project's Perl source rules run from.

## Constraints
- Perl core modules only; POSIX targets; no non-core `use`.
- The detector's reach is bounded by the existing scan roots — Perl under
  `.cwf/scripts` and `.cwf/lib/CWF`. Shell scripts are **out of scope for this
  task**, deliberately: the same injection class exists there and is not addressed
  here, and this exclusion must not be read as a claim that shell is covered.
- Recorded permissions are a ceiling; edited scripts return to their recorded mode.
- Blocking a commit is out of scope (see the exclusions under **Goal**).

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Where does the shared capture live, and does every current fork's caller have a
  supported path to it — including the ones that run before library resolution?
- What is its contract for a caller that today aborts on a non-zero exit: does the
  shared function offer a fatal mode, or does fatality stay entirely at the caller?
- How is a failed fork, a failed exec, and a signalled child each reported to a
  caller, given that existing callers disagree about the encoding?
- Should working-directory and environment handling be part of the shared contract
  at all, or supplied by the two callers that need them?
- What is the detector's matching scope — anywhere on a line, or anchored to a
  statement — and how does that choice interact with the message strings already
  present in the scan roots?
- Does the detector cover the non-backtick spelling of the same operator, including
  the delimiter form that does not interpolate?
- Does the detector need to say anything about a site that legitimately interpolates
  a value it has itself validated, or is the ban unconditional?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — **No.**
      Single day of work.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — **No.**
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — **Triggered.**
      Three concerns: a shared capture contract, the call-site migration, and a new
      source rule.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — **No.**
      The risky part (fatal-path semantics) is narrow and testable in place.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition — **No.**
      The detector cannot land clean until the three interpolating sites are fixed,
      and fixing them in list form is exactly what the shared capture provides. Split
      apart, the same eight files would be edited twice and the detector would need
      exemption entries that a later task removes again.

**Outcome**: 1 of 5 signals triggered. No decomposition. The three concerns share
one seam and one set of files; separating them would add coordination and a
temporary exemption list without reducing risk.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. One `CWF::Common::capture_git` with signal-aware status
decoding; the three interpolating sites converted; six of seven copies retired
(`cwf-detect-merges` kept by recorded exception); `PerlConventions` ROW 7 reports a new
interpolating git capture with **no** grandfathered site. `prove -r t/` green (106 files,
1971 tests); `cwf-manage validate` OK, hashes updated in-diff.

Two amendments widened the plan: the name `git_capture` was retired outright rather than
aliased, and TC-31 was added to hold that retirement. No estimate was recorded here, so
variance is measured as rework rather than days — see `j-retrospective.md`.

## Lessons Learned
The plan's success criteria were outcome-shaped and held up: each one was decidable against
the finished code without reference to a mechanism. The one gap was that no criterion
covered the *record* of the work — the task passed all five while both exec phases read as
having produced no review evidence at all. See `j-retrospective.md` § "Process failure —
what NOT to do".
