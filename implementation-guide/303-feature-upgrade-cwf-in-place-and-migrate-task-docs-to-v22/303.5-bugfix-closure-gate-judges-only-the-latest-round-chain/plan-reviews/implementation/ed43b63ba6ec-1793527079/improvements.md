<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 303.5
     Window start: ed43b63ba6ec4fb30187a391349abfd5575755c3   Run key: ed43b63ba6ec-1793527079
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Improvements review: 303.5 d-implementation-plan.md**

**Prior context.** I read a-, b- and c- in full. `prior_round_lens_review`, `plan_change_committed` and `plan_change_worktree` were all `none: first round`. I did not read the six `plan_source_history` artefacts: the current `TaskState.pm`, `security-review-changeset` and `CWF/IO.pm` answered every question this lens raised. The `.cwf/docs` and `.cwf/lib` entries were refused as directories, and no assessment here depends on them.

**What I checked.** I compared the plan against the current `latest_end`, `_letter_tip` and `previous_round` (`TaskState.pm:1956–2094`), against `round_records`, `waiver_records`, `round_waiver_record` and `resolve_anchor_end` (`security-review-changeset:1415–1631`), against `_probe_post_round` (`TaskState.pm:3031`) and `CWF::IO::capture_cmd` (`IO.pm:566`), and against the test helpers it names. The helpers exist: `put_round` at `t/security-review-changeset.t:3857`, `probed_once` at `:4138`, and `previous_round: the one selector` at `t/v22-rounds.t:247`. So does the existing `unordered` term (`TaskState.pm:1694`).

The plan stays small. It touches two hashed files and three test files, reuses `_letter_tip` unchanged for the today's-rule branch, and puts the three-way choice in one `_letter_decide` shared by both modes, so the mark and gate paths do not duplicate it. That is the least that design decisions D2–D6 need. Two findings:

1. **Step 3's last item asks a question the code already answers, so it can go (R3).** The plan says to check whether `capture_cmd` captures the probe's stderr and, if it does, to work around it, possibly by adding the run key to the refusal's detail. It does not capture stderr. `_probe_post_round` calls `capture_cmd` without a `stderr` option (`TaskState.pm:3043–3045`), and the default is `'inherit'` (`IO.pm:578`). So the `unordered` warning goes straight to the stderr of whoever ran `cwf-checkpoint-commit`, and the FR4 requirement that the refusal names the run key is met by the warning line beside the `record-field-invalid` refusal.
   - What to do: replace the conditional item with one sentence stating that stderr is inherited, citing those lines. Keep the test that pins the warning line. This removes a speculative branch (a possible change to the refusal's detail field, which would need checking against the no-new-token requirement, NFR2) and a "record it in f-" placeholder.
   - Trade-off: none at build time. The only future cost is that if someone later changes the probe call to `stderr => 'discard'`, the warning would be lost. The test catches that only if it drives the probe through `cwf-checkpoint-commit`, so say which path the test uses.

2. **The plan names two different owners for the latest-run key (R2, R3).** Under Files to Modify, `resolve_anchor_end` "compute[s] the latest key once per letter and pass[es] it to both builders". Step 3 instead has `round_records` call `migrated_run_keys` itself and set `latest => 1`. Read literally, the first version adds a third `phase_round_records` read per letter in `resolve_anchor_end`, after the reads in `round_records` and `round_waiver_record`. It also derives the latest key a second time, outside the builder that has to refuse when `migrated_run_keys` fails.
   - What to do: make `round_records` the single owner. It already reads the runs and, under the plan, will call `migrated_run_keys` for its phase-level refusal. It should return the key it chose along with the records, or put the key on the flagged record, and `resolve_anchor_end` should pass that to `waiver_records($abs, $letter, $latest_key)`. Letters with no window family get `undef`, which matches D2's "no latest run, no waiver flagged". Change the Files to Modify bullet to match Step 3.
   - Trade-off: `round_records`' return shape gets slightly wider, in exchange for one read and one derivation per letter, and the waiver flag and the round flag can no longer come from different reads.

Everything else is the least the requirements need: the `latest_run` selector, the phase-level refusal flag, the back and forward walks, carrying the earlier letter's refusal reason into the gate, the POD-only documentation change, and the 303 g- dry run (a cheap check against the motivating case before the fast-forward).

```cwf-review
state: findings
summary: the plan leaves a conditional step to check whether the closure probe's warning reaches the owner, but the probe already inherits stderr so that step can go; it also names two places that work out the latest round key, which would add a redundant read per phase
```