# Risk-assess reviewer findings in the review reduce - Implementation Plan
**Task**: 320 (feature)

## Task Reference
- **Tracker ID**: internal-320
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/320-risk-assess-reviewer-findings-in-the-review-reduce
- **Template Version**: 2.2
- **Review Anchor**: 992c1624cd39da9e34c15b1f86ff0adf5ba6a754
- **Reviewers launched**: improvements,misalignment,robustness,security,privacy,best-practice

## Goal
Implement Risk-assess reviewer findings in the review reduce following the approved design and requirements.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends a little `Simple` (a longer weighing section, one warning
  branch) to buy `Correct` and `Useful` at every reduce (fewer wrong applies and
  declines, fewer rounds on fixes that cost more than their defects). No refusal is added
  (owner decision, c- design round 2).
- **Expected size**: 110
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/docs/skills/plan-review.md` — § "Weighing a finding" rewritten as c- D1, D2,
  D4 and D7, and its own copy of the line forms removed in favour of a link; §
  "The header, and the Author Response block" gets D3's line form and the rule that a
  line is written before its flag.
- `.cwf/docs/glossary.md` — `important finding` (two sentences, c- D5), `flag` (`raised`
  bullet gains the not-real security case), `security finding` (one sentence on
  author-found issues).
- `.cwf/scripts/command-helpers/cwf-record-finding-resolution` — D6's warning, and its
  POD.

### Supporting Changes
- `t/limit-decision-agreement.t` — a new subtest for D6 (cases below).
- `t/cwf-record-finding-resolution.t` — subtest 'a flag is recorded, staged and
  replaced' (lines 93–100) asserts empty stderr after `security-1 applied` with no
  report; its expectation gains the D6 warning.
- **Owner step** (`.claude/skills/` is not writable from the agent sandbox): in the
  resolve step of the five phase skills (`cwf-requirements-plan`, `cwf-design-plan`,
  `cwf-implementation-plan` at line 56; `cwf-implementation-exec` 229;
  `cwf-testing-exec` 203), `applied` reads "write its Author Response line, then fix
  it". Put to the owner at f- with the exact text; until it lands, the warning's re-run
  hint is the fallback.
- `.cwf/security/script-hashes.json` — `sha256` for the three hashed files above
  (each is recorded: lines 187, 267 and 613 of the manifest).

## Implementation Steps
### Step 1: Setup
- [ ] Per file, `git log --oneline <last-hash-set-commit>..HEAD -- <path>` for the
  three hashed files, so each refresh covers only this task's edit (`hash-updates.md`,
  "Pre-refresh verification").

### Step 2: Test first (D6)
- [ ] Add subtest `D6: the judged weight is warned about, never refused` to
  `t/limit-decision-agreement.t`, using its `round`, `flag`, `with_lines` and
  `put_flags` helpers, on its own `repo()` (as the AC6 subtest does, line 520): the
  shared repo's later rounds are step-back-gated, which would refuse before the weight
  check. Its one round is a first, below-limit round whose report set adds a
  `privacy` findings report (for case 11). Cases:
  1. `applied` with no Author Response line: exit 0, stderr has one `warning:` naming
     `robustness-1` and the missing line, and saying the flag was recorded; the flag is
     in `resolutions`.
  2. `applied` with `— minor; … (Simple)`: exit 0, no warning.
  3. `applied` with `— important (reviewer: minor) because … (Correct)`: no warning.
  4. `applied` with `— fixed (Correct)` (no weight word): warns.
  5. `applied` with `— minority view (Simple)`: warns (whole word, not prefix).
  6. `declined` with `— not worth it (Simple)`: recorded, warns on the weight.
  7. `declined` with no objective: still refused, as today, with no new message first.
  8. Re-flagging case 1 after its line is written: no warning; the flag is replaced.
  9. `raised` and `backlog`: no weight read, no warning.
  10. A security finding (`security-1`) `applied` with `— minor; …`: recorded, exit 0
      (owner decision: no down-grade refusal). Its `declined` refusal is already
      covered (lines 273–275).
  11. Privacy: a round with a `privacy` findings report, `applied` with no weight: no
      warning.
  12. A `raised` finding re-flagged `applied` with no line: the existing refusal,
      exit 1, and no warning.
- [ ] Run the subtest; cases 1, 4, 5, 6 fail (no warning yet), the rest pass.

### Step 3: The helper (D6)
- [ ] In `cwf-record-finding-resolution`, after the existing refusals in the
  `if (defined $res)` block, for `applied` or `declined` on a lens other than
  `privacy`: read the line with the existing `$report` closure and
  `author_response_line`, and set `$weight_why` (declared `my $weight_why;` at file
  scope just before `if (defined $res)`, as it is read after that block) when there is none or its reason fails
  `/\A(?:important|minor)\b/a`. Emit the warning only after the record is written and
  staged, beside the success message, so it never precedes a refusal. One line:
  `cwf-record-finding-resolution: warning: <label> has no judged weight (<why>); the flag
  is recorded — write '- <label>: <verb> — important|minor; …' and re-run to replace it`.
- [ ] POD: a paragraph under DESCRIPTION for the warning; nothing else changes.
- [ ] Re-run the subtest: green.

### Step 4: The rule (D1–D4, D7)
- [ ] Rewrite § "Weighing a finding": questions 1–6 and the once-per-round question 7,
  in c- D1's order; D2's outcomes, replacing "A `Correct` concern is not declined for
  `Simple` or `Efficient`"; D4's author-finding line and routing (incl. the clean-round
  and not-fixed cases); D7's decision form. Replace lines 903–908's line forms with a
  link to the header section. Keep the step-back block (916–929) unchanged.
- [ ] § "The header, and the Author Response block": the line form becomes D3's, with
  the weight word, the not-real example, and "every line, `applied` included, is
  written before its flag is recorded".

### Step 5: The glossary (D5)
- [ ] `important finding`: the two sentence swaps.
- [ ] `flag`: the `raised` bullet gains "or a security finding the author judges not
  real"; the `declined` bullet is unchanged.
- [ ] `security finding`: one sentence on author-found issues and D4's routing.

### Step 6: Hashes and checks
- [ ] `sha256sum` each of the three files; edit their entries in `script-hashes.json`;
  restore working permissions to the recorded modes.
- [ ] `cwf-manage validate`: clean.
- [ ] b- AC5: grep the repo for "A `Correct` concern is not declined", "never
  recorded", "Only the security cases are enforced": none in its old form.
- [ ] `prove -rQ -j16 t/` in the background: green.

## Code Changes
### Before (`cwf-record-finding-resolution`)
```perl
    if ($res eq 'applied' && $letter eq 'g') { ... }
    if (my ($was) = grep { ... } @flags) { ... }
    ...                      # compose, write, stage
    print "$PROG: recorded $res ...\n";
```

### After
```perl
my $weight_why;    # before `if (defined $res) {`
    ...
    if ($res eq 'applied' && $letter eq 'g') { ... }
    if (($res eq 'applied' || $res eq 'declined') && $lens ne 'privacy') {
        my ($octets, $bound) = $report->($lens);
        my ($line, $lwhy) = author_response_line($octets, $opt{finding}, $bound);
        $weight_why = !$line                                        ? $lwhy
                    : $line->{reason} !~ /\A(?:important|minor)\b/a ? 'the reason does not start with important or minor'
                    :                                                 undef;
    }
    if (my ($was) = grep { ... } @flags) { ... }
    ...                      # compose, write, stage
    print "$PROG: recorded $res ...\n";
    warn "$PROG: warning: ... ($weight_why) ...\n" if defined $weight_why;
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `1c6a98686a8a-1796807726`

### Improvements Review

**State**: no findings

Summary: last round's fix landed (the redundant test-file grep is gone); the plan reuses the existing report reader and line parser, adds one warning, and has no step that is not needed

### Misalignment Review

**State**: no findings

Summary: the plan reuses the helper's existing report reader and response-line parser, declares the warning variable where the script's file-scope layout puts it, keeps one home for the line forms, and refreshes hashes per convention

### Robustness Review

**State**: findings

Summary: the planned missing-weight warning tests would run on a second or later review round in the shared test repo, where the existing step-back refusal fires first, so the expected failures and passes would not come from the new warning; give the subtest its own repo with a privacy report

Report: `implementation-guide/320-feature-risk-assess-reviewer-findings-in-the-review-reduce/plan-reviews/implementation/1c6a98686a8a-1796807726/robustness.md`

### Security Review

**State**: no findings

Summary: the missing-weight warning is still a print-only addition after the flag is staged, echoes only fixed strings and the finding label, adds no write, exec or env read, and every security refusal stays in place

### Privacy Review

**State**: no findings

Summary: the implementation plan and its changeset name only repo-relative paths, public CwF helper, skill, glossary and test names, task numbers, commit hashes, run keys and roles, with no person, host, account, private service, internal URL or local tool output

### Best-Practice Review

**State**: no findings

Summary: last round's fix is in, as the missing-weight warning variable is now declared at file scope before the resolution block; the warning still prints only after the flag is written, and the regex and test-first order match the Perl sources

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Steps followed in order. Size: 110 lines planned, 171 measured; the excess is review-round
fixes and an under-estimated rule rewrite.

## Lessons Learned
*To be captured during implementation*
