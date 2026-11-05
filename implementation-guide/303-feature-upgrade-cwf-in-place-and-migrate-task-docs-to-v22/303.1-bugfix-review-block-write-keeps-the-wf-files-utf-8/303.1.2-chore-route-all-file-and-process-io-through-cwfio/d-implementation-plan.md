# Route all file and process IO through CWF::IO - Implementation Plan
**Task**: 303.1.2 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.2-route-all-file-and-process-io-through-cwfio
- **Template Version**: 2.2
- **Review Anchor**: c5055abe910644c355617db35a647df5da14c41b
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Deliver b- as a series of green, area-grouped commits (a-, owner decision): `CWF::IO`
first, then the library, scripts and hooks, spawns and `t/`. The per-site list is 303.1's
`site-inventory.md` (cited by section, never copied); 303.1 d- "Rules for every step"
apply unchanged.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/IO.pm` (new; registered in `script-hashes.json`, lib-module entry shape)
  and `t/io.t` (new).
- The 29 `CWF::` modules and 61 Perl scripts of `site-inventory.md` §11.
- `t/lib/CWFTest/Fixtures.pm`, `GitHooks.pm`, `StatusTree.pm` and the `.t` files of §9.

### Supporting Changes
- `.cwf/docs/skills/cwf-agent-shared-rules.md` (hashed): the byte-layer table names
  `record_free_text_ok` (b- FR5).
- 303.1's `site-inventory.md`: rows for `read_verdicts` (`security-review-changeset`)
  and `scrub_summary` (:2290) rewritten to b- FR5; any row found wrong is corrected in
  the commit that converts it. §10 gains `.cwf/docs/reference/cwf-markdown-reader.md`
  § "Help text" (:176-181), and the `perl.md` "Capturing git" exception paragraph
  (:154-158), which 303.1.3 restates as the owner gave it (d- round 1): "internal
  libraries / modules are allowed, perl core modules are allowed, cpan / external
  modules are not".
- `.cwf/docs/reference/cwf-markdown-reader.md` (hashed) § "Help text": updated for
  `pod_usage` in the Step 3 commit that converts `cwf-markdown-reader`.
- **Deletes**: read_file_raw, read_json_file, atomic_write_json, atomic_write_text, _append_line, read_regular, _read_regular, _read_context_block, _read_bounded_text, _ledger_bytes, _read_bytes, _git_line, git_check, _read_lines, _read_normalised_for_write

Not deleted here (b- FR7): `check_perl5opt` and `git_capture_interpolation` (303.1.3).
Left off the list because the name survives and would grep as a false positive: `_slurp`,
`read_file`, `capture_git`, and `capture_cmd`/`run_quiet`/`read_context_block` (moved to
`CWF::IO` under the same names).

## Implementation Steps
Each commit: `prove -rQ t/` and `cwf-manage validate` pass before it, and f- records
both (b- NFR5); every hash-recorded file it changes is refreshed in it; a hashed script
is restored to its recorded mode. Tests that pin a converted site go in its commit.
A helper is deleted only in a commit after which `git grep -w <helper> -- .cwf t`
finds nothing but comments; until then the original stays beside its `CWF::IO`
replacement.

**Test order (b- AC10).** A kept protection's test is written against the unconverted
code first and run there (f- records the pass), then the site is converted and the same
test still passes. A defect's test (b- FR4's `error` classification, FR5, FR8's added
spawn protections, FR10's shell paths) is run against the unfixed code first and f-
records the failure.

### Step 0: Baselines (0.5 h)
- [ ] NFR1: median of five start-up runs each of `workflow-manager`, `context-manager`
      (no arguments → usage) and `cwf-manage validate`, recorded in f- (b- AC12).
- [ ] Kept-protection tests for each helper being moved, run green on today's code:
      `read_regular` (symlink, FIFO, size bound, short read), `atomic_write_text`
      (explicit and preserved mode, never umask, no temp file left on failure),
      `_append_line` (`O_NOFOLLOW`, non-regular refused), `capture_cmd` (git env scrub,
      `/dev/null` STDIN, checked redirects, signal-killed child reads as failure).
      Existing tests are reused where they already pin a behaviour (`t/common.t:236,
      475-746, 889-927`, `t/atomic-write-fchmod.t`); only missing ones are written.
      f- names each.

### Step 1: `CWF::IO` (4 h)
- [ ] The c- Interface Design table plus A3/A5: `init_script`, `read_bytes`/`read_text`/
      `read_json` (four-slot return, list context required, `follow =>`, `max =>`;
      `read_json` returns `invalid-json` for a top level that is not an object or
      array, so a `null` file never reads as success with no data: a d- addition,
      round 2, not in c- D6),
      `read_context_block`, `read_stdin_bytes`, `read_stdin_line`, `write_bytes`/
      `write_text`/`write_json`, `append_text`, `capture_cmd` (with `stdin =>`),
      `run_quiet` (block-form `exec`, `capture_cmd`'s child setup: scrub, `/dev/null`
      STDIN, checked redirects; scalar context returns a failure for a signal-killed
      child), `print_bytes`, `decode_text`/`encode_text`/`display`, `pod_usage`.
- [ ] Implementations are moved from the helpers in §1a, so behaviour is unchanged
      except where c- says otherwise (D6 scalar spawn failure dies; D8 reasons; the
      `run_quiet` additions above). The originals stay until their last caller moves.
- [ ] `t/io.t`: the Step 0 and existing subtests for each moved function are ported
      into it under their names, only the call changed (b- AC5's name check); new
      subtests only for what c- or this plan changes: the new reasons, D6, D2, A3,
      A5, the `run_quiet` additions, and (the d- addition) `read_json` on a `null`
      and a bare-scalar file (b- AC11). The originals' copies go when the helper does.
- [ ] `init_script` checks nothing it could fail on (layer sets and `@ARGV` encodes),
      so it cannot die before a hook's own malformed-input handling; e- adds the AC7
      case.
- [ ] `pod_usage` is checked on this Perl (5.38,
      Pod::Text 5.01) with POD holding `é` and `☺` on STDOUT, STDERR and `-output`,
      and `-verbose => 2` starting no `perldoc`. No older Perl is installed here
      (§8): f- records that 5.20–5.36 were not run, and A5's `utf8` option is what
      the design relies on.
- [ ] `IO.pm` registered (D15); `validate` passes.

### Step 2: Library (§1b, §2 lib rows, §4, §5 lib rows) (6 h)
Commits by helper family, each deleting a helper with its last library caller unless a
script still calls it (then it goes in Step 3):
- [ ] **Reads**: `read_regular`/`_read_regular` → `read_bytes`; `_read_bounded_text` →
      `read_text(max =>)`; `_read_context_block` → `read_context_block`;
      `Backlog::_read_bytes`, `_ledger_bytes`, the two `_slurp`s → `read_bytes`/
      `read_text`. Each caller is checked to branch only on `absent` or to treat every
      other reason as an error (303.1 d- caller list; `CommittedStore.pm:85`'s message
      reworded); the three `t/common.t` reason assertions updated (`:905,920,924`).
      `GitHooks::file_has_line` (:134): a symlinked hook reads as "line absent", no
      `follow` (its callers `cwf-apply-artefacts:1185,1225` and `Validate/Security.pm:286`
      test `-l` themselves).
- [ ] **Writes**: `atomic_write_text` → `write_bytes`/`write_text`; `_append_line` →
      `append_text`; `TaskState`'s `_read_lines`, `_read_normalised_for_write` and
      `_write_normalised` I/O → `read_text`/`write_text` (A9), 303.1.1's AC1 still
      passing.
- [ ] **JSON** (§2 lib rows): `read_json_file`/`atomic_write_json` → `read_json`/
      `write_json`; every `->utf8`/`decode_json`/`encode_json` to the D4 rule. Each
      digest computed over a result is checked; recorded digests still verify (AC6).
      `t/security-review-changeset.t:3100` (a regex over `trunk_ref`'s source) is
      rewritten to `read_json($path)`, keeping its intent.
- [ ] **Spawns**: library `capture_cmd` and `run_quiet` callers import from `CWF::IO`;
      `Common::capture_git` wraps `CWF::IO::capture_cmd`; the lib backtick sites
      (`Common.pm:109,115,274`, `Versioning.pm:338`, `TaskContextInference.pm:310,337`,
      `TaskPath.pm:1599`) → `capture_git`; `Consistency::_current_branch` and the pipe
      opens `Common.pm:1885`, `SectionRefs.pm:309` → `capture_cmd`/`capture_git`;
      `SecurityReview::classify_message` → `capture_cmd(stdin =>)`, returning `undef`
      (unclassified, so the review reads `error`) on a non-zero exit or a signal (A3
      unchanged: EPIPE alone is not a failure; the test's stub classifier exits
      non-zero without reading, failing first); `VersionRouter.pm:74` → block form (its
      live-path test first, failing). Every remaining caller of the old `capture_cmd`/
      `run_quiet` moves to `CWF::IO` in this commit (`Common.pm`'s own `md_section`
      at :1987, which keeps its list-context `($code, $status)` call and reads a
      signal-killed child as a failure, never as code 0; `task-workflow.d/delete:30`,
      `Fixtures.pm:467,496`, and the `t/` files `git grep -w` lists, checking each
      scalar-context use against D6), and the originals, with `Common.pm:296`'s
      list-form `exec`, are deleted here.
- [ ] **Verdicts** (b- FR4): `SecurityReview.pm:533,608` and `ReviewCapture.pm:377`
      decode strictly; an undecodable report classifies `error` (test fails first).
- [ ] **Display** (§5): content output uses `display`; quoted values keep `printable`.

### Step 3: Scripts and hooks (§1c, §2 script rows, §6, §7) (7 h)
- [ ] `init_script()` first in all 61 scripts, replacing the 17 `check_perl5opt()`
      calls, the 6 STD-handle `binmode`s and the 3 `@ARGV` decodes (§7);
      `cwf-markdown-reader:95` and `cwf-check-tree-symlinks:103` stop decoding path
      arguments (A7). Text options are decoded with `decode_text` where parsed (D3).
- [ ] Each script's §1c sites converted; each `print` of a bytes path for a program
      goes through `print_bytes`, one for a person through `display` (N7, A7). JSON
      that carries an on-disk name decodes it, and fails naming the path via `display`
      when it does not decode (A7).
- [ ] `pod_usage` for the 15 `pod2usage` calls in 7 scripts; the three `binmode …
      ':raw'` lines before them go (A5). `cwf-markdown-reader.md` § "Help text" updated
      in the same commit as `cwf-markdown-reader`.
- [ ] `cwf-detect-merges` and `cwf-check-tree-symlinks` are converted like every other
      script (owner decision, d- round 1); `cwf-detect-merges` keeps its always-exit-0
      contract.
- [ ] Gating hooks per §6, each input transform inside the hook's existing malformed-
      input handling; `pretooluse-bash-tool-check` stays fail-open. b- AC7's tests in
      the same commit.
- [ ] `security-review-changeset` (b- FR5): `read_verdicts` reads bytes and decodes per
      line; a bad `Summary:` line loses only its summary, a bad byte elsewhere adds
      `# note wf-undecodable <path>` beside the decodable verdicts; `scrub_summary`
      decodes, applies `record_free_text_ok`, then its existing byte layer. AC3 seeds,
      the passing `—` seed included; tests fail first where the behaviour is new.
      `cwf-agent-shared-rules.md` byte-layer table and the two inventory rows updated.
- [ ] `review-report-preserve` and `migrate-v2.1-to-v2.2 --write` (b- FR6, D10): every
      input read and decoded before the first write; `wrote:`/`not written:` on a
      later failure (303.1 AC5a injected-failure tests).
- [ ] `alignment-resolve` (A6): the four `*-invalid-utf8` codes with their stated
      dispositions.
- [ ] `cwf-claude-settings-merge` keeps its `->latin1` round trip (A8; test that a
      user's non-ASCII bytes survive a merge). `tool-check-seed`'s exclusive create and
      `cwf-git-hook-dispatch` `run_part` keep their own code (A3).
- [ ] `cwf-apply-artefacts`: the dying-helper callers
      (`:247,254,535,620,729,731,1220,1231,1264,1268`) check `defined` and die with
      `$why`/`$detail`, each with a failure-path test asserting the message (NFR2);
      its temp files (`:907-913`) → `tempdir(CLEANUP => 1)` + `write_bytes`; its prompt
      (`:382`) → `read_stdin_line`.
- [ ] `plan-mechanical-check:237` moves to list context (A9).
- [ ] `security-review-classify:119`, `ReportPreserve.pm:39` and `Common.pm`'s own
      `context_records_of` (:1607) import `read_context_block` from `CWF::IO`;
      `Common::read_context_block`, `_read_context_block` and the export are deleted in
      that commit; the paths through `context_records_of` are already covered by
      `t/cwf-record-code-review-disposition.t`, `t/review-report-preserve.t`,
      `t/run-marker-contract.t`, `t/closure-gate.t` and
      `t/checkpoint-commit-staging.t`.
- [ ] The helpers whose last caller was a script are deleted here.

### Step 4: Spawns (§3) (2 h)
- [ ] Five of the six live shell paths (the sixth, `VersionRouter.pm:74`, is Step 2's),
      each test failing on the baseline: `command-helpers/context-manager:18`,
      `command-helpers/task-workflow:17`, `command-helpers/workflow-manager:17`,
      `command-helpers/task-workflow.d/create:20`, `cwf-manage:450`, run with no
      arguments from a checkout whose path holds a space, `;` and `$` (b- AC8).
- [ ] The other failing §3 sites (`cwf-checkpoint-commit:188`, `cwf-manage:440,467`; the
      ninth, `Common.pm:296`, is Step 2's deletion) to block form; `cwf-detect-merges:47`,
      `status-aggregator-v2.0:135`/`-v2.1:246`, `security-review-changeset:2321` onto
      `capture_git`/`run_quiet` (deleting `_git_line`, `git_check`); the script backtick
      sites (`checkpoints-branch-manager:20,28`, `context-manager.d/location:14`,
      `pretooluse-planning-write-guard:113` and any others the grep finds) →
      `capture_git`.
- [ ] §3 ticked off in f-; the b- AC8 grep for backtick, `qx` and `readpipe` is clean.

### Step 5: `t/` (§9) (3 h)
- [ ] Fixtures `write_file`/`read_file` on `write_bytes`/`read_bytes` (D12). Fixtures
      passes `mode => (0666 & ~umask)` when no mode is given and unlinks first, so
      today's behaviour is kept; `read_file` keeps its scalar `undef`-on-failure
      contract and passes `follow => 1`, so it still reads through a symlink as today
      (303.1.3's guard needs an exemption for it).
- [ ] `reseal`, `provision_manifest_paths` and `GitHooks::write_hashes` use
      `read_json`/`write_json`; the layer-free `open '>'` sites → `write_file`.
- [ ] The §9a local helpers → Fixtures imports, or `CWF::IO` imports where a test needs
      text or JSON.
- [ ] The 24 `tempfile(` sites → `tempdir` + `write_bytes`; `tempdir` stays (A3).
- [ ] Left for 303.1.3's exemption set: `Test::More->builder` `binmode` (4 files),
      `run_cmd`'s redirects and tempfiles, the `t/cwf-manage-update.t` `sysopen` lock
      tests, and Fixtures `read_file`'s `follow => 1`; f- adds each to
      `site-inventory.md` §1d.

### Step 6: Validation (0.5 h)
- [ ] b- AC5 grep (scoped to `.cwf/` and `t/`, comments ignored) and the ported-subtest
      name check; `CWF::Common` defines none of the moved names (`capture_cmd`,
      `run_quiet`, `read_context_block`), and every remaining call to one in
      `Common.pm` resolves to an import from `CWF::IO`; b- AC8 grep; NFR1 medians re-measured (AC12).
- [ ] `prove -rQ t/` and `cwf-manage validate` pass; sealed records and disposition
      digests verify.
- Estimate total: 23 h (a- f- estimate).

## Code Changes
### Before
```perl
my ($bytes, $why) = read_regular($path);           # symlink reads as 'unreadable'
return 'off' if !defined $bytes;                   # any failure reads as "not configured"
```

### After
```perl
my ($data, $why, undef, $detail) = read_json($path);   # strict decode, then parse
return 'off'     if !defined $data && $why eq 'absent';
return 'enforce' if !defined $data;                    # symlink, not-regular, invalid-*
```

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

## Review: implementation

Run key: `75d68f6ed7d0-1792051393`

### Improvements Review

**State**: no findings

Summary: this round only fixed earlier findings (a null JSON file now reads as invalid, and Common's own context_records_of moves to the new read_context_block import) with no new parts; minor: the added clause about running the two scripts' paths is already covered by their existing test files

### Misalignment Review

**State**: findings

Summary: last round's gap is fixed (Common's own context_records_of now moves to the new IO module with the other importers); minor: the plan adds a rule that a JSON null or bare-scalar file reads as invalid-json but files it under design changes, and the design does not contain it

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.2-chore-route-all-file-and-process-io-through-cwfio/plan-reviews/implementation/75d68f6ed7d0-1792051393/misalignment.md`

### Robustness Review

**State**: findings

Summary: all three earlier fixes have landed; minor: the commit that deletes Common's old run_quiet does not list Common's own md_section call to it, so that commit breaks the call at run time until a test catches it

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.2-chore-route-all-file-and-process-io-through-cwfio/plan-reviews/implementation/75d68f6ed7d0-1792051393/robustness.md`

### Security Review

**State**: no findings

Summary: the latest edits make a JSON null file read as invalid and so fail closed, and move Common's internal context-block read onto the new module with tests; neither adds attack surface, and the shell-free spawns and env scrub stay intact

### Best-Practice Review

**State**: no findings

Summary: the null-JSON rejection and the move of Common's internal read_context_block caller fit the Perl practices: a failed read now carries a reason instead of looking like success, tests are added, and a helper is deleted only after its last caller moves

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps executed as planned, plus `each_line` and `head => N` (owner choice, f- fix round 1).

## Lessons Learned
Plan the subtask split by changeset size, not by kind of site.

## Review: Owner Choice (Waived)

**State**: waived

Both round-4 findings are one-line step-list additions (md_section caller, d- addition label); no lens raised anything else.

```text
round 75d68f6ed7d0-1792051393 digest-of-round a41ffe1721c2
superseded re-review
superseded re-review
digest c355fcf7bbfa
```
