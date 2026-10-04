# release polish adopter friction - Design
**Task**: 294 (bugfix)

## Task Reference
- **Tracker ID**: internal-294
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/294-release-polish-adopter-friction
- **Template Version**: 2.1
- **Review Anchor**: a54252bfa2f2e5db99ae9f22dfb2a1eb0def8fe7
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Choose the means for each of the five fixes in `b-requirements-plan.md`, preferring the
smallest change that meets it.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### Architecture Choice
- **Decision**: five independent local fixes. No new module, helper or abstraction.
- **Rationale**: each defect is local to one helper, one template, one doc or one lookup.
  The only cross-cutting concern (item 4) is settled by stating a contract and fixing the
  two non-conforming callers, not by restructuring.
- **Trade-offs**: none of note. Each fix is reversible on its own.

### D1 — Item 1: attribution as a required `--co-developed-by=` option (FR1–FR5)
- **Spelling** (owner decision, Task 289.1):
  `--co-developed-by='<AI-Model-Name> <model-id>'`.
- **Parsing:** core `Getopt::Long`, configured `no_ignore_case no_auto_abbrev` with the
  default permute mode, as `cwf-markdown-reader` and `cwf-record-code-review-disposition`
  already do. The option may appear anywhere among the three positionals, and both
  `--co-developed-by=X` and `--co-developed-by X` work. `--` ends option parsing, so a
  why-text starting with `--` can still be passed. An unknown option (a misspelling) is
  refused by name, not reported as a positional-count error. `CWF::Options` is not used:
  it takes one positional.
- **Validation** (NFR4), applied straight after parsing, before the subtask gate, the
  closure gate and `end_guard`, so before every side effect (NFR5, task-stack pop
  included):
  - the whole value matches
    `\A[A-Za-z0-9._()-]+(?: [A-Za-z0-9._()-]+)* [A-Za-z0-9][A-Za-z0-9._:-]*\z` under
    `/aa`;
  - and it is no longer than 100 characters.

  That gives one or more name tokens, then the model id, with single spaces only. It is an
  allowlist, so every C0 control, CR, LF, DEL, `'`, `"`, `$`, `` ` ``, `;`, `\`, `|`, `&`,
  `<`, `>` and `@` is refused by construction. The old `<noreply@…>` shape cannot pass.
- **Exit codes:** every usage error exits **1**, the code the script already uses for a
  wrong positional count and a bad phase letter. That covers a missing option, an invalid
  value, an unknown option and a wrong count. 3 and 4 keep their gate meanings. The
  refusal is one line naming the option and the expected form.
- **Usage string:** `cwf-checkpoint-commit:21` becomes
  `Usage: $PROG <task-id> <phase-letter> <why-message> --co-developed-by='<AI-Model-Name> <model-id>'`.
- **Message**: `"Task N: Complete <phase> phase\n\n<wrapped why>\n\nCo-developed-by: <value>"`.
  The trailer is always the sole content of the final paragraph, so git's trailer parser
  reads only it (FR4).
- **Wrap** (FR4): hard-wrap each why-text line independently at 72 characters on spaces.
  Existing line and paragraph breaks are kept, and lists survive. A word wider than 72
  stands alone on its own line. Width is `length` on the decoded string: `@ARGV` is
  decoded under `PERL5OPT=-CDSLA`, so this counts characters. No reflow, which is simpler
  and changes nothing the author laid out deliberately. Trailing whitespace is trimmed and
  a why-text ending in blank lines is trimmed, so the blank line before the trailer is
  exactly one. Core `Text::Wrap` was considered and rejected. It needs three package
  globals set (`$columns = 73`, `$huge = 'overflow'`, `$unexpand = 0`, because by default
  it turns runs of spaces into tabs). A per-line loop of a few lines is clearer.
- **Where the model learns its own name** (FR5): the harness system prompt states the
  model name and exact model id. `checkpoint-commit.md` tells the model to pass those
  verbatim, and if it does not know them, to ask the owner rather than guess. The helper
  cannot know the caller and does not try.
- **Other shipped sites** (FR3, owner-widened):
  - `checkpoint-commit.md`: the script form gains the option; the manual procedure's
    trailer becomes `Co-developed-by: <AI-Model-Name> <model-id>`.
  - `retrospective-extras.md:93,167`: same placeholder, plus one sentence pointing at the
    `checkpoint-commit.md` rule for where the values come from.
  - `TaskState.pm:3445`: the POD `Co-Authored-By:` line becomes the prose credit
    "Co-developed with Claude Sonnet 4.5." It keeps the historical credit and drops the
    forbidden trailer form.
  - No `.claude/skills/*/SKILL.md` documents the invocation; each links
    `checkpoint-commit.md`. So no skill edit is needed, and none is possible in this
    sandbox (`.claude/skills` is write-denied).
  - Left alone: `TaskContextInference.pm:845` (a POD author line, not commit text or a
    trailer) and `docs/conventions/commit-messages.md`'s examples (maintainer-only, not
    shipped, and illustrating the form).
- **Rejected**: an environment variable, or reading the model from config. Either makes
  attribution silently stale again, which is the defect.

### D2 — Item 2: the placeholder Status cell reads `...` (FR6)
- `g-testing-exec.md.template:29`'s `PASS` becomes `...`, matching every other
  placeholder cell in the same row. A scan of the pool found no other verdict token. The
  only other hit is the word "FAILS" in a comment in `b-requirements-plan.md.template:18`,
  which is prose.
- Guard: a further block in the existing pool-hygiene test `t/status-terminality.t`
  (lines 23–49 already glob `.cwf/templates/pool/*.md.template`), reusing its template
  list. No parallel scanner. For every table row (a line starting `|`), every trimmed cell
  must not equal, case-insensitively, `PASS`, `FAIL`, `✓`, `✔`, `✅` or `[x]`. The same
  applies to the value of every `**Result**:`/`**Verdict**:`/`**Outcome**:` field.

### D3 — Item 3: a configuration control already exists; the prose rule forbids file creation outright (FR7–FR8a)
- **FR8a finding (configuration first):** a configuration control already exists.
  `agent-scope` (`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`) judges every bounded
  reviewer's `Bash` against an allow-on-match, fail-closed set. It is `enforce` by
  default and armed by install. It refuses any command carrying redirection, composition
  or substitution before consulting the allowlist, and the shipped permits are read-only
  shapes (`cwf-markdown-reader`, `wc -l`, …). The Task 254 scaffolding (`t.pl`,
  `mkdir 'g test/dir'`) is refused on an armed host. The residual gap is a host where
  agent-scope is `observe`, `off` or inert, plus any future permit that writes.
- **Decision:** the prose rule covers that residue and says the stronger, simpler thing:
  **a reviewer creates, modifies and deletes no file anywhere.** A hypothesis that needs a
  file-based experiment is "a check you could not perform". That section already exists
  in `cwf-agent-shared-rules.md`: report it, name the capability needed, never fall back
  to a read not performed.
- **Why this instead of "write under scratch" (FR7's second and third bullets, FR8):**
  - Under an armed agent-scope a scratch write is just as refused as a worktree write.
    Making the scratch rule followable would need a write permit, which FR8a forbids this
    task to add.
  - A no-write rule has no sibling-input overwrite surface (the security finding) and no
    path-discovery surface (`$TMPDIR`).
  - FR7's outcome (nothing created in the working tree) is met. Its "own subdirectory
    under scratch" clause is met vacuously, because nothing is created. FR8's
    tmp-paths.md citation is not needed: the rule names no location.
- **Cost, stated:** a reviewer on an unarmed host loses file-based experiments, which the
  Task 254 backlog entry called good work. That is a capability cut on hosts where
  agent-scope is not enforcing. It is surfaced to the owner at plan review. If the owner
  wants experiments back, the shape is a dedicated scratch permit and its own task,
  because it widens agent-scope.
- **Placement:** one new section, `## Files you may not create`, in
  `.cwf/docs/skills/cwf-agent-shared-rules.md`, binding every agent (FR7). Its first line
  says it is advisory and that agent-scope is the enforcing control. No agent definition
  and no `tools:` line changes (FR8a prohibition, restated: no `tools:` grant or
  `permissions.allow` change).

### D4 — Item 4: `atomic_write_text` stays a BYTES contract, stated at the sub and asserted (FR9–FR10)
- **Caller census** (21 production calls):
  - **19 already pass bytes**, of which 7 encode explicitly (Backlog, TaskState,
    alignment-resolve, plan-mechanical-check, ReviewCapture, ReportPreserve header,
    security-review-changeset block).
  - **2 pass text**: `best-practice-resolve:158` (`render(\@matched)`, built from decoded
    tags and paths, never encoded — a live latent garbling bug) and `atomic_write_json`
    (`ArtefactHelpers.pm:52`, JSON::PP without `->utf8`; it serves PhaseBaseline and
    PhaseSetHistory, both of which read back with `->utf8->decode`).

  The bytes-passing sites are: ArtefactHelpers:448/458/536, ReviewCapture:424,
  TaskStack:569, Backlog:480, ReportPreserve:247, TaskState:3015, cwf-manage:674,
  plan-round-resolve:1088, alignment-resolve:318, cwf-claude-settings-merge:716,
  plan-mechanical-check:147, cwf-apply-artefacts:544/625/892/1307/1308 and
  security-review-changeset:727. No call is unclassified.
- **Why bytes, not text:** a text contract would double-encode the 19 conforming callers,
  7 of them explicitly. A bytes contract needs 2 fixes. This is option (a) in the backlog
  entry, taken deliberately.
- **Changes** (four, after review):
  1. `atomic_write_text`'s header comment states the contract: `$blob` is octets; the
     caller encodes; a string with a code point above 0xFF is a caller bug.
  2. An assertion at the top of `atomic_write_text`: `utf8::downgrade(my $copy = $blob, 1)`
     fails only when `$blob` holds a code point above 0xFF, which can never be valid
     octets. It then croaks
     `[CWF] ERROR: atomic_write_text: content for <path> is not bytes; encode it first`.
     This turns the silent `Wide character` warning plus mangled file into a loud caller
     error. Characters in the 0x80–0xFF range cannot be told apart from octets, so that
     residue stays the caller's responsibility, as now.
  3. `best-practice-resolve`: `Encode::encode('UTF-8', render(...))` at the call, the
     `plan-mechanical-check` pattern.
  4. `atomic_write_json`: `JSON::PP->new->utf8->pretty->indent_length(2)->canonical`.
     Octets out, symmetric with both readers' `->utf8->decode`. Byte-identical for ASCII
     (NFR5).
- **Left as is, recorded:** `ReviewCapture.pm:397`'s flag-conditional
  `utf8::encode($octets) if utf8::is_utf8($octets)` is kept, and it is correct.
  - Under a UTF-8 locale, `-CS` decodes STDIN, so the report string is flagged and gets
    encoded.
  - Under a C/POSIX locale (`-CDSLA`'s `L` makes `-CS` locale-dependent), STDIN arrives as
    octets. JSON::PP without `->utf8` yields unflagged octet "characters", which must pass
    through unchanged.

  An unconditional encode would double-encode every non-ASCII report in the second case,
  and would change the bytes the Task 281 capture digest covers. (This was proposed in the
  first draft and withdrawn at review.) Also left as is: `cwf-claude-settings-merge` and the two `cwf-apply-artefacts`
  manifest paths carry raw octets as Latin-1 "characters" (non-`utf8` JSON::PP decode of
  `:raw` input). That is byte-transparent and conforming under the bytes contract, and
  stays correct as long as no decoded text is merged in.

### D5 — Item 5: `status_percent` survives and returns undef for unrecognised (FR12–FR15)
- **Delete** `CWF::WorkflowFiles::status_to_percent`. That covers its `%DEFAULT_STATUS_MAP`,
  its `$_status_map_cache`, its `@EXPORT_OK` entry, its two subtests in `t/workflowfiles.t`
  (lines 42–58), and its name in that file's `use_ok` import list (line 16). It has no
  production caller. The removal follows the checklist in
  `docs/conventions/design-alignment.md`: a repo-wide grep for the symbol must find no
  live reference after the change.
- **`CWF::TaskState::status_percent`**:
  - an undef or empty argument returns undef, with no `lc(undef)` warning;
  - exact match, then case-insensitive match (unchanged, now documented in POD);
  - otherwise return `undef`, not `0`. POD is updated to say undef means unrecognised and
    `0` means recognised-at-0%.
- **Callers** — every caller is updated so recognised output is byte-identical and
  unrecognised still scores 0 (FR15: aggregate progress never rises):

  | Caller | Change |
  |---|---|
  | `TaskState.pm:291` (`state_done`) | Map without `// 0`. Then `return undef unless grep { defined } @pcts` (no status recognised: unknown, the existing TC-17 contract, `t/task-state.t:341–367`, which is now reachable for real). Then `@pcts = map { $_ // 0 } @pcts`, so an unrecognised status among recognised ones scores 0 in the MIN, exactly as today, and progress never rises. The `grep { defined }` filter is replaced by those two lines. TC-17's comment at `t/task-state.t:321–340`, which says `status_percent` "NEVER returns undef", is reworded to the new contract. |
  | `.cwf/lib/CWF/StatusAggregator/Core.pm:63`, `status-aggregator-v2.0:109`, `status-aggregator-v2.1:205–214` | All three unknown-status warnings test `!defined $pct && $status ne 'Unknown'`, replacing the `$pct == 0` / `defined($pct) && $pct == 0` name-list heuristics. Then `$pct //= 0`. v2.1 is included explicitly: `.cwf/docs/skills/plan-review.md:97` relies on that warning to catch an injected `**Status**:` line. `t/status-aggregator-walker.t:289,314` must keep passing for both versions. |
  | `Core.pm:111`, `v2.0:197`, `v2.1:333` | `// 0` before the value enters the output structure, so the JSON and markdown are unchanged. |

  - **Behavioural changes, stated:**
    - A project-configured status worth 0% that is not in the old hardcoded exclusion
      lists (for example a custom `Deferred: 0`) no longer draws a false "unknown status"
      warning. The warning now fires exactly for unrecognised statuses. Only stderr
      changes; no percentage does.
    - A task where **no** phase status is recognised gets `state_done` = undef (unknown)
      instead of 0. That is the outcome the existing comments and TC-17 already describe,
      and every caller handles undef (see `state_achievable`'s contract). It is not a rise
      in progress.
    - A status configured as JSON `null` in `workflow.status-values` is treated as
      unrecognised: it scores 0 among recognised statuses and draws the warning. Today it
      is dropped from the MIN, which can raise progress. That is the FR15 hazard, now
      closed.
  - **Not in scope, recorded:** `Core::aggregate` and `Core::get_workflow_status` have no
    production caller; only `t/statusaggregator.t` uses them. Deleting them is the existing
    backlog entry "Delete the never-used CWF::StatusAggregator::Core and its test". The two
    `// 0` edits keep them consistent until then.

## System Design

### Component Overview
- **cwf-checkpoint-commit**: validate the attribution first, then the existing gates, then
  the wrapped message with the trailer.
- **checkpoint-commit.md, retrospective-extras.md, TaskState POD**: placeholder
  attribution and where its values come from.
- **g-testing-exec template**: placeholder Status cell, plus a verdict-token block in
  `t/status-terminality.t`.
- **cwf-agent-shared-rules.md**: the no-file-creation rule.
- **ArtefactHelpers**: contract comment and wide-character assertion; `atomic_write_json`
  emits octets.
- **best-practice-resolve**: encode at the call site.
- **TaskState / WorkflowFiles / aggregators**: one lookup, undef for unrecognised, `// 0`
  at every arithmetic or output site.

### Data Flow
Item 1: model, then `--co-developed-by=` (validated), then the gates, then `status_set`
and the task-stack pop, then `git add`, then `git commit -m msg` (subject, wrapped why,
trailer).
Item 4: caller text, then caller encode (UTF-8 octets), then `atomic_write_text`
(assertion, `:raw` print, rename).

## Interface Design

### Changed interfaces
- `cwf-checkpoint-commit <task-id> <phase-letter> <why> --co-developed-by='<Name> <id>'`.
  Exit 1 (usage) when the option is absent, invalid or misspelt. 0/1/3/4 keep their
  meanings.
- `CWF::TaskState::status_percent($s)`: a number for a recognised status, otherwise
  `undef`. **Breaking for callers relying on 0.** Every in-tree caller is updated in this
  task.
- `CWF::WorkflowFiles::status_to_percent`: **removed**.
- `CWF::ArtefactHelpers::atomic_write_text`: unchanged signature. It now croaks on content
  with a code point above 0xFF.
- `CWF::ArtefactHelpers::atomic_write_json`: unchanged signature. It now writes UTF-8
  octets (identical for ASCII).

### Hash and permission bookkeeping
Touched hashed files (`cwf-checkpoint-commit`, `best-practice-resolve`, the aggregators,
the `.pm` modules and the hash-recorded docs) are re-recorded through the documented
hash-update path (`.cwf/docs/conventions/hash-updates.md`). Each edited script is restored
to its recorded mode, a ceiling. Any sha256 mismatch not explained by this task's edits is
surfaced.

## Security (FR4 a–e)
- **(a) command and argument injection:**
  - D1's value is validated against an allowlist before any side effect;
  - it reaches git only via list-form `system('git','commit','-m',$msg)`, never a shell;
  - shell metacharacters are refused, so a copied invocation stays inert even if
    re-quoted.
- **(b) file writes and paths:** D4 adds a fail-closed assertion to `atomic_write_text`
  and changes no path handling. D5 deletes code. D2 edits one template cell.
- **(c) prompt injection / untrusted model output:** D3's no-write rule narrows what an
  injected reviewer may do. agent-scope is the enforcing control, and the rule is labelled
  advisory. The v2.1 unknown-status warning that `plan-review.md` uses to catch an injected
  `**Status**:` line is kept and tightened (D5).
- **(d) environment variables:** none read. Environment-sourced attribution is rejected
  (D1).
- **(e) input validation:** D1's allowlist and length bound. D4's wide-character croak.
  D5's undef/empty status handling.

## Constraints
- Perl core modules only (`Encode`, `Getopt::Long` and `utf8::` are core).
- No `tools:` or `permissions.allow` change (FR8a).
- `.claude/skills/` is write-denied in this session's sandbox, and none of its files needs
  an edit (D1).

## Decomposition Check
- [ ] **Time**: >1 week? No
- [ ] **People**: >2 people? No
- [x] **Complexity**: 3+ distinct concerns? Yes — five independent fixes
- [ ] **Risk**: High-risk components needing isolation? No — D4's assertion is the riskiest
      part, and every in-tree caller has been classified
- [x] **Independence**: Can parts be worked separately? Yes

Two signals triggered. No subtasks, for the reasons in `a-task-plan.md`.

## Validation
- [ ] Design review completed
- [ ] Owner has seen D3's capability trade-off
- [ ] Integration points verified (caller census for D4 and D5 above)

## Plan Review — design

Plan revision reviewed: `2dad419d053c00728cf54cc8893947a6ec1b8953`
Run key: `2dad419d053c-1791118453`

### Security Review

**State**: findings

Summary: design has no FR4 threat-category accounting, and the attribution name tokens use a printable-ASCII denylist that admits shell metacharacters where an allowlist would do

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/design/2dad419d053c-1791118453/security.md`

### Best-Practice Review

**State**: findings

Summary: checkpoint-commit's required attribution option is hand-parsed without a -- terminator and its usage string is not updated; one UTF-8 encode site uses lax utf8::encode where the rest use strict Encode UTF-8

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/design/2dad419d053c-1791118453/best-practice.md`

### Improvements Review

**State**: findings

Summary: Design is near-minimal; it edits two status-aggregator Core functions with no production caller that could be deleted (owner decision), adds an unneeded new exit code 2 where usage errors already exit 1, and leaves a test comment claiming status_percent never returns undef

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/design/2dad419d053c-1791118453/improvements.md`

### Robustness Review

**State**: findings

Summary: the status-percent change can silence the unknown-status warning the plan reviewer relies on to catch injected status lines, breaks a pinned undef test, and making the capture-hook encode unconditional double-encodes non-ASCII reports under a non-UTF-8 locale

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/design/2dad419d053c-1791118453/robustness.md`

### Misalignment Review

**State**: findings

Summary: template verdict-token guard should extend the existing pool-hygiene test in t/status-terminality.t rather than add a parallel scanner; hand-rolled commit wrap ignores core Text::Wrap without saying why; removing status_to_percent misses its use_ok import in t/workflowfiles.t

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/design/2dad419d053c-1791118453/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Implemented as designed, plus `@ARGV` decoding and explicit `permute` from review.

## Lessons Learned
A new assertion at a shared boundary (`atomic_write_text`) turns silent corruption in every caller into a hard stop; the caller audit has to include indirect writers (JSON encoders), not only direct calls.
