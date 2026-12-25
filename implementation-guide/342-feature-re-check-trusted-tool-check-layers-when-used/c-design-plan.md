# Re-check trusted tool-check layers when used - Design
**Task**: 342 (feature)

## Task Reference
- **Tracker ID**: internal-342
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/342-re-check-trusted-tool-check-layers-when-used
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Re-check trusted tool-check layers when used.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
Terms (exposed, damaged, unusable, sound, bounded call) are b-'s.

### Existing code (from a-)
- `pretooluse-bash-tool-check`: changes. Reading a layer goes to a shared module; the alarm goes
  and each plugin is judged in a child process (D4); `--check` changes as in D5. Correct over
  Efficient, about 3×.
- `AgentScope.pm`: changes. An unusable trusted layer denies instead of being dropped. Going:
  `load_failures`, the "layer did not load" note on a no-match denial, which can no longer be
  reached with an unusable layer, and the `activation` its `load` returns, which nothing reads.
- `BashRules.pm`: changes. Its `$err` goes, and trusted rules are tried first (D4).
- `CWF::Common`: stays. `owned_and_private` is right for the folders the seeder creates and
  wrong for a layer file. Another check there makes the exposure test by hand on a scratch
  folder as part of a larger test; it has nothing to do with layers.
- `.cwf/docs/tool-check-rules.md` and the tool-check tests: change.
- Not named by a-:
  - `CWF::IO`: changes; one new read option, and one function that runs code in a child (D4).
  - `docs/conventions/perl.md` and the advice in `PerlConventions.pm`: change; both list the
    ways to run a child. A program: `capture_cmd` or `run_quiet`. Perl code under a time
    limit: `call_in_child`.
  - `CWF::ToolCheck`: changes; the activation rule, the layer states and their text.
  - `TrustFiles.pm`, `OwnerTap.pm`: change; `load` returns one value.
  - `tool-check-seed`: changes; reads through the shared module, and tests the home folder with
    `is_exposed`, with one message for owner and mode.
  - Left without a user by this design, so going: `KIND_CONFIG_UNREADABLE` and
    `KIND_CONFIG_UNPARSEABLE`; in `evaluate_plugin`, the branch for a load error, the handling
    of an error that is a hash, and the `cause` it records. The tests that hold them change.
  - `scripts/install.bash`: changes; one line of text.
  - `CWF::Privacy::_user_layer`: stays. It makes the same exposure test by hand on another file.
    Moving it to the new option would be right but is a change to a privacy control this task
    does not need: Simple over Efficient, about 3×.

### D1: One reader, which judges the open file
- **Decision**: a new module, `CWF::ToolCheck::Layer`, holds the size limit and one function
  that reads a layer. The hook and `tool-check-seed` both use it, and neither reads a layer any
  other way.
- **Decision**: the exposure test is a read option in `CWF::IO`, `refuse_exposed`, made on the
  `fstat` of the handle that is then read, before the size test and before any content. When
  the open fails for want of permission, the name is examined instead, and an exposed regular
  file is reported as `exposed`.
- **Rationale**: FR1 needs the file judged to be the file read. `CWF::IO` already holds that
  handle and its `fstat`. FR6 needs one judgement in the hook and the seeder.
- **Alternatives**: the function in `CWF::ToolCheck`: that module does no I/O, which is what
  makes it testable without files. An `lstat` before the read, as `Privacy.pm` does: the file
  can be swapped between the two.
- **Trade-off**: Correct over Efficient, about 3×: one new file to register and maintain.

### D2: An unusable layer keeps its state, and `agent-scope` denies on it
- **Decision**: a layer's state is one of `absent`, `ok`, `exposed`, `oversize`, `unreadable`,
  `unparseable`. `agent-scope` denies every bounded call while a trusted layer is in any of the
  last four. The denial comes straight after the "is this a `cwf-*` subagent" test, so the main
  agent and other subagents are never denied (FR3).
- **Decision**: activation for a fail-closed plugin is settled by the first trusted layer, from
  project-local down, that either sets it or is unusable; an unusable one gives `enforce`. For
  a fail-open plugin, unusable layers are skipped, as now. This is what makes a user-global
  `off` or `observe` not count under an unusable project-local layer, while a sound
  project-local `off` or `observe` still wins (FR2).
- **Decision**: `resolve_activation` stays the one place this is decided, takes the plugin's
  failure disposition from the hook, and also returns the layer that decided. `--check` prints
  that layer instead of working it out again, which would name the wrong one here.
- **Rationale**: today a refused layer reaches the plugin as "nothing there", which it must
  treat as "nothing to enforce". That is what stopped Task 256.
- **Trade-off**: Correct over Simple to use, about 3×: a typing error in the file now stops
  reviewers until it is mended, by the owner's decision in b-.

### D3: `inert` means nothing to judge
- **Decision**: `agent-scope` reports `inert` only when it has no rules, none was dropped by the
  pattern check, and no trusted layer is unusable. The hook's early return, which skips the
  rest when every plugin is inert, stays as it is.
- **Rationale**: measured on the current hook, with no `bash` rules: when every `agent-scope`
  rule fails its pattern check, the plugin denies but is marked inert, so the hook discards the
  denial and the call is allowed. An unrelated `bash` rule makes the same denial appear. FR2's
  denial would be lost the same way.
- **Alternative**: have the hook look at the verdicts as well as the flag. It would let the
  denial out, but `--check` would still call a denying plugin inert.
- **Trade-off**: none found. It mends an existing fault that FR2 depends on.

### D4: Time
- **Decision**: layers over 64 KB are refused, whichever layer they are.
  - Measured: the shipped `agent-scope` layer is 1.7 KB. The slowest content found parses at
    about 1 MB a second, so six layers at the limit take about 0.4 s. `agent-scope` loads two
    layers at the limit in 0.06 s, against its share of 0.67 s.
- **Decision**: each plugin loads and judges in a child process, which answers over a pipe. The
  hook kills it when the plugin's share of the time is up, and the plugin counts as
  `budget-exhausted`. A child that ends without a whole answer, or cannot be started, counts as
  `matcher-raised`. The next plugin starts with its own share. The alarm goes.
- **Decision**: the child is run by one new function in `CWF::IO`, where the project keeps
  process handling. Its contract:
  - the child has its own process group, and the whole group is killed, so a program that a
    rule started ends with it. It has the environment that every child of `CWF::IO` has;
  - the answer has a pipe of its own; the child's standard output is not the hook's, so nothing
    a rule prints can reach or hold open the channel that carries the decision;
  - the function sends the length of the answer before its bytes, so the reader knows when it is
    whole. The hook reads while it waits, and stops when the answer is whole or time is up,
    without waiting for end of file. End of file before that is `no-answer`, at once. An answer
    may be larger than a pipe holds. The length is there for a rule that forks Perl without
    running a program: that copy would hold the pipe open and lose a good answer;
  - the child always leaves by `POSIX::_exit`.
  - `capture_cmd` beside it does much of this, but runs a program, not code, and counts whole
    seconds. They share the setting of the child's environment.
- **Decision**: when a child cannot be started, an always-on plugin is judged in the hook's own
  process. These plugins fail closed and cover every Bash call and every question to the owner,
  so the user would otherwise be locked out by a full process table. Their rules are fixed in
  code, so no layer can slow them.
- **Decision**: no child is started for a plugin that reads layers when every one of its layers
  is `absent`. A host with no layer files then has one child per Bash call, for the always-on
  plugin.
  - Why not the alarm: Perl does not let it interrupt the compiling of a pattern. Measured on
    the current hook, one pattern of 1.3 KB in a checked-in file held it until it was killed at
    8 s. The alarm is also caught by the code that shields each rule, so a second slow pattern
    runs without one.
  - Measured: a child process stops both kinds of pattern at 0.67 s, and costs 0.43 ms.
  - The child also has a time limit that ends it by default action, so it cannot run on if the
    hook itself is killed first.
- **Decision**: the hook does not start a plugin for a call that the plugin does not bound.
  `agent-scope` says so for the main agent and for subagents that are not CwF's. Without this, a
  child that cannot be started would deny the main agent, because `agent-scope` fails closed
  (FR3). `verdict` keeps its own test, so the rule holds without the hook too.
- **Decision**: `bash-rules` tries the rules of the two trusted layers before the checked-in
  ones, and keeps today's order within each group. Otherwise a slow checked-in pattern would use
  up the time before the user's own rules were tried.
  - The grouping is done when the rules are loaded, so `--check` prints the order the hook uses.
    `merge_rules` stays as it is, because `agent-scope` uses it too.
  - A rule that overrides another is placed by the layer its text comes from. The document now
    promises that an override never changes the order; that passage changes.
- **Decision**: the hook reads no layers for an always-on plugin.
- **Alternatives**:
  - pass the alarm's error on, with a flag to recognise it: smaller, but it leaves the slow
    compile open to any cloned repository;
  - refuse patterns that call themselves, in the checked-in layer: closes only the case found;
  - run `bash-rules` last and let the system's own alarm end the hook: no child, but the user
    sees a failed hook and loses their own rules on every call.
- **Trade-off**: Correct over Efficient, about 10×: up to three short-lived processes for a Bash
  call. Correct over Useful, against their usual order, for the size limit: a hand-made layer
  over 64 KB stops working. It would be 38 times the size of the shipped one and none is known.
- When rules from a trusted and a checked-in layer both match, the user now sees the trusted
  rule's guidance.

### D5: What the user is told
- **Decision**: one function in `CWF::ToolCheck` gives the fixed text for a layer and its
  state. The denial, `--check` and the seeder's refusals all use it. It is addressed to the
  user, whoever reads it first.
  - exposed: someone else could have changed the file; the user should copy it to a new private
    file, read the copy, and move the copy into place. That restores the owner and mode. Mending
    the file where it is would not do: it can change after it is read, and a process that
    already has it open can write to it after the mode is restored;
  - others: what is wrong, and that it is for the user to mend.
  - It never says that the file can be removed. Without its layer `agent-scope` bounds nothing,
    and a denial is read by the subagent it bounds. `AgentScope.pm` already records that a
    refusal must not name the way to switch it off. The document says what removal does.
- **Decision**: `--check` prints that text under each unusable layer, the checked-in one
  included, and exits non-zero. `LOAD ERROR` and `TRUSTED LAYER DROPPED` go: both would repeat
  it, and the second says that the allowlist is merely narrower. The `EMPTY allowlist —
  abstaining` warning is printed only when the plugin is `inert`, as D3 defines it.
- **Rationale**: the text names the layer (`user-global`, `project-local`), never a path or
  content, so it is safe in a denial. `--check` prints the path beside it.
- **Trade-off**: Simple. Three wordings become one.

### D6: The seeder judges first and writes second
- **Decision**: `on`, `off` and `seed` read every layer they will write, and refuse if any is
  unusable, before writing either. `seed` therefore reads the project-local layer first. The new
  text of every layer is also built and measured before the first write, and one over the limit
  is refused: rewriting indents the file, so it can grow past the limit.
- **Decision**: `seed-agent-scope` maps an existing file's state: `ok` is already armed (3),
  anything else is refused (4). The branch for a layer that "could not be parsed" goes with it.
- **Decision**: the install's closing line says that `agent-scope` was not set up on this host
  and to run `--check` for what is in force. It covers a host with no layer and one with an
  unusable layer, so it claims neither "unbounded" nor "denied".
- **Trade-off**: Correct over Simple to use, about 3×: `off` cannot be used to repair a layer.

### Technology Stack
Perl core modules, as the rest of the hook.

## System Design
### Component Overview
- **`CWF::IO`**: opens, judges exposure when asked, bounds the size, reads; runs code in a child
  under a time limit. Knows nothing of layers or plugins.
- **`CWF::ToolCheck::Layer`** (new): the limit, and reading a layer into contents and a state.
- **`CWF::ToolCheck`**: pure policy, still with no I/O. Which states are unusable, the text for
  each, and activation by state and disposition.
- **`AgentScope`**: denies on an unusable trusted layer.
- **`BashRules`**: uses what was read; an unusable layer holds nothing.
- **The hook**: reads layers, resolves activation, judges each plugin in a child, combines;
  `--check` reports.
- **`tool-check-seed`**: writes layers that were sound when read.

### Data Flow
1. The hook skips a plugin that does not bound the call. For the rest it lists the three layer
   paths and reads each through `Layer`. The checked-in one is not tested for exposure.
2. Each layer comes back as contents and `ok`, or as no contents and another state.
3. A plugin whose layers are all `absent` is skipped. Activation is resolved from contents and
   states; an `off` plugin is skipped.
4. A child loads the plugin and judges the call, and answers with its verdict and whether it is
   inert. Out of time ends that plugin only.
5. Verdicts are normalised and combined as today.

## Interface Design
- `CWF::IO`: `read_bytes`, `read_text` and `read_json` take `refuse_exposed => 1`; new reason
  `exposed`, an access fault rather than a content fault. `is_exposed(\@stat)` is the test:
  not owned by the effective user, or mode `& 022`.
- `CWF::IO`: `call_in_child($code, $seconds)` → `($bytes, undef)`, or `(undef, $why)` with
  `$why` one of `timeout`, `no-answer`, `not-started`. `$seconds` may be a fraction. `$code`
  returns the bytes to send.
- `CWF::ToolCheck::Layer`:
  - `LAYER_MAX`: 65,536 bytes
  - `read_layer($path, $provenance)` → `($contents, $state)`; contents only when `ok`
- `CWF::ToolCheck`:
  - `is_unusable($state)` → true for the four unusable states
  - `unusable_text($provenance, $state)` → fixed text
  - `resolve_activation(\@layers, { default, fail_closed })` → `($activation, $decided_by)`;
    `@layers` carry `state`; `$decided_by` is a layer name or `default`
- `call_in_child`, `read_layer` and `resolve_activation` return two values and croak outside list
  context, as the reads in `CWF::IO` do.
- Plugin contract: `load(\@layers)` returns the state alone. A plugin may define
  `bounds($payload)`; without it, every call its `SCOPE` covers is judged.
- The child's answer: one line of JSON, `{ verdict, inert }`, over bytes.
- `tool-check-seed`: exit statuses keep their numbers; 3 covers any sound layer, 4 any unusable
  one.

### Data Models
A layer, as the hook passes it: `{ provenance, path, decoded, state }`, unchanged but for the
two new states.

## Constraints
- A denial holds fixed text and layer names only.
- Changed and new files listed in `script-hashes.json` are recorded in the commit that changes
  them.
- The hook runs outside the sandbox and the seeder may run inside it. Both judge by their own
  effective user, which is the same account.
- In a container whose user id differs from the file's owner, the layer is exposed and bounded
  calls are denied. The document says so.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Validation
- [ ] Design review completed
- [ ] Every FR in b- is met by a decision: FR1 D1 · FR2 D2, D3 · FR3 D2 · FR4 D5 · FR6 D1, D6 ·
      FR7 d- lists the passages · FR8 D4

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed. Three rounds.

## Lessons Learned
An alarm cannot interrupt a Perl pattern match, so the time limit needs a second process.
