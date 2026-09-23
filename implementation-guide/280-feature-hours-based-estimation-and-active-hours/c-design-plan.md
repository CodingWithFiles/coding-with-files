# Hours-based estimation and active-hours measure - Design
**Task**: 280 (feature)

## Task Reference
- **Task ID**: internal-280
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/280-hours-based-estimation-and-active-hours
- **Template Version**: 2.1
- **Review Anchor**: a0ec833179e9a8eea65229c0b00668bfbba69f55
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for Hours-based estimation and active-hours measure.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Carried Decisions
Restated from `b-requirements-plan.md` because they bind this design:
- **Transcript parsing, not a hook ledger.** The owner confirmed it at design entry after
  comparing the two: the parser reads data the harness already keeps, has no install
  surface and covers history; a ledger adds hooks, a state file and a task-stack
  dependency, and still needs the same reader. (Requirements review rejected the ledger;
  the owner re-confirmed.)
- **D7:** check the keys the measure uses, per entry kind, and stop early on a change.
- **Advisory only:** output never feeds a gate or run/reviewer attribution (FR6).
- **Static all-phase template lists, no copier splice (FR1, FR2).** No version bump (D5).

## Evidence Gathered for This Design
Measured on this repository's transcript directory (46 sessions, 1487 subagent files),
reading key names, JSON types and structural enums only (scratch scripts
`survey-keys.pl`, `survey-turns.pl`; no content read):
- **Layout.** Main sessions are `<projects>/<encoded>/<uuid>.jsonl`; subagents are
  `<projects>/<encoded>/<uuid>/subagents/agent-<hex>.jsonl`. The directory listing alone
  joins a subagent to its session; no ID from content is needed.
- **Timed kinds.** `user`, `assistant`, `attachment` and `system` (any `subtype`) always
  carry `timestamp`, `cwd`, `gitBranch` (strings) and `isSidechain` (bool). Every other
  kind (`mode`, `ai-title`, `file-history-*`, `queue-operation`, …) lacks at least one of
  them and is not used.
- **Turn end.** `system` entries with `subtype` `turn_duration` close each main-session
  turn. Present in all 46 sessions (2568 markers, 2128 human prompts).
- **Human prompt.** A `user` entry whose `message.content` is a string and which is not
  `isMeta`. Tool results are `user` entries with array content.
- **Subagent end.** A subagent `assistant` entry with `message.stop_reason` `end_turn`.
- **Within-turn gaps** (not after a turn end, not before a prompt): <1 min 94 965;
  1–5 min 1179; 5–10 min 43; 10–15 min 12; 15–30 min 33; >30 min 61. Foreground tool calls
  cap at 10 min, so the 94 gaps over 15 min are waits (permission prompts, a suspended
  machine), not work.
- **Directory encoding.** `~/.claude/projects` names map every non-alphanumeric character
  to `-` (e.g. `rustc-1.85.0-src` → `rustc-1-85-0-src`, `/var/disk/…` → `-var-disk-…`).
- **Checkpoint subjects.** `Task <num>: Complete <stem with spaces> phase` (written by
  `cwf-checkpoint-commit:129-130`), plus the retrospective's
  `Task <num>: Complete retrospective — …`. A task has several per phase (rework,
  checkpoints-branch cherry-picks).

## Key Decisions
### Architecture Choice
- **Decision**: A pure library `CWF::ActiveHours` that turns transcript files plus
  phase boundaries into a report, and a thin helper `cwf-active-hours` that gathers the
  inputs (repo root, task, phase set, statuses, checkpoint times, transcript directories)
  and prints the report.
- **Rationale**: Testability first. Every rule in FR3/FR4/NFR5 is exercised by calling
  library functions on fixture files and a fixture boundary list, with no git repository
  and no real `~/.claude`. The helper stays a wiring layer, the shape
  `security-review-changeset`/`CWF::ReviewCapture` already use.
- **Trade-offs**: One more module to hash and maintain, against a single script whose
  rules could only be tested end-to-end.

### D-A: Human-wait rule — end of turn, human prompt, and a 15-minute cap
Answers the requirements' open question "keep the gap rule, replace it, or combine".
**Combine.** A transcript's timed entries are first **stable-sorted by timestamp** (file
order breaks ties). File order is not time order: one recent session had 278 of 6146
entries earlier than their predecessor. Each entry keeps its own turn-end and prompt
markers through the sort. Between two consecutive sorted entries, the gap is **wait**, not
active, when any of these hold:
1. the earlier entry is a turn end (`system`/`turn_duration`; for a subagent, an
   `assistant` with `stop_reason` `end_turn`);
2. the later entry is a human prompt (main sessions only);
3. the gap exceeds **15 minutes** (`use constant GAP_CAP => 15 * 60`).

An active gap is tagged with the **earlier** entry's branch and `cwd`: the work in the
gap began under that entry. So the turn that runs `git checkout -b` counts to whatever
branch it started on.

Every other gap is active. Rule 1 ends a turn when the agent stops and waits. Rule 2
covers an interrupted turn that wrote no turn end. Rule 3 catches a wait **inside** a turn
that the transcript cannot name: a permission prompt, or a suspended machine. The 15-minute
value sits above the 10-minute foreground tool cap and below the observed long-gap
cluster.
- **Undetectable cases (go in the glossary entry):** a permission prompt or other
  mid-turn wait **shorter than 15 minutes** counts as active; a background command or
  background subagent running while the main agent waits counts only through the
  subagent's own transcript (a background shell command has none, so its runtime is
  wait); work on another machine or in a cloud session is not visible; sessions the
  harness has already pruned are missing, and when only some of a phase's sessions are
  pruned the phase under-counts with no flag; work in a worktree outside the repository
  root is not found (D-D); rework done before a checkpoint is **amended** is attributed to
  the next phase, because the amend keeps the original author time (D-C).
- **Rejected:** end-of-turn alone (counts 94 long permission/sleep gaps as work); the
  prior art's 30-minute gap alone (counts every human wait under 30 minutes as work, the
  opposite of D1).

### D-B: Task membership — the task number parsed from `gitBranch`
An entry belongs to the task when `CWF::TaskPath::parse_branch(gitBranch)` yields exactly
the task number. Any type, any slug: `chore/280-…`, `feature/280-…` and a misnamed
`feature/280-…-measure` all match; `feature/2800-…` and `bugfix/28-…` do not. Subtask
branches (`280.1`) do not count toward 280.
- **Unattributed** is task-window time that belongs to no phase. It has two sources:
  active time on any other branch (`main`, `HEAD`, another task) inside the task window,
  in a transcript file that also has task activity; and task-branch time after the last
  boundary when no phase is left open (D-C). The window is the span from the first to the
  last task-branch interval. Unattributed time is reported; it is never added to a phase.
  Its length is computed without interval subtraction: the merged length of (task ∪
  window-clipped other) minus the merged length of task.
- **Why not the task stack or directory:** the stack is session state with no history;
  the directory is not in the transcript. The branch is the one task identity every
  timed entry carries, and parsing it by number survives rename and re-type.
- **Not counted:** conversation before `/cwf-new-task` creates the branch (before the
  window). That is pre-task discussion, not phase work; every CwF phase runs on the task
  branch because the branch exists before `a-` is written.

### D-C: Phase boundaries — author time of checkpoint commits across all refs
Boundaries come from `git log --all --format=%at%x09%s` (author epoch, tab, subject),
filtered in Perl by `^Task <num>: Complete (.+) phase$` and
`^Task <num>: Complete retrospective\b`, with the task number `quotemeta`'d.
- **Author time survives amend and rebase.** `commit --amend` and `rebase` keep the author
  date and rewrite the committer date, so `%at` is stable and is an epoch (no offsets).
- **All refs** so a merged task (squash on `main`, checkpoints on the checkpoints branch)
  still resolves. Cherry-picks duplicate subjects and author times; `(letter, time)` pairs
  are de-duplicated.
- **Stem to phase** with the existing primitives, not a new inverse: the captured group
  with spaces turned back into hyphens (`design plan` → `design-plan`) goes to
  `CWF::TaskLayout::index_of($layout, $stem)`; the phase's letter comes from
  `CWF::WorkflowFiles::phase_letter_of`. `retrospective` maps the same way. An
  `{ unknown }` result is ignored and counted (`unknown_stems`, printed in the diagnostics
  line). This makes the subject format a third reader's contract: it is written at
  `cwf-checkpoint-commit:130` and read at `task-workflow.d/delete:223` and here; a format
  change must update all three.
- **Attribution.** Sort every boundary by time. Active time up to and including a boundary
  belongs to that boundary's phase; time after the previous boundary and up to this one
  belongs to this one. Rework is attributed to the phase that was re-checkpointed, so
  non-linear revisits need no special case.
- **Open phase.** Time after the last boundary belongs to the first phase, in phase-set
  order **at or after the last boundary's phase**, whose wf status is not terminal
  (`CWF::TaskState::status_get`, `status_is_terminal`). An earlier phase left
  `In Progress` is not picked. It ends at the last recorded activity (NFR2), not the
  clock. If no such phase exists (every later phase is terminal — e.g. squash and fixes
  after the retrospective), that time is unattributed (D-B).

### D-D: Transcript discovery and confinement
- **Config root.** `$CLAUDE_CONFIG_DIR` if set, else `$HOME/.claude`. The only two
  environment variables read. Each must be absolute and contain no `..` segment, or the
  helper refuses (NFR4 (d)).
- **Directories.** Encode the repo root (`s/[^A-Za-z0-9]/-/g`). Read every entry of
  `<config root>/projects/` whose name equals that encoding or starts with it plus `-`.
  This finds worktrees under the repo root (`.claude/worktrees/…`, the convention's
  location) **including ones since removed**, whose sessions are otherwise lost. No
  `git worktree list` parser is needed, so none is added (two already exist). A sibling
  repository whose name shares the prefix (`coding-with-files-old`) is read too, and
  per-entry confinement drops its entries. A worktree outside the repo root is not found
  (glossary limitation). A projects directory that cannot be opened is a refusal.
- **A new encoder, not `scratch_parent`.** That one maps only `/` and adds a prefix. The
  harness encoding is one line in `CWF::ActiveHours`; extracting a shared encoder for two
  different mappings would couple them for no gain.
- **Enumeration** with `opendir`/`readdir` (perl convention): main files matching
  `\A[0-9a-f-]{36}\.jsonl\z`, then `<same uuid>/subagents/` for `\Aagent-[0-9a-f]+\.jsonl\z`.
  Names come only from these listings. Every directory (the project directory, `<uuid>/`,
  `subagents/`) is `lstat`-checked before descending and skipped unless it is a real
  directory.
- **Opening.** Each file is opened with `sysopen` and
  `O_RDONLY | O_NOFOLLOW | O_NONBLOCK`, then checked **on the handle** (`-f $fh`), so a
  swap to a symlink or FIFO after listing cannot redirect or block the read. The mtime
  for the pre-filter comes from `stat` on the same handle. A file that has vanished or
  will not open is skipped and counted as `unreadable`, and the total is labelled
  incomplete when that count is non-zero.
- **Pre-filters (NFR1), both conservative:** skip a file whose mtime is before the
  committer time of the task's recorded **Baseline Commit** (`a-task-plan.md`; `HEAD` when
  the task was created, so no task activity precedes it); skip a file that contains no
  line with `/<num>-` (it cannot hold a task-branch entry).
- **Reading.** The handle is `:raw`; each line is decoded with `JSON::PP->new->utf8`, one
  line at a time (`while`), never slurped. One decoding step, independent of `PERL5OPT`.
- **Per-entry confinement, lexical.** An entry's `cwd` is a transcript string: it is only
  compared, never resolved, stat'ed or opened. It must be absolute, contain no `.` or `..`
  segment, and equal the repo root or start with the repo root plus `/`. The repo root is
  canonicalised once (trusted input). This is a small lexical function in
  `CWF::ActiveHours`, **not** `CWF::Common::path_contained`, which resolves both paths on
  the live filesystem. Entries that fail are counted as `cwd_excluded`.

### D-E: Shape check (D7)
The measure **uses** four entry kinds and, per kind, these keys:

| Kind | Required keys (type) | Optional keys (type) |
|---|---|---|
| `user` | `timestamp`, `cwd`, `gitBranch` (string); `message` (object); `message.content` (string or array) | `isMeta` (bool) |
| `assistant` | `timestamp`, `cwd`, `gitBranch` (string); `message` (object) | `message.stop_reason` (string or null) |
| `attachment` | `timestamp`, `cwd`, `gitBranch` (string) | — |
| `system` | `timestamp`, `cwd`, `gitBranch`, `subtype` (string) | — |

`timestamp` must also match `/\A[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(?:\.[0-9]+)?Z\z/a`
(ASCII digits only: decoded strings are character strings, and `\d` would admit other
scripts' digits). A used-kind entry missing a required key, or carrying a used key with
the wrong type, **stops the run at that entry** with
`shape change: <key> on <kind> (<file> line <n>)`, where `<file>` is the listing name
(clamped with `CWF::TaskLayout::clamp_name`). No hours are printed.
Kinds not in the table are ignored. A line that is not JSON is skipped and counted. If
files were read but no used-kind entry was found, that is also a shape change ("no
recognised entry kinds"). This refines NFR5's "in how many entries" to "where first", the
earliest point D7's "stop early" allows.

### Technology Stack
Perl, core modules only: `JSON::PP`, `Time::Local`, `File::Spec`, plus `CWF::Common`,
`CWF::TaskPath`, `CWF::TaskLayout`, `CWF::TaskState`.

## System Design
### Component Overview
- **`CWF::ActiveHours`** (`.cwf/lib/CWF/ActiveHours.pm`), pure, no git, no environment:
  - `encode_project_dir($path)` — harness directory-name encoding.
  - `list_transcripts($project_dir)` — main and subagent files, regular only.
  - `read_entries($file, \%ctx)` — decoded used-kind entries reduced to
    `{ t, kind, branch, cwd, turn_end, prompt }`; D-E shape check; malformed,
    unreadable and cwd-excluded counts into `%ctx`.
  - `cwd_confined($cwd, $root)` — the lexical check (D-D).
  - `active_intervals(\@entries, $is_subagent)` — sort, then D-A.
  - `merge_intervals`, `clip_intervals`, `total_length` — interval algebra on
    `[start, end]` epoch pairs (no subtraction; D-B).
  - `attribute_phases(\@intervals, \@boundaries, $open_phase)` — D-C.
  - `measure(\%inputs)` — the whole pipeline; returns the report hashref below.
- **`cwf-active-hours`** (`.cwf/scripts/command-helpers/cwf-active-hours`), the wiring:
  validates the task number (`CWF::TaskPath::validate`), finds the task
  (`resolve_num`), phase set (`TaskLayout::resolve`), statuses, baseline time and
  checkpoint boundaries (git through `CWF::Common::capture_git`), the config root, then
  calls `measure` and prints. It catches only errors whose message starts with
  `shape change:` (copying `$@` at once) and exits 1; any other error is re-thrown, so a
  bug is not reported as a refusal. The per-line JSON decode `eval` copies `$@` at once
  too. Its header and `--help` state: advisory only; never a gate;
  never run or reviewer attribution (FR6).
- **Templates** (`.cwf/templates/pool/a-task-plan.md.template`,
  `j-retrospective.md.template`): hours blocks (Interface Design below).
- **Guidance**: `.claude/skills/cwf-retrospective/SKILL.md` and
  `.cwf/docs/workflow/workflow-steps/retrospective.md` name the command and point to the
  glossary.
- **Glossary** (`.cwf/docs/glossary.md`): new "Active hours" entry (definition, D-A rule,
  undetectable cases, advisory-only); the ledger entry's rejection paragraph scoped to run
  attribution and gates, with the carve-out and its reason.
- **Registration**: `script-hashes.json` entries for the helper (owner-only recorded mode)
  and the module (no `permissions` key, like other `.pm` files); re-hash the glossary.

### Data Flow
1. `cwf-active-hours 280` validates the number and resolves the task directory, phase set,
   statuses, baseline time, boundaries and transcript directories.
2. `measure` lists transcript files, applies the two pre-filters, and reads each file's
   used-kind entries (shape check; stop on change).
3. Per file: entries → sorted → active intervals (D-A), each tagged task / other by the
   earlier entry's branch (D-B).
4. Task intervals from all files → union. Window = union's first start to last end.
   Other-branch intervals from files with task activity → clipped to the window.
   Unattributed length = length(merge(task ∪ other)) − length(task union), plus any
   task time after the last boundary with no open phase.
5. Task union → split at boundaries → per-phase seconds; open phase labelled (D-C).
6. Per phase: `n/a` (not in set, or `Skipped`), `unmeasured` (has a boundary or a terminal
   status but zero seconds), `open`, or hours. The printer derives the total's labels
   (includes an open phase; includes an unmeasured phase; incomplete) from these states
   and the `unreadable` count.
7. The helper prints the report; exit 0. A refusal prints one diagnostic line; exit 1.

## Interface Design
### CLI
```
cwf-active-hours <task-num>
```
- Exit 0: report printed. Exit 1: refusal (bad or unknown task number, shape change,
  bad environment, unreadable transcript directory). Exit 2: usage error.
- Output (fixed labels; numbers; phase names from the phase set; counts). Nothing
  transcript-derived is printed.
```
Active hours for task 280 (advisory; see glossary "Active hours")
a-task-plan              0.4
b-requirements-plan      1.9
c-design-plan            0.6  open
d-implementation-plan      -  n/a
...
unattributed             0.2
total                    2.9  (includes an open phase)
read: 14 files, 3120 entries; skipped: 0 unreadable files, 0 malformed lines, 0 cwd-excluded entries, 0 unknown checkpoint stems
```

### Report data model (`measure` return)
```
{
  phases       => [ { name, state => hours|open|unmeasured|n/a, seconds } ],  # phase-set order
  unattributed => seconds,
  total        => seconds,
  counts       => { files, entries, unreadable, malformed, cwd_excluded, unknown_stems },
}
```
A shape change is a `die` whose message starts `shape change:`; the helper catches that
prefix only.

### Template blocks
`a-task-plan.md.template`, under the unchanged `## Original Estimate` heading, the
`**Effort**: X days` line becomes:
```
**Effort** (active hours — see the glossary's "Active hours"; n/a for phases this task
type lacks):
- a Planning: X h · b Requirements: X h · c Design: X h · d Implementation plan: X h
- e Testing plan: X h · f Implementation: X h · g Testing: X h · h Rollout: X h
- i Maintenance: X h · j Retrospective: X h · **Total**: X h
```
`j-retrospective.md.template`: the Executive Summary `Duration` line becomes
`see Time and Effort` (the table below holds the one copy of the figures), and
`### Time and Effort` becomes a table
with rows a–j, `Unattributed` and `Total`, columns Estimated (h), Actual (h), Variance,
preceded by `Measured by: cwf-active-hours <num> on YYYY-MM-DD (advisory)`.

## Constraints
- Transcript format and location belong to the harness; D-E is the only coupling.
- Foreground tool calls cap at 10 minutes, which is what makes the 15-minute cap sound;
  if that cap rises, `GAP_CAP` is the one place to revisit.
- Security: NFR4 as stated in requirements; D-D and D-E carry it into the design.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — templates and guidance, and the measure.
- [ ] **Risk**: Are there high-risk components that need isolation? No — read-only, advisory.
- [x] **Independence**: Can parts be worked on separately? Yes; owner kept one task (D8).

## Validation
- [x] Evidence gathered from the real transcript corpus (structure only).
- [x] Design review completed (below); all five lenses' findings applied.

## Plan Review — design

Plan revision reviewed: `60be634d571450c0a507055becc02538475f1d8c`
Run key: `60be634d5714-1790106519`

### Security Review

**State**: findings

Summary: the per-entry cwd confinement resolves transcript-supplied paths on the live filesystem via Cwd::abs_path, which the no-paths-from-transcripts rule forbids; the regular-file check is an lstat followed by a plain open (swap race) and does not cover the session and subagents directories it descends into

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/design/60be634d5714-1790106519/security.md`

### Best-Practice Review

**State**: findings

Summary: timestamp regex uses Unicode \d (needs /a); decode layer unspecified under -CDSLA risks double-decode; catch-all die conflates shape change with bugs; GAP_CAP should be use constant

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/design/60be634d5714-1790106519/best-practice.md`

### Improvements Review

**State**: findings

Summary: the unattributed figure needs only merged-interval lengths, so an interval-subtraction routine is surplus; the report model carries open/unmeasured flags duplicating per-phase states and an unknown-stem count no output shows; the retrospective template states the actual total twice

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/design/60be634d5714-1790106519/improvements.md`

### Robustness Review

**State**: findings

Summary: interval rules break on the transcripts' out-of-order timestamps; removed-worktree and partly pruned work silently undercounts; time after all phases close, cross-branch gaps and pre-amend rework have no defined owner; the pre-filter baseline and vanished-file handling are undefined

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/design/60be634d5714-1790106519/robustness.md`

### Misalignment Review

**State**: findings

Summary: checkpoint-subject stem-to-letter mapping names no primitive although TaskLayout::index_of and WorkflowFiles::phase_letter_of already do it, inviting a sixth hand-rolled inverse; worktree-path listing would be a third hand-written git worktree parser with no shared helper or stated reason

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/design/60be634d5714-1790106519/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Implemented as designed (D-A to D-E). The deviations are recorded in f-: the string
type check, the `n/a` rule for a Skipped phase with measured time, and the helper's
projects-directory probe.

## Lessons Learned
See `j-retrospective.md` (What Could Be Improved, Key Learnings).
