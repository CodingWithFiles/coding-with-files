# Own the phase-set/task-directory contract - Maintenance
**Task**: 265 (feature)

## Task Reference
- **Task ID**: internal-265
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/265-own-the-phase-set-task-directory-contract
- **Template Version**: 2.2

## Goal

Define what has to stay true for `CWF::TaskLayout` to remain the owner of the
pair *(task directory, phase set)*, and give the runbook for the three failure
modes this task's own passes produced.

## What Is Mechanically Enforced

`CWF::Validate::PerlConventions` scans `.cwf/scripts` and `.cwf/lib/CWF` and
carries four rows relevant to this task. They run on every
`.cwf/scripts/cwf-manage validate`, so a violation is caught at the point of the
edit rather than at review.

| row | fires on | why |
|---|---|---|
| `phase_set_contract` | `get_workflow_files(...)` | Returns a bare arrayref, which cannot distinguish an empty phase set from an undeterminable one — and consumers read the first as "terminal". |
| `phase_set_owner` | `CWF::WorkflowFiles::V2[01]::(phase_set\|get_workflow_files)(...)` | A backend answers for a *type*. Picking the backend, detecting the format and sniffing the type are the derivations the owner exists to hold. |
| `task_type_sniff` | `(^\|\A)[0-9.]+-([a-z]+)-` | Three copies of this sniff existed and every one ended `\|\|= 'feature'`, which is how an unparseable directory name got measured against somebody else's phase set. Keyed on shape, matching **either** anchor. |
| `state_metric_context` | `my @x = state_done(...)` | `undef` in list context is a one-element list containing `undef`, which is **true** — so `if (my @r = state_done($d))` succeeds precisely when the answer is "unknown". |

Each row carries an exemption list. **Adding a path to an exemption list is a
decision, not a formality**: the lists are short and each entry has a stated
reason in the module's header comment. If a new file needs exempting, the reason
goes in the same commit.

## What Is Not Enforced, and Must Be Watched

Two routes are deliberately not rows, and this is the real maintenance burden.

### 1. A consumer re-implementing the presence loop

Reaching the phase set through the owner does **not** stop a consumer testing
presence itself with a bare `-f`. This is not regex-detectable and it is not
closed. Its history in this one task is the argument for watching it:

- Pass 1 declared the route closed while `context-inheritance-v2.1` ran exactly
  that loop.
- Pass 2 declared it closed again while `security-review-changeset` tested
  presence at two sites.
- Pass 3 found a *third* bare `-f` loop, in `context-inheritance-v2.0`.

Three passes, three claims of closure, three counter-examples. The module's
comment therefore claims nothing and says *"check the site, do not trust this
paragraph to have counted them for you."* Maintain that posture.

**What is actually true**: `compare()` is the only producer of `present`, so a
consumer that wants presence without re-deriving it has exactly one place to get
it. Consumers inside the phase-set completion and gating path do not re-derive,
because a wrong answer there is a wrong *status*; consumers elsewhere still test
presence themselves, where a wrong answer is a wider *diff*.

**The rule for a new consumer**: classify presence on `lstat` + `-f _` (reusing
the stat buffer), never a bare `-f`. A bare `-f` follows a symlink, so a planted
symlink at an expected phase name reads as a present, readable phase file.

### 2. Hand-built JSON in an agent-read emit

`extract_headers` copies heading lines **verbatim** into a document an agent
parses. Pass 3 replaced four hand-built emitters with `JSON::PP` encodes for
exactly this reason — and the argument for an encode over an escape helper is
the maintenance argument: Pass 2 *added a print line to that emitter and forgot
to escape it*, in the same commit as the paragraph explaining that the sink is
dangerous. A print line that no longer exists cannot be forgotten.

**Two known interpolators remain** and are recorded in `h-rollout.md` as open:
the markdown branch of both `context-inheritance` backends (safe today by two
verified properties, not by design), and `template-copier-v2.0:361` /
`-v2.1:762`.

**The rule for a new emit**: build a data structure and encode it. Never
interpolate a name, title, path or status between literal quotes. Note
`->utf8` stays unset — `PERL5OPT=-CDSLA` already puts a UTF-8 layer on STDOUT,
and setting both double-encodes.

## Runbook

### Symptom: a task reports a confident 0% when its directory is not empty
- **Diagnosis**: `_get_all_statuses` is taking `files_seen` from `present`
  alone. `present` answers *"which expected files are readable phase files"*;
  `files_seen` answers *"is there anything here yet"*. They are different
  questions, and using the first for the second sends an all-symlink directory
  down the D3 row-2 branch — the row `c-design-plan.md` says must not move.
- **Check**: `CWF::TaskState.pm` around the `files_seen` computation. It must add
  `grep { $_->{reason} ne 'absent' } @{ $cmp->{missing} }` to the `present`
  count. Row 3 (unknown) and row 2 (genuinely fresh) are discriminated **only**
  by that term.
- **Regression test**: `t/task-state.t`, *"D3 row 3: a directory of symlinked
  phase files is unknown, not fresh"*.

### Symptom: a structural map or status map will not parse in an agent's hands
- **Diagnosis**: an emitter has gone back to interpolation, or a new field was
  added to an encoded structure by `print` rather than by the hash.
- **Check**: `context-inheritance-v2.{0,1}` and `status-aggregator-v2.{0,1}`.
  Every JSON path must terminate in a single `JSON::PP->new->...->encode(...)`.
- **Regression tests**: `t/phase-set-consumers.t` TC-19d, TC-20d, TC-20e. TC-20d
  asserts the title **round-trips byte for byte**, not merely that no key was
  forged — an escaper that mangles the title would pass an absence check.

### Symptom: the subtask-closure gate opens on a task nobody can assess
- **Diagnosis**: an undeterminable phase set is being read as an empty one.
  Empty means *terminal* to `CWF::SubtaskGate`; undeterminable must not.
- **Check**: the contract is `{determined => 1, files => [...]}` /
  `{determined => 0, files => undef}`. A consumer that reads `files` without
  first reading `determined` has the bug. `phase_set_contract` catches the
  `get_workflow_files` route into this; nothing catches ignoring `determined` on
  a correct call.

### Symptom: `validate` reports off-set files
Not a fault. Off-set files are **reported, never blocking** — a task migrated
between formats, or created before a phase set changed, carries them
legitimately. Five such lines are expected on this repository today. Detection
is top-level only (recorded open in `h-rollout.md`).

## Scheduled Maintenance

### On the removal of the v2.0 format
This is the single largest cleanup this task leaves queued, and several
carve-outs expire together with it:

- `status-aggregator-v2.0`'s accepted unguarded arithmetic, and the residual
  subtest in `t/versionrouter.t` that pins where that exposure now is. **Read
  that subtest's note before deleting it** — it is written to fail if someone
  *guards* v2.0 rather than removing it, which already happened once in Pass 3.
- The `V20` half of `phase_set_owner`'s pattern and its exemptions.
- `context-inheritance-v2.0` and its emitter.
- The `detect_version` default question disappears entirely: with one format
  there is nothing to route.

### Periodic
- **Dead-code audit** (`.cwf/docs/dead-code-audit.md`). This task leaves seven
  `@EXPORT_OK` names with no importer and two dead `use File::Basename` imports,
  recorded and deliberately not removed in a security pass. They are audit
  fodder, not defects.
- **Re-read the two unenforced routes above** whenever a new phase-set consumer
  lands. Nine consumers migrated onto this owner; the tenth is where the
  regression will be.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 265
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Maintenance surface documented. No automated monitoring applies — this is a
documentation-and-helper system with one maintainer and no runtime.

Four conventions are mechanically enforced by `PerlConventions` and run on every
`validate`. Two routes are not enforceable and are named as such, with the
in-task evidence for why claiming otherwise is a mistake: closure of the
presence route was asserted twice and falsified twice.

## Lessons Learned

- **A rule that cannot be mechanically checked should say so loudly.**
  `PerlConventions`' longest comment is the one explaining what it does *not*
  cover, and it earned that length by being wrong twice. A rule trusted as
  coverage it does not have is worse than an absent rule.
- **Maintenance documentation is the right home for a carve-out's expiry.**
  Four separate v2.0 concessions are scattered across the code as local
  comments; the only place they appear as one list that expires together is
  here. Whoever removes v2.0 needs the list, not four discoveries.
- **The regression tests worth naming are the ones asserting a property, not an
  absence.** TC-20d asserts the title round-trips; asserting only "no forged key"
  would pass for an escaper that destroys the data it escapes.
