# Multi-check PreToolUse hook plugin architecture - Rollout
**Task**: 241 (feature)

## Task Reference
- **Task ID**: internal-241
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/241-multi-check-pretooluse-hook-plugin-architecture
- **Template Version**: 2.2

## Goal
Ship the plugin-composed tool-check — `CWF::ToolCheck` composition core, the `bash-rules`
and `agent-scope` plugins, the derived-matcher agreement check in `cwf-manage validate`,
and the optional `pretooluse-payload-capture` hook — and state plainly what an existing
install does and does not notice. The short answer is: by default, nothing. The rest of
this file is the evidence for that claim and the two places where it stops being true.

## Deployment Strategy
### Release Type
- **Strategy**: Direct merge — single-developer project, one squash commit on main
- **Rationale**: Internal tooling with no user population to phase across. The meaningful
  axis is *what an existing install notices on upgrade*, not *how many users*. That is
  what this file addresses.
- **Rollback Plan**: `git revert` the squash commit on main. Self-contained; the config
  paths are unchanged, so a revert cannot orphan a user's rules (see Phase 2).

### Pre-Deployment Checklist
- [x] All tests passing — `prove -r t/`: **85 files, 1339 tests**, green. Four new test
      files (`tool-check-compose.t`, `pretooluse-bash-tool-check-compose.t`,
      `tool-check-registration.t`, `pretooluse-payload-capture.t`)
- [x] `cwf-manage validate` passes — `[CWF] validate: OK`, including the new DD13
      matcher-agreement check this task adds
- [x] Both exec-phase reviewers run; dispositions and report hashes recorded in `g`
- [x] Three FR6-frozen files verified unmodified
- [x] Documentation updated — `.cwf/docs/tool-check-rules.md` (+186), `glossary.md`,
      `.cwf/docs/sandboxing.md`
- [ ] **Two security findings referred to the maintainer and not yet actioned** — both
      edit `f-implementation-exec.md`, which belongs to `/cwf-implementation-exec`, not
      to `g` or `h`. See Blockers.
- [ ] Version tag — **human-only**. Not a model action.

## Rollout Plan
### Phase 1: Merge to main
Squash the task branch, fast-forward main, tag. All three are the maintainer's actions.

Version class: **minor**. It adds user-visible surface — the `pretooluse-payload-capture`
hook, the `tool-check.payload-capture` config knob, the `agent-scope` plugin, and a new
`cwf-manage validate` check. It is not major: no wf file-format change, nothing removed,
the install path is untouched, and the pre-existing bash-rules behaviour is pinned
identical by TC-15.

### Phase 2: What an existing install gets — nothing, by default
Three facts were checked rather than assumed, and all three went the quiet way.

**No install change.** `.cwf/install-manifest.json` and `INSTALL.md` are not in this
changeset. Installation copies `.cwf` as a whole tree, so
`.cwf/lib/CWF/ToolCheck/Plugin/` and `.cwf/scripts/hooks/pretooluse-payload-capture` ship
on the next update with no manifest edit.

**No config migration — the layer paths are byte-identical.** The `bash-rules` plugin
reads the same three layers the pre-241 hook read:

```
user-global    $HOME/.cwf/tool-check/bash/settings.json        (perl OK)
checked-in     {root}/.cwf/tool-check/bash/settings.json       (perl IGNORED)
project-local  {root}/.cwf/tool-check/bash/settings.local.json (perl OK, gitignored)
```

Verified against `git show <baseline>:.cwf/scripts/hooks/pretooluse-bash-tool-check`. An
existing rules file keeps working where it sits, and — because the paths did not move — a
rollback cannot strand it either.

**No hook re-registration.** Both shipped plugins declare `SCOPE => ['Bash']`, so the
derived matcher is `Bash`, which is what `.claude/settings.json` already carries and what
the hook's `# cwf-hook-matcher:` directive already declares. Nobody needs to re-run
`cwf-claude-settings-merge` for the tool-check hook.

**The second plugin ships inert.** `agent-scope` carries `ACTIVATION_DEFAULT => 'off'`,
no rules, and no shipped `.cwf/tool-check/agent-scope/` directory. It is a fail-closed
plugin, so this is the load-bearing detail: an install that does nothing gets an
abstaining plugin, not a denying one. Arming it is an explicit local act.

### Phase 3: The two things that are not nothing
**(a) `payload-capture` cannot be enabled from a sandboxed session.** Setting
`tool-check.payload-capture: true` in `cwf-project.json` and running
`cwf-claude-settings-merge` is the supported way to register the capture hook. Under
Claude Code's Bash-tool sandbox on Linux, `.claude/settings.json` is a bind mount and the
helper's atomic `rename(2)` fails `EBUSY`. Confirmed 2026-08-16 during this task; recorded
in `BACKLOG.md` as **High** priority.

The failure is loud (non-zero exit, named cause), which is the good half. The bad half is
that today's only remedy is to re-run the command with the sandbox off — the exact reflex
CwF tells people not to reach for. The knob defaults to `false`, so this blocks an opt-in
feature rather than the upgrade; but anyone who tries to opt in on a sandboxed session
hits it immediately, so it is stated here rather than discovered.

**(b) A new `cwf-manage validate` violation class exists.** `CWF::Validate::Hooks` now
reports a `HOOKS` violation when the hook's declared `# cwf-hook-matcher:` directive
disagrees with the union of shipped plugin `SCOPE` constants. A stock install cannot trip
it — hook and plugins arrive from the same tree copy and agree — so this fires only for
someone who has locally edited a plugin's `SCOPE` or the directive. That is the check
working, and its fix line names the one-command remedy.

No previously-shipped-but-unrecorded file became recorded here (the Task 237 upgrade
hazard). Every new `script-hashes.json` entry is a genuinely new file — the two plugins
and the capture hook — so nobody can have a local edit to it. The five changed hashes are
ordinary content changes to files this task modified.

## Monitoring
Nothing runs to monitor. Four observable signals after merge:

- **Bash still works.** `bash-rules` keeps `FAILURE_DISPOSITION => 'open'` — a tool-check
  must never brick Bash. A user reporting Bash calls denied with no matching rule is the
  single highest-severity signal, and it means the fold, not the rules, is wrong.
- **`cwf-manage validate`** — the matcher-agreement check above, plus the sha256 surface.
  A violation here is information, never something to smooth away.
- **Deny attribution.** A deny now names its plugin. A deny with no plugin id, or one
  attributed to `agent-scope` on an install nobody armed, means the composition is leaking.
- **`payload-capture.jsonl` growth** if anyone enables it — it has a cap and a
  `payload-capture.capped` sentinel; the sentinel appearing routinely means the cap is
  mis-sized, not that capture should be widened.

## Rollback Plan
### Triggers
- Any allow-to-deny regression on the pre-existing bash-rules path (TC-15's premise broken
  in the field)
- `agent-scope` denying on an install that never armed it — a fail-closed plugin escaping
  its `off` default
- The composition core adding measurable latency to every Bash call
- The `payload-capture` registration bug proving to block hook management more broadly
  than the opt-in path

### Procedure
1. **No revert needed, per plugin**: remove or empty the relevant
   `.cwf/tool-check/<plugin>/settings*.json`. An empty rule set abstains — `bash-rules`
   treats it as a strict no-op — so a misbehaving rule set is disarmed without touching code.
2. **Partial**: set `tool-check.payload-capture: false` and re-run the merge helper to
   de-register the capture hook. Independent of the composition core.
3. **Full**: `git revert` the squash commit on main. Safe with respect to user data: the
   layer paths are unchanged, so a reverted install reads the same rules files from the
   same locations. The DD13 validate check disappears with it.
4. **Analysis**: record any rollback in `i-maintenance.md` — the likely causes here are
   behavioural, not crashes.

## Success Criteria
- [x] Deployment mechanism confirmed — no install-manifest or `INSTALL.md` change needed
- [x] Config compatibility confirmed by comparison against the baseline hook — layer paths
      byte-identical, no migration
- [x] Re-registration requirement checked and disproved — derived matcher is `Bash`
- [x] Newly-recorded-file upgrade hazard checked (Task 237's lesson) — none applies
- [x] Both non-silent upgrade consequences named in advance, with priorities
- [x] Rollback documented at three granularities, including the no-revert case
- [ ] Merge and tag — **maintainer's action, not the model's**

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance 241
**Blockers**: Two security findings from the `g`-phase changeset review remain unactioned
and are the maintainer's call, since both edit `f-implementation-exec.md` and so belong to
`/cwf-implementation-exec`: (1) narrow `**State**: deferred by the helper, then covered by
the scoped review above` to `**State**: deferred` alone and name the code half as a
self-review; (2) defang the quoted hostile payload in the committed record while retaining
its sha256. Neither blocks merge; both change what the permanent record says.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The upgrade story turned out to be smaller than the changeset (+3,501 lines) suggests, and
that is worth stating as a result rather than a relief: the surface that reaches an
existing install is one inert plugin, one off-by-default hook, and one new validate check
that a stock tree cannot trip. Everything else is internal restructuring behind a
behaviourally-pinned boundary.

The one real defect surfaced by this phase's checking is the sandbox `EBUSY` bug, and it
was found during implementation rather than here — this phase established its *blast
radius*, which is confined to the opt-in capture feature because the matcher did not change.

## Lessons Learned
- **"Does this need re-registration?" is answerable deterministically and should be asked
  every time a hook changes.** Here it reduced to comparing two `SCOPE` constants against
  one settings matcher — a five-minute check that removed a whole class of upgrade note.
  The version of this file that assumed re-registration was needed would have been wrong.
- **Config-path stability is a rollback property, not just an upgrade property.** Because
  `.cwf/tool-check/bash/` did not move, revert is safe. Had the plugin split renamed that
  directory, rollback would have stranded every user's rules — and nothing in the design
  phase would have flagged it, because rollback safety is not a design-review question.
- **A default-off fail-closed plugin needs its default stated in the rollout note, not
  just in the code.** `ACTIVATION_DEFAULT => 'off'` is the only thing standing between a
  quiet upgrade and a plugin that denies subagent Bash calls on every install. That is a
  large consequence resting on one constant, and the rollout note is where a reader
  actually looks for it.
