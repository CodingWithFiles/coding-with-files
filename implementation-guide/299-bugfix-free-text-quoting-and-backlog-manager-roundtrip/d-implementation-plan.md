# free text quoting and backlog manager roundtrip - Implementation Plan
**Task**: 299 (bugfix)

## Task Reference
- **Tracker ID**: internal-299
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/299-free-text-quoting-and-backlog-manager-roundtrip
- **Template Version**: 2.1
- **Review Anchor**: d6c24570452140b610eaebae41449ad9f4d659ec
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement free text quoting and backlog manager roundtrip following the approved design and requirements.
Design: `c-design-plan.md` D1–D7. Binding exclusions from it, restated:
- the repository is **not** an allowed base for free-text files: scratch only;
- `t/backlog-roundtrip-live.t`'s assertion is not changed;
- live `BACKLOG.md`/`CHANGELOG.md` are not rewritten by `normalise` to silence a report;
- the inline `--description=`, positional why-message and `--title=` forms are kept.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Common.pm`:
  - add and export `$LINE_BREAKING` (moved from the copier);
  - add and export `read_free_text_file($path, %opt)` (D2), composing `_scratch_levels`,
    `owned_and_private`, `path_contained`, `read_regular` and a strict decode.
- `.cwf/lib/CWF/Backlog.pm`: add and export `canonical_diff($tree)` (D5).
- `.cwf/scripts/command-helpers/backlog-manager`:
  - `%FREE_TEXT_KEYS`; `parse_args` records `--<key>-file` (unknown key refused, and `--k`
    with `--k-file` refused);
  - resolution in `main` after `--help`, per subcommand;
  - `assert_structure` canonical check on a clean parse;
  - GLOBAL-003 in `cmd_validate`;
  - `cmd_add` builds its entry via `parse_tree_string` and checks the title and
    (key, value) round-trip (D7);
  - `normalise` scoped to legacy entries, with byte-accurate counts and sizes and a per-entry
    dry-run listing (D6);
  - unlink consumed input files on success;
  - usage text;
  - drop the `validate_read_path_allowlist` import.
- `.cwf/scripts/command-helpers/template-copier-v2.1`: import `$LINE_BREAKING`;
  `--description-file`; exactly one of the two forms; unlink on success; usage and header.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit`: `--message-file` in `GetOptions`;
  `@ARGV` 2-or-3 rule; unlink on success; usage.
- `.cwf/lib/CWF/ArtefactHelpers.pm`: delete `validate_read_path_allowlist` and its export.

### Supporting Changes (shipped docs and skills, D4)
- `.cwf/docs/conventions/shell-hygiene.md`: rewrite the "Single-quote free text" bullet as
  "Free text goes in a file."
- `.cwf/docs/conventions/tmp-paths.md:56`: correct the `mkdir -m 0700 -p` mode claim
  (Step 2).
- `.cwf/docs/skills/checkpoint-commit.md`: `:13` and `:35` use `--message-file`; `:16`
  citation wording; the `:175` manual procedure uses `git commit -F … && rm -f …`.
- `.cwf/docs/skills/retrospective-extras.md`:
  - `:89` and `:166` use `git commit -F` + `rm -f`;
  - Step 8.2/8.3 move to `backlog-manager retire`/`add` with file forms.
- `.claude/skills/cwf-new-task/SKILL.md`: the mkdir moves before create; `--description-file`;
  citation wording at `:113`.
- `.claude/skills/cwf-new-subtask/SKILL.md`: the same as `cwf-new-task`.
- `.claude/skills/cwf-backlog-manager/SKILL.md`:
  - `:20` and `:88` state the property (FR4);
  - document the `--<key>-file` forms;
  - lookups prefer `--id`;
  - `add` canonicalises blank-line placement;
  - non-canonical files are refused, with the `normalise` repair.
- Any further site the FR3 search finds.
- `.cwf/security/script-hashes.json`: refresh every hash-tracked file touched.

### Tests
- New `t/common-read-free-text-file.t` covers D2. Every refusal branch, plus success.
- `t/template-copier-*`: new `t/template-copier-description-file.t`.
- `t/checkpoint-commit-*`: new `t/checkpoint-commit-message-file.t`.
- `t/backlog-manager.t`:
  - Task 140 subtests (`:509-561`) rewritten: out-of-scratch refused, scratch accepted;
  - new subtests for `--<key>-file`, GLOBAL-003, the mutator refusal, `add` parse-built
    entries, and normalise.
- `t/artefacthelpers.t`: remove the `validate_read_path_allowlist` block (`:294-328`, including the
  non-existent-path case and the unreadable-file SKIP block) and
  its import (`:21`).
- `e-testing-plan.md` owns the case list.

- **Deletes**: validate_read_path_allowlist

  The mechanical check lists its remaining references:
  - the code and test references in `ArtefactHelpers.pm`, `backlog-manager`,
    `t/artefacthelpers.t` and `t/backlog-manager.t` are removed by Steps 6–7;
  - the mentions in finished task directories and `CHANGELOG.md` are history and stay;
  - the two `BACKLOG.md` mentions are re-read at Step 9. An entry premised on the deleted
    function is amended through `backlog-manager modify` in this task's retrospective, not
    silently left stale.

## Implementation Steps
Each step is test-first: write the failing test, implement, go green, then move to the next.
Keep a `prove` of the touched files green at every step. The full `prove -r t/` runs at
Step 9.

### Step 1: FR3 enumeration (before any edit)
- [ ] Run the search over the installed surface and record the command and its result in
      `f-implementation-exec.md`:
      `git grep -n -E "commit -m|--description=|--title=|--body=|--note=|--status=|--identified-in=|--exact-title=|cwf-checkpoint-commit [^ ]+ [^ ]+ '|'\\\\''|list-form|array element" -- .claude/skills .claude/agents .cwf/docs .cwf/templates INSTALL.md`
- [ ] Classify each hit as free text (fix) or not (record why: fixed string, Perl
      `system LIST` prose, reference doc).

### Step 2: Shared reader (`CWF::Common`)
- [ ] Move `$LINE_BREAKING` into `CWF::Common`, export it, and import it in the copier.
      There is no behaviour change, and the existing copier tests prove that.
- [ ] `read_free_text_file`, in this order:
  1. `_scratch_levels(create => 0)`: refuse `symlink_parent`/`absent`/`not_a_repo` by name.
  2. Both levels (`$SCRATCH_BASE` and the parent), via `lstat`: a real directory, **owned by
     `$>`**, and **not group- or other-writable**.
     - Deliberately **not** `owned_and_private`, which also requires no group/other *read*.
       GNU `mkdir -m 0700 -p` applies `-m` only to the last directory, so under umask 022 a
       freshly created base and parent are 0755. `owned_and_private` would then refuse every
       read on a default adopter host, permanently.
     - The property that matters is that no other uid can write there or swap a file. That
       is ownership plus no group/other write.
     - The refusal names the level and the repair: `chmod go-w <level>`, or remove the level
       if it is not yours.
  3. If `-e $path` fails: `no such file (did the Write land?)`.
  4. `path_contained($path, $parent)`, else `not under the CwF scratch directory`.
  5. `read_regular($path, max => 65536)`, mapping `absent`/`unreadable`/`oversize` to
     messages.
  6. Owner `$st->[4] == $>`.
  7. Decode with the reliable idiom (`$@` captured, false return not mistaken for failure):
     `my $s; eval { $s = decode('UTF-8', $octets, FB_CROAK); 1 } or do { my $err = $@;
     die "$flag: not valid UTF-8\n" };`. A file containing just `0` must succeed.
  8. Strip one trailing `\n`.
  9. Characters: single-line refuses `$LINE_BREAKING`; multi-line refuses `$LINE_BREAKING`
     except `[\t\n]`.
  10. Empty or whitespace-only → refuse.
- [ ] `.cwf/docs/conventions/tmp-paths.md:56`: correct the comment "`-p` creates base,
      parent, then leaf, 0700 on all". `-m` sets only the leaf. Say what the parents get
      (umask) and why that is acceptable (the reader checks owner and no group/other write).
- [ ] **Unlink rule, shared by all three helpers**: `unlink` the consumed path once the
      helper's write or commit has succeeded. If `unlink` fails:
      `[CWF] WARNING: <helper>: could not remove <path>: $!`. The exit status is unchanged.

  It returns the value. Its signature: `read_free_text_file($path, flag => '--x-file',
  single_line => 1)`. Every die message starts `$flag: `, and the caller adds its own
  `[CWF] ERROR: <helper>:` prefix.

### Step 3: `template-copier-v2.1`
- [ ] Parse `--description-file=(.+)`. Exactly one of `--description` and
      `--description-file`; else `die_msg`.
- [ ] Resolve it through `read_free_text_file(single_line => 1)` before the existing
      control-character check, which then runs unchanged on the value.
- [ ] After a successful copy, unlink the description file per the shared unlink rule
      (Step 2).
- [ ] Update the header usage and `usage()`.

### Step 4: `cwf-checkpoint-commit`
- [ ] `GetOptions('co-developed-by=s' => \$attr, 'message-file=s' => \$msg_file)`. Valid
      when `@ARGV == 2` with `$msg_file` defined, or `@ARGV == 3` without. Anything else
      prints the usage, naming both forms.
- [ ] Resolve `$why` **immediately after argv validation (around `:50`), before any gate,
      `status_set` or `git add`**. A bad message file must never leave the phase marked
      Finished and staged but uncommitted, which is the state the closure-gate comment at
      `:91-94` exists to prevent.
      - Call `eval { $why = read_free_text_file($msg_file, flag => '--message-file'); 1 }`
        and, on failure, `warn "$PROG: $@"; exit 1`, matching the script's style, so no
        library die escapes with exit 255.
      - The rest of the flow is unchanged (wrap, gates, commit).
- [ ] Unlink `$msg_file` **as soon as `git commit` succeeds**, before and regardless of
      `cwf-manage validate`. Validate is non-fatal, and tying the unlink to it would leave a
      stale `why.txt` behind after a successful commit. The shared unlink rule applies.

### Step 5: `CWF::Backlog` canonical predicate, locator and rule record
- [ ] A private `_first_line_diff(\@got_lines, \@want_lines)` is the **one** "first
      differing line" locator. It returns `{line, got, want}` (1-based) or `undef`.
      - `got`/`want` are displayed chomped. A line present on both sides but differing only
        by its terminator is shown with a visible marker (`«…» (no final newline)`), so the
        two never read identically.
      - Past the end of either side it shows `«end of file»`.
- [ ] `canonical_diff($tree)` splits the joined `_source_lines` and `serialize_tree($tree)`
      into lines and calls the locator.
- [ ] `canonical_error($tree, $path, %opt)` (exported) returns `undef`, or the full GLOBAL-003
      record `{file, line, rule => 'GLOBAL-003', severity => 'error', message}`.
      - `got`/`want` go through `CWF::Common::printable`.
      - The message carries the repair:
        - when `$opt{normalisable}` is true: `run \`backlog-manager normalise\`; it changes
          only blank-line placement`;
        - otherwise: `edit line N to match the expected text`. That is FR7's "the message
          states the exact edit", for when another rule blocks `normalise`.
      - This is the **single** builder. `cmd_validate` pushes the record and `assert_structure`
        dies with its `message`, as every other rule record is built in `CWF::Backlog`.

### Step 6: `backlog-manager`
- [ ] `%FREE_TEXT_KEYS = (title => {single => 1, subs => [qw(add)]}, body => {single => 0,
      subs => [qw(add)]}, status => …, 'identified-in' => …, note => {subs => [qw(retire)]},
      'exact-title' => {subs => [qw(modify delete retire)]})`. Fill in each key's subcommand
      set from the current `cmd_*` option use.
- [ ] `parse_args`:
  - record `--<k>-file` into `$opts{_files}{<k>}`;
  - die on an unknown `<k>`;
  - die if both `$opts{<k>}` and the file form are set.

  `parse_args` keeps its current signature and return shape.
- [ ] In `main`, after `--help` and before the handler:
  - for each recorded file key, die if the subcommand does not take it;
  - otherwise set `$opts{<k>} = read_free_text_file(…)`;
  - after the handler returns 0, unlink the recorded paths per the shared unlink rule
    (Step 2).
- [ ] Delete `cmd_add`'s `--body-file` branch and the `validate_read_path_allowlist` import.
      `--body-file` now arrives through the table.
- [ ] **"Normalisable"** = the parse has no errors (`!@$errs`), **and** the file's own
      validator (`validate_backlog_tree`/`validate_changelog_tree`) has no hard error. Those
      are exactly the conditions under which `_normalise_one` would not die: parse errors,
      AC5c and the post-canonicalisation validate.
- [ ] `assert_structure($errs, $tree, $path)`: after the existing checks, if `!@$errs` and
      `canonical_error(…, normalisable => <as above>)` is defined, `die_user` with its
      message.
      - A file that is non-canonical **and** missing a key is refused with "edit line N"
        rather than "run normalise".
      - The repair order is then: fix the blank line by hand, then `modify` fixes the key.
        This is recorded as an accepted narrowing of today's behaviour, where `modify` would
        silently re-space other entries. FR9 forbids that.
- [ ] `cmd_validate`: for each file with no global/parse errors, push `canonical_error(…)`
      when defined, using the same `normalisable` rule. Validate already holds that file's
      validator result.
- [ ] Add `use Encode qw(encode);` to `backlog-manager`; `cmd_add` needs it.
- [ ] `cmd_add` (D7):
  - compose `"## Task: $title\n\n" . join('', map {"### $_->{key}: $_->{value}\n"}
    @metadata) . "\n$body\n"`;
  - `parse_tree_string(encode('UTF-8', …), 'backlog', '<add>')`;
  - refuse unless there is exactly one entry and no errors, the title is equal, and the
    metadata pairs are equal (key and value, in order). Name the field, or the body line
    (`line - (header + metadata + 2)`). A parse error is mapped the same way: an error on
    the heading line names `--title`, an error in the metadata block names that key, and an
    error below names the body line. A CRLF inline `--body` (GLOBAL-001 on `<add>`) is
    reported against `--body`;
  - `add_entry` the parsed entry, after deleting its parse-only fields (`header_lineno`,
    `lineno`).
- [ ] `_normalise_one` (D6):
  - `my @legacy = grep { !@{$_->{metadata}} } entries`;
  - canonicalise only those; run the intro step only if `@legacy`;
  - `changed = @legacy_changed || defined canonical_diff($pre_tree)`;
  - early "already canonical";
  - **per-entry slice, defined exactly**:
    - entry *i*'s source is `_source_lines` from its `header_lineno` up to, but not
      including, entry *i+1*'s header (or the end of file);
    - it is compared with `CWF::Backlog::_serialize_entry($e) . ("\n" unless last)`
      (fully qualified; not exported), through the shared `_first_line_diff`;
    - so the blank separator is part of both sides and a doubled separator counts;
  - the count is the entries with a difference;
  - an intro-only change (from the start of the file to the first header) is reported
    separately ("intro changed"), so a write is never reported as "0 entries";
  - sizes in encoded bytes;
  - `--dry-run` lists each changed entry (printable title, the locator's printable
    `got`/`want`).
- [ ] Usage text for every subcommand lists the `--<key>-file` forms, and says `add`
      canonicalises blank-line placement.

### Step 7: `CWF::ArtefactHelpers`
- [ ] Delete `validate_read_path_allowlist` and its export. Remove its block (`:294-328`)
      and import (`:21`) from `t/artefacthelpers.t`.

### Step 8: Shipped docs and skills (D4)
- [ ] Edit each site listed under Supporting Changes, plus Step 1's additions. Each
      template's steps:
  1. take `scratch` from `CWF PATHS`;
  2. `mkdir -m 0700 -p <scratch>/task-<N>`;
  3. Write `<scratch>/task-<N>/<fixed-name>`;
  4. run with `--…-file=` (or `git commit -F <path> && rm -f <path>`).

  Fixed names are `description.txt`, `why.txt`, `commit-msg.txt`, `title.txt`, `body.txt`.
- [ ] Re-run the Step 1 search. Every remaining hit has a recorded reason.

### Step 9: Integrity and full validation
- [ ] Refresh `script-hashes.json` for every touched hash-tracked file, per `hash-updates.md`.
- [ ] Restore each touched script to its recorded mode: `cwf-manage fix-security`, then
      `stat` to confirm.
- [ ] `prove -r t/` green; `cwf-manage validate` OK; `backlog-manager validate` silent on
      the live files; `backlog-manager normalise --dry-run` reports "already canonical" for
      both.

## Code Changes
### Before (`backlog-manager` `cmd_add`, the root of the opaque refusal)
```perl
my @body_lines = split /^/, $body;
trim_blank_lines(\@body_lines);
my $new_entry = { …, subsections => [], body_raw => \@body_lines };
```

### After
```perl
my $text = "## Task: $title\n\n" . $meta_lines . "\n$body\n";
my ($t, $errs) = parse_tree_string(encode('UTF-8', $text), 'backlog', '<add>');
# one entry, no errors, title and (key,value) pairs equal → add_entry($tree, $t->{entries}[0])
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

## Decomposition Check
- [ ] **Time**: >1 week? No (9 steps, ~3–4 h).
- [ ] **People**: >2? No.
- [x] **Complexity**: two areas.
- [ ] **Risk**: isolation? No.
- [x] **Independence**: yes. Steps 2–4 are independent of Steps 5–7.

The owner asked for one task.

## Plan Review — implementation

Plan revision reviewed: `99d9f2edcd73ec783841e5f9ca590809652cc190`
Run key: `99d9f2edcd73-1791201221`

### Security Review

**State**: findings

Summary: free-text checks are sound, but the plan never says the GLOBAL-003 validate message and the dry-run's differing line are escaped, and validate prints messages raw, so hand-edited BACKLOG control bytes would reach model-read stderr unescaped

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/implementation/99d9f2edcd73-1791201221/security.md`

### Best-Practice Review

**State**: findings

Summary: two Perl error-handling gaps: the checkpoint-commit and backlog-manager plan steps don't say what a failed unlink of a consumed input file does, and the free-text reader's decode uses a bare eval that would refuse a valid file containing just 0

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/implementation/99d9f2edcd73-1791201221/best-practice.md`

### Improvements Review

**State**: findings

Summary: normalise's per-entry change count and dry-run listing would add a second first-differing-line locator beside the new canonical check instead of sharing one; the test-deletion range for the removed read-path helper stops 18 lines short

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/implementation/99d9f2edcd73-1791201221/improvements.md`

### Robustness Review

**State**: findings

Summary: checkpoint-commit's message-file read may run after the phase is marked Finished and its unlink waits on non-fatal validate (stale why.txt); normalise advice still dead-ends on missing-key files and now blocks the modify repair; mkdir -p leaves scratch parents 0755 under umask 022 so the new ownership gate refuses every read; canonical diff and normalise entry count mis-report edge cases

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/implementation/99d9f2edcd73-1791201221/robustness.md`

### Misalignment Review

**State**: findings

Summary: GLOBAL-003 rule record and message are hand-built twice inside backlog-manager (validate and the mutator guard) although every other rule record is built in CWF::Backlog; build it once beside canonical_diff

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/implementation/99d9f2edcd73-1791201221/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- Steps 1–9 executed in order; deviations in f-.

## Lessons Learned
- The plan did not foresee that existing "valid" fixtures were non-canonical. A new
  validity rule should include a step to run the suite against it before writing
  the rule's own tests.
