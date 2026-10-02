# validation and remaining walker sites - Requirements
**Task**: 289.4 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.4-validation-and-remaining-walker-sites
- **Template Version**: 2.1
- **Reviewers launched**: security,robustness,improvements,misalignment,best-practice

## Goal
Define functional and non-functional specifications for validation and remaining walker sites.

`validate` reports each unreadable directory once and reads no linked phase file; the
remaining sites stop reading "unreadable" as "missing" or "empty" and stop printing
raw values; a check stops new hand-written walkers.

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

## Inherited from the parent
The parent's `b-` (FR1, FR3, FR5–FR8, FR10, NFR3) and its `c-` D10–D12 are binding.
The FRs below restate those parent FRs for this subtask's sites; they add nothing to
them except where marked. The parent's prohibitions are restated in full under
Constraints.

**Sites** (parent `b-` subtask mapping, line numbers re-read at `5e7508ae`):
- `CWF::Validate::Workflow`: the top-level `opendir` loop (`:92-110`) and the inline
  root resolution (`:126-131`);
- `CWF::Validate::Consistency`: its own recursion (`_collect_nodes`, `:93-141`), its
  violations (`:66-69`, `:176-193`) and its copy of the unreadable wording
  (`:133-138`);
- `-d` pre-gates: `PhaseSetHistory.pm:111` (`$base`) and `:167` (`$git_root`),
  `TaskLayout.pm:451`, `TaskContextInference.pm:506,532,546`,
  `record-phase-sets:74`;
- `CWF::TaskContextInference`: its output (`format_output`, `:259-271`, and the
  verbose breakdown, `:600-601`) and its phase-file walker. 289.2 moved
  `_infer_workflow_step`'s reads onto `read_regular`; `_get_dir_max_mtime`
  (`:504-524`) still lists by hand and takes a symlink's target mtime;
- `CWF::Backlog::_scan_task_dirs` and its caller `resolve_task_title_from_dir`
  (`:859-905`);
- `cwf-checkpoint-commit`: `phase_files` (`:294-300`), its two callers (the
  pre-commit check, `:54`, and `next_wf_file` after the commit, `:370`), and
  `phase_files_problem` (`:307-311`).

## Baseline at the 289.3 tip (probed 2026-10-01)
Probed with the validator modules on temp trees (`<scratch>/task-289.4/probe.pl`):

| Case | Today |
|---|---|
| Unreadable (`000`) or unsearchable (`r--`) subtask, or top-level task | Reported **twice**: once by Consistency (label: basename only, `1.1-bugfix-b/`), once by Workflow (label: task path) |
| Unreadable task root | Consistency dies; `cwf-manage` turns that into a CONSISTENCY violation; Workflow reports it too: **twice** |
| Symlinked phase file, top-level task | **Read** by Workflow's top-level loop: the target's Status (`Bogus`) is reported |
| Symlinked phase file, subtask | Not read (Workflow's walker; Consistency's listing) |
| ESC in `**Task**` value or directory slug | Raw ESC in Consistency's `actual` and `fix`; the `file` is an **absolute** path |
| `TaskLayout::compare` under a `000` ancestor | Carps "missing or is not a directory" |

Read from the code, not probed:
- inference prints `task_slug`, `workflow_step` and the verbose breakdown's slug
  unclamped (`TaskContextInference.pm:266-270`, `:600-601`);
- inference's mtime scan follows a symlinked entry to its target
  (`TaskContextInference.pm:517-519`);
- the BACKLOG scan dies with the raw root path on an unreadable root, lists matched
  directory names raw, and its title check quotes a title containing a control byte
  raw (`Backlog.pm:864-865`, `:887`, `:899-902`);
- `phase_files` returns an empty list when it cannot open the task directory, which
  its callers report as "found 0" (`cwf-checkpoint-commit:296`);
  `phase_files_problem` prints the raw absolute task path.

## Functional Requirements
### Core Features
- **FR1 — One unreadable report per directory** (parent FR5, FR8).
  - One `validate` run reports each unreadable or unsearchable task directory
    (subtask, top-level task or the task root) **exactly once**, in one wording and
    one label shape, and exits 1.
  - The label is the task path relative to `implementation-guide/`, clamped; a path
    that fails the clamp is still reported, withheld (parent FR6).
  - Only that directory's subtree is lost: every other check still runs over the rest
    of the tree.
- **FR2 — No symlinked phase file is read** (parent FR1).
  - `validate` reads no symlinked phase file and follows no symlinked directory, at
    every depth, top level included.
  - Task inference reads neither the content nor the metadata (mtime) of a symlinked
    entry in a task directory.
- **FR3 — `validate` keeps its reach** (owner-visible behaviour, made explicit here).
  - No directory `validate` checks today stops being checked, apart from symlinks
    (FR2). That includes digit-led directories that are not task-shaped (`9x-junk`),
    which `t/validate-workflow.t` TC-V3 checks deliberately, and what is beneath them
    (TC-V4's `8x-junk/8x.1-…`). FR1's "exactly once" holds beneath them too.
  - The off-set report, the unrecorded count and the malformed-header count cover the
    same top-level tasks as today.
  - Any loss of reach is an owner decision, raised before f-; it is not a deviation
    recorded in f-.
- **FR4 — A broken tree still stops `validate`** (parent FR3; a guard here). The
  integrity section prints first, then the banner, exit 65. Neither validator turns
  the breach into a violation.
- **FR5 — Nothing unsafe reaches `validate`'s output** (parent FR6). Every value
  Consistency prints (`**Task**` value, file name, directory name, task path, branch,
  task number) is clamped or withheld; no absolute path reaches its violations.
- **FR6 — Inference output is clamped** (parent FR6). No slug, phase step or task
  number printed by `task-context-inference` (plain or verbose) carries a control
  byte; a value that fails its clamp is withheld.
- **FR7 — The BACKLOG scan reports, it does not leak** (parent FR5, FR6).
  - On an unreadable task root it fails with a message that says unreadable, renders
    the path per the diagnostic policy, and writes nothing.
  - Directory names and titles it prints, including in the title check's refusal,
    are clamped or withheld.
- **FR8 — Missing and unreadable are told apart** (parent FR7; the rule is
  `docs/conventions/perl.md`'s: open first, then branch on the errno). At each named
  `-d` pre-gate, under a `000` or `r--` ancestor, the site says or returns
  "unreadable", never "missing" or empty. Removing the gate satisfies this only where
  the open that follows branches on the errno; a gate that stays carries its reason at
  the site.
- **FR9 — A checkpoint commit never reads "unreadable" as "no phase files".**
  - Before the commit: when it cannot read the task directory it fails, names the
    directory, says it is unreadable, and commits nothing.
  - After the commit (`next_wf_file`): it says the directory is unreadable and records
    no anchor; the commit already made stands.
  - Every path the helper prints uses the diagnostic rendering (`diag_path`),
    including the "expected 1 wf file" message.
- **FR10 — The walker guard** (parent NFR3, AC12; parent `c-` D12). A
  `CWF::Validate::PerlConventions` row, run by `cwf-manage validate` and tested in
  `t/validate-perl-conventions.t`, fails on any call to `list_task_dirs(` or
  `read_task_level(` outside `CWF::TaskPath`. There is no exception list until a real
  exception exists; one would be hard-coded, in the `@GRANDFATHERED` idiom, with its
  reason. The row records its residuals: recursion written on `opendir`,
  `File::Find`, `IO::Dir` or `bsd_glob` is not caught.
- **FR11 — Valid trees are unchanged** (parent FR10). On a tree with no symlinks, no
  unreadable directories and no unsafe values, `cwf-manage validate --verbose` and
  `task-context-inference` (plain and verbose) give byte-identical stdout, stderr and
  exit codes, order included. The one exception is a Consistency violation's `file`
  and `fix`, which FR5 changes from absolute paths to task paths. *(Amended at the
  implementation-plan review, after c- S4 found the two in conflict.)*

### User Stories
- **As a** CwF user **I want** an unreadable directory reported once **so that** the
  count of problems `validate` gives me is the count I have to fix.
- **As a** model reading `validate` or inference output **I want** every value clamped
  or withheld **so that** a crafted name or field cannot plant control bytes in my
  context.

## Non-Functional Requirements
### Performance (NFR1)
- No numeric gate. g- records the median of 3 wall times for `cwf-manage validate`
  under both `.cwf/` versions (parent AC11), and explains any noticeable change.

### Usability (NFR2)
- The unreadable wording is `validate`'s existing one ("Cannot read task directory
  … — its subtree was NOT validated. …"), kept in one place. No new phrasing for FR7,
  FR8 or FR9 where an existing message already says the same thing; the design names
  the symbol it reuses.

### Maintainability (NFR3)
- After this subtask, nothing under `.cwf/` outside `CWF::TaskPath` recurses into task
  directories by hand (parent NFR3). FR10 keeps it that way.
- Texts that FR10 or this subtask's changes make false are amended, not added to:
  - `docs/conventions/perl.md`: the passage naming `list_task_dirs` as the enumerator
    to use (`:56`); the one naming `Validate::Workflow`'s top-level loop as a
    sanctioned hand-rolled site (`:83-84`), which this subtask deletes; the `-d`
    paragraph (`:91-99`), if FR8 keeps a gate at a non-allocating site; plus FR10's
    row and its residuals;
  - `PerlConventions` row 6's fix text (`:320-322`), which tells authors to use
    `list_task_dirs`.

### Security (NFR4)
- Covered by FR2, FR5, FR6 and FR7. These outputs reach agent context; the clamps make
  them terminal-safe, not inert to a model (parent NFR4, unchanged).

### Reliability (NFR5)
- Covered by FR1, FR4, FR8 and FR9: a report names what it could not read, and a
  decision never treats unreadable as empty.

## Constraints
- **Parent prohibitions** (restated in full):
  - `walk_task_tree` never follows symlinks, stays read-only, and gains no option or
    contract change for this task. A contract change would be a parent-level
    decision.
  - No third output policy is added. Report text uses `CWF::TaskLayout`'s
    `clamp_name`, `clamp_task_path` and `clamp_status_value`, unchanged. A
    diagnostic that must name a path uses the existing diagnostic rendering
    (`diag_path`).
  - A broken-tree failure is never turned into a warning or a violation.
- Core Perl only; POSIX; `use utf8;`.
- Every changed hash-tracked file gets its `sha256` refreshed in the same commit.
- No commits on the parent branch while 289.4 is open; it merges back ff-only.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes: validation, the `-d` gates, output
      clamps, the guard.
- [ ] **Risk**: high-risk parts to isolate? No: each site is small, and FR11 is guarded
      by captured literals.
- [ ] **Independence**: separable parts? Not usefully; they share fixtures and AC10.

One signal. No decomposition: this is already the parent's last walker family.

## Acceptance Criteria
Each AC is proven by a test that fails before the fix and passes after, unless it is
marked as a guard. Permission cases skip where permissions are not enforced
(`permissions_enforced`).
- [ ] **AC1 (FR1)**: `000` and, separately, `r--` on a subtask, on a top-level task and
      on the task root: one `validate` run (the `cwf-manage` path, so both validators
      run) prints exactly one unreadable violation for it, and exits 1. A directory
      named with an ESC byte is still reported once, withheld.
- [ ] **AC2 (FR2)**: a top-level and a subtask phase file symlinked to a file carrying
      an invalid Status and a mismatched `**Task**`: neither value reaches `validate`'s
      output. (Subtask case: guard.) A task directory holding a symlink whose target's
      mtime is newest: inference's answer is the one it gives without the link.
- [ ] **AC3 (FR3, guard)**: TC-V3's tree (`1-x/9x-junk/…`) and every existing
      `t/validate-workflow.t` and `t/validate-consistency.t` case pass unchanged,
      except `t/validate-consistency.t` TC-20/21, which assert Consistency's own
      unreadable violation and fatal root: the double report FR1 removes. An
      unreadable directory under `8x-junk/` is reported exactly once. *(Amended at the
      implementation-plan review: the first wording contradicted FR1.)*
- [ ] **AC4 (FR4, guard)**: parent AC3's `validate` case re-run: a broken tree with a
      tampered hashed file prints the integrity violation, then the banner, exit 65.
- [ ] **AC5 (FR5)**: ESC in a `**Task**` value, a `**Branch**` value and a directory
      slug, each in a tree that makes Consistency report it: no 0x1B in stdout or
      stderr, and no absolute path in any Consistency violation.
- [ ] **AC6 (FR6)**: a conclusive and an inconclusive inference over a task whose slug
      and phase-file name carry an ESC byte, plain and `--verbose`: no 0x1B in output.
- [ ] **AC7 (FR7)**: the BACKLOG title lookup:
      - over an unreadable task root: fails naming it as unreadable, no 0x1B;
      - two matching directories, one with an ESC byte: no 0x1B in the message;
      - one matching directory with an ESC byte in its slug (the title check's
        refusal): no 0x1B in the message.
- [ ] **AC8 (FR8)**: each named site, kept or removed, under a `000` ancestor and
      under an `r--` ancestor, says or returns "unreadable", never "missing" or empty.
- [ ] **AC9 (FR9)**: `cwf-checkpoint-commit`, on a task directory chmod `000`, with an
      ungated phase letter and a task-id whose resolution does not open the target:
      exits non-zero, names it as unreadable, leaves `HEAD` and the index unchanged.
      The test is shown red on the 289.3 tip. A task directory whose slug carries an
      ESC byte: no 0x1B in the "expected 1 wf file" message. The post-commit case
      says unreadable and records no anchor.
- [ ] **AC10 (FR10)**: the row fails on a fixture calling `list_task_dirs(` and one
      calling `read_task_level(` outside `CWF::TaskPath`, and passes on this
      repository. A guard case records that an `opendir` walker is not caught (a
      stated residual).
- [ ] **AC11 (FR11, guard)**: `validate --verbose` literals captured on fixture trees
      from the unchanged code match byte for byte after every commit; inference output
      on a valid tree likewise. This repository's own tree is covered by parent AC10
      (scratch clone, `.cwf/` swapped against 289.1's), with AC11's timings, at this
      tip.

## Open owner decision
- **The BACKLOG title check's character set.** It refuses a title with a C0 control
  byte (`Backlog.pm:899`) but admits 0x7F, C1 and bidi controls, and the title becomes
  a `CHANGELOG.md` heading. Refusing them with `clamp_name`'s rule would stay within
  "no third policy", but widens 289.4 beyond the parent's mapping (the scan's printed
  names). Not folded in; raised at the plan review (security lens).

## Plan Review — requirements

Plan revision reviewed: `a974c5446808ab35286225dd3f0a11e3396c248b`
Run key: `a974c5446808-1790866275`

### Security Review

**State**: findings

Summary: three output paths are left unclamped: the BACKLOG title-check die prints a control-byte slug raw (and a 0x7F/C1 title can reach a CHANGELOG heading), the checkpoint-commit phase-count message prints the raw absolute task path, and the inference mtime walker still follows symlinks without a stated residual

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/plan-reviews/requirements/a974c5446808-1790866275/security.md`

### Best-Practice Review

**State**: no findings

Summary: requirements match the Perl and Claude Code sources — unreadable directories fail loudly instead of reading as empty, each fix needs a test that fails first, the new walker check lists every exception with its reason, and clamping is not claimed to make output safe for a model

### Improvements Review

**State**: findings

Summary: guard requirement builds an exception list that will be empty, claims to catch hand-rolled listing the call-shaped check cannot see, and leaves three existing texts still recommending the primitive it forbids

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/plan-reviews/requirements/a974c5446808-1790866275/improvements.md`

### Robustness Review

**State**: findings

Summary: checkpoint-commit unreadable-dir test can pass before the fix; removed -d gates may still read unreadable as empty untested; walker guard cannot catch opendir walkers it claims to; validate reach-loss can be waved through as a deviation

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/plan-reviews/requirements/a974c5446808-1790866275/robustness.md`

### Misalignment Review

**State**: findings

Summary: walker guard specified as a new prove-run check instead of the parent's decided PerlConventions validate row; perl.md amendment misses the deleted Workflow loop and the -d exception rule; inference mtime scan that follows symlinks dropped from scope

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/plan-reviews/requirements/a974c5446808-1790866275/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
AC1–AC11 met (g-). The open owner decision went to a separate BACKLOG entry, "One
heading and field-line character rule, bidi controls included" (`6cb19254`).

## Lessons Learned
The baseline probe at the 289.3 tip made each AC concrete and testable.
