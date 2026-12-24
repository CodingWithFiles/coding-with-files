# Owner verified tap gate - Design
**Task**: 339 (feature)

## Task Reference
- **Tracker ID**: internal-339
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/339-owner-verified-tap-gate
- **Template Version**: 2.2

## Goal
Decide how the owner's tap runs the command shown, and what refuses a bad question.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `TrustFiles.pm` (the guard on owner-only commands): changes — the waiver's deny stays and its message names the question
  first. One rule is added, for the program that acts on the answer (D5).
- `Seal.pm` (the waiver's record) and `cwf-seal`: change — one line in the message of a tapped waiver (D4). What a waiver
  does stays.
- The hooks and their registration: `posttooluse-owner-question-stop` stays as it is, a control that stops the session when
  in doubt. `pretooluse-bash-tool-check` gains a plugin, and one hook is new (D1). `cwf-claude-settings-merge` changes in
  two places (D5).
- The owner-choice procedure in `security-review.md`: changes — it becomes the one text that describes the question (D6).
- Not named by a-, and reused as they are: `CWF::IO::capture_cmd` and `is_answered`,
  `CWF::Common::$INVISIBLE_OR_UNASSIGNED` and `$LINE_BREAKING`, and `CWF::Seal::waive_line`, whose line without the `! ` is the command shown.

### D1: A check before the question, and a run after the answer
- **Decision**: a plugin of the existing tool-check hook refuses a bad question before it is asked. One new hook runs the
  command after the answer. Both call the same check, which lives in the plugin.
- **Rationale**: only a check before the question can spare the owner a wall of text, and only there can an answer the agent
  filled in be told apart. After the answer, the harness reports both kinds alike.
- The tool-check hook already reads the payload, picks plugins by tool and prints the refusal. As with `TrustFiles`, the
  plugin is always on, no settings switch it off, no repeat gets past it, and an error inside it refuses.
- The hook is registered for `Bash` alone today. The plugin's `SCOPE` and the hook's matcher line widen it to
  `AskUserQuestion|Bash`, and the settings merge writes that.
- **Trade-offs**: Correct over Efficient: two places, where a- said one hook. The module loads on every Bash call, so it
  stays small. The hook's name says "bash" and will cover one more tool; renaming it is not worth the change.
- **Not chosen**: a program of its own for the check, which would need its own registration, payload handling and hash
  record. Adding the run to `posttooluse-owner-question-stop`, which would mix running a command into a control whose only
  job is to stop.

### D2: The form of the question
- **Decision**: a question is a *tap question* when any text in the call has a line that starts with `Command:`, or names
  `cwf-seal waive` with any white space between the two words. It must then be:
  - the only question in the call, with one answer allowed and exactly the choices `Yes` and `No`;
  - made of known fields only: the question, its header, the one-answer setting, and each choice's label and description.
    Any other field refuses it, a choice's preview included;
  - ended by its one `Command: ` line, with `cwf-seal waive` nowhere else;
  - at most 700 characters in all its text;
  - free of any character `$LINE_BREAKING` matches, other than the ordinary line break, or `$INVISIBLE_OR_UNASSIGNED` does.
- **Rationale**: the command is always the last thing the owner reads before the choices, and what they see is all that was
  checked. The probe's question was about 330 characters and the waiver's command is about 105, so 700 leaves room.
- **Trade-offs**: Simple over Useful: the form is rigid, and an ordinary question that names the waiver command must be
  reworded. The agent is told which rule failed. A near-miss, such as a `Command:` in bold, is refused before the owner sees
  it, not silently ignored after a tap.
- The question may name any file, so it can say which ones go unreviewed.

### D3: The list is one pattern, matched whole
- **Decision**: the command must match, from first character to last,
  `.cwf/scripts/command-helpers/cwf-seal waive <num> <letter> --end=<40 hex>` with single spaces
  and ASCII digits. It is split on the spaces
  and run as a list, with no shell. A test feeds `waive_line`'s output to the check, so the two stay in step, and shows that
  the `start` form is refused.
- It runs from the root of the checkout the hook belongs to, never the session's current directory. In another worktree
  `HEAD` differs from `--end`, so the waiver refuses and the owner types it.
- It has no input and 4 seconds, within the hook's 5. The seal checks take under 1. A signing key that waits for a
  passphrase or a touch is stopped at that limit, before the seal is written.
- **Trade-offs**: Correct over Useful: with such a key a tap does not work, and the owner types the command.

### D4: The mark is a plain line, set through the environment
- **Decision**: the hook sets `CWF_OWNER_TAP=1` for the command. `cwf-seal` reads it once, in its `waive` branch for a
  range, and passes it on as an option. The waiver's message then has one more line, `Given by the owner's tap on a
  question.`
- **Rationale**: the command that runs stays exactly the one shown, with no added option. A new `CwF-` trailer would make
  every older CwF reject the seal; a plain line is ignored by every reader.
- **Trade-offs**: Simple over Correct: the variable only labels. It grants nothing, and setting it by hand gives a wrong
  label and no more.

### D5: The agent is denied the program that acts on the answer
- **Decision**: `TrustFiles` denies a Bash call naming `posttooluse-owner-tap`, as a whole word, so its test file stays
  usable. The hook joins the settings merge's `%NO_AGENT_GRANT` list, and the merge reads that list for hooks too, so it is
  registered but gets no permission entry.
- The rule is added to the list of `TrustFiles` rules in `security-review.md` and in the module's header.
- `tool-check-rules.md` says that the hook watches `Bash` alone and lists the plugins. It changes to cover the question
  tool, and gains a short row for each always-on plugin, `TrustFiles` included, with a link for the detail.
- **Trade-offs**: Correct over Efficient: work on that file must name its directory instead.

### D6: One text holds the procedure
- **Decision**: `security-review.md` § "Putting an owner choice" describes the question: when, its form, an example, and the
  typed line as the fallback. Every other text that says "relay the line and stop" or "from their own terminal" about the
  waiver of a range is cut to a link to it.
- It also says: after a Yes with no result text, run `workflow-manager control` and claim nothing. That covers a hook that
  was killed or is not registered.
- § "Seal signing" says that a tap skips the check of `cwf-seal` and its libraries, and so gives less than the typed route.

## System Design
### Component Overview
- **`CWF::ToolCheck::Plugin::OwnerTap`** (new): the form (D2) and the list (D3). It reads no file and runs nothing. As a
  plugin it refuses any question that arrives with an answer filled in, tap question or not, and a tap question that fails
  the form or the list.
- **`posttooluse-owner-tap`** (new hook): checks form and list again, reads the answer, runs the command, and reports. If it
  fails itself, a fixed text that needs no module says that the command may or may not have run, to claim neither, and that
  `workflow-manager control` says where things stand. A test forces a failure after the run.

### Data Flow
1. A refusal prints the waiver's line, as today
2. The agent asks a tap question with that command. The plugin lets it through, or refuses with the rule that failed
3. The owner taps. `posttooluse-owner-tap` acts on the answer:

| The answer | What runs | What the agent is told |
|---|---|---|
| `Yes` and nothing else | the command | its exit code and output. If it failed or ran out of time: also the typed line as the fallback, and that `workflow-manager control` says where things stand |
| `Yes`, but with a note, with anything not recognised, or a check fails | nothing | that nothing ran, and why |
| `No`, or typed words | nothing | nothing more: the harness passes on the answer |
| none, or a timeout | nothing | `posttooluse-owner-question-stop` stops the session, as today |

### Build order
The plugin comes first and is tried in a live session before the rest is written. Unlike the probe that was refused, it
blocks only bad questions. The trial needs the plugin in the hook's list, the matcher line, and the settings merge; the
hook's `--check` confirms the registration, and a new session loads it if this one does not. If that trial is refused or fails, it goes to the owner.

## Interface Design
- **Before the question**: `tool_input.questions` is checked, and `tool_input.answers` refuses the call when it holds anything.
- **After the answer**: a run needs `tool_response` to hold only `questions`, `answers` and `annotations`; `is_answered`; one
  answer, whose key is the question's own text; and empty `annotations`, which is where a note arrives.
- **Hook output**: before, the tool-check hook's refusal, or nothing. After, `additionalContext`, or nothing. A reason is a
  fixed text and never quotes the question. The command's output includes its errors. Over 4,000 characters, the end is
  kept, where the seal is named, and the cut is marked.
- **`check(\@questions)`** returns one of: not a tap question; a tap question and its command as a list; a tap question and
  the reason it fails.

## Constraints
**The points b- left to confirm:**
- *A question can be refused before the owner sees it*, and *an answer the agent supplies can be refused*: Claude Code's hook
  reference says a hook before the tool runs matches the question tool, `deny` prevents the call and its reason goes to the
  agent, and a filled-in answer sits in `answers`. Not run: the permission check refused the probe, because it would have
  blocked every question to the owner. The build order tries both first, and g- tests them again. If either fails, the tap
  does not ship and the owner is asked.
- *Typed words can be told from a tap*: they arrive as the answer's text, so anything but `Yes` runs nothing. A typed `Yes`
  counts as Yes, as b- allows. That a note arrives in `annotations` is from the probe's payload, where it was empty; g-
  tests a Yes with a note.
- *Signing*: the time limit bounds it (D3). g- tests a signer that hangs: no seal is written, and the message names the
  typed line.

**What stays open:**
- The harness lets a call through when a hook is killed or not registered. A filled-in answer could then reach the second
  hook, which cannot tell. The check does little work, so this needs a fault, or an agent that changes the settings.
- A script file that starts the program is not seen by the name rule. That limit is the waiver's today.

New and changed hooks may need a new session to load. Core Perl modules only.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Validation
- [x] Design review completed
- [x] The run after an answer works (live probe, 2026-12-24)
- [x] The refusal before a question works (first build step, then g-)

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed: one check, used before the question and after the answer.

## Lessons Learned
Refuse a bad question before it is asked, so that the step after the answer has little left to decide.
