# only copy symlink templates warn on non-symlink - Requirements
**Task**: 262 (bugfix)

## Task Reference
- **Task ID**: internal-262
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/262-only-copy-symlink-templates-warn-on-non-symlink
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Specify what task creation must do when an entry in `.cwf/templates/<type>/` is not a
symlink into the pool: never copy it, and say so on stderr.

Carried from [Goal](a-task-plan.md#goal) — the owner's words, verbatim: "it's important
that we **only ever** copy symlink templates, for non symlink files we should generate a
warning via stderr". **Prohibition restated in full** (not cited, per the preamble's
[Restate or Cite](../../.cwf/docs/skills/workflow-preamble.md#restate-or-cite--writing-a-wf-file-that-carries-an-earlier-decision)
rule): a regular file in a type directory is **never** a template source, under any
condition. There is no fallback that reads it, and no flag that permits it.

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

- **FR1 — Only a symlink into the pool is a template source.** When enumerating
  `.cwf/templates/<type>/`, an entry that would otherwise be treated as a template must
  contribute a file to the created task directory **only** if it is a symlink whose target
  is the corresponding pool file. Anything else — a regular file, a directory, a symlink
  pointing elsewhere — is refused.
  *Acceptance*: for each of a regular file, a directory, and a symlink whose target is
  outside the pool, all named `a-task-plan.md.template`, the created task contains no
  `a-task-plan.md` sourced from that entry.

  Two halves, and they are not the same status:

  - **The `-l` half is preserved behaviour, regression-guarded.** `discover_templates`
    already does `next unless -l $symlink_path` (`template-copier-v2.1:258`). This task
    does not introduce that filter; it makes the invariant observable (FR2) and puts a test
    under it. Design must not spend effort adding a filter that is already there.
  - **The containment half is a proposed widening, and is the owner's to accept.** Four
    review lenses independently raised it. `discover_templates` resolves the target with
    `File::Spec->rel2abs($target, $type_dir)` (`:269`), which is **lexical** — it does not
    canonicalise or resolve `..` — and then checks only `-f` (`:270`). So
    `a-task-plan.md.template -> ../../../../etc/passwd` passes `-l`, passes `-f`, and is
    read and copied into the task with variable substitution applied. The owner's words
    were "only ever copy symlink templates"; that sentence read literally admits this file.
    The Goal's *why* — the pool is the single source of truth — excludes it. **Surfaced as
    a decision, not resolved here**: if the owner declines the widening, FR1's containment
    half is struck and the Goal and NFR2 must stop saying "into the pool", so the
    diagnostic does not claim a check that is not performed.

  Reuse, not restatement: `CWF::Validate::Templates::validate`
  (`.cwf/lib/CWF/Validate/Templates.pm:70-105`) already encodes exactly this predicate —
  `lstat`/`-l` with a `directory` vs `regular file` distinction, then an exact
  `../pool/<name>` target compare whose comment records that it subsumes wrong-basename,
  subdirectory, escape-outside-pool and absolute-target. Design must reuse that rule rather
  than word a new one (see NFR3).

- **FR2 — The refusal is announced on stderr, once per entry.** Each refused entry
  produces exactly **one** diagnostic line on stderr, naming the task type and the entry,
  saying what was found and what was expected, and pointing at the repair.
  *Acceptance*: for a type directory with one offending entry, stderr contains exactly one
  line mentioning that entry; stdout and exit status are unchanged by its presence.
  *Owner's wording is the source*: "generate a warning via stderr".

  - **Repair vocabulary is shared, not invented.** `CWF::Validate::Templates` already emits
    the remediation for this exact condition — "Re-run 'cwf-manage update' to restore
    symlinks, or 'ln -sfn ../pool/$name …'" (`:75`). An operator must get the same
    instruction from creation as from `cwf-manage validate`; two wordings to keep in step
    is a defect, not thoroughness.
  - **The entry name is escaped, not interpolated raw.** See NFR4.

- **FR3 — A warning does not abort creation.** Creation continues and exits with its
  normal status; the operator is told, not stopped. This is the literal reading of
  "warning" in the owner's request and resolves
  [OD-4](a-task-plan.md#open-decisions).

  **Residual consequences, recorded rather than hidden.** The diagnostic is the only signal
  of all three:

  1. The task directory is knowingly missing a phase file.
  2. **A shared library will actively claim that file exists.**
     `CWF::WorkflowFiles::template_phase_entries` (`.cwf/lib/CWF/WorkflowFiles.pm:133`)
     derives the phase set from entry **names** and applies no symlink test at all, so
     status, `CWF::TaskState` and the subtask gate all expect the refused file. This is not
     a missing file that nothing looks for; it is a missing file that the enumerator
     asserts. Extending FR1's rule into the shared enumerator is
     [OD-1](a-task-plan.md#open-decisions) territory and is not taken here — but the
     consequence is stated so design does not discover it as a surprise.
  3. **Refusing the `b-` entry silently disables a second gate.**
     `standing_requirements_preflight` (`template-copier-v2.1:454-463`) returns `undef` as
     a deliberate no-op when `b-requirements-plan.md.template` is absent from the selected
     set, so a refused `b-` entry also switches off standing-requirements injection for
     that task, with no separate signal. See FR6.

  If the owner would rather creation fail, that reverses FR3 and only FR3.

- **FR4 — One enumeration of a type directory, one predicate.** `get_phase_sequence`
  (`template-copier-v2.1:292`) matches `^([a-j])-.*\.template$` with **no** symlink test —
  a second, looser rule over the same directory.

  **Correction to this file's first draft, which asserted the wrong premise.** That draft
  said the looser rule feeds `nextAction`. It does not. `get_phase_sequence` has exactly
  one caller, `compute_next_action` (`:324`), and `compute_next_action` has **no caller
  anywhere in the repository** — verified by grep across `.cwf/` and `t/`. The live
  `nextAction` is computed at `:609` as `name_to_action($templates->[0])`, from the
  `discover_templates` queue, which is already symlink-filtered. So the disagreement has no
  runtime consequence today; what exists is a dead sub pair carrying a stale predicate that
  the next reader will take for live.

  The requirement is therefore about the predicate count, not about `nextAction`: after
  this task, a type directory has **one** enumeration rule in the copier. The cheapest way
  to satisfy it is deletion of the dead pair; the alternative is routing them through the
  shared definition. Adding an `-l` test to `get_phase_sequence` satisfies the letter and
  violates NFR3, and is the answer design must not take.
  *Acceptance*: after the change, no code path in `template-copier-v2.1` decides what
  counts as a phase template by a pattern other than the one FR1 names.

- **FR5 — Well-formed trees are unaffected.** Where every candidate entry is a pool
  symlink — the state of this repository and of every correctly installed consumer — the
  copier's stdout (markdown and `--format=json`), exit status, created file set, and file
  permissions are identical to the pre-change behaviour.
  *Acceptance*: a creation run against the real `.cwf/templates/` tree produces output
  byte-identical to a run of the unchanged script with the same arguments.

- **FR6 — A refusal never disables the standing-requirements gate in silence.** If the
  refused entry is `b-requirements-plan.md.template`, the run must say so distinctly: the
  cost is not only a missing phase file but the loss of standing-requirements injection for
  that task (FR3, residual 3).
  *Acceptance*: refusing the `b-` entry produces a diagnostic that names that consequence,
  distinct from the generic FR2 line.

- **FR7 — There is a floor.** A run in which **no** entry is accepted, or in which the
  `a-` entry is refused, must not report a task as created. FR3's warn-and-continue is a
  trade about one missing phase; it is not a licence to exit 0 over an empty task
  directory, which is exactly the "report a task as created when it is incomplete" failure
  the second user story exists to prevent.
  *Acceptance*: a type directory whose entries are all regular files yields a non-zero exit
  and no claim of success on stdout. Whether a refused `a-` entry alone trips the floor is
  a design decision; the plan requires only that it be decided and stated.

### User Stories
- **As a maintainer whose `cwf-manage update` has left a regular file where a symlink
  belonged**, I want task creation to tell me which entry it refused, so that I can repair
  the tree instead of discovering a missing phase file three phases later.
- **As an agent running `/cwf-new-task`**, I want the refusal on stderr where I will read
  it, so that I do not report a task as created when it is incomplete.

## Non-Functional Requirements
### Performance (NFR1)
**The change must not increase the number of type-directory traversals per run, and should
reduce it where a traversal is redundant.**

Stated as an outcome because the first draft's wording ("must not add a second `opendir`")
was factually wrong and, worse, vetoed FR4. There are already **two** `opendir`s of the
type directory per `nextAction` computation — `discover_templates` (`:247`) and
`get_phase_sequence` (`:298`) — and `discover_templates` is invoked at least twice per run
(`main:714`, `compute_next_action:347`). A rule forbidding a second traversal was satisfied
by doing nothing and forbade FR4's deletion, which *reduces* the count. R4 ranks below
R1–R3; a performance NFR must never veto the correctness FR above it.

### Usability (NFR2)
- The diagnostic must be actionable without reading the source: it names the type, the
  entry, what was found, what was expected, and the repair (FR2).
- **Style is a design decision with two named candidates, not settled here** — this
  supersedes the first draft, which pre-decided it. Both must be weighed:
  - the file's own precedent, `Warning: Overwriting existing file: …` at
    `template-copier-v2.1:645`; and
  - the suite-wide `[CWF] WARNING:` prefix (`security-review-classify:301`,
    `tool-check-seed:280`, `cwf-apply-artefacts:103`, `task-workflow.d/delete:35`).
  The tie-breaker is that BACKLOG.md:830 ("Lift `die_msg` to a Shared `CWF::Common`
  Module") records a decision to migrate `template-copier-v2.1`'s remaining
  `print STDERR "Error: …"` blocks onto the `[CWF]`-prefixed helper. Adding a new bare
  `Warning:` line adds one more site to that migration. Design chooses knowingly.
  This is [OD-5](a-task-plan.md#open-decisions), still open.

### Maintainability (NFR3)
- **R3 applies with force here, and it is the governing requirement of this task.** The
  underlying defect is that several sites disagree about what a phase entry is — the
  condition `.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks" records as
  this abstraction's live leak: "the type directories have four readers, and they do not
  agree", and the invariant is "*documented*, not enforced at creation time". This task
  moves enforcement onto the creation path. Adding a further separately-worded predicate
  would satisfy FR1 while making the leak worse, and is prohibited: any new predicate must
  be argued against reusing `CWF::Validate::Templates`' existing rule and
  `CWF::WorkflowFiles::phase_entry_name`.
  When the leak closes, that abstraction file's leak text must be updated in the same
  change — a closed leak left documented as open is a stale record.
- **Reuse the existing escaper, do not write a third.**
  `CWF::Validate::Templates::_escape` (`.cwf/lib/CWF/Validate/Templates.pm:116-120`) was
  written for this exact template-tree case, with its reasoning recorded at `:111-115`. It
  is private today; promoting it to `CWF::Common` or exporting it in place are both
  acceptable, a fresh copy of the regex is not. The copier already `use`s the `.cwf/lib`
  tree (`:36`) and already imports `CWF::Common`, so the dependency costs nothing new.
- **Reuse the existing test fixture.** `t/template-copier-standing-requirements.t:57-68`
  already has `make_repo`, which copies the live `.cwf` tree into a `File::Temp` tempdir
  preserving the relative `../pool/<name>` symlinks, and `:348-351` already performs the
  analogous "remove the type's `b-` symlink" manipulation. The requirement is that the
  refusal path is exercised against a **synthetic** tree, never the repository's own
  `.cwf/templates/`; `make_repo` is the named mechanism.
- **The new diagnostic must be documented where the copier's other diagnostics are.** It is
  the sole signal that a phase file is missing (FR3), which makes it a stable interface
  rather than an incidental string. If the script has no such catalogue, design must say so
  explicitly and record that documenting it is out of scope — not leave the question
  unasked.

### Security (NFR4)
Threat categories FR4(a–e) apply. Three specifics:

- **The entry name is an injection carrier into an agent-read stream (FR4(c)).**
  `readdir` returns whatever the filesystem holds, including newlines, control characters
  and ANSI escapes. FR2's diagnostic goes to stderr, and per the second user story the
  reader is the **agent** running `/cwf-new-task`, not a human tail. An entry named
  `evil\na-task-plan.md.template` would otherwise emit as two lines. The name must be
  escaped through the routine NFR3 names, never interpolated raw, and the diagnostic must
  remain exactly one line. Note the deliberate tension: CwF's usual answer to a hostile
  string reaching an agent-read diagnostic is *never echo it*, but FR2 and NFR2 require the
  name or the operator cannot repair the tree. Escaping is therefore the whole of the
  mitigation, which is why it is a requirement and not an implementation note.
- **Containment is the trust boundary, not `-l`** — argued in FR1, and the reason the
  widening is proposed. `rel2abs` (`:269`) is lexical; if design adds a containment check it
  must apply to the path that is actually `open`ed (`:598`), not to a further, separate
  resolution.
  **Accepted and stated, not fixed**: `-l` (`:258`), `readlink` (`:262`), `-f` (`:270`) and
  `open` (`:598`) are four resolutions of the same path, so the check is check-then-use. In
  a developer-owned tree, with a same-uid attacker who has better routes, this is accepted;
  it is recorded so a later reader does not read the silence as an oversight.
- **Nothing is loosened.** The existing `exit 2` paths for an unreadable symlink (`:262-266`)
  and a broken symlink (`:270-275`) must remain exactly as they are. Note the asymmetry this
  freezes, and it is **intended**: a *broken* symlink hard-fails, while a *regular file* —
  arguably the more serious tree defect, and this task's own subject — warns and continues.
  The asymmetry follows from the owner's choice of "warning" (FR3) and from the rule that
  this task tightens without loosening. It is named here so it does not read at design as an
  oversight.

### Reliability (NFR5)
- No partial-write regression: the atomic temp-file + `rename` behaviour in
  `copy_templates` is untouched.
- The change must be idempotent with respect to re-running creation over an existing task
  directory; the existing overwrite-warning behaviour is unchanged.

## Constraints
- **Perl, core modules only**; POSIX-portable, macOS system perl. `use utf8;` present.
- `template-copier-v2.1` is registered in `.cwf/security/script-hashes.json` with a
  recorded permission **ceiling**. After editing, restore the recorded mode (not a bumped
  one) and update the hash through the sanctioned path.
- The copier is the live `/cwf-new-task` path for this repository; a regression blocks all
  subsequent CwF work, including the task that would repair it.
- `template-copier-v2.0` carries a byte-identical `discover_templates` but has no reachable
  caller ([OD-2](a-task-plan.md#open-decisions)) — in scope only if design says so. Its
  reachability is not an open research question: BACKLOG.md:8993
  ("`CWF::TemplateCopier::Core` is dead production code with a live test suite") and
  BACKLOG.md:7709 (three implementations per versioned helper) already hold it. Design
  cites those rather than re-deriving.

### Recorded deviation from the originating backlog entry

BACKLOG.md:8969-8981 states this defect's fix as **two** things and says explicitly that
*"the second is the one that closes the defect"*: filter `discover_templates`' a–j
candidates through `CWF::WorkflowFiles::phase_entry_name` and take the existing `exit 2`
posture. That is [OD-1](a-task-plan.md#open-decisions), and this requirements set does
**not** include it.

This is recorded as a **departure from the entry's own stated fix**, not merely as a
deferred question — the distinction matters because a deferred question reads as
undecided, while this is a narrowing of a recorded plan. The grounds: the owner's request
named the `-l` direction only, and the goal is owner-owned. The same entry closes with
"Both copier listers are untouched and both are this item's work", so the entry survives
this task and must not be retired by it.

**This is the review at which the plan asks the owner to reopen it.** Folding OD-1 in would
also subsume FR4 — one shared predicate would make the copier's internal readers agree by
construction — so the two are cheaper together than in sequence.

- Also out of scope unless the owner reopens it: the duplicate-letter invariant
  ([OD-3](a-task-plan.md#open-decisions)). FR4 is *not* OD-1 — FR4 reduces the copier's own
  predicate count; OD-1 is about agreeing with `CWF::WorkflowFiles::phase_entry_name`.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? — No. Seven FRs, all over `discover_templates` and its two dead
      neighbours in one script, plus tests.
- [ ] **People**: >2 people? — No.
- [ ] **Complexity**: 3+ distinct concerns? — **Borderline, and it moved.** FR1–FR4 remain
      one concern (what counts as a template entry). FR6/FR7 added a second: what a refusal
      costs downstream. The containment widening in FR1 would be a third if accepted. Not
      yet triggered, but no longer comfortably clear.
- [ ] **Risk**: high-risk components needing isolation? — No. High-consequence path, low
      uncertainty; FR5 + AC11 are the guards, not a subtask.
- [ ] **Independence**: separable parts? — The deferred OD-1/OD-2/OD-3, and the containment
      widening, which is separable by construction (it is a distinct predicate over the same
      entry).

**Verdict**: 0 signals firing, 1 approaching. No decomposition **as scoped**, unchanged
from [Decomposition Check](a-task-plan.md#decomposition-check) — but if the owner accepts
both the containment widening and OD-1, Complexity and Independence trip together and this
verdict must be revisited before design closes.

## Acceptance Criteria

- [ ] **AC1** (FR1, FR2): for **each** non-symlink shape a type directory can hold — a
      regular file, and a **directory** named `a-task-plan.md.template` (which passes the
      existing `^([a-j])-.*\.template$` match and is neither) — the created task contains no
      file from that entry, and stderr carries **exactly one** line naming the type, the
      entry, what was found and the repair.
- [ ] **AC2** (FR1, containment half — **only if the owner accepts the widening**): a
      symlink whose target resolves outside `.cwf/templates/pool/` is refused on the same
      terms, including a target reached by `..` traversal, which `rel2abs` does not resolve.
- [ ] **AC3** (FR3): a run with one offending entry exits with the status it would have had
      if that entry were absent.
- [ ] **AC4** (FR4): after the change, no code path in `template-copier-v2.1` decides what
      counts as a phase template by a pattern other than the one FR1 names — asserted by
      inspection recorded in the design/exec record, since a dead-code property has no
      runtime observation.
- [ ] **AC5** (FR5): a run against the repository's real templates produces stdout, exit
      status, **created file set and file permissions** identical to the unchanged script,
      in both markdown and JSON form. (The first draft's version asserted only the first two
      and was narrower than the FR it served.)
- [ ] **AC6** (FR6): refusing the `b-` entry produces a diagnostic naming the loss of
      standing-requirements injection, distinct from the generic FR2 line.
- [ ] **AC7** (FR7): a type directory whose entries are all non-symlinks yields a non-zero
      exit and no success claim on stdout.
- [ ] **AC8** (NFR4): a type directory holding an entry whose name carries a newline and a
      control character yields **exactly one** stderr line, with the name escaped rather
      than emitted raw.
- [ ] **AC9** (NFR4): the pre-existing `exit 2` paths for an unreadable symlink and a broken
      symlink still fire, unchanged.
- [ ] **AC10** (NFR3): AC1–AC3 and AC6–AC9 are asserted by tests under `t/` built on the
      existing `make_repo` fixture against a synthetic tree, and `prove -r t/` is green.
- [ ] **AC11** (NFR3, red-before-green): each new test in AC10 is demonstrated to **fail**
      against the unmodified `template-copier-v2.1` before the fix lands, and the
      demonstration is recorded. A bugfix test that passes before the fix is testing the
      wrong thing — and FR4 in particular is easy to assert in a way that passes today.

## Plan Review — requirements

Plan revision reviewed: `33971832f5387b378ffe4837720d817280493c5f`
Run key: `33971832f538`

### Security Review

**State**: findings

Summary: FR1 stops at "is a symlink" while the prose promises "into the pool" — no containment requirement, and rel2abs at :269 does not resolve ".." so an escaping target is read and copied; separately NFR4's injection clause has no AC and the readdir-supplied entry name reaches an agent-read stderr sink unescaped.

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/requirements/33971832f538/security.md`

### Robustness Review

**State**: findings

Summary: FR4/AC3 rest on a false premise (get_phase_sequence and compute_next_action are dead code; nextAction comes from the already-filtered queue at :609); NFR1 bans the fix it needs and inverts R4; FR3 has no floor and hides that refusing the b-entry disables the standing-requirements gate; NFR4 and FR5 have no matching ACs.

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/requirements/33971832f538/robustness.md`

### Improvements Review

**State**: findings

Summary: the copier's second, symlink-blind scan of a type directory has one caller that already re-enumerates the same directory, so deleting it makes the two phase-set readers agree by construction instead of adding a fifth entry rule

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/requirements/33971832f538/improvements.md`

### Misalignment Review

**State**: findings

Summary: Descopes the backlog's stated closing fix without recording the deviation; FR4 invents a predicate instead of reusing CWF::WorkflowFiles::phase_entry_name; FR1 leaves the shared enumerator asserting the refused file; FR2/NFR4 reinvent CWF::Validate::Templates' existing diagnostic and escaping; NFR2 picks a style the suite and a backlog item are migrating away from; the central-template-pool abstraction it repairs is never cited.

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/requirements/33971832f538/misalignment.md`

### Best-Practice Review

**State**: findings

Summary: Three actionable gaps against the Perl best-practice set — the new diagnostic is undocumented (PBP 178/190), AC6 omits the red-before-green requirement (PBP 234/232), and AC1 pins one non-symlink shape while FR1 and the Goal disagree on whether the pool target is in scope (PBP 233).

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/requirements/33971832f538/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
AC1–AC11 all covered; AC2 was run rather than deferred (TC-4/TC-5), and AC4 by recorded
inspection, a dead-code property having no runtime observation. AC9's frozen exit-status
behaviour survived unchanged. NFR1 was answered by parity rather than by a benchmark, NFR3 by
a negative net production line count, NFR5 structurally (the floor sits before
`copy_templates`' `make_path`).

NFR4 needed **two rounds**: the implementation-exec escaping fix covered the reported path,
and the testing-exec reviewer found `$type` still raw in all three `fix` strings.

## Lessons Learned
Two requirements did work disproportionate to their length.

**FR5 (the well-formed tree is byte-identical)** turned into the task's regression harness.
Because it was stated as an observable differential rather than an intention, it could be
re-run after every single change — including after each escaping fix — which is what turned
"`_escape` is a no-op on the real type names" into an observation instead of an assertion.

**NFR3 (no surface without a caller)** killed a planned fixture extension at planning time,
before it cost anything. A non-functional requirement that can delete work is worth more than
one that only describes it.

The requirement this phase did *not* state, and should have: that a refusal's consequences
outlive the refusal. A task created against a broken tree is missing a phase file permanently,
and `template_phase_entries` still counts it. That was found by a robustness reviewer at exec,
not here.
