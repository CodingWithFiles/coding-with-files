# validate recurses into subtask directories - Requirements
**Task**: 288 (bugfix)

## Task Reference
- **Tracker ID**: internal-288
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/288-validate-recurses-into-subtask-directories
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for validate recurses into subtask directories.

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

## Scope Decision (owner, 2026-09-27)
The owner made four decisions, in this order.

1. **Status check only** (requirements phase).
   - The Status check recurses into subtasks.
   - The off-set report, the unrecorded-phase-set count and the malformed-type-header
     count stay top-level. They never block (`Workflow.pm:26-33`, `:51-68`), and the
     `record-phase-sets` migration already walks subtasks and is the authoritative count.
   - The rejected alternative, recursing the whole pass, would have changed the
     phase-baseline key space (Task 287).
2. **Shared walker** (design phase, after a walker-parity audit).
   - This task builds the task tree's shared traversal (FR5). Workflow's subtask check
     is its first caller.
   - The audit found five live bugs where a fix reached one walker but not its
     siblings.
   - The other walkers move onto the shared one in a follow-up task with three
     subtasks, recorded in BACKLOG ("Migrate task-tree walkers onto the Task 288 walker
     (3 subtasks)").
3. **Unreadable top-level task directories are reported** (design phase). Design
   review showed that one walk from `implementation-guide/` reaches the top level
   anyway. The owner chose to report an unreadable top-level task directory rather
   than keep today's silent `$SCAN{unchecked}` entry. That closes the BACKLOG entry
   "Unreadable unparseable top-level task directory hides its subtree from validate",
   and this task retires it.
4. **Two more BACKLOG fixes folded in** (after planning): "keep this one [walker
   migration] in the backlog, but fix the other three in this task". This task retires
   two more BACKLOG entries (FR7, FR8):
   - "WORKFLOW Status violation prints path and Status value unclamped";
   - "Task inference recency signal ties are hash-random (Task 78 fix not applied)".

**Excluded (restated, because an exclusion that is only cited reads as permitted):**
- This task does **not** change the off-set report, `off_set_files()`,
  `off_set_scan()`, `unrecorded_count()`, `malformed_type_headers()`, the
  phase-baseline store or `update-phase-baseline`. Subtasks must not appear in any of
  them.
- This task does **not** migrate any other walker: Consistency, the status aggregators,
  `find_children` / `find_descendants` / `enumerate_tasks` / `SubtaskGate`, or the `-d`
  pre-gates other than `Workflow.pm:83`, which FR6 replaces. Those belong to the
  follow-up.

## Functional Requirements
### Core Features
- **FR1 — Subtask phase files are Status-checked.** Every phase file in a subtask
  directory, at any nesting depth, is checked exactly as a top-level task's phase file
  is:
  - A missing Status section or an invalid Status value is a `WORKFLOW` violation that
    names the file and reaches `cwf-manage validate`'s exit status.
  - The violation has the same shape as the top-level one.
  - **Each phase file is checked exactly once.** The existing top-level loop stays. It
    remains the only checker of **top-level** phase files, and it still owns FR4 and the
    NFR4 top-level known limits.
  - The shared walk is used only to check subtask phase files (depth 2 and below), for
    FR3's unreadable report, and to descend. It never re-checks a top-level file.
- **FR2 — Which directories and files are checked.**
  - A **subtask directory** is a child of a task directory whose name begins with a
    digit, the rule the top-level scan uses. There is no `parse_dirname` gate: a subtask
    whose name does not parse is still checked, and so are the subtasks nested beneath
    it.
  - A directory that fails the rule is not entered at all. For example,
    `plan-reviews/` is not entered, including its digit-named run-key subdirectories.
  - **Phase files** are classified by the same rule at every depth. Sidecars and
    supporting docs are not checked.
- **FR3 — Unreadable task directories are reported, at every depth.**
  - This covers both subtask directories and top-level task directories (Scope
    Decision 3).
  - A task directory is unreadable when it cannot be listed, or when it can be listed
    but its entries cannot be examined (read without search permission).
  - Either case produces a `WORKFLOW` violation naming the directory by its task-path,
    and `validate` exits non-zero. This holds whether or not the name parses.
  - For a top-level directory, the violation is added to today's `$SCAN{unchecked}`
    entry and does not replace it (FR4).
  - When the name fails the never-echo clamp, the violation is still produced and the
    exit is still non-zero. A placeholder stands in for the name.
  - Consistency may report the same directory as well. That duplicate, on a run that is
    already failing, is accepted until the follow-up moves Consistency onto the shared
    walker.
- **FR4 — Top-level reports unchanged.** For the same tree, the output of
  `off_set_files()`, `off_set_scan()`, `unrecorded_count()` and
  `malformed_type_headers()` is identical before and after this change.
- **FR5 — One shared task-tree traversal.** A single public facility in the task-path
  layer walks the tree below a given start directory. Workflow uses it to deliver FR1–FR3,
  not a private recursion in `CWF::Validate::Workflow`; the follow-up's walkers use it
  later. The facility must:
  - **(a) Yield admitted directories.** Yield every directory below the start that the
    caller's name rule admits, at any depth, each with its **regular files**. A directory
    the rule rejects is neither yielded nor descended into.
  - **(b) Never follow a symlink**, to a directory or to a file. A symlinked entry is not
    yielded, not descended into and not listed as a file. There is no option to follow
    links, now or as a future default.
  - **(c) Report unreadable directories and carry on.** For an unreadable directory
    below the start, using FR3's definition, report it to the caller, skip its subtree,
    and continue the rest of the walk.
  - **(d) Handle the start safely.** An absent start yields nothing. A start that is
    unreadable in FR3's two-part sense, or that is a symlink, is an error, distinct from
    empty and never a silent empty walk. The walker owns this rule, so no caller has to
    re-apply it.
  - **(e) Keep a stable order.** The same tree produces the same order on every run.
  - **(f) Identify each directory.** Each yielded directory carries:
    - its full path;
    - its path relative to the start;
    - its task number when its name parses, and none otherwise.

    The relative path is a **task-path** (glossary § task-path) only when the start is
    the task root, and is never called one otherwise. A caller that starts lower down
    prefixes its own task-path. The walker does not locate the task root, because it
    must work on any tree, test trees included. With paths in hand, the follow-up can
    key on paths instead of re-resolving by number.
  - **(g) Take the name rule and the unreadable-directory policy as required
    arguments**, with no defaults. `perl.md` § Directory enumeration says every walker
    asks its own question, and a missing argument is an error, so a call cannot skip
    making the choice.
- **FR6 — A walker failure never aborts `validate`.** `Workflow::validate` turns every
  walker error (FR5 d) into a `WORKFLOW` violation and carries on. The other validators
  in `cwf-manage validate` still run and report, and the exit is non-zero.
  - **`implementation-guide/` itself.** If it cannot be listed, or can be listed but
    not searched, the result is a `WORKFLOW` violation. Today these cases return an
    empty, green result early (`Workflow.pm:85`), and no early return may bypass the
    walk's error.
  - An absent `implementation-guide/` (`lstat` gives `ENOENT`) stays empty and green.
    Anything else that is present is not treated as absent. A dangling root link, or
    one whose target cannot be reached, is a `WORKFLOW` violation. The `-d` pre-gate
    at `Workflow.pm:83` is replaced here (design-review round 3), because `-d` follows
    links and is false on `EACCES`, so it passed exactly these cases silently.
  - **A symlinked `implementation-guide/`** is validated as it is today, without error.
    The root link is project configuration, not tree content, so Workflow resolves that
    one link to its real path before walking. Containment applies from the resolved root
    down: no link below it is followed. This is a documented choice made by the caller,
    at the root only. The walker still refuses a symlinked start (FR5 d).
  - A symlinked top-level task directory is not reported as an error, and its subtasks
    are not walked.
  - Its own files keep today's documented handling, a known limit listed under NFR4.
- **FR7 — Status violations never echo unsafe file-derived text.** This applies to
  every `WORKFLOW` Status violation (missing or invalid Status), at top level or in a
  subtask, and to **every field that carries the text, `fix` as well as
  `file`/`actual`**.
  - **Path.** The file is named by its task-path plus file name, relative to
    `implementation-guide/`, clamped per segment with the existing never-echo rule
    (`clamp_task_path`).
    - When the clamp fails, the path is replaced by the existing
      `(unprintable task path)` placeholder, which the codebase pairs with
      `clamp_task_path`. `(withheld)` is kept for the value (design-review round 4).
    - The label still carries the phase file name, which the classifier already
      restricts to safe characters, and the task number of each segment whose name
      parses. So withheld violations stay distinct and can be located.
    - The violation is always produced.
  - **Value.** An invalid Status value is shown only if it passes an **allowlist**: a
    fixed safe character class (letters, digits, space, hyphen) and a length cap.
    - `Done` and `In Progress` pass. Anything else, including a bidi override,
      over-length text or text shaped like an instruction, is replaced by
      `(withheld)`.
    - This is deliberately stricter than the `[[:print:]]` withhold in `cwf-manage`.
      That check lets any printable text through, and valid Status values form a small
      fixed set, so an allowlist costs nothing.
  - **One rule, stated once.** The value rule is a shared never-echo helper beside
    `clamp_name` / `clamp_task_path`, not a private copy in Workflow. Moving
    `SubtaskGate`'s weaker Status clamp onto it is recorded for the follow-up.
  - Otherwise the violation keeps today's shape: category, field, expected, and its
    effect on the exit status.
- **FR8 — Task inference's recency ranking is deterministic.**
  - Candidates that score zero for recency are excluded, the same rule Task 78
    applied to the progress signal. When nothing scores above zero, the recency signal
    is null rather than naming an arbitrary task.
  - Candidates with **equal** scores are ordered by a deterministic tie-break
    (most recent activity first, then task number). The same tree then always gives
    the same `top`.
  - **The progress signal gets the same tie-break** (task number) for equal scores
    (owner decision during implementation-plan review, 2026-09-27). It already
    excludes zero scores (Task 78).
  - Every other behaviour of task inference is unchanged.

### User Stories
- **As a** CwF user with subtasks **I want** `cwf-manage validate` to check my subtasks'
  phase files **so that** a green validate means every phase file in the task tree had
  its Status checked.
- **As a** CwF maintainer **I want** the rules for walking the task tree to live in one
  place **so that** a containment or error-handling fix reaches every walker instead of
  one.

## Non-Functional Requirements
### Performance (NFR1)
- No measurable change. The repository has 5 subtask directories among about 290 tasks,
  and the change adds one `stat` call per entry.

### Usability (NFR2)
- Covered by FR1 (same violation shape). Nothing further.

### Maintainability (NFR3)
- FR5's arguments are the minimum that its known callers need, both present and
  follow-up: a name rule and a policy for unreadable directories.
- Each follow-up caller's known need, from the parity audit, is checked against the
  contract so that migrating it does not change the contract:
  - Consistency needs `.md` files without following links.
  - `find_children` needs task-paths and task numbers.
  - The aggregators need to carry on past a failure and report it.

### Security (NFR4)
- **Containment:**
  - No symlink is followed anywhere at or below a start directory (FR5 b, d).
  - A symlinked phase file inside a subtask is not read.
- **Clamping:** the FR3 violation's label is the directory's task-path, clamped with
  `CWF::TaskLayout::clamp_task_path` (per-segment never-echo). When the clamp fails, a
  fixed placeholder is used.
- **Known limits.** These are pre-existing, top-level and out of scope. They are
  recorded here rather than claimed as fixed:
  - The top-level scan follows a symlinked task directory one level deep (`-d`,
    `Workflow.pm:86`), and selects its phase files with `-f`, which follows a symlinked
    file (`:94`).
- **Fixed here, not listed as limits:**
  - an unreadable top-level directory whose name does not parse no longer hides its
    subtree (FR3, Scope Decision 3);
  - the `WORKFLOW` Status violation no longer prints the path and the raw Status value
    unclamped (FR7, Scope Decision 4).

### Reliability (NFR5)
- A subtask whose name does not parse, or whose type is unsupported, still has its phase
  files Status-checked (FR2).
- One unreadable directory never aborts the walk of its siblings (FR5 c), and a walker
  error never aborts `validate` (FR6).
- `cwf-manage validate` on this repository stays green after the change. All five
  existing subtask phase-file sets carry `**Status**:` lines, which was checked during
  planning.

## Constraints
- `.cwf/` edits require `script-hashes.json` updates (`hash-updates.md`).
- Perl core modules only; `use utf8;` in every Perl file.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Narrowly, yes:
      - the shared traversal and its first caller;
      - the Status-violation clamp (FR7, in the same module);
      - the recency tie (FR8, one rule in another module).

      The migrations are the follow-up task.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No. The traversal is shaped
      by its first caller.

1 signal triggered, below the 2-signal threshold. FR7 and FR8 are small and can be
tested on their own.

## Acceptance Criteria
**Fail-first:** the regression tests for AC1, AC3, AC4 and the fail-first cases of AC14 and AC15 are written first and shown to
**fail against the pre-fix code**.
- **AC4** asserts the `WORKFLOW` category, because Consistency already reports
  parseable unreadable subtasks under its own category.
- **AC5** is a containment guard, not a regression test. The pre-fix code never descends
  at all, so the guard is meant to fail against a recursion that follows symlinks, not
  against today's code.
- **AC8–AC11** cover the new facility. They are written first and fail because it does
  not yet exist.
- **AC12** is written first. Its failure cases fail before the fix because `validate`
  returns green today.
- **AC13** is a duplication guard: it passes before the fix and must still pass after.

- [ ] AC1 (FR1): in a test tree, a subtask phase file and a sub-subtask phase file each
      missing Status produce one `WORKFLOW` violation per file, naming it, and
      `validate` exits non-zero.
- [ ] AC2 (FR2): no violation from any of these:
      - a non-phase `.md` inside a subtask;
      - `.md` files inside a subtask's `plan-reviews/`;
      - a phase-shaped file missing Status inside a digit-named run-key directory under
        `plan-reviews/`.
- [ ] AC3 (FR2/NFR5): a subtask whose name does not parse (for example `9x-junk`) has a
      phase file with no Status, and a subtask nested inside it has one too. Both are
      reported.
- [ ] AC4 (FR3): each of these produces a **`WORKFLOW`** violation naming it, and
      `validate` exits non-zero:
      - an unreadable subtask directory;
      - a listable-but-unsearchable subtask directory;
      - the unparseable-name case, and a subtask under an unparseable parent;
      - a name that fails the clamp, which gets the placeholder;
      - at top level, two paired cases: an unreadable directory with a parseable name,
        and a listable-but-unsearchable one with an unparseable name (`9x-junk`).
        `off_set_scan()`'s output for them is identical to its output before the fix
        (FR4).
- [ ] AC5 (NFR4, guard): a phase file missing Status is not reported when it is:
      - inside a symlinked subtask directory;
      - inside a real subtask beneath a symlinked top-level task directory;
      - itself a symlink inside a real subtask.
- [ ] AC6 (FR4): in a tree with subtask off-set files and unrecorded subtasks,
      `off_set_files()`, `off_set_scan()`, `unrecorded_count()` and
      `malformed_type_headers()` report no subtask.
- [ ] AC7: `cwf-manage validate` on this repository stays green, and `prove -r t/`
      passes.
- [ ] AC8 (FR5 a, b, f): walking a test tree yields exactly the real directories the
      caller's rule admits, at every depth, each with its regular files and its full
      path, task-path and number identity.
      - Symlinked directories and files never appear.
      - A rejected directory's digit-named children are not yielded.
- [ ] AC9 (FR5 c): an unreadable directory and a listable-but-unsearchable one are each
      reported to the caller exactly once. Their subtrees are skipped and their siblings
      are still walked.
- [ ] AC10 (FR5 d): an absent start yields nothing. Each of these raises an error, never
      an empty result:
      - an unreadable start;
      - a listable-but-unsearchable start;
      - a symlinked start.
- [ ] AC11 (FR5 e, g): two walks of the same tree yield identical sequences, sorted at
      each level. A call missing the name rule or the unreadable-directory policy is an
      error.
- [ ] AC12 (FR6): when `implementation-guide/` is unreadable, or can be listed but not
      searched, `cwf-manage validate` still completes:
      - it reports a `WORKFLOW` violation for it;
      - it still reports the other validators' results;
      - it exits non-zero.

      A symlinked `implementation-guide/` whose target holds a valid tree produces no
      `WORKFLOW` violation, and its subtasks are still Status-checked. A **dangling**
      `implementation-guide` symlink produces a `WORKFLOW` violation and a non-zero
      exit.
- [ ] AC13 (FR1): a top-level phase file missing Status produces exactly **one**
      `WORKFLOW` violation, not one from the loop and another from the walk.
- [ ] AC14 (FR7): in each case, no field of the violation (`file`, `actual`, `fix`)
      contains the unsafe text, and the violation is still produced.
      - **Fail-first cases:**
        - A top-level directory whose name holds an ESC byte, containing a phase file
          missing Status, and another whose name holds a U+202E bidi override. Each
          label is `(unprintable task path)` plus the file name.
        - The same under a subtask segment. The label still carries the parsed task
          numbers and the file name, so two such violations differ.
        - Status values holding an ESC sequence, a U+202E bidi override, and an
          over-length printable string. Each is withheld.
      - **Guard, partly fail-first:** an ordinary file with the invalid value `Done` is
        named by task-path (fail-first, because today it prints the absolute path),
        and `Done` is shown verbatim (a guard, because that already holds).
- [ ] AC15 (FR8):
      - **Fail-first:** when every candidate's activity is old enough that recency
        rounds to zero, the recency signal is null.
      - **Fail-first:** two live tasks with equal positive scores give the same `top`
        on repeated runs, ordered by the tie-break.
      - **Guard:** with one recent task and several old ones, the recent task is the
        top.
      - **Fail-first:** two tasks with equal progress scores give the same progress
        `top` on repeated runs, the lower task number.

## Plan Review — requirements

Plan revision reviewed: `7cd17b050ef0d689833a2bb230feb8ece2c70e12`
Run key: `7cd17b050ef0-1790521841`

### Security Review

**State**: findings

Summary: the new Status-value clamp is a control-character denylist, so any printable instruction-shaped or bidi-override text of any length in a phase file is still echoed into model-visible validate output, and the value and path are also repeated in the violation's fix text, which the requirement does not name

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/plan-reviews/requirements/7cd17b050ef0-1790521841/security.md`

### Best-Practice Review

**State**: findings

Summary: two acceptance tests are declared fail-first but partly pass on the pre-fix code — the one-recent-task recency case and the ordinary invalid-Status-shown-verbatim case — so mark them as guards as the plan already does elsewhere

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/plan-reviews/requirements/7cd17b050ef0-1790521841/best-practice.md`

### Improvements Review

**State**: findings

Summary: the new Status-value clamp is a third, Workflow-private rule beside SubtaskGate's weaker one — define it once beside clamp_name; the recency fix excludes zero scores but still breaks non-zero rounded ties by hash order, so reword it or add a tie-break; the escape-sequence tests need not repeat every case at both depths

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/plan-reviews/requirements/7cd17b050ef0-1790521841/improvements.md`

### Robustness Review

**State**: findings

Summary: recency fix drops only zero-score ties, so equal positive rounded scores still pick a hash-random top; unsafe-path placeholder is ambiguous whole-path vs per-segment and can make Status violations indistinguishable; "non-printable" Status-value rule admits bidi overrides and unbounded length and is tested only with ESC

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/plan-reviews/requirements/7cd17b050ef0-1790521841/robustness.md`

### Misalignment Review

**State**: findings

Summary: the new Status-value clamp defines its own printable rule and placeholder instead of reusing the existing [[:print:]] withhold idiom in cwf-manage and its '(withheld)' / '(unprintable task path)' placeholders, inviting a fourth predicate; the scope-decision count still says three but lists four

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/plan-reviews/requirements/7cd17b050ef0-1790521841/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR8 and NFR1–NFR4 met; every AC has a named passing test.

## Lessons Learned
- Re-running requirements after a scope widening kept FR7/FR8 traceable to tests.
