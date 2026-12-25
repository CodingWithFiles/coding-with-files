# Re-check trusted tool-check layers when used - Testing Plan
**Task**: 342 (feature)

## Task Reference
- **Tracker ID**: internal-342
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/342-re-check-trusted-tool-check-layers-when-used
- **Template Version**: 2.2

## Goal
Show that no exposed or damaged layer has any effect, that `agent-scope` denies while one is
there, and that no layer file can stop the hook from answering.

## Test Strategy
### Test Levels
- **Unit**: `CWF::IO` (`t/io.t`), the policy and the plugins (`t/tool-check-compose.t`,
  `t/agent-scope-lint.t`).
- **System**: the real hook, on files in a temporary home and repository. AC1 to AC4 and AC8 are
  in the new `t/tool-check-layer.t`; the cases that hold behaviour now reversed are rewritten
  where they are.
- **Acceptance**: the seeder and the install (`t/tool-check-seed.t`,
  `t/install-bash-reinstall.t`); a reading of the document for AC7.

### Test Coverage Targets
- Every state (`absent`, `ok`, `exposed`, `oversize`, `unreadable`, `unparseable`) in each trusted
  layer of each plugin that reads layers.
- Every result of `call_in_child`, and each way the hook uses it.
- Regression: the whole suite.

## Test Cases
Where a case says "denied" or "allowed" it checks the decision itself, never only that something
was printed.

### Unit
- **TC-1: exposure.** `is_exposed` is true for `0620`, `0602`, `0020` and another owner, and false
  for `0600`, `0644` and `0400`. The owner is changed in the list passed to it.
- **TC-2: `refuse_exposed`.**
  - A group-writable file gives `exposed`; so does one at `0020` that cannot be opened, and one
    over the size limit. No content is returned.
  - An unreadable file that is not exposed stays `unreadable`; a symlink to a private file is not
    `exposed`.
  - Without the option, the same files read as they do today.
- **TC-3: `call_in_child`.**
  - An answer of 1 MB comes back whole, and an empty one comes back as empty, not as
    `no-answer`.
  - Code that dies, exits, or kills itself gives `no-answer` in under half of a 2-second limit.
  - Code that loops gives `timeout` near its limit, and so does code compiling the slow pattern.
  - A program that the code started is gone after a timeout and after an answer.
  - Code that forks Perl and answers still has its answer returned.
  - What the code prints reaches neither standard output nor standard error.
  - With `fork` failing, and with `pipe` failing, the result is `not-started`.
  - A call outside list context croaks.
- **TC-4: `resolve_activation`.** For a fail-closed plugin: an unusable project-local layer gives
  `enforce` and its name, over a user-global `off`; a sound project-local `off` or `observe` wins
  over an unusable user-global one; an unusable checked-in layer changes nothing. For a fail-open
  plugin an unusable layer is skipped. The cases of today hold.
- **TC-5: `unusable_text`.** One text for each state. The exposed one says to copy, read and move.
  None holds `remove`, `delete`, `off`, `activation` or a path.
- **TC-6: plugins.** `AgentScope` is `inert` with no rules, and is not when its rules failed the
  lint or a layer is unusable. `BashRules` puts trusted rules before checked-in ones, an
  overriding rule by the layer its text comes from.

### On the real hook
- **TC-7 (AC1): an exposed layer has no effect.**
  - **Given**: for each plugin that reads layers and each trusted layer, a `perl` rule that makes
    a folder when compiled; and an exposed `bash` layer with a rule, a disable and
    `active: false`, beside a sound one.
  - **When**: the hook judges a call, with the file at `0620`, `0602`, `0600` and `0644`.
  - **Then**: the folder is made only at `0600` and `0644`; the exposed layer's rule does not
    deny and the sound layer's does.
- **TC-8 (AC2, AC4): a bounded call is denied.** One table: each unusable state of AC2, in each
  trusted layer, alone and beside a sound layer that permits the call.
  - **Then**: denied; the reason names the layer and its state; for an exposed one it says to
    read the copy; no reason holds a marker string that the file contains.
  - The controls: allowed with the same files sound, with a sound project-local `off` or
    `observe` beside an unusable user-global layer, and with no files.
- **TC-9 (AC3): nobody else is denied.** The same table, for the main agent and for a
  `general-purpose` subagent: always allowed.
- **TC-10: the lost denial.** With no `bash` rules, a bounded call is denied when every
  `agent-scope` rule fails the lint. This is the live fault that D3 mends.
- **TC-11 (AC4): `--check`.** For both plugins and all three layers, an unusable layer is named
  with its text, and the exit status is not zero. The deciding layer is the unusable one. The
  empty-allowlist warning is printed for an empty sound layer and not for an unusable one.
- **TC-12: no child can be started.** With `fork` failing inside `call_in_child` only:
  - an ordinary Bash call by the main agent is allowed;
  - a call that an always-on plugin refuses is denied;
  - a bounded call is denied.

### Time (AC8)
Each is measured from the start of the hook until its output closes, and must be under 2.5 s.
- **TC-13**: all layers of both plugins at the size limit, with the slowest content and with valid
  rules.
- **TC-14**: a checked-in layer of 5 MB, for `bash`, `agent-scope` and an always-on plugin; the
  bounded call is still denied.
- **TC-15**: 20 slow patterns, and one pattern slow to compile, in the checked-in `bash` layer.
  Still denied: the bounded call, a call that an always-on plugin refuses, and one that the
  user's own project-local rule matches.
- **TC-16**: two trusted `perl` rules that sleep while compiling, and one that runs `sleep 30` as
  a program.
- **TC-17**: a `bash` rule whose guidance nearly fills a layer still denies.

### The seeder and the install (AC6)
- **TC-18**: `on`, `off` and `seed` with a project-local layer that is exposed, and over the limit;
  and `seed` with an unusable checked-in one. Exit status not zero, both files the same byte for
  byte and in mode. A rewrite that would grow past the limit writes nothing.
- **TC-19**: the state that `on` and `off` print ignores an unusable user-global layer.
- **TC-20**: `seed-agent-scope` exits 3 for a sound `0644` layer, and 4 for an exposed one, one
  that is not JSON and a symlink. The file is unchanged.
- **TC-21**: the install carries on after a 4; its closing line sends the user to `--check` and
  does not say `unbounded`.

### Documents (AC7)
- **TC-22**: a search of code, tests and documents for each statement AC7 lists, and a reading of
  the new section against FR7.

### Non-Functional Test Cases
- **Security**: TC-1, TC-2, TC-7, TC-8, TC-18. **Reliability**: TC-3, TC-12 to TC-17.
- **Usability**: TC-5, TC-11, and TC-22's reading.

## Test Environment
### Setup Requirements
- Layer files are written with an explicit mode, since the suite may run under any umask.
- `fork` and `pipe` are made to fail by a small module loaded into the process under test. It
  replaces them for calls from `call_in_child` only, so nothing else in the hook changes.
- Tests of unreadable files are skipped when run as root, which can read them.
- A second account is not available, so another owner is tested on the judgement alone (TC-1).

### Automation
- `prove -rQ -j16 t/`. The time limits are upper bounds with room for a loaded machine: the hook
  took 0.67 s for one plugin's whole share.
- The table cases start the hook some hundred times, so they run side by side where the test file
  allows it, and the file as a whole takes under a minute.

## Validation Criteria
- [ ] TC-1 to TC-22 pass
- [ ] Each new case was seen to fail on the code before the change, where that code can run it
- [ ] The whole suite passes
- [ ] `cwf-manage validate` reports no violation

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All 22 cases run and pass. TC-19 runs `seed`, not `on` and `off`; g- says why.

## Lessons Learned
A test for a rare state must first show that it reaches that state.
