<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 293
     Review anchor: 1bd341b917050efc9996f8e30058972dea2e101c   Run key: 1bd341b91705-1791114735
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 guard re-implements read_regular: applied — read_regular + Encode::decode; _slurp removed. _resolve's target-side -f left as is (out of this change's scope)
- 2 note condition computed in cwf-manage, under WORKFLOW: category changed to CONFIG; condition left in cwf-manage — it combines a TaskState and a TaskPath answer, and a Validate module for one log line adds an export with no second caller
- 3 tests skip Fixtures, exit in forked child: applied — both runners now use run_cmd (POSIX::_exit)
- 4 CWF_UPDATE undeclared: applied — header line, marked internal
- 5 notice worded three ways: applied — install.bash now says "skills, agents, hooks and rules"

## Misalignment review: Task 293, implementation-exec

**The alignment set is degraded.** Its header shows `defects: 1`: `central-template-pool` has `applies-when-truncated`. I read the full entry from `.cwf/docs/abstractions/central-template-pool.md` itself, so the truncation did not hide any rule from me. `dropped: 0`, `filtered: 0`.

### What I checked and found clean

- **`workflow-manager.d/control`**: reuses `CWF::TaskLayout::resolve` and `next_phase`, which own the phase set (`.cwf/docs/abstractions/central-template-pool.md`). It keeps the four separate answers, as `cwf-checkpoint-commit` and `cwf-record-code-review-disposition` already do.
- **The `/cwf-` + stem concatenation**: it repeats `template-copier-v2.1` `name_to_action`. The design round already decided not to lift that into a shared function, so I am not raising it again.
- **Phase skills**: the nine `**Primary**` lines defer to `control`, and the `**Alt**` lines still allow going back a phase (`.cwf/docs/abstractions/wf-phase.md`). Copying the line inline into each skill matches the existing "If blocked or finished" line, and no shared Next-Steps doc exists to point at instead.
- **`status` trampoline**: the unconditional `--workflow` append is what the design-phase misalignment round recommended.
- **Hashes** (`.cwf/docs/conventions/hash-updates.md`): all five hashed files are refreshed and their modes are unchanged. Skills and `install.bash` are not hash-recorded.
- **`SectionRefs`**: uses `-z` (`docs/conventions/git-path-output.md`). Its pathspecs still have no `:(glob)`, as the backlog note required. It reuses `path_contained`, and its notes keep the "(reported, not a violation)" form.
- **Tests**: calling `get_workflow_files` from `t/` matches 22 existing test files. Using File::Temp in tests is outside `.cwf/docs/conventions/tmp-paths.md`.
- **Not raised**: `_configured_cutover` and `_refuse_on_states` each walk `workflow.closure` by hand. That is two copies, below the rule of three.
- **Entries whose condition was not met**: worktree, numbering, structural map, task nesting, subagent-tool-selection and commit-messages. `cross-doc-references` has nothing to check: the only new references are in BACKLOG.md and CHANGELOG.md, which are exempt.

### Findings (advisory)

1. **The `SectionRefs` citing-file guard re-implements `CWF::Common::read_regular`.** In `validate`, the new code runs `Cwd::abs_path`, then `path_contained`, then `-f $real`, then `_slurp($real)`. That is a path test followed by a second open. `read_regular` (`.cwf/lib/CWF/Common.pm:1102-1149`) is the project's one-descriptor reader for exactly this: `O_NONBLOCK` so a FIFO cannot hang the open, and `-f _` on the open handle. Its own comment says a path test "would be a second lookup". Using it would need one `decode('UTF-8', …)`. The module's existing `_resolve` (its `-f $cand` test) has the same shape, so changing both would keep the module consistent. Severity: low, since the attacker would have to be the same user.

2. **The disengaged-gate note works out its own condition inside `cwf-manage`.** The other advisory notes in `_validate_tree` get their condition from a `CWF::Validate::*` module and `cwf-manage` only prints:
   - `Workflow::off_set_files`, `unrecorded_count`, `malformed_type_headers`
   - `Config::obsolete_keys`

   The new block does the logic itself: it calls `TaskState::preserve_cutover_unconfigured`, wraps `TaskPath::next_task_num` in an `eval` and compares the result. It also sits under `WORKFLOW` although it reports on a config key, and a `CONFIG` category already exists. Severity: low.

3. **New test runners duplicate `CWFTest::Fixtures` and break the forked-child exit pattern.**
   - `t/workflow-manager-control.t` writes its own `write_file` and a fork/exec `control()` runner.
   - `t/versionrouter.t` adds its own `status_rc_err`.
   - `CWFTest::Fixtures` already exports `write_file` and `run_cmd(\%opt, @cmd)`, which returns exit code, stdout and stderr and takes a `cwd` option. About 68 test files use it.
   - Both new runners bail out of the forked child with `exit 98` / `exit 99`. These are the only two such sites in `t/`. Every other forked child, `run_cmd` included, uses `POSIX::_exit`, because `exit` would run inherited `END` blocks such as File::Temp's cleanup.

   Severity: low. It only bites when `exec` fails.

4. **`CWF_UPDATE` is not declared where the other installer variables are.** `scripts/install.bash` lists every `CWF_*` input in its header "Environment variables" block (lines 12-17), and the Configuration block reads all but `CWF_REF` into `readonly` variables. The new `CWF_UPDATE` is read only inline, at line 453. A header line marking it internal, set by `cwf-manage update`, would match. Severity: low.

5. **The restart notice is worded three ways.** `install.bash` says "skills, agents and hooks", although the installer also lays down rules. `$RESTART_NOTICE` in `cwf-manage` and the new `INSTALL.md` line say "skills, agents, hooks and rules". The convention behind all three is `.cwf/docs/conventions/session-hygiene.md` § "Hooks, agents and skills load at session start". Severity: nit.

```cwf-review
state: findings
summary: citation-scan guard re-implements Common::read_regular with a second lookup; gate-note condition computed in cwf-manage, not a Validate module; new tests skip Fixtures and exit from forked children
```