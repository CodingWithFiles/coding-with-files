# Verify owner review decisions from transcript - Design
**Task**: 319 (feature)

## Task Reference
- **Tracker ID**: internal-319
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/319-verify-owner-review-decisions-from-transcript
- **Template Version**: 2.2
- **Review Anchor**: ae7747f5f3903784fe07e2720edd521d259bb47a
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment,privacy

## Goal
Define architecture and design decisions for Verify owner review decisions from transcript.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Design Evidence
Measured in this phase, on this session's transcript (4.7 MB, replicated 21× to 99 MB):
- **Decoding every line misses NFR1 by about 10×.** JSON::PP decodes about 3.5 MB/s, so
  100 MB takes about 28 s. Blanking long string values first gives 12 s, still 4× over.
- **A byte scan is nearly free.** A line read with an `index` test for `"AskUserQuestion"`
  covers 99 MB in 0.03 s and finds 14 candidate lines per copy.
- **Parents precede children.** The file is append-only, so every ancestor of a record
  sits earlier in the file. Only the records from the earliest bound ask onward need
  decoding, and a bound ask names the current round, so that tail is short.
- **The leaf is the verifier's own call.** While a Bash call runs, the last record that
  carries a `uuid` is the assistant record holding that call's `tool_use`. Most records
  after it (titles, modes, request metadata) carry no `uuid`. The exception, found by
  the robustness review across this project's transcripts: a PreToolUse hook that emits
  output writes an `attachment` record with its own `uuid`, a `parentUuid` naming the
  call's record, and the call id nested at `attachment.toolUseID` (no top-level
  `toolUseID`; harness 2.1.273–2.1.332), before the command runs. D4 step 5 skips those.
- **The owner's `!` command is recorded only after it runs.** It is stored as a user
  record beginning `<bash-input>`, which a model cannot write. But an owner-run probe
  showed that while the command runs, the last records are `system` records, with no
  `bash-input` record yet. So a running command cannot prove the owner typed it (D7).
- **A declined question fires no PostToolUse** (`posttooluse-owner-question-stop`'s
  header), so a decline leaves no answer record. It is refused like a timeout (FR6).

## Key Decisions
### Existing code (from a-)
- `cwf-record-code-review-disposition`: **changes**. It gains a `--question` mode, a
  `--dialog` route and a required `--owner-route` flag on the owner forms (D3, D7). It
  writes the path line (D5). `--halt` and `--clear` stay as they are. Trades Simple
  (two modes on an existing CLI) for Useful; a separate CLI would duplicate its
  confinement, round lookup and write logic.
- `cwf-requirements-plan`, `cwf-design-plan`, `cwf-implementation-plan`,
  `cwf-implementation-exec`, `cwf-testing-exec` SKILLs: **change**. Each names the owner
  route in its round-limit text; each now points at the one procedure (D10) instead.
- `plan-review.md`, `checkpoint-commit.md`: **change**. The owner-choice lines point at
  the procedure (D10).
- `security-review.md`: **changes**. It holds the procedure (D10) and the new residuals in
  "What the record's binding detects" and "Privacy: what the controls cover, and what they
  do not" (D6, D7).
- `cwf-record-finding-resolution`: **stays**. Flags are not owner decisions (b- Scope).
- `cwf-claude-settings-merge`: **changes**. It seeds the transcript denies (D6) and grants
  `--dialog` and `--question` beside `--halt` (D8).

Found in this phase, not named in a-:
- `CWF::TaskState` (`_disposition_state`, `_disposition_render`): **changes**. It reads
  and writes the path line inside the sealed block (D5).
- `CWF::Privacy::acceptance_ledger_trusted`: **changes** into a check that takes its deny
  list, so the ledger and the transcript share one check (D6). The ledger's own behaviour
  stays.
- `CWF::ToolCheck::Plugin::TrustFiles`: **changes**. Three more rules: a Bash call naming
  a transcript path, one passing `--owner-route`, and one naming the staged owner-route
  script (D6, D7, D10). This is a security control being widened, not weakened.
- `posttooluse-owner-question-stop`: **changes**. Its `verdict` calls the shared
  "answered" rule in `CWF::IO` (D12), inside its existing fail-closed `eval`.
- `cwf-apply-artefacts`: **changes**. Its `_shellquote` moves to a shared module, so the
  recorder (D10) uses it rather than writing a second copy.
- `CWF::ActiveHours`: **changes, slightly**. Its `_is_str` moves to `CWF::IO` (beside
  `is_json_bool`) and its UUID pattern to `CWF::Common`, so `CWF::OwnerDialog` shares them
  rather than copying them. Its locator and reader are not reused (D11).
- `glossary.md`: **changes**. The owner route entry names `--owner-route`. The "launch
  ledger" entry, which says transcript parsing is rejected "for anything that gates",
  gains a second carve-out for this verification, naming the owner's request (D1) and
  why it is safe: the fail-closed shape check (D4 step 8) and the D6 protection. The
  "active hours" entry's See-line follows.

### D1 — The transcript is the source, not the hook payload
- **Decision**: verify from the session transcript. `posttooluse-owner-question-stop`
  keeps its job (stop on a timeout).
- **Rationale**: the owner asked for the transcript. The harness writes it, so CwF
  creates no new state file that would need its own protection. Rewinds are visible in
  it (the parent chain); a hook-written ledger would keep a rewound answer.
- **Trade-offs**: costs Simple and Efficient: an undocumented format and an 80 MB-class
  file, against a hook payload that is small and per call. Useful and Correct (rewind)
  win, by roughly 10×.

### D2 — Verification runs once, in the recorder, through one module
- **Decision**: a new module `CWF::OwnerDialog` renders the question and verifies the
  answer. The recorder calls it on `--dialog`. Closure does not re-read the transcript
  (FR5, owner decision b- round 3).
- **Rationale**: one place builds the question and checks it, so the two cannot drift.
  The recorder already owns confinement, round lookup and the write.
- **Trade-offs**: a library and a CLI mode, against one helper; Simple, small.

### D3 — The question is CwF's, and the answer picks the route
- **Decision**: `--question` prints the AskUserQuestion input as JSON on stdout, built
  from the same arguments the record needs (`--file` and `--round`, or `--file`,
  `--window` and `--from-changeset`; `--reason` when given). The question text names the
  task, the phase and the run key, or the window's start and end trees; it quotes the
  reason when one is given (FR9). The options are fixed: `Waive round` / `Re-review` for a
  round; `Waive` / `Defer` for an over-cap window. `--dialog` takes the same arguments and
  **no route flag**: the route comes from the owner's answer. `--question` and `--dialog`
  each refuse, as a usage error, any of `--halt`, `--waive`, `--re-review`, `--defer`,
  `--clear` or `--owner-route`, and each other. A test covers each combination, because
  the prompt-free grant (D8) matches on how the command starts.
- **Rationale**: the model neither words the question nor chooses the route; it relays
  JSON. FR2(c) holds by construction: the label is the route.
- **Trade-offs**: none against the standing requirements; it is also less for the model
  to get wrong.

### D4 — How the answer is found (security-relevant, so stated in full)
1. **Locate (FR8).** Home from the password database (`$CWF::ReportPreserve::HOME_OF`,
   the existing seam). `HOME` must resolve to that home, and `CLAUDE_CONFIG_DIR`, if set,
   to `<home>/.claude`; otherwise refuse. The harness expands the seeded deny's `~` from
   its own environment, so this is what makes D6's coverage hold. The session id must
   match the shared UUID pattern (`CWF::Common`). The file is
   `<home>/.claude/projects/*/<session-id>.jsonl`. Exactly one match, else refuse. This
   needs no project-key derivation, so it holds for worktrees. `<home>/.claude`,
   `<home>/.claude/projects` and the matched project directory must each resolve to
   their written paths (no symlink on the way). Otherwise refuse, so a symlinked
   directory cannot move the transcript outside D6's protection. An owner whose
   `~/.claude` is legitimately a symlink uses the owner route.
2. **Open (FR8).** Through `CWF::IO::each_line`, whose `_open_ro` already refuses a
   symlink, a FIFO and anything that is not a regular file. The one added check, on the
   stat `each_line` returns for the opened handle: owned by the user.
3. **Scan.** Every line gets an `index` test for `"AskUserQuestion"`. Each hit is decoded.
   It is a bound ask when it is a main-chain (`isSidechain` false) assistant record whose
   one `tool_use` block, named `AskUserQuestion`, has an input that equals the rendered
   question exactly (question, header, options' labels and descriptions, `multiSelect`)
   and has no `answers`. A call with two questions, or a changed description, is not a
   bound ask.
4. **Tail.** From the first bound ask on, every line is decoded and its `uuid`,
   `parentUuid`, type and the fields below are kept. The result for an ask is the user
   record whose `tool_result` block names that ask's `tool_use` id.
5. **Leaf.** The last record in file order that carries a `uuid`, after skipping trailing
   `attachment` records whose `attachment.toolUseID` is the Bash call's id and whose
   `parentUuid` is that call's `uuid` (a PreToolUse hook's output; the fixture is built
   from a real record's shape). It must be a main-chain assistant record with a Bash
   `tool_use` (the verifier's own call). Anything else refuses as an unrecognised
   transcript. The procedure (D10) runs `--dialog` as a lone call, so no sibling call in
   the same turn can sit after it.
6. **Chain.** Walk `parentUuid` from the leaf until the parent is not in the tail. The
   records visited are the active chain. An ancestor older than the first bound ask stops
   the walk, which is correct because ancestors precede descendants. A compaction
   boundary also ends the walk, so an ask from before `/compact` does not count; the
   skill re-asks (D9).
7. **Decide (FR7).** The latest bound ask on the chain decides. Its result must be on the
   chain and pass the shared "answered" rule (`answers` a non-empty hash, no
   `afkTimeoutMs`; D12), with exactly the question as key and a value equal to one of
   the two labels. Otherwise it refuses:
   free text, timeout, decline, error and a missing result are all "not answered".
8. **Shape (FR6, NFR3).** A relied-on field missing or of the wrong type, on a record
   the steps above use, refuses. String fields are tested with the shared `is_str`
   (moved to `CWF::IO`). Records they do not use, and an undecodable last line, are
   skipped.

- **Trade-offs**: Efficient is met by decoding only the tail (Design Evidence). It is
  Correct by construction, not by heuristic. It costs about 150 lines of Simple.

### D5 — The record states its path inside the sealed block
- **Decision**: one line in the fenced block, which the digest covers:
  `path dialog session <uuid> call <tool-use-id>` or `path owner-route`. A record with no
  `path` line is a pre-task record and gets today's checks (NFR5). A line beginning
  `path ` that matches neither form makes the record unverified at parse
  (`CWF::TaskState`), with a fixture, so a writer bug is not read as a pre-task record.
  The reason line, when
  the owner saw one, is the reason; otherwise it is fixed text naming the dialog.
- **Rationale**: fields inside the block are read by anchored patterns and sealed, so a
  path line cannot come from reason text. The session and call ids keep a dialog record
  auditable after the transcript is deleted.
- **Trade-offs**: one regex and one render line; Simple, small.

### D6 — The transcript is protected as a trust file
- **Decision**:
  - Seed `Edit(~/.claude/projects/**/*.jsonl)` and `Write(~/.claude/projects/**/*.jsonl)`
    through `cwf-claude-settings-merge`, beside the privacy trust-file denies. They cover
    the transcripts only, so the model can still write its auto-memory
    (`~/.claude/projects/<key>/memory/`). f- confirms by test whether an `Edit` deny also
    covers NotebookEdit; if it does not, a `NotebookEdit` deny joins them. The same
    merge seeds `Edit`/`Write` denies on the staged scripts (D10), spelled absolute
    (`//tmp/claude-*/**/owner-route-*.sh`, since scratch is outside the project and a
    bare `**/` reads project-relative); f- confirms the spelling by a test that a Write to
    a real staged path is refused.
  - Turn `acceptance_ledger_trusted` into `denies_trusted($root, @denies)`: sandbox on in
    the effective layer, and every listed deny present. The ledger passes its two;
    verification passes the transcript's only, since only they bear on whether the
    answer is genuine. The script denies are checked only when a script is staged (D10).
  - Add a rule to `TrustFiles`: an agent Bash call naming `~/.claude/projects` (by every
    home spelling it already handles) is denied, with no exception. Auto-memory is written
    with the Edit and Write tools, which the transcript-only denies leave open; an
    exception for `<key>/memory/` was tried in round 1 and let `memory/../` through.
  - Verification refuses when `denies_trusted` fails or the Bash tool-check hook is not
    registered. Coverage of the resolved path is by construction, resting on D4 step 1:
    it accepts only `<home>/.claude/projects/*/<id>.jsonl`, with `HOME` equal to `<home>`
    and no symlinked directory on the way, which the seeded pattern names.
- **Rationale**: Task 317's pattern, extended rather than copied (b- NFR4, owner decision
  b- round 3).
- **Trade-offs**: the Bash rule also denies a model reading a transcript by naming its
  path in Bash (as this phase's probes did). Useful cost, small: the Read tool and CwF's
  helpers still read it. The rule's limits are 317's: it fails open, and it matches the
  name only as written.

### D7 — The owner route: a denied flag, with a named residual (owner decision, c-)
- **Decision**: the owner forms (`--waive`, `--re-review`, `--defer`) require
  `--owner-route` (and `--dialog` refuses them, D3). `TrustFiles` denies any agent Bash call passing it, as it does
  `--reseal-broken`. The form stays out of the allowlist, so it also prompts.
- **What it buys**: it stops a direct call, including one wrapped in `script(1)`, since
  the match is on the command text.
- **Named residual (owner accepted)**: a model that writes the command into a script
  file and runs `sh <file>` evades the match, and the prompt can be approved in auto
  mode. This is 317's accepted `--reseal-broken` limit. The scripts CwF stages for the
  owner (D10) are named `owner-route-*.sh`, which `TrustFiles` also denies, so running
  one is not a shortcut; copying it under another name is the same residual. A sandboxed
  Bash command that reaches a staged script without naming it (a glob, a variable) can
  rewrite it before the owner runs it. The recorder prints the script's content when it
  stages it, so the owner sees what was staged. Nothing binds that to what runs: a
  rewrite after printing is not visible, and the run line itself reaches the owner
  through the session, so a hash in it would bind nothing. The owner runs what the
  session hands them. It goes into
  `security-review.md` with the others. AC4's test proves the residual is exactly this.
- **Rejected**: requiring the owner's `!` record on the active chain. The probe showed the
  harness writes that record only after the command ends (Design Evidence).
- **Trade-offs**: Correct is short of "user only" by the stated residual; the owner chose
  that over more search (Useful and Simple).

### D8 — `--dialog` and `--question` are prompt-free
- **Decision**: `%ROUTE_SCOPED_GRANT` takes a list; the recorder gets `--halt`,
  `--dialog` and `--question`. The owner forms are not granted.
- **Rationale**: the transcript, not the prompt, is the control on `--dialog`, and
  `--question` writes nothing; a prompt on either would be a tap per decision that
  guards nothing. D3's refusal of route flags keeps the start-of-command match exact.
- **Trade-offs**: Useful over Simple; no Correct cost, because the route verifies.

### D9 — Exit codes name the recovery
- **Decision**: `5`: not verified (free text, timeout, decline, control absent, any FR6
  or FR8 refusal): name the owner route and stop. `6`: no matching question on the
  active chain: ask once more, then treat as `5`. `4` stays retired. On `5` the one
  stderr line names the refusal kind. "Control absent" has one sub-kind per cause, each
  with its own repair and an AC5 fixture: the sandbox is not enabled in the project or
  local settings (enable it in `cwf-project.json`, then run `cwf-claude-settings-merge`;
  a user-layer or managed-only sandbox does not count); a deny is missing (run
  `cwf-claude-settings-merge`); the Bash tool-check hook is not registered (run
  `cwf-claude-settings-merge`). An unexpected record after the
  verifier's call says so and suggests asking again; a missing or mistyped field says
  the harness format may have changed. So a misconfigured install is not mistaken for a
  non-answer.
- **Trade-offs**: none.

### D10 — One procedure, cited by every skill
- **Decision**: `security-review.md` gains "Putting an owner choice": run `--question`,
  ask with its JSON verbatim, run `--dialog` as a lone call, then branch on the exit code
  (D9). On `5` the recorder itself stages the owner-route command:
  - **One script per decision**, `owner-route-<run-key>.sh` or
    `owner-route-<window-start-12>.sh`, so a run line printed for one decision cannot
    run another. Its directory comes from `CWF::Common::scratch_dir`; a failure is
    reported with `scratch_fail_hint`.
  - **The owner picks the route**: the script takes it as its one argument
    (`waive`, `re-review` or `defer`, from the decision's own pair) and refuses any
    other. Neither the recorder nor the model chooses it.
  - **Its fixed arguments** (`--file`, `--round` or `--window` and `--from-changeset`,
    `--reason`) are single-quoted by the recorder, through a shared shell-quote helper
    moved from `cwf-apply-artefacts`. The reason is the one the question showed, or, when
    the owner saw none, fixed text naming the owner route.
  - **It is written atomically** through `CWF::IO::write_text` at mode 0600 (temporary
    file, then rename, which replaces a planted symlink rather than writing through it).
    It is staged only when its `Edit`/`Write` denies are present (`denies_trusted`);
    otherwise the inline fallback below applies. The `TrustFiles` name rule also covers
    it (D6, D7). The model does not write it through any tool those controls cover.
  - **Output**: the recorder prints the script's content and the one-line `!` run for
    each choice. If staging fails or its denies are absent, it prints the quoted command
    inline instead, with the same exit `5`.

  The five SKILLs, `plan-review.md` and `checkpoint-commit.md` replace their owner-route
  text with a pointer to it.
- **Trade-offs**: Simple; it removes seven copies of the same instruction.

### D11 — `CWF::ActiveHours` is not reused
- **Decision**: share `CWF::IO::each_line` and its shape-check discipline; do not reuse
  its locator or reader.
- **Rationale**: its locator trusts `CLAUDE_CONFIG_DIR`/`HOME` (FR8 forbids that). Its
  reader decodes every line (NFR1 forbids that) and filters by task membership, which
  verification does not need. Making an advisory module a gate dependency would also
  bind its changes to a gate.
- **Trade-offs**: a second transcript reader (Simple, against b-'s reuse constraint),
  justified by Correct (FR8) and Efficient (NFR1).

### D12 — One "answered" rule, shared by the hook
- **Decision**: `CWF::IO` holds the one function deciding whether a question result is
  an answer (`answers` a non-empty hash, no `afkTimeoutMs`), beside `is_json_bool` and
  `is_str`. The hook already loads `CWF::IO`, so it does not load the verifier and its
  dependencies, and a defect there cannot stop every question. The verifier adds its key
  and label match on top. One fixture question result tests that function, so a renamed
  field fails it (NFR3).
- **Trade-offs**: none.

### Technology Stack
- Perl 5, core modules only (`JSON::PP`, `Fcntl`), as every CwF helper. No new runtime.

## System Design
### Component Overview
The Key Decisions say what each component does; this lists only who owns what.
- **`CWF::OwnerDialog`** (new): `question` and `verify` (D3, D4). Pure apart from the
  file read; home, session id and config directory are passed in.
- **`cwf-record-code-review-disposition`**: the CLI modes (D3, D7, D9, D10).
- **`CWF::TaskState`**: the `path` line (D5).
- **`CWF::Privacy`**, **`TrustFiles`**, **`cwf-claude-settings-merge`**: the controls
  and grants (D6, D7, D8).
- **`CWF::IO`**, **`CWF::Common`**: the shared predicates and helpers (D4, D10, D12).
- **`security-review.md`**: the procedure and the residuals (D7, D10).

### Data Flow
1. `workflow-manager control` prints `ask-user` / `owner-choice`.
2. The skill runs `--question` with the decision's arguments and gets the JSON.
3. The skill calls AskUserQuestion with that JSON unchanged; the owner taps an option.
4. The skill runs `--dialog` with the same arguments. The recorder checks the control,
   verifies against the transcript, and writes the record with its path line.
5. On exit `6` the skill repeats 2–4 once. On `5` it relays the refusal and the
   recorder's one-line `!` run of the staged owner-route script, and stops.

## Interface Design
### CLI
- `cwf-record-code-review-disposition --question --file=F (--round=K | --window=W --from-changeset=C) [--reason=R]`
  prints the question JSON; writes nothing.
- `cwf-record-code-review-disposition --dialog --file=F (--round=K | --window=W --from-changeset=C) [--reason=R]`
  records the route the owner picked. Prompt-free. Refuses any route flag (D3).
- `cwf-record-code-review-disposition --owner-route --waive|--re-review|--defer …`
  the owner route; denied to agent Bash. The owner normally reaches it through the staged
  `owner-route-<key>.sh <route>` (D10).

### Data Models
The question JSON (the AskUserQuestion input, one question):
```
{"questions":[{"question":"<task, phase, run key or window; reason>",
  "header":"<fixed>","multiSelect":false,
  "options":[{"label":"Waive round","description":"<fixed>"},
             {"label":"Re-review","description":"<fixed>"}]}]}
```
The path line in a record's fenced block:
```
path dialog session <uuid> call <tool-use-id>
path owner-route
```

## Constraints
- The transcript format is the harness's and undocumented; D4 relies on `uuid`,
  `parentUuid`, `isSidechain`, `type`, `message.content[]` (`tool_use`: `name`, `id`,
  `input`; `tool_result`: `tool_use_id`), `toolUseResult.answers` / `afkTimeoutMs`, and,
  on a trailing hook attachment, `attachment.toolUseID`.
- NFR1 is met by the tail decode, measured above; g- measures it once more on the final
  code.
- Security: D6 and D7, with residuals stated in `security-review.md`.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: verification, its
  control, and the skill text.
- [x] **Risk**: Are there high-risk components that need isolation? Forgery; isolated in
  `CWF::OwnerDialog` and tested there.
- [ ] **Independence**: Can parts be worked on separately? No.

One signal: no decomposition.

## Validation
- [ ] Design review completed
- [ ] Architecture approved by team
- [ ] Integration points verified

## Review: design

Run key: `13e49fd7592a-1796737432`

### Security Review

**State**: findings

Summary: the staged owner-route script lives under /tmp scratch but its Edit/Write deny is a relative pattern that likely matches only inside the project, so the file tools can still rewrite it; and the printed script content is not what the owner runs if it is rewritten afterwards

Report: `implementation-guide/319-feature-verify-owner-review-decisions-from-transcript/plan-reviews/design/13e49fd7592a-1796737432/security.md`

### Best-Practice Review

**State**: findings

Summary: the staged owner-route script is printed for the owner to review but can be rewritten after printing and before the owner runs it, so the claim that the owner sees what they run does not hold; the run line is not tied to the printed bytes

Report: `implementation-guide/319-feature-verify-owner-review-decisions-from-transcript/plan-reviews/design/13e49fd7592a-1796737432/best-practice.md`

### Improvements Review

**State**: findings

Summary: the seeded edit and write deny on the staged owner-route scripts is spelled project-relative while the scripts live in the temp scratch tree, so it likely protects nothing, yet dialog verification refuses whenever that deny is missing

Report: `implementation-guide/319-feature-verify-owner-review-decisions-from-transcript/plan-reviews/design/13e49fd7592a-1796737432/improvements.md`

### Robustness Review

**State**: findings

Summary: when the dialog verifier refuses because its protection is absent, it always names the settings merge as the repair, which does not fix a disabled or user-layer-only sandbox, so the owner repeats a repair that cannot work

Report: `implementation-guide/319-feature-verify-owner-review-decisions-from-transcript/plan-reviews/design/13e49fd7592a-1796737432/robustness.md`

### Misalignment Review

**State**: findings

Summary: the staged owner-route script is created by a hand-rolled unlink then exclusive no-follow open, which the shared atomic temp-and-rename writer already does better and which the Perl I/O convention forbids outside the IO module; an earlier helper shipped the same pattern and replaced it

Report: `implementation-guide/319-feature-verify-owner-review-decisions-from-transcript/plan-reviews/design/13e49fd7592a-1796737432/misalignment.md`

### Privacy Review

**State**: no findings

Summary: the design plan and its changeset hold only placeholders, the public harness layout and version numbers, the project's own module names, hashes and run keys, and measurements; nothing names a person, host, account, private service or the owner's machine

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed, with three hardenings from f- review: a window question binds start, end and size; --dialog must be the next call after the answer; the end sealed is the one the question named.

## Lessons Learned
The design bound the question to the round but only to the window's start; the f- reviewers found that gap. Bind every figure the owner is asked about.
