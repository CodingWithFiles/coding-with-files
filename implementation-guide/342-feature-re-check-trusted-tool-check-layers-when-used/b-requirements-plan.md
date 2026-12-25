# Re-check trusted tool-check layers when used - Requirements
**Task**: 342 (feature)

## Task Reference
- **Tracker ID**: internal-342
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/342-re-check-trusted-tool-check-layers-when-used
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Re-check trusted tool-check layers when used.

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
Correct over Simple to use, by about 3×: an exposed file is refused even when nobody has
touched it, so some users must repair a file that was harmless. On a system whose default
umask is `0002`, a hand-made layer file is group-writable and is refused until repaired.

Useful over Correct, by about 3×: a file that others can only read is still used. Reading it
does not let anyone change it, and refusing it would break ordinary hand-made files.

Owner's strikes: none

Decision (owner, author's account): a damaged layer denies as an exposed one does, even when the other layer is sound (2026-12-25) — context for reviewers; does not settle a security or privacy finding.
Decision (owner, author's account): the folders that hold a layer are not checked; the limit is documented (2026-12-25) — context for reviewers; does not settle a security or privacy finding.

Author finding 1 (round 2a3c4c8fa12e-1798199043): security: yes; important; the checked-in layer has no size limit either, so a cloned repository can stop the hook with a large file (measured: about 1 MB a second for the slowest content tried, so some 5 MB, against a five-second limit); resolved by FR8, which the owner chose to keep (2026-12-25, author's account).

Decision (owner, author's account): slow patterns are fixed in this task, as part of FR8 (2026-12-25) — context for reviewers; does not settle a security or privacy finding.

Terms used below:
- **trusted layer**: the user-global or project-local settings file of a tool-check plugin.
- **exposed**: a regular file not owned by the user the hook runs as, or writable by its group
  or by others. This is the test CwF already applies to `~/.cwf/settings.json`. The stricter
  `owned_and_private` is not it: that one also refuses `0644`.
- **damaged**: anything at the layer's path that cannot be read as a JSON object, or is over
  the size limit. A symlink is damaged.
- **unusable**: exposed or damaged. A file that is both counts as exposed, even when it cannot
  be opened.
- **sound**: there, and not unusable.
- **bounded call**: a Bash call that `agent-scope` judges, made by a `cwf-*` subagent.

## Functional Requirements
### Core Features
- **FR1** (security; named by the owner): Nothing in an exposed trusted layer has any effect,
  in any plugin that reads layers: none of its code runs, and none of its rules, disables or
  switches apply. The file is judged each time it is used, before any of its contents are
  read, and the file judged is the same open file whose contents are then read. A file that
  cannot be opened is judged by its name, since nothing is read from it.
  - *Dropped — purpose*: everything; another account's rule runs as the user. *Task*: its
    reason to exist.
- **FR2** (security; named by the owner): While either trusted layer of `agent-scope` is
  unusable, every bounded call is denied, whatever the other layer holds. The one exception
  is a sound project-local layer that sets `off` or `observe`: it wins, as it does today.
  - "Whatever the other layer holds", because the lost file may have switched a permit off, or
    switched the plugin on over a user-global `off`. Falling back to the other layer would
    undo either.
  - *Dropped — purpose*: the check removes the protection it guards, which is why Task 256
    reversed it; and a damaged file goes on doing the same with no sign. *Task*: the larger
    half.
- **FR3**: `agent-scope` never denies the main agent's Bash calls, or those of subagents that
  are not CwF's, whatever state its layers are in. `bash-rules` ignores an unusable layer and
  applies the rest.
  - *Dropped — purpose*: a wrong mode locks the user out of the tool that repairs it. *Task*:
    no new code; one test.
- **FR4**: A denial under FR2 names the layer and says whether it is exposed or damaged. For an
  exposed layer it says that the file could have been changed by someone else, and to read its
  contents before restoring its owner and mode. The `--check` report says the same for every
  plugin, and exits non-zero.
  - *Dropped — purpose*: reviews stop working and nobody can tell why; or the user restores
    the mode and so trusts a planted rule. *Task*: one message and one report line.
- **FR5**: merged into FR2 after the first review round; the number is not reused.
- **FR6** (security): No CwF command turns an exposed layer into a trusted one while keeping
  its contents, and none reports or judges a layer by a different test from the hook's, the
  size limit included.
  - `tool-check-seed on`, `off` and `seed` each rewrite the project-local `bash` layer as a
    private file and keep its rules; `seed` does so when the file holds `active: false`. Each
    refuses an unusable layer instead, before it writes anything, the checked-in layer
    included.
  - The "effective active" state those commands print ignores an unusable layer, as the hook
    does.
  - `tool-check-seed seed-agent-scope` reports a sound existing layer as already armed, and
    refuses an unusable one with the status the install already carries on from. Today it
    refuses a sound `0644` one, and calls a file that is not JSON armed.
  - The install's closing line is true for every host it covers. Today it says that bounded
    subagents are unbounded, which FR2 makes false when the layer is unusable.
  - *Dropped — purpose*: a planted rule becomes trusted the next time the user flips the
    switch, or the user is told a state that is not in force. *Task*: one shared judgement in
    one helper.
- **FR8** (security): No layer file, the checked-in one included, can stop the hook from
  answering by taking too long, whether through its size or through slow patterns, and
  whatever it holds. The hook answers well within the five seconds after which it is stopped
  and the call allowed.
  - A plugin that runs out of time ends there, and every other plugin still gives its verdict.
  - A layer within the size limit never uses up the time of the plugin that loads it.
  - The hook reads no layer for a plugin whose rules are fixed in code.
  - A checked-in layer's rules never use up the time of the user's own.
  - Measured on the current hook: two slow patterns in a checked-in file of about 200 bytes
    held it until it was killed. The alarm fires inside the first match, is taken for "no
    match", and the second runs with no alarm. One pattern of 1.3 KB that is slow to compile
    did the same alone, because Perl does not let the alarm interrupt it.
  - *Dropped — purpose*: a cloned repository, or a damaged file, switches every check off at
    once, FR2's denial among them. *Task*: one limit where layers are read, and one change to
    how a plugin is run.
- **FR7**: `tool-check-rules.md` says when a layer is unusable, what then happens in each
  plugin, how to repair it, and what is not covered, which is at least:
  - someone who can write to the folder that holds the file. They can delete it, or rename
    another of the user's files into its place, such as the checked-in `settings.json` beside
    it, whose `perl` rules would then run;
  - write access granted by an access-control list that the file's mode does not show, as on
    macOS.
  - *Dropped — purpose*: the user takes the check for more than it is. *Task*: a few lines of
    prose.

### User Stories
- **As a** CwF user on a shared machine **I want** a settings file that others could have
  changed to be ignored and reported **so that** their code never runs as me.

## Non-Functional Requirements
None of this task's own beyond FR8. The hook's two-second budget covers loading rules and
matching them. Reading the layer files falls outside it, which is why FR8 bounds the files.

## Constraints
- Perl core modules only, on Linux and macOS.
- The hook itself stays fail-open: a fault in it allows the call.
- A deny reason reaches the model's context, so it holds fixed text and layer names only,
  never content from the file.
- The checked-in layer keeps its present treatment, FR8's limit aside. It travels with the
  repository, its code is never run, and it can only narrow `agent-scope`. One over the limit
  is treated as one that cannot be read is today: it narrows nothing.
- FR2 reverses two recorded decisions, and the tests that hold them change with it: Task 253's,
  that dropping a damaged layer is enough, and Task 256's, that no check is made at the read.

**Not in scope**, each with its reason:
- The folders that hold the file, by the owner's decision above. In a checkout that others
  can write to throughout, they can replace the hook itself, so a folder check would add
  little; and it would refuse layers wherever git makes group-writable folders. The gap left
  is a checkout where only the tool-check folders are writable by others.
- Changes made as the user, or by root. Either can already run code as the user.
- A warning at the time of the call when `bash-rules` ignores a layer. It gives guidance, not
  protection, and its other layer failures are reported by `--check` alone.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Acceptance Criteria
All but AC6 and AC7 run the real hook on files in a temporary home and repository. "Exposed"
means group-writable, and writable by others; modes `0020` and `0002` give a file that is also
unreadable. Where the test cannot give a file another owner, the ownership half is tested on
the judgement alone.
- [ ] AC1 (FR1): for each plugin that reads layers and each trusted layer:
      - a `perl` rule that leaves a mark when compiled leaves none when the file is exposed,
        and leaves one at `0600` and at `0644`;
      - an exposed `bash` layer that holds a `regex` rule, a disable of the other layer's rule
        and `active: false` changes nothing: its rule does not deny, the other one still does;
      - an exposed file far over the size limit is not read.
- [ ] AC2 (FR2): a bounded call that a sound layer's rules permit is denied when:
      - the user-global layer is exposed, unreadable, a symlink, not a JSON object, or over
        the size limit, alone and with a sound project-local layer beside it;
      - the project-local layer is any of those, beside a sound user-global layer, including
        one that sets `off`;
      - either layer is exposed and also not JSON, or exposed and also unreadable;
      - the exposed layer itself sets `off`.
      It is not denied when a sound project-local layer sets `off` or `observe`, or when there
      are no layer files.
- [ ] AC3 (FR3): in every state of AC2, the main agent's call and a `general-purpose`
      subagent's call are not denied.
- [ ] AC4 (FR4): the denials of AC2 name the layer and its state, and for an exposed one,
      damaged as well or not, say to read the file first; `--check` does so for both plugins
      and exits non-zero. A denial quotes nothing from the file.
- [ ] AC6 (FR6): with a project-local layer that is exposed, and with one that is over the size
      limit, `tool-check-seed on`, `off`, and `seed`
      (the layer holding `active: false`) exit non-zero and leave both project layers byte for
      byte the same with the same mode. The state they print ignores an unusable user-global
      layer. `seed-agent-scope` reports a sound `0644` layer as already armed, and refuses an
      exposed one and one that is not JSON; the install carries on, and its closing line does
      not say that subagents are unbounded.
- [ ] AC7 (FR7): the document says what FR7 asks. No comment, test or report line still says
      that no check is made at the read, that an unusable layer only narrows the allowlist or
      makes the plugin abstain, that `on` or `off` repairs an unusable layer, that `--check`
      exits 0 whenever every layer parses, that a host the seeder refused is always unarmed,
      or that an existing layer must be private to count as armed.
- [ ] AC8 (FR8), on the real hook:
      - with all three layers of both plugins at the size limit, once filled with the
        slowest-parsing content found and once with valid rules, it answers in under 2.5
        seconds; the main agent's call is not denied, and with the valid rules a permitted
        bounded call is allowed;
      - with a checked-in layer far over the limit, for each plugin and for an always-on one, a
        bounded call that a sound user-global layer does not permit is still denied;
      - with a checked-in `bash` layer of 20 slow patterns, and with one of a single pattern
        that is slow to compile, it answers in under 2.5 seconds; that bounded call is still
        denied, and so are a call that an always-on plugin refuses and one that the user's own
        project-local `bash` rule matches;
      - with two `perl` rules in a trusted layer that each sleep while compiling, and with one
        that runs a long `sleep` as a program, it answers and its output closes in under 2.5
        seconds;
      - a `bash` rule whose guidance nearly fills a layer still denies.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All requirements are met. Three rounds; the owner decided on damaged layers, the folder and FR8.

## Lessons Learned
A limit on size alone would not have bounded the time: a small file can hold a slow pattern.
