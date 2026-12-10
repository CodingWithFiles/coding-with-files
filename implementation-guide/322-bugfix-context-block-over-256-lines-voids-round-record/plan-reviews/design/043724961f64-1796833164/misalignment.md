<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 322
     Window start: 043724961f64127fc6012eea1dd3d57cc185cd9c   Run key: 043724961f64-1796833164
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; cwf-history-scrub adds rested to its phase-level kinds and reseals and judges rest-<key> files with their body bounds, through a pure rest_detail_parse beside rest_detail_read (Correct)
- misalignment-2: applied — minor; the TrustFiles plugin gains a rule refusing an agent Bash call that names a scoped run-record path, with its limits recorded beside the existing ones in security-review.md (Correct)
- misalignment-3: applied — minor; review_runs_unaccounted skips the %RUN_RECORD_KIND file names and rest-<key> files at phase level, with a test (Correct)

## Misalignment review: design, Task 322 (round 3)

**Inputs.** I read the plan, the alignment set, the changeset, both predecessor reports and `dead-code-audit.md` § Plan-time heuristics.
- Both predecessor markers name the misalignment lens.
- The alignment set has one defect: `central-template-pool` has a truncated `applies-when`. It does not apply here, because no template or phase set changes.
- The changeset's only file is the plan, so no code-path rubric applies.
- I did not open the plan-source histories. None of my findings turns on history.

**Prior round.** All four findings from round 2 are applied in the file as it now stands:
- D4 is restated as a new reader-level filter, and `review_runs_unaccounted` skips rested keys.
- D6 covers the whole record family: the built-in rule narrows to `<family>-reviews/*/*/**`, and one deny array covers all three record names.
- `rested` is a keys-only `%RUN_RECORD_KIND` entry, and the per-run detail takes the resolutions shape.
- `private_findings` is extracted from `discard_plan`.

Both requirements-round findings remain resolved.

**Applicable entries.**
- `hash-updates.md`, `docs/conventions/perl.md` and `glossary.md` are covered by Constraints and the docs bullet.
- Under `design-alignment.md`, `cwf-review-round-rest` parallels `cwf-review-round-discard`.
- `git-path-output.md` does not bite: D3's `git log --format=%H` prints SHAs only.

**Code I checked.**
- `TaskState.pm`: `phase_round_records`, `_review_run_names`, `review_runs_unaccounted`, `resolutions_read`/`_parse`, `%RUN_RECORD_KIND`, `run_record_keys`, `compose_run_record`/`parse_run_record`, `_round_count`.
- `Privacy.pm`: `discard_plan`/`discard_apply` and the deny arrays.
- `IO.pm`: the bound and `confirm_typed`/`read_tty_line`.
- `alignment-resolve`: `changeset_is_block_only`. Its `%changed` comes from git numstat, so the list lines do not leak into path filtering.
- Every consumer of `read_context_block`. All of them stop at the terminator.
- `ToolCheck::Plugin::TrustFiles` and `cwf-history-scrub`.

## Findings

1. **`cwf-history-scrub` is not named, though it enumerates every sealed review record by kind**
   - **What is wrong:** the scrub's `bindings()` (`.cwf/scripts/command-helpers/cwf-history-scrub` l.654–706) hard-codes each sealed record it must recompute or judge:
     - in a run directory: `round` plus the report body bounds it carries, and `resolutions`;
     - in a phase directory: `qw(migrated discarded)`.
   - D3/D6 add two new sealed records:
     - `rested`, a phase-level keys record;
     - `rest`, a per-run record whose `report <lens> <length> <sha12>` lines are body bounds.

     Neither "Existing code found in design" nor Component Overview lists the scrub.
   - **Why it matters:** a rested run has no `round` file, so the scrub's run branch (l.662) never fires. Its reports are rewritten unbound and unlisted, and `rest` and `rested` are neither resealed nor judged. After a scrub that redacts a rested report, D4 reads `rested-reports-changed`, an integrity refusal that "no command resolves". The phase becomes unclosable through the same owner tool meant to clean private text.
   - **What to do:**
     - Add `cwf-history-scrub` to the changing code. `rested` joins the phase-dir kinds.
     - A run directory with a `rest` file gets its body bounds and seal handled as `round`'s are.
     - Give `rest_detail_read` a pure `rest_detail_parse` sibling, as `resolutions_read`/`resolutions_parse` are paired (Task 317), so `record_verifies` can judge bytes read from a commit.

   Grade: Correct, important

2. **D6 says a Bash write is uncontrolled, but the established owner-record pattern pairs the deny array with a `TrustFiles` rule**
   - **What is wrong:** D6(a) adds an Edit/Write deny array beside `@OWNER_SCRIPT_DENIES` and then states "A Bash write remains possible". The Task 317/319 precedent does not stop at the deny array:
     - `CWF::ToolCheck::Plugin::TrustFiles` denies agent Bash calls that name the protected trust files, the transcripts, `--owner-route` and the `owner-route-*.sh` scripts;
     - `security-review.md` (around l.709 and l.884) presents both layers as one control.
   - The design neither extends that plugin to the run-record names nor says why it does not.
   - **What to do:** decide it explicitly. One option is a `TrustFiles` rule matching a write to `<family>-reviews/<phase>/(migrated|discarded|rested)` as written, with the plugin's stated limits. The other is to state why the bare names are too generic to match, and record that residual beside the existing TrustFiles limits in `security-review.md`.

   Grade: Correct, minor

3. **`review_runs_unaccounted` will report the new `rested` file as malformed, as it already reports `migrated` and `discarded`**
   - **What is wrong:** D4 says `review_runs_unaccounted` "skips rested keys", meaning run directories. The phase-level record files are a separate problem.
     - In that function (`TaskState.pm` l.1984–1987), any phase-directory entry that is not a run-key directory gets kind `other` and is noted as `malformed`. That includes a regular file.
     - `migrated` and `discarded` already live there (`run_record_keys` l.4408–4412), and so will `rested`.
     - `t/review-runs-unaccounted.t` has no case for any of them.
   - D4 already touches this enumerator for the rest, so it is the place to recognise the whole run-record family.
   - **What to do:** have the D4 change also skip the `%RUN_RECORD_KIND` file names (and `blank`'s, if it shares the directory) at the phase level, with a test. Otherwise, state that the existing false `malformed` is accepted.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: the history-scrub tool, which re-seals every review record kind by name, is not updated for the two new rest records, so scrubbing a rested round's reports makes the phase unclosable; the record-file write deny skips the existing Bash-side trust-file rule without saying why; the unaccounted-runs report will flag the new rested file, like migrated and discarded, as malformed
```