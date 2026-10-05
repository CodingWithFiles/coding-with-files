<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 299
     Plan revision: 99d9f2edcd73ec783841e5f9ca590809652cc190   Run key: 99d9f2edcd73-1791201221
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 message read after status_set: applied — resolved right after argv validation, eval-wrapped with the script's warn/exit 1.
- 2 unlink waits on validate: applied — unlink immediately after git commit succeeds.
- 3 normalise advice dead-ends on missing-key files: applied — "normalisable" = clean parse and no hard validate error; otherwise the message gives the exact edit; the modify-repair narrowing is recorded as accepted under FR9.
- 4 umask 022 makes ownership gate refuse: applied — level check is owner + no group/other write with a chmod repair hint; tmp-paths.md:56 corrected; umask-022 test goes to e-.
- 5 identical got/want on missing final newline: applied — terminator-only difference shown with a visible marker.
- 6 normalise slice undefined: applied — slice defined header-to-next-header vs _serialize_entry plus separator; intro changes reported separately.
- minor: Encode import and add parse-error mapping: applied.

I read the plan, the design (c-), and my design-phase robustness report. That report's marker names the robustness lens. I checked the plan against `cwf-checkpoint-commit` (the whole main flow), `backlog-manager` (`assert_structure`, `parse_args`, `cmd_validate`, `cmd_add`, `_normalise_one`, `main`), `CWF::Backlog` (`_check_and_split`, `parse_tree_string`, `_parse_tree`, `serialize_tree`, `_serialize_entry`), `CWF::Common` (`_scratch_levels`, `path_contained`, `owned_and_private`, `read_regular`) and `tmp-paths.md`. I did not read the source-history artefacts: none of the findings depends on how the files reached their current state.

**Predecessor carry-through.** Findings 1, 3, 4 and 5 from the design round are applied: one-shot unlink, existence checked before containment, empty values refused, title and (key, value) round-trip, and per-subcommand resolution after `--help`. Finding 2 is only partly applied. It named two blockers, and only the parse-error one was gated. See item 3.

1. **Step 4: the plan doesn't say where `read_free_text_file` runs in `cwf-checkpoint-commit`, and the natural spot leaves a phase half-closed.** "The rest of the flow is unchanged" leaves `$why` resolved where it is used today, at the commit (`cwf-checkpoint-commit:162`). That is after `status_set` (`:121`) and `git add` (`:124`). In that position, a missing, empty, non-UTF-8 or out-of-scratch file dies after the wf file is already marked Finished and staged, but before the commit. The closure-gate comment at `:91-94` exists to prevent exactly that state. **Fix:** resolve and validate the message right after argv validation (around `:50`), before any gate or side effect. Wrap the call in `eval` and use the helper's `warn`/`exit 1` style, so the library `die` doesn't escape with exit 255. Add a test: a bad `--message-file` leaves the wf status and the index unchanged.

2. **Step 4: making the unlink wait on `cwf-manage validate` re-opens the stale-message failure.** Validate is non-fatal (`:172-175`). A hash or permission drift report is common, and with the plan's wording it keeps `why.txt` alive after a commit that succeeded. The next phase then hits the case D4 was meant to close: the Write refuses to overwrite a file it hasn't read, and the helper commits the previous phase's text. **Fix:** unlink as soon as `git commit` succeeds, whatever validate says.

3. **Step 6: GLOBAL-003 and the new mutator refusal can still point users at a `normalise` that will refuse.** Both are gated only on a clean parse (`!@$errs`). But `_normalise_one` also dies on AC5c (a required key missing) and on any hard validate error after canonicalisation (`backlog-manager:656-683`). Take a file with a heading-tree entry missing `Priority` plus a blank-line deviation. Every mutator is refused with "run normalise", and normalise dies on AC5c. That is a regression: today `modify --priority` can repair the missing key, because `assert_structure` doesn't check validate rules. **Fix:** advise `normalise` only when the parsed tree also has no hard validate errors. Otherwise name the blocking validate rule, or skip the canonical refusal so the mutator can repair the file. Add a test for a non-canonical file with a missing key.

4. **Step 2 (and Step 8's `mkdir`): the `owned_and_private` gate on the base and parent will refuse every free-text read on a host with umask 022.** With GNU `mkdir -m 0700 -p`, `-m` sets the mode of the final directory only. Missing parent directories get the umask default plus u+wx, which is 0755 under umask 022. `tmp-paths.md:56` says otherwise ("0700 on all"). Step 8 now runs that `mkdir` before `task-workflow create`. On a fresh adopter host it can therefore create `/tmp/claude-<uid>/cwf-<root>` as 0755, and `read_free_text_file` then refuses permanently with no chmod (by design). It doesn't show up here because the owner's umask is 0077 (both levels are 0700 on this host). I took the `mkdir` behaviour from GNU coreutils' documented semantics; I did not run it, because creating a probe directory is outside my grant. **Fix:**
   - templates create each level explicitly (`mkdir -m 0700` base, then parent, then leaf), or call a helper that wraps `scratch_dir`;
   - correct `tmp-paths.md:56`;
   - give the refusal a repair hint (`chmod 700 <level>`);
   - add a test under `umask 022`.

5. **Step 5: `canonical_diff` prints identical got/want when the file has no final newline.** `_check_and_split` keeps a last line without `\n`, while `serialize_tree` always ends with `\n`. Chomping both gives the same string, so the GLOBAL-003 message reads "expected «X»; found «X»". **Fix:** report the missing terminator explicitly (e.g. `want` = «X⏎» or "missing final newline"), and add a test.

6. **Step 6: normalise's per-entry count has no defined source slice, so it will miscount.**
   - A slice from one header up to the next includes the blank separator line, which `_serialize_entry` omits, so every entry but the last would count as changed.
   - Trimming the slice hides a doubled separator.
   - A change confined to the intro or the separators reports "normalise 0 entries" while still writing.

   **Fix:** define the slice as the source lines from the entry's header to the next header, compared with `_serialize_entry($e) . ("\n" unless last)`. Report intro or separator changes separately. Test both. (`_serialize_entry` isn't exported, so call it fully qualified.)

Minor: Step 6 `cmd_add` uses `encode`, but `backlog-manager` has no `use Encode`. Parse errors from the composed `<add>` string (e.g. a CRLF inline `--body`) should be mapped to the field or body line, the same way mismatches are.

```cwf-review
state: findings
summary: checkpoint-commit's message-file read may run after the phase is marked Finished and its unlink waits on non-fatal validate (stale why.txt); normalise advice still dead-ends on missing-key files and now blocks the modify repair; mkdir -p leaves scratch parents 0755 under umask 022 so the new ownership gate refuses every read; canonical diff and normalise entry count mis-report edge cases
```