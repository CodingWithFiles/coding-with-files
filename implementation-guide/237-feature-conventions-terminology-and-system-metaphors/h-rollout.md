# Conventions, terminology and system metaphors - Rollout
**Task**: 237 (feature)

## Task Reference
- **Task ID**: internal-237
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/237-conventions-terminology-and-system-metaphors
- **Template Version**: 2.1

## Goal
Ship the alignment set — `alignment-resolve`, the three `.cwf/docs/` doc classes, and the
two misalignment reviewers that consume the set instead of grepping to discover
conventions — and announce the one change an existing install will notice: seven
previously-shipped, previously-unrecorded docs are now hash-recorded.

## Deployment Strategy
### Release Type
- **Strategy**: Direct merge — single-developer project, one squash commit on main
- **Rationale**: Internal tooling; there is no user population to phase across, so the
  meaningful axis is not *how many users* but *what an existing install notices on
  upgrade*. That is what this file addresses.
- **Rollback Plan**: `git revert` the squash commit on main. Self-contained — nothing
  outside the repo depends on it.

### Pre-Deployment Checklist
- [x] All tests passing — `t/alignment-resolve.t` 21 subtests, plus the additions to
      `t/cwf-project-template.t` and `t/exec-changeset-reviewers.t`
- [x] Behavioural layer run in a fresh session — TC-15–TC-18 all pass (`g`, Pass 2)
- [x] `cwf-manage validate` passes — `[CWF] validate: OK`
- [x] Seven exec-phase reviewers run; all findings adjudicated in `f`
- [x] Documentation updated — `.cwf/docs/skills/alignment-review.md` (the contract),
      `glossary.md` (the four new terms), `CLAUDE.md` § Conventions demoted to a pointer
- [ ] Version tag — **human-only**. Not a model action; see below.

## Rollout Plan
### Phase 1: Merge to main
Squash the task branch, fast-forward main, tag. All three are the maintainer's actions.

Version class: **minor**. This adds a new user-visible helper (`alignment-resolve`) and
three new shipped doc directories. It is not major — no wf file-format change, nothing
removed, and the install script is untouched.

### Phase 2: What an existing install gets
No install-script change was needed. `CWF_PAIRS` copies `.cwf` as a whole tree, so
`.cwf/docs/abstractions/` and `.cwf/docs/system-metaphors/` ship on the next update with
no manifest edit. Verified: `install.bash` is not in this changeset.

No config migration is needed either. `alignment.project-docs-path` is new in
`cwf-project.json.template`, but an absent key defaults to `docs` and an absent directory
contributes nothing to the set — so an un-migrated `cwf-project.json` resolves cleanly and
simply yields zero project entries.

### Phase 3: Tamper-evidence upgrade note (TC-20)
**This is the one thing to announce in advance.** Seven files that CwF has shipped for
some time were **not** recorded in `.cwf/security/script-hashes.json` and are now:

```
.cwf/docs/conventions/hash-updates.md          .cwf/docs/conventions/tmp-paths.md
.cwf/docs/conventions/session-hygiene.md       .cwf/docs/conventions/worktree-process.md
.cwf/docs/conventions/shell-hygiene.md         .cwf/docs/glossary.md
.cwf/docs/conventions/subagent-tool-selection.md
```

(Confirmed: `git ls-tree main -- .cwf/docs/conventions` lists all six; `script-hashes.json`
on main contains zero `docs/conventions` entries.)

Consequence: **anyone who has locally edited one of these files will see a sha256
violation on their first `cwf-manage validate` after upgrading.** That is the mechanism
working as designed — a shipped file has been modified and the check says so — but an
unannounced violation reads as a regression in CwF rather than as a report about the
user's own tree, which is why it is stated here before the release rather than explained
afterwards.

The supported response is **not** to silence the check. It is documented in
`.cwf/docs/skills/alignment-review.md`: record the local variant in the project location
(`<project-docs-path>/conventions/*.md`), where it is picked up as a `provenance: project`
entry, and restore the shipped copy. The project location exists precisely so that a
project's own rules never require editing a shipped file.

The four abstractions, `task-nesting.md` and the new `alignment-resolve` are new files, so
they carry no upgrade risk — nobody can have edited them.

## Monitoring
There is nothing running to monitor. The two observable signals after merge are:

- **`cwf-manage validate`** — the tamper-evidence surface above. A violation here is
  information, never something to smooth away.
- **The exec-phase misalignment reviewer's output** — the behaviour this task exists to
  change. The signal to watch is the false-positive bound TC-16 tests: findings raised
  against entries whose `applies-when` the changeset never meets. One such finding is a
  reason to re-read the consumption rule; a pattern of them means the rule is not holding
  and the entry set needs revisiting.

Also watch the resolver header's `dropped` / `defects` counts. Both should be `0` in this
repo; a non-zero count on a normal run means a doc has become unreadable or has breached
the 200-char field cap, not that the reviewer should proceed regardless.

## Rollback Plan
### Triggers
- The misalignment reviewer becomes materially noisier — findings against entries whose
  condition the change does not meet
- `alignment-resolve` fails on a normal run, so the exec phase routinely skips the
  misalignment agent (the exit-1 branch TC-18 exercises)
- The hash-recording of the seven docs proves more disruptive than the tamper-evidence is
  worth

### Procedure
1. **Immediate, no revert needed**: the exec skill already treats resolver exit 1 as
   `error` and skips the agent rather than degrading to a clean review. A broken resolver
   suppresses the review; it does not fabricate one.
2. **Partial**: to drop only the hash-recording, remove the seven `docs/` entries from
   `script-hashes.json` and re-run `cwf-manage validate`. The resolver does not depend on
   them.
3. **Full**: `git revert` the squash commit on main. This also removes the twelve
   `docs/` hash entries, so a previously-edited convention stops reporting a violation.
4. **Analysis**: any rollback should be recorded in `i-maintenance.md`, since the reason
   would be behavioural rather than a crash.

## Success Criteria
- [x] Deployment mechanism confirmed — no install-script or manifest change required
- [x] Consumer-config compatibility confirmed — absent key defaults safely
- [x] Tamper-evidence change announced in advance, with the seven affected files named
- [x] Supported alternative to editing a shipped convention documented
- [x] Rollback path documented at three granularities, including the no-revert case
- [ ] Merge and tag — **maintainer's action, not the model's**

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance 237
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-20's outstanding half is now closed: the upgrade note names the seven files, states the
consequence, and points at the supported alternative. The `alignment-review.md` half was
already verified in `g`.

Two facts were checked rather than assumed during this phase, and both went the reassuring
way: the install script needed no change (whole-tree copy), and an un-migrated
`cwf-project.json` needs no migration (absent key defaults to `docs`, absent directory
contributes nothing).

## Lessons Learned
- Adding a file to `script-hashes.json` is a **user-visible** change whenever that file
  has already shipped unrecorded, even though the file's content is untouched. The
  changeset looks like pure addition; the upgrade experience is a new violation report.
  Worth checking `git ls-tree main` for any newly-recorded path before calling such a
  change invisible.
- A whole-tree install pair means new doc *directories* ship for free. That is convenient
  here, but it also means a new directory under `.cwf/` reaches every consumer without
  anyone editing an install list — so the review question is "should this ship?", never
  "did we remember to ship it?".
