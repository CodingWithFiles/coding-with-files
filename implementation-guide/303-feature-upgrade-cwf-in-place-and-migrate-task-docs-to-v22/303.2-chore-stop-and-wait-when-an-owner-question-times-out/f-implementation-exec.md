# Stop and wait when an owner question times out - Implementation Execution
**Task**: 303.2 (chore)

## Task Reference
- **Tracker ID**: internal-303.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.2-stop-and-wait-when-an-owner-question-times-out
- **Template Version**: 2.2
- **Review Anchor**: 138e2b642ac88fe76931cf57bd66ea441c061eb9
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

[Reference to planning file, updated with actual results]

## Step Results

### Step 1: The rule file
- **Actual**: `.claude/rules/cwf-owner-questions.md`, 15 lines, text as d- Step 1;
  `0400`, registered in `data` as `rule-owner-questions`.
- **Deviations**: d- said "the `.claude/agents` precedent" for the mode; the entry
  sits in the manifest's `data` group beside the skill docs, not in `agents`.

### Step 2: The drift test
- **Actual**: `t/owner-question-rule.t`, `check_tree` plus TC-1–TC-8; 10 tests pass.

### Step 3: The short form at the ask sites
- **Actual**: 17 lines added, one per site in d-'s table. Each is its own line
  (a list item gets an indented continuation line), so the diff is additions
  only. sha256 refreshed for `plan-review.md`, `checkpoint-commit.md`,
  `security-review.md`.

### Step 4: The update test
- **Actual**: the single `cwf-workflow-files.md` assertion became one per
  `.claude/rules/cwf-*.md` (readdir), plus a non-empty check. Passes.

### Step 4a (added by the owner, 2026-10-18): question-timeout setting check
- **Why**: the rule acts on a timed-out question, but a question only times out
  if Claude Code's `askUserQuestionTimeout` is set. The owner chose warn only.
- **Found** (Claude Code 2.1.302 binary, not documented): the value is one of `60s`,
  `5m`, `10m`, `never`, and defaults to `never`. Its description: "Idle time before
  Claude's questions auto-continue with any answers selected so far". It is read
  from managed, command-line and user settings only, not from project or local
  settings. `/config` lists it as "Question auto-continue timeout" (consent-gated).
- **Actual**: `cwf-claude-settings-merge` warns unless `~/.claude/settings.json`
  sets it to `60s`, `5m` or `10m`. The warning never fails a run. Subtest added to
  `t/cwf-claude-settings-merge.t`; sha256 refreshed.
- **Resolved (Step 5)**: the owner's `10m` never fired overnight because Remote
  Control was on. In the 2.1.302 binary the dialog arms its idle timer only when
  there is no screen reader, no `hasExternalRacer`, the session kind is not `bg`, and
  the setting (or env `CLAUDE_AFK_TIMEOUT_MS`) is set; `hasExternalRacer` is true
  when the session has Remote Control (bridge) callbacks. Measured: with `60s`, a
  session with Remote Control never on timed out at 60 s; with it on (and in a
  session where it was switched off part-way) the question stayed open. The same
  is reported upstream (anthropics/claude-code #94372, open; boxlite-ai/agent-tooling
  #83). At the owner's choice the setting warning now ends "While Remote Control
  is on, a question stays open whatever this setting says."
- **Also found**: on idle timeout the tool result carries `afkTimeoutMs`. The text
  returned to the model is "No response after Ns, the user may be away from keyboard.
  Proceed using your best judgment", the opposite of this task's rule.

### Step 5: FR5 probe
- **Actual**: probe `probe-ask` (sha256 `4df9df4f…0440efe`), installed by the owner
  outside the sandbox write set and registered in `.claude/settings.local.json` for
  `PostToolUse` and `PostToolUseFailure`, matcher `AskUserQuestion`. Claude Code
  2.1.302, `askUserQuestionTimeout` `60s`. Per case:

  | Case | Event | Payload shape |
  |---|---|---|
  | answered (option or free text) | `PostToolUse` | `tool_response.answers` holds the reply |
  | timed out, Remote Control never on | `PostToolUse` | `tool_response.afkTimeoutMs: 60000`, `answers: {}` (same in `tool_input`) |
  | timed out, Remote Control on | none | never timed out |
  | declined (Esc) | none | Claude Code ends the turn itself ("interrupted by user") |
  | denied at the prompt | not produced | no permission prompt appeared for the tool |

  `PostToolUseFailure` never fired. `duration_ms` is 0–1 in every case, so it does
  not measure the wait.
- **Outcome**: Step 5a. Only `PostToolUse` is needed, so none of the
  `PostToolUseFailure` plumbing is.

### Step 5a: the stop hook
- **Actual**: `.cwf/scripts/hooks/posttooluse-owner-question-stop`, `0500`,
  registered at `0500`; directives `PostToolUse` / `AskUserQuestion` (the merge
  dry run registers it so). It prints `{"continue":false,"stopReason":…}` when
  `tool_response` carries `afkTimeoutMs` or empty `answers` (unanswered), when the
  payload is not that shape (unrecognised), or when the hook itself fails, CWF::IO
  and JSON::PP included (`require` inside the `eval`). An answer, or another tool,
  prints nothing. `t/posttooluse-owner-question-stop.t`: 9 subtests pass, under
  100 ms.
- **Covers**: the timeout. Declined and denied stop without it. The rule file alone
  covers a timeout while Remote Control is on, which cannot happen in 2.1.302, and
  any other unanswered case.
- **Deviations**: d- said "a crashed hook prints the stop JSON"; the stop JSON is
  printed without JSON::PP so that failing to load it still stops.

### Fixes from review round 96fe34b3015b-1792348226
- security-1: the owner removed the probe's hooks, script and log
  (`probe-cleanup.sh`, 2026-10-19); `.claude/settings.local.json` no longer names
  `cwf-probe` and `~/cwf-probe` is gone.
- security-2 (owner: reword): the warning says a timeout is safe only with the
  question-stop hook registered, which the same command does.
- robustness-2, misalignment-2: the warning reads `$CLAUDE_CONFIG_DIR/settings.json`
  when that is set (as `cwf-active-hours` does), follows a symlinked settings file
  (exempted in `PerlConventions.pm` `%IO_BYTES_EXEMPT`, with the reason), accepts
  `CLAUDE_AFK_TIMEOUT_MS`, and names the file it checked. Four cases added to the
  subtest. improvements-1 went with the rewrite.
- robustness-1: the timing test takes the fastest of 5 runs.
- misalignment-1: `cwf-owner-questions.md` added to `cwf-rules-bundle` in
  `.cwf/install-manifest.json`; new INV-3 in `t/installmanifest-integrity.t` fails
  when a tree's source directory has a file the bundle does not list.
- misalignment-3 (owner: add it): a "Question timeout" bullet in
  `session-hygiene.md` § "Settings chosen at session start".
- Hashes refreshed: the merge helper, `PerlConventions.pm`, the install manifest,
  `session-hygiene.md`.

### Step 6: Validation
- `prove -rQ t/`: 171 files, 3546 tests, PASS (after the round's fixes).
  `cwf-manage validate`: OK.

## Blockers Encountered

- Step 5 needed the owner and fresh sessions; done 2026-10-18.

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

Run key: `a0bca8bf702c-1792392500`

### Security Review

**State**: no findings

Summary: the leftover probe hook and its script are gone, and the timeout warning now says a timeout is safe only with the stop hook this command registers; the wider settings lookup only reads one file, prints nothing from it, and the recorded hashes match

### Best-Practice Review

**State**: no findings

Summary: the timeout warning only reads the owner's settings file (following a symlink), never writes it, and stays silent when the timeout is already set; the new tests cover both outcomes, the timing test takes the fastest of five runs, and none of it departs from the Perl or Claude Code guidance

### Improvements Review

**State**: no findings

Summary: the earlier one-path loop is now a plain assignment; the fixes reuse the existing byte-read helper, its exemption table, the manifest test and the test fixtures, and the config-directory lookup is only a second copy of the one in the active-hours helper, too few to justify a shared helper

### Robustness Review

**State**: no findings

Summary: the question-timeout warning now checks CLAUDE_CONFIG_DIR, the environment variable and a symlinked settings file without any path able to fail install, and the hook timing test takes the fastest of five runs, so both earlier robustness concerns are resolved

### Misalignment Review

**State**: no findings

Summary: last round's gaps are closed; the new rule is in the install manifest with a test that catches unlisted rule files, the timeout warning now checks CLAUDE_CONFIG_DIR first as cwf-active-hours does, and the symlink-following read is exempted with its reason

## Status
**Status**: Finished
**Next Action**: Step 8 fix round
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Rule file, 17 short-form sites, drift test, stop hook and settings-merge warning shipped; round 1's eight findings applied, fix round clean.

## Lessons Learned
On a timeout `PostToolUse` fires with `afkTimeoutMs` set and empty `answers`; `PostToolUseFailure` is not involved.
