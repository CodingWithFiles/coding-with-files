# Make permission ceiling semantics consistent - Implementation Plan
**Task**: 268 (bugfix)

## Task Reference
- **Task ID**: internal-268
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/268-make-permission-ceiling-semantics-consistent
- **Template Version**: 2.1
- **Review Anchor**: 4fa960b1c945e9050f2e1ddbca50cf50f2c99faa
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement Make permission ceiling semantics consistent following the approved design and requirements.

Executes `c-design-plan.md` D1–D9. Line numbers below are locators verified at this phase,
not specification — see `b-requirements-plan.md` § "Locators are locators".

## Correction to D4: `'preserve'` preserves exactly

**The design's `& ~022` mask is dropped.** It was added at the design phase in response to a
security finding that a `0666` destination would keep `0666`. Two reviewers independently
showed the cure is worse than the disease, and they are right:

- **It makes the name a lie.** `'preserve'` that narrows is not preserve, and the name is
  what will be trusted at six call sites. D8 is putting "ceiling" and "clamp" in the
  glossary; a fourth, undefined verb entering the code at the same time is the opposite of
  that work.
- **It silently changes `CWF::TaskState`.** The idiom `'preserve'` generalises passes
  `st_mode & 07777` exactly. With `~022`, a `0664` workflow file on a `umask 0002` host is
  rewritten `0644` on the first `status_set` — a behaviour change no requirement asks for and
  no acceptance criterion covers.
- **`022` is a hardcoded umask** contradicting this project's own `0077` posture, and there
  is no umask helper under `.cwf/` to derive it from.
- **FR5 requires "never widen", not "narrow the host's files".** Preserving a host's `0666`
  is not a widening by CwF — the host chose that mode. Clamping it is unrequested behaviour
  on a file CwF does not own.

`'preserve'` is therefore `st_mode & 07777 & ~07000`. The `07000` strip stays: carrying
setuid/setgid/sticky onto a **new inode** CwF creates is CwF's act, not the host's, and that
strip is promoted to the numeric branch too (see the value check below), so it becomes a
property of the helper rather than of one branch.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify

### Primary Changes
- `.cwf/security/script-hashes.json` — D1: 35 `"permissions" : "0444"` values → `"0400"`.
  No `sha256` value changes (a mode is not content). **Scoped to this file only**: the
  `0444`/`0666` fixtures in `t/validate-security.t` are deliberately left alone — they are
  the suite's only coverage of a *multi-bit* excess (`0222`), and a mechanical sweep would
  narrow that to a single-bit case.
- `.cwf/lib/CWF/ArtefactHelpers.pm` — D4:
  - `use Carp qw(croak);` added to the preamble (the module does not load `Carp` today;
    `CWF::WorkflowFiles` and `CWF::TaskState` both import it this way — match them, and call
    bare `croak`, not `Carp::croak`).
  - `atomic_write_text` gains the `'preserve'` value and a required `mode`.
  - The `chmod`-failure site becomes `croak` — it is a caller fault (the mode came from the
    caller). The other four failure sites (`mkdir`, temp write, temp close, `rename`) stay
    plain `die`: they are the module's own internal invariants, which is the stated carve-out.
  - The contract comment above the sub (`# … %opts: mode => 0644 (default)`) is rewritten,
    not just trimmed: it must state the required `mode`, the `'preserve'` value, and that
    caller faults croak. This item was in the design's census and fell out of the first draft
    of this plan; two reviewers caught it.
- `.cwf/lib/CWF/Validate/Security.pm` — D3: accumulate under-permissive entries; expose
  `under_permissive_files()` (noun phrase, matching `unscanned_files`/`off_set_files`) and
  add it to `@EXPORT_OK`. D9: comment naming the paired clamp expression in `cwf-manage`.
- `.cwf/scripts/cwf-manage` — D3: one aggregated `log_msg` in `cmd_validate`; D7: comment at
  `_apply_recorded_perms` naming `exact`'s single call site; D9: paired-expression comment.
- `.cwf/scripts/command-helpers/cwf-apply-artefacts` — D5: `mode => 'preserve'` at the
  line-additive writer and the sentinel-block writer; `mode => 0600` at `_install_file`.
  **All three calls are bare today and must gain the surrounding
  `eval { …; 1 } or do { log_error(…); return $EXIT_PATH }`** that every other
  `atomic_write_text` caller in `command-helpers` already uses. `'preserve'` introduces a new
  fatal on exactly the paths a dotfile manager symlinks (`.gitignore`, `.gitattributes`,
  the `CLAUDE.md` container), and this script runs inside `cwf-manage update`'s laydown — an
  uncaught croak would abort an update part-applied and bypass the script's typed exit-code
  contract.
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge` — D5: `mode => 'preserve'`; check
  the call site for the same missing-`eval` gap.
- `.cwf/lib/CWF/Backlog.pm` — D5: `mode => 'preserve'`; same check.
- `.cwf/lib/CWF/TaskState.pm` — D5, **and it is not a one-line swap**. `$mode` exists in
  `_read_normalised_for_write`'s return tuple solely to feed `_write_normalised`; under
  `'preserve'` it is dead. Converting means: the tuple, both destructuring sites, and
  `_write_normalised`'s signature. Plus three documentation passages that the change
  falsifies — the POD describing the `stat`-and-pass and the `0644` default; diagnostics
  class 6 ("Cannot `stat` the target"), which needs an explicit disposition once the `stat`
  moves into the helper; and the sentence stating `atomic_write_text` throws plain `die`.
  **Converted rather than left alone**, because leaving it keeps two implementations of one
  rule — the cost of the affordance without its benefit — and because this site is the
  evidence that `'preserve'` is not speculative. With `~022` dropped, the conversion is now
  behaviour-preserving apart from the `07000` strip.

### Supporting Changes
- `t/cwf-manage-fix-security.t` — D2: TC-8's floor → local `assert_ceiling`; the standing
  bite assertion; the FR4 drift test.
- `t/artefacthelpers.t` — D4: two mode-less callers updated; the `'sets default mode 0644'`
  assertion **inverted** to "omitted `mode` croaks".
- `t/validate-security.t` — D3: the under-permissive report's shape; the converged-tree
  quietness assertion; and the owner-only manifest invariant (below).
- `t/fence-convergence.t` — D4: stale comment referencing the `0644` default. Its existing
  `0600`/`0640` workflow-file fixtures are reused as the D5 assertion for the TaskState site
  rather than writing new ones.
- `t/cwf-manage-update.t` — D7's call-site detector. **Named, not "new or extended"**: this
  file owns `cmd_update`, which is `apply_exact_perms_or_die`'s only caller. A new `.t` for
  one `is()` is a file, a header and a `use lib` preamble for a single assertion.
- `.cwf/docs/glossary.md` — D8: **one-line** entries for recorded permissions, ceiling and
  clamp, each pointing at `hash-updates.md` for the procedure — not full definitions, which
  would make the glossary a fifth home for the model D8 exists to consolidate, against the
  file's own "terms already defined in other docs are NOT repeated here" rule. The three
  `## Index` lines are added in the same edit; nothing validates that index, so a term added
  without its line is silently absent.
- `.cwf/docs/conventions/hash-updates.md` — D8: the false "working perms match" sentence and
  the stale `0444` exemplar.
- `CLAUDE.md`, `DESIGN.md` — D8: enumeration → invariant + pointer.
- `.cwf/docs/skills/security-review.md` — D8: audited; edited only if it restates the model.
- `.cwf/security/script-hashes.json` — second pass: refreshed `sha256` for every hashed file
  edited above (`hash-updates.md` procedure; same commit as the edit).

<!-- Nothing is deleted. `atomic_write_text`'s default VALUE is removed, but no named symbol
     is; a `- **Deletes**:` line would give the gate a literal string to grep for. -->

## Implementation Steps

### Step 1: Patterns first (read before writing)
- [ ] Re-read `CWF::Validate::SectionRefs`'s module-level accumulator plus accessor, reset at
      the top of `validate`. D3 copies this shape exactly.
- [ ] Re-read `cwf-manage` `cmd_validate`'s two `log_msg` blocks — the "reported, not a
      violation" wording and their placement after violation collection, before the
      `!@all_violations` check.
- [ ] Re-read `CWF::TaskState`'s stat-and-pass block and its three documentation passages.
- [ ] Re-read one `eval { …; 1 } or do { log_error(…) }` caller in `command-helpers` — the
      wrapper the three `cwf-apply-artefacts` sites need.
- [ ] Confirm `cwf-manage validate` is clean before starting.

### Step 2: Tests first
- [ ] **D2 bite assertion — standing, not transient.** The first draft asked for a one-off
      observed failure *and* listed a committed fixture; both cannot hold, since a committed
      fixture that makes `assert_ceiling` fail leaves the suite red. The standing form is a
      negative assertion over the same expression — `isnt(file_perms($f) & ~$recorded & 07777,
      0, …)` on a deliberately `0666` fixture — so the bite is pinned permanently rather than
      demonstrated once and thrown away.
- [ ] **FR4 drift test**, with its expectation *computed from the manifest*, not the literal
      `0400`: `is(file_perms($f), 0600 & $recorded)` with `$recorded` read via
      `_read_recorded_perms`, which is the idiom the surrounding assertions already use. This
      makes the test invariant under D1 — a literal would be broken by the recorded-value
      change in this same plan.
- [ ] **D3 report test**: an entry below its recorded mask is reported, exit status
      unchanged, wording distinct from the violation text.
- [ ] **D3 quietness test**: a tree converged by `fix-security` yields an empty accessor.
- [ ] **Owner-only manifest invariant**: every recorded `permissions` value satisfies
      `oct($v) & 077 == 0`. This is the property D1 and D3 both rest on, it is
      umask-independent, and it fires the moment a future recorded value carries a group or
      other bit. It does **not** replace AC1's two-checkout run — it removes the need to
      *repeat* that run to catch the next mode change.
- [ ] **D4 tests**: omitted `mode` croaks; `mode => 0` is accepted (not read as absent);
      `mode => '0600'` croaks; `mode => 04755` croaks (setuid) and a mode above `07777`
      croaks; `'preserve'` on `0640` → `0640`; on `0666` → `0666` (it preserves — no `~022`);
      on absent → `0600`; on a symlink → croaks; on a directory → croaks.
- [ ] **Numeric-mode symlink regression guard**: `mode => 0600` with a symlink at the
      destination *succeeds* and leaves a regular file at `0600`. This is the other half of
      the design's preserve-scoping decision, and the assertion that catches an
      over-broad implementation. Three call sites document a reliance on replace-the-symlink.
- [ ] **D7 detector**: `apply_exact_perms_or_die` has exactly its known call sites. Grep
      `.cwf/scripts` **and** `.cwf/lib`, not just `cwf-manage` — a single-file grep still
      passes green if the sub is ever lifted into a module, which is the refactor that would
      otherwise defeat it. Allow for the one non-call mention in `install.bash`'s comment.

### Step 3: Minimal implementation
- [ ] **D4 first**, because every D5 call-site edit depends on it. Order inside the helper:
      resolve `mode` (exists-check → `'preserve'` branch → numeric type check → numeric value
      check) before any filesystem work, so a caller fault croaks before a temp file exists.
      **Scoping, restated because the first draft of this plan lost it**: the symlink refusal
      **and** the non-regular-destination refusal are both branches of `'preserve'` only.
      Numeric-mode callers keep today's replace-the-destination semantics.
- [ ] **D5**: the six call sites, one at a time. Run only the `.t` covering the site just
      converted — not the full suite. Between D4 landing and the last site plus the
      `t/artefacthelpers.t` inversion, `prove -r t/` is legitimately red (every unconverted
      caller croaks), so full runs in that window produce six reds whose only signal is "not
      converted yet". One full `prove -r t/` gates the completed unit.
- [ ] **D1**: the 35 recorded values, in `script-hashes.json` only. Verify the count before
      and after.
- [ ] **Clamp immediately after D1.** 12 of the 35 entries sit on disk at `444` today (the
      ten `.claude/agents/*.md`, `.cwf/lib/CWF/ArtefactHelpers.pm`,
      `.cwf/templates/install/claude-md-preamble.md`); the other 23 are already `400`. The
      moment D1 lands, those 12 carry excess `0044` and `validate` fails. Run
      `cwf-manage fix-security` and **expect exactly 12 repairs** — a different number is a
      signal to investigate, not noise to clamp away.
- [ ] **D3**: accumulator + accessor + `@EXPORT_OK` + the aggregated `log_msg`.
- [ ] **D2**: invert TC-8.
- [ ] **D7, D9**: comments.

### Step 4: Documentation (D8)
- [ ] Glossary: three one-line entries plus their three `## Index` lines.
- [ ] `hash-updates.md`: rewrite the false sentence to state *why* working perms now match
      (owner-only recorded modes are exactly reachable), and replace the `0444` exemplar and
      its "legitimately keep" framing with the owner-only rule. **Keep** the write/execute
      prohibition and the fix-on-sight section unchanged.
- [ ] `CLAUDE.md` and `DESIGN.md`: enumeration → invariant + pointer.
- [ ] `CWF::TaskState`'s three passages (the `stat`-and-pass POD, diagnostics class 6, the
      plain-`die` sentence).
- [ ] `CWF::ArtefactHelpers`'s contract comment.
- [ ] Audit `.cwf/docs/skills/security-review.md`; record the result either way.
- [ ] Record the `t/` floor-assertion audit result, including "none beyond TC-8".

### Step 5: Integrity and validation
- [ ] Refresh `sha256` for every hashed file edited, **in the same commit as the edit**.
- [ ] **Restore every edited entry that carries a `permissions` key to its recorded mode** —
      not just executables. The usual "scripts and hooks only; `.pm` modules stay `0600`"
      rule does not cover this changeset: `.cwf/lib/CWF/ArtefactHelpers.pm` is the one `.pm`
      in the manifest carrying a `permissions` value (recorded `0400` after D1, on disk `444`
      today), and `.cwf/docs/glossary.md`, `hash-updates.md` and `security-review.md` are
      recorded `0400` documents this task edits. Following the usual rule would leave all
      four over-permissive and `validate` red.
- [ ] `cwf-manage validate` clean; `prove -r t/` green.
- [ ] Both-umask arms — see § Validation Criteria.

## Code Changes

### `atomic_write_text` mode resolution (D4)

Before:
```perl
sub atomic_write_text {
    my ($path, $blob, %opts) = @_;
    my $mode = exists $opts{mode} ? $opts{mode} : 0644;
```

After (shape, not final text — the branches and the croak sites are the contract):
```perl
sub atomic_write_text {
    my ($path, $blob, %opts) = @_;
    croak "atomic_write_text: 'mode' is required (a numeric mode, or 'preserve')"
        unless exists $opts{mode};                 # exists, NOT truth: mode => 0 is legal
    my $mode = _resolve_mode($path, $opts{mode});
```

`_resolve_mode` is the only new sub, and it croaks on:
- a string that is not exactly `'preserve'` — so `'0600'` cannot numify to decimal 600;
- a numeric mode with bits outside `07777`, or with any of `07000` set (setuid/setgid/sticky
  are never accepted from a caller, matching what the `'preserve'` branch strips);
- **under `'preserve'` only**: a symlink destination, or a destination that exists and is
  neither a regular file nor a symlink.

Under `'preserve'` it returns `$st[2] & 07777 & ~07000` for a regular file, and `0600` when
the destination is absent.

### Under-permissive accumulation (D3)

The existing ceiling check keeps its shape; the `elsif` is what is new:
```perl
my $excess = $actual_perms & ~$expected & oct('07777');
if ($excess != 0) {
    push @violations, _violation(...);            # unchanged
}
elsif ($actual_perms != $expected) {
    push @UNDER_PERMISSIVE, { path => $entry->{path},
                              actual => $actual_perms, recorded => $expected };
}
```
`@UNDER_PERMISSIVE` is reset at the top of `validate`, exactly as the `SectionRefs`
accumulators are. The whole block is already guarded by `defined $expected_perms`, so lib
entries without a recorded mode cannot reach it, and the missing-file branch `next`s earlier,
so an absent path is never reported both as a violation and as drift.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

Two criteria are stated here because they constrain *how* the exec phase runs, not just what
it asserts:

- **The two umask arms need two checkouts.** Setting `umask` before `prove` does not change
  modes of files already on disk. The `0022` arm requires a clone made under `umask 0022`;
  running both arms in one worktree records a green that proves nothing.
- **AC2 is fix-security-then-validate**, never validate-on-a-bare-clone. A fresh clone is
  never `validate`-clean under either umask — checkout sets modes from umask, so data files
  land with owner-write outside their mask. This is recorded in `b-requirements-plan.md`
  § "A correction to the source backlog entry".

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

**Specific to this task**: FR6's backlog retirement is part of the scope, not follow-up
bookkeeping. The cluster ends at one entry or zero; a residual "still to do" note would be a
ninth entry in all but name, which is the exact failure eight prior entries produced.

## Plan Review — implementation

Plan revision reviewed: `de3279ef5356480a95d9edb9503355164262d6b2`
Run key: `de3279ef5356`

### Security Review

**State**: findings

Summary: Two findings. The design scoped the non-regular-destination croak to the 'preserve' branch; the implementation plan's flat croak list at :138-141 drops that scoping while retaining it on the neighbouring symlink item, so an unconditional implementation is the likely reading — that re-opens F3's availability defect (a planted FIFO or directory aborts numeric-mode writers at security-review-changeset:578 and plan-mechanical-check:144 that today replace it harmlessly), and Step 2's D4 tests have no case pinning numeric-mode symlink-replace semantics as the guard. Separately, _resolve_mode validates a numeric mode's type but not its value: the & ~07000 strip lives only in the 'preserve' branch, so mode => 04755 reaches chmod unchecked — no live caller does this, but it is a pattern risk in the helper the plan is making the single place callers state permission intent. D1's narrowing to 0400, the named fresh-clone consequence, D3's report staying outside the exit code, D5's numeric 0600 for _install_file, and D7's detector are all sound.

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/implementation/de3279ef5356/security.md`

### Best-Practice Review

**State**: findings

Summary: the design's "all failures are Carp::croak" narrows in the implementation plan to the three croaks inside _resolve_mode, leaving atomic_write_text's five existing die sites — the failed-chmod one in particular, which the design named explicitly — unconverted, unmentioned and untested, and the plan's code block calls bare croak without adding the missing use Carp import; separately the design's change census listed the atomic_write_text contract comment stating "mode => 0644 (default)" as becoming false, and that item alone was dropped from the plan's file list and from D8, leaving a stale comment advertising the very default D4 deletes

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/implementation/de3279ef5356/best-practice.md`

### Improvements Review

**State**: findings

Summary: the plan prices converting the workflow-file writer to the new preserve affordance as a one-line swap when it is a signature change across four sites plus three now-false documentation passages and an untested narrowing of group-writable files, hard-codes a clamp test expectation that the manifest change in the same plan then invalidates, and leaves the owner-only-recorded-mode invariant guarded only by a run that depends on which umask the tester used

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/implementation/de3279ef5356/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/implementation/de3279ef5356/robustness.md`

### Misalignment Review

**State**: findings

Summary: D8 adds three glossary terms without the file's hand-maintained ## Index and against glossary.md:7's own "not repeated here" rule, making the glossary a fifth home for the permission model; TaskState carries the falsified 0644 default in two places plus a die-only claim D4 breaks, and the ArtefactHelpers:53 contract comment my design report raised has dropped out of the plan; the new 'preserve' value narrows by a hardcoded ~022 rather than preserving, silently changing the TaskState idiom it claims to fold in; D7's detector leaves its home undecided when t/cwf-manage-fix-security.t and three source-slurp precedents already exist

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/implementation/de3279ef5356/misalignment.md`

**Mechanical check**: 0 findings.

**A design decision was reversed by this round**, and it is recorded rather than quietly
applied: the `& ~022` mask on `'preserve'`, added at the design phase for a security finding,
is dropped. See § "Correction to D4" above. Two counts were verified directly before acting
on them — 12 of the 35 recorded-`0444` entries are on disk at `444`, and
`_read_normalised_for_write`'s `$mode` is threaded through three destructuring sites.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 268
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned steps executed in order (patterns → tests → minimal implementation →
documentation → integrity/validation), plus FR6's backlog work. 16 source/test files
changed (+770/−106); ten `sha256` entries refreshed in-task across the two exec phases;
35 recorded `0444` values narrowed to `0400`, giving 35×0400 / 46×0500 / 8×0700.

Twelve files were clamped by `cwf-manage fix-security` during the phase, exactly as
planned. Ten of those first reported `UNFIXABLE — chmod failed: Read-only file system`;
that was the Bash sandbox deny-list, **not** a clamp defect, and re-running outside the
sandbox repaired all ten. Recorded because the wording is indistinguishable from a genuine
permission fault.

## Lessons Learned
- **Plan-time hash disclosure works.** Listing `script-hashes.json` as a Supporting Change
  meant the mid-phase `sha256` failures (source edited before the refresh) were an expected
  step, not a surprise gate.
- **A sandbox failure can wear a security failure's wording.** `chmod failed: Read-only
  file system` reads like a permission fault; it was a filesystem restriction. Diagnose the
  environment before the code.
- **The step order earned its keep.** Writing the tests before the implementation is what
  exposed the two defects in this task's own new tests — and both were in the *pins*, the
  artefacts whose whole purpose is to fail when something breaks.
