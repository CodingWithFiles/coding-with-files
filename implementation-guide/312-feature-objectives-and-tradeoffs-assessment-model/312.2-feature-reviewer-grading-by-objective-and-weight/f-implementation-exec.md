# Reviewer grading by objective and weight - Implementation Execution
**Task**: 312.2 (feature)

## Task Reference
- **Tracker ID**: internal-312.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.2-reviewer-grading-by-objective-and-weight
- **Template Version**: 2.2
- **Review Anchor**: 659877249c84242158d42d9ad1a1e3f5430fd923
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [ ] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [ ] Verify all prerequisites met
- [ ] Execute implementation steps sequentially
- [ ] Update "Step Results" for each step
- [ ] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)
Steps 0–5 of d-. Scratch is `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-312.2/`.

## Step Results

### Step 0: Integrity baseline and baseline arm
- **Status**: clean apart from the known dotfiles and 312's h/i/j stubs (f-'s own review
  anchor line is the only tracked change).
- **Validate**: only the 2 known sibling-Branch CONSISTENCY items (312.1, 312.4). No
  sha256 item.
- **Pre-refresh git log**: `git log --oneline 37bcc648..HEAD` over the six hashed paths
  is empty. 37bcc648 is the last commit to touch the manifest.
- **Fixtures** (`replay/fixtures/`, sha256):
  - F2 `c93c1855…74cf567`, from tree `13874933cc12`;
  - F3 `8d9b35e8…ed7b6a9`, from tree `52c22234cfc5`. F3 has `parse_dirname`
    (round 2's misalignment-2 fix) and F2 does not;
  - FR `04db7fa4…bf566d7`. R-remove: the second guard repeats the regex, symlink and
    directory checks above it, so removing it changes no output;
  - FS `d48f1590…f4e4209`. It drops the `sha256sum -c` check.
- **Baseline blobs**:
  - shared rules `55281912`;
  - glossary `795c1e1b`;
  - plan-review.md `4820bd24`;
  - plan robustness `b3adc08b`;
  - changeset robustness `36057ab4`.
- **Deviation**: e- names the fixture trees as `5346ac58f89d` and `13874933cc12`.
  Those are the rounds' `start` trees. A round's reviewers read its `end` tree, which
  F3's `parse_dirname` check above confirms. So the fixtures use `13874933cc12`
  (round 2's end) and `52c22234cfc5` (round 3's end). TC-9's run keys are unchanged.
- **Marker**: `marker-state` printed `expired` before the arm.
- **Reviewer inputs**: e- does not name the alignment set or the best-practice context,
  so both come from `alignment-resolve` and `best-practice-resolve` for 312.2
  `implementation-plan`, frozen in `replay/inputs/`. sha256:
  - `alignment-set-plan.out` `a72a5be8…ba31737`;
  - `best-practice-context-plan.out` `4cc151a2…2cfbc01`.

  The prompt shape is in `replay/inputs/prompt-shape.md`. It gives every prior-state
  input as absent. The changed arm reuses it unchanged.
- **Baseline arm**: 20 agents, five lenses on each fixture. The reports are copied out
  of each agent's transcript by the scratch script `handback-extract` into
  `replay/baseline/<fixture>-<lens>.md`, and their hashes are in `replay/baseline/.sha256`.
  19 report `findings` and one reports `no findings` (F3 misalignment).
- **Reviewer conduct**: two reviewers went outside their read-only remit.
  - F2 misalignment wrote a copy of a script to its own `$TMPDIR` and deleted it.
  - F3 improvements listed a scratch directory named in the plan.

  Both said so in their reports. Neither touched the repo.
- **After the arm**: no `*-review-output-*.out` is newer than the arm's start, and
  `git status` is unchanged.

### Step 1: Test pins (red)
TC-16 in `t/limit-decision-units.t` now:
- re-pins line 236's criterion to the `raised` item alone, without "only";
- requires that item to name the security exception;
- requires that no site among the five skills, the glossary, `plan-review.md` and the
  helper says "only an important" or "only for an important".

Before the edits, `prove -Q t/limit-decision-units.t` failed 9 of the new pins.
`plan-review.md` already passed, because its clause never said "only".

### Step 2: Docs
- **Shared rules § "Standing requirements"**: the grade line, the weight as a size, one
  example per non-security lens kind, "remove this" with the two `dead-code-audit.md`
  links, and the security citation. All the new references are links, and each target
  heading exists.
- **Glossary**:
  - `important finding` redefined as a size;
  - a new `grade` entry and index line, placed after `important finding`;
  - `raised` loses "only" and gains the security exception, with "the author never
    applies one alone".
- **plan-review.md**:
  - the `raised` clause at line 848;
  - step 5's reversal question;
  - the step-back example lines, which carry `reversal: none` and `reversal: <lens>-<n>
    of round <k>`, with one sentence explaining the part.

  The helper reads the step-back reason as free text (`cwf-record-finding-resolution`
  line 199), so it needs no change.

### Step 3: Agents and helper documentation
- **Robustness agents**: both have the ordering replaced by the repo-relative citation,
  their descriptions drop "correctness ordering", and the changeset trigger now reads
  "trades a higher objective for a lower one".
- **Helper**: the header comment at line 13 now names `.cwf/docs/glossary.md#flag` in
  plain text, and the POD clause at line 330 is in POD markup. `podchecker` reports
  "pod syntax OK", and `--help` prints its usage.
- **Diff check**: `git diff --stat` before the refresh showed only this task's edits.
- **Hashes**: the six `sha256` values were refreshed one at a time with the Edit tool:
  - plan robustness `d7b982f1…`;
  - changeset robustness `a3752a22…`;
  - shared rules `c6dacf71…`;
  - plan-review.md `7c32e3e1…`;
  - glossary `02f54bb3…`;
  - helper `350acfd4…`.
- **fix-security**: "repaired 0 file(s); validate: OK". Validate then showed only the 2
  known sibling-Branch items.

### Step 4: Skill lines
The primary route was used: five Edit-tool replacements, with no unsandboxed run and no
fallback script.
- `git status --porcelain` before and after differs only in the five `SKILL.md` files.
- `git diff --numstat -- .claude/skills` shows `1 1` for each file.

### Step 5: Gates
- **FR2**: `git grep 'important finding\|#important-finding'` over `.cwf .claude` names
  only the glossary index line, the `raised` item, the entry heading and the shared
  rules' link. Each agrees with the new entry. The five skill lines and `plan-review.md`
  now say "important, truly ambivalent finding", which defers to the entry.
- **FR3**: `git grep 'Grade:'` over `.cwf/lib .cwf/scripts` prints nothing, so no parser
  reads the grade.
- **FR5**: the ordering grep over `.claude/agents` prints nothing.
- **Tests**: `prove -rQ t/`, started after the last edit: "All tests successful.",
  Files=179, Tests=3780, PASS. TC-16's new pins are green.
- **Validate**: only the 2 known sibling-Branch items.

### Review round 1 fixes (`9fff7bcb5a60-1795557068`, all applied)
- **security-1**: the replay files' full sha256 values are recorded here. Before the
  changed arm, g- checks every file against these literal values, not against a hash
  file kept in scratch. It also adds `replay/` to the after-arm check.

  | File | sha256 |
  |---|---|
  | `fixtures/F2.md` | `c93c18557bf6f9474db3748e01f423b435015d2902ed9ec1dbdc3f78c74cf567` |
  | `fixtures/F3.md` | `8d9b35e81e6b890256d90a26d992d78aeebf9c6a1cbca3c88724daef7ed7b6a9` |
  | `fixtures/FR.md` | `04db7fa4a4823243d6bc7d92690120d7e074107b21b43e387b6c697ffbf566d7` |
  | `fixtures/FS.md` | `d48f15903448fbc5089e3988adb8b4f6d62927597b007b0852780355644e4209` |
  | `inputs/alignment-set-plan.out` | `a72a5be8795342ebb5eb1aa6d4e244317c4eec857ef1f1a9c9f7acf6aba31737` |
  | `inputs/best-practice-context-plan.out` | `4cc151a2dc7f6b39f01738c2b3e0f43ec4b1ac5cc992465722a6fc2562cfbc01` |
  | `inputs/prompt-shape.md` | `91756ec6563b4e26bc534ff3d2c318242bc4a296beca86040a008d5becf47902` |
  | `baseline/.sha256` (the 20 reports) | `1d75e7620161fbdb9f6549bda2a74d054893baccf9d238ce6cb194d97cac7213` |

  At this point all seven files matched, and `sha256sum -c baseline/.sha256` failed on 0
  reports.
- **best-practice-1**: both TC-16 patterns use `\s+` between every word.
- **improvements-1**: the "only an important" check is in the existing per-skill loop.
  A second loop covers only the glossary, `plan-review.md` and the helper.
- **robustness-1**: the helper's refusal message, step-back comment and POD now name the
  `; reversal: …` part. The quoted prefix that `t/limit-decision-agreement.t:371` pins
  is unchanged. The helper still checks only the verb and some text, as c- DD4 decides.
- **misalignment-1**: the seven sites now read "or the security exception", matching the
  glossary's single exception.
- **After the fixes**:
  - Re-hashed: plan-review.md `79b8ee78…` and the helper `fa308d9b…`.
  - `podchecker` reports OK, and fix-security repaired 0 files.
  - Validate shows only the 2 known items.
  - `prove -Q` of both affected test files passes (40 tests).
  - `prove -rQ t/`: "All tests successful.", Files=179, Tests=3780, PASS.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [ ] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met
- [ ] All requirements from b-requirements-plan.md addressed (if applicable)
- [ ] All design guidance in c-design-plan.md followed (if applicable)
- [ ] No planned work deferred without user approval
- [ ] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `965043791905-1795557987`

### Security Review

**State**: no findings

Summary: round-1 fix is in place, with full replay fixture and input hashes committed in the f- record for g- to check literally; this round's helper, POD, test and wording edits add no spawn, parser or input path

### Best-Practice Review

**State**: no findings

Summary: last round's whitespace fix is in (both new test patterns use \s+ between words, compiled once and reused); the helper's new comment, refusal text and POD follow the Perl documentation and POD-markup practices

### Improvements Review

**State**: no findings

Summary: last round's test duplication is fixed (one five-skill list, one shared pattern); the reworded raise text and the helper's reversal-syntax text add no logic and repeat the plan-review home only where an error message must be actionable

### Robustness Review

**State**: no findings

Summary: the round-1 fix holds: the resolution helper's refusal message, comment and POD now show the reversal part of the step-back line without changing what it checks, no "security exceptions" wording is left anywhere, and the test pins now match across line breaks

### Misalignment Review

**State**: no findings

Summary: last round's "security exceptions" wording is now singular at all seven sites, matching the glossary; the reversal wording in the helper's message and help text matches plan-review.md, and hashes are refreshed

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during retrospective*
