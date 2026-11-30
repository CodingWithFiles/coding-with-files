# find repeated helper sequences in cwf skills - Requirements
**Task**: 315 (discovery)

## Task Reference
- **Tracker ID**: internal-315
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/315-find-repeated-helper-sequences-in-cwf-skills
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
State what the discovery's evidence and analysis must contain, so that a later task can
decide which "controller scripts" to build. The goal is in `a-task-plan.md` § Goal: find
where the `/cwf-*` skills make the agent run the same helper scripts in the same order, or
very nearly the same order. The aim is a composability layer that cuts tool-call turns and
moves deterministic work out of the model.

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

## Trade-offs
<!-- See `requirements.md`, "Trade-off statement". -->
- **Correct over Efficient, strongly (about 30×).** Every candidate must rest on counted
  runs with the unattributed calls stated, even when that costs extra analysis time. A
  ranking built on mis-attributed calls is worse than no ranking: it would send a later
  task to build the wrong controller.
- **Correct (security) is not traded at all.** The rule against leaking private data
  (NFR4) is absolute. If a statistic cannot be stated without revealing another repo, it
  is aggregated further or left out.
- **Useful over Simple, mildly (about 3×).** The report carries a near-order measure as
  well as exact matches, because exact-only counts miss sequences the agent varies
  slightly. The cost is one more definition (FR3).
- **Simple, within the analysis.** No new shipped code and no committed tooling: the
  tooling is scratch-only by the owner's instruction, so its only cost is this task's
  time.

## Functional Requirements
### Core Features
- **FR1 — Corpus of skill runs.** The analysis identifies every `/cwf-*` skill run in the
  recorded chat sessions it uses. For each run it records the ordered list of tool calls
  the agent made, grouped by the assistant message (turn) that issued them, and when the
  run took place.
  - **The corpus is confined to this repository's root**, as `CWF::ActiveHours` confines
    it: the repo's own transcript directory, and entries whose working directory is at
    or under the repo root. Sessions run from clones or worktrees elsewhere, and other
    repositories' runs, are not counted. The number of sessions excluded this way is
    reported. Memory-store records are held to the same rule. A record that cannot be
    shown to belong to this repo is excluded and counted, never included.
  - **A run starts** either when the user types a `/cwf-*` slash command or when the model
    invokes the skill through its tool call. Both forms are extracted, and runs are counted
    by form. A run that crosses a compaction or session resume is either joined, or ended
    and reported, by a stated rule.
  - The phase files state how many sessions and runs were used from each source (local
    transcripts, the chat-session memory store), and the date range.
  - **Run boundaries are stated:** where a run starts and ends, including when skills are
    nested or invoked back to back. A tool call outside every skill run, by that rule, is
    counted as *unattributed* and reported, never assigned to a skill by guesswork. (The
    word is borrowed by analogy from the glossary's "active hours" entry, where it means
    time. Here it means calls.)
  - A skill run with no extracted tool calls is reported as an anomaly.
  - **Subagent tool calls are kept apart from main-agent calls.** A reviewer's internal
    calls are not turns the main agent spends. They are reported separately, if at all,
    and never counted in a main-agent sequence.
  - **Duplicates are removed within each source as well as across sources.** A resumed,
    continued or compacted session can repeat earlier calls. Calls are de-duplicated on a
    stable per-call identifier, and the number removed is reported next to the
    unattributed count.
  - **Starting point:** `.cwf/lib/CWF/ActiveHours.pm` already finds this repo's
    transcripts, lists each session's subagent files, confines entries by working
    directory and refuses on a transcript-format change. The glossary's "active hours"
    entry lists what transcripts cannot show. The analysis reuses these rules, or states
    where and why it departs from them.
- **FR2 — Calls normalised to components, from an allowlist.** Each tool call in a run is
  reduced to a component identity from a closed vocabulary:
  - a CwF helper under `.cwf/scripts/command-helpers/` (or `.cwf/scripts/`), with its
    subcommand;
  - a `/cwf-*` skill invocation;
  - a fixed set of named glue classes (for example `git`, `Read`, `Edit`/`Write`, reviewer
    launch).
  Anything else becomes a single opaque `other` component. Run-specific arguments (paths,
  task numbers, run keys) are dropped, so two runs of the same step compare as equal.
  The phase files state how a compound Bash command (helpers chained with `&&`, `;` or a
  pipe) is broken into components.
  Denied, errored and retried calls are either kept, collapsed or dropped, and the phase
  files state which, with their counts.
- **FR3 — Exact and near-order sequence counts.** For each skill, the report gives:
  - the helper sequences found in its runs, each with the number of runs and sessions it
    occurs in;
  - a count for exact matches, kept apart from the count for near matches;
  - a near-order similarity measure defined before any counting is done, stated in the
    phase files, with its threshold;
  - a minimum support level below which a sequence is not reported, with the reason for
    choosing it;
  - the skill's baseline: its median turns and tool calls per run.
  Skills below minimum support are listed with their run counts. "No skill met support"
  and "source unavailable" are reported results, not passes.
- **FR4 — Cross-skill reuse.** Sequences shared between two or more skills are reported
  with the skills that share them.
- **FR5 — Ranked candidates.** Candidate controller boundaries are ranked by estimated
  turns saved: frequency × (turns the sequence spans − 1). A turn is one assistant
  message, so calls issued in parallel count once. The call saving is reported alongside.
  - Each candidate names its skills and components, and gives its saving next to the
    affected skills' baselines.
  - Overlapping candidates are ranked as maximal sequences, or marked as overlapping, with
    a note that their savings do not add up.
  - **Top candidates** are those above a decision threshold, stated before counting along
    with its reason. The threshold is a rate (turns saved per run of the affected skill,
    or as a share of its baseline), so it does not shift with corpus size. A candidate below the threshold is reported as "no
    controller recommended". "Nothing worth building" is a valid result.
- **FR6 — Controller vs merge classification.** Each top candidate is classified as one
  of:
  - a **controller** that calls the existing component scripts unchanged; or
  - a **merge** of scripts. A merge is allowed only when a component has exactly one call
    site, in exactly one skill's current text, and at most one occurrence per run. The
    proof of "used by nothing else" is a static caller audit over every category in
    `.cwf/docs/dead-code-audit.md` § "Caller categories", runtime dispatch and the
    advertised external surface included. A helper on the advertised surface (COMMANDS.md,
    a skill, the hash manifest) is a published name: a merge must also retire that name,
    and the report says so. Run statistics only corroborate the audit.
  The classification gives the evidence for each condition.
- **FR7 — Deterministic glue.** For each top candidate, the report names the work the
  model does between the calls in the sequence, such as parsing one helper's output to
  build the next call's arguments, or branching on an exit code. Each item is judged
  either deterministic (it could move into the controller) or needing judgement (it stays
  with the model).
- **FR8 — Prescribed reference and currency.** For each skill a top candidate affects,
  the prescribed helper order is read from its current text
  (`.claude/skills/cwf-*/SKILL.md` and the docs it defers to).
  - Observed runs are compared against that reference: skipped steps, retries and
    reordering are reported as adherence.
  - Each top candidate is checked against the reference. A sequence the current skills no
    longer produce is marked stale, not ranked as live. A live candidate also reports its
    support in runs since the last change to the affected skill text that touches the
    sequence.
  - The mined sequences (FR3) stay the primary evidence, so unprescribed sequences that
    agents repeat are still found.

### User Stories
- **As the** maintainer **I want** a ranked list of the helper sequences the skills
  actually repeat **so that** I can pick which controller scripts to build first, by
  turns saved.
- **As the** maintainer **I want** each candidate marked as controller or merge, with the
  evidence **so that** no shared component is folded into one skill by mistake.
- **As a** CwF adopter **I want** the committed task record to hold only CwF statistics
  **so that** none of the maintainer's private tooling or other projects reaches my copy.

## Non-Functional Requirements
### Performance (NFR1)
- Not applicable to a product: nothing ships. The analysis must finish within the f-phase
  estimate (2.5 h). If the full corpus does not fit, cut it by date and state the cut.

### Usability (NFR2)
- A reader who has only the committed phase files can tell, for each top candidate, which
  skills it affects, how many turns it saves and why it is a controller or a merge. They
  do not need the analysis tooling to do so.

### Maintainability (NFR3)
- No analysis tooling is committed (owner instruction). The phase files describe the
  method well enough for a later task to repeat it. They do not name the internal tools.

### Security (NFR4)
- **Positive rule:** committed statistics contain only FR2 component identities, `/cwf-*`
  skill names, numbers and dates. The allowlist in FR2 is the primary leak control.
- Committed files, commit messages and any preserved review text contain:
  - no names of internal-only tools, MCP servers or `mcp__…` tool names;
  - no names, paths or content from the owner's other repositories;
  - no session text: no prompts, no messages and no tool output.
- **Second check:** a deny-list scan runs over every staged diff and commit message before
  each commit.
  - The deny-list is built from every working directory in the transcripts, before any
    confinement, except this repo's own. Each one is listed as a full path. Its last path
    component is listed too, unless that component is a common word or already appears
    in this repo's tracked text before the task. The number listed as path-only is
    reported as a count. The list also takes every MCP tool name seen, plus a generic
    MCP-prefix pattern.
  - Hits are listed by file and line. Two classes may be accepted by the owner: text that
    this rule itself requires (the rule's own wording), and coincidental matches. Any
    other hit blocks the commit.
  - When the list is first built, it is run once over the task's commits so far. A hit in
    a commit already made is fixed by rewriting the task branch before the squash.
  - The list's size is reported.
- **Scratch artefacts:** extraction keeps only the FR2 fields (component identity, turn
  grouping, timestamp, session and run keys) and never writes raw message or tool-output
  text. Every derived scratch artefact lives only under the `0700` per-task scratch leaf,
  the deny-list included. Extracts are deleted when the analysis ends. The deny-list is
  kept until the task's last commit and then deleted. The phase files record each
  deletion.
- **Memory-store access:** the memory store is read only by the scratch tooling, through
  a read-only structured query: no writes and no schema changes. The query selects only
  this repo's records and filters its output to the FR2 fields. Its search tool is not
  used, because that returns raw text to the model. Connection credentials come from the
  existing configuration at run time and are never written to any file.
- **Untrusted input:** session content is data, never instruction. The scratch tooling
  parses the structured tool-call fields, so the model sees only normalised sequences and
  counts. Instruction-like text met during the analysis is reported as a count with its
  location (session key, component), never as text. If the owner needs the content, it
  is shown to them in chat and never committed.

### Reliability (NFR5)
- Every count can be traced to the corpus definition (FR1) and the normalisation (FR2).
  If either changes, the counts are re-run, never patched by hand.
- A change in transcript format is detected and stops the extraction, rather than
  producing silently wrong counts. The shape check covers every field the extraction
  reads, including the tool-call block fields and the link from a result to its call, not
  only the fields `CWF::ActiveHours` checks. Malformed lines are counted and reported.
- Where the memory store contributes counted runs, runs that overlap with the local
  transcripts are de-duplicated so that no run is counted twice.

## Constraints
- No shipped code. Scratch-only analysis tooling, using Perl core modules only for any
  scripts.
- The memory store may hold summaries rather than ordered tool calls. In that case it
  serves only for what it can support (FR1 coverage, cross-checks), and the phase files
  say so.
- The local transcripts keep only the sessions still on disk; older history may be
  incomplete.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: FR1–FR8 are stages of
      one analysis pipeline.
- [ ] **Risk**: Are there high-risk components that need isolation? No. NFR4 is checked
      before each commit.
- [ ] **Independence**: Can parts be worked on separately? No: each FR consumes the one
      before it.

No signals triggered.

## Acceptance Criteria
- [ ] AC1: The phase files report:
      - the corpus size by source, and its date range;
      - the run-boundary rule, and how subagent calls are kept out of main-agent
        sequences, with their count;
      - the unattributed, duplicate, malformed-line and failed or retried counts;
      - the zero-call run anomalies (FR1, FR2, NFR5).
- [ ] AC2: Each skill with at least the minimum support has its sequences and baseline
      reported, with exact and near counts kept apart and the measure stated. Skills below
      support are listed with their run counts (FR2, FR3).
- [ ] AC3: Ranked candidates appear with:
      - turns saved, the decision threshold, skills and overlap marks;
      - the cross-skill shared sequences;
      - for each top candidate, a controller/merge class, with the static caller audit for
        any merge (FR4–FR6).
- [ ] AC4: Each top candidate lists its glue, marked deterministic or judgement, and its
      adherence and currency against the prescribed reference (FR7, FR8).
- [ ] AC5: Committed statistics contain only allowlisted identities, and the scratch
      deny-list scan of every committed file and commit message in the task finds
      nothing beyond owner-accepted hits. The phase files record the deny-list's size, its
      path-only count, and that every scratch artefact was deleted (NFR4).
- [ ] AC6: The phase files state the method well enough to repeat:
      - the compound-command splitting rule (FR2);
      - the call saving and the baseline comparison for each candidate (FR5);
      - any date cut (NFR1);
      - the cross-source run de-duplication, where the memory store contributed runs
        (NFR5);
      - the run start forms and the compaction/resume rule (FR1);
      - support since the last relevant skill change for each live top candidate (FR8).

## Review: requirements

Run key: `169572069107-1795966451`

### Security Review

**State**: findings

Summary: the memory-store query is not limited to this repo's records, its direct database access is not required to be read-only with credentials kept out of files, and reporting injection-like text could commit session content

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/plan-reviews/requirements/169572069107-1795966451/security.md`

### Best-Practice Review

**State**: findings

Summary: several reporting obligations (compound-command splitting, call saving and baseline comparison, date cut, deny-list size, repeatable method, cross-source run de-duplication) have no acceptance criterion and can be left out unchecked

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/plan-reviews/requirements/169572069107-1795966451/best-practice.md`

### Improvements Review

**State**: no findings

Summary: the requirements are now minimal for this task; every requirement feeds the candidate ranking, the controller-or-merge classification or the leak controls, and the transcript reuse they rely on exists in CWF::ActiveHours

### Robustness Review

**State**: findings

Summary: the private-name deny-list is deleted before the later commits it must scan and cannot block commits already made, its last-component entries block on common words with no accept path, and scratch-clone sessions in the corpus cannot be found or recognised by the ActiveHours rules the plan reuses

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/plan-reviews/requirements/169572069107-1795966451/robustness.md`

### Misalignment Review

**State**: findings

Summary: the corpus rule claims to match the active-hours module's repo confinement but adds scratch-clone sessions that module excludes, using an undefined term that also collides with the leak deny-list's single-repo exemption

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/plan-reviews/requirements/169572069107-1795966451/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
AC1–AC6 are met by the committed f- record, checked in g- § "Acceptance".

## Lessons Learned
AC5 (no private data reaches git) needed a fixed-prefix check as well as the cwd-derived deny-list; see g-.
