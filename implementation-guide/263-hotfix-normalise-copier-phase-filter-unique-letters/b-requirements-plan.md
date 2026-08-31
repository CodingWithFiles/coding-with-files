# Normalise copier phase filter, unique letters - Requirements
**Task**: 263 (hotfix)

## Task Reference
- **Task ID**: internal-263
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/263-normalise-copier-phase-filter-unique-letters
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Normalise copier phase filter, unique letters.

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

## Correction to the request's premise (read first)

The request quotes the backlog's divergence table: *"today the copier accepts
`.template$`, so `a-task_plan.md.template` gets written into a new task while the
enumerator's `\A([a-j]-[a-z-]+)\.md\.template\z` drops it."*

**That premise is stale.** Task 262 routed the copier's per-entry gate through
`CWF::Validate::Templates::classify_entry`, whose first check is
`phase_entry_name` (`.cwf/lib/CWF/Validate/Templates.pm:108`). A `a-task_plan.md.template` today is
*refused* with a warning and is not written into the task. The outcome divergence
the sentence describes was closed one task ago; the backlog table was written
before that and never revised.

What genuinely remains is narrower, and still worth fixing:

- The copier holds a **second, looser pattern** of its own —
  `next unless $file =~ /\.template$/`
  (`.cwf/scripts/command-helpers/template-copier-v2.1:270`). It no longer disagrees
  with the shared definition about *validity*, but it is a second place that decides
  which entries are looked at, and it is the surface that has drifted twice. Removing
  it is what "normalise the copier" can still buy. Two further restatements of the
  same suffix sit downstream at `:425` and `:569-570`, deriving the destination name
  by stripping `.md.template` — the exact fact `phase_entry_name` already returns.
- The divergence now runs the **other way**. `cwf-manage validate` reports a stray
  `README` in a type directory as an `entry-name` violation; the copier's prefilter
  drops it without a word (pinned, today, by `t/template-copier-symlink-refusal.t`
  TC-9). Two tools, same directory, opposite verdicts.
- The **duplicate-letter invariant** is unenforced anywhere. That part of the request
  stands exactly as written.

FR1 is therefore scoped to the pattern's *removal from the copier*, not to a
behaviour change on a mis-named entry — there is no longer one to make.

### A second correction, from plan review

The first draft of FR5 justified itself by citing
`.cwf/scripts/command-helpers/security-review-changeset:775` — "Letter ordering IS
the array index" — and treated a duplicate letter as corrupting that arithmetic.
**Checked against the code: it does not.** All three consumers of that ordering select
by *full filename*, not by letter: `resolve_wf_step_file:788`
(`grep { /\A[a-j]-\Q$step\E\.md\z/ }`), `later_or_current_wf_files:899` and
`earlier_wf_files:913` (both `grep { $files->[$_] eq $name }`). A duplicate letter with
distinct slugs still resolves every name correctly; the only effect is one extra file
falling inside a slice boundary. The comment's real claim is the narrower one it also
makes — that there is no second step→letter map to drift — and that stays true either
way.

The collision is still worth refusing at task creation (FR3): a task whose phase order
was decided by slug is not a task anyone asked for. But FR5's remedy has been changed
on the strength of a stronger finding — see FR5 and OD-6.

## Functional Requirements
### Core Features
- **FR1 — One place decides what a phase template entry is.** The v2.1 copier must
  contain no regex matched against a directory entry name, and must not re-derive a
  destination filename by stripping the suffix. Every entry of `.cwf/templates/<type>/`
  other than `.` and `..` is submitted to `CWF::Validate::Templates::classify_entry`,
  exactly as `CWF::Validate::Templates::validate` does
  (`.cwf/lib/CWF/Validate/Templates.pm:42-47`), and the shared
  `CWF::WorkflowFiles::phase_entry_name` is the only definition either reaches.
  - **AC1.1**: `discover_templates` contains no regex bound against a `readdir` name,
    and the destination name comes from `phase_entry_name`'s return value carried on
    the discovered-template hashref — not from
    `.cwf/scripts/command-helpers/template-copier-v2.1:425` or `:569-570`, both of
    which are deleted.
  - **AC1.2**: For a type in `CWF::WorkflowFiles::supported_types()`, the copier and
    `cwf-manage validate` reach the **same classification verdict for every entry**.
    Two documented exceptions, which are not verdict disagreements: the copier
    additionally hard-exits on a dangling `../pool/<name>` link
    (`.cwf/scripts/command-helpers/template-copier-v2.1:333-338`, TC-3) that `classify_entry` calls clean; and a
    type present in `cwf-project.json`'s `supported-task-types` but absent from the
    hardcoded `supported_types()` (`.cwf/lib/CWF/WorkflowFiles.pm:67`) is copier-visible
    and validate-invisible.
  - **AC1.3**: The configured-but-unsupported type case above is stated in the design
    as a known asymmetry, or closed. It must not be discovered at implementation.
- **FR2 — A non-phase entry is refused, not skipped.** A file in a type directory that
  is not a phase template produces the same refusal warning as any other invalid entry,
  naming the entry, and is left out of the task. This inverts TC-9's current
  preservation assertion; see the Open Decisions resolution below.
  - **AC2.1**: A type directory containing a valid phase set plus one `README` creates
    the task successfully, and the warning set contains **exactly one line naming
    `README` and no line naming any other entry**. Not a total line count: the refusal
    path legitimately emits a second consequence line for the `b-` template
    (`.cwf/scripts/command-helpers/template-copier-v2.1:313-315`, pinned by TC-8).
  - **AC2.2**: No task file is created for the refused entry.
  - **AC2.3**: Dotfiles and subdirectories are covered explicitly. Per OD-7 they are
    refused like any other non-phase entry, so `.DS_Store`, `.gitkeep`, an editor swap
    file or a subdirectory each produce one refusal line. This is a user-visible change
    on installed projects and is the one respect in which NFR5's "no change for a
    currently-valid tree" means *validate*-clean rather than merely working.
- **FR3 — A duplicate phase letter is fatal to task creation.** If two or more entries
  in one type directory share the captured `[a-j]` letter, the copier refuses to create
  the task: `[CWF] ERROR:` on stderr, non-zero exit, and no task directory created.
  - **AC3.1**: A type directory holding both `d-implementation-plan.md.template` and
    `d-alternate-plan.md.template` exits non-zero.
  - **AC3.2**: The message names the letter and **every** colliding entry, not just
    two. Where several letters collide in one directory, the specified behaviour for
    one-message-versus-many is stated in the design and tested.
  - **AC3.3**: The check runs **in `discover_templates`, before
    `standing_requirements_preflight` and before `copy_templates` calls `make_path`** —
    a position, not an outcome. Nothing is written into `$dest` and no task directory
    is created. Stated positionally because `-d $dest` alone is satisfiable by writing
    and then deleting, and because `$dest` may legitimately pre-exist
    (`.cwf/scripts/command-helpers/template-copier-v2.1:556-558` creates it only `unless -d`).
  - **AC3.4**: The change introduces **no recursive-delete call**. The script has no
    `rmtree`/`remove_tree` today and must still have none; `$dest` is built from a
    user-supplied slug.
  - **AC3.5**: The collision is grouped over **the entry names that pass
    `phase_entry_name`, independent of symlink validity** — the same input set FR4 and
    FR5 use (FR6). A valid `d-` symlink beside a regular file named
    `d-alternate-plan.md.template` is therefore a collision in *all three* tools, not a
    refusal in one and a collision in another.
- **FR4 — The same collision is visible before task creation.** `cwf-manage validate`
  reports a duplicate phase letter as a violation, so the condition is discoverable by
  the tool whose job is discovering it rather than only at the moment a task fails.
  - **AC4.1**: `cwf-manage validate` against a tree with a duplicate letter reports a
    `TEMPLATES` violation naming the letter and every colliding entry, grouped over the
    same input set as AC3.5.
  - **AC4.2**: It reports no such violation against the real repository tree.
- **FR5 — The phase-set enumerator says so, and still returns the set.**
  `CWF::WorkflowFiles::template_phase_entries` must not hand out a colliding set
  *silently*; on a collision it `carp`s and **returns the full sorted set unchanged**.
  - **AC5.1**: On a colliding directory the enumerator emits one diagnostic and returns
    every phase name it derived — it does **not** return an empty list.
  - **AC5.2**: The reason, which is the finding this requirement was rewritten on. An
    empty return reaches `get_workflow_files` (`.cwf/lib/CWF/WorkflowFiles/V21.pm:83`) →
    `expected_files` (`.cwf/lib/CWF/TaskState.pm:308`) → `_blocking_phases`
    (`.cwf/lib/CWF/SubtaskGate.pm:180`), which iterates the expected set and whose own
    comment at `.cwf/lib/CWF/SubtaskGate.pm:175` reads *"Empty list means the child is
    terminal."* An empty phase set therefore makes **every subtask of that type
    vacuously terminal and opens the parent's closure gate**; `state_done`
    (`.cwf/lib/CWF/TaskState.pm:927`) and
    `.cwf/scripts/command-helpers/cwf-checkpoint-commit:259` degrade the same way. One
    hand-edited filesystem entry would disarm the gates. Returning the full set keeps
    today's behaviour — over-strict, never under-strict — and adds only the diagnostic.
  - **AC5.3**: The existing empty-list triggers (missing directory, unreadable
    directory, no phase templates) are unchanged. This requirement adds a diagnostic
    path, it does not add an empty-return path.
  - **AC5.4**: The documented failure contract at `.cwf/lib/CWF/WorkflowFiles.pm:122-130`
    is preserved — `croak` for caller error, the environment arm for everything else,
    implemented as `carp` for the reason given at `:154-157`. A duplicate letter is
    environment.
  - **Note**: `.cwf/lib/CWF/SubtaskGate.pm:175-180`'s "empty means terminal" reading is
    reachable from every existing empty-list trigger too, not only from this one.
    Whether an empty `expected_files` should read as terminal at all is a **wider
    defect than this hotfix** — recorded in `BACKLOG.md` per AC-D rather than fixed
    here.
- **FR6 — The collision rule is written once, over one input set.** FR3, FR4 and FR5
  are three consumers of one predicate over a *set* of entry names. Both the logic and
  the input set must be shared: the predicate takes the names that pass
  `phase_entry_name` and nothing else. `classify_entry` is per-entry and structurally
  cannot see a collision, so this is a new sibling, not an extension of it.
  - **AC6.1**: Exactly one function computes the letter grouping; the three consumers
    differ only in how they report its result.
  - **AC6.2**: Its signature takes **a list of entry names only** — no `$type`, no
    `$dir`. `template_phase_entries` guards `$type` with `croak … /\A[a-z]+\z/`
    (`.cwf/lib/CWF/WorkflowFiles.pm:142`) precisely because it becomes a path component;
    the copier applies no such guard (`validate_task_type` only checks membership in the
    config array). A name-list-only signature keeps that asymmetry out of the new code.
- **FR7 — The new diagnostics are documented where this repo already documents them.**
  - **AC7.1**: The exit-status block at
    `.cwf/scripts/command-helpers/template-copier-v2.1:29-31` is updated. Its
    current vocabulary for exit 2 is "not found … or every entry refused"; a reader
    diagnosing a collision against that text would conclude the template directory was
    missing.
  - **AC7.2**: The new `TEMPLATES` collision violation is recorded wherever
    `cwf-manage`'s violation categories are already listed.

### User Stories
- **As a CwF maintainer** I want the copier and `cwf-manage validate` to agree about
  every entry in a template directory **so that** neither tool's silence can be read as
  the other tool's approval.
- **As a CwF user upgrading an installation** I want a hand-edited template directory
  with two same-letter phases to fail loudly at creation **so that** I do not get a task
  whose phase ordering was decided by alphabetical accident.
- **As a reviewer** I want a task's phase files to be one-per-letter **so that** the
  slice boundaries in `later_or_current_wf_files` and `earlier_wf_files`
  (`.cwf/scripts/command-helpers/security-review-changeset:893-916`) contain the phases
  I expect. *Corrected from the first draft, which claimed those functions do
  letter-to-index arithmetic; they select by full filename, so the exposure is an extra
  file inside a slice, not wrong resolution.*

## Non-Functional Requirements
### Performance (NFR1)
- No additional `stat`/`readlink` per entry beyond what `classify_entry` already
  performs. Widening the loop to every directory entry adds one `classify_entry` call
  per stray file; type directories hold ~8–10 entries, so the cost is unmeasurable.
- The collision check is one pass over an in-memory list of ≤10 names. No filesystem
  access of its own.

### Usability (NFR2)
- Every refusal and every error names the offending entry (escaped) and, for a
  collision, the letter and both entries — an operator must be able to act on the
  message without re-deriving which file is at fault.
- Message prefixes follow the existing conventions in the file: `[CWF] WARNING:` via
  `warn_msg` for a refusal, `[CWF] ERROR:` for the fatal floor and the new collision.
- No copy-pasteable shell command may interpolate an untrusted entry name (NFR4).

### Maintainability (NFR3)
- FR6 is the maintainability requirement: one definition of the letter grouping, three
  reporting sites. The task exists because a duplicated pattern drifted.
- Comments explain *why* — in particular why the copier classifies every entry rather
  than pre-filtering, since a future reader's instinct will be to add the prefilter back
  as an optimisation.

### Security (NFR4)
- **Four** untrusted values, not three: the entry name, the symlink target, **and
  `$type`**. `classify_entry` escapes `$type` too, and the comment at
  `.cwf/lib/CWF/Validate/Templates.pm:85-92` says why — it was trusted while `validate`
  was the only caller (`supported_types()`, hardcoded), but the copier sources it from
  `cwf-project.json`'s `supported-task-types`, an arbitrary JSON array. FR4's new
  violation renders a `.cwf/templates/<type>/…` path, so it inherits that carrier and
  must build it from `$safe_type`. A requirement naming three of the four escaped
  inputs is the shape that gets the fourth dropped at implementation.
- `classify_entry`'s `_escape` on `file`/`actual`/`expected` and its no-`fix`-string
  rule for the `entry-name` category must both continue to hold — widening the copier's
  loop means *more* attacker-influenced names now reach the reporting path, not fewer.
  The positional invariant survives the widening: the entry-name gate is
  `classify_entry`'s first check and `return`s (`.cwf/lib/CWF/Validate/Templates.pm:108-112`), so the raw-name
  interpolations at `:118` and `:145` stay unreachable for names outside
  `[a-j]-[a-z-]+\.md\.template`. Widening admits more names to the *escaped* path only.
- The new collision message renders entry names through the same escaping. A raw
  readdir name in a line-oriented report can forge a whole violation record.
- The collision message must contain no `ln -sfn`-style command text: its trigger
  condition (two entries the author chose) does not bound the names involved.
- No new filesystem access outside `.cwf/templates/<type>/`.

### Reliability (NFR5)
- Failure is atomic with respect to the task directory: FR3's refusal leaves nothing on
  disk, matching TC-3 and TC-7. A half-populated task directory is worse than none.
- The existing exit-status vocabulary is preserved: `2` for not-found/refused-set,
  `3` for permission errors. The collision reuses `2` rather than inventing a code, and
  FR7/AC7.1 updates the documented meaning of `2` to match.
- No change to behaviour for a tree that is currently **validate-clean** — see AC-C for
  the task-level gate, and AC2.3 for the one respect in which "currently valid" is
  narrower than "currently working".

## Constraints
- **Perl core modules only**; `use utf8;` in every `.cwf` Perl file.
- `template-copier-v2.0` is **out of scope** and keeps its own pattern by prior
  decision (`.cwf/lib/CWF/WorkflowFiles.pm:99`). FR1 binds the v2.1 path only.
- `## Standing Requirements` above and the `a-task-plan.md` goal are owner-owned.
- Recorded permissions are an **upper bound**: an edited `.cwf` script is restored to
  its *recorded* mode, not a bumped one; `script-hashes.json` is updated through the
  normal route and a mismatch is surfaced, never smoothed.
- Existing behavioural pins may not be weakened to make an implementation pass. TC-9 is
  the one exception and only because the owner resolves OD-1 that way (below).

## Open Decisions — resolution
Carried from `a-task-plan.md`. Each is resolved here with its reason; **OD-1 and OD-2
change or preserve owner-visible behaviour and are flagged for review before exec.**

- **OD-1 — What admits an entry into the copier's loop?** *Resolved: drop the prefilter;
  classify every entry.* The alternative — making `phase_entry_name` the prefilter —
  reintroduces the silent drop Task 262 removed, because the entry-name refusal would
  become unreachable from the copier. Classifying everything is the only option that
  removes the copier's second pattern *and* keeps the refusal, and it makes the copier
  and `cwf-manage validate` agree on the same directory, which is the divergence class
  this whole line of work is closing. **Cost: TC-9's assertion inverts** (a stray file
  now warns). Justified because TC-9's premise — "a non-candidate entry is not a
  violation" — is the divergence: `validate` already calls it one.
- **OD-2 — Warn-and-continue, or `exit`, on a name mismatch?** *Resolved: warn and
  continue; no change.* Task 262 chose this deliberately (AC3, "one bad entry must not
  abort creation"), and the floor at TC-7 already exits 2 when nothing valid survives.
  The request's "raise an error and exit" is attached, in the user's own sentence, to
  *the collision case*, which FR3 makes fatal. Reading it as a reversal of 262 would
  undo a one-task-old decision on an inference.
- **OD-3 — Where does the collision check live?** *Resolved: a new set-level function
  beside `phase_entry_name` in `CWF::WorkflowFiles`*, taking **a list of entry names
  only** (AC6.2) and returning the collisions. It is the module that owns the letter
  definition, and it is already a dependency of both `Validate::Templates` and the
  copier's call path, so no new coupling is created. Exact name is
  `d-implementation-plan.md`'s to fix; the signature is fixed here by AC6.2.
- **OD-4 — What is the letter grouping?** *Resolved: the captured `[a-j]` letter.* The
  request wrote `[a-z]-.*`, but `phase_entry_name` admits only `[a-j]`, and an entry
  outside that range is already refused before any grouping happens. `[a-z]` would
  describe a set that cannot exist.
- **OD-5 — Do TC-4 and TC-5 survive?** *Resolved: yes, they become unconditional.* They
  were provisional on OD-1, which has landed toward `classify_entry` as the sole
  authority; the containment they pin is exactly that authority's behaviour. TC-9 is the
  case that changes, not these.
- **OD-6 — On a collision, does the enumerator return empty or return the set?** *Added
  at plan review; resolved: return the full set, `carp` alongside.* An empty return is
  louder, but it reaches `SubtaskGate::_blocking_phases` where an empty expected set
  means "terminal", converting an over-strict condition into a gate bypass. See AC5.2
  for the trace. The first draft chose empty on a contract argument alone and never
  stated the consequence.
- **OD-7 — Do dotfiles and subdirectories in a type directory warn?** *Added at plan
  review; resolved: yes, they are refused like any other non-phase entry.* The
  alternative — a dotfile carve-out — is a third rule about which entries count,
  reintroducing in the copier exactly what FR1 removes, and it would put the copier back
  out of step with `validate`, which has no such carve-out. Pinned by AC2.3. The shipped
  trees contain no dotfiles, so day-one noise is zero.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: No. Two small edits plus tests.
- [x] **People**: No.
- [x] **Complexity**: Six FRs but one concern — the shared definition of a phase entry
      and its set-level twin. Three consumers, one predicate each.
- [x] **Risk**: Contained by the existing test file, which already pins the behaviour
      most at risk of regression.
- [x] **Independence**: FR3–FR6 depend on FR1's captured letter. Splitting adds a
      handoff for no gain.

**Verdict**: unchanged from `a-task-plan.md` — 0 of 5. Single hotfix.

## Acceptance Criteria
Per-requirement criteria are stated inline above (AC1.1–AC6.1). Task-level gates:
- [ ] **AC-A**: `prove -r t/` green, including the inverted TC-9 and the new
      duplicate-letter cases.
- [ ] **AC-B**: `cwf-manage validate` reports no violations against the real repository
      tree, and the edited script's recorded permissions and hash are consistent.
- [ ] **AC-C**: Creating a task of each of the five supported types produces the same
      file set as before this change, with no new stderr output.
- [ ] **AC-D**: `BACKLOG.md` is correct afterwards: the entry "Task creation silently
      skips a non-symlink template entry" is updated to its true state — including the
      correction that its divergence table describes pre-262 behaviour — and retired
      only if nothing in it remains; and a **new** entry records the wider defect found
      at plan review, that an empty `expected_files` reads as "terminal" in
      `.cwf/lib/CWF/SubtaskGate.pm:175-180` for *every* empty-list trigger, not just a
      collision.
- [ ] **AC-E**: The two places that record the divergence this task closes are refreshed
      in the same commit, since both go stale on landing:
      `.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks" (lines 39-54)
      and the scope comment at `.cwf/lib/CWF/WorkflowFiles.pm:95-102`, which still says
      "two looser readers remain". Task 262 set the precedent by updating the same doc.
      Both files are hash-recorded in `.cwf/security/script-hashes.json`, so
      `.cwf/docs/conventions/hash-updates.md` binds the same commit.

## Plan Review — requirements

Plan revision reviewed: `3e51de8053fffbca858d449c42c1246e2542aa07`
Run key: `3e51de8053ff`

### Security Review

**State**: findings

Summary: FR5's empty-list failure mode makes a duplicate-letter tree open the SubtaskGate (expected_files [] == terminal); NFR4 omits the untrusted $type from its escaping list; AC3.3 is outcome-phrased and invites a new rmtree on a slug-derived path.

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/plan-reviews/requirements/3e51de8053ff/security.md`

### Robustness Review

**State**: findings

Summary: Undefined degradation path for the enumerator's empty-list-on-collision, three divergent input sets behind FR6's "one predicate", and four ACs (1.1, 1.2, 2.1, 3.3) that are unsatisfiable or unmechanisable as written.

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/plan-reviews/requirements/3e51de8053ff/robustness.md`

### Improvements Review

**State**: findings

Summary: Requirements build two things past the goal — a phase-set enumerator that returns empty on a duplicate letter would disarm the status, subtask-gate and checkpoint consumers rather than narrow them, and its cited justification (letter-as-array-index in the changeset builder) is not what that code does, since it selects by filename; the copier and validate are also specified to run the duplicate check over different entry sets, recreating the very tool disagreement the task exists to close; one source-grep acceptance criterion cannot be mechanically settled, and two remaining filename-suffix regexes in the copier could be deleted by reusing the shared name function the change already calls.

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/plan-reviews/requirements/3e51de8053ff/improvements.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/plan-reviews/requirements/3e51de8053ff/misalignment.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/plan-reviews/requirements/3e51de8053ff/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All of FR1–FR6 implemented; AC-A through AC-E met.

- **AC-A**: `prove -r t/` PASS, Files=94, Tests=1657 (from 1604).
- **AC-B**: `.cwf/scripts/cwf-manage validate` OK — sha256 and permissions refreshed in
  the same commits as the sources they cover.
- **AC-C**: five-type creation diff against the pre-change baseline — **empty**.
- **AC-D**: the "silently skips a non-symlink template entry" entry updated to its true
  state; the new `expected_files`-reads-as-terminal entry recorded (BACKLOG.md:9445).
- **AC-E**: both stale records refreshed in-diff —
  `.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks" and the scope
  comment at `.cwf/lib/CWF/WorkflowFiles.pm`, which no longer says "two looser readers
  remain".

## Lessons Learned
The "Correction to the request's premise" section did real work. The request assumed
normalising the filter to `phase_entry_name` was a one-line substitution; it was not,
because the copier had a *second* pattern one layer up that Task 262 had left behind.
Writing the correction down at requirements time meant the design phase started from the
true shape of the problem rather than rediscovering it in implementation.

Stating the acceptance criteria as *task-level gates plus per-requirement inline
criteria* also paid off: AC-E in particular ("both places that record this divergence go
stale on landing") is the kind of obligation that has no natural home in any single FR
and would otherwise have been missed.
