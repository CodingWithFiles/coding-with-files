# Re-check trusted tool-check layers when used - Implementation Plan
**Task**: 342 (feature)

## Task Reference
- **Tracker ID**: internal-342
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/342-re-check-trusted-tool-check-layers-when-used
- **Template Version**: 2.2

## Goal
Implement Re-check trusted tool-check layers when used following the approved design and requirements.

## Trade-offs
- **Spends / buys**: Efficient (one module, one child process per plugin) and some Simple to use (a mistyped layer stops reviewers) to buy Correct (an exposed layer never runs, and no layer can stop the hook).
- **Expected size**: 650
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/IO.pm` - `refuse_exposed`, `is_exposed`, `call_in_child`
- `.cwf/lib/CWF/ToolCheck/Layer.pm` - new: `LAYER_MAX`, `read_layer`
- `.cwf/lib/CWF/ToolCheck.pm` - `is_unusable`, `unusable_text`, `resolve_activation`; two kinds go
- `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm` - `load`, `verdict`, new `bounds`
- `.cwf/lib/CWF/ToolCheck/Plugin/BashRules.pm` - `load` returns one value and groups the rules
- `.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm`, `.cwf/lib/CWF/ToolCheck/Plugin/OwnerTap.pm` -
  `load` returns one value
- `.cwf/scripts/hooks/pretooluse-bash-tool-check` - reads through `Layer`; judges in a child;
  `--check`
- `.cwf/scripts/command-helpers/tool-check-seed` - reads through `Layer`; judges before it writes
- `scripts/install.bash` - the closing line, and the two comments that say a refused host is
  unbounded

### Supporting Changes
- `.cwf/docs/tool-check-rules.md` - Step 6
- `.cwf/lib/CWF/Validate/PerlConventions.pm`, `docs/conventions/perl.md` - name `call_in_child`
- `.cwf/lib/CWF/Validate/Hooks.pm` - a comment names `read_layer_file`
- `.cwf/security/script-hashes.json` - every file above that it lists, and `Layer.pm` (new)
- `t/io.t`, `t/tool-check-compose.t`,
  `t/pretooluse-bash-tool-check.t`, `t/pretooluse-bash-tool-check-compose.t`,
  `t/agent-scope-lint.t`, `t/tool-check-seed.t`, `t/install-bash-reinstall.t`
- `t/tool-check-layer.t` - new: AC1 to AC4 and AC8 on the real hook

- **Deletes**: KIND_CONFIG_UNREADABLE, KIND_CONFIG_UNPARSEABLE, load_failures, read_layer_file, read_settings

## Implementation Steps
Tests come first in each step. Each step ends with its own tests passing.

The hook of this repository loads these files as they are edited, and a hook that does not compile
allows every call. So a shared name is removed, or returns something else, in the same step as its
last user changes, and `--check` is run after each step.

### Step 1: `CWF::IO`
- [ ] `is_exposed(\@stat)`: true when the owner is not `$>` or the mode has any of `022`.
- [ ] `_open_ro` takes a third argument, set from `refuse_exposed` by `read_bytes`. After the
      regular-file test it closes the handle and returns `exposed` when `is_exposed` is true of
      the handle's own `fstat`. On `EACCES` it examines the name with `lstat`; an exposed regular
      file gives `exposed`, anything else stays `unreadable`. A symlink still fails first with
      `ELOOP`.
- [ ] The comment that lists the read reasons gains `exposed`.
- [ ] `call_in_child($code, $seconds)`, as sketched below. It takes the child's environment from
      `_child_env`, as `capture_cmd` and `run_quiet` do, and shares nothing else with them:
      `capture_cmd` times with a whole-second alarm around a blocking read. It croaks outside list
      context. A fault of the machine is an answer (`not-started`), never a `die` in the parent.
- [ ] `PerlConventions.pm`'s two fix texts and `perl.md` name it: a program goes through
      `capture_cmd` or `run_quiet`, Perl code under a time limit through `call_in_child`.

### Step 2: `CWF::ToolCheck` and `CWF::ToolCheck::Layer`
- [ ] `is_unusable($state)`: `exposed`, `oversize`, `unreadable`, `unparseable`.
- [ ] `unusable_text($provenance, $state)`: fixed text, one sentence for each state, then the
      repair. It speaks to the user, names the layer, and never mentions removing the file or
      `activation`. For `exposed` the repair is: copy the file to a new private one, read the
      copy, and move the copy into place; do not mend it where it is.
- [ ] `read_layer($path, $provenance)`, which croaks outside list context: `read_json` with
      `max => LAYER_MAX`, and `refuse_exposed` for the two trusted layers. `absent`, `exposed`
      and `oversize` keep their names; content faults and a top level that is not an object give
      `unparseable`; the rest give `unreadable`.

### Step 3: the plugins
- [ ] All four `load` functions return the state alone.
- [ ] `AgentScope::load`: records `unusable`, a list of `{ provenance, state }` for the trusted
      layers. `inert` is true only when no rule was kept, the lint dropped none and `unusable` is
      empty. `load_failures` and `activation` go, and so does the comment that says dropping the
      layer is enough.
- [ ] `AgentScope::verdict`: the denial on `unusable` comes second, straight after the scope test.
      Its reason is `unusable_text` for each layer listed, then a fixed sentence that tells the
      subagent to report the check it could not perform. The "layer did not load" note goes. The
      comment that pins the gate order gains the new gate.
- [ ] `AgentScope::bounds($payload)` calls `is_cwf_subagent_call`; `verdict` keeps its own call.
- [ ] Last in this step, when neither plugin imports them: the two config kinds go from the
      constants, the export list and `t/tool-check-compose.t`.
- [ ] `BashRules::load`: after `merge_rules`, the rules from trusted layers come first, then the
      checked-in ones, each group in its merged order.
- [ ] Comments in the four modules that speak of the alarm now speak of the child.

### Step 4: the hook
- [ ] `read_layers` calls `read_layer`. `read_layer_file` goes, with its comment on Task 256's
      reversal; two lines say that an unusable layer keeps its state and what `agent-scope` does
      with it.
- [ ] `resolve_activation(\@layers, { default, fail_closed })` in `CWF::ToolCheck` returns the
      state and what decided it, and croaks outside list context. For `fail_closed`, walking
      project-local then user-global, the first layer that is unusable gives `enforce`, and the
      first that sets a valid state gives that. The checked-in rule after it is unchanged.
- [ ] `activation_of` passes `fail_closed` from the plugin's `FAILURE_DISPOSITION` and returns
      both values; `run_hook` and `run_check` both take a list.
- [ ] `run_hook`, for each plugin: skip it when it defines `bounds` and that is false; read its
      layers unless it is always-on; skip it when it reads layers and all are `absent`; resolve
      activation; judge. The share is still worked out from every plugin whose `SCOPE` covers
      the tool, so skipping one changes no other's time.
- [ ] `evaluate_plugin`: as sketched below. An answer whose outcome is not `abstain`, `deny` or
      `incomplete` counts as no answer. The results carry `inert` in place of the state.
- [ ] The in-process route for an always-on plugin runs in an `eval`, so an error there is still
      `matcher-raised`, not the hook's fail-open exit. It has no time limit, and its comment says
      so.
- [ ] `--check`:
  - prints `unusable_text` under each unusable layer, the checked-in one included; the exit
    status is already non-zero for one;
  - takes the deciding layer from `resolve_activation`;
  - drops `LOAD ERROR` and `TRUSTED LAYER DROPPED`;
  - prints the empty-allowlist warning only when the plugin is `inert`.
- [ ] The header and the comments on `BUDGET_TOTAL` and `evaluate_plugin` describe the child.

### Step 5: the seeder and the install
- [ ] `read_settings` goes. One function reads a layer to be rewritten: `absent` gives an empty
      one, an unusable state ends the command with `unusable_text` and the path.
- [ ] `on` and `off`: read, build and measure the new text, then write.
- [ ] `seed`: read both layers, build and measure both texts, then create folders and write, rules
      first as today.
- [ ] A text over `LAYER_MAX` is refused before any write.
- [ ] `effective_active` reads through `read_layer`, so an unusable layer counts for nothing.
- [ ] `seed-agent-scope`: judge the existing file by `read_layer`. `absent` goes on to seed; `ok`
      reports drift and exits 3; anything else prints the text and exits 4. `print_drift` takes
      the contents already read, and its "could not be parsed" branch goes. The check after
      writing reads through `read_layer`.
- [ ] `resolve_home` tests with `is_exposed`, one message for owner and mode.
- [ ] The header's exit contract and `usage` match.
- [ ] `install.bash`: the closing line says that `agent-scope` was not set up on this host and to
      run `--check` for what is in force.

### Step 6: the document
In `.cwf/docs/tool-check-rules.md`:
- [ ] New section "When a layer cannot be used", under "Layers and precedence": exposed and
      damaged, what each plugin does, how to repair, what removing the file does, and what is not
      covered (write access to the folder, access-control lists). It adds that:
  - in a container whose user is not the file's owner, bounded calls are denied;
  - why an exposed file is not mended where it is (D5), with the commands for the copy, the read
    and the move;
  - on a host with umask `0002`, a hand-made layer needs `chmod 0600`.
- [ ] Passages that become untrue: lines 46-51 (which hosts the seeder refuses, "not armed");
      106-108 (add the unusable layer beside the dropped rules); 213-221 (mode `0600` is advised,
      and what is refused); 243-247 (`off` no longer repairs a layer); 287-290 (an override does
      move a rule); 311-316 and 323-334 (`--check` messages, exit status and the kinds);
      421-429 (time: the child, the size limit).
- [ ] Search `.cwf/docs/sandboxing.md`, `.cwf/docs/glossary.md` and the `cwf-config` skill for the
      statements AC7 lists, and correct any found.

### Step 7: close
- [ ] Search code, tests and documents for each statement AC7 lists, and for `alarm` in the
      tool-check files.
- [ ] Record the changed hashes and `Layer.pm` in `script-hashes.json`; mode `0600` for a module.
- [ ] `cwf-manage validate`, then the whole suite in parallel.

## Code Changes
Only the two parts where order matters are sketched.

```perl
# CWF::IO. The answer is length-prefixed: a copy of the child that a rule forked can hold the pipe
# open, and a cut-off answer is known as one.
sub call_in_child {
    my ($code, $seconds) = @_;
    # before the fork: load POSIX and Time::HiRes, make the pipe, flush STDOUT and STDERR
    my $pid = fork;                       # pipe fails, or undef: (undef, 'not-started')
    if ($pid == 0) {
        # close the read end; own process group; default SIGALRM and an alarm half a second past
        # the parent's limit; STDIN, STDOUT and STDERR on /dev/null; _child_env({})
        # each of these is checked, and POSIX::_exit(127) on failure
        # run $code in an eval, write length and bytes, POSIX::_exit on every path
    }
    # close the write end at once: while it is open here, end of file never comes
    # setpgid here too, so the group exists before it is killed
    # select and sysread until: whole answer | end of file (no-answer) | deadline (timeout);
    # an interrupted call is retried
    kill 'KILL', -$pid;                   # always: a program the code started ends here
    waitpid $pid, 0;                      # after the kill, so the group id cannot be reused
}
```

- All three standard handles go to `/dev/null` in the child. A program left behind by a rule would
  otherwise hold the hook's output open, and a caller that waits for end of output would wait for
  it.
- The child's own alarm is later than the parent's limit, so a timeout is never reported as
  `no-answer`. It matters only when the hook is killed first.

```perl
# the hook
my $judge = sub {
    my $state = $pkg->can('load')->($layers);
    return { verdict => $pkg->can('verdict')->($state, $payload, $ctx),
             inert   => $state->{inert} ? 1 : 0 };
};
my ($bytes, $why) = call_in_child(sub { JSON::PP->new->ascii->encode($judge->()) }, $share);
# bytes: decode_json_text, then check the outcome
# not-started and always-on: eval { $judge->() }
# otherwise: budget-exhausted for timeout, matcher-raised for the rest
```

- `ascii` escapes every other character, so the answer is bytes without a separate encoding.

## Test Coverage
**See e-testing-plan.md for complete test plan**. Tests that hold behaviour this task reverses are
rewritten, not deleted:
- `t/pretooluse-bash-tool-check.t`: TC-U10 (`0644` is read, `0664` is not); the wording of TC-13
  and TC-14 on the alarm.
- `t/pretooluse-bash-tool-check-compose.t`: TC-16, TC-17, TC-20 (the child, not the alarm); the
  empty-allowlist case; TC-D9; "FR3: an unparseable TRUSTED layer is dropped".
- `t/agent-scope-lint.t`: "a dropped trusted layer is named in the deny".
- `t/tool-check-compose.t`: TC-8, TC-14, the `$err` assertions, and TC-S2 and C1, whose calls to
  `resolve_activation` in a list now get two values.
- `t/tool-check-seed.t`: the `0644` case of TC-X1; TC-D3; TC-S9.
- `t/install-bash-reinstall.t`: the closing line.
- The tests' own `write_layer` and `write_settings` give the file mode `0600`. Under umask `0002`
  they would otherwise write exposed layers.

## Decomposition Check
No signal applies: one concern, one order of work.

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

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All steps done as planned, in one f- phase. 1044 production edit-lines against 650 expected.

## Lessons Learned
Removed lines count as well: 480 of the 1044.
