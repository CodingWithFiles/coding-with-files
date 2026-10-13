<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 302.4
     Review anchor: 5b02acd8bc966bb27a541e3043c296457327fa8c   Run key: 5b02acd8bc96-1791734335
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — a neutral lead naming the cause, through the shared sanitiser.
- robustness-2: applied — the UID lookup is wrapped and refuses with its cause.
- robustness-3: applied — labels are <lens>-<n> and whitespace is collapsed before hashing.
- robustness-4: applied — plan-review.md and security-review.md say to fill the block before anything stages the report again.
- robustness-5: applied — the doc says at least one flag per findings lens.
- robustness-6: applied — env and unset are type-checked in the parent.

## Robustness review: Task 302.4 implementation-exec changeset

**What I checked.** I read the production half of the changeset: `TaskState.pm`, `Common.pm`, `ArtefactHelpers.pm`, `ReportPreserve.pm`, `cwf-record-finding-resolution`, `cwf-record-code-review-disposition`, `security-review-changeset --probe`, `plan-mechanical-check`, `control`, and the skill and doc changes. I compared them with the surrounding code: how `cwf-checkpoint-commit` and `cwf-set-status` wrap `closure_refusal`, the `capture_cmd` return contract, `CWF::Backlog::_read_bytes`, `_lens_corroborated`, `find_git_root` and `compose_header`. I skimmed the test diff for coverage of the failure paths.

**Overall.** The gates are sound and fail closed:
- Both closure entry points `eval` `closure_refusal` and exit 4 on a die.
- A probe that cannot start, is signalled, exits non-zero or answers outside its grammar refuses (`post-round-probe-failed`).
- A third-round count that fails exits 4 and is never read as "proceed".
- An owner record that does not verify dies rather than reading as "no answer".
- An unreadable `resolutions` record is never rewritten.
- An unreadable `BACKLOG.md` leaves a flag unresolved.
- `owner_question` never answers `continue` for something it cannot read.

Tests cover the probe failures (rc, signal, bad grammar, relative path), `route => 'unreadable'`, and exit 3/4 from both helpers. The findings below are about how clearly a failure is diagnosed and how an author recovers from a slip. None of them lets a phase close when it should not.

### Findings

1. **The `unreadable` refusal blames the wrong record** (`TaskState.pm` `closure_refusal`, the `route => 'unreadable', cause => _one_cause($@)` line; explain text "The round's resolutions record cannot be trusted (…)"). Any die inside `finding_resolution_refusal` reaches this one message. Causes include:
   - `owner_round_record` finding an owner record that does not verify;
   - `phase_round_records` failing to list the rounds;
   - `_backlog_uids` finding no repo root;
   - `CWF::Backlog::_read_bytes` dying on an unreadable `BACKLOG.md`.

   The refusal still blocks correctly, but its lead sentence names the `resolutions` record. Its remedy ("put this to the owner; it is not rewritten automatically") is wrong for an owner record that fails to verify, which needs a fresh owner record. Separately, `_one_cause` collapses whitespace but does not strip control bytes, unlike `ArtefactHelpers::_one_line` added in the same diff for the same stderr sink. The helper this diff removed from `review-report-preserve` said in a comment that two sanitisers guarding one sink should agree. Suggest a neutral lead ("a record the finding check needs cannot be read (<cause>)") and one sanitiser.

2. **`cwf-record-finding-resolution` can exit outside its documented 0/1 contract.** With `--backlog-uid`, `CWF::Backlog::parse_backlog_tree("$root/BACKLOG.md")` is called unguarded. If `BACKLOG.md` is missing or unreadable, `_read_bytes` dies with `[CWF] ERROR: cannot read …` and the helper exits with Perl's die status, not through `refuse`. Parse errors are also discarded. That is safe, since a dropped entry makes the UID check refuse, but the refusal says "create the entry first" when the real cause is a parse error. Suggest wrapping the parse in `eval` and calling `refuse`, naming parse errors when there are any.

3. **Finding keys are byte-exact, and there is no way to delete a flag.** `finding_key` hashes `--finding` verbatim. If the author records the same finding twice with different whitespace or wording, the helper appends a second line instead of replacing the first, and nothing can remove a line. A stale `applied` flag left by a label typo stays open, so the gate's route becomes `fix`. That forces a needless fix round, which can then trip the third-round owner stop. A stale `raised` flag can only be cleared by the owner. The gate stays closed, but a simple author slip turns into a review round or an owner escalation. Suggest normalising the label (trim, collapse whitespace) before hashing.

4. **Editing an Author Response after staging it costs a full re-review** (`ReportPreserve::report_matches_staged`, used by `staged_as_on_disk`). Disk may differ from the staged blob only by text inserted directly after the `# Author Response` stub. Once a report holding a response has been staged (for example by a `git add` of the task directory before Step 9), any later correction to that response fails the match and refuses `round-end-unusable`. That refusal's only named route is "re-run Step 8", and the owner's waiver does not clear it (`checkpoint-commit.md`: the waiver clears every class except `round-end-unusable`). A legitimate typo fix in the author's own response therefore costs a review round and can push the phase into the third-round stop. Consider saying so in the skills' "finish the prose" guidance, or making the explain text name the reason it detected.

5. **The doc describes the gate as stricter than the code** (`.cwf/docs/skills/checkpoint-commit.md`, new § "Content after the round…": "Every `findings` lens needs a flag for each finding"). The code checks for at least one flag per lens, and the parent design records the per-finding count as an accepted risk that is not checked by code (`c-design-plan.md` around lines 307 and 336–337). This same diff's `security-review.md` hunk says a doc that overstates a gate is worse than one that understates it. Suggest: "at least one flag per `findings` lens; one per finding is the procedure, not checked by code".

6. **`capture_cmd`'s new `unset` option is not type-checked in the parent** (`Common.pm`, `delete $ENV{$_} for @{ $opt->{unset} || [] }` inside the forked child). A non-arrayref value dies under `strict refs` in the child. A die there runs inherited END blocks, which is the failure that `POSIX::_exit` in forked children exists to prevent (Task 159). `env` has the same weakness already. Option keys are validated in the parent before the fork, so `ref eq 'ARRAY'` (and `'HASH'` for `env`) can be checked in the same place. All current callers pass the right type, so this is low severity.

### Checked and not raised
- `_plan_round_refusal` takes `find_git_root()` from the process cwd. That matches the existing `_round_anchor` and `_judge_round`, and a wrong root can only make it refuse.
- `stage()` with an empty path list would make `ls-files` list the whole index. No caller passes an empty list.
- In gate mode, `latest_end` can report `phase-too-new` from a later letter as its reason. Only the label is wrong; it still refuses.
- `BACKLOG.md` in a merge-conflict state is not matched on the index side. It is still compared on the worktree side.

```cwf-review
state: findings
summary: the gates fail closed, but several recovery paths are fragile: one refusal blames the resolutions record for any unreadable input, a mistyped finding label leaves a flag that cannot be removed and forces a needless fix round, editing an already-staged Author Response costs a full re-review, and the docs say every finding needs a flag when the code checks one per lens
```