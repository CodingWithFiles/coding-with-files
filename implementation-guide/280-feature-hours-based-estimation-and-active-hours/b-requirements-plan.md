# Hours-based estimation and active-hours measure - Requirements
**Task**: 280 (feature)

## Task Reference
- **Task ID**: internal-280
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/280-hours-based-estimation-and-active-hours
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Hours-based estimation and active-hours measure.

**Provenance.** Ported from the deleted `chore` 280, whose first requirements-review round
(run `eaafaa6f4bd9-1790102345`) had its findings applied before the owner re-typed the task
as a `feature`. That round's record is kept below as superseded evidence; this file then
had a fresh round.

### Owner decisions carried from the task plan's Open Decisions
Restated in full; they bind every later phase.
- **D1 — Unit is hours, on both sides.** The plan estimates **hours**, not days; the
  retrospective compares estimated hours against **actual hours**. Actual hours are the
  agent's **active** time: time spent waiting on an absent human is excluded.
- **D2 — Actual hours are computed, not estimated.** A deterministic helper derives them from
  the harness's session transcripts. The retrospective author does not guess them.
- **D3 — Per-phase breakdown is kept.** The plan gives an hours estimate per phase; the
  retrospective compares estimate and actual per phase and in total.
- **D4 — Complexity tier and risk register are the existing fields.** The plan's
  `Complexity: Low|Medium|High` line and `## Risk Assessment` section serve as the tier and
  the register **as they are**. Do not redesign them.
- **D5 — No template-version bump.** Templates stay at `Template Version: 2.1`.
- **D6 — Rollout `X days` monitoring lines are out of scope.** They are a calendar monitoring
  period, not an effort estimate. Do not change them.
- **D7 — Detect the transcript shape and stop early if it has changed.** The transcripts are
  JSONL, and every value sits under a key. The measure checks every key it **uses** for
  presence, location and type. If any key has moved or changed shape, the measure stops with
  a named error instead of computing around it. Keys it does not use are ignored. Entries
  differ by kind (many kinds carry no `timestamp` or `gitBranch`), so "a used key" is judged
  per entry kind: a key is required only on the kinds that use it (NFR5).
- **D8 — One task, not split.** The owner kept the measure in this task, citing
  `~/bin/claude-session-hours` (see Prior Art). This was decided after the plan review
  recommended splitting. For the record: what carries over as-is is the interval merge and
  the directory resolution; task filtering, the phase split, subagent time, human-wait
  exclusion, shape detection and `cwd` confinement are new. The owner then re-typed the
  task as a `feature` so the measure gets a design phase.

**Scope note.** D2 and D3 widen the task past the task plan's framing (plan template only).
The owner made that call at requirements, and it stands. The task plan's retrospective
sub-step (refresh R4, R5 and R6 in the Task 219 BACKLOG R-list) is unchanged.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Core Features
- **FR1 — The plan asks for an hours estimate per phase.** A newly created task's
  `a-task-plan.md` asks for estimated active hours per phase and a total, and no longer asks
  for days. It points to the glossary definition of "active hours" (FR6). The prompt is one static
  list covering every phase, marked "n/a for phases your task type lacks". The shared pool
  template cannot vary per type (`.cwf/docs/abstractions/central-template-pool.md`
  § "Where it leaks"), and no new copier splice is added for this.
  - AC: a freshly created task has no `days` effort prompt in `a-task-plan.md`, and does
    have a per-phase hours prompt with a total.
- **FR2 — The retrospective compares estimated and actual hours per phase.** A newly created
  task's `j-retrospective.md` has an estimated-vs-actual block in hours, per phase and in
  total, with a variance and a line naming the measure that produced the actual figures. It
  has no `days` duration or per-phase `days` rows. The list is static, like FR1's.
  - AC: as FR1, for `j-retrospective.md`, plus the measure-source line.
- **FR3 — Actual active hours per phase are computable for a task.** Given a task, a
  maintainer or agent can obtain that task's actual active hours, deterministically, from
  the local session transcripts: per phase and in total. Human-wait time is excluded (D1).
  **Overlapping intervals are merged, not added up.** That covers parallel subagents (the
  five plan reviewers), the parent session and its subagents, and concurrent sessions on
  the same task. The figure is wall-clock active time, not agent-hours.
  - AC: on a fixture with known timestamps, the reported hours equal the hand-computed
    values, with and without human-wait gaps.
  - AC: a fixture with parallel subagents reports the merged span, not the sum.
  - AC: run twice on unchanged inputs, it reports identical output. (No reading of the
    clock enters the result: an open phase ends at its last recorded activity, NFR2.)
- **FR4 — Time is attributed to the right task and phase.** Only time spent working on the
  given task counts, including its subagents. Time on other tasks, other branches or other
  projects does not, even when sessions overlap in time. Each interval is attributed to the
  phase in progress at that moment.
  - **Phase boundaries survive history rewrites.** The checkpoint commits are amended and
    rebased (`--onto`) in this project, so a boundary must come from a source that a rewrite
    keeps. All timestamps are normalised to UTC before comparison.
  - **Unattributed time is reported, not dropped.** Activity inside the task's time window
    that cannot be attributed to a phase (e.g. the plan written before the task branch
    existed) is reported as a separate figure.
  - **Membership survives branch renames and detached HEAD.** A task's time can sit under
    several branch names (this task: a deleted `chore/280-…` branch, `feature/280-…`, and a
    briefly misnamed variant), plus `main` and detached-`HEAD` spans. Membership is not
    decided by one exact branch name. Activity that cannot be tied to the task with
    confidence goes into the unattributed figure; it is never silently dropped.
  - AC: a fixture with interleaved activity on two tasks attributes each interval only to
    its own task.
  - AC: a fixture spanning two phases splits the time at the boundary. A fixture whose
    checkpoint commit was amended, or whose timestamps mix offsets, splits it at the same
    point.
  - AC: a fixture with activity before the first boundary reports it as unattributed.
  - AC: a fixture whose task spans a renamed branch and a detached-`HEAD` interval counts
    or reports every interval; none is dropped.
- **FR5 — The retrospective guidance uses the measure and states its rule.** The existing
  guidance sites (`.claude/skills/cwf-retrospective/SKILL.md` "calculate variances", and
  `.cwf/docs/workflow/workflow-steps/retrospective.md` variance-analysis lines) name the
  one command that produces actual hours. They tell the author to use it rather than
  estimate, and to fill FR2's measure-source line. They point to the glossary definition
  (FR6) of "active hours" and the human-wait rule rather than restating it.
  - AC: both sites name the command and point to the glossary entry.
- **FR6 — The glossary defines the terms and reconciles the transcript-parsing rejection.**
  - **Definition.** The glossary gains one canonical entry for "active hours": wall-clock
    time with overlaps merged (FR3), excluding human-wait. The entry states the human-wait
    rule (end of turn awaiting a prompt, plus any case design adds) and the cases the rule
    cannot detect. The templates (FR1, FR2) and guidance (FR5) point to it.
  - **Reconciliation.** `.cwf/docs/glossary.md` (the ledger entry, ":507-518") records that
    "the rejection of transcript parsing stands". The objection there is to **run
    attribution** resting on an undocumented format that "a build change can break
    silently". This task reconciles rather than reverses, following Task 279's pattern:
    the rejection stands for run/reviewer attribution and for any gate. A read-only,
    advisory measure may parse transcripts because D7 turns a format change into an early,
    named stop, not a silent break. (FR4's attribution of *time to phases* is not run
    attribution.)
  - **The limit lives with the code too.** The measure's own header and usage text state
    that it is advisory only, and that its output must not feed a gate or run/reviewer
    attribution.
  - AC: the glossary defines "active hours" and the human-wait rule in one entry; states
    the carve-out and its reason, and no longer reads as an unqualified ban; the measure's
    header and usage text carry the advisory-only limit.
- **FR7 — Retrospective sub-step: Task 219 R-list refresh.** Restated from the task plan. In
  `BACKLOG.md`'s "Task 219 cross-project friction remediation" entry, R4 is marked delivered
  by Task 228, R5 shows its current per-part state, verified against the tree, R6 is marked
  delivered by this task, and the `### Priority` delivered-by line agrees. This is done in
  this task's retrospective and committed with it.

### User Stories
- **As a** CwF maintainer **I want** plans to estimate active hours per phase and the
  retrospective to report measured active hours **so that** estimation error shows up as a
  number, not as fiction written in days.
- **As a** retrospective author **I want** actual hours computed for me **so that** I do
  not reconstruct them from memory.

## Non-Functional Requirements
### Performance (NFR1)
- Target (not an acceptance criterion; machine- and corpus-dependent): measuring one task
  finishes in under 10 s on this repository's transcript set.

### Usability (NFR2)
- Output is human-readable hours per phase, unattributed time, and a total, to one decimal
  place.
- **The open phase is labelled, not treated as partial.** The retrospective runs while its
  own phase is still in progress. That phase is measured up to its last recorded activity
  (not the clock, so FR3's determinism holds) and marked open, and the total is marked as
  including an open phase. This is distinct from NFR5's "unmeasured".
  - AC: a fixture whose last phase has no closing boundary reports it as open, with a
    labelled total, not as unmeasured.

### Maintainability (NFR3)
- The measure is deterministic code (Perl, core modules only), not prose instructions to a
  model. It has tests under `t/` that use fixture transcripts, never live ones.

### Security (NFR4)
- **FR4(c) — untrusted content.** Transcripts hold user, tool and web content, and FR2 puts
  the measure's output into a wf file that later reaches a model. The measure reads only
  structural fields (timestamps, message role/kind, branch, cwd, session and subagent
  linkage). No transcript-derived string, whether content or structural, appears in stdout,
  stderr or any diagnostic. Diagnostics give counts, file names it chose and line numbers,
  never line text.
  - AC: a fixture with a marker string in message content, in a branch field, and in a
    malformed line never shows the marker on stdout or stderr.
- **FR4(a)/(b) — commands.** Every git call is list-form or goes through
  `CWF::Common::capture_git`. Strings read from transcripts are only compared, never passed
  into a command. The task argument is validated as a task number before it keys any path
  or git call.
- **FR4(d) — environment.** The transcript-dir derivation names every environment variable
  it reads (at least `$HOME`, and any harness config-dir override if honoured). Each is
  resolved to an absolute path, and a value containing `..` is refused.
- **Path confinement.** It reads only this project's transcript directory. Because the
  directory-name encoding is lossy (`/` and `.` both map to `-`), an entry counts only if
  its own `cwd` is the repository root or one of its worktrees. Entries that fail this are
  counted and reported (NFR5), not measured. Files are found only by listing that
  directory (and its subdirectories); only regular files are read, and symlinks are not
  followed. IDs and paths found inside transcripts are only compared against names that
  listing produced; they never build a path.
- It writes nothing outside stdout/stderr, and changes no file under `~/.claude/`.

### Reliability (NFR5)
- **No silent zero.** A phase that has a recorded boundary or a finished status but no
  attributed activity is reported as **unmeasured**, never as `0` hours. That is how
  missing, unreadable or retention-pruned transcripts show up, and how work done on
  another machine or in a cloud session shows up. A `Skipped` phase, or one the task type
  lacks, reports `n/a`, not unmeasured. A total that includes an unmeasured phase is
  labelled as such.
  - AC: a fixture with a finished phase and no transcript activity reports it unmeasured;
    a skipped phase reports `n/a`.
- **Shape change stops early (D7).** For each entry kind the measure uses, the keys it
  uses on that kind must be present, where expected, and of the expected type. If one is
  missing, moved or retyped, the measure stops with a named error saying which key, on
  which kind, in how many entries. It never computes a number around the change. Entry
  kinds the measure does not use are ignored, and a key absent from a kind that never
  carries it is not a shape change.
  - AC: fixtures with a used key renamed, moved, or retyped each stop with the named error
    and print no hours.
  - AC: a fixture mixing entry kinds that legitimately lack `timestamp` or `gitBranch`
    does not stop.
- Malformed (non-JSON) lines are skipped and counted, and the count is reported.
- Entries excluded by the `cwd` check are counted and reported.

## Constraints
- Historical task files are not rewritten. Old day-based plans and retrospectives stay valid,
  and no reader of plan files may break on either shape.
- The transcript location and format belong to the Claude Code harness. CwF depends only on
  the keys FR3/FR4 need, and D7/NFR5 cover them changing.
- Hashed files follow `hash-updates.md`, and recorded permissions are a ceiling.
- Template version (D5), rollout lines (D6), no per-type splice (FR1), and cross-machine
  transcripts (NFR5) are stated once, where cited.

## Prior Art
`~/bin/claude-session-hours` (owner's script, outside this repo; core Perl modules only) already
estimates work time from the same transcripts. It:
- reads `user`/`assistant` entry timestamps from a project's top-level `*.jsonl` (subagent
  transcripts excluded);
- splits them into sessions wherever the gap exceeds `--gap` minutes (default 30) and sums
  session spans;
- resolves a repo path to its `~/.claude/projects/-<encoded>` dir (with a dot→dash fallback);
- merges overlapping sessions across projects into wall-clock time.

**Reuse it, don't reinvent it.** The implementation plan starts from its algorithm (gap
sessioning, interval merge) and its dir resolution. What it lacks against this task:
task/branch filtering (FR4), per-phase split (FR3/D3), subagent time (FR3/FR4), human-wait
exclusion (D1), shape detection (D7), and the `cwd` confinement check (NFR4). Its gap rule
counts waits on a human shorter than the threshold as active time, and cuts long unattended
tool runs out; FR5 must state whichever rule replaces or keeps it. It lives in `~/bin`, not
in the repo, so CwF vendors an adapted copy; what happens to the external script is the
owner's business, not this task's.

**In-repo mechanisms to build on, not re-derive:**
- Phase set: `CWF::TaskLayout::resolve` (`.cwf/lib/CWF/TaskLayout.pm`). Consumers must go
  through it; its `determined` flag has the same shape as NFR5's "no silent zero".
- Phase boundaries: the checkpoint commits `cwf-checkpoint-commit` writes, and
  `checkpoints-branch-manager show-history`.
- Repo root and paths: `CWF::Common::find_git_root`, `CWF::Common::path_contained`
  (NFR4 confinement), `CWF::Common::capture_git` (NFR4 commands).
  `CWF::Common::scratch_parent` (`Common.pm:120-125`) is a **similar but different**
  encoding: it maps only `/` to `-` and prefixes the scratch base, while the harness
  transcript directory also maps `.` to `-`. Do not reuse it as-is; design decides
  whether to extract a shared encoder or write the harness one separately.
- New-helper naming and registration: `docs/conventions/design-alignment.md`,
  `docs/conventions/perl.md`.

## Open Questions for Design
Settled in `c-design-plan.md`.
- Starting from the prior art: keep its gap-threshold rule, replace it with end-of-turn
  detection, or combine the two?
- Which source gives phase boundaries that survive amend/rebase (FR4): author dates, the
  checkpoints branch, or wf-file `Status` transitions?
- What bounds the task's time window, so pre-branch work can be reported as unattributed
  (FR4)?
- How is task membership decided so that it survives branch renames, re-typing and
  detached `HEAD` (FR4): task number in the branch, task directory, the task stack, or a
  combination? And how are worktree sessions and subagent transcripts joined to their
  parent without building paths from transcript IDs (NFR4)?
- Human-wait detection: is end-of-turn enough, and is a pending permission prompt
  distinguishable from a long-running tool call?
- Where does the measure live (new helper vs subcommand of an existing one) and where is it
  documented?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — two: template shape and guidance (FR1, FR2, FR5, FR6) and the measure (FR3, FR4). FR7 is a few BACKLOG lines.
- [ ] **Risk**: Are there high-risk components that need isolation? No — read-only helper; NFR4/NFR5 bound it.
- [x] **Independence**: Can parts be worked on separately? Yes — the template change ships without the measure.

1 of 5 signals triggered. The plan review recommended splitting anyway; the owner kept one
task (D8), re-typed as a `feature` so the measure gets a design phase.

## Acceptance Criteria
The per-requirement ACs above are the criteria; this list only indexes them.
- [ ] AC1: FR1, FR2 ACs.
- [ ] AC2: FR3, FR4 ACs.
- [ ] AC3: FR5, FR6 ACs.
- [ ] AC4: NFR2, NFR4, NFR5 ACs.
- [ ] AC5: This task's own retrospective reports its actual hours using the new measure.
- [ ] AC6: FR7 R-list refresh committed in the retrospective.
- [ ] AC7: `prove -r t/` is green and `cwf-manage validate` is clean.

## Plan Review — requirements (superseded: chore 280 round, retained as evidence)

This round reviewed the chore's file before its findings were applied; each lens file's
`# Author Response` records what was done. Its States are stripped to prose so the round
below is the only live record.

Plan revision reviewed: `eaafaa6f4bd9d432c8add38388fe49afd58daa89`
Run key: `eaafaa6f4bd9-1790102345`

### Security Review

Recorded state in that round: findings.

Summary: the transcript-hours measure lacks shell-safety rules for its git calls and transcript-derived strings, doesn't name the env vars its path uses, can read another project's transcripts because the lossy directory name is not checked against each entry's cwd, and may leak transcript content through diagnostics into the retrospective

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/requirements/eaafaa6f4bd9-1790102345/security.md`

### Best-Practice Review

Recorded state in that round: findings.

Summary: time in concurrent subagents has no rule for adding versus merging overlaps, so "actual hours" is undefined for parallel reviewers; the human-wait question also ignores the documented Stop/Notification hook events

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/requirements/eaafaa6f4bd9-1790102345/best-practice.md`

### Improvements Review

Recorded state in that round: findings.

Summary: per-type phase rows in the hours templates force new template-copier generation code where a static all-phase list suffices; human-wait/measure-location requirements triplicated; mechanism-shaped perf clause; ACs duplicated; measure/template split worth surfacing to owner

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/requirements/eaafaa6f4bd9-1790102345/improvements.md`

### Robustness Review

Recorded state in that round: findings.

Summary: parallel subagent time could be summed not merged, the always-open retrospective phase trips the no-partial-total rule, unattributed pre-branch time drops silently, commit-based phase boundaries shift under rebase, and two requirements have no acceptance criteria

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/requirements/eaafaa6f4bd9-1790102345/robustness.md`

### Misalignment Review

Recorded state in that round: findings.

Summary: per-type phase rows in shared pool templates break the pool's no-per-type-wording rule unless a splice is argued for; transcript parsing contradicts the glossary's standing rejection with no reconciliation; in-repo phase-set/checkpoint/path utilities omitted from prior art

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/requirements/eaafaa6f4bd9-1790102345/misalignment.md`

## Plan Review — requirements

Plan revision reviewed: `0184217cbc97a30d35153ba22d3ac0833ac76d19`
Run key: `0184217cbc97-1790105008`

### Security Review

**State**: findings

Summary: transcript-derived IDs could still be used to build file paths, and symlinked or non-regular files are not excluded; the "advisory only, never a gate or run attribution" limit on the new transcript parser is recorded only in the glossary, not where the code lives

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/requirements/0184217cbc97-1790105008/security.md`

### Best-Practice Review

**State**: no findings

Summary: requirements for the hours-estimate templates and the transcript-based active-hours measure are consistent with the claude-code and perl best-practice sources; last round's overlap-merge finding is applied and its hook-events finding was rejected by the owner with a stated reason

### Improvements Review

**State**: findings

Summary: existing Stop/UserPromptSubmit/Subagent hooks could log active intervals from documented payloads, removing transcript parsing, shape detection, the glossary carve-out and most path/leak rules (owner call vs "use transcripts"); "most already exists" premise for one task is weak; decisions restated in 3 places

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/requirements/0184217cbc97-1790105008/improvements.md`

### Robustness Review

**State**: findings

Summary: the transcript shape check would stop on entry kinds that normally lack the key, branch-name task membership loses renamed and detached-HEAD time for this very task, the open phase measured to now breaks the identical-output criterion, and no-silent-zero has no detection signal or test

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/requirements/0184217cbc97-1790105008/robustness.md`

### Misalignment Review

**State**: findings

Summary: Prior art presents scratch_parent's slash-only dash encoding as reusable for the harness transcript dir, which also dashes dots — wrong dir for dotted repo paths; "active hours"/"human-wait" enter templates and guidance with no canonical glossary definition

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/requirements/0184217cbc97-1790105008/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Met. The design departs from FR4 in two places, other-branch time and
pre-first-boundary time; both were owner decisions. See `j-retrospective.md`,
"Requirements vs design: a recorded disparity".

## Lessons Learned
See `j-retrospective.md` (What Could Be Improved, Key Learnings).
