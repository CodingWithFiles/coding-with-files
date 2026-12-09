# privacy path normalisation overrides acceptances - Implementation Plan
**Task**: 321 (bugfix)

## Task Reference
- **Tracker ID**: internal-321
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/321-privacy-path-normalisation-overrides-acceptances
- **Template Version**: 2.2
- **Review Anchor**: f8d00a888c961d2ef5e3ff7d26e7419578679d0d
- **Reviewers launched**: best-practice,improvements,misalignment,privacy,robustness,security

## Goal
Implement c- D1–D6: one home rule and a source-form classifier in `CWF::ReportPreserve`,
the `source-record` writer and the home-aware reader in `cwf-manage`, and the installer's
call and refusals, with the dash-led source refusal the owner folded in.

## Trade-offs
- **Spends / buys**: spends Simple and Efficient (about 125 production lines over three
  files, one new subcommand) to buy Correct: a working `cwf_source` after a review round,
  no home path in a fresh install's commit, and the `ls-remote` option-injection closed.
- **Expected size**: 125
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/ReportPreserve.pm` — placeholder constants; `user_home`,
  `home_locations`, `source_form` (exported); `private_locations` and `_normalise_once`
  use them. No behaviour change to either.
- `.cwf/scripts/cwf-manage` — `resolve_home_form`, called from `resolve_source`;
  `cmd_source_record` and its dispatch/help entries; `--` before the source in the
  `ls-remote` (:626) and `clone` (:768) calls; `display` on the source in all seven
  messages that print it (:605, :624, :627, :633, :767, :769, :891).
- `scripts/install.bash` — pre-clone refusal of a home-form, dash-led or
  newline-holding `CWF_SOURCE`, and `--` before it in the clone (:492); the `source-record` call and
  fallback before the version write (:461–469).

### Supporting Changes
- `.cwf/security/script-hashes.json` — re-record `cwf-manage` and
  `CWF::ReportPreserve`: edit each `sha256` entry in the same commit, as
  `.cwf/docs/conventions/hash-updates.md` says.
- `t/cwf-source-home-form.t` (new) — the cases e- specifies.
- `t/cwf-manage-resolve-source.t` — stays as is; it already loads `cwf-manage` with
  `die_msg` overridden, the pattern the new test reuses.
- `COMMANDS.md` — a `source-record` row in the `cwf-manage` table, marked
  installer-internal.
- `CHANGELOG.md` — the Notable note (c- D5), written at j- with `backlog-manager
  changelog`.

## Implementation Steps
### Step 1: Tests first
- [ ] Write `t/cwf-source-home-form.t` from e-'s cases; run it and see each new case fail.

### Step 2: `CWF::ReportPreserve` (D1)
- [ ] Lift the five literals out of `_normalise_once` into file-scope `my` constants
  beside `$AGENT_BASE_FORM` (which stays `our`, existing interface): `$HOME_FORM` (`~`), `$GLUED_HOME_FORM` (`{homedir}`),
  `$REPO_FORM` (`<repo>`), `$SCRATCH_FORM` (`<scratch>`), `$DASHED_HOME_FORM` (`-~`);
  `_normalise_once` uses them.
- [ ] `user_home()`: `$HOME_OF->()`; `(undef, 'location-undetermined', …)` when undefined,
  empty or not absolute; `(undef, 'home-is-root', …)` for `/+`.
- [ ] `home_entries($home)` (private): the realpath (`location-undetermined` on
  failure), then the `home` and `dashed-home` entries exactly as lines 136–140 build
  them. No `/` branch: that test lives only in `user_home`.
- [ ] `home_locations()`: `user_home()` then `home_entries`.
- [ ] `private_locations()`: only the home parts change — lines 111–114 become a
  `user_home()` call at the same point, refusing only on `location-undetermined`; lines
  132–141 become, at the same point, today's warning on `home-is-root` (no home
  entries), else a `home_entries($home)` call. The repo and scratch entries (116–130) are
  untouched, so every refusal and warning keeps today's order and `$detail` text.
- [ ] Add the `CWF::IO` (`encode_text`, `print_bytes`) and `CWF::ReportPreserve`
  imports `cwf-manage` needs.
- [ ] `source_form($value)`, in this order: `unresolvable` when the value contains any
  of `$GLUED_HOME_FORM`, `$REPO_FORM`, `$SCRATCH_FORM`, `$DASHED_HOME_FORM`,
  `$AGENT_BASE_FORM` (quoted with `\Q…\E`); then `home` for exactly
  `$HOME_FORM`/`file://$HOME_FORM` or a value starting with either plus `/`; else
  `other`.
- [ ] Add the three functions to `@EXPORT_OK`.
- [ ] Run `t/report-preserve.t` and the privacy tests: unchanged and green.

### Step 3: `cwf-manage` reader (D3, D6)
- [ ] `resolve_home_form($value, $origin)`:
  - works in bytes, as `CWF::IO` keeps paths: a record value is encoded with
    `encode_text` (it was decoded by `read_text`, so this cannot fail); the env value
    and `user_home()` are bytes already. No decode, so no decode failure (refines c- D3's
    character join, which would refuse a working non-UTF-8 source);
  - leading `-` → FR5 stop, why `it starts with "-"`;
  - `source_form` `unresolvable` → FR5 stop, why `it holds a placeholder the privacy
    step wrote`;
  - `home` → `user_home()` (FR5 stop on refusal) replacing the leading `~` (keep any
    `file://` prefix);
  - `other` → unchanged.
- [ ] FR5 message via `die_msg`: `The CwF source ` . `display($value)` . ` (from:
  $origin) cannot be used here: $why. Set CWF_SOURCE to the source's absolute path or
  URL.`
- [ ] `resolve_source` returns `(resolve_home_form($chosen, $origin), $origin)`.
- [ ] In `cmd_list_releases` and `cmd_update`, take `my $shown = display($source)` once
  after `resolve_source` and use it in every message that prints the source (:624,
  :627, :633, :767, :769, :891); wrap the recorded source in `cmd_status` (:605) in
  `display()` too; add `'--'` before `$source` at :626 and :768.

### Step 4: `cwf-manage source-record` (D2)
- [ ] `cmd_source_record`: exactly one argument, else usage to stderr and exit 2. Run
  `normalise_paths($src, $locs, literals_only => 1)` with `home_locations()`'s list;
  print the result only when `source_form` says `home`, else the source as given. On a
  `home_locations()` refusal, print the source as given and a note (`display`) on
  stderr. Every stdout write uses `print_bytes`: STDOUT carries the UTF-8 layer, so a
  plain `print` would double-encode a non-ASCII byte. Exit 0.
- [ ] Dispatch `'source-record' => sub { cmd_source_record(@ARGV) }`; one help line
  marked for the installer's use.

### Step 5: `install.bash` (D2, D4, D6)
- [ ] In `main`, before the clone: `case "$CWF_SOURCE"` refusing `'~'`, `'~/'*`,
  `'file://~'`, `'file://~/'*`, `-*` and any value holding a newline, each with `die`
  and the FR5 wording (a dash-led source would otherwise be recorded and then refused
  by every update); clone with `git clone --quiet -- "$CWF_SOURCE" …`.
- [ ] Before the heredoc: `local recorded="$CWF_SOURCE" out="" rc=0`;
  `out=$(.cwf/scripts/cwf-manage source-record "$CWF_SOURCE") || rc=$?`; use `$out`
  only when `rc` is 0 and `$out` is non-empty and holds no newline; otherwise log the
  D2 NOTE. The heredoc writes `cwf_source=$recorded`.

### Step 6: Hashes, suite, validate
- [ ] Re-record the two hashed files; `cwf-manage validate` clean.
- [ ] Full suite `prove -rQ -j16 t/` green.

## Code Changes
### Before (`cwf-manage`, `resolve_source`)
```perl
return ($env,  'CWF_SOURCE env var') if defined $env  && $env  ne '';
return ($file, '.cwf/version')        if defined $file && $file ne '';
```

### After
```perl
return (resolve_home_form($env,  'CWF_SOURCE env var'), 'CWF_SOURCE env var')
    if defined $env  && $env  ne '';
return (resolve_home_form($file, '.cwf/version'), '.cwf/version')
    if defined $file && $file ne '';
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
0 of 5 signals: one rule, its writer and its reader, about 125 lines.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

## Review: implementation

Run key: `cc408ce6c1ab-1796820382`

### Best-Practice Review

**State**: no findings

Summary: the implementation plan is consistent with the Perl and design best-practice sources; the shared private home helper, file-scope placeholder constants and byte-safe output all follow them

### Improvements Review

**State**: no findings

Summary: the round 3 changes (a private home_entries helper, display on the status line, print_bytes on every source-record write) are the smallest way to keep private_locations' order and the source escaping; the plan reuses the existing normaliser, IO helpers and installer call pattern, and no smaller option was found

### Misalignment Review

**State**: no findings

Summary: the implementation plan reuses the privacy module's home rule and normaliser, the CWF::IO byte and escaping helpers and the installer's existing cwf-manage fallback pattern; the agent temp-base placeholder is now among the unresolvable forms

### Privacy Review

**State**: no findings

Summary: the implementation plan and its changeset name only public CwF modules, scripts, line numbers, placeholder source forms, commit hashes and repo-relative report paths; nothing about the owner's machine, people or organisation

### Robustness Review

**State**: findings

Summary: a home directory of / is now rejected by the new home lookup before the privacy step's warn-and-continue branch, so the plan either turns today's warning into a refusal or reorders it, and the moved warning branch can never run

Report: `implementation-guide/321-bugfix-privacy-path-normalisation-overrides-acceptances/plan-reviews/implementation/cc408ce6c1ab-1796820382/robustness.md`

### Security Review

**State**: no findings

Summary: the source is refused when it starts with a dash or holds a newline, escaped in every message, passed to git after a double dash, and the home-expanded form never reaches the recorded version file

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
