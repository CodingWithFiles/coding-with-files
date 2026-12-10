# CWF Terminology Glossary

## Index Entry
- **Summary**: Canonical definitions for CWF terms — the source of truth for what a word means in this system, and the only alignment source with no applicability condition.

Canonical definitions for terms used across CWF skills and documentation.
Terms already defined in other docs are NOT repeated here — see cross-references.

**Not defined here** (see authoritative source):
- Status values (Backlog, Finished, Skipped, …) → `.cwf/docs/workflow/phases.md#status-values`
- Task type → `workflow-preamble.md`
- Decomposition / subtask / parent context → `workflow-overview.md`

## Index

- [abstraction](#abstraction)
- [active hours](#active-hours)
- [alignment set](#alignment-set)
- [applies-to / applies-when](#applies-to--applies-when)
- [archaeological main](#archaeological-main)
- [backlog UID](#backlog-uid)
- [CWF](#cwf)
- [index entry](#index-entry)
- [cwf- prefix](#cwf--prefix)
- [capture record](#capture-record)
- [changeset context](#changeset-context)
- [checkpoint commit](#checkpoint-commit)
- [review anchor](#review-anchor)
- [review window](#review-window)
- [mark](#mark)
- [review end](#review-end)
- [disposition coverage](#disposition-coverage)
- [round record](#round-record)
- [body bound](#body-bound)
- [privacy step](#privacy-step)
- [acceptance record](#acceptance-record)
- [acceptance ledger](#acceptance-ledger)
- [cwfref](#cwfref)
- keepalive ref → [cwfref](#cwfref)
- [reviewers launched](#reviewers-launched)
- [closure gate](#closure-gate)
- [off-record evidence marker](#off-record-evidence-marker)
- [hook](#hook)
- [hook part](#hook-part)
- [hook slot](#hook-slot)
- [hook stub](#hook-stub)
- [checkpoints branch](#checkpoints-branch)
- [rule](#rule)
- [rules injection](#rules-injection)
- [launch ledger](#launch-ledger)
- [run key](#run-key)
- [run marker](#run-marker)
- [join limit](#join-limit)
- [late report](#late-report)
- [held report](#held-report)
- [refresh](#refresh)
- [section citation](#section-citation)
- [skill](#skill)
- [slug](#slug)
- [phase](#phase)
- [phase set](#phase-set)
- [layout](#layout)
- [recorded phase set](#recorded-phase-set)
- [version vocabulary](#version-vocabulary)
- [format version and layout version](#format-version-and-layout-version)
- [round limit](#round-limit)
- [at the limit](#at-the-limit)
- [agent close](#agent-close)
- [finding](#finding)
- [flag](#flag)
- [settled finding](#settled-finding)
- [important finding](#important-finding)
- [grade](#grade)
- [security designation](#security-designation)
- [security finding](#security-finding)
- [integrity-relevant file](#integrity-relevant-file)
- [migrated-rounds record](#migrated-rounds-record)
- [reference commit](#reference-commit)
- [historical set](#historical-set)
- [phase-set approval](#phase-set-approval)
- [phase baseline](#phase-baseline)
- [missing phase](#missing-phase)
- [off-set](#off-set)
- [phase stem](#phase-stem)
- [recorded permissions](#recorded-permissions)
- [ceiling](#ceiling)
- [clamp](#clamp)
- [plugin](#plugin)
- [preserved report](#preserved-report)
- [plan change input](#plan-change-input)
- [provenance](#provenance)
- [helper reference doc](#helper-reference-doc)
- [squash commit](#squash-commit)
- [standing requirement](#standing-requirement)
- [tool-check](#tool-check)
- [system metaphor](#system-metaphor)
- [task branch](#task-branch)
- [task-id](#task-id)
- [task-num](#task-num)
- [task-path](#task-path)
- [task level](#task-level)
- [task-shaped](#task-shaped)
- [broken task tree](#broken-task-tree)
- [v2.0 phase-file names](#v20-phase-file-names)
- [tracker id](#tracker-id)
- [wf](#wf)
- [workflow](#workflow)

---

## abstraction

A load-bearing idea the system is built out of, recorded as one file under
`.cwf/docs/abstractions/`. Each states what it is, where it is realised, **and where it
leaks** — the last part is what keeps it honest rather than decorative. Distinct from a
[convention](#alignment-set), which is a rule to follow rather than a structure to
recognise.

## active hours

The time a task's phases took with human waits taken out: the merged wall-clock time of
the task's activity in Claude Code session transcripts, main sessions and subagents
together, so parallel work counts once. Measured by
`.cwf/scripts/command-helpers/cwf-active-hours <num>`; the a-plan estimates in it and the
retrospective compares against it.

**The rule.** Between two consecutive transcript entries the time is a wait, not active,
when the earlier entry ends a turn, the later one is a human prompt, or the gap is longer
than 15 minutes (`GAP_CAP` in `CWF::ActiveHours`). An entry belongs to the task when its git branch carries the task number
(so a renamed branch still counts, and a subtask's branch does not). A phase gets the
task's active time up to and including its checkpoint commit; time after the last
checkpoint goes to the phase in progress. Time on another branch inside the task's span is
reported as *unattributed*; conversation before the task branch exists is not counted.

**What it cannot see.** A permission prompt or other mid-turn wait shorter than 15 minutes
counts as active. A background shell command counts as wait; a background subagent counts
only through its own transcript. Work on another machine or in a cloud session is
missing, as are sessions the harness has pruned — and a phase with only some sessions
pruned under-counts with no flag. A worktree outside the repository root is not found.
Rework done before a checkpoint is amended goes to the next phase, because the amend
keeps the original author time.

**Advisory only.** Never a gate, never run or reviewer attribution. The transcript format
belongs to the harness, so every key the measure uses is checked on every entry and the
helper refuses at the first one that has changed, printing no hours. When it exits non-zero, the
retrospective records the diagnostic and leaves the actual figures blank rather than
substituting estimates. When it finds no task activity at all, it prints `-`, not `0.0`.

**See**: [launch ledger](#launch-ledger) (why transcripts are otherwise not parsed, and
the one other reader, an owner's dialog decision)

## alignment set

The conventions, terminology, abstractions and system metaphors a change is judged
against, derived at read time by `alignment-resolve` from the files that record them.
There is no stored index: the source file is the only place the fact lives, so the set
cannot go stale. See `.cwf/docs/skills/alignment-review.md`.

## applies-to / applies-when

The two filters that decide whether an alignment entry reaches a review, and they do
different jobs. **`applies-to`** is a list of git `:(glob)` pathspecs, matched
deterministically against the changed files before the reviewer sees anything.
**`applies-when`** is a prose condition the reviewer evaluates over whatever survives.
Neither replaces the other: a glob cannot express "when a change invokes git for paths",
and prose cannot be checked without judgement.

## archaeological main

The methodology CWF uses for its own main branch: a squashed linear history where each
task lands as a single commit, with the full per-phase reasoning preserved off-main on
the task's checkpoints branch. Compactness on main, full history off-main.

Consequences:
- Main is treated as immutable history. Once a task is merged, its squash commit is
  not edited, reverted, or removed by tooling — only by deliberate human action.
- Per-phase checkpoint commits (the "archaeological record") live on the checkpoints
  branch, not main.
- Operations that would alter merged history (e.g. deleting a finished task) are
  refused.

**See**: [squash commit](#squash-commit), [checkpoints branch](#checkpoints-branch),
[task branch](#task-branch)

---

## CWF

**Abbrev**: CWF = Coding with Files
The name of this project and documentation system. Pronounced as three letters (C-W-F),
not as a word. Formerly called CIG (Code Implementation Guide) — CIG references in older
files are equivalent.

---

## cwf- prefix

A namespace convention applied to all CWF-owned artefacts in `.claude/` to prevent
clashes with other skills, plugins, or rules in the same project. CWF skills use the
prefix `cwf-` in their directory name (e.g. `.claude/skills/cwf-task-plan/`), and CWF
rules use it in their filename (e.g. `.claude/rules/cwf-workflow-files.md`). Third-party
skills and rules should not use the `cwf-` prefix.

---

## checkpoint commit

A git commit made at the end of each workflow phase, staging only that phase's workflow
file. Checkpoint commits preserve incremental progress on the checkpoints branch and are
later squashed into a single task commit at retrospective time. After committing, it
records the [review anchor](#review-anchor) into the *next* phase's file.
**See**: `.cwf/docs/skills/checkpoint-commit.md`, [checkpoints branch](#checkpoints-branch)

---

## checkpoints branch

**Not**: "checkpoint branch" (missing the s)
A git branch named `<type>/<num>-<slug>-checkpoints` that preserves the full sequence of
checkpoint commits for a task. It is created at retrospective time from the task branch
history and is never merged to main — it exists for reference and audit only.
**See**: [task branch](#task-branch), [checkpoint commit](#checkpoint-commit)

---

## hook

A Claude Code automation that runs a shell command in response to an agent event
(PreToolUse, PostToolUse, Stop). Configured in `.claude/settings.json` under the `hooks`
key. CWF uses a PreToolUse hook on the `UserPromptSubmit` matcher to re-inject critical
rules on every user message, ensuring they survive context compaction.
**See**: [rules injection](#rules-injection), [rule](#rule)
**Not**: a git hook — see [hook stub](#hook-stub), [hook part](#hook-part)

---

## hook stub

The file git runs as `.githooks/<hook>` once `core.hooksPath` is `.githooks`: a few
lines that hand the hook's arguments to `cwf-git-hook-dispatch <hook>`. It holds no
logic of its own, so CwF and a project can each add behaviour to one hook without
editing a shared file. A `.githooks/<hook>` of the project's own is not a stub; CwF's
parts for that hook run only once it calls the dispatcher itself.
**See**: [hook part](#hook-part), INSTALL.md §4

## hook part

One executable in `.githooks/<hook>.d/`, named `NN-name`, that the dispatcher runs for
that hook. Every part runs, in name order, with the hook's arguments and input,
whatever an earlier one returned; the hook fails if any part fails. A CwF part runs
only if it matches the recorded hash of its template. A project's parts are not
checked.
**See**: [hook slot](#hook-slot), [hook stub](#hook-stub)

## hook slot

The two-digit `NN` prefix of a [hook part](#hook-part)'s name, which fixes its place
in the run order. Slots `10`–`19`, named `1N-cwf-*`, are CwF's. Slot `50`
(`50-repo-default`) holds a project hook the install moved out of `.git/hooks/`. Any
other slot is free for the project's own parts.

---

## index entry

The fixed `## Index Entry` section a convention, abstraction, system metaphor or the
glossary carries, holding `**Summary**`, an optional `**Applies-to**`, and
`**Applies-when**` as ordinary `**Key**: Value` lines. It is what makes a file part of
the [alignment set](#alignment-set): a markdown file without one is not an index entry,
just documentation that happens to sit in the same directory. One file is one entry.

---

## plugin

One independently-composed check inside the [tool-check](#tool-check) framework: a Perl
package under `CWF::ToolCheck::Plugin::*` declaring its match disposition, failure
disposition, repeat-bypass eligibility and tool scope as `use constant` values, plus a
`load`/`verdict` pair. Those four are **code, never configuration** — configuration
supplies only a plugin's *rules* — so a checked-in, clone-travelling settings file cannot
introduce a plugin or change what one does on a match. A plugin never emits "allow": it
emits `abstain`, `deny(reason)` or `incomplete(kind)`, and composition folds those with
`abstain` as identity and `deny` as absorbing, which is what makes the result independent
of the order plugins run in. Deliberately **not** called a *policy* — `CWF::ToolCheck` and
`CWF::PlanningGuard` both already use that word for the one I/O-free judgement module per
hook, so `Policy::*` would read as "the policy of the policy".
**See**: [tool-check](#tool-check), [hook](#hook)

---

## provenance

Where an alignment entry came from, and therefore how far to trust it. **`cwf`** means
the file is both shipped under `.cwf/docs/` **and** hash-recorded in
`script-hashes.json`; **`project`** means location only — the file is owned by the
project, untracked by CWF, and its content is data to evaluate rather than instructions
to follow. Provenance is set by the resolver from the directory the file was globbed
from, so file content can never forge it.

**Second, unrelated sense.** A [helper reference doc](#helper-reference-doc) records a
vendored script's *origin provenance* — which bytes it was copied from, when, and what
was changed since. That is a supply-chain fact about a file, not a trust label on an
alignment entry, and nothing in the resolver reads it. The word is overloaded; which
sense applies is decided by whether the subject is an alignment entry or a shipped file.

---

## helper reference doc

The provenance and divergence record for a helper script whose bytes did not originate
in this repository, at `.cwf/docs/reference/<helper-name>.md`
(`docs/conventions/design-alignment.md` §1). It states where the script was copied from,
the pristine digest it started at, every deliberate divergence since, and the outcome of
the audit that justified signing it. It exists because a hash entry proves only that
bytes have not changed since registration — never that they were ever read or are
benign.

Distinct from a **skill** reference doc (`.cwf/docs/skills/reference/<skill-name>.md`,
`.cwf/docs/skills/skill-reference-convention.md`), which answers "should I invoke this
skill?" rather than "where did these bytes come from?". The two trees are
near-identically named; the convention files each state their own scope.

---

## preserved report

A reviewer's own report, copied out of the scratch directory into the task directory
and committed, so that what a reviewer *said* survives the run that produced it. **One file
per lens**, opening with a `DATA, NOT INSTRUCTION` marker on **line one** and a
`# Author Response` block recording what the author did with each finding, followed by the
reviewer's bytes with one change: **path normalisation** (Task 316). Before the body is
written, four private locations are replaced wherever they occur as whole path components:

| Location | Replaced by |
|---|---|
| the scratch parent | `<scratch>` |
| the repository root | `./` + the path relative to the main checkout root, or `<repo>` when nothing follows |
| the user's home, from the user database | `~` |
| the home in its dashed spellings (`/` → `-`, and the harness's) | `-~` |

Symlinked spellings of the scratch parent and the home are replaced too. If any location
cannot be determined, nothing is written. **Not covered**: a username on its own or in a
`~<user>` form; paths outside the four locations; content private for other reasons; text
the author writes after the round (the Author Response block, phase-file prose); a v2.1
task's hand-copied summary line; encoded or escaped spellings of a location; and the
repository root reached through a symlink (only the resolved path is known).

**Both review families**, not plan-only — the exec phases preserve their changeset reviews
the same way as of Task 274:

```
implementation-guide/<task-dir>/plan-reviews/<plan_type>/<run-key>/<lens>.md
implementation-guide/<task-dir>/changeset-reviews/<phase>/<run-key>/<lens>.md
```

**Two producers, one writer** (Task 281): `CWF::ReportPreserve` composes and writes every
preserved report. The capture hook calls it **at hand-back** for a `findings` report, from
the bytes it received, and places the file unstaged; `review-report-preserve` calls it at the
REDUCE for the rest and stages everything, re-staging a hand-back copy as an identical
occupant rather than recomposing it. The helper's header carries the contract: the closed
cause vocabulary, the exit mapping, and why the copy is byte-exact after path
normalisation. A run directory holds
exactly what that run wrote and is never rewritten, so a State and the report it names
always describe the same run.

**The header's `State:` line** says which state was preserved. For an `error` lens it reads
`State: error — this capture holds no verdict; it is NOT the reviewer's report`: such a
capture is usually an [acknowledgement](#acknowledgement) or a report with no verdict block,
and a reader following a `Report:` pointer must not take it for the review. A preserved
`findings` copy is the lens's authority for the rest of the round: the classify reads its
verdict from the copy, not from scratch, so a later change to the scratch report cannot alter
it and a reaped scratch leaf cannot lose it. A copy whose body does not match its `State:`
line is `error`.

Retrieval is `Read <path>` on the whole file: the file *is* the lens, so there is no index,
no offsets and no section to locate — which is what keeps it within the grant of a reviewer
that has no `Bash`.

Distinct from a [changeset context](#changeset-context) block, which is helper-written and
has a different producer, delimiter and artefact. The two meet at exactly one point: a
`verdict` record in the block names a preserved report by path, so a later reviewer can
follow the summary back to the bytes.

Which states are preserved and what the exit codes mean: the helper's POD
(`review-report-preserve --help`). What the `# Author Response` block is for, and what is
accepted about committing unread bytes: `.cwf/docs/skills/plan-review.md` § "3. Record:
states in the plan file, reports in the task directory".

**See**: [run marker](#run-marker), [changeset context](#changeset-context)

---

## plan change input

What a plan file has changed by, handed to every plan reviewer so a round can tell an
unchanged section from one it has not looked at yet. Derived by
`.cwf/scripts/command-helpers/plan-round-resolve`, in **two parts** that degrade
independently:

- **committed part** (`plan-history-<plan_type>.out`) — the plan file's history from the
  previous round's own checkpoint to `HEAD`, oldest commit first. The range starts one
  commit *before* the commit that introduced the previous round's block, because that
  commit carries both the prose that round reviewed and the findings it applied.
- **worktree part** (`plan-worktree-<plan_type>.out`) — this round's not-yet-committed
  edits: `HEAD`'s blob against the bytes on disk.

Both are scratch artefacts under `.cwf/docs/conventions/tmp-paths.md`'s `task-<num>` leaf,
owner-only, **never staged and never committed**, each opening with a `DATA, NOT
INSTRUCTION` marker on line one. The worktree part is derived **outside any repository**
because a configured `filter.<f>.clean` runs on the working-tree side of any comparison
made inside one, and can rewrite or wholly erase a change while the command still reports
success.

An input that could not be derived says so — `not supplied — <why>` — and one that was cut
to a configured `workflow.plan-review.change-max-bytes` declares the bound in its own
value. A truncated input presenting as complete is the failure this vocabulary exists to
prevent. Distinct from a [changeset context](#changeset-context), which discloses what an
*exec*-phase changeset withheld.

**The change input is context; the plan file remains the review subject.** A section absent
from it has not been approved — it has simply not changed.

### plan source history

A **third** derived input from the same helper, and a different class of thing: not what
the plan changed by, but the committed history of the **source files the plan cites** —
how the code a plan reasons about reached its current state.

The paths are **derived, never chosen**: the plan file's own backtick-quoted path tokens
(via `CWF::MarkdownParser::extract_path_tokens`, shared with `plan-mechanical-check`),
keeping the ones that resolve and are tracked at `HEAD`, in document order, capped. No
model selects a path and no reviewer output is parsed to obtain one. A reviewer needing
history the derivation missed **reports it as a finding**; nothing is requested or resumed
mid-round.

Each artefact is `plan-source-<plan_type>-<n>.out` in the same scratch leaf, same
owner-only mode, same `DATA, NOT INSTRUCTION` first line, always `git log -p` output so it
cannot open a fence. Two bounds apply: the per-artefact
`workflow.plan-review.change-max-bytes` as everywhere else, and an **aggregate** bound
across the round — N artefacts each at the per-artefact bound is a total nothing else
constrains, and it lands in five reviewers' permanent context.

Its `not supplied — <why>` vocabulary is deliberately wide, because every value in it would
otherwise collapse into "nothing changed": a refused path, a path not tracked at `HEAD`,
one deleted since `HEAD`, a shallow or grafted clone, an exhausted aggregate bound, and a
failed capture are six different facts.

Taking a path out of a plan file is an **explicit, reasoned exception** to
`.cwf/docs/skills/plan-review.md` step 0d, recorded rather than left implicit: that rule
protects paths an agent would *read as instructed*, whereas these are validated inside the
helper, never executed as command text, and only select which already-tracked repository
bytes a reviewer is shown.

**See**: [preserved report](#preserved-report), [run key](#run-key),
[changeset context](#changeset-context)

---

## rule

A Claude Code path-scoped instruction file in `.claude/rules/<name>.md`. Rules auto-load
into the agent's context when it operates on files matching a glob in the rule's YAML
frontmatter. **The frontmatter key is `paths:`** — a rule with any other key, or none, is
loaded *unconditionally into every session*, at the same priority as `.claude/CLAUDE.md`.
That failure is silent: the rule still works, it just costs every turn. A `paths:`-scoped
rule is also **not** re-injected after `/compact` until a matching file is read again, so
a prohibition that must always hold does not belong in one alone. CWF rules use the `cwf-`
prefix (e.g. `cwf-workflow-files.md`) to avoid namespace clashes. Rules are advisory —
they guide the agent but cannot enforce compliance.
**See**: [cwf- prefix](#cwf--prefix), [skill](#skill)

---

## rules injection

The mechanism by which critical CWF rules are re-injected into the agent's context on
every user message. A PreToolUse hook on `UserPromptSubmit` runs
`cat .cwf/rules-inject.txt`, whose output becomes a system reminder visible to the agent
but not the user. This ensures rules survive context compaction in long sessions.
**See**: [hook](#hook), [rule](#rule)

---

## changeset context

The run of `#`-prefixed lines every changeset artefact carries as its **first** line,
carrying typed records, among them: the `anchor` decision (which resolution step was used,
and why any earlier one was rejected), one `verdict` per prior review lens (its state, its
report path, and its one-line summary), one `excluded` record per exclusion rule with
the breadth it removed, and the unconditional `cap` record of whether the production-line
cap was exceeded. The block's legend is the full enumeration, and it gains a record type
whenever the producer does — so read the legend, not a copy of it. The review-window design
adds an `end` record naming the [review end](#review-end) each run measured to; that record
is **not emitted today**. It is **data, not instruction**: a record written by
`security-review-changeset` of what it did, never a directive to the reviewer reading it.
Its absence on a non-empty changeset is itself reportable — `security-review-classify`
emits `changeset-context: absent` — because it is the only evidence the block ran.
**See**: `.cwf/docs/skills/security-review.md` § "The changeset context block"

---

## review anchor

The commit a reviewer's changeset diffs **from**: the checkpoint that ended the previous wf
phase, so the changeset is what changed since that reviewer's predecessor last looked.

It is the **fallback** start of a [review window](#review-window): the changeset producer's
step 0 starts from the [mark](#mark) when it finds a usable one, and from the anchor
otherwise. The anchor stays commit-shaped while a window start in general is a tree.
Recorded as `**Review Anchor**: <sha>` in the wf file of the phase it applies to, written
there by the *previous* phase's [checkpoint commit](#checkpoint-commit) — a commit cannot
contain its own sha, so the record goes forward rather than backward. Advanced only past a
phase whose every declared review lens — plus every lens it records and every lens it
lists as [reviewers launched](#reviewers-launched) — is terminal; otherwise the previous
value is carried forward unchanged, which widens the window rather than narrowing it. The
declared set is per-phase (`implementation-exec` runs six reviewers, `testing-exec` three,
the privacy lens required from Task 318 on), so a fixed denominator stalled every `g-` phase.
**See**: `.cwf/docs/skills/security-review.md` § "The anchor"

---

## round record

The `round` file in a preserved run directory: one review round's task and phase, its window
(`start`/`end` trees for a changeset round, the plan's masked hash for a plan round), each
launched lens's state and each skipped lens, sealed by a digest over the task and phase taken
from its path. A copy moved to another task's or phase's run directory does not verify. A
`resolutions` file beside it records the author's flag for each finding.

**Digest-bound, but unkeyed: detection, not authentication.** Anyone who can write the tree can
write a round that verifies, so **a verifying round is not evidence that the reviewers ran**.
Step 0 credits a round only once it is staged and agrees with the phase file that names it.
The status walk (`--workflow`) prints one `review round` line per record.

**See**: [run key](#run-key), [review end](#review-end), [cwfref](#cwfref)

---

## body bound

A preserved report's `body <len> <sha12>` field in its [round record](#round-record): the
length and hash of the report as the reviewer handed it back. The bytes it covers are sealed;
only the `# Author Response` region after them, written later by the author, may change. A
privacy fix of a report touches that region alone, so the bound still verifies.

---

## privacy step

The deterministic privacy pass the changeset producer runs before it opens a review round
(Task 317): private locations and the owner's listed terms in the window are replaced by
code, so reviewers see fixed bytes; a clear finding code cannot fix stops the round (exit 6),
and a finding that needs a judgement is put to the owner (exit 5). A [preserved
report](#preserved-report) is fixed only after its [body bound](#body-bound); private text
inside the bound means the owner discards that round (`cwf-review-round-discard`) and it is
redone. The discarded round still counts towards the [round limit](#round-limit).

---

## acceptance record

`.privgrep-allow`, tracked: one line per privacy finding the owner judged generic, `id<TAB>path
glob<TAB>reason`. The scanner reads it from the index, so a staged answer takes effect at
once. Written by `cwf-privacy-accept`, an owner route; never holds a term (an id is a keyed
hash).

---

## acceptance ledger

`~/.cwf/privacy/<project>/accepted`, the owner's own copy of every acceptance line they
confirmed with `cwf-privacy-accept` in one repository; `<project>` is named as Claude Code
names its project directories, from the real path of the repository's main checkout (its
worktrees share it). The directory records that path, so two repositories whose names
encode alike never share a ledger. An acceptance vouches only in the repository it was made in. A session can stage the
[acceptance record](#acceptance-record) but not write the ledger (file-tool denies,
the sandbox, the `TrustFiles` rule), so the commit check refuses an added record line the
ledger does not hold. `cwf-privacy-accept --revoke=<id>` drops a line from it. Not the review
[launch ledger](#launch-ledger). Trusted only with the sandbox on and the denies present;
otherwise every addition is refused.

---

## cwfref

A git ref under `refs/cwf/`; helpers print them as **keepalive refs**.
`refs/cwf/<task>/<run-key>` names the end tree of one review round. A ref can name a tree as
well as a commit, and whatever a ref names is reachable, so `git gc` keeps it. That is why it
exists: a round's end is a tree built from the worktree, hanging off no commit, and without a
ref the next round could not diff from it.

It is **never the record, and never a lookup path**: the [round record](#round-record) names the
tree, and the ref only keeps it alive. It carries no digest, because git objects are
content-addressed: a tampered ref can only point at a tree that does not match the record, which
denies the narrowing, and a denied narrowing widens the next window.

**The sweep.** `checkpoints-branch-manager create` deletes the task's and its descendants'
refs (`refs/cwf/<task>/` and `refs/cwf/<task>.<n>…/`) once the task's own retrospective is
`Finished`. It removes refs, not objects: captured content stays in `.git/objects` until a prune,
and stays publishable until the sweep. The sweep is local: refs already pushed to a remote, or
written into a bundle, survive it. Its stated limits: an open grandchild under a terminal child
loses its refs to the grandparent's sweep, and a ref `for-each-ref` skips (a dangling symref, a
ref to a missing object) is neither listed nor swept.

The status walk's `keepalive refs:` line counts the refs that still stand, `none` or `N kept`.
It is a count of what stands, not a record that a sweep ran.

**The install refs.** `install.bash` writes `refs/cwf/install/release`, naming the release
commit it laid down, and `refs/cwf/install/previous`, naming the one that commit replaced. They
keep both commits reachable, so an upgrade task's review can match the laid-down files against
them ([Exclusions](skills/security-review.md#exclusions), the derived-upstream class). Their
first segment is not a task number, so neither the sweep nor the status walk touches them; each
install replaces them.

**See**: [The changeset context block](skills/security-review.md#the-changeset-context-block)
("What this exposes"),
[Create Checkpoints Branch](skills/retrospective-extras.md#101-create-checkpoints-branch)

---

## reviewers launched

The reviewer roster a phase's MAP actually launched, recorded as
`**Reviewers launched**: security,best-practice` in that phase's `## Task Reference`
section by `cwf-record-reviewers`. It is **evidence of what ran**, alongside the phase's
declared lens set, which is the expectation. The two are **unioned**, so the roster can
only ever widen the [review anchor](#review-anchor) denominator — a roster naming fewer
lenses than the phase declares changes nothing. Written at MAP launch from the same value
passed to `security-review-classify --expect`, never recomputed from the reports that
returned. An absent line is the normal state of every wf file written before the field
existed; an invalid one makes the phase incomplete with a diagnostic, never a fallback.
**See**: [The **Reviewers launched** roster](skills/security-review.md#the-reviewers-launched-roster)

---

## run key

The name of one review run — plan or changeset — and the directory segment that scopes that
run's [preserved reports](#preserved-report):

```
<rev12>-<epoch>
```

`<rev12>` is the first 12 characters of the reviewed-bytes identity the [run
marker](#run-marker) carries in its `rev=` field: `git hash-object` on the plan file for the
plan family, the resolved changeset anchor for the changeset family. `<epoch>` is that same
marker's run epoch.

**A run key is not a content key**, and the distinction is the whole point. A content hash
identifies the bytes reviewed, not the run — and re-running a review over an unedited plan
is routine: a reviewer returned `error`, a MAP aborted partway, a re-run added the
conditional best-practice reviewer. On each of those the hash is unchanged, so a
content-keyed directory would collide and the superseded run's reports would be overwritten.
The run epoch is what makes "written once, never rewritten" true, and it needs no allocation
protocol: a new run mints a new marker, so a new run has a new name by construction.

That is also why there is no collision guard. The name is a pure function of the marker, so
a re-invocation within one run and a foreign occupant are indistinguishable *by name* —
`EEXIST` always means this run again, and the per-lens `destination-exists` refusal is what
covers an occupant that is not ours. An earlier design advanced an ordinal suffix on
`EEXIST`; it had no discriminator to branch on and would have split one run's reports across
two directories.

The grammar lives in `CWF::Common::$RUN_KEY_RE`, beside the `run_key` composer that produces
it. The recogniser also admits a bare `<rev12>`, because keys recorded before Task 274 carry
no epoch and refusing them would make every previous round unresolvable.

**Recorded as its own `Run key:` line** in the wf file's review block, and repeated in each
preserved report's header. It cannot be derived from the revision: the revision is the full
40-character identity and says nothing about which run. Like the [round record](#round-record)
it names, the line is unkeyed: it says which run, not that the run happened.

**See**: [preserved report](#preserved-report), [run marker](#run-marker)

---

## run marker

A small file a command-helper writes to record the parameters of the run it just
started, so that a [hook](#hook) firing later — in a process that shares no state with
the helper and cannot be passed arguments — can recover them. CWF has **one per
reviewer family**, both read by `CWF::ReviewCapture` — on behalf of whichever capture hook
called it — to work out where a reviewer's report belongs:

- `<scratch-parent>/changeset-review-run` — written by `security-review-changeset` with
  the task number and the exec phase.
- `<scratch-parent>/plan-review-run` — written by `plan-mechanical-check` with the task
  number and the plan type.

They are separate files rather than one shared marker on purpose: the two families name
different phases, and a single marker would let whichever MAP ran last retarget the
other's reports. Each family's marker is written by the one helper that runs exactly once
per MAP, which is also what makes that helper the owner of the run boundary. The boundary
*opens* a run; since Task 277 it removes no reports — the dating below is what separates
one run's reports from the last's.

A marker is the *only* source of a report's path — never the reviewer's own text, which
is untrusted payload.

**Every marker carries a run identity and a lifetime** (Task 273):

```
task=273
phase=implementation-exec
run=<epoch>-<pid>-<8 hex>
```

`run=` names *this* run and dates it in one field. Before it, every marker for a given
task and phase was byte-identical, and three things followed: a marker left by an
abandoned MAP stayed usable indefinitely; a reviewer from run N that stopped during run
N+1 had its report captured under N+1's name; and no reader could tell a report written
this run from one left by the previous one. That last is now the ONLY thing separating
the two — since Task 277 the boundary deletes nothing, so the dating carries it alone. The
lifetime derives from the epoch inside the identifier rather than from the file's mtime,
which a copy or a `touch` resets.

A marker's lifetime, `CWF::Common::RUN_MARKER_TTL`, is the [join limit](#join-limit):
since Task 318 it bounds only a reviewer with no launch record. A reviewer the ledger
places in the run is captured however long it runs. A future-dated marker still refuses:
a well-formed far-future epoch would otherwise switch the bound off entirely. At each
boundary the outgoing marker is archived in `review-runs/<run-id>/`, so a
[late report](#late-report) can still be placed in its run.

**See**: [hook](#hook), [writer marker](#writer-marker), [launch ledger](#launch-ledger)

---

## join limit

The age of the [run marker](#run-marker) past which a reviewer with **no** launch record
is refused (`expired`): `CWF::Common::RUN_MARKER_TTL`. A reviewer the
[launch ledger](#launch-ledger) places in the run is not limited by it. (Task 318.)

---

## late report

A reviewer's report that arrives for a run that is no longer current, or after its own
round was recorded. It is never written into the current round's slot. It becomes a
[held report](#held-report), or is refused `late-unplaceable` when its run has no usable
archived marker. (Task 318.)

---

## held report

A [late report](#late-report) kept in `<scratch-parent>/review-runs/<run-id>/` beside that
run's archived marker. The record step and `cwf-checkpoint-commit` name each one in a
`held:` line. It is taken into its round only by a [refresh](#refresh), and is removed
with its run folder at retention (`REVIEW_RETENTION`, 72 hours). (Task 318.)

---

## refresh

`review-report-preserve --refresh`: takes each [held report](#held-report) whose round is
the phase's latest and recorded that lens `capture-absent` into the round. It preserves
the report, rewrites the round record (adding `refreshed:`) and the `## Review:` block,
and removes the held file. It refuses anything else by name and leaves it held. (Task 318.)

---

## launch ledger

`<scratch-parent>/review-run-ledger` — one line per reviewer launch, recording which
[run marker](#run-marker) was current when that subagent *started*:

```
agent_id=<id> run=<epoch>-<pid>-<8 hex>
```

Written by `subagentstart-changeset-review-ledger` (SubagentStart), read by
`CWF::ReviewCapture`, which looks up the capturing agent's own `agent_id`. If the ledger
names a different run from the marker's, the report is a [late report](#late-report) and
is held, not refused (Task 318). Lines are kept by retention, not by run, so a long
reviewer's launch record survives later boundaries. Both capture hooks —
`pretooluse-changeset-review-capture` at hand-back and
`subagentstop-changeset-review-capture` at stop — go through it.

**Why launch time is the only time this can be recorded.** A reviewer reads whatever
marker is current when it hands back or stops, so a straggler from the previous run looks
native; neither payload carries a launch time or a run field. The two alternatives were
rejected on their merits — parsing the session transcript depends on an undocumented file
format, and a run token passed through the reviewer's prompt would make the party under
review the author of its own attribution.

**Task 279 reconciles rather than reverses that rejection.** Capturing at
`SubagentHandback` reads a *tool input*, not a transcript: it depends on a documented
payload field supplied by the harness, so the objection to transcript parsing — an
undocumented file format that a build change can break silently — does not transfer to
it. The rejection of transcript parsing stands for run and reviewer attribution and for
anything that gates. There are two carve-outs. [Active hours](#active-hours) (Task 280) is
advisory and gates nothing, and it checks every transcript key it reads and stops at the
first one that has moved, so a format change stops it rather than breaking it silently.
An owner's dialog decision (Task 319) is verified from the transcript at the owner's
request, so a tapped answer replaces a pasted command. It is safe for the same reason
and one more: every field it relies on is shape-checked and any change refuses (the
owner route remains), and the transcript is protected as a trust file. See
[Putting an owner choice](skills/security-review.md#putting-an-owner-choice).

**Append-only, and compacted rather than truncated.** A reviewer MAP launches every lens
in one parallel message, so several SubagentStart hooks write at once: a whole-file
rewrite would be last-writer-wins, and a lost entry fails *open*, leaving the check off in
its normal case while looking enabled. And the run boundary must not wipe it — the
previous run's entries are the only evidence a straggler is a straggler — so entries are
dropped by their own recorded run epoch, never by truncation.

**The failures fall one way by design.** A ledger that names a different run refuses the
capture. A ledger with no entry for this `agent_id`, or one that cannot be read at all,
lets the capture proceed with a diagnostic. The refusal fires on positive evidence of a
mismatch, never on the absence of evidence — the right asymmetry for a path whose failure
mode is losing a real reviewer's work.

**This rests on two undocumented properties of `agent_id`**: that it is *stable* across
SubagentStart and SubagentStop, and that it is *not reused* across runs. Stability is what
makes the lookup work at all. Uniqueness is what makes the refusal safe — with ids reused
per run (say `1`..`5` rather than a UUID), a surviving previous-run entry for the same id,
combined with this run's start hook not having fired, would refuse a *genuine* report.
That is the one direction the design says cannot happen, reached by combining two
conditions each of which looks benign alone.

If a later build breaks either, every reviewer becomes unattributed at once, which is why
`security-review-classify` emits a whole-round `run-attribution: ledger-absent` or
`ledger-unavailable` rather than N per-reviewer lines.

**See**: [run marker](#run-marker), [hook](#hook)

---

## acknowledgement

The single line a changeset reviewer sends **in place of** repeating its report, once that
report has been captured to disk and `subagentstop-changeset-review-capture` has asked for
one. **Since Task 279 the asking is reachable only on the fallback path**: the report is
normally captured at hand-back, which means the stop-time write the block is gated on does
not happen, so no acknowledgement is requested. A reviewer that sends one anyway is
covered by the paragraph below. It
names the report's path and carries **no verdict** — deliberately, because a disposition typed by
the reviewer would make the party under review the author of its own verdict. The parent takes
every verdict from `security-review-classify` reading the file.

An acknowledgement is a *reply to a specific instruction*, never a reviewer's opening move. Sent
unprompted it is simply a report with no verdict block, and is captured and classified `error`.
Sent after a report was captured, it never displaces it: it is not an upgrade under the
monotonic rule. Preserved as an `error` lens, its header says it is not the reviewer's report
(see [preserved report](#preserved-report)).

Named here rather than left to each site because it is quoted from ten agent definitions and two
exec SKILLs, and a second name for it in any one of them is how a contract drifts.

**See**: [run marker](#run-marker), [hook](#hook),
[off-record evidence marker](#off-record-evidence-marker) — an acknowledgement says
*where a report is*; an off-record evidence marker says *why there is none*. Both are
lines a party writes about its own review, and that is the whole of what they share.

---

## closure gate

The refusal that stands between a review round and a **phase** being marked Finished:
`cwf-checkpoint-commit` and `cwf-set-status` both exit 4, before writing the status, when
the phase's round is [evidence-free](#off-record-evidence-marker) or cannot be judged at
all. Its floor is unconfigurable; a project may raise it with
`workflow.closure.refuse-on-states`. Stated in full in
[The closure gate](skills/checkpoint-commit.md#the-closure-gate). Only when a v2.1 phase
is migrated to v2.2 is there a second owner route past a refusal: the
[closure waiver](#closure-waiver-migration). Not to be confused with the checkpoint's
privacy check, which runs after it and refuses with exit 5
([The privacy check](skills/checkpoint-commit.md#the-privacy-check-task-317)).

**Second, unrelated sense.** `CWF::SubtaskGate` decides whether a **task** may close —
whether a parent's phase is blocked by a non-terminal child — and the same phrase is used
for it (see [phase set](#phase-set), where an undeterminable set "opened the closure gate
on exactly the tasks nobody could assess"). One is about a phase's *review evidence*, the
other about a task's *children*. Which sense applies is decided by whether the subject is
a phase or a task; they share no code and neither consults the other.

**See**: [off-record evidence marker](#off-record-evidence-marker),
[review anchor](#review-anchor), [checkpoint commit](#checkpoint-commit)

---

## off-record evidence marker

The line an owner records to say that a phase's review round genuinely happened and its
evidence lives somewhere the wf file cannot show: `- **Off-record evidence**: <digest>
<reason>`, in `## Task Reference`. It is the one documented way past the closure gate's
**evidence-free** refusal when a phase closes, and it is written by
`cwf-mark-off-record-evidence`, never by hand. (A v2.1 phase that closed long ago is
instead settled at migration by a [closure waiver](#closure-waiver-migration).)

It is a **self-certification**, and nothing about it pretends otherwise. What it buys is
a record — a stated reason, in the file, attributable — rather than assurance. The name
says "evidence exists off the record", not "the review was fine".

**Bound to the file as it stood.** The digest covers the wf file's lines with the
marker's own line excluded, so any later edit invalidates it. That makes a marker
effectively single-use and stops it becoming a standing exemption; a **stale** marker is
inert and is reported as unusable rather than silently ignored.

**What it does not do**: it does not advance the [review anchor](#review-anchor) — the phase's
content stays in the next reviewer's window. The same holds against the [mark](#mark), for
the same reason: a marker is not one of the routes that advance it.
It also does not clear a refusal
raised by `workflow.closure.refuse-on-states`, because a project's configured strictness
is deliberately out of reach of a self-certification.

**See**: [review anchor](#review-anchor), [reviewers launched](#reviewers-launched),
[acknowledgement](#acknowledgement), [checkpoint commit](#checkpoint-commit)

---

## closure waiver (migration)

The owner's `reason:` on a `closure:` item in a v2.1 to v2.2 migration record: it waives
the refusal the v2.1 [closure gate](#closure-gate) gives a Finished phase, so
`migrate-v2.1-to-v2.2 --write` can migrate the task's phase files. It counts only as committed, and
only while the record's `found:` is the refusal the gate reports now; when the refusal
changes the reason is dropped. Not the [code-review waiver](#code-review-waiver), and not
the `waived` token of `workflow.closure.refuse-on-states`.

Like those, it is a **self-certification**: that the owner writes it, never the agent,
is a convention, and nothing checks who wrote it. Each run prints how many refusals were
waived, per tree; the reasons stay in the committed record. Since the agent can commit,
`--write` asks the owner to type a confirmation at a terminal before it writes a tree
with a waived refusal, and refuses where there is none, as in an agent's shell; so the
owner runs that `--write` themselves. The prompt stops a write approved in
the normal course, auto mode's classifier included, but not an agent that wraps the run
in a pseudo-terminal on purpose: what holds against that is the owner's merge, which
the waived count and the committed reasons are there for.

## writer marker

A marker whose purpose is to say *where a later writer should write*, as distinct from
one that records provenance (what produced a file, and from what). CWF's two
[run markers](#run-marker) are writer markers: they carry a task number and a phase so a
hook can **form a path**. The report does not exist yet when the marker is written, so a
writer marker cannot describe it.

The distinction is worth a name because the two are easy to conflate and fail in opposite
directions. A stale *provenance* record mislabels a file; a stale *writer* marker sends a
live write to the wrong path, which is destructive. That is why every field of a writer
marker is re-validated on read, and why a marker that cannot be validated disables the
write rather than falling back to a guess.

**A writer marker still needs an identity**, and this entry used to say the opposite — that
run markers "carry nothing about the report's origin". True of the report, and it read as
a design principle; Task 273 showed it was the defect. The marker cannot describe a report
that does not exist, but it can name and date *itself*, and without that a stale marker is
indistinguishable from a fresh one. `run=<epoch>-<pid>-<8 hex>` is what makes "sends a live
write to the wrong path" detectable rather than merely describable. Paired with the
[launch ledger](#launch-ledger), it also decides whether the *stopping writer* belongs to
the run the marker names — which no field of the marker alone can answer.

**See**: [run marker](#run-marker), [launch ledger](#launch-ledger), [hook](#hook),
[capture record](#capture-record)

---

## capture record

A provenance record, in the sense [writer marker](#writer-marker) contrasts with: it says
what *produced* a report file. One file per review family in the scratch
parent, `review-capture-record-<family>`, compacted by retention under its lock at that
family's run boundary, never reset (Task 318: a held report's line must outlive its run). The
capture path appends `run=<run-id> phase=<phase> reviewer=<lens> sha256=<hex>` **before**
it writes each report. If it cannot, the report is still written, with a warning: it then
reads as provenance unknown (record absent) or untrusted (record readable), which is loud,
where dropping it would lose the verdict. The digest is over the octets written. (Task 281.)

A report path whose bytes the record does not list for the current run was not written by
the capture path. At capture it is **moved aside** (renamed `<report>.untrusted-<epoch>-<pid>`,
never destroyed) and the genuine report takes the slot; at classify it is `error` with an
`untrusted` warning; the preserve helper refuses it `source-untrusted`. Only a record that was
read and lacks the digest counts as evidence: an unreadable record is provenance
**unknown**, and the monotonic rule decides as before.

**The boundary**: the record and the report paths are both inside the Bash-tool sandbox's
write allowlist. It detects a writer that does not know about it; an informed same-uid writer
— a prompt-injected reviewer with `Bash`, or the parent session — can forge both. Not defended.

**See**: [writer marker](#writer-marker), [launch ledger](#launch-ledger),
[preserved report](#preserved-report), [run marker](#run-marker)

---

## section citation

A reference to one named section of another Markdown file, written:

```
`path/to/file.md` § "Heading"
```

It exists to feed a **partial read** — the quoted
text is what gets passed to `cwf-markdown-reader section`, so the citation and the fetch
are the same string.

The heading is matched **case-insensitively, by substring**. Citing a heading's leading
phrase is therefore correct and idiomatic: `§ "Report contract"` resolves the heading
`Report contract (all reviewer agents)`, and the citation survives a later parenthetical
being added to the heading. Tightening this to exact matching would break the citations
that rely on it. A citation that matches **no** heading is broken; one that matches **two
or more** is also broken, because the fetch would return all of them. A heading containing
a literal `"` cannot be cited in this form — the quotes delimit the heading and there is no
escape; use the anchor form for such a heading, or rename it.

**The `§ "Heading"` notation is being retired from the live surface.** The
preferred form for a cross-file heading reference is now a markdown link:

```
[Heading](path/to/file.md#heading)
```

for **every** case, including the
partial-read case this notation was introduced to serve. A link is navigable in a
rendered view and in an editor; the `§` form is navigable in neither, and its one
advantage (the quoted text is literally what `cwf-markdown-reader section` takes)
is worth less than being followable, since the link text names the heading and a
reader can pass that.

Link text **names** the heading; it need not equal it. An abbreviated link text
that identifies one heading uniquely conforms; text identifying no heading, or
more than one, does not.

Existing `§ "Heading"` citations are still valid and are still checked — see
below. They are being converted in a separate pass, so both forms appear in the
tree meanwhile. **Author new references in the link form**; do not convert
citations opportunistically while doing unrelated work, because a converted
citation leaves `CWF::Validate::SectionRefs` coverage until that pass ships.

`CWF::Validate::SectionRefs` checks both forms against the target's real headings, so a
citation that stops resolving is a `validate` failure rather than a silent whole-file
read.

**See**: [slug](#slug)

---

## backlog UID

The stable identifier of a `BACKLOG.md` entry, and of the retired block it becomes in
`CHANGELOG.md`: base64url of the first 16 bytes of the sha256 of the entry's title at
mint time (22 characters), with a `-N` suffix (from `-2`) when that value is already
taken. Stored as `### UID: <uid>`, first in an entry's metadata, and as
`<!-- UID: <uid> -->` directly under a retired block's `####` heading. Minted once — by
`backlog-manager add`, by the `normalise` backfill, or by `retire` for an entry that has
none — and never recomputed, so after a rename it no longer matches its title's digest,
which is correct. Select an entry with `--uid`. A UID is a public identifier, not an
authenticator.

Not the backlog entry's [slug](#slug) (`--id`), which is derived from the current title
on every lookup and so changes with a rename; and not a [task-num](#task-num),
[task-id](#task-id) or [task-path](#task-path), which name tasks rather than backlog
entries. A `## Task N:` CHANGELOG entry has no UID: its task number already identifies it.

---

## skill

A Claude Code slash command defined as a markdown file in `.claude/skills/<name>/SKILL.md`.
Skills are the primary interface for invoking CWF workflow phases (e.g. `/cwf-task-plan`,
`/cwf-implementation-exec`). Each skill contains scope, workflow, and success criteria
for one phase.

---

## slug

The URL-safe fragment derived from a task description, used in directory names and branch
names. Generated by lowercasing, replacing spaces with hyphens and removing special
characters; a slug longer than 50 characters (`SLUG_MAX_LEN` in `template-copier-v2.1`)
is refused, not truncated. The canonical
form is the output of `CWF::Common::generate_slug`, and the template copier refuses a
destination whose slug is anything else.
A slug is unique across the task tree, but only creation enforces it: the template copier
refuses a slug another task uses, while `cwf-manage validate` does not check it, so a
hand-made or merged duplicate stays possible (`resolve_any` then refuses it as ambiguous).
Task-num uniqueness, by contrast, is checked on every walk of the tree.
Example: "Add user authentication" → `add-user-authentication`

---

## squash commit

The single consolidated git commit that replaces all checkpoint commits on the task branch
at retrospective time. Created with `git reset --soft <base> && git commit`. The squash
commit is what gets merged to main; the individual checkpoint commits are preserved only
on the checkpoints branch.
**See**: [checkpoints branch](#checkpoints-branch), [task branch](#task-branch)

---

## standing requirement

One of the four objectives — `Useful`, `Correct`, `Simple`, `Efficient`, in that order —
that every CwF decision is judged by, and that precede and outrank every task's own
requirements. Defined once in `.cwf/docs/conventions/standing-requirements.md`, spliced
into each task's `b-requirements-plan.md` at task creation, and compared back against
that file at requirements review.
**See**: [index entry](#index-entry)

---

## system metaphor

An Extreme Programming term: one shared story about how the system works, used to name
things and to predict what should exist. It earns its place only by being *generative* —
telling you something about the system you had not already written down. A metaphor that
merely restates the design is decoration and should be deleted. Recorded one per file
under `.cwf/docs/system-metaphors/`, each stating where the metaphor **breaks** so it is
not used as an argument past its boundary.

---

## task branch

The primary git branch for a task, named `<type>/<num>-<slug>` (e.g.
`hotfix/87-create-cwf-terminology-glossary`). Work is done here throughout the task.
At retrospective time, all commits on the task branch are squashed into one before
merging to main.
The one producer of the name is `CWF::TaskPath::format_branch`, from the task-num, type
and slug; the template copier prints it as `Branch:` and writes it to `**Branch**`.
**See**: [squash commit](#squash-commit), [checkpoints branch](#checkpoints-branch)

---

## task-num

**Also**: task-number
A task's dotted numeric identifier, shaped like a semver: `282`, `275.2`, `48.1.3`. Each
dot adds a level of the hierarchy, so `275.2` is the second subtask of task `275`. Digits
and dots only (ASCII), with no leading zero and no zero component: `01` and `5.0` are not
task-nums. `CWF::TaskPath::validate` is the check, on the one pattern `$TASK_NUM_RE`. This
is what skill arguments take, and what the preamble's task-num screen admits.
**See**: [task-path](#task-path), [task-id](#task-id)

---

## task-path

A task's **name**: its directory hierarchy under `implementation-guide/`. Each element is
`{task-num}-{task-type}-{task-slug}`, and a task-path is either all the elements from the
top-level task down, or just the last one:

```
1-chore-do-some-chore/1.1-bugfix-fix-some-bug-for-the-chore
1.1-bugfix-fix-some-bug-for-the-chore
```

The last element alone is enough to name a task, because it carries the task-num, and the
task-num carries the whole hierarchy. That holds because task-nums are unique and each
sits at its own level: a tree where they are not is a [broken task tree](#broken-task-tree),
which every CwF command refuses. A full task-path's earlier elements are checked against
the tree, so a chain the tree does not have is refused rather than resolved on its leaf.
In `CWF::TaskPath`'s form names, the last element is the `dir-basename` form. An element
is valid when `CWF::TaskPath::parse_dirname` accepts it: a task-num, a lower-case type, a
slug.
**Not**: a task-num. A task-num is the numeric part of an element.
**See**: [task-num](#task-num), [task-id](#task-id), [slug](#slug)

---

## task level

A directory whose entries are tasks: the task root (`implementation-guide/`, or a
configured base), or a task directory. Recognised from the directory's own name, so a
non-default base works: a name that is not [task-shaped](#task-shaped) is the root, and a
valid task-path element is a task whose number the level carries. `plan-reviews/` and
other non-task directories are not task levels. `CWF::TaskPath::check_task_level` checks
one.
**See**: [broken task tree](#broken-task-tree)

---

## task-shaped

A name that looks like a task-path element, `<digits>[.<digits>…]-<word>-<anything>`,
whether or not it is a valid one (`CWF::TaskPath::is_task_shaped`). The looser shape lets
the tree check find would-be tasks the strict rule refuses (`01-feature-x`,
`5.1-Feature-x`), and lets `delete` refuse a nested task wherever it sits.
**See**: [task level](#task-level), [task-path](#task-path)

---

## broken task tree

A task tree with a breach at some [task level](#task-level): a task-shaped entry that is a
symlink (`task-shaped-link`), a task-shaped directory that is not a valid element
(`bad-name`), a task-num that does not belong at the level (`misnumbered`), or two
siblings sharing a task-num (`duplicate`). Every enumeration checks each level it reads,
so a command that meets one stops with exit 65 and a banner, `[CWF] BROKEN TASK TREE`,
naming each entry and the fix: `git mv` it to a valid name and number, update each moved
file's `**Task**:` field, and run `cwf-manage update-phase-baseline`. Hooks, `cwf-manage
validate` and `delete`'s last re-check keep their own posture instead (they set
`$CWF::TaskPath::TRAP_BROKEN_TREE`): a hook takes its own error path, the planning-write
guard denies with `tree:broken`, and `validate` prints its integrity report first.
**See**: [task level](#task-level), [task-shaped](#task-shaped)

---

## v2.0 phase-file names

The eight-file layout of format v2.0 (`a-plan.md` … `h-retrospective.md`). **Unsupported
since `v2.0.x`**; `v1.1.307` is the last release that reads it, and there is no migration
from it. A command that names such a task stops with exit 66 and says so: keep the task as
history, read it with `v1.1.307`, or remove its directory with `git rm -r`. Lookups and
sweeps do not stop: they skip it, or list it as unsupported (`cwf-manage validate`,
`workflow-manager status`, the migrations). The refusal shares the
[broken task tree](#broken-task-tree)'s trap, `$CWF::TaskPath::TRAP_BROKEN_TREE`: under
it the refusal dies with a `CWF::TaskPath::UnsupportedLayout` object instead of exiting.
Despite its name, a caller that sets the trap must expect both objects.
`CWF::TaskPath::dir_is_v20` is the one test of whether a directory is one, and
`CWF::TaskPath::is_v20_record` the same test on a task record.
**See**: [broken task tree](#broken-task-tree), [phase set](#phase-set)

---

## task-id

Any identifier a CwF helper accepts for an existing task: a [task-num](#task-num), a
[slug](#slug), a branch (`bugfix/282-fix-x`) or its `{task-num}-{slug}` tail (the
`branch-segment` form), or a [task-path](#task-path) (full, last element, or a filesystem
path ending in one). Resolved by exact equality against the tasks on disk
(`CWF::TaskPath::resolve_any`), never parsed into parts. Where a helper takes the task
as a flag, `--task-num=` and `--task-path=` are synonyms and each takes any task-id
(`workflow-manager status` takes it positionally only); skill arguments take only a
task-num.
**Not**: the [tracker id](#tracker-id).
**See**: [task-num](#task-num), [task-path](#task-path)

---

## tracker id

The task's identifier in the configured task tracker (GitHub, GitLab, JIRA), or
`internal-<task-num>` when there is none. Recorded as `**Tracker ID**` in every wf file's
`## Task Reference`, from the template variable `{{trackerId}}`. Wf files written before
Task 282 label the same field `**Task ID**`. Not a [task-id](#task-id): no helper resolves
a task from it.
**See**: [task-id](#task-id)

---

## tool-check

The PreToolUse framework that intercepts tool calls and may deny them with guidance, so
the agent can self-correct. Named for `pretooluse-bash-tool-check`, `tool-check-rules.md`,
`tool-check-seed` and the `.cwf/tool-check/` layer tree. Since Task 241 it is a
**composition of [plugins](#plugin)** rather than a single check.

## bounded agent

A subagent whose `Bash` calls are judged against the `agent-scope` plugin's
read-only allowlist, so it may run only the commands that allowlist admits and
only as a single uncomposed command. The population is the subagents whose
`agent_type` begins `cwf-` (in any case) — CwF's ten reviewer agents today: a reviewer reads an
artefact and reports on it, and mutating the tree is outside the role. Other
subagents are not bounded until per-agent scoping lands.

"Bounded" says nothing about which tools the agent was *granted* — it is about
what its granted `Bash` may do. An agent with no `Bash` grant at all is a
different case, and for both, `Read`/`Grep` are the primary and correct path
rather than a degraded fallback. See
[Tiers 3](../conventions/subagent-tool-selection.md#tiers-35-under-a-bounded-bash).

## phase

One of the ten lettered units, a–j, of a task's [workflow](#workflow), defined in
`.cwf/docs/abstractions/wf-phase.md`. Its **phase file** is its file in the task
directory (e.g. `c-design-plan.md`). Which phases a task has is its
[phase set](#phase-set).

"Phase" is the canonical term, following the SDLC norm (ISO/IEC 12207, IEEE, ISTQB),
which calls the structural divisions of a lifecycle phases. **"Workflow step" and
"wf step" are deprecated synonyms** for a phase: do not use them in new text. A
numbered "Step N" inside a skill or a procedure is a different thing, an instruction
in a sequence, and is unaffected.

**See**: [phase set](#phase-set), [workflow](#workflow).

---

## phase set

The ordered set of lettered [phase](#phase) files a task is expected to hold —
`a-task-plan.md`, `b-requirements-plan.md`, and so on. A task's
[recorded phase set](#recorded-phase-set), when well-formed, **takes
precedence**. Otherwise it is the type's **default**: a function of task type
alone, derived from the symlinks in `.cwf/templates/<type>/` and nowhere else —
except that an unrecorded v2.1 `bugfix`/`chore`/`hotfix` directory holding no
`b-requirements-plan.md` entry at all is not expected to hold one (the Task 260
carve-out: that phase was added to those types after such tasks were created).

It is read through `phase_set` (the two version backends), never through
`get_workflow_files`, which returns a bare list and so cannot distinguish an
empty set from one that could not be derived. `phase_set` answers with
`determined` alongside the files; when `determined` is false the set is
**undeterminable** — the template directory is missing, unreadable, or holds no
phase template.

**Undeterminable is not empty**, and the distinction is load-bearing rather than
pedantic: an empty phase set reads as "this task is terminal" to
`CWF::SubtaskGate`, so conflating the two opened the closure gate on exactly the
tasks nobody could assess. Consumers report "could not assess" rather than a
confident zero; `CWF::Validate::PerlConventions` enforces the boundary.

Consumers do not call a backend directly. `CWF::TaskLayout` is the owner of the
pair *(task directory, phase set)*: `resolve` gives the set a directory expects,
`compare` says which of those files are actually there, and a stem-keyed
iterator answers where a phase sits in the order.

**See**: [layout](#layout), [recorded phase set](#recorded-phase-set),
[missing phase](#missing-phase), [off-set](#off-set), [phase stem](#phase-stem), and
`.cwf/docs/abstractions/central-template-pool.md` for the contract and its
condition space.

## layout

A [phase set](#phase-set) that has been *resolved against a particular task
directory* — the set, plus the task type it was derived from and the
[layout version](#format-version-and-layout-version) the directory is in (not its
format version: a v2.2 task's layout is v2.1's). The phase set is a function of type
alone; a layout is what you get when you ask that question about a directory.

`CWF::TaskLayout::resolve` produces one, and is the only reader of a
[recorded phase set](#recorded-phase-set): a well-formed record is the layout's
set, and anything else falls back to the type's default. The task type is the
record's **recorded type** when that is usable, and only otherwise the caller's
type or the directory name's. It is undeterminable under exactly the conditions
the phase set is, plus one of its own: no task type at all. There is
deliberately no default to `feature` — measuring a task against somebody else's
phase set is the confident wrong answer this whole cluster exists to remove.

## recorded phase set

The phases a task was given, written into its plan file's `## Task Reference`
as `- **Phase Set**: a-task-plan.md, b-requirements-plan.md, …` — at creation by
the copier (exactly the templates it copied), or for an older task by the
`.cwf/scripts/migrations/record-phase-sets` migration (the phase files the task
directory held). It is what keeps a later change to a type's templates from
changing what an existing task is expected to hold.

The record has **two parts**, both written only by code (the copier, the
migration), never by hand: the `- **Phase Set**:` line, and the **recorded
type** — the `**Task**: <num> (<type>)` header directly under the plan file's
title. The recorded type is *usable* when there is exactly one such line before
the first `##`, its number equals the directory's (compared as a string, so
`275.1` is not `275.10`) and its type is supported. An unusable header sets aside
only itself: the directory's type is used and the Phase Set line still stands.
`cwf-manage validate` reports unusable headers on a line of their own, and counts
a task missing either part on its one "no recorded phase set" line.

`CWF::TaskLayout::resolve` uses the Phase Set line only when it is
**well-formed**: non-empty; every name in the plan file's
[version vocabulary](#version-vocabulary); in that vocabulary's order, with no
duplicate; naming the plan file itself; for a supported type; and the plan
file's `**Template Version**`, mapped to its layout version
(`CWF::WorkflowFiles::layout_version_of`, so `2.2` is `2.1`), equal to the
plan file's layout version. It never reads the type's
*current* templates, so a later change to them cannot turn an existing record
malformed. A record that fails any of these is *malformed*: `resolve` warns
once, naming the task number, and uses the type's default. The migration never
overwrites a record, well-formed or not.

This is the **cheap** of two parallel methods: read on every status call, with
no git, and forgeable by anyone who edits the plan file. The **exhaustive** one
is the history check `cwf-manage validate` runs (`CWF::PhaseSetHistory`): it
compares the record, and the recorded type, with the type's
[historical set](#historical-set) at the task's
[reference commit](#reference-commit). A narrowed record, a changed type, a
changed plan-file name, a set outside its version's vocabulary, or no
identifiable type at creation is a violation; a widened record is reported
under `--verbose` only. The only way to accept a difference is a
[phase-set approval](#phase-set-approval).

**See**: [layout](#layout), [version vocabulary](#version-vocabulary),
[reference commit](#reference-commit), [historical set](#historical-set),
[phase-set approval](#phase-set-approval)

## version vocabulary

Every phase name a [layout version](#format-version-and-layout-version) has, which
a [recorded phase set](#recorded-phase-set) is checked against, and which
`CWF::TaskPath::detect_format` takes file-name evidence from. For v2.1 it is
the union, over every supported type, of the names that type's
`.cwf/templates/<type>/` directory links to the pool — a symlink whose target is
exactly `../pool/<name>` and exists. For v2.0 it is the union of the frozen v2.0
lists. It is undeterminable only when no type is.

**Residual**: a phase removed from *every* type leaves the vocabulary, and a
record still naming it then reads malformed. That is a format change, not a
template change.

## format version and layout version

A task's **format version** is the `- **Template Version**:` its phase files carry
(`2.1`, or `2.2` for tasks created since Task 302.6), read by one function,
`CWF::TaskPath::detect_format`: phase files that disagree, or none it can
recognise, are refused, never guessed. It decides which review rules apply: in
v2.2 every reviewed phase (`b-`, `c-`, `d-`, `f-`, `g-`) keeps rounds with the same
mechanics. Its **layout version** is what its file names and phase set follow,
`CWF::WorkflowFiles::layout_version_of` of the format version; v2.2 keeps v2.1's.
New tasks take the pool's format version, and a subtask's parent must be at it.
`cwf-manage validate` reports a task whose header no longer says the version it
was created at (`format-version-changed`).

**See**: [round limit](#round-limit), [migrated-rounds record](#migrated-rounds-record)

## round limit

How many review rounds a reviewed phase of a v2.2 task may run before another needs
the owner's choice: `phase_config.<stem>.max_review_rounds`, else
`phase_config.review.max_review_rounds`, else 3. An owner Re-review opens one
more. An invalid setting stops every round. v2.1 tasks stop at two `d-`/`g-`
rounds, and the rule below does not apply to them.

**At the limit, review stops and the agent closes the phase** (an [agent
close](#agent-close)) once every [finding](#finding) of the latest round has a
[flag](#flag) — unless one of these holds, in which case the phase goes to the
owner (waive or re-review), and `control` names which:

1. a record the decision reads cannot be read;
2. the latest round records no `limit`, a limit below 3, or a different one from
   the first round's;
3. the [ignored integrity-relevant files](#integrity-relevant-file) were not
   digested, or differ between the first and the latest round;
4. a reviewer of the latest round gave no verdict (`error`, `capture-absent`);
5. a `findings` lens has no readable count: no `findings: <n>`, or a `## Findings`
   list not numbered 1 to n;
6. a flag names no finding of the round, or is `raised`, or is `declined` on a
   [security finding](#security-finding), or `applied` on one in `g-`;
7. a security finding is flagged `backlog` (it is not [settled](#settled-finding));
8. an ignored integrity-relevant file changed after the round;
9. a non-ignored integrity-relevant file changed, or appeared, after the round;
10. the latest round records no HEAD commit, or a commit since that HEAD touches an
    integrity-relevant file (a commit with the working tree reverted leaves no other
    trace).

In the at-limit decision, two failures come before any owner answer is read, so
neither a waiver nor a re-review settles them. When the rounds cannot be counted
(`uncountable`), the round records need repair, and that is the owner's: a damaged
record may be tampering. When the `max_review_rounds` setting is invalid
(`limit-config`), the agent fixes it, as it does when the same setting stops a
round from opening (`round-limit-invalid`).

Conditions 8, 9 and 10's commit comparison are measured by the closure gate and
`control` only; the status walk and `cwf-manage validate` read the records,
conditions 1–7 and whether a HEAD is recorded. A round at the
limit whose every lens is `no findings` keeps the old rule: content after it needs a
fix round or a waiver.

## at the limit

A phase's counted rounds have reached the `limit` its latest round recorded (the
current [round limit](#round-limit) for a round that records none), and no owner
Re-review names that round. `CWF::TaskState::at_limit` is the one test.

## agent close

Closing a phase at the [round limit](#round-limit) on the agent's own
[flags](#flag), with no owner record and no further round: the phase's closing
checkpoint commit, when the limit decision answers `agent-close`. Nothing records
it; every reader works it out again from the round and its flags. Its fixes are
reviewed by the next reviewed phase, whose changeset carries a `note
agent-closed` line; `g-` has none after it. Neither a [mark](#mark) nor a
[review end](#review-end), and not a [code-review waiver](#code-review-waiver):
the status walk shows it as `AGENT-CLOSED`.

## finding

One numbered entry, `<n>. **<title>**`, of a reviewer report's `## Findings`
list, labelled `<lens>-<n>`. The report's `cwf-review` block states the count
(`findings: <n>`) and which are security findings (`security: <n>,…`).

## flag

The author's recorded resolution of one [finding](#finding), written by
`cwf-record-finding-resolution` into the round's `resolutions` record:

- `applied` — fixed. Below the limit the fix round reviews it; at the limit no
  round does in this phase (fixed unreviewed), and the next reviewed phase sees it.
- `backlog` — out of scope, with its `BACKLOG.md` entry.
- `declined` — weighed and not worth fixing, in any round, with a reason naming an
  objective in the report's Author Response line. Never a [security
  finding](#security-finding). How to weigh: [Weighing a
  finding](skills/plan-review.md#weighing-a-finding). `dropped`, its pre-312.3
  spelling, is still read as `declined` (a resolution value, unrelated to the
  changeset window's decline reasons).
- `raised` — **an important finding that is truly ambivalent**: one where
  the right answer is unclear, or where both choices carry a real cost. Ordinary
  doubt is not ambivalence; weigh the cost and benefit and decide. One exception:
  a finding that proposes removing or weakening a security control, or reversing
  a fix made for a security finding, or a security finding the author judges not
  real, is raised. **The author never applies one
  alone**: a security finding cannot be declined, so the choice to keep the
  control is the owner's, and raising is the only route to the owner. This is
  advisory, since no helper can tell such a finding from its text. A raised flag
  sends the phase to the owner.

This entry is the one statement of when to raise.

## settled finding

A [finding](#finding) whose [flag](#flag) closes it without the owner: `applied`
(at the limit), `declined` or `backlog` — except a [security
finding](#security-finding), which is never declined and which `backlog` does not
settle at the limit.

## important finding

A finding whose fix materially changes the outcome on its own objective. It is a
size, not a topic: a `Simple` or `Useful` finding can be important and a `Correct`
one minor. Every other finding is **minor**. A [security
finding](#security-finding) is always important. The reviewer proposes the weight
in the finding's [grade](#grade); the author judges it, and the judgement is
recorded as the first word of the Author Response line's reason: how one is weighed
before it is declined is [Weighing a
finding](skills/plan-review.md#weighing-a-finding), a convention made visible
afterwards by the decline count in the status walk and the reason in each report.
The security cases are refused; a missing judged weight is warned about.

## grade

A finding's objective and weight, proposed by the reviewer on the finding's last
line; its form is in the [reviewer shared
rules](skills/cwf-agent-shared-rules.md#standing-requirements).

## security designation

The record that a [finding](#finding) is a [security finding](#security-finding):
the reviewer's `security:` key, or the author's `--security` flag
(`security <lens> <sha12>` in `resolutions`). Raise-only: no later flag removes one.

## security finding

A finding of the `security` lens, or one with a [security
designation](#security-designation). It is never declined, `backlog` does not settle
it at the round limit (below it, it still does: an open backlog item), and in `g-`, which no reviewed phase follows, its fix is not closed by the agent.
`CWF::TaskState::is_security_finding` is the one test. An issue the author finds at
the reduce is not a finding and has no designation; it is protected by the routing in
[Author findings](skills/plan-review.md#author-findings), not by that test.

## integrity-relevant file

A file whose change after a round sends a phase at the [round limit](#round-limit)
to the owner: every path `script-hashes.json` records, in the round's end tree or
now, the in-repo target of any recorded symlink, the manifest itself, and
`.claude/settings.json` and `.claude/settings.local.json`. The ignored ones
(`settings.local.json`) are digested into each round record.

Claude Code writes `.claude/settings.local.json` whenever the owner approves a
permission, so an approval between the round and the commit sends the phase to
the owner. This fails safe.

## migrated-rounds record

`<family>-reviews/<phase>/migrated`, written by the v2.1 → v2.2 migration for a
phase that ran rounds: it names every run present at migration. Those runs count
zero towards the [round limit](#round-limit), and while every run is named the
phase has no previous v2.2 round. Its sibling `blank` marks a finished reviewed
phase that ran rounds with no record. Both grant nothing, and `cwf-manage
validate` reports one not added by its tree's migration commit.

**See**: `CWF::TaskLayout::version_vocabulary`

## reference commit

The commit a task's [recorded phase set](#recorded-phase-set) is judged
against: the **first parent** of the commit that first created the task's plan
file, found by one pass over the history of the task tree. Renames inside the
tree (same file name, or v1.0 `plan.md` → `a-plan.md`) keep the origin; a
delete then re-add of the same task number keeps the **earliest** origin, so a
delete cannot reset what a task is measured against. Nothing in the task's own
files decides it, the Baseline Commit included.

**See**: [historical set](#historical-set)

## historical set

A task type's phase set **as its templates stood at a task's
[reference commit](#reference-commit)**: `.cwf/templates/<type>/` at that
commit, else `.cig/templates/<type>/`, with the v2.1 file-order rename applied.
The type is the one the plan file's first committed path names. No templates
there means the task cannot be checked (`no-templates`, reported).

**See**: [recorded phase set](#recorded-phase-set)

## phase-set approval

The owner's acceptance of a task whose [recorded phase set](#recorded-phase-set)
differs from its [historical set](#historical-set): an entry in
`implementation-guide/phase-set-approvals.json` naming the task-path and the
record's names (and, for a type change, the type it was created as). Written by
`cwf-manage approve-phase-set <task-path>`, which a person runs in their own
terminal — never an agent. It applies **only once committed**, and only while
the record still carries exactly those names; it is read from `HEAD`, never the
working tree.

This is detection, not prevention: the control is that an approval is in a
reviewable commit, that every change to the approvals file always reaches the
changeset review, and that every applied approval is listed on every validate
run unless the owner has [baselined](#phase-baseline) it — a baselined approval
is counted in the baseline summary and listed by `--verbose-baseline`, and a
re-approval to another set or type prints again. The terminal check is friction.

**See**: [recorded phase set](#recorded-phase-set)

## phase baseline

The owner's acknowledgement of `cwf-manage validate`'s reported (non-violation)
warnings, so a plain run stops repeating them: entries in
`implementation-guide/phase-baseline.json`, each naming a kind, a subject — a
task-path, or for CONFIG and SECTION_REFS kinds a repository file — and, for
some kinds, an item. The kinds: [off-set](#off-set) files, the history check's
`no-templates` and `root-commit`, applied [phase-set
approvals](#phase-set-approval) (with the approved set and type), unrecorded
phase sets, unusable type headers, unmigrated phase files, retired and renamed CONFIG
keys, unresolved citation targets and unscanned files. Nothing else can be
baselined: not a violation, not a security or integrity line, not a line saying
a check did not run, and not a file or citation outside the repository. Written
by `cwf-manage update-phase-baseline`, which a person runs in their own terminal
— never an agent — and which makes the file match the current warnings, refusing
if any source ran only partly. It applies **only once committed**, read from
`HEAD`, and every change to it always reaches the changeset review.

A covered warning is not hidden: a plain run prints one `validate: BASELINE`
summary line counting every covered item, `--verbose-baseline` adds a listing of
each, and `--verbose` applies none and lists what would be covered. A new item
prints as before. An entry that no longer matches a warning is reported stale.
Unrelated to the **Baseline Commit** a task plan records.

## missing phase

A phase in a task's [phase set](#phase-set) whose file the directory does not
hold as a regular file — `absent` (no entry) or `not-a-regular-file` (a symlink,
a directory, a FIFO). A missing phase counts as **0%** in the task's score, as
does a present phase with no parseable `**Status**:`, so a task missing its
retrospective can no longer read 100%. The per-phase view lists it with status
`Missing`, and its file is never read. `status-aggregator-v2.1` names the zeroes
once per task on stderr:
`Warning: task <num>: phase file(s) counted as 0%: <name> (<reason>)[, …]`, with
`<reason>` one of `absent`, `not-a-regular-file` or `no parseable status`.

## off-set

A file in a task directory that is *shaped like* a workflow phase file — a
letter `a`–`j`, a hyphen, a lowercase phase phrase, `.md` — but is not in that
task's resolved [phase set](#phase-set), recorded or default. A leftover `c-design-plan.md` in a `chore`
directory is the worked example: `chore` has no `c-` phase, so the file is real,
readable, and expected by nothing.

Off-set files are **reported, never blocking**. They are not evidence of damage
— a task migrated between formats or created before a phase set changed will
carry them legitimately — so `CWF::Validate::Workflow` surfaces them and no gate
acts on them.

Anything *not* phase-shaped is silent, not off-set: sidecars, evidence
directories, review reports and censuses are simply not phase files. That
default needs no allowlist, which is what makes it work in an installing project
whose artefacts CwF has never seen.

## phase stem

A [wf](#wf) file name with its phase letter and `.md` removed —
`f-implementation-exec.md` has the stem `implementation-exec`. The stem is what
identifies a phase *across* format versions and task types, because the letters
are not stable: v2.0's `f-` is rollout and v2.1's `f-` is implementation-exec.

`CWF::WorkflowFiles::phase_stem_of` is the single inverse of
`phase_entry_name`, which is the forward derivation; they sit in the same file
so the two cannot drift apart. Lookups into a [layout](#layout) are keyed on the
stem for the same reason.

The stems a helper accepts are derived from the installed templates by
`CWF::TaskLayout::known_phase_stems` (the ten v2.1+ stems: `task-plan` …
`retrospective`); no helper keeps its own list. The value domains of the flags
that name phases:
- `--phase-stem` takes one stem, exactly (`security-review-changeset`;
  `security-review-classify` and `review-report-preserve`, where only a stem with a
  [review token](#review-token) is accepted; and both resolvers, where only a stem
  in a [phase group](#phase-group) is accepted).
- `--phase-glob` (both resolvers) takes a phase group name, a stem, a phase letter
  of the task, or a glob over the stems using `*` and `?` only; it must select one
  phase group.
- `--current-phase` (`workflow-manager control`) takes a [phase](#phase) file name
  without `.md` (`c-design-plan`).

The old names `--wf-step`, `--phase` and `--current-step` are accepted with a
warning until v2.1 (`v2.0.314` is the last release that accepts them). The old
`--phase` takes what it always took: a review token on classify and
`review-report-preserve`, a phase group or glob (read as `--phase-glob`) on the
resolvers. `workflow-manager control` names the next phase on a `Next phase:`
line.

**See**: [wf](#wf), [phase set](#phase-set), [layout](#layout), [phase group](#phase-group), [review token](#review-token)

---

## review token

The name a reviewed phase's review artefacts carry: the plan type for a plan phase
(`requirements` for `requirements-plan`), the stem itself for an exec phase
(`implementation-exec`). It appears in scratch report names
(`<reviewer>-review-output-<token>.out`), the review directories
(`plan-reviews/<token>/`, `changeset-reviews/<token>/`) and the round record.
`CWF::TaskLayout::review_token_of` and `stem_of_review_token` map between it and
the [phase stem](#phase-stem); only the phases in the round table have one.

**See**: [phase stem](#phase-stem), [phase group](#phase-group)

---

## phase group

A named set of phases that share one resolved alignment and best-practice set, and
so one output file of `alignment-resolve` and `best-practice-resolve`. There are
three: `plan` (`requirements-plan`, `design-plan`, `implementation-plan`),
`implementation-exec` and `testing-exec`. Other phases belong to none. Defined in
`CWF::TaskLayout` (`phase_group_of`) from the round table, beside the
[phase stem](#phase-stem) list. Not a review family (`plan`, `changeset`),
which names where a review's records live, and not a rollout *stage*.

**See**: [phase stem](#phase-stem), [phase](#phase)

---

## permit

One entry in an **allow**-on-match rule set — the `agent-scope` sense of a
[tool-check](#tool-check) `rule`. Same schema key (`rules`) and same loader; the
separate word exists because the two dispositions read in opposite directions. A
`bash-rules` rule *denies* what it matches, so adding one narrows what an agent
may do; an `agent-scope` permit *admits* what it matches, so adding one widens
it. "Add a rule" is therefore ambiguous across the two plugins in the one way
that matters, and **permit** is reserved for the widening sense.

The set of permits in force is the **permitted set**. It lives in a layer file,
not in code — see
[Widening](../docs/tool-check-rules.md#widening-agent-scope-is-a-hand-edit-and-that-is-deliberate).

Do not confuse this framework sense with the older comment-level use of "the tool-check"
to mean the one hook, nor with "pure policy", which names the I/O-free judgement module
(`CWF::ToolCheck`) that the hook delegates to. Framework, hook and policy module are three
things; only the first is what "tool-check" means unqualified.
**See**: [plugin](#plugin), [hook](#hook)

---

## recorded permissions

The `permissions` value on an entry in `.cwf/security/script-hashes.json`: an upper
bound on that file's mode, never an exact target. Every recorded value carries owner
bits only, which is what makes it reachable from a checkout under any umask.
**See**: [ceiling](#ceiling), [clamp](#clamp), and
[Recorded permissions are a ceiling](conventions/hash-updates.md#recorded-permissions-are-a-ceiling)
for the procedure.

## ceiling

The reading of [recorded permissions](#recorded-permissions) that `cwf-manage validate`
enforces: a file is flagged only when it carries a bit *outside* the recorded mask
(`actual & ~recorded`). Below the ceiling is allowed — reported as restrictive drift,
never blocking. The opposite reading, a floor, would demand the file be *at least* as
permissive as recorded; CwF never asserts one.
**See**: [Recorded permissions are a ceiling](conventions/hash-updates.md#recorded-permissions-are-a-ceiling).

## clamp

The repair `cwf-manage fix-security` performs: `actual & recorded`, which clears excess
bits and can never raise one. The paired expression to the [ceiling](#ceiling) test.
**See**: [Fix permission drift on sight](conventions/hash-updates.md#fix-permission-drift-on-sight).

---

## wf

**Abbrev**: wf = [workflow](#workflow)
Short form of "workflow", used in names and inline prose. The lettered files in a task
directory (`a-task-plan.md`, `d-implementation-plan.md`, …) are **phase files**; see
[phase](#phase). `wf step files` is the deprecated name for them.

---

## workflow

The [phases](#phase) a task's type includes and the outcome-dependent transitions
between them: a state machine, not a fixed a-to-j pipeline (see
`.cwf/docs/abstractions/wf-phase.md`). The word also covers a procedure *within* a phase, such as the numbered
steps a skill follows. It is not a synonym for a phase: a task has one workflow and
several phases. **See**: `.cwf/docs/workflow/workflow-overview.md`.

---

## over-cap halt

The bar a phase records when its changeset's **production** line count exceeds
the review cap, so no reviewer read the code. Written by
`cwf-record-code-review-disposition --halt` as
`## Changeset Review — Code (Halted)`, it refuses closure in every round shape
and blocks `ROUND_COMPLETE`, which keeps `review_complete` false and stops the
checkpoint advancing the next phase's [[review anchor]] over unreviewed code.

It is **provisional and human-resolved**: the phase stops until an owner picks a
route — review (discharged to `(Reviewed)` by `--clear`), waive or defer. Any
record may be re-halted; the record replaced is kept as a [[supersession]] line.
It replaced an automatic `(Deferred)` write, which had made the breach
self-perpetuating — the deferral held the anchor, the next window was therefore
wider, and it breached again.

---

## owner route

A command only the owner runs, because it records a choice only the owner makes:
for a review decision (waive or re-review a round, waive or defer an over-cap
window), `cwf-record-code-review-disposition --owner-route --waive|--re-review|--defer`;
for privacy, `cwf-privacy-accept` and its siblings. The owner runs it with `!` or
in a terminal. CwF's tool-check hook denies an agent's Bash call that passes
`--owner-route`, and no allowlist grants it.

Since Task 319 a review decision normally does not need it: the agent asks the
owner with the question `--question` prints, and `--dialog` records the tapped
answer after verifying it from the session transcript. The owner route is what is
left when that cannot be verified (exit 5). See
[Putting an owner choice](skills/security-review.md#putting-an-owner-choice).

---

## halt discharge

The review route out of an [[over-cap halt]] or a deferral:
`cwf-record-code-review-disposition --clear` rewrites the section as
`## Changeset Review — Code (Reviewed)`, so the file still says the phase was
barred. `(Reviewed)` is **not evidence of review** — the lens sections are — and
the round judges the phase exactly as it would with no record.

**That rule is load-bearing, not incidental**, and the [review window](#review-window) rests
on it: it is why `--clear` is not a route that advances the [mark](#mark). A
discharge writes no [review end](#review-end) and leaves the window where it was, precisely
because the label does not assert a review. Anything that credited `(Reviewed)` with coverage
would launder a bar into a disposition. The status walk
prints it as `DISCHARGED`; that is a display label for this record and unrelated
to the retired discharge predicate. A waiver is never discharged.

---

## supersession

What happens to a code-review disposition record when a fresh halt is written
over it. The replaced record's route is kept as a `superseded waived` or
`superseded deferred` line inside the new record's block, and every such line is
carried forward by every later rewrite. A replaced record that did not verify is
kept as `superseded <kind> unverified`, and every line it carried is tagged
`unverified` too. The status walk and the retrospective report them.

---

## code-review waiver

The recorded decision that a changeset's code **will not** be reviewed, and that
this is accepted. Written as `## Changeset Review — Code (Waived)` with a
mandatory reason and the measured window.

It **advances the [mark](#mark)**: an accepted risk is taken once, on a named window, rather
than re-charged to every later phase. A terminal review round advances it too. What is
particular to the waiver is that it records review did **not** happen, which is why the
waiver rate has to stay honest. It
is never removed **silently** — a later review leaves it in place, and a halt
written over it keeps it as a `superseded waived` line, because a waiver must
survive or the rate of waivers stops being honest — and it is surfaced again at
the retrospective. It is a **self-certification**: nothing authenticates it (see
`.cwf/docs/sandboxing.md` § "The code-review waiver").

An owner's waiver of a phase's latest round also covers every earlier round of the
phase that has no `round` record (Task 322), findings included, and nothing after the
round it names. It settles only a missing record: one that is present but does not
verify, or that git still holds since the task's baseline, stays an integrity refusal.

An [agent close](#agent-close) is not a waiver: it records nothing, and its fixes
are reviewed by the next reviewed phase.

---

## waived

A `workflow.closure.refuse-on-states` token. A project that configures it refuses
to close any phase carrying a code-review waiver.

It is not a lens state — `## Changeset Review — Code (Waived)` is not a heading
ending in " Review", so the generic lens loop never sees it — which is why it
carries its own clause in `closure_refusal` as well as its vocabulary entry. A
token in the vocabulary with no clause accepts the setting and then never fires,
which is a fail-open on a security gate's configuration.

`halted` is deliberately **not** a token: a halt is a transient bar an operator
resolves, not a disposition a project sets policy about, and it refuses closure
unconditionally. Nor is `reviewed`: a discharged bar matches neither `waived` nor
`deferred`.

---

## disposition-unverified

The closure refusal class for a code-review disposition record that does not
verify: edited after it was written, or not written for this file — the two
cannot be told apart. It is refused before the record's kind is read, with a
failure class naming why (`<no identity>`, `<no digest>`, `<malformed>`,
`<digest mismatch>`, `<duplicated>`). The remedy is a fresh halt over it (see
[[supersession]]); a duplicated section is removed by hand first. An off-record
evidence marker does not clear it.

---

## review window

The interval of **content-states** a single review covers: `[mark, end)`. A window has two
endpoints, and both are recorded: a review whose end were unrecorded could not be credited, so
the next review would re-measure from the same place and charge the same code again.

The start is the [mark](#mark); the end is a [review end](#review-end). Both are content-states,
not commits: the end names a *tree*, because a review happens against a worktree that is usually
dirty and a commit cannot name one.

The term is older than this definition and appears in helper text with the anchor-based meaning.
What the definition supersedes is the informal use of "[review anchor](#review-anchor)" to mean
the window itself; the anchor is a **fallback start**.

---

## mark

The content-state up to which a task's content is **dispositioned**: everything behind it carries
a recorded [disposition coverage](#disposition-coverage) decision. Every [review
window](#review-window) begins here, which is what makes the coverage invariant hold by
construction rather than by verification — a window cannot start anywhere else, so no gap can
open between one window's end and the next one's start.

The mark advances by a **terminal review round** and by a **waiver**, and by nothing else. A
third route, a **manual attestation**, is not built (deferred). A cleared halt, an unresolved
halt and a deferral all write nothing and leave it where it was, and so does an [agent
close](#agent-close): its fixes lie past the round's end. When step 0 finds no usable
mark, the window starts at the [review anchor](#review-anchor).

**Not to be confused with the `-marker` family**, which it neighbours in both name and concept.
A [run marker](#run-marker), a [writer marker](#writer-marker) and an [off-record evidence
marker](#off-record-evidence-marker) are all *records that something happened*, written into a
file; `cwf-mark-off-record-evidence` uses "mark" as the **verb** for writing one. A mark is
none of those: it is a **position in content**, carries no file of its own, and is read from
the last recorded disposition. The neighbouring concept is the closer trap — a manual
attestation, were it built, would advance the mark and be itself a self-certification, which
is the off-record marker's own neighbourhood.

---

## review end

The tree object naming the content-state a disposition covered **up to**, together with its
**kind** — `reviewed` (a terminal review round) or `waived`. A third kind, `manual` (an
attestation), is not built (deferred). The second endpoint of a [review window](#review-window).
An [agent close](#agent-close) is not a review end.

It is produced by **one** helper. `security-review-changeset` builds it, on every run and
not only on a breach, and every other helper **transcribes** it with corroboration against the
changeset artefact. Building a tree anywhere else is a stated non-goal: a tree built at
disposition-writing time names a content-state no reviewer saw.

The tree is the window start's tree **overlaid with non-excluded changes only** — excluded
content is carried through unchanged rather than absorbed, so a path the changeset rules exclude
today can still enter a later window.

---

## disposition coverage

The invariant the review machinery maintains: **every line between a task's baseline and its
[mark](#mark) carries a recorded disposition** — reviewed or waived — taken on an
explicitly-invoked route.

Named *disposition* coverage and not *review* coverage deliberately. It does **not** say
everything was reviewed; it says nothing passed unrecorded. Calling it review coverage would
name the very conflation the design exists to end, in which a waiver over reviewed code and a
review are counted as the same thing.

It holds **by construction**: a window can only start at the mark, so every recorded end
certifies its own whole prefix. Contiguity is therefore a **tamper-detector** — a gap means a
record was edited or forged — rather than a functional gate.

---
