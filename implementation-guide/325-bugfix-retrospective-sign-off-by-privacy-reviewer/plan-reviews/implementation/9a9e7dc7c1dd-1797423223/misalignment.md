<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 325
     Window start: 9a9e7dc7c1dd68968ec2f6e3776777364d7e76fa   Run key: 9a9e7dc7c1dd-1797423223
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; resolved by removal with the cutover (Correct)
- misalignment-2: applied — minor; no table; the dead keys are in BACKLOG (Simple)
- misalignment-3: applied — minor; resolved by removal: no `_top_num` (Simple)
- misalignment-4: applied — minor; `decode_text` plus `JSON::PP`, compared as canonical encodings (Simple)

## Misalignment review: d-implementation-plan.md (task 325, implementation)

**What I checked.** I read the plan, the alignment set, and the changeset. The changeset window covers only the c- and d- phase files, so it contains no code to apply a rubric to. I also read the existing code the plan names: TaskState cutover/lens/round code, Seal.pm, Versioning.pm, CWF::IO, the `cwf-manage` validate note and the `security-review-changeset` refusal paths. Of the 19 sources the plan cites, the derivation supplied 8 (path cap); I read the missing sources directly, so nothing is missing from this review.

**What already aligns.** Every existing sub the plan names exists: `limit_decision`, `_limit_decision`, `owner_question`, `finding_resolution_refusal`, `_at_limit`, `third_round_refusal`, `compose_round`, `review_record_masked_hash`, `changed_since` and `chain_specs`. The design reuses the existing D5 refusals, the `uncommitted` refusal and `waive_line`.

Alignment-set entries that apply are met:
- hash-updates: hashes are refreshed in the same commit.
- tmp-paths: the patch goes to a per-task scratch path.
- git-path-output: `-z --no-renames`.
- perl.md: I/O goes through `CWF::IO`.

The set records one defect, a truncated `applies-when` for central-template-pool. That entry does not apply here.

## Findings

1. **The cutover floor and `cutover_for` are not tied to the existing validity rule, and the "cache" the design relies on is unused code.** Plan § Files to Modify, TaskState bullet 2 and Step 1. `_configured_cutover` (TaskState.pm:249-261) is documented as "the one validity rule, shared by the gate and the validate note". The plan adds a floor of `PRIVACY_LENS_CUTOVER` for the new key and a new `cutover_for`, but does not say either goes through `_configured_cutover`.
   - If the floor sits only in `cutover_for`, then `cutover_unconfigured` (the validate note) treats a below-floor value as configured and stays silent, while the gate falls back to the default. The two would disagree.
   - c- D7 says the reading uses "the existing validity rule and cache". But `%_cutover_cache` (TaskState.pm:247) is declared and read nowhere: its readers went in Task 324.

   Fix: state that the floor is enforced inside `_configured_cutover` (keyed on the key) and that `cutover_for` returns `_configured_cutover($key) // $CUTOVER_DEFAULT{$key}`. Either use `%_cutover_cache` in `cutover_for` or delete it.
   Grade: Correct, minor

2. **`cutover_gates()` would be a new table built mostly around two gates nothing reads.** Plan § TaskState bullet 2 and the `cwf-manage` bullet. Since Task 324 nothing reads `preserve-cutover-task` or `round-binding-cutover-task`. Their only references are `%CUTOVER_DEFAULT`, the validate note (cwf-manage:1479-1498), security-review.md around line 1141, and tests. Today the note tells adopters to set keys that switch nothing on.
   - A key-to-description table plus a loop for three entries, two of them inert, does not meet the Rule of Three. It also carries the inert advice forward in a new structure.
   - Fix: add the j key to the existing two-entry list in `cwf-manage` without a new table, or retire the two inert keys.
   - Retiring them would lose only the validate note for keys that no longer gate anything. It widens scope, so it is the owner's decision.
   Grade: Simple, minor

3. **The new `_top_num` would sit beside an inline copy of the same derivation.** Plan § TaskState bullet 3 ("passes `num => _top_num(_task_num_of_path($path))`"). c- D7 asks for "one derivation". The top-level number is already worked out inline at Seal.pm:243 (`$ctx->{num} =~ /\A([0-9]+)/`) for `expected_lenses`. Adding `_top_num` in TaskState without switching Seal.pm:243 to it gives two derivations of the same value.
   - Fix: when adding `_top_num`, also switch `_round_problem` to it in Seal.pm. Alternatively, have `expected_lenses` and `keeps_rounds` take the full number and extract the top-level part themselves.
   Grade: Simple, minor

4. **`differs_beyond_version` would hand-roll a recursive compare, and the plan names a decoder that does not exist.** Plan § Versioning bullet ("decodes through `CWF::IO` … compares recursively").
   - `CWF::IO` has no octets-to-JSON decoder: `read_json` takes a path. The plan should name `decode_text` plus `JSON::PP`, the pair `read_json` itself uses (IO.pm:257-272).
   - A recursive structural compare is unnecessary. `write_json` already encodes with `JSON::PP->new->canonical` (IO.pm:539). Encoding both pruned structures canonically and comparing with `eq` does the same job with no new walker.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 4
summary: cutover floor must live in the shared validity rule (one cache is unused code); new gate table carries two inert keys; top-number and JSON compare duplicate existing code
```