# release polish adopter friction - Implementation Plan
**Task**: 294 (bugfix)

## Task Reference
- **Tracker ID**: internal-294
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/294-release-polish-adopter-friction
- **Template Version**: 2.1
- **Review Anchor**: 696502d113e6b1ea1d2558aebbd4bbb4ae84c7fa
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Carry out D1–D5 of `c-design-plan.md` as small, separately testable changes, test first
for each, and keep the hash manifest in step.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` (D1):
  - Getopt::Long parse and attribution allowlist, ahead of every gate;
  - usage line;
  - per-line 72-character wrap;
  - `Co-developed-by:` trailer from the option.
- `.cwf/docs/skills/checkpoint-commit.md` (D1): the script form gains
  `--co-developed-by='<AI-Model-Name> <model-id>'`. A rule says where the values come from
  (the model's own name and id, as its system prompt states them; ask the owner if
  unknown). The manual procedure's trailer becomes the placeholder.
- `.cwf/docs/skills/retrospective-extras.md` (D1): lines 93 and 167 use the placeholder,
  plus one sentence citing the `checkpoint-commit.md` rule.
- `.cwf/lib/CWF/TaskState.pm` (D1, D5):
  - POD line 3445 becomes the prose credit;
  - `status_percent` handles undef/empty, returns undef for unrecognised, and its POD is
    updated;
  - `state_done` gets the two-step undef/`// 0` handling at line 291.
- `.cwf/templates/pool/g-testing-exec.md.template` (D2): the line 29 Status cell changes
  from `PASS` to `...`.
- `.cwf/docs/skills/cwf-agent-shared-rules.md` (D3): a new `## Files you may not create`
  section.
- `.cwf/lib/CWF/ArtefactHelpers.pm` (D4):
  - the bytes contract in the `atomic_write_text` header comment;
  - the `utf8::downgrade` assertion;
  - `atomic_write_json` gains `->utf8`.
- `.cwf/scripts/command-helpers/best-practice-resolve` (D4): `Encode::encode('UTF-8', …)`
  at the line 158 call.
- `.cwf/lib/CWF/WorkflowFiles.pm` (D5): delete `status_to_percent`, `%DEFAULT_STATUS_MAP`,
  `$_status_map_cache` and the export.
- `.cwf/lib/CWF/StatusAggregator/Core.pm`, `.cwf/scripts/command-helpers/status-aggregator-v2.0`,
  `.cwf/scripts/command-helpers/status-aggregator-v2.1` (D5): the warning condition becomes
  `!defined $pct && $status ne 'Unknown'`, then `$pct //= 0`. Every output site gets
  `// 0`.

### Supporting Changes
- `.cwf/security/script-hashes.json`: refresh sha256 for every hashed path above. That is
  cwf-checkpoint-commit, best-practice-resolve, both status-aggregators,
  checkpoint-commit.md, retrospective-extras.md, cwf-agent-shared-rules.md,
  CWF::TaskState, CWF::WorkflowFiles, CWF::ArtefactHelpers and CWF::StatusAggregator::Core
  (plan-time disclosure per `.cwf/docs/conventions/hash-updates.md`). Run the per-file
  pre-refresh `git log` check first.
- Tests updated to pass the new option: `t/checkpoint-anchor.t`,
  `t/checkpoint-commit-staging.t`, `t/closure-gate.t`, `t/phase-set-consumers.t`,
  `t/subtask-gate.t`, `t/taskstack-end.t`.
- `t/workflowfiles.t`: remove the `status_to_percent` import (line 16) and the subtests at
  lines 42–58.
- `t/task-state.t:321–367`: rewrite TC-17 against a real unrecognised status, dropping its
  shim (Step 5).
- New and extended tests are listed in `e-testing-plan.md`. Files: the helper's attribution
  and wrap tests, a verdict-token block in `t/status-terminality.t`, a shared-rules
  assertion, `atomic_write_text` non-ASCII cases, and `status_percent` undef cases.
- `BACKLOG.md` / `CHANGELOG.md` through `backlog-manager retire` (FR16), in the
  retrospective.

- **Deletes**: status_to_percent

## Implementation Steps
### Step 0: Baseline
- [ ] `prove -r t/` green on the branch before any edit (the suite was green after the
      Task 293 permission clamp).
- [ ] Record the pre-refresh `git log` per hashed path.

### Step 1: D1 — attribution and wrap
- [ ] Write the failing tests first (the e-plan's D1 cases). The negative cases are
      required: a value ending in LF, one containing CR, one containing `@`, `<`, `>` or
      `$`, one over 100 characters, a misspelt `--` option, and a missing option. Each
      must exit 1 with the wf file's Status, `.cwf/task-stack` and HEAD unchanged. One
      positive case: a why-text whose first line is `- bullet`.
- [ ] `cwf-checkpoint-commit`:
  - `use Getopt::Long qw(GetOptions)`, and
    `Configure('no_ignore_case','no_auto_abbrev','prefix_pattern=--')`. With
    `prefix_pattern=--`, a why-text starting with a single `-` (a Markdown bullet) stays
    positional, while a `--` misspelling is still refused by name; the robustness
    reviewer tested both. `GetOptions('co-developed-by=s' => \$attr)`; a false return is a
    usage error: exit 1.
  - `@ARGV == 3` after parsing, else usage: exit 1.
  - The attribution must be defined, at most 100 characters, and match the D1 allowlist
    regex anchored `\A…\z` (never `^…$`, which admits a trailing newline from `@ARGV`;
    see the script's own comment at lines 27–29), else one line naming the option and the
    form: exit 1. All of this happens before `phase_is_gated`.
  - `wrap_why($why)`: split on `\n`, and for each line:
    - while it is longer than 72 characters, break at the last run of spaces at or before
      column 72 that lies **after the line's first non-space character**;
    - the break consumes that whole run of spaces, and every emitted piece is
      right-trimmed;
    - with no such space, the rest of the line is "a word wider than 72" and stands alone
      (it always advances, and never emits a whitespace-only piece).

    Finally strip trailing blank lines.
  - `$msg = "Task …: Complete … phase\n\n" . wrap_why($why) . "\n\nCo-developed-by: $attr"`.
- [ ] Docs: `checkpoint-commit.md` (script form, values rule, manual trailer);
      `retrospective-extras.md` lines 93 and 167; the TaskState POD line.
- [ ] Update the six test files' helper invocations to pass
      `--co-developed-by='Test Model test-model'`.
- [ ] Restore the script to its recorded mode (ceiling); refresh hashes.

### Step 2: D2 — template cell
- [ ] Add the verdict-token block to `t/status-terminality.t` (red against the current
      template), then change the cell to `...` (green).

### Step 3: D3 — shared rule
- [ ] Test first: add a regex/label pair to the existing `cwf-agent-shared-rules.md`
      entry in `t/reviewer-report-contract.t`'s `%want` table (line 309). It asserts the
      section heading and its "no file anywhere" clause. See it fail.
- [ ] Add `## Files you may not create` to `cwf-agent-shared-rules.md` (green). Its content:
  - it is advisory, and agent-scope is the enforcing control;
  - create, modify or delete no file anywhere;
  - a check that needs a file experiment is "A check you could not perform".
- [ ] Refresh the hash.

### Step 4: D4 — encoding contract
- [ ] Failing tests first:
  - the `atomic_write_text` wide-char croak, leaving no target file and no temp file;
  - an `atomic_write_json` non-ASCII round trip through the real reader
    (`WarningBaseline`/`PhaseSetHistory`-style `JSON::PP->new->utf8->decode`);
  - the `best-practice-resolve` non-ASCII tag (e-plan).

  `read_json_file` is deliberately **not** changed. It never reads an `atomic_write_json`
  output. Its callers (`cwf-claude-settings-merge`, `cwf-apply-artefacts`,
  `task-workflow.d/delete`) depend on its octet-transparent decode, recorded as conforming
  in D4. Adding `->utf8` there would decode those octets into characters, and their
  writes would then trip the new wide-character assertion.
- [ ] ArtefactHelpers: the comment, the assertion, `->utf8`.
- [ ] best-practice-resolve: `use Encode ();` and encode at the call.
- [ ] Restore modes; refresh hashes.

### Step 5: D5 — one lookup
- [ ] Failing tests first:
  - `status_percent(undef|''|'Gibberish')` is undef with no warning;
  - case-variant mapping;
  - `state_done` with one unrecognised status among recognised ones (unchanged).

  The all-unrecognised case is covered by rewriting **TC-17** (`t/task-state.t:321–367`)
  to use a real `**Status**: Gibberish` fixture in place of its `local
  *CWF::TaskState::status_percent` shim. Its comment shrinks to one or two lines, and its
  non-vacuity check stays. No separate duplicate test.
- [ ] TaskState: `status_percent` and its POD. In `state_done`, `:291–297` is replaced as
      a block: the `grep { defined }` line, the comment at `:293–296` and the now-dead
      `return undef unless @percentages` at `:297`. The new block is the two-step shape
      below. The comment is rewritten onto the new `return undef unless grep { defined }`
      line: it fires only when no status is recognised.
- [ ] Aggregators and Core: the warning condition and `// 0` sites.
- [ ] WorkflowFiles deletion and the `t/workflowfiles.t` edits.
- [ ] `git grep -n status_to_percent -- .cwf t` finds nothing live (design-alignment
      removal check).
- [ ] Restore modes; refresh hashes.

### Step 6: Whole-task validation
- [ ] `prove -r t/` green.
- [ ] `.cwf/scripts/cwf-manage validate` OK. Clamp any permission drift on sight; surface
      any sha256 mismatch.
- [ ] Run the AC1 grep for `Co-Authored-By:` and for a model name in a `Co-developed-by:`
      line across `.cwf/`, `.claude/skills/` and `.claude/agents/`.
- [ ] No `tools:` line or `permissions.allow` entry differs from the baseline
      (`git diff 879ae074 -- .claude/agents .claude/settings.json` shows no tool or allow
      change).

## Code Changes
### Before (`cwf-checkpoint-commit:20-25, 137`)
```perl
unless (@ARGV == 3) {
    warn "Usage: $PROG <task-id> <phase-letter> <why-message>\n";
    exit 1;
}
...
my $msg = "...\n\n$why\n\nCo-developed-by: Claude Opus 4.6 <noreply\@anthropic.com>";
```

### After (shape)
```perl
Getopt::Long::Configure('no_ignore_case', 'no_auto_abbrev', 'prefix_pattern=--');
my $attr;
GetOptions('co-developed-by=s' => \$attr) && @ARGV == 3 or usage();
valid_attribution($attr) or refuse_attribution($attr);    # exit 1, before any gate
...
my $msg = "...\n\n" . wrap_why($why) . "\n\nCo-developed-by: $attr";
```

### Before / After (`TaskState::state_done:291`)
```perl
my @percentages = grep { defined $_ } map { _is_closed($_) ? 100 : status_percent($_) } @statuses;
```
```perl
my @percentages = map { _is_closed($_) ? 100 : status_percent($_) } @statuses;
return undef unless grep { defined } @percentages;   # nothing recognised: unknown
@percentages = map { $_ // 0 } @percentages;          # unrecognised scores 0, never lifts MIN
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

## Decomposition Check
- [ ] **Time**: >1 week? No
- [ ] **People**: >2? No
- [x] **Complexity**: 3+ concerns? Yes — five fixes, one step each
- [ ] **Risk**: isolation needed? No
- [x] **Independence**: Yes

No subtasks, for the reason in `a-task-plan.md`. Each step is independently green.

## Plan Review — implementation

Plan revision reviewed: `1f0e576fbafc1c5d81e881ec3c402e91ec55c084`
Run key: `1f0e576fbafc-1791118816`

### Security Review

**State**: findings

Summary: the attribution regex anchoring, refusal-before-side-effect and wide-character croak are left to an e-plan that is still a stub, so no negative test is required yet for a trailing-newline value or for the task stack staying unchanged

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/implementation/1f0e576fbafc-1791118816/security.md`

### Best-Practice Review

**State**: findings

Summary: one step adds the shared-rules section before the test that asserts it, so that test is never seen to fail; elsewhere the plan follows the Perl and Claude Code sources (Getopt::Long, strict UTF-8 encode, test first)

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/implementation/1f0e576fbafc-1791118816/best-practice.md`

### Improvements Review

**State**: findings

Summary: plan adds a new all-statuses-unrecognised test duplicating TC-17 while keeping that test's now-obsolete status_percent shim, and its state_done rewrite leaves the old return-undef-on-empty line and comment dead

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/implementation/1f0e576fbafc-1791118816/improvements.md`

### Robustness Review

**State**: findings

Summary: the new option parser rejects any commit why-text beginning with a dash such as a bullet list (fix by recognising only double-dash options), and the 72-column wrap can split inside leading indentation, emitting blank or non-advancing pieces

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/implementation/1f0e576fbafc-1791118816/robustness.md`

### Misalignment Review

**State**: findings

Summary: atomic_write_json gains ->utf8 but its paired read_json_file in the same module still decodes raw bytes without ->utf8, so non-ASCII written by one reads back mojibaked by the other; the shared-rules section test should extend the existing assertion table rather than add a separate TC

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/implementation/1f0e576fbafc-1791118816/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 0–6 executed in order; one file (`cwf-claude-settings-merge`) added at review.

## Lessons Learned
The planned hash-refresh set should be re-derived after review fixes, not only at Step 6.
