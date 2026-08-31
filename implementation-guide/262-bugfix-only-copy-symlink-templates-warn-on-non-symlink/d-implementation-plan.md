# only copy symlink templates warn on non-symlink - Implementation Plan
**Task**: 262 (bugfix)

## Task Reference
- **Task ID**: internal-262
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/262-only-copy-symlink-templates-warn-on-non-symlink
- **Template Version**: 2.1
- **Review Anchor**: cbc77c10739836cea9d93e3a10b04afabafac95f
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Execute the design: extract the validity rule so both readers share it, delete the dead
second enumerator, and make a refusal audible — without changing what a well-formed tree
produces.

**Prohibition restated in full** (not cited — an exclusion reduced to a pointer reads as
permission): a regular file in `.cwf/templates/<type>/` is **never** a template source. No
fallback reads it, no flag permits it.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

**Ordering is not negotiable here.** AC11 requires each new test to be demonstrated **red**
against the unmodified code before the fix lands. So Step 2 (tests) precedes Step 3
(implementation), and Step 2 ends with a recorded failing run. A bugfix test that passes
before the fix is testing the wrong thing — and D2's deletion in particular is easy to
"cover" with an assertion that was already true.

## Files to Modify

### Primary Changes
- **`.cwf/lib/CWF/Validate/Templates.pm`** — extract the per-entry body of `validate`
  (`:39-106`) into `classify_entry($dir, $type, $name)`; add it to `@EXPORT_OK` (`:27`);
  `validate` becomes `my $v = classify_entry(...); push @violations, $v if $v;`. `_escape`
  stays private and unrenamed. Header `Usage:` block (`:15-18`) gains the new export.

  **Two corrections to the design's Interface Design block, both load-bearing:**

  1. **`fix` is a STRING for `entry-name`, never `undef`.** `c-design-plan.md`'s Interface
     Design says "`undef` for `entry-name`". That is **wrong about the current code**:
     `Templates.pm:64-66` returns a real, deliberately *command-free* sentence ("Remove or
     rename the offending entry in `.cwf/templates/$type/` — it is not a workflow phase
     template and is dropped when the phase set is derived."). The carve-out is *no shell
     command*, not *no fix string*. Implementing `undef` would (a) change `validate`'s
     output and break Step 3's bit-identical checkpoint, and (b) make
     `t/validate-templates.t:240`'s `index($_->{fix}, $raw)` operate on `undef`, returning
     `0` — so the guard that **no fix string interpolates the raw offending name** would
     pass vacuously for every violation. That guard is the regression detector for the exact
     injection this task must not reopen. **Do not implement the design's `undef`.**
  2. **`classify_entry` stats an untrusted path on the violation branch, and this task makes
     that reachable from task creation.** `Templates.pm:93-94` does `-e "$dir/$link"` — only
     when the target is *not* the expected one — to choose between the `pool-name` and
     `target` labels. `-e` follows the chain, so an entry pointing at an absolute path, a
     `..`-traversal, or a hanging automount is stat'd. Today that happens only when someone
     runs `cwf-manage validate`; after this task it happens on every `/cwf-new-task`,
     including the first task created in a freshly cloned or `cwf-manage update`-pulled
     tree. **Kept deliberately** — the label split selects between two different `fix`
     strings the warning prints, and the exposure is existence-only: no open, no read.
     Recorded here because it is new surface added by a step described as pure extraction.
     **This also corrects `c-design-plan.md`'s D1b over-claim**: "no filesystem resolution"
     is true of the *clean* path only.

- **`.cwf/scripts/command-helpers/template-copier-v2.1`** — the five changes in Step 3,
  including the new import (below).

### Supporting Changes
- **`t/validate-templates-classify-entry.t`** — **new**. The `classify_entry` unit case.
  It must be its own file: `t/validate-templates.t:13` is
  `use CWF::Validate::Templates qw(validate);`, so adding `classify_entry` to *that* import
  list would make Exporter **die at import time** against the unmodified module — the file
  would bail before TC-V1 ran, `prove` would report a dubious file rather than a failure
  count, and the AC11 evidence would be unobtainable. Worse, it would destroy the very
  control Step 3 depends on.
- **`t/validate-templates.t`** — **genuinely untouched.** It is the guard that the
  extraction did not alter `validate`, and TC-V2–TC-V5 already assert the record's
  `category`/`file`/`field`/`actual`/`expected`/`fix` and every `field` value. Since D1c
  makes `validate` a push-if-truthy over `classify_entry`, those assertions pin the
  classifier's record one frame up — re-asserting them directly would be the same test
  written twice.
- **`t/template-copier-symlink-refusal.t`** — new. End-to-end copier runs, reusing
  `make_repo`/`run_helper`/`create_task` from
  `t/template-copier-standing-requirements.t:40-129`. **`make_repo` is the mechanism AC10
  and NFR3 name**; an earlier draft of this plan cited `CWFTest::Fixtures` instead, which
  is a *derivation*-test fixture and cannot run the copier at all (it builds
  `$base/templates` with no `.cwf` and no git root).
- **`.cwf/security/script-hashes.json`** — rehash the **three** changed recorded files
  (see Step 5).
- **`.cwf/docs/abstractions/central-template-pool.md`** — narrow the "Where it leaks" first
  bullet (see Step 5). **This file is itself hash-recorded** —
  `script-hashes.json` key `alignment-abstraction-central-template-pool`, `permissions`
  `0444` — so editing it needs `chmod u+w` first and `0444` restored after.

**Not modified**: `t/lib/CWFTest/Fixtures.pm`. An earlier draft extended
`create_templates_tree` with `directories`/`dangling`/`foreign_links`. Dropped: **no test
in this plan can reach it.** Verified this session — its only consumer is
`t/workflowfiles-v21.t` (a name-derivation path D8 records as deliberately symlink-blind),
the copier tests run against a `cp -a` copy of the live tree, and `t/validate-templates.t`
uses its own local `make_fixture` (`:26-33`) rather than importing `CWFTest::Fixtures` at
all. Three options on a shared, hash-adjacent module that nothing calls is the
surface-without-a-caller defect NFR3 exists to prevent — the same shape D2 deletes and D4
declined for `_escape`. The three tree shapes are one-liners on the already-copied tree
(`unlink`+`open`, `make_path`, `symlink`).

- **Deletes**: get_phase_sequence, compute_next_action

## Implementation Steps

### Step 1: Patterns first — read before writing

- [ ] Re-read `CWF::Validate::Templates::validate` `:39-106` in full, including the two
      comment blocks (`:41-48` on the two untrusted inputs, `:95-99` on positional safety).
      Both must survive the move, attached to the code they describe.
- [ ] Re-read `discover_templates` `:238-289` and `main` `:706-722`.
- [ ] Re-read `t/template-copier-standing-requirements.t:40-129` — `make_repo`,
      `run_helper`, `create_task` are the end-to-end harness to reuse, including its
      `--baseline-commit=` + `'0' x 40` trick for a repo with no commit (`:124-126`).

### Step 2: Tests, demonstrated red (AC11)

- [ ] New `t/template-copier-symlink-refusal.t`, reusing `make_repo`/`run_helper`/
      `create_task` from `t/template-copier-standing-requirements.t:40-129` (including its
      `--baseline-commit=` + `'0' x 40` trick for a repo with no commit). A local
      `break_entry($repo, $type, $name, $how)` helper (~10 lines) mutates the copied tree —
      matching the per-file-private-harness pattern the suite already uses. Cases:
      - regular file → refused, one warning, task created without it
      - **directory** named `a-task-plan.md.template` → same
      - **dangling exact-form symlink** → **exit 2, nothing created** (the four-lens finding)
      - foreign-target symlink, and an **absolute**-target symlink → refused
      - unreadable symlink → exit 2 with the *copier's* message, not a module `die`/255
      - all entries bad → exit 2, no destination directory (the floor)
      - `b-` refused → the second, distinct consequence line
      - `README` present in the type dir → **silent**
      - crafted name (newline + control char) → exactly **one** stderr line, escaped
      - name with a shell metacharacter → no `ln -sfn` text emitted
- [ ] New `t/validate-templates-classify-entry.t` — **one** case: bare `return;` in list
      context, i.e. `my @v = classify_entry(...)` on a clean entry must be **empty**, not a
      one-element `(undef)` list. This is the only classifier property not already pinned
      through `validate` by TC-V2–TC-V5, and it is what D1c's "never `return undef`" rests
      on. Record-shape and `field`-value assertions are **not** duplicated here.
- [ ] **Run and record the failures.** `prove -r t/` against the unmodified helpers; write
      the output to
      `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-262/red-run.txt`
      (`mkdir -m 0700 -p` first; EUID-derived per
      `.cwf/docs/conventions/tmp-paths.md`, never `$TMPDIR`) and quote the failing count in
      `f-implementation-exec.md`.
      **Expected shape, stated so a wrong-looking red is not accepted as evidence**: N
      failing assertions in `template-copier-symlink-refusal.t`; a *bail* in
      `validate-templates-classify-entry.t` (fail-by-absence — `classify_entry` is not yet
      exported, which demonstrates nothing about behaviour and is **not** part of the AC11
      evidence); and **`t/validate-templates.t` unchanged and green**. If that last file is
      not green here, the control is broken and Step 3 cannot proceed.

### Step 3: Core implementation

- [ ] **`Templates.pm`**: extract `classify_entry`, keeping the entry-name check as the
      **first** gate with an early return (D1d), and moving the `:95-99` comment with it.
      Return the `_v` record for a violation, bare `return;` for a clean entry.
- [ ] **`Templates.pm`**: `validate`'s loop body becomes the two-line push-if-truthy. Verify
      `t/validate-templates.t` is still green before touching the copier — this is the
      bit-identical checkpoint, and it is cheaper to establish now than to debug later.
- [ ] **Copier**: add the import, **name-scoped**:
      `use CWF::Validate::Templates qw(classify_entry);` with the other `CWF::` imports.
      It must import `classify_entry` **only** — the copier already does
      `use CWF::TaskPath qw(validate get_parent resolve_num)` (`:41`), and
      `CWF::Validate::Templates` exports a `validate` of its own. An unscoped import
      collides. `use lib "$FindBin::Bin/../../lib"` (`:36`) already provides the wiring.
- [ ] **Copier**: `discover_templates` keeps `next unless $file =~ /\.template$/` (`:255`),
      calls `classify_entry` in an `eval`, converts a throw to the copier's own `exit 2`,
      warns via `warn_msg` on a violation record, and on a clean entry performs the existing
      `-f $pool_file` check with its existing `exit 2` before pushing.
      **Use the success-flag `eval` form, not `if ($@)`** — see the Code Changes block. Both
      a clean entry and a thrown error yield `undef` from `eval BLOCK`, so `$@` alone would
      be the sole discriminator between two states that must not be confused.
- [ ] **Copier**: add `warn_msg` beside `die_msg` (`:50-53`). Add FR6's second line when the
      refused entry is `b-requirements-plan.md.template`.

      **The warning's exact shape, pinned here because AC8, D4 and `--format=json` all ride
      on it:** one line, to **STDERR** (as `die_msg` does — stdout must stay parseable for
      `--format=json`), rendering `$v->{file}`, `$v->{actual}` and `$v->{expected}`.
      `$v->{fix}` is **omitted** from the copier's line: FR2's repair guidance is carried by
      naming `cwf-manage validate` as the route, which keeps the raw entry name out of this
      sink entirely and makes Step 2's "no `ln -sfn` text" case hold by construction rather
      than by the entry-name gate holding. `file` and `actual` arrive pre-escaped from
      `_escape`; `expected` is module-authored constant text.
- [ ] **Copier**: add the floor in `main`, after `discover_templates` and **before**
      `standing_requirements_preflight` — `[CWF] ERROR:` + `exit 2` on an empty
      `@templates`.
- [ ] **Copier**: delete `get_phase_sequence` (`:292-313`) and `compute_next_action`
      (`:316-364`); drop `$templates_dir, $task_type` from `copy_templates`' signature
      (`:562`) and from its call site (`:719`).

### Step 4: Green, then verify no regression

- [ ] `prove -r t/` — all green, including the tests that were red in Step 2.
- [ ] **FR5 byte-identical check.** Run the pre-change and post-change scripts against the
      repository's real templates into two destinations under
      `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-262/` (`mkdir -m 0700 -p`;
      EUID-derived per `.cwf/docs/conventions/tmp-paths.md`, never `$TMPDIR`), in both
      markdown and JSON form, and `diff` stdout, exit status, created file list and modes.

      **The pre-change copy must live inside `.cwf/scripts/command-helpers/`, not in the
      scratch dir.** The script does `use lib "$FindBin::Bin/../../lib"` (`:36`), so from a
      scratch directory `$FindBin::Bin` resolves there and `CWF::TaskPath`, `CWF::Common`
      and `CWF::WorkflowFiles` are not found — the "before" run would die at compile time
      and the diff would compare a failure against a success. So:
      `git show HEAD:.cwf/scripts/command-helpers/template-copier-v2.1` into a temporary
      name beside the real one, run, then **delete it in the same step**.
      Deleting it is an instruction, not an assumption: `cwf-manage validate` is
      allowlist-based — it checks only files recorded in `script-hashes.json` and never
      scans for unexpected ones — so a leftover copy would be **invisible** to the gate.

### Step 5: Documentation and integrity

- [ ] Copier header (`:26-30`): exit-2 description gains the refusal floor; add a
      `# Warnings:` line naming the `[CWF] WARNING:` refusal (D7).
- [ ] `Templates.pm` header `Usage:` (`:15-18`): add `classify_entry`.
- [ ] `.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks", first bullet:
      **narrow, do not delete.** It asserts four disagreeing readers. Record that the worked
      example (`a-task_plan.md.template` copied then dropped) is closed because the copier
      now calls `phase_entry_name` via `classify_entry`, and that **two readers survive** —
      `template-copier-v2.0` (deliberate, D6) and `template_phase_entries` (D8, no symlink
      test). Do not write "now enforced": a leak recorded as closed while half of it is open
      stops anyone looking.
- [ ] Rehash the **three** changed recorded files through the sanctioned path, named
      explicitly so none is deferred (`hash-updates.md:10` makes a deferred refresh a
      process error):
      1. `.cwf/lib/CWF/Validate/Templates.pm` — no `permissions` key; stays `0600` like its
         `.pm` siblings.
      2. `.cwf/scripts/command-helpers/template-copier-v2.1` — restore its **recorded** mode
         (a ceiling; a bumped `0700` on a `0500`-recorded script now *fails* validate).
      3. `.cwf/docs/abstractions/central-template-pool.md` — recorded `0444`, so
         `chmod u+w` before editing and restore `0444` after.
- [ ] `cwf-manage validate` → clean.

## Code Changes

### `Templates.pm` — `validate`'s loop body

```perl
# Before (:39-106) — 60+ lines of per-entry logic inline in the type loop
for my $name (@names) {
    my $path = "$dir/$name";
    my $safe = _escape($name);
    ...                                   # entry-name check, lstat, readlink, target compare
    push @violations, _v($rel, 'type', ...);
}

# After — the loop keeps the iteration, the predicate moves out
for my $name (@names) {
    my $v = classify_entry($dir, $type, $name);
    push @violations, $v if $v;
}
```

### Copier — `discover_templates`' entry loop

```perl
# Before (:254-281)
while (my $file = readdir($dh)) {
    next unless $file =~ /\.template$/;
    my $symlink_path = "$type_dir/$file";
    unless (-l $symlink_path) { next; }              # ← the silent skip, the whole bug
    my $target = readlink($symlink_path) or ...exit 2;
    my $pool_file = File::Spec->rel2abs($target, $type_dir);
    unless (-f $pool_file) { ...exit 2 }
    push @templates, { name => $file, pool_file => $pool_file };
}

# After — candidacy here, validity shared, posture here
while (my $file = readdir($dh)) {
    next unless $file =~ /\.template$/;              # candidacy: unchanged, stays local

    # Success-flag form, NOT `my $v = eval {...}; if ($@)`. eval BLOCK returns
    # undef on a throw, and classify_entry returns bare `return;` — also undef —
    # for a CLEAN entry. $@ alone would be the only thing separating "this entry
    # is fine" from "readlink failed", two states that must not be confused.
    my $v;
    my $ok = eval { $v = classify_entry($type_dir, $type, $file); 1 };
    unless ($ok) { my $err = $@; ...exit 2 }         # copier's message and code, not a module die

    if ($v) {
        warn_msg(...);                               # ONE line to STDERR: file, actual, expected
        warn_msg(...) if $file eq 'b-requirements-plan.md.template';
        next;                                        # refused — never copied
    }

    # rel2abs RETAINED. $pool_file is not only tested — it is PRINTED, at :273
    # ("Target: $pool_file (not found)") and :599, both frozen by NFR4/AC9. A
    # concatenated "$type_dir/../pool/$file" names the same file by a different
    # STRING, so those messages would change while the plan called the path
    # unchanged — and Step 4's FR5 diff runs on a well-formed tree, where neither
    # line ever prints, so it could not catch it.
    # Built from the literal "../pool/$file", not from the readlink value: the
    # link is known to be exactly that (classify_entry returned clean), so this
    # is byte-identical to today AND does not re-derive from a target that could
    # have been swapped since.
    my $pool_file = File::Spec->rel2abs("../pool/$file", $type_dir);
    unless (-f $pool_file) { ...exit 2 }             # frozen check AND frozen value
    push @templates, { name => $file, pool_file => $pool_file };
}
```

The `-l` test disappears from the copier not because the check is dropped but because
`classify_entry` now makes it, more completely. `File::Spec` (imported at `:38`) keeps its
only use, so no orphaned import is left behind.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Mechanical-Check Adjudication

`plan-mechanical-check` returned 4 findings. Adjudicated here rather than left for the
reviewer, since three are explained by facts already established in this task:

- **`t/template-copier-symlink-refusal.t` (path-advisory)** — correct: a new file this task
  creates. Not a typo.
- **`t/template-copier-standing-requirements.t:40-129` (path-advisory)** — false positive.
  The file exists and was read this session; the probe does not strip the line-range
  suffix consistently (it also flagged `Templates.pm:39-106`, likewise extant).
- **`get_phase_sequence` / `compute_next_action` still referenced (symbol ×2)** — the only
  **live-code** references are inside `template-copier-v2.1` itself (the definitions plus
  the one internal call), all of which this task deletes. Every other hit is in
  `BACKLOG.md`, `CHANGELOG.md`, or the wf files of Tasks 44, 47, 48 and 261 — *historical
  mentions in past task records*, which `.cwf/docs/dead-code-audit.md` § "Caller categories"
  category 6 names explicitly: "Historical mentions are appearance, not advertisement, and
  not caller-ness." Those files are the archaeological record and must **not** be edited to
  remove the names.

The gate surfaces; it does not block. Recorded so the next reader sees the adjudication and
not just the finding.

## Decomposition Check
- [ ] **Time**: >1 week? — No. Two source files, one fixture extension, one new test file.
- [ ] **People**: >2 people? — No.
- [ ] **Complexity**: 3+ distinct concerns? — No. One extraction, one deletion, one
      diagnostic path. The design collapsed what the requirements phase called "borderline".
- [ ] **Risk**: needs isolation? — No, but Step 3's ordering is the mitigation: `validate`
      is proven unchanged *before* the copier is touched, so a later failure has one cause.
- [ ] **Independence**: separable? — Only the deferred OD-1/OD-3.

**Verdict**: 0 signals. No decomposition.

## Plan Review — implementation

Plan revision reviewed: `196a4a072d15946787c89e6b36009c450fe37af9`
Run key: `196a4a072d15`

All five lenses returned findings. **Two corrected the design, not merely the plan**: the
`fix => undef for 'entry-name'` in `c-design-plan.md`'s Interface Design is wrong about the
current code and must not be implemented, and D1b's "no filesystem resolution" claim is true
only of the clean path. Both are recorded in Files to Modify rather than by editing the
committed design file.

### Security Review

**State**: findings

Summary: Step 3 puts classify_entry on the task-creation path, and its violation branch does `-e "$dir/$link"` on the untrusted symlink target (Templates.pm:93-94) — new attack surface at /cwf-new-task that the plan does not name, and which falsifies the D1b "no filesystem resolution" rationale it carries forward; separately the plan inherits the design's `fix => undef for entry-name` while promising t/validate-templates.t runs unchanged, and implementing `undef` would make `index($_->{fix}, $raw)` at :240 return 0, silently voiding the guard that no fix string interpolates a planted entry name.

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/implementation/196a4a072d15/security.md`

### Robustness Review

**State**: findings

Summary: Five actionable robustness gaps. Step 2's red run cannot produce AC11 evidence — adding classify_entry to t/validate-templates.t's import list bails the file at Exporter import against the unmodified module, and contradicts the plan's own "runs as-is" guard claim; split the unit cases into a new file. Step 5 rehashes "two" .cwf files when three changed ones are hash-registered (central-template-pool.md is entry alignment-abstraction-central-template-pool). The After snippet replaces File::Spec->rel2abs with a literal "$type_dir/../pool/$file" while commenting it "frozen path, unchanged" — same file, different string, and it prints on the broken-symlink error path FR5's well-formed diff never exercises. warn_msg's rendered fields, line count and stream are never specified though AC8, D4's escaping and JSON-stdout parseability all ride on them. Step 4's FR5 comparison is unrunnable as written: git show HEAD:<path> into a scratch dir breaks the script's FindBin-relative `use lib`. Verified sound: the floor's placement (main:714 precedes copy_templates:719) and the copy_templates signature trim (:562 args have no live use once dead compute_next_action goes).

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/implementation/196a4a072d15/robustness.md`

### Improvements Review

**State**: findings

Summary: the plan adds three options to a shared test fixture that none of its own new tests can reach (the copier tests run against a copied live tree, the unit tests use a different local fixture), and duplicates violation-record assertions the existing validator test already makes — dropping both leaves identical coverage with one fewer shared file touched

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/implementation/196a4a072d15/improvements.md`

### Misalignment Review

**State**: findings

Summary: Steps 5 and Files-to-Modify under-count the hash refresh as two files when three recorded entries change (central-template-pool.md is script-hashes.json:101-105 at 0444, needing chmod u+w and restore); the Code Changes sketch drops the copier's only File::Spec->rel2abs use for string concatenation, which alters the broken-symlink "Target:" message AC9 preserves and orphans the use line; no step adds the copier's `use CWF::Validate::Templates qw(classify_entry)` import, which must be name-scoped because CWF::TaskPath already imports a `validate`; and the two new Fixtures options cannot be built on create_templates_tree's existing shape (the pool-file loop creates a file for every name, defeating `dangling`, and an arrayref cannot carry foreign_links' caller-supplied target). Scratch paths are named generically rather than in the tmp-paths form.

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/implementation/196a4a072d15/misalignment.md`

### Best-Practice Review

**State**: findings

Summary: Three findings against the Perl best-practice set; the Go implementation-lens files are Go-mechanics and bind nothing here. (1) t/validate-templates.t is described as the untouched bit-identical control and also given new classify_entry cases in Step 2, so at Step 2's red run its import dies and takes the validate regression assertions with it, leaving Step 3's "still green" checkpoint unrunnable — split the classify_entry cases into their own file (PBP 232/234). (2) The eval snippet makes $@ the sole discriminator between a clean entry and a readlink failure, both of which yield undef; use the success-flag form and capture $@ into a lexical (PBP error-handling drift note, 184) — idiom-hardening, not a live bug. (3) Step 3 rebuilds $pool_file by string concatenation on a path labelled "frozen, unchanged", but $pool_file is printed at :273 and :599 which NFR4/AC9 freeze, and Step 4's FR5 diff runs only against a well-formed tree so it cannot see the change; keep File::Spec->rel2abs (PBP 178). Prior design-lens findings all applied and not re-raised.

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/implementation/196a4a072d15/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five steps executed in order. The plan's two mandates that mattered most both paid off:
the in-task hash refresh (which fired twice, as 15 red assertions across four `cwf-manage`
files, and cleared both times), and the dropping of the `CWFTest::Fixtures` extension once
neither new test could reach it.

Two of the plan's predicted red shapes were wrong, both in the direction of a **larger**
defect than predicted: TC-4's foreign target aborted rather than being copied (`rel2abs`
leaves `..` unresolved), and TC-5's absolute target was **copied into the created task** — the
containment hole in its sharpest form.

## Lessons Learned
Predicting the shape of a red run is worth doing even when the prediction is wrong — arguably
especially then. Both mis-predictions here were discoveries, and neither would have surfaced
from a test that was merely written and run. A red run you did not predict tells you the test
works; a red run that differs from your prediction tells you the *code* differs from your
model of it.

The plan's requirement to refresh `script-hashes.json` in-task, rather than at retrospective,
is what kept the integrity gate meaningful. Both firings were legible as "the check working"
only because the refresh was owed in the same commit.
