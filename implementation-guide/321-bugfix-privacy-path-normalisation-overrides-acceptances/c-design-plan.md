# privacy path normalisation overrides acceptances - Design
**Task**: 321 (bugfix)

## Task Reference
- **Tracker ID**: internal-321
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/321-privacy-path-normalisation-overrides-acceptances
- **Template Version**: 2.2
- **Review Anchor**: 58ee2c23f8f0db2caff197f1a93f1e6767570629
- **Reviewers launched**: best-practice,improvements,misalignment,privacy,robustness,security

## Goal
Make the recorded CwF source home-free and resolvable (b- FR1–FR7) with one home rule,
owned by `CWF::ReportPreserve`, used by the privacy step, the installer's writer and
`cwf-manage`'s reader. The Task 317 rule (an own location cannot be accepted, and the
privacy step rewrites it everywhere) is not changed (b- FR6).

**Owner decision (question dialog, 2026-12-09) — scope widened:** a CwF source starting
with `-` reaches `git ls-remote` as an option and can run a command (design round 1,
security-1, pre-existing). The owner folded its fix into this task: the reader refuses
such a source, and the git calls pass `--` before it (D6). This narrows b- FR4's "every
other value is used exactly as today" by that one case.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `scripts/install.bash` (the `.cwf/version` write, line 468): **changes** — records the
  value the writer returns instead of `$CWF_SOURCE` verbatim, falling back to the verbatim
  value with a note; and refuses a home form in `CWF_SOURCE` before its clone. Trades a
  few lines of Bash (Simple, small) for FR1 and FR5 (Correct).
- `.cwf/scripts/cwf-manage` `resolve_source`: **changes** — resolves a home form and
  refuses an unresolvable form after the `CWF_SOURCE`/record precedence choice; gains the
  writer subcommand. One function stays the only reader (Simple), against ~30 lines
  (Efficient, small).
- `t/cwf-manage-update-end-to-end.t`: **stays** — its recorded-form assertions are FR4's
  regression net; the new cases go in a new test file so this slow file does not grow.
- Added — `.cwf/lib/CWF/ReportPreserve.pm` `private_locations`: **changes** — its home
  part is extracted into two exported functions it then calls, and a form classifier is
  added beside `_normalise_once`; behaviour unchanged, the privacy tests unmodified (b-
  AC5). Avoids a second copy of the home rule (Correct,
  Simple) at the cost of touching a security-relevant module (reviewed, no behaviour
  change).
- Added — `.cwf/security/script-hashes.json`: **changes** — `cwf-manage` and
  `CWF::ReportPreserve` are re-recorded (`scripts/install.bash` is not hash-tracked).

### D1 — one home rule, exposed by `CWF::ReportPreserve`
- **Decision**: extract from `private_locations` (lines 111–141) two functions, failing in
  the module's own shape, `(undef, $cause, $detail)`:
  - `user_home()` → `($home)`, or `(undef, 'location-undetermined', $detail)` when
    `$HOME_OF->()` is undefined, empty or not absolute, or `(undef, 'home-is-root',
    $detail)` when it is `/` (all of `/+`).
  - `home_locations()` → `(\@locs)` or the same failures, plus `location-undetermined`
    when the realpath fails: `user_home()` and its realpath, as the `home` and
    `dashed-home` entries `private_locations` adds today.

  `private_locations` keeps its order and output: it calls `home_locations()`; on
  `home-is-root` it warns as today and adds no home entries; on `location-undetermined`
  it refuses as today. The `/` test lives only in `user_home`.

  A third export, `source_form($value)`, classifies a source by spelling (b- Terms) and
  lives beside `_normalise_once`. The five placeholder literals `_normalise_once` writes
  today (`~`, `{homedir}`, `<repo>`, `<scratch>`, `-~`) are lifted into module-level
  constants beside `$AGENT_BASE_FORM`, and both functions use them, so a change to a form
  changes the reader with it and no spelling is written twice. `source_form` classes
  `unresolvable` on the named values `{homedir}`, `<repo>`, `<scratch>`, `-~` and
  `$AGENT_BASE_FORM`, and `home` on the `~` constant. It returns `home` (exactly `~`/`file://~`, or starting
  `~/`/`file://~/`), `unresolvable` (any placeholder or `-~` anywhere in the value), or
  `other`.
- **Rationale**: b- NFR4 requires writer and reader to use the privacy step's own home
  lookup and home replacement. `private_locations` cannot be called as it stands from an
  install: it also resolves the scratch parent, which a fresh consumer lacks (b- round 3,
  misalignment-1).
- **Trade-offs**: touches a module the privacy step depends on (Correct risk, contained by
  its unchanged tests) to remove a second copy of the rule (Correct and Simple gain).

### D2 — the writer is a `cwf-manage` subcommand, called by the installer
- **Decision**: `cwf-manage source-record <source>` prints the value to record and exits
  0. It runs `normalise_paths($source, home_locations(), literals_only => 1)`: only the
  home (and its dashed spelling) is replaced, never the repo, scratch or agent temp base.
  It prints that result only when `source_form` classes it `home`; otherwise it prints
  the source as given, so the writer never records a value the reader would refuse or
  pass through unresolved (b- FR1, FR4). If `home_locations()` refuses
  (no usable home, realpath failure), it prints the source unchanged and exits 0 with a
  note on stderr: the home `/` case records no home form (b- AC1). It has no newline
  branch: its only caller refuses a newline first (D4) and checks the output is one line
  (owner decision, design round 3).

  **Encoding**: the argument, the home and the output are bytes throughout; the
  subcommand prints with `CWF::IO::print_bytes`, so a non-ASCII path is not
  double-encoded. Its stderr notes show the value through `CWF::IO::display` (D6).

  `install.bash` calls it in the line-401 pattern, so `set -euo pipefail` cannot abort
  the install on a failure:
  `rc=0; recorded=$(.cwf/scripts/cwf-manage source-record "$CWF_SOURCE") || rc=$?`.
  It records `$CWF_SOURCE` as given, logging `NOTE: the CwF source was recorded as given;
  a review round's privacy step will make it home-free (an "Unknown command" error just
  above is expected from an older release)`, when `rc` is non-zero (an older
  pinned release has no such subcommand, or it fails), the output is empty, or the output
  holds more than one line. It never aborts and never records an empty value (b- FR1).
- **Rationale**: the installer stays Bash (b- Constraints) and already calls laid-down
  `cwf-manage`; putting the writer beside the reader keeps the record's two halves in one
  file. A separate helper script would be a second entry point with its own hash entry
  for no gain.
- **Trade-offs**: one more subcommand on a large script (Simple, small cost) against a
  new file (Simple, larger cost).
- **Known limits** (unsupported sources; the writer records them as given, and the
  privacy step's own later rewrite decides what the reader sees):
  - a home glued to more name becomes `{homedir}…`: the reader refuses it (FR5); such a
    source names another user's home in practice;
  - an scp-style source holding the local home path (`host:<home>/…`) becomes
    `host:~/…`, which the reader passes through (`other`, b- FR4) and git reads as the
    remote account's home. A `host:~/…` a user typed is legitimate, so the reader cannot
    refuse it;
  - a source inside the consumer's own repository becomes `./…` or `file://./…` under
    the privacy step's repo rule; both pass through (`other`): `file://./…` fails in git,
    and `./…` resolves against the caller's cwd. Not detected, as b- FR5 states; refusing
    a leading `./` would narrow FR4 for a typed relative path.

### D3 — the reader resolves after precedence, in `resolve_source`
- **Decision**: `resolve_source` keeps its precedence (`CWF_SOURCE`, then the record), then
  passes the chosen value through `resolve_home_form($value, $origin)`, which branches on
  `CWF::ReportPreserve::source_form` (D1) and holds no spelling of its own:
  - a value starting with `-`: `die_msg` with the FR5 message (D6);
  - **home**: replace the leading `~` with `user_home()`. Both parts are joined as
    characters: the home is decoded with `CWF::IO::decode_text`, and so is a value from
    `CWF_SOURCE` (environment bytes); a record value is already characters
    (`read_version_file`). A decode failure, or a `user_home()` refusal, gives the FR5
    message;
  - **unresolvable**: `die_msg` with the FR5 message;
  - **other**: returned unchanged (b- FR4).

  The FR5 message, matching the existing no-source failure, with `<value>` shown through
  `CWF::IO::display` (D6):
  `the CwF source <value> (from: <origin>) cannot be used here: <why>. Set CWF_SOURCE to
  the source's absolute path or URL.`
  Both callers already log `… from $source (from: $origin)`, so the resolved absolute
  source is named in their output with no new line (b- FR3).
- **Rationale**: one resolution point covers both origins and both commands (b- FR2;
  round 3 improvements-1).
- **Trade-offs**: none of note. A `~` elsewhere in a URL is `other` and passes through
  (b- FR4); a placeholder anywhere is refused, so a `-~` or mid-path `{homedir}` record
  stops plainly instead of failing in git.

### D4 — the installer refuses a home form in `CWF_SOURCE`
- **Decision**: before its clone (line 492), `install.bash` refuses `CWF_SOURCE` matching
  `~` or `file://~` at the start (bare or followed by `/`) with FR5's message, rather than
  resolving it (b- FR5). The same check refuses a `CWF_SOURCE` holding a newline, which
  would otherwise add keys to `.cwf/version` on the fallback path (D6).
- **Rationale**: resolving it in Bash would be a second home rule; the installer runs
  before any laid-down `cwf-manage` exists to resolve it. The user is told to give the
  absolute path, which is what FR7's note says too. This Bash test is the one necessary
  copy of the home-form spelling outside `source_form`, for the same reason: no Perl is
  laid down yet. It covers only the two home spellings.
- **Trade-offs**: a user who pastes a recorded value gets a refusal, not a clone (Simple
  for them, small cost) against a second home rule (Correct, larger cost).

### D5 — FR7's one-off instruction lives in the CHANGELOG entry
- **Decision**: the task's CHANGELOG entry (written with `backlog-manager changelog`)
  carries, under Notable: an install whose `.cwf/version` already reads `file://~/…` runs
  this one update with `CWF_SOURCE=file://<absolute path>`; later updates need nothing.
- **Rationale**: the old `cwf-manage` that runs that update cannot be changed by this
  release; the CHANGELOG is where an upgrader looks.

### D6 — security (FR4 a–e)
- **(a) input validation / (d) command injection**: the recorded source is untrusted input
  from a committed file, and `CWF_SOURCE` is the user's. Both reach git only in list form,
  as one argument, after `resolve_home_form`. A value starting with `-` is refused there
  (owner scope decision above), and `--` goes before the source in `git ls-remote`
  (`cwf-manage:626`), `git clone` (`:768`) and the installer's clone (`install.bash:492`),
  since git accepts it in all three. No shell sees the value: `source-record` is called
  with a quoted argument, and the home is substituted in Perl.
- **Record integrity**: `.cwf/version` is `key=value` lines. The installer refuses a
  `CWF_SOURCE` holding a newline before cloning (D4), and records `$CWF_SOURCE` as given
  unless the writer's output is exactly one line (D2). Neither path can add keys.
- **Terminal output**: every value from the record or `CWF_SOURCE` that a new or edited
  message shows goes through `CWF::IO::display`, which escapes control characters: the
  FR5 message, `source-record`'s notes, and the two `resolve_source` callers' existing log
  lines (`cwf-manage:624`, `:767`).
- **(b) secrets / (c) permissions / (e) supply chain**: out of scope: no secret is read,
  no permission changes, and the source the user names is trusted exactly as today.
- **Home lookup**: from the user database through `$HOME_OF`, never `HOME`; `~user` is
  never expanded.

### Technology Stack
- Perl (core modules only) for `CWF::ReportPreserve` and `cwf-manage`; Bash for
  `install.bash`. No new dependency.

## System Design
### Component Overview
- **`CWF::ReportPreserve::user_home` / `home_locations`**: the one home rule (D1).
- **`CWF::ReportPreserve::normalise_paths`** (unchanged): the one replacement rule.
- **`cwf-manage source-record`**: the writer (D2).
- **`cwf-manage resolve_source` + `resolve_home_form`**: the reader (D3).
- **`install.bash`**: calls the writer, refuses a home-form `CWF_SOURCE` (D2, D4).
- **Privacy step** (unchanged): rewrites any home path in a window file, including an
  existing absolute record, into a home form the reader now resolves.

### Data Flow
1. Fresh install: `install.bash` refuses a home-form `CWF_SOURCE` (D4) → clones → lays
   down → `cwf-manage source-record "$CWF_SOURCE"` → records its output (or `$CWF_SOURCE`
   with a note) in `.cwf/version`.
2. Existing absolute record: the next review round's privacy step rewrites it to a home
   form (unchanged behaviour).
3. `cwf-manage update` / `list-releases`: `resolve_source` picks `CWF_SOURCE` or the record
   → `resolve_home_form` → absolute source, or the FR5 stop → clone / `ls-remote`. Update
   keeps the loaded `cwf_source` when it rewrites `.cwf/version` (unchanged).
4. First update of an install already holding `file://~/…`: its old `cwf-manage` cannot
   resolve it; the user sets `CWF_SOURCE` once (D5).

## Interface Design
### Command interface
- `cwf-manage source-record <source>` — stdout: the value to record, one line; exit 0
  always for a well-formed call (a refused home is a note on stderr, not a failure); exit
  2 on a usage error (no argument, or more than one). Internal: listed in `--help` as for
  the installer's use.

### Library interface (`CWF::ReportPreserve`, added to `@EXPORT_OK`)
- `user_home()` → `($abs_home)` | `(undef, $cause, $detail)`, `$cause` ∈
  `location-undetermined`, `home-is-root`.
- `home_locations()` → `(\@locs)` | `(undef, $cause, $detail)`; each entry
  `{ literal, kind }` with kind `home` or `dashed-home`, as `private_locations` builds them.
- `source_form($value)` → `'home'` | `'unresolvable'` | `'other'`.

### Data model
- `.cwf/version` `cwf_source=` — unchanged key; its value may now be a home form.

## Constraints
- b- FR6 / AC5: `CWF::Privacy` and `cwf-privgrep` untouched; `CWF::ReportPreserve`
  changes only by extraction, with the privacy tests unmodified.
- The hash-tracked files (`cwf-manage`, `CWF::ReportPreserve`) are re-recorded in
  `.cwf/security/script-hashes.json` in the same commit.
- Perl core modules only.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No — one rule, its writer, its reader.
- [ ] **Risk**: high-risk components needing isolation? No — the `ReportPreserve`
  extraction is guarded by its unchanged tests.
- [ ] **Independence**: separable parts? No — writer and reader must agree.

0 of 5. Reviewability: three files plus one test file, well under the review cap.

## Validation
- [ ] Design review completed
- [ ] Integration points verified (`install.bash:401` precedent, `resolve_source` callers
  at `cwf-manage:621` and `:722`)
- [ ] **Writer→reader agreement** (for e- to test across the boundary): for any source,
  passing the writer's output to the reader gives back the original source, a path naming
  the same directory, or the FR5 refusal; never a value that passes through unresolved.
  Cases include a plain home path, the home itself, a source under a symlinked home's
  realpath, a non-ASCII path (from the record and from `CWF_SOURCE`), a home glued to
  more name, a dashed-home path, an scp-style source holding the home path (recorded as
  given), a record rewritten to `/tmp/claude-{uid}/…` (refused), a home of `/`, and a
  source outside the home.

## Review: design

Run key: `fcceae425ba9-1796819649`

### Best-Practice Review

**State**: no findings

Summary: design follows the interface and change practice sources: writer-to-reader agreement is tested across the boundary, the reader refuses forms it cannot resolve, placeholder spellings sit in shared constants, and existing IO helpers are reused

### Improvements Review

**State**: no findings

Summary: the design reuses the privacy module's home rule, keeps one reader, and adds one installer subcommand and one Bash guard; no smaller option found

### Misalignment Review

**State**: findings

Summary: last round's CWF::IO and shared-constant fixes are in; but the source-form classifier's stated inputs drop the agent temp-base placeholder, so a record rewritten to /tmp/claude-{uid}/… could pass to git unresolved or get its spelling copied a second time

Report: `implementation-guide/321-bugfix-privacy-path-normalisation-overrides-acceptances/plan-reviews/design/fcceae425ba9-1796819649/misalignment.md`

### Privacy Review

**State**: no findings

Summary: the design plan and its changeset name only public CwF modules, task numbers, placeholder source forms, repo-relative report paths and a made-up example home path that this round removes; nothing about the owner's machine, people or organisation

### Robustness Review

**State**: findings

Summary: a home-form CWF_SOURCE env value (bytes) is joined to a decoded home, double-encoding non-ASCII tails; the privacy step's repo rewrite yields ./ or file://./ sources the reader passes to git unresolved; an older pinned release shows an Unknown command ERROR before the fallback note; the writer's newline branch is unreachable

Report: `implementation-guide/321-bugfix-privacy-path-normalisation-overrides-acceptances/plan-reviews/design/fcceae425ba9-1796819649/robustness.md`

### Security Review

**State**: no findings

Summary: values shown on the terminal are now escaped through the existing display helper, a newline in the source is refused before the installer's clone, and the dash-led source refusal is unchanged; the design names how it handles each threat category

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
