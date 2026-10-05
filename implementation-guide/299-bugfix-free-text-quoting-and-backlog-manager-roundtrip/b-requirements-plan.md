# free text quoting and backlog manager roundtrip - Requirements
**Task**: 299 (bugfix)

## Task Reference
- **Tracker ID**: internal-299
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/299-free-text-quoting-and-backlog-manager-roundtrip
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for free text quoting and backlog manager roundtrip.
Goal and explicit request: `a-task-plan.md` § "Goal" (fix backlog items 5 and 6, as
listed there, in one task, before a release).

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

## Measured State at Baseline (2026-10-05, `b11b0419`)
Probes run in this phase. The evidence is held here; the imperatives drawn from it are the FRs below.

- **`add` no longer writes a bad file. It refuses, but opaquely.** A `--body-file` of
  `Intro line.\n\n### Sub one\n\nText under sub one.\n` (ordinary Markdown) gives
  `refusing to write …/BACKLOG.md: the result would read back as a different tree`. Nothing
  is written, and the message names neither the line nor the fix. `write_tree`
  (`.cwf/lib/CWF/Backlog.pm:463-475`) now refuses a tree whose serialisation is not stable,
  so the "writes it through" half of the Task 252 entry no longer reproduces. The "accepts
  ordinary Markdown" half has become "rejects it without saying why".
- **`validate` passes on a file the round-trip test fails.** Inserting one blank line after
  `### The two candidate fixes` in the live `BACKLOG.md` gave `backlog-manager validate --all`
  exit 0, while `t/backlog-roundtrip-live.t` failed. (The edit was reverted; `git diff` is
  empty.)
- **Two different "canonical" checks exist.** `t/backlog-roundtrip-live.t` checks the file's
  bytes against the serialised parse. `write_tree` checks that serialising is stable for an
  in-memory tree, i.e. canonical against canonical, which cannot see the original bytes. The
  parser trims blank lines (`Backlog.pm:365-368`). So a mutator (`add`, `modify`, `delete`,
  `retire`) run on a non-round-tripping file rewrites entries it did not target, and nothing
  reports it.
- **`normalise --dry-run` reports changes on a file that round-trips.** It reports
  "would normalise 336 entries (747061 -> 743938 bytes)". Two separate defects contribute:
  - the "before" figure is `-s $path` (bytes) and the "after" is `length(serialize_tree())`
    (characters), so they differ by the file's non-ASCII excess. 336 is the total entry
    count, not the number changed;
  - `$changed` is set by legacy-format detection (`**Key**:` lines, `---` lines) running over
    body **prose**. `BACKLOG.md` has 140 lines that open with a bold lead-in (`**Repro**:`,
    `**Identified in**:`, …) and one `---`. Normalise would change the content of a file that
    is already canonical.
- **Free-text template sites, as enumerated.**
  - Double-quoted `git commit -m "…{free text}…"`: `.cwf/docs/skills/retrospective-extras.md:89`
    and `:166`, and `.cwf/docs/skills/checkpoint-commit.md:175`.
  - Wrong-mechanism rule ("list-form arguments (separate Bash array elements)"):
    `.claude/skills/cwf-backlog-manager/SKILL.md:20` and `:88`.
  - **Source rule for model-performed escaping**: `.cwf/docs/conventions/shell-hygiene.md`
    § "Single-quote free text" (`:60-65`) tells the model to write each `'` as `'\''`.
    `checkpoint-commit.md:16` and `cwf-new-task/SKILL.md:113` cite it by heading.
  - Single-quoted, relying on that rule: `.claude/skills/cwf-new-task/SKILL.md:111`,
    `.claude/skills/cwf-new-subtask/SKILL.md:91`, `.cwf/docs/skills/checkpoint-commit.md:13`.
  - `backlog-manager add --title` is argv-only; there is no file route for a title.
  - This list came from a grep and is a floor, not the definitive set (see FR3).
- **Read-path check.** `validate_read_path_allowlist` (`.cwf/lib/CWF/ArtefactHelpers.pm:235-242`)
  only checks non-empty, regular file, readable. `add --body-file` accepts any readable
  file. It is not an allowlist of locations.
- **Timing.** `backlog-manager validate` on the live files: 0.17 s wall.

## Functional Requirements
### Free text in shipped command templates (backlog item 5)
- **FR1 — Free text is recorded literally.** For every shipped template that carries free
  text into a command, the value is recorded byte-for-byte in the resulting artefact and
  nothing in it is interpreted by a shell. Covered surfaces:
  - the task description (new task, new subtask);
  - the checkpoint why-message, and the manual checkpoint procedure;
  - the retrospective commit message and the squash commit message;
  - backlog titles and bodies.

  The probe is mechanism-neutral. It is multi-line, and contains: backticks, `$(...)`,
  `$name`, one and two apostrophes, a double quote, a backslash, a line that is exactly `EOF`,
  a value starting with `-`, and non-ASCII (`—`).
  *Acceptance*: for each covered surface, a test runs the **exact command form the template
  prescribes** (not a live model run) with the probe. The recorded artefact (task file
  description, commit message, backlog entry) is byte-equal to the probe, allowing only the
  documented transformations the target itself applies (for example, the checkpoint helper's
  72-column wrap). Each such transformation is named in the test.
- **FR2 — No model-performed escaping.** Following a shipped template does not require the
  model to transform free text (for example rewriting `'` as `'\''`) before passing it.
  *Acceptance*: `shell-hygiene.md` § "Single-quote free text" is revised so free text takes a
  route that needs no escaping. Skills keep citing it by heading and do not restate it. No
  shipped skill or doc instructs the model to escape free text.
- **FR3 — Complete enumeration, mechanically derived.** The affected sites are found by a
  repeatable search over the installed surface (`.claude/skills/cwf-*`,
  `.claude/agents/cwf-*`, `.cwf/docs/`, `.cwf/templates/`, `INSTALL.md`), not taken from the
  backlog entry's list.
  *Acceptance*: the search and its result are recorded in the exec phase. Every hit is either
  fixed or recorded as not free text, with the reason.
- **FR4 — State the property that provides the safety.** No shipped skill or doc credits
  argument safety to a mechanism the Bash tool does not have ("list-form", "separate array
  elements"). Each rule names the property that actually protects the text.
  *Acceptance*: no such claim remains in the installed surface, outside text describing Perl's
  own `system LIST` spawns, where the mechanism is real.

### backlog-manager round-trip (backlog item 6)
**One definition of canonical** (shared by FR5–FR9): a file is canonical when its bytes equal
the UTF-8 encoding of `serialize_tree(parse(file))`. That is what `t/backlog-roundtrip-live.t`
asserts today. Every check below uses this one predicate.

- **FR5 — `add` handles a blank line after `###` by a pinned rule.** Ordinary Markdown
  bodies are either accepted (landing canonical, body text preserved) or refused (naming the
  body line and the fix, file unchanged). Design picks one branch.
  *Acceptance*: the test asserts the chosen branch on the probe body above. If accepting, the
  stored entry is canonical and its text equals the body less the blank line. If refusing,
  the message carries the body line number and the fix, and the file's bytes are unchanged.
- **FR6 — `validate` agrees with the round-trip.** `backlog-manager validate` reports any
  `BACKLOG.md` or `CHANGELOG.md` that is not canonical, naming the file and first differing
  line. It is silent on one that is.
  *Acceptance*: the blank-line probe is reported, and the unmodified live files are not.
- **FR7 — Every non-canonical report has a repair path.** For each case FR6 reports, either a
  `backlog-manager` command makes the file canonical (showing what it changes before or as it
  writes), or the message states the exact edit.
  *Acceptance*: on the blank-line probe file, following the reported repair makes `validate`
  silent and `t/backlog-roundtrip-live.t` pass, with no other entry's text changed.
- **FR8 — `normalise` never touches a canonical file, and still converts legacy ones.**
  - On a canonical file, `normalise` (dry-run or real) reports "already canonical" and writes
    nothing.
  - On a genuine legacy-format file (`**Field**:` metadata paragraphs, `---` separators), it
    still converts to the heading tree, as documented in `cwf-backlog-manager/SKILL.md`.

  *Acceptance*:
  - `normalise --dry-run` reports "already canonical" on both live files.
  - A canonical fixture containing a body line `**Repro**: …` and a body `---` is untouched by
    a real `normalise`.
  - A legacy fixture still converts.
  - When normalise does change a file, the reported entry count is the number of entries
    changed. The before and after sizes are both in UTF-8 bytes, and "after" equals the size
    of the file written.
- **FR9 — Mutators do not silently rewrite untargeted entries.** `add`, `modify`, `delete`
  and `retire`, run on a non-canonical file, either refuse (naming the file, first differing
  line and the FR7 repair) or leave every untargeted entry byte-identical.
  *Acceptance*: `add` on the blank-line probe file has the asserted outcome, and so does at
  least one of `modify`/`delete`/`retire`.

### User Stories
- **As an** adopter **I want** a task titled ``Fix `foo` in bar's parser`` to commit and
  retrospect cleanly **so that** following CwF's docs never runs or mangles my text.
- **As an** adopter **I want** `backlog-manager validate` to catch what the round-trip test
  would, and tell me how to fix it, **so that** the cheap pre-commit check and CI agree.
- **As an** adopter **I want** `add` to accept normal Markdown, or tell me exactly what to
  change, **so that** I am not left guessing at "a different tree".

## Non-Functional Requirements
### Performance (NFR1)
- `backlog-manager validate` on the live `BACKLOG.md` + `CHANGELOG.md` stays under 1 s wall
  (baseline 0.17 s).

### Usability (NFR2)
- Every refusal or validate report names the file and line, and says what to change. A reader
  never has to diff serialisations to find the cause. This covers the shared `write_tree`
  refusal that `modify`/`delete`/`retire` reach (FR9 acceptance).
- Free-text templates stay at one step for the model: write the text, run the command. Moving
  text into a file must not add a per-use permission prompt (scratch dir per `tmp-paths.md`).

### Maintainability (NFR3)
- One canonical predicate, defined once in `CWF::Backlog`. `add`, `validate`, `normalise`, the
  mutators and `t/backlog-roundtrip-live.t` all call it; none restates it.
- Net new code is kept small. Reuse existing in-tree routes (`--body-file`, `git commit -F`)
  before adding new ones.

### Security (NFR4)
- No free text supplied to a shipped template is ever interpreted by a shell (FR1).
- **Today's read-path check only confirms "a readable regular file"**: it is not a location
  allowlist. Any **new** free-text file input this task adds is bounded to the per-task
  scratch directory (`tmp-paths.md`) or the repository. An arbitrary readable file (for
  example a credential) cannot be copied into a commit message, task file or backlog entry
  through it. Applies the copier's existing control-character refusal to text read this way.
- Whether to bound the **existing** `add --body-file` the same way is an owner decision (see
  Open Decisions). It is not settled silently here.

### Reliability (NFR5)
- No `backlog-manager` path silently changes entry content (FR8, FR9).
- Live `BACKLOG.md`/`CHANGELOG.md` are not rewritten by this task except through a reviewed,
  explained diff. Never run `normalise` just to silence a report.

## Constraints
- Core Perl only; `#!/usr/bin/env perl`, `use utf8;`; POSIX.
- `t/backlog-roundtrip-live.t` must not be relaxed.
- Hash-tracked files change only with a same-commit `script-hashes.json` refresh, and their
  working perms stay at the recorded mode or below.
- Out of scope:
  - the PreToolUse argument-composition guard (separate backlog item);
  - CRLF handling;
  - `cwf-init`'s fixed-string `git commit -m "Initialise CWF project configuration"`, which
    carries no free text.

## Open Decisions (for the owner, before design closes)
- **OD1 — Is FR6's report an error or a warning?** Recommendation: error. The round-trip test
  already fails CI on the same condition, so this moves the same failure earlier. FR7
  guarantees a repair path, so it guides rather than hamstrings.
- **OD2 — Bound the existing `add --body-file` to scratch/repo too?** Recommendation: yes. It
  is the same exfiltration route as NFR4's new inputs, and a one-line check at a shipped
  boundary. It changes an existing interface, so it is the owner's call.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ concerns? Two areas; item 6 has several faces sharing one predicate.
- [ ] **Risk**: isolation needed? No.
- [x] **Independence**: separable? Yes.

Same two signals as the plan. The owner asked for one task, so it stays one.

## Acceptance Criteria
- [ ] AC1: FR1 probe recorded byte-equal on every covered surface, through the prescribed
      command form (FR1); escaping rule revised at its source (FR2).
- [ ] AC2: Enumeration recorded; every hit fixed or justified (FR3); no wrong-mechanism claim
      remains (FR4).
- [ ] AC3: The `add` probe body has its pinned outcome (FR5); the blank-line probe is reported
      by `validate`, with a working repair (FR6, FR7).
- [ ] AC4: `normalise --dry-run` reports "already canonical" on both live files; canonical
      bold-lead prose is untouched; legacy fixtures still convert, with correct counts and
      byte sizes (FR8).
- [ ] AC5: mutators on a non-canonical file refuse or preserve untargeted entries (FR9).
- [ ] AC6: any new free-text file input refuses a path outside scratch/repo (NFR4).
- [ ] AC7: `prove -r t/` green; `cwf-manage validate` OK; hashes refreshed.

## Plan Review — requirements

Plan revision reviewed: `3d049e47d7e4306e6f65cfb533680759c9b93ca0`
Run key: `3d049e47d7e4-1791200459`

### Security Review

**State**: findings

Summary: the "read-path allowlist" that new free-text file inputs would reuse admits any readable file, so file-based fixes could copy credentials into committed artefacts; and the literal-text test value lacks double quote, backslash, newline and leading-dash cases

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/requirements/3d049e47d7e4-1791200459/security.md`

### Best-Practice Review

**State**: no findings

Summary: requirements fit the curated best practices: no shell interpretation of free text, escaping in code not prose, every requirement verified by a probe, actionable error messages

### Improvements Review

**State**: findings

Summary: add already refuses any write that would not round-trip, so only its error message is open; normalise's size-equality requirement can't be tested once canonical files stop early; gate normalise on the same round-trip check validate will use

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/requirements/3d049e47d7e4-1791200459/improvements.md`

### Robustness Review

**State**: findings

Summary: validate made strict with no repair path (normalise reports canonical on a non-round-tripping file); FR7 contradicts legacy conversion; FR8 acceptance is vacuous; mutators silently rewrite untargeted entries with no AC; FR1 probe omits double quote, backslash, newline, leading dash

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/requirements/3d049e47d7e4-1791200459/robustness.md`

### Misalignment Review

**State**: findings

Summary: the shell-hygiene convention that tells models to escape apostrophes is the source rule and is not named as a site; "canonical" is not tied to the existing byte round-trip check, so a third variant could appear

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/requirements/3d049e47d7e4-1791200459/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- Every FR and NFR has a passing test case in g- (NFR1: validate 0.12 s).

## Lessons Learned
- Stating the free-text source bound (scratch leaf only) as a requirement made the
  f- security finding about the scratch parent a clear miss against it, not a debate.
