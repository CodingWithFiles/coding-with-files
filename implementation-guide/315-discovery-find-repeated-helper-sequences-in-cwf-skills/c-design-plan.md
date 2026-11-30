# find repeated helper sequences in cwf skills - Design
**Task**: 315 (discovery)

## Task Reference
- **Tracker ID**: internal-315
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/315-find-repeated-helper-sequences-in-cwf-skills
- **Template Version**: 2.2
- **Review Anchor**: d484fdf3ecadfe1de67f687a0c8acb157226dd84
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Design the analysis that meets `b-requirements-plan.md`: a scratch-only pipeline that
turns this repo's session transcripts into per-skill component sequences, counts them in
turns, and ranks controller and merge candidates. The model sees only aggregates.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
<!-- See `design.md`, "Existing code". -->
- `.cwf/lib/CWF/ActiveHours.pm`: **stays**, unchanged and reused read-only. The scratch
  tooling loads it with `use lib` for `encode_project_dir`, `list_transcripts`,
  `cwd_confined` and `plain_abs_path`. It also adopts the module's two text rules:
  - **Human prompt**: a main-session user entry whose `message.content` is a string and
    which is not `isMeta`. D3 narrows this further.
  - **Never echo transcript text**: no transcript-derived text in any message or `die`,
    `$@` from the JSON decoder is never read, and a bad line is counted, never echoed.
  `read_entries` itself is not reused. It reduces entries to time, branch and prompt
  fields and reads no tool-call blocks (b- NFR5), so the extractor reads lines itself,
  as described next.
- `.cwf/lib/CWF/IO.pm` (`each_line`, `decode_text`) and `.cwf/lib/CWF/Common.pm`
  (`scratch_dir`, `owned_and_private`): **stay**, reused read-only. Lines are streamed
  and decoded through `CWF::IO`. The scratch leaf comes from `scratch_dir(315)`, which
  applies the `tmp-paths.md` guards. Ownership and mode are checked as described in
  Interface Design. This adds no new I/O or permission code (Simple, Correct).
- `.claude/skills/cwf-*/SKILL.md` and `.cwf/scripts/command-helpers/`: **stay**, read
  only. They are the prescribed reference (FR8) and the allowlist source (FR2).

### Probe: what the transcripts hold (measured)
A structural probe over this repo's 52 main-session transcripts (477,960 lines) printed
only counts, never text. It found:
- 0 malformed lines.
- 75,199 tool calls, each with a stable id.
- A `requestId` on every assistant entry, which groups parallel calls into one turn.
- 312 compaction summaries.
- Skill runs start in two forms: about 1,208 `Skill` tool calls (1,205 naming a `cwf-*`
  skill) and about 87 typed `<command-name>` slash commands.
- 30 MCP calls and 57,769 Bash segments with no recognised head. The latter are mostly
  absolute-path helper calls and pipe tails, which the normaliser below handles.
These figures settle the design choices that follow. f- re-measures them exactly.

### D1 — Architecture: two analysis scripts and a scan
- **Decision**: three Perl scripts in the task scratch leaf, core modules only (`JSON::PP`
  through `CWF::IO`). Nothing is committed.
  - **extract**: the costly pass, run once in the background. It writes `extract.tsv`.
  - **analyse**: segment, mine and report in one script. It still writes `runs.tsv` and
    prints counts per stage, so a wrong count can be traced to its stage (b- NFR5).
  - **deny-scan**: the leak check (D8).
- **Rationale**: the expensive extract is cached, so re-running the cheap stages costs
  seconds. The model reads only `analyse`'s aggregates (b- NFR4).
- **No pre-filter**: extract decodes every line. A full pass takes about 6 minutes in
  the background (as the probe did), and only a few full passes are expected.
  Normalisation changes are tried on a one-session fixture first. A substring filter
  would be a third copy of the entry kinds D3 and D8 need, and could silently drop the
  entries that end runs. The shape check therefore covers every line.
- **Shape failures**: counted, never echoed. Extract exits 2 if malformed or mis-shaped
  lines exceed 0.1% of the lines read. The counts file is written whatever the exit code.
- **Trade-offs**: Simple over Efficient (×3). There are three scripts, not five, and each
  stage can be checked on a fixture.

### D2 — Corpus and sources
- **Decision**: the corpus is the local main-session transcripts in this repo's
  transcript directory, entries confined by `cwd_confined` to the repo root. Subagent
  transcripts are counted, but never read into sequences (b- FR1).
- **Memory store: owner-gated, off by default.** Its search tool returns raw text and is
  excluded (b- NFR4). A read-only schema query was attempted during design, before this
  rule was written, and the session's permission classifier refused it. No data was
  read. From now on, no query is attempted unless the owner grants access. If they do,
  the query is designed as follows:
  - **Selection**: one read-only `SELECT`, with the project-path column equal to this
    repo's root. A row with no project path, or a different one, is excluded and
    counted.
  - **Fields**: only those that map to the D8 extract fields (session, timestamp,
    content kind, ordering link). The tool-call component is derived inside the
    tooling, and only the component reaches the output.
  - **Credentials**: the local socket's peer authentication. No password exists and
    none is written to a file.
  - **Gate**: the exact query text is shown to the owner for approval before it runs.
  - **De-duplication** (b- NFR5): a store session whose session id matches a local
    transcript's is dropped in favour of the local one, and the number dropped is
    reported.
  Without the grant, the store is reported as "source unavailable" (b- FR3).
- **Trade-offs**: Useful traded down a little. The store covers older sessions (about
  199 against 52 on disk), but those predate the current skill shapes, and FR8 would
  mark most of their sequences stale. Correct and Simple gain: there is one source and
  no cross-source de-duplication.

### D3 — Run boundaries
- **Start**: an assistant `Skill` call whose `skill` is `cwf-*` (form `tool`), or a user
  entry carrying a `<command-name>` tag for `/cwf-*` (form `command`).
- **Start merging**: a `command` start followed by a `tool` start for the same skill,
  with no call between them, is one run (form `command`).
- **End**, at the first of:
  - the next skill start, of any skill;
  - the next **owner prompt**. This uses the `CWF::ActiveHours` human-prompt rule (string
    content, not `isMeta`, main session), less the string entries that are not the
    owner speaking:
    - a command tag (that is a start instead);
    - local-command output;
    - an interrupt marker;
    - a task or hook notification;
    - a system reminder.
    These are recognised by the leading tag token alone, which is tested and never
    stored. The excluded-entry counts are reported by class;
  - a compaction summary;
  - the end of the session.
- **Boundary guard**: if zero-call runs exceed 5% of the runs of either form, analyse
  halts mining and reports the share. The boundary rule is then fixed before any
  counts are used.
- **Nesting is flat.** A skill started inside a run ends the outer run, and the end
  reason is counted.
- **Compaction ends the run.** The run is not joined across it, and such ends are
  counted.
- **Resume** needs no separate signal. A resumed session carries the earlier entries
  again, and these are removed by `entry_uuid` de-duplication (D4). The first new entry
  after a resume is an owner prompt, which ends any open run.
- **De-duplication**: before segmenting, rows are de-duplicated on `entry_uuid` across
  all main-session files, for every kind. The first occurrence is kept, and the number
  removed is reported. A session left with no unique entries is not counted as a
  session.
- **Trade-offs**: Correct over Useful (×3). A run cut short by an owner's mid-run reply
  loses its tail calls to the unattributed count, rather than being joined by guesswork.
  The end-reason counts make that loss visible.

### D4 — Normalisation (the closed vocabulary)
Each tool call becomes one or more components, in order:
- **Name sets from code**: every name is checked against sets enumerated from this
  repo's tree at the baseline commit:
  - helpers: the files under `.cwf/scripts/` and `.cwf/scripts/command-helpers/`;
  - skills: `.claude/skills/cwf-*`;
  - agents: `.claude/agents/*`.
  A name not in its set maps to `cwf:other`, `Skill:other` or `Agent:other`. No name
  is ever copied from session text into the output without that check.
- **Bash**: the command goes through a small quote-aware tokeniser. It splits on `&&`,
  `||`, `;`, `|` and newlines outside quotes, and treats a heredoc body as data. Each
  segment is one component, and all stay in the call's turn. A leading `sleep N` and any
  leading `NAME=value` words are skipped. Segment heads map to:
  - `cwf:<helper>`, when the head path ends in `.cwf/scripts/[command-helpers/]<name>`
    and `<name>` is in the helper set;
  - `cwf:<helper> <sub>`, only for helpers that dispatch on a subcommand, and only when
    the first argument is one of the words that helper's dispatch compares against.
    The words are read from its source at the baseline. Every other helper gives plain
    `cwf:<helper>`. The number of helpers with the subcommand form is reported;
  - `git:<sub>`, for a fixed list of git subcommands;
  - `prove`, `grep`, `ls`, `cd`, `chmod`, `mkdir`, `sh`;
  - otherwise `bash:other`.
- **Other tools**: `Read`, `Edit`, `Write`, `Grep`, `Glob`, `AskUserQuestion`; then
  `Skill:<name>` and `Agent:<type>`, against the name sets (`Explore` is allowed as an
  agent type). Anything else, MCP tools included, becomes `other`.
- **Ids and times**: each id must match a closed pattern (a UUID, or the harness's
  prefixed alphanumeric id) and each timestamp must be ISO-8601. A mismatch is counted
  as mis-shaped and written as a marker row of its kind, with no fields. A marker call
  breaks the projection, as `cwf:other` does, and a marker boundary still ends the run.
  Dropping such a row can therefore never join its neighbours.
- **Errored or denied calls** (a tool result flagged as an error, linked by call id) are
  kept, marked and counted. **Retries** are collapsed only when the earlier of two
  identical consecutive components errored or was denied. Deliberate repeats stay. The
  collapse count is reported.
- **Trade-offs**: Correct (security) over Useful (×30). Unknown names become opaque, so a
  leak through a component name is not possible. The cost is that some real glue is
  hidden in `bash:other`. Its share is reported.

### D5 — Mining, near order and support
- **Projection**: candidates are mined over each run's **helper-only** projection
  (`cwf:` components). Glue between helpers is kept in the full sequence for FR7 and for
  turn counts.
- **Opaque names**: `cwf:other` breaks the projection, so no n-gram spans it. Runs of
  `Skill:other` are left out of the per-skill and cross-skill tables, and their number
  is reported. Retired helpers and skills therefore cannot pool into fake candidates.
- **Exact**: every contiguous helper n-gram, length 2–8. Support is the number of
  distinct runs containing it, and the number of distinct sessions.
- **Near order** (fixed now, before counting): a run nearly contains an n-gram of length
  ≥3 if some window of its projection is within Damerau–Levenshtein distance 1 of it
  (one insertion, deletion, substitution or adjacent swap). Near support is reported
  apart from exact support.
- **Minimum support**: 5 runs across at least 3 sessions. Below that, a pattern cannot
  be told apart from one session's habit.
- **Maximal**: an n-gram is dropped when a longer one containing it has the same exact
  support. Surviving overlaps are marked, and their savings are stated as not additive.
- **Turns and calls**: an occurrence spans the distinct `requestId`s from its first to
  its last helper call. Turns saved per occurrence = span − 1, and calls saved = tool
  calls in the span − 1. Medians are taken over the occurrences.
- **Baseline**: for each skill, the median turns and median tool calls per run.
- **Cross-skill reuse** (b- FR4): exact n-grams are also pooled across all skills. An
  n-gram that meets minimum support in two or more skills is reported with those
  skills.

### D6 — Ranking and decision threshold (fixed now, before counting)
- **Rate** = (exact occurrences × median turns saved) ÷ runs of the skill. Occurrences
  are counted non-overlapping within a run, chosen greedily from left to right, for the
  rate and for turns and calls saved. Support stays as distinct runs.
- **Top candidate**: rate ≥ 1.0, meaning it saves at least one turn per run of the
  skill on average. Each candidate also reports its share of the skill's median turns
  per run.
- **Below the threshold**: "no controller recommended".
- **Trade-offs**: Useful over Simple (×3). The threshold is one number, chosen so that
  every top candidate pays for a new script in every typical run.

### D7 — Classification, reference and currency (analyst work, not scripts)
- **Controller or merge** (b- FR6): a static caller audit, using `git grep` over every
  category in `.cwf/docs/dead-code-audit.md` § "Caller categories", for each component
  of a candidate that might be merged. Run counts only corroborate it.
- **Prescribed reference** (b- FR8): the analyst reads the current skill text and the
  docs it defers to, for the skills top candidates affect only.
- **Currency split**: runs are split by their **session's start time**, because skills
  load at session start. The change date is the earliest commit carrying the change: the
  task's checkpoints branch where one exists, else the squash commit. When only the
  squash date is available, the report says the split may class a task branch's own
  sessions as pre-change.
- **Adherence** (b- FR8): each run's helper projection is aligned with the reference
  (Damerau–Levenshtein). The alignment's insertions, deletions and swaps are counted as
  extra steps, skipped steps and reorderings, and their distribution is reported.
  `analyse` takes the reference as an input file that the analyst writes, so it runs in
  two passes:
  - **Pass 1**, with no reference: mining and ranking. This yields the top candidates.
  - **Pass 2**, with `reference.tsv`, written for those candidates' skills: adherence.
  A missing reference skips only the adherence section, and the report says so.
- **Glue** (b- FR7): read from the reference text and the full sequences, never from
  session text.

### D8 — Leak controls
- **Extract fields**: session id, entry uuid, request id, timestamp, kind (`start-tool`,
  `start-cmd`, `call`, `prompt`, `compact`), skill, component, call id and error flag.
  The extract holds no text.
- **Instruction-like text** (b- NFR4): nothing reads session text into the model's
  context. The extract holds no text, and the leading-token test in D3 keeps nothing.
  The "reported as a count" obligation is met by construction, and the count is 0. The
  phase files say so.
- **Deny-list**: built from the `cwd` field values of every transcript in every project
  directory, this repo's own included. A `cwd` at or under this repo's root is
  excluded, so sibling checkouts that this repo's sessions visited are listed. Only
  that one field is read, and it is never shown to the model. Malformed lines and
  unreadable files in this pass are counted and reported as numbers. Directory names are not decoded, because `encode_project_dir`
  cannot be reversed. A directory with no readable `cwd` falls back to its encoded name,
  matched in encoded space, and the fallbacks are counted.
  - Each `cwd` is listed as a full path. Its last component is listed too, unless that
    component already occurs in this repo's tracked text at the baseline, in which case
    it is kept path-only. The tracked-text test also catches the common words b- names
    (`tmp`, `src`, `docs`), so no separate word list is kept.
  - The list also takes MCP tool names, from the tool-name field only, plus the generic
    prefix pattern.
  - It lives in the `0700` leaf.
- **Deny-scan**: runs over the task diff since the baseline, the staged diff and the
  task's commit messages. It prints file, line and class, never the matched text. It
  first runs once over the commits made so far. Its fixture includes names containing
  `_`, `.` and `-`. It reports the list's size and the path-only count, as numbers only.
  - **Accepting a hit** (b- NFR4): a hit is accepted only if the owner places it in one
    of two classes, rule wording or coincidental match. Accepted hits are listed in f-
    by file, line and class.
  - **Blocking**: any other hit blocks the commit. A hit in a commit already made is
    fixed by rewriting the task branch before the squash.
- **Lifetime**: extracts are deleted at the end of f-. The deny-list is kept until the
  j- commit, then deleted. Each deletion is recorded.

## System Design
### Component Overview
- **extract**: reads transcript lines, checks their shape, confines entries and
  normalises calls (D2, D4). It writes `extract.tsv` and counts: lines read, malformed
  and mis-shaped lines, cwd-excluded entries, duplicate ids, `other` and
  `bash:other` calls, and subagent files.
- **analyse**: segments runs (D3), mines n-grams (D5), and ranks and reports (D6, D7
  adherence). It writes `runs.tsv` and prints per-stage counts and aggregate tables in
  the FR2 vocabulary only. This is the model's only input from the corpus.
- **deny-scan**: the leak check (D8).

### Data Flow
1. transcripts → **extract** → `extract.tsv`, `extract-counts.txt`
2. `extract.tsv` → **analyse** pass 1 → `runs.tsv`, `report.txt` (top candidates)
3. analyst writes `reference.tsv` for those candidates' skills → **analyse** pass 2 →
   the adherence section
4. analyst: caller audit, glue → f- tables
5. task diff and commit messages → **deny-scan** → pass, or hits by file, line and class

## Interface Design
### Script interfaces
- **Leaf and outputs**: each script finds the task leaf with `CWF::Common::scratch_dir`.
  Before writing anything, it runs these checks and exits 1 if any fails. It never
  chmods, so these checks are what make D8's "`0700` leaf" claim true.
  - **Leaf** (which CwF creates): `owned_and_private`.
  - **Scratch base and per-repo parent**: owned by this user, a real directory, and no
    group or other write bit. This is the rule `read_free_text_file` already applies,
    because a harness-created base may be 0755.
  Outputs are fixed file names directly in the leaf, and no output path comes from
  input. So no separate containment check is needed. If an output subdirectory or path
  argument is ever added, `path_contained` is added with it.
- **Exit codes**: 0 on success, 2 on a shape-check failure above the D1 threshold, and 1
  otherwise. Counts go to stdout as `name: value` lines, and the counts file is always
  written.
- **Text**: no transcript-derived text appears in any message or `die`.

### Data Models
`extract.tsv` columns: `session`, `entry_uuid`, `request_id`, `ts`, `kind`, `skill`,
`component`, `call_id`, `errored`. `runs.tsv`: `run_id`, `skill`, `form`, `session`,
`start_ts`, `end_reason`, followed by the component sequence with its turn grouping.

## Constraints
- **Perl core only**, even in scratch (owner convention).
- **The 2.5 h f- budget**: one extract pass in the background. If it overruns, the corpus
  is cut by date and the cut is stated (b- NFR1).
- **Memory store**: unavailable unless the owner grants read-only access (D2).

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one pipeline.
- [ ] **Risk**: Are there high-risk components that need isolation? No. The leak risk is
      contained by D4 and D8.
- [ ] **Independence**: Can parts be worked on separately? No: the stages are serial.

No signals triggered.

## Validation
- [ ] Design review completed (plan review below)
- [ ] Each b- FR and NFR maps to the decision that meets it:
      - FR1 → D2, D3; FR2 → D4; FR3 → D5 (baseline, support);
      - FR4 → D5 (cross-skill pooling); FR5 → D5 (turns and calls saved), D6;
      - FR6, FR7 → D7; FR8 → D7 (reference, adherence, currency);
      - NFR1 → D1 (background extract), Constraints (date cut);
      - NFR2 → the analyse report tables, written into f-;
      - NFR3 → scratch-only scripts, with the method recorded in f-;
      - NFR4 → D4, D8; NFR5 → D1, D2 (de-duplication), D3 (`entry_uuid`
        de-duplication), D4.

## Review: design

Run key: `aed6fda6c5f0-1795967573`

### Security Review

**State**: no findings

Summary: the scratch directories that hold the private-path deny-list are now checked for ownership and private mode before any write, output containment is checked on the directory, and every earlier leak control still holds

### Best-Practice Review

**State**: findings

Summary: the scratch scripts would apply the owner-and-private-mode check to the harness-created per-user temp base, which that helper's contract excludes, so any group bit there stops every run; the validation map does not trace cross-source de-duplication to its decision

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/plan-reviews/design/aed6fda6c5f0-1795967573/best-practice.md`

### Improvements Review

**State**: findings

Summary: the scripts check each output directory for containment, but every output is a fixed file name directly in a scratch directory already proven to be a private, owned, non-symlink directory, so the check can never fail and can be dropped

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/plan-reviews/design/aed6fda6c5f0-1795967573/improvements.md`

### Robustness Review

**State**: findings

Summary: duplicate entries from resumed sessions are counted but never removed, so repeated runs inflate support and the session threshold; dropped mis-shaped rows can join neighbouring helpers or runs; overlapping occurrences overstate the rate; the subcommand rule fragments support; the deny-list pass leaves read failures and out-of-root cwds in this repo unstated; one containment check cannot fire

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/plan-reviews/design/aed6fda6c5f0-1795967573/robustness.md`

### Misalignment Review

**State**: findings

Summary: the scratch scripts apply the strict owner-and-no-group-or-other-bits check to the scratch base and per-repo parent, which the shared library deliberately checks for no group or other write only, because those levels are 0755 on a default host; keep the strict check for the task leaf

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/plan-reviews/design/aed6fda6c5f0-1795967573/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
D1–D8 were implemented as scratch scripts; deviations are recorded in f-.

## Lessons Learned
The gap rule (D5) decides the result, so its sensitivity belongs in the design, not only in the analysis.
