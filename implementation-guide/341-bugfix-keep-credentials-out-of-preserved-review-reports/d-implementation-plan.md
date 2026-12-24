# Keep credentials out of preserved review reports - Implementation Plan
**Task**: 341 (bugfix)

## Task Reference
- **Tracker ID**: internal-341
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/341-keep-credentials-out-of-preserved-review-reports
- **Template Version**: 2.2

## Goal
Implement Keep credentials out of preserved review reports following the approved design and requirements.

## Trade-offs
- **Spends / buys**: spends Simple and Efficient (one module, one more step in cleaning a
  report) to buy Correct: a quoted credential is not published.
- **Expected size**: 270
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Credentials.pm` (new) - the formats (c- D2), the private-key rule (D3), the
  placeholder and `removed_kinds` (D4)
- `.cwf/lib/CWF/Privacy.pm` - `fix_report`, exported beside `fix_clear`
- `.cwf/lib/CWF/ReportPreserve.pm` - `preserve_lens` calls `fix_report`; the comment above it
- `.cwf/scripts/command-helpers/review-report-preserve` - the cleaning closure calls
  `fix_report`; the unused closure after it goes; the notice; the wording of two causes

### Supporting Changes
- `.cwf/docs/glossary.md` - "preserved report": what is covered, what is not, the reach
- `.cwf/docs/skills/security-review.md` - a pointer in § Privacy; the `copy-not-normalised`
  bullet
- `.cwf/docs/skills/plan-review.md` - the "What is committed is unread" bullet
- `.cwf/security/script-hashes.json` - an entry for `CWF::Credentials`, and new hashes for
  the six changed files above
- `t/credentials.t` (new) - the replacement alone
- `t/privacy.t` - `fix_report`
- `t/review-report-preserve.t` and `t/subagentstop-changeset-review-capture.t` - both writers,
  end to end

## Implementation Steps
### Step 1: Tests first
- [ ] A stub `CWF::Credentials` that returns its input
- [ ] `t/credentials.t`: samples assembled at run time from parts, never written whole. It
      carries over every layout and near miss of the prototype, its second-pass check, and its
      timings: many key lines, and a long run of repeated prefixes
- [ ] New cases in the three existing test files. A failed inspection is made with the
      existing `t/lib/CWFTestShim/BrokenTreeAt.pm`, its message holding a sample
- [ ] Against the stub, the removal cases fail and the unchanged cases pass

### Step 2: `CWF::Credentials`
- [ ] One table of kind, pattern and the test on what follows the prefix (a capital or a
      digit; both for the hyphenated `sk-` kinds)
- [ ] Keys first, then tokens, each in one forward pass, following the prototype that was
      measured (`proto4.pl` in the task's scratch directory). c- D3 and the tests are the
      authority if it is gone
- [ ] A token pattern takes the whole run, and the test on it is then made in code, never by
      a lookahead: a rejected run goes back unchanged and the scan carries on after it, so
      repeated prefixes cost no extra time
- [ ] `removed_kinds` gives `unknown kind` for a placeholder whose kind is not in the table,
      as when an issuer's name is also a private term, so that the notice is not lost
- [ ] Remove the capital-or-digit test once, and see the near misses fail
- [ ] Patterns in ASCII classes on octets; no captured value in any message
- [ ] A header comment with the formats' sources and what is not caught, by pointer to the
      glossary

### Step 3: `CWF::Privacy::fix_report`
- [ ] Shorten paths; then credentials and `fix_clear` in turn. It is settled when a credential
      pass changes nothing after a `fix_clear`, so a clean report costs one scanner run
- [ ] A limit of 8 passes; reaching it returns `(undef, 'the report did not settle')`
- [ ] A fault in the credential step returns the fixed reason only
- [ ] Call the credential function by its full name, so that the test shim's replacement is
      reached
- [ ] A case with an issuer's name as a listed private term

### Step 4: The two writers
- [ ] `preserve_lens` and the preserve step's closure call `fix_report`
- [ ] Remove the unused closure and its comment
- [ ] After a lens is verified as staged, read the kept report, and print one line to stderr
      for each kind found: `[CWF] WARNING: review-report-preserve: <lens>: a credential was
      removed (<kind>). Treat it as exposed: rotate it, and check the text around it`. If the
      report cannot be read, say that instead
- [ ] Reword the refused-reviewer message for `scanner-broken`, and `copy-not-normalised`;
      their entries in the help; the comments above both cleaning calls

### Step 5: Documents
- [ ] Glossary: kinds covered; not covered (passwords and values known only by a nearby word,
      an AWS secret access key, split or encoded values, the private-key limits in c- D3, text
      written later); a removed value needs rotating
- [ ] `security-review.md` and `plan-review.md` point to it, with no second list of kinds

### Step 6: Validation
- [ ] Hashes refreshed in the same commit as the files; modes put back to the recorded ones
- [ ] `cwf-manage validate` is clean
- [ ] A one-off script in scratch, not shipped, runs the real module over the 4501 baseline
      reports and names any that change
- [ ] The full suite, `prove -rQ -j16 t/`

## Code Changes
### Before
```perl
my ($fixed, $fwhy) = CWF::Privacy::fix_clear($run->{root}, $body, locs => $locs, state => $pstate);
```

### After
```perl
my ($fixed, $fwhy) = CWF::Privacy::fix_report($run->{root}, $body, locs => $locs, state => $pstate);

# In CWF::Privacy
sub fix_report {
    my ($root, $octets, %o) = @_;
    %o = _fix_args('fix_report', %o);
    my $out = normalise_paths($octets, $o{locs});
    for my $pass (1 .. $MAX_REPORT_PASSES) {
        my $clean = eval { CWF::Credentials::redact_credentials($out) };
        return (undef, 'the credential inspection failed') unless defined $clean;
        return ($out, undef) if $pass > 1 && $clean eq $out;
        ($out, my $why) = fix_clear($root, $clean, %o);
        return (undef, $why) unless defined $out;
    }
    return (undef, 'the report did not settle');
}
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
No signal triggered: one control, under a week, no part worth isolating.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All steps done; 354 production edit-lines against 270 expected, within range.

## Lessons Learned
The plan named the wrong test file for the end-to-end cases. Reading its fixture would have shown that its rounds do not seal.
