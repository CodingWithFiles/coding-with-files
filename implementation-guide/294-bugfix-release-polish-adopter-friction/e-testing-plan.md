# release polish adopter friction - Testing Plan
**Task**: 294 (bugfix)

## Task Reference
- **Tracker ID**: internal-294
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/294-release-polish-adopter-friction
- **Template Version**: 2.2
- **Review Anchor**: 34222576e9d240a6cd367dad4152da35368b4c82

## Goal
Show each of AC1–AC7 in `b-requirements-plan.md` with an automated test in `t/`. Write
each test first and see it fail.

## Test Strategy
### Test Levels
- **Unit**:
  - `status_percent` and `state_done` (`t/task-state.t`);
  - `atomic_write_text` and `atomic_write_json` (`t/artefacthelpers.t`);
  - the pool templates (`t/status-terminality.t`);
  - the shared rules (`t/reviewer-report-contract.t`).
- **Integration (subprocess)**: `cwf-checkpoint-commit` run against a throwaway git repo,
  using the fixture pattern of `t/checkpoint-commit-staging.t`. Also `best-practice-resolve`
  (`t/best-practice-resolve.t`) and the aggregators (`t/status-aggregator-walker.t`).
- **System**: `prove -r t/` and `cwf-manage validate` on the branch.

### Test Coverage Targets
- Every FR has at least one test that fails before its change.
- Every refusal path in D1 asserts **no side effect**: the wf Status, `.cwf/task-stack`
  and HEAD are unchanged.
- Regression: the full suite stays green, and existing aggregator outputs are unchanged.

## Test Cases
### Functional Test Cases

**D1 — attribution and wrap.** These go in a new file, `t/checkpoint-commit-attribution.t`,
which reuses the `t/checkpoint-commit-staging.t` fixture shape: a temporary repo, a task,
a phase file and a pushed task stack.
- **TC-A1 valid attribution**
  - Given a fixture task at phase `a`.
  - When it runs `cwf-checkpoint-commit 1 a 'why' --co-developed-by='Test Model test-model'`.
  - Then it exits 0. HEAD's message ends `\n\nCo-developed-by: Test Model test-model`,
    that is the only line of the final paragraph, and it carries no `Co-Authored-By` and
    no `Signed-off-by`.
- **TC-A2 option placement**: the option before the positionals, and the
  `--co-developed-by X` spaced form, both succeed with the same message.
- **TC-A3 refusals (table-driven)**: for each attribution value or argv shape below the
  helper exits 1, stderr names `--co-developed-by` (or the unknown option), and the wf
  Status, `.cwf/task-stack` contents and HEAD are byte-identical to before:
  - option missing;
  - `"Test Model test-model\n"` (trailing LF);
  - `"Test\rModel x"` (CR);
  - `'Claude <noreply@anthropic.com>'`;
  - `'Model $x y'`;
  - `"Mo'del x"`;
  - `'Model'` (no id token);
  - `'Model  x'` (double space);
  - a 101-character value;
  - `--co-developed-by=` (empty);
  - `--codeveloped-by=X`;
  - `--co-developed-by-x=X` (no abbreviation);
  - two positionals only.
- **TC-A4 dash-leading why**: a why-text `"- bullet one\n- bullet two"` succeeds, and both
  bullet lines appear in the body unchanged.
- **TC-A5 `--` terminator**: `-- 1 a '--odd why'` together with the option succeeds, and
  the body contains `--odd why`.
- **TC-A6 wrap**. Every body line is ≤72 characters except a lone unbreakable token.
  Inputs:
  - (a) one 200-character prose line, which wraps into several lines;
  - (b) a multi-paragraph why, whose blank line survives;
  - (c) a non-ASCII why (`é` and `—` near column 72), wrapped by characters, not bytes;
  - (d) four spaces of indent followed by an 80-character URL, which gives one line, no
    blank piece, and termination;
  - (e) a double space straddling column 72, which leaves no trailing whitespace;
  - (f) a why ending in blank lines, which leaves exactly one blank line before the
    trailer;
  - (g) a why line `Signed-off-by: X <x@y>`, which is not in the final paragraph, so
    `git interpret-trailers --parse` on the message yields only the `Co-developed-by`
    trailer.

**D1 — shipped text (AC1 grep).** This goes in `t/checkpoint-commit-attribution.t`.
- **TC-A7**: across `git ls-files -z -- .cwf .claude/skills .claude/agents`, no line
  matches `Co-Authored-By:`. No `Co-developed-by:` line names a concrete model, meaning it
  matches `Co-developed-by:\s*(Claude|GPT|Gemini)\b`. The placeholder
  `<AI-Model-Name> <model-id>` is allowed.

**D2 — templates.** This goes in `t/status-terminality.t`, as a new block reusing
`@templates`.
- **TC-T1**: for every pool template, no trimmed table cell, and no
  `**Result**/**Verdict**/**Outcome**:` value, equals case-insensitively `PASS`, `FAIL`,
  `✓`, `✔`, `✅` or `[x]`. It must be red before the D2 cell change and green after.

**D3 — shared rule.** This goes in `t/reviewer-report-contract.t`, as a new pair in the
`%want` table.
- **TC-R1**: `cwf-agent-shared-rules.md` contains the `## Files you may not create`
  heading, a "no file" clause and the word "advisory". It must be red before the section
  is added. The existing TC-C2 (every agent links the shared rules) keeps passing.

**D4 — encoding.** These go in `t/artefacthelpers.t` and `t/best-practice-resolve.t`.
- **TC-E1 croak**: `atomic_write_text($p, "caf\x{e9} \x{2014}", mode => 0600)` dies,
  matching `not bytes`. Neither `$p` nor any temp file in its directory exists afterwards.
  `$SIG{__WARN__}` collects nothing.
- **TC-E2 bytes pass**: `Encode::encode('UTF-8', "caf\x{e9} \x{2014}")` writes exactly
  those octets.
- **TC-E3 ASCII golden**: the same file written before and after the change has identical
  bytes for the ASCII content, so NFR5 holds.
- **TC-E4 json round trip**: `atomic_write_json($p, { k => "caf\x{e9} \x{2014}" })`. The
  file's bytes are valid UTF-8 containing `c3 a9` and `e2 80 94`.
  `JSON::PP->new->utf8->decode` of the raw bytes returns the original string, the same
  reader shape as `WarningBaseline`/`PhaseSetHistory`.
- **TC-E5 json ASCII unchanged**: an ASCII-only `atomic_write_json` output is
  byte-identical to the pre-change encoder's output.
- **TC-E6 best-practice-resolve**: in a fixture corpus, a tag or path containing `é` and
  `—`. The output file is correct UTF-8 and stderr has no `Wide character`.
- **TC-E7 regression**: `t/plan-mechanical-check.t`'s existing non-ASCII case passes
  unchanged.

**D5 — status lookup.** These go in `t/task-state.t`, `t/workflowfiles.t` and
`t/status-aggregator-walker.t`.
- **TC-S1**: `status_percent` of `undef`, `''` and `'Gibberish'` each returns `undef`,
  with no warning.
- **TC-S2**: `status_percent('finished')` is 100, and `'in progress'` is 25 (case policy).
- **TC-S3**: `status_percent('Backlog')` is `0` and defined, so recognised-at-0 is
  distinguishable from unknown.
- **TC-S4**: `state_done` on a task whose phases are `Finished`, `Finished` and
  `Gibberish` gives the same number as `Finished`, `Finished` and `Backlog`. Progress does
  not rise.
- **TC-17 (rewritten)**: `state_done` on a task where every phase is `Gibberish` is
  `undef`, with no shim. The non-vacuity check stays.
- **TC-S5**: `git grep -n status_to_percent -- .cwf t` returns nothing. `t/workflowfiles.t`
  loads without the symbol.
- **TC-S6 aggregator warning**: v2.0 and v2.1 both emit the `Unknown status` warning for a
  `Gibberish` phase, and neither emits it for a configured custom `Deferred: 0` status
  (fixture config). The existing walker assertions at `:289,314` still pass.
- **TC-S7 aggregator output**: the JSON for a fixture tree of recognised statuses is
  byte-identical before and after.

### Non-Functional Test Cases
- **Security**: TC-A3 (injection, metacharacters, CR/LF, overlong, refusal before any side
  effect), TC-A6g (trailer forgery through the why-text), TC-E1 (fail-closed write).
  A Step 6 check: `git diff 879ae074 -- .claude/agents .claude/settings.json` shows no
  `tools:` or allow-entry change.
- **Usability**: TC-A3 asserts the refusal is one line and names the option and form.
- **Reliability**: TC-A3's unchanged-state assertions; TC-E1's leftover-file check; TC-S4.
- **Performance**: not applicable (NFR1: constant cost).

## Test Environment
### Setup Requirements
- Throwaway git repos come from the existing `t/` fixture helpers. A test never writes
  into the live scratch directory or the live tree.
- `PERL5OPT=-CDSLA` is already set in the environment. `prove -r t/` runs bare.
- Fixture helper invocations use `--co-developed-by='Test Model test-model'`.

### Automation
- `prove -r t/` covers everything. There is no CI; the suite is run before every
  checkpoint and at g.

## Validation Criteria
- [ ] Every TC above is written and seen red before its fix, except the regression TCs
      (E3, E5, E7, S7), which are green both sides by design.
- [ ] `prove -r t/` is green.
- [ ] `cwf-manage validate` is OK, with no sha256 mismatch beyond this task's refreshed
      entries.
- [ ] The AC1 grep (TC-A7) is clean.
- [ ] There is no agent `tools:` or `permissions.allow` diff against the baseline.

## Decomposition Check
- [ ] **Time**: >1 week? No
- [ ] **People**: >2? No
- [x] **Complexity**: 3+ concerns? Yes — five fixes, each with its own TC group
- [ ] **Risk**: isolation needed? No
- [x] **Independence**: Yes

No subtasks (see `a-task-plan.md`).

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned TCs pass; four more added at review (A1b, A8, A9, U1b).

## Lessons Learned
Tests added with a review fix need the same red-first evidence as planned ones; plan a mutation check for them.
