# Normalise copier phase filter, unique letters - Implementation Plan
**Task**: 263 (hotfix)

## Task Reference
- **Task ID**: internal-263
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/263-normalise-copier-phase-filter-unique-letters
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement Normalise copier phase filter, unique letters following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/WorkflowFiles.pm` — add `duplicate_phase_letters` beside
  `phase_entry_name` and export it (FR6); make `template_phase_entries` `carp` on a
  collision while still returning the full set (FR5); refresh the scope comment at
  `:95-102`, which currently says "two looser readers remain" (AC-E).
- `.cwf/lib/CWF/Validate/Templates.pm` — in `validate`, after the per-entry loop for
  each type directory, call `duplicate_phase_letters` over that directory's entry names
  and push one `TEMPLATES` violation per colliding letter (FR4). Extend the module
  header's category note (AC7.2).
- `.cwf/scripts/command-helpers/template-copier-v2.1` — `discover_templates` becomes
  readdir-then-iterate (dropping the `\.template$` prefilter, classifying every entry —
  FR1/FR2) with the collision check between the two passes (FR3); the discovered-template
  hashref carries **one** name field, the `.md` workflow filename, replacing `name`
  rather than joining it. All four `->{name}` readers (`:349`, `:423`, `:450`, `:567`)
  move to it. Update the exit-status header block at `:29-31` (AC7.1) and reconcile the
  abort-vs-refuse comment at `:326-332` (see Step 4).

### Supporting Changes
- `t/template-copier-symlink-refusal.t` — invert TC-9, add the collision, stray-entry
  and hostile-name cases (see Test Coverage).
- `t/validate-templates-classify-entry.t` — add the `validate`-level collision case.
- `.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks" (lines 39-54) —
  refresh; it records the divergence this task closes (AC-E).
- `.cwf/security/script-hashes.json` — re-record the **four** edited hash-recorded files
  through the normal route per `.cwf/docs/conventions/hash-updates.md`. Four, not three:
  `central-template-pool.md` is itself recorded
  (`.cwf/security/script-hashes.json:101-104`, key
  `alignment-abstraction-central-template-pool`), so editing it without re-recording
  leaves a standing sha256 violation on the very gate Step 7 asserts. It is recorded
  `0444` and carries no executable-permission concern — `chmod u+w` to edit, restore
  `0444` after.

**No `- **Deletes**:` line.** Regex *statements* go (`:425`, `:570`, and `:424`'s
`^[a-z]-`), and the hashref's `name` key is renamed, but no named symbol is removed:
`name_to_action` and `copy_templates` both survive with changed bodies.

## Implementation Steps

Ordered so the shared predicate exists before its three consumers, and so each
consumer is separately revertible. Tests are written against the requirement before
the code that satisfies it (workflow line above).

### Step 0: Capture the AC-C baseline
- [ ] **Before any edit**, create one task of each of the five supported types from the
      current `HEAD` and record the resulting file lists and stderr under
      `<scratch>/task-263/ac-c-baseline/`. Step 7 diffs against this. Captured first
      because a baseline taken after the edits is a comparison against recollection.

### Step 1: The shared predicate (FR6)
- [ ] Add `duplicate_phase_letters` to `.cwf/lib/CWF/WorkflowFiles.pm`, immediately
      after `phase_entry_name`, and add it to `@EXPORT_OK`/the `:19` export list.
- [ ] Signature takes **a list of entry names only** — no `$type`, no `$dir` (AC6.2).
      Unpack on line one (`my @entries = @_;`), matching every other sub in the module
      (`:113`, `:138`); do not iterate `@_` directly.
- [ ] It filters through `phase_entry_name` itself, so the three call sites all pass
      the same shape (raw `readdir` entry names) and no caller restates the filter.
- [ ] The letter comes from `substr($phase, 0, 1)` on `phase_entry_name`'s return
      value, **not** from a fresh regex — `phase_entry_name` has already established
      the name matches `\A([a-j])-`, so a second pattern here would be the very thing
      FR1 removes, in the new code.
- [ ] **Return an ordered list of pairs**, not a hash: `[ $letter, \@entries ]`
      arrayrefs, sorted by letter, inner lists sorted. A `map`/`grep` over
      `sort keys %by_letter` returning a flat pair list would lose the outer ordering
      the moment a caller assigns it to a hash — `keys` comes back in hash order, which
      Perl randomises per process — so "one line per letter" (Step 4) and the violation
      order (Step 3) would be non-deterministic and their tests flaky. A pair list is
      also unambiguous in scalar context (the count of colliding letters), where a flat
      pair list would return *twice* that.
- [ ] Every consumer then iterates with a bare `for` and none re-sorts.
- [ ] Comment states the input shape, the return shape, and why it is entry names and
      not `.md` names.

### Step 1a: Rename the discovered-template name field
- [ ] The copier's hashref keeps **one** name, not two. Replace `name` (the raw
      `*.md.template` entry name) with `wf_file` (the `.md` workflow filename that
      `phase_entry_name` returns). Adding `phase_name` beside `name` would leave two
      names for one thing — the same defect class this task closes one layer up — and
      two readers still able to pick the wrong one.
- [ ] `wf_file`, not `phase_name`: `.cwf/scripts/command-helpers/cwf-checkpoint-commit:66`
      already uses `$phase_name` for the human phrase ("implementation plan"), and one
      grep returning two incompatible meanings is what the naming convention exists to
      prevent.
- [ ] All four readers move: the sort at `:349` (order is unchanged — every key loses
      the same `.template` suffix, so relative order is preserved), `name_to_action`
      at `:423`, the preflight grep at `:450` (which becomes
      `eq 'b-requirements-plan.md'`, matching the comparison already at `:604`), and
      `copy_templates` at `:567`.
- [ ] The raw entry name is then absent from the hashref, which is correct: nothing
      prints it. Both error paths use the `$file` / `$symlink_path` lexicals (`:294`,
      `:334`).

### Step 2: The enumerator (FR5)
- [ ] In `template_phase_entries`, keep the `readdir` result before mapping so the raw
      entry names are available to Step 1's function.
- [ ] On a non-empty collision result, `carp` once naming each colliding letter and its
      entries — then **return the full sorted set unchanged** (AC5.1).
- [ ] Do **not** add an empty-return path. AC5.3: the three existing empty-list
      triggers keep their current behaviour and no fourth is introduced. AC5.2 records
      why — an empty set reaches `.cwf/lib/CWF/SubtaskGate.pm:180`, where empty reads
      as terminal.
- [ ] Guard with `%_warned_dirs` but under a **distinct key** (e.g. `"$dir\0$type\0dup"`).
      Sharing the existing key would let whichever condition fired first silence the
      other on a later call for the same directory.
- [ ] Build the `carp` text **only** from the predicate's return value, never from the
      raw entry list, and say so in a comment — same bound as Step 4's message.
- [ ] Refresh the scope comment at `:95-102` (AC-E): after this task the copier is no
      longer a "looser reader", and `template_phase_entries` still derives names without
      testing symlink-ness — state what remains true, drop what does not.

### Step 3: `cwf-manage validate` (FR4)
- [ ] In `CWF::Validate::Templates::validate`, `@names` is already collected per type
      directory (`:42`). After the per-entry `classify_entry` loop, call
      `duplicate_phase_letters(@names)` and push one violation per colliding letter.
- [ ] **Fully qualify** it — `CWF::WorkflowFiles::duplicate_phase_letters(@names)`. This
      file imports `use CWF::WorkflowFiles ();` with a deliberately empty list (`:30`)
      and calls `CWF::WorkflowFiles::phase_entry_name` qualified (`:108`); a bare call
      would neither compile nor match the sibling.
- [ ] Violation shape follows `_v`: `file` = `.cwf/templates/$safe_type/`, `field` =
      `phase-letter`, `actual` = the colliding entries **each through `_escape` and then
      `join ', '`** (escape per name *before* joining), `expected` =
      `one entry per phase letter`.
- [ ] `$safe_type`, never `$type`, in the rendered path (NFR4) — `cwf-manage:685-691`
      prints all five fields with no escaping of its own.
- [ ] **No `ln -sfn` in the `fix` string.** The trigger condition is two entries the
      repo author chose, so the names are not bounded the way the later categories'
      are; the fix names the repair route in prose, as the `entry-name` category does.
- [ ] Extend the module header (`:12-14`) to mention the set-level category — no doc
      catalogues the violation categories, so the header is the only place AC7.2 can
      point at. Say so rather than inventing a catalogue.

### Step 4: The copier's discovery loop (FR1, FR2, FR3)
- [ ] **Two passes, not one — copy `validate`'s existing idiom.** Read the directory
      into a list first, exactly as `.cwf/lib/CWF/Validate/Templates.pm:42-44` does
      (`my @names = sort grep { $_ ne '.' && $_ ne '..' } readdir($dh); closedir $dh;`),
      run the collision check, and only then iterate `@names` classifying each entry.
- [ ] **Why two passes and not a push inside the existing `while (readdir)` loop**: that
      loop has two hard exits of its own — the `classify_entry` throw path (`:294-296`)
      and the broken-pool-file path (`:333-337`), both `exit 2`. A directory that has
      both a collision *and* a dangling link would exit with "Broken symlink detected"
      and never report the collision, contradicting AC3.5 and the mixed valid+invalid
      test case. Two passes also make AC3.3's positional claim true of the code rather
      than only of this prose, and make the copier's and `validate`'s discovery loops
      read identically — which is the task's own thesis.
- [ ] The input set is therefore every entry name, filtered by the shared predicate:
      "names passing `phase_entry_name`, independent of symlink validity" (AC3.5).
- [ ] On a collision: `[CWF] ERROR:` naming the letter and every colliding entry
      (AC3.2), then `exit 2`. One line per letter — chosen over one combined line
      because each line is then independently greppable and the existing messages in
      this file are one-fact-per-line. Iterate the predicate's ordered return; do not
      re-sort.
- [ ] **The message is built ONLY from `duplicate_phase_letters`'s return value, never
      from the raw entry list**, and a comment records the bound in the same form as
      `:304-310`: names reaching this line have already matched `phase_entry_name`, so
      none can carry a newline, quote or control byte; widen that filter and this sink
      re-opens. This matters because pass one now holds *every* directory entry —
      dotfiles and subdirectories included — one variable away from an agent-read
      STDERR sink where a newline would forge an extra `[CWF] ERROR:` line.
- [ ] **Position, not cleanup** (AC3.3): the check lives inside `discover_templates`,
      which `main` (`:702`) calls before the empty-set floor (`:712`), before
      `standing_requirements_preflight` (`:723`) and therefore before `copy_templates`
      `make_path`s the destination (`:556-558`). Nothing is written. The reasoning is
      already recorded at `:429-437`; cite it rather than restating it.
- [ ] **No `rmtree`/`remove_tree`** anywhere in the change (AC3.4). `$dest` is built
      from a user-supplied slug; the script has no recursive delete today and must
      still have none.
- [ ] **Reconcile the abort-vs-refuse comment at `:326-332`**, which currently states
      that "a wrong-target link is merely refused (AC3 — one bad entry must not abort
      creation)". Under AC3.5 a regular file named `d-alternate-plan.md.template` beside
      a valid `d-` symlink now aborts the run. The escalation is deliberate — both names
      reach the phase set via `.cwf/lib/CWF/WorkflowFiles.pm:163`, which derives names
      without testing symlink-ness, so the task would be judged incomplete forever — but
      the comment must say so. Leaving two contradicting invariants in one sub is how
      the next reader "fixes" the asymmetry back.
- [ ] Assign `phase_entry_name($file)` to a **scalar first**, then store it as `wf_file`
      on the pushed hashref (`:340-343`). Not inline into the anonymous hash:
      `phase_entry_name` returns a bare `return` — the empty list — on failure, which
      inside a hash constructor silently shifts every subsequent pair by one rather than
      setting the key to `undef`.
- [ ] Extend the copier's import at `:48` to cover both new symbols
      (`duplicate_phase_letters`, `phase_entry_name`); it currently imports only
      `load_config`. Neither collides with the `validate` name the comment at `:50-52`
      warns about.

### Step 5: Retire the downstream suffix regexes (FR1/AC1.1)
- [ ] `name_to_action` (`:420-427`). **`wf_file` is `d-implementation-plan.md`, not
      `d-implementation-plan.md.template`** — `phase_entry_name` returns `"$1.md"`
      (`.cwf/lib/CWF/WorkflowFiles.pm:115`). Deleting `s/\.md\.template$//` (`:425`)
      without replacing it therefore yields `/cwf-implementation-plan.md`, which is not
      a skill name and would land in every generated file's `**Next Action**` field. The
      replacement is a single anchored substitution on the already-validated value:
      `s/\A[a-j]-(.*)\.md\z/$1/`.
- [ ] That also retires `s/^[a-z]-//` (`:424`), which is a third restatement of the
      letter shape and uses a line anchor (`^`) and a class (`[a-z]`) wider than the
      established `[a-j]`.
- [ ] **This does not breach AC1.1.** What FR1 forbids is a regex bound against a
      `readdir` name; this one operates on `phase_entry_name`'s output. Record that
      distinction in a comment, or the next reader deletes it as a violation.
- [ ] `copy_templates` (`:567-571`): `my $filename = $template->{wf_file}` and drop
      `s/\.template$//` (`:570`). The `eq 'b-requirements-plan.md'` comparison at
      `:604` reads the same value and is unaffected.
- [ ] Confirm no other site derives a destination name from the entry name.

### Step 6: Documentation and integrity
- [ ] Update the exit-status block at `:29-31` (AC7.1): exit 2's meaning gains the
      collision. Without it a reader diagnoses a collision as a missing template
      directory.
- [ ] Refresh `.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks"
      (AC-E) — Task 262 set the precedent by updating the same section.
- [ ] Extend the invariant note at `.cwf/lib/CWF/Validate/Templates.pm:139-142` to
      record that the copier no longer pre-filters. That note explains why the raw-name
      interpolations in the later categories are safe *positionally*; the copier's
      `\.template$` test was a second, incidental bound on which names ever reached
      `classify_entry`'s `readlink` and `-e` probes, and after this task the gate
      ordering inside `classify_entry` is the only thing holding that line.
- [ ] Restore each edited `.cwf` file to its **recorded** permission mode, not a bumped
      one, and re-record the **four** hashes through the normal route. A mismatch is
      surfaced, never smoothed. `central-template-pool.md` is recorded `0444`: `chmod
      u+w` to edit, restore `0444` after.

### Step 7: Validation
- [ ] `prove -r t/` green (bare — `PERL5OPT` is already in the settings env).
- [ ] `cwf-manage validate` reports no violations against the real tree.
- [ ] Create one task of each of the five supported types and diff the file set **and
      stderr** against the Step 0 baseline (AC-C). The stderr half matters: TC-9's
      inversion means a stray entry now speaks, and the shipped trees have none, so the
      diff must be empty.

## Code Changes

Shown only where the shape is not obvious from the steps. The rest is deletion.

### The shared predicate — new, `.cwf/lib/CWF/WorkflowFiles.pm`

```perl
# Group entry names by phase letter and return only the letters claimed more than
# once. Input is RAW DIRECTORY ENTRY NAMES, the same shape all three callers hold,
# so no caller restates the filter; names failing phase_entry_name are ignored here
# because they are refused (copier), flagged (validate) or dropped (enumerator)
# elsewhere, each on its own terms.
#
# The letter is taken from phase_entry_name's return value rather than matched
# afresh. A second pattern here would be the divergence this task removes, planted
# in the code that removes it.
#
# Returns a SORTED LIST OF PAIRS, not a hash. A hash would lose the ordering at the
# call site -- keys comes back in hash order, randomised per process -- and all three
# consumers emit one line per letter, so their output (and their tests) would be
# non-deterministic. It also makes the scalar-context value honest: the number of
# colliding letters, where a flat pair list would give twice that.
#
# Args: @entries - directory entry names
# Returns: list of [ $letter, \@colliding_entries ] arrayrefs, sorted by letter,
#          each inner list sorted; the empty list when every letter is unique
sub duplicate_phase_letters {
    my @entries = @_;

    my %by_letter;
    for my $entry (@entries) {
        my $phase = phase_entry_name($entry);
        next unless defined $phase;
        push @{ $by_letter{ substr($phase, 0, 1) } }, $entry;
    }

    return map  { [ $_, [ sort @{ $by_letter{$_} } ] ] }
           grep { @{ $by_letter{$_} } > 1 }
           sort keys %by_letter;
}
```

### The copier's loop head — `template-copier-v2.1`

```perl
# Before
while (my $file = readdir($dh)) {
    next unless $file =~ /\.template$/;
    ...classify, then push...
}

# After -- the same shape Validate::Templates::validate:42-44 already uses
my @names = sort grep { $_ ne '.' && $_ ne '..' } readdir($dh);
closedir($dh);

for my $dup (duplicate_phase_letters(@names)) {
    my ($letter, $entries) = @$dup;
    print STDERR "[CWF] ERROR: ...$letter... @{[ join ', ', @$entries ]}...\n";
    $collision++;
}
exit 2 if $collision;

for my $file (@names) {
    ...classify, then push...
}
```

Two properties the shape carries, both load-bearing:

- **The prefilter is not replaced by a narrower one.** Narrowing to `phase_entry_name`
  here would drop a mis-named entry before `classify_entry` could refuse it — the
  silent-skip bug Task 262 removed, reintroduced one layer up. The refusal *is* the
  gate; this pass's only job is to hand it every entry.
- **The collision check precedes the classification loop, not merely the writes.** The
  classification loop can itself `exit 2` on an unrelated entry (`:294`, `:333`), so a
  check placed after it is unreachable in exactly the mixed case AC3.5 is about.

## Test Coverage
**See e-testing-plan.md for the complete test plan.** The cases this implementation
obliges, so the two files stay in step:

Split deliberately between unit and copier-harness level: multiplicity and
name-filtering are properties of the predicate and are cheapest to pin there; only the
cases that turn on *which input set* the copier feeds it need the temp-tree fixture.

**Unit, on `duplicate_phase_letters`** — empty list; all-unique; names that fail
`phase_entry_name` (ignored, not grouped); one letter claimed three times; two letters
colliding at once (asserting the returned pair list is ordered by letter).

**Copier harness** (`t/template-copier-symlink-refusal.t`):
- **TC-9 inverts** — a non-`.template` entry now warns.
- **TC-4, TC-5 become unconditional** — delete the "provisional on OD-1" comment.
- **New**: single collision refused at creation — non-zero exit, message names the
  letter and both entries, `$dest` not created.
- **New**: two different letters colliding — one line per letter, asserted
  order-independently or against the predicate's sorted order. Kept at this level
  because "one line per letter" is a formatting decision made here, not in the
  predicate.
- **New**: mixed valid+invalid collision — a valid `d-` symlink beside a regular file
  named `d-alternate-plan.md.template`. The only case that pins AC3.5's choice of input
  set, and unreachable from a unit test.
- **New**: a dotfile and a subdirectory each produce one refusal line (AC2.3), and
  creation still *succeeds* — the stray-entry path stays a warning and does not become
  an abort.
- **New**: hostile entry name (a newline, and a `;`) — must appear escaped in the
  copier's refusal output and in `validate`'s `entry-name` violation, and must forge no
  extra report line. The regression test for the escaping bound in Step 4.
- **New**: `name_to_action` output is asserted — `/cwf-requirements-plan`, not
  `/cwf-requirements-plan.md`. Nothing pins `nextAction` today, so Step 5's `.md` strip
  would otherwise ship broken and silent.

**Other files**:
- `t/validate-templates-classify-entry.t` — `cwf-manage validate` reports the collision
  (AC4.1) and reports none against the real tree (AC4.2).
- The enumerator `carp`s and still returns the full set (AC5.1) — the regression test
  for the gate bypass traced in AC5.2.

*Dropped from the first draft*: a copier-level "three entries sharing a letter" case.
It re-tests through a temp-tree fixture exactly what the unit case establishes.

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

Gate before this phase is marked Finished: `prove -r t/` green, `cwf-manage validate`
clean against the real tree, and the five-type creation diff (AC-C) empty.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
Unchanged from `a-` and `b-`: 0 of 5 signals. Seven implementation steps, but they are
one concern (the shared definition of a phase entry and its set-level twin) touching
three files in a fixed dependency order.

## Plan Review — implementation

Plan revision reviewed: `7adf257999df09a8dddabb43d5356072d2c92417`
Run key: `7adf257999df`

Mechanical check: 1 finding, adjudicated as a false positive —
`[path-advisory] .cwf/lib/CWF/SubtaskGate.pm:180 does not exist`. The file exists; the
comment at `:175` and `sub _blocking_phases` at `:180` were both confirmed by direct
read. No plan change.

### Security Review

**State**: findings

Summary: the new collision error message prints entry names to an agent-read STDERR sink with no stated escaping bound, and dropping the copier prefilter leaves one gate ordering as the sole thing keeping arbitrary names out of a readlink/existence probe

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/plan-reviews/implementation/7adf257999df/security.md`

### Robustness Review

**State**: findings

Summary: Step 5 drops the .md strip in name_to_action (emits /cwf-implementation-plan.md); plus non-deterministic multi-letter output, list-context hash hazard, missing import wiring, an unreconciled abort-vs-refuse invariant at template-copier-v2.1:326-332, and an AC-C baseline captured too late.

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/plan-reviews/implementation/7adf257999df/robustness.md`

### Improvements Review

**State**: findings

Summary: Plan is proportionate but carries a redundant `name` field beside `phase_name`, a return shape that forces three callers to re-sort, a discovery loop that should copy validate's existing readdir-then-iterate idiom, and two end-to-end tests duplicated by the unit cases; Step 5 as written also drops the `.md` strip and Step 6 undercounts the hashed files as three when central-template-pool.md makes four.

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/plan-reviews/implementation/7adf257999df/improvements.md`

### Misalignment Review

**State**: findings

Summary: plan derives the copier's action name from a value that still carries a .md suffix, and undercounts the hash-recorded files it edits by one (the template-pool abstraction doc is hash-tracked)

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/plan-reviews/implementation/7adf257999df/misalignment.md`

### Best-Practice Review

**State**: findings

Summary: new collision helper returns a flat pair list with an undefined scalar meaning and a comment claiming a hash, and the sorted-letter ordering it promises is lost at the return boundary, so the per-letter error lines land in hash order

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/plan-reviews/implementation/7adf257999df/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned steps executed; two deviations, both recorded in `f-implementation-exec.md`.

1. **Guard placement corrected during exec.** The plan put the `%_warned_dirs` guard
   *inside* the per-letter `carp` loop, which would have reported the first colliding
   letter and silenced every other one in the same directory. Moved to enclose the whole
   loop.
2. **`duplicate_phase_letters` shipped without the `croak` the plan implied.** A guard on
   derived-`.md` input was added in `f-`, then removed in `g-` after the security review
   showed the argument is filesystem content rather than a caller-chosen value. See
   `g-testing-exec.md`.

The two-pass `discover_templates` structure, the `wf_file` field rename, and bounding
`$type` by shape in `validate_task_type` all landed as planned.

## Lessons Learned
Plan review reads past guard placement relative to a loop. Both reviewers accepted the
`%_warned_dirs` line as written; it took executing it to see that a per-letter guard
turns an N-collision report into a 1-collision report. Where a plan contains a loop and
a suppression, the plan should state *which* it encloses, because "warn once" is
ambiguous between "once per directory" and "once per letter" and the two differ only in
indentation.

Choosing two passes over a trailing check was the right call for a reason that only
became visible when writing it: the classification loop has two `exit 2` paths of its
own, which would have pre-empted a trailing collision check in exactly the mixed
valid-plus-invalid case that most needs the collision reported.
