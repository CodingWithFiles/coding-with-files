# add refs and identity options to history scrub - Design
**Task**: 331 (feature)

## Task Reference
- **Tracker ID**: internal-331
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/331-add-refs-and-identity-options-to-history-scrub
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for add refs and identity options to history scrub.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

The requirements are [b-requirements-plan.md](b-requirements-plan.md) FR1–FR9. Every change is inside `.cwf/scripts/command-helpers/cwf-history-scrub`; no library, scanner or hook changes.

## Key Decisions
### Existing code (from a-)
- `cwf-history-scrub` option parsing and usage: **changes**. Two options for `rewrite` (`refs-from=s`, `identities`); `verify` takes neither, and passing one to it is a usage error (exit 2), as `--reseal-broken` is today. The `--` only spelling stays.
- `rewrite_clone`: **changes**. Two insertions: the ref selection (D1) right after `remote remove`, and the detached-`HEAD` tip and move (D3). The rest of the order stays.
- `rewrite_commit`, `rewrite_tag`: **change**. They redact the identity headers when the option is on (D2); otherwise they are unchanged.
- `transform_text`: **stays**. The identity path calls `fix_clear` directly (D2), so the function FR6 and AC7 pin is untouched.
- `write_report`: **changes**. It records `option\tidentities` when the option is on (D4); the map format is unchanged.
- `verify`: **changes**. It reads the report and map strictly (D4), checks identities after an identity run (D5), and checks that no rewritten commit or tag is reachable (D3).
- The header comment and usage text: **change**, to name both options and the new checks (NFR2).
- `t/history-scrub.t`: **changes**: new subtests (e-). `.cwf/security/script-hashes.json`: **changes**: the helper's hash. `.cwf/docs/skills/security-review.md`: **stays**: it describes only the owner-only `--reseal-broken`, and neither new option is owner-only. `CHANGELOG.md`: **changes** at j-.

### Architecture Choice
- **Decision**: extend the existing single-pass tool in place: a selection prune before the existing pipeline, a redaction hook inside the existing commit and tag rewrite, and stricter reads inside the existing `verify`. No new module.
- **Rationale**: every needed piece already exists in the tool: the mirror clone, the ref transaction, `reflog expire` plus `gc --prune=now`, `fix_clear`, the per-name memo pattern (`transform_name`), the report and map, and `verify`'s scanner probe. NFR3 forbids a second copy of any of them.
- **Trade-offs**: Simple and Efficient over a cleaner separation. The tool grows by an estimated 120–160 lines, against a new module with its own tests and hash entry. The tool is one owner-run script, and its parts share the run state `%R`, so a module would need that state passed in or duplicated.

### D1 — Ref selection by pruning the mirror clone (FR1, FR2)
- **Decision**: keep `clone --mirror`.
  1. In option handling, before the clone (exit 2 on a stop): read FILE with `read_bytes`. Unreadable → stop. Split into lines and drop blank ones. Every line must begin `refs/` and pass `git check-ref-format`, or stop, naming the line number. `check-ref-format` runs with its stderr discarded (as `transform_ref` does), and its exit 1 is "invalid line <n>". Remove duplicates.

  Then, right after `remote remove`, and before the scanner probe, the acceptance check and the pre-scan:

  2. List the clone's refs once with `for-each-ref --format='%(refname)'`. A listed name that is absent stops the run, naming the line number. `clone --mirror` stores every symbolic ref but `HEAD` as a plain ref (probed at d- review), so the clone holds no other symbolic ref to check.
  3. Check `HEAD`:
     - `symbolic-ref -q HEAD` names a branch → that branch must be listed if it exists. If it does not exist, `HEAD` is unborn, which is not a stop.
     - Not symbolic → detached. `HEAD` must name a commit, or stop. One helper, `detached_head()`, run once, applies one rule here and in D3: `symbolic-ref -q HEAD` exits 1, then `HEAD`'s raw id (`rev-parse --verify -q HEAD`, not peeled, so D3's `update HEAD <new> <old>` carries the exact old value) must have type `commit`; any other detached `HEAD` stops every run.
     - That commit must be contained in a listed ref: one `for-each-ref --contains=<commit> --format=%(refname)` call with no patterns, its output intersected with the listed names in Perl (so FILE's size never reaches the command line). Empty intersection → stop. `--contains` skips refs that do not peel to a commit.

     No stop prints a ref name.
  4. Delete every unlisted ref in one `update-ref --stdin` transaction. A failure stops with the fixed message "removing the unlisted refs failed"; git's stderr, which names refs, is discarded, never shown. Then run the existing `reflog expire --expire=now --all` and `gc -q --prune=now`, so `cat-file --batch-all-objects` sees no object only an excluded ref reached.
- **Rationale**: the prune reuses the clone, the ref transaction and the gc the tool already runs, and keeps one way into DEST (NFR3). The alternative raised at b- review, `git init` plus fetching only the listed refs, makes FR1 true by construction but adds a second clone path, its own `HEAD` setup and a refspec per ref. Without the option, this step is skipped entirely (FR6).
- **Trade-offs**: Simple over Correct-by-construction, roughly 3×. The prune's completeness rests on `gc --prune=now` dropping unreachable objects from the mirror's pack as well as loose ones, which `gc` does through `repack -A --unpack-unreachable=now` followed by `prune`. AC1 asserts it, and `verify`'s unreachable-object and `fsck` checks stay as the backstop. One extra gc per selection run (Efficient, negligible beside the rewrite).

### D2 — Identity redaction (FR3, FR4)
- **Decision**:
  - A new `transform_identity($value)`. The memo (`$R{ident}`, the `transform_name` pattern) is keyed on each redacted part (the name, the address, or a whole value with no `<…>`), never on `<rest>`: the time and zone make nearly every whole header distinct, so a whole-header key would cost scanner runs per commit rather than per person.
    - A value holding `\n` (a header continuation line) → stop ("an identity in object <id> spans lines").
    - Not text (a NUL, or not UTF-8) → stop: "an identity in object <id> is not UTF-8 text, which this tool cannot redact; convert that history's encoding first". The header comment says the same.
    - A value of the form `<name> <<address>><rest>` (the address being the last `<…>`, `<rest>` the time and zone) is split into the name and the address. Each goes through `CWF::Privacy::fix_clear` on its own, and any `<` or `>` the redaction puts in a part is removed. The scanner writes an unnamed term as `<private>`, which would otherwise break the syntax, so it becomes `private`. `<rest>` is kept byte for byte.
    - A value with no `<…>` is redacted as one value with `fix_clear`. If that changes it, the run stops ("an identity in object <id> is malformed and holds text the scrub would change"). If not, it stays as it is, and FR5's scan reads it whole (D5).
    - A changed result must match `\A[^<>\n]*<[^<>\n]*>` before `<rest>`, or the run stops ("an identity in object <id> would be rewritten to a malformed one"). The guard stays even though the bracket removal should make it unreachable.
  - In `rewrite_commit` (`author`, `committer`) and `rewrite_tag` (`tagger`), when `--identities` is on, the value goes through `transform_identity`. An object whose identity changed is listed `identity\t<old id>`.
  - The new object name follows from `write_object`, and `remap_hex` already maps the old name to it wherever text quotes it, so FR3's identity-only commit needs no new code.
- **Rationale**: the redaction is `fix_clear`, the same call `transform_text` makes, so labels and location fixing match text. The hex remap is skipped because FR3 forbids remapping inside an identity. Calling `fix_clear` directly leaves `transform_text` unchanged; the cost is a two-line text check repeated.
- **Trade-offs**:
  - Correct over Useful: a label is written without angle brackets inside an identity. That narrows the spec's "the term's label" in the one way identity syntax forces.
  - Correct over Efficient: one scanner run per distinct name and per distinct address (NFR1), typically a handful per repository. Batching them into one redact call would need a separator the scanner keeps intact, which is not worth the risk at this size.
  - Useful over Simple: a non-UTF-8 identity stops the run with its reason, rather than being decoded from the commit's declared `encoding`. That would be one more code path for a rare history.

### D3 — A detached `HEAD`, and no reachable old commit or tag (FR8)
- **Decision**:
  - In `rewrite_clone`, when `HEAD` is detached (`detached_head()`, D1 step 3, which stops unless it names a commit), that commit joins `%is_commit`, so `rev-list` walks it as a tip even when no ref reaches it. The ref transaction gains `option no-deref` plus `update HEAD <new> <old>` when the commit changed, so `HEAD` names the rewritten commit before the gc. That transaction's failure stops with a fixed message and discards git's stderr, which can name the old refs (this replaces today's pass-through at line 291).
  - In `verify`, read the map (D4) and collect every line whose type is `commit` or `tag` and whose new id differs from the old. Fail, naming the old id, if any of them is in the `rev-list --objects --all` listing `verify` already builds (which counts `HEAD`); no second listing.
- **Why commits and tags only** (as b- FR8 now states): trees and blobs are rewritten per path (`rewrite_tree` memoises on `id` plus path, and bound files are rewritten per place). So an old tree or blob id can legitimately stay reachable at a path where it did not change, while the map lists it as rewritten elsewhere. A commit or tag is rewritten once per id, so for those the map is exact. An old tree or blob kept alive only by an old commit or tag is caught through that commit or tag. Any other old object is unreachable, and the existing `fsck --unreachable` check catches it.
- **Trade-offs**: Correct, with no Simple cost: one map read and one hash lookup per reachable object.

### D4 — Report and map: record the option, read strictly (FR5, FR9)
- **Decision**:
  - `write_report` adds `option\tidentities` when `--identities` was given. `option` is a new report kind, written by `note`, and no other kind is changed.
  - `verify` reads the report and the map with `read_bytes`. Missing or unreadable → fail, naming the file.
  - A report line must match `\A[a-z][a-z-]*\t[^\n]+\z`; an `option` line whose value is not `identities` is malformed. A map line must match `\A[0-9a-f]{40} [0-9a-f]{40} (?:commit|tree|blob|tag)\z`. An empty file is valid.
  - Malformed → fail, naming the file and the line number (never the line).
- **Rationale**: the report already carries `<kind>\t<value>` lines that `verify` reads (`accepted`, `binding-failed-before`, `unsealed-record`), so the option needs no new file. The map is the existing `write_report` output.
- **Trade-offs**: Correct over Useful: a DEST whose report or map was deleted can no longer pass `verify` (owner decision). The report stays unauthenticated: an edit that drops the `option` line makes a later `verify` treat the run as plain. That is the trust the report already carries for its exemption lists (b- round 3, security).

### D5 — `verify`'s identity scan (FR5)
- **Decision**: when the report holds `option\tidentities`:
  1. Fail unless the acceptance record (`.privgrep-allow`) in DEST's index equals the one at `HEAD`: `diff-index --cached --quiet HEAD -- .privgrep-allow` through `pinned_git` (plumbing, so DEST's diff config cannot reach it), where exit 1 is a difference and any other non-zero exit is a fault. With an unborn `HEAD`, fail if the index holds the file at all. The scan below reads the index's record, and `verify_acceptances` vouches only for `HEAD`'s, so this check is what makes them one.
  2. Collect every distinct identity value in the walk `verify_roots` already makes: while it parses each commit (every commit of `rev-list --all`) and each tag (every tag on every chain from `for-each-ref`), it also takes their identity headers from the data it already holds, and returns each distinct value with its first object beside the roots. D5 reads no objects of its own. The value is the whole header after the keyword (time and zone included) of `author` and `committer` in each commit, and of `tagger` in each tag. One walk, one read per object, one tag-chain loop.
  3. A value that is not text, or holds `\n`, fails `verify`, naming its first object.
  4. Write the text values, one per line as `i:<value>` (so no line can be the scanner's scissors marker; `:` is a token boundary, so matching is unchanged), to a 0600 file under `DEST/.git/cwf-history-scrub/` with `write_bytes`, and scan it once with the scanner's `message` mode (`CWF::Privacy::scan(..., 'message', file => …)`). The file is removed on every exit path: the scan runs in an `eval`, the file is unlinked, then any error is re-raised.
  5. Each finding's line number names its value, and the value names its first object. Fail, naming the object and the finding's rule and id, never the value.
- **Rationale**: one scanner run for the whole check (NFR1). It reaches the scanner through `CWF::Privacy::scan`, the same route `verify`'s history scan takes, with the probed `$state` (NFR3).
- **Trade-offs**: Simple over Efficient: a short-lived file inside DEST's `.git`, which the clone already writes to (report, map), rather than a new scanner mode. Not committed and not part of any tree, so the history scan cannot see it.
  - Useful over Efficient: an identity term the redaction cannot fix (inside a token, such as a surname in an email's local part) is found only by this scan, after the whole rewrite. An early stop would need a second scan on the bare mirror clone, which has no index for `message` mode's acceptance record; the run already fails closed, and DEST is disposable.

### Technology Stack
- Perl, core modules only, as the tool is today; git as the tool already calls it (`capture_git`, `pinned_git`, `cat_file_batch`).

## System Design
### Component Overview
- **Selection** (D1): reads FILE, validates it against the clone's refs and `HEAD`, prunes the rest.
- **Rewrite** (existing, with D2 and D3): commits, tags, trees and blobs, depth first; identity redaction inside commits and tags; a detached `HEAD` as an extra tip.
- **Report** (existing, with D4): report and map files, and the new `option` line.
- **Verify** (existing, with D3, D4 and D5): the strict report and map reads, the acceptance-record check and identity scan, and the reachable-old-commit-or-tag check, beside today's checks.

### Data Flow
1. Parse options; with `--refs-from`, read and syntax-check FILE (D1 step 1; a stop is exit 2) → clone ORIGIN (mirror) → remove remote.
2. With `--refs-from`: Selection checks the listed refs and `HEAD` against the clone and prunes (D1 steps 2–4); a stop is exit 1, DEST discarded.
3. Scanner probe → acceptance check → history pre-scan → old-object index, as today, now over the pruned clone.
4. Rewrite from the ref tips plus a detached `HEAD`'s commit (D3); identities redacted when the option is on (D2).
5. One ref transaction: refs moved, renamed or updated, and `HEAD` moved if detached (D3).
6. reflog expire, gc, `reset --hard`, then the report (with `option\tidentities` if used) and the map (D4).
7. `verify`: history scan, acceptances, remapped names, bindings, strict report and map (D4), the identity scan if recorded (D5), no reachable old commit or tag (D3), unreachable objects and `fsck`.

## Interface Design
### Command line
```
cwf-history-scrub rewrite [--config=DIR] [--extra-location=PATH]... [--reseal-broken=PATH]...
                          [--refs-from=FILE] [--identities] ORIGIN DEST
cwf-history-scrub verify  [--config=DIR] DEST
```
Exit codes are unchanged: 0 rewritten and verified, 1 stopped or not verified, 2 a usage error or a fault before the clone. FILE's own stops (unreadable, empty, a malformed line) are exit 2, before the clone, so no DEST is made. Every other new stop is exit 1, after the clone, and leaves DEST to be discarded.

### Data Models
- **FILE**: UTF-8 text, one full ref name per line; blank lines ignored.
- **Report** (`DEST/.git/cwf-history-scrub/report`): `<kind>\t<value>` lines, sorted. New kinds: `identity` (value: old object id) and `option` (value: `identities`).
- **Map** (`DEST/.git/cwf-history-scrub/map`): `<old> <new> <type>` lines, unchanged.

## Constraints
- SHA-1 only; DEST must not exist; ORIGIN never written (unchanged).
- No ref name, identity value or FILE line in any output or message (FR7): stops name line numbers and object ids.
- The scanner's term list is never read by the tool; `message` mode and `redact` are the only scanner calls added.
- The scanner's `message` mode honours the acceptance record from DEST's index (`cwf-privgrep` `read_allow(undef)`), where the history scan reads it at `HEAD` (`--allow-rev HEAD`). D5 step 1 fails `verify` unless the two are the same record, so an identity an acceptance line covers is not a finding only when `HEAD`'s vouched record says so, as for a commit message.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? Borderline: selection, identities and the `HEAD` and lost-file checks. They share one file and one test fixture.
- [ ] **Risk**: Are there high-risk components that need isolation? No: `verify` backs each.
- [x] **Independence**: Can parts be worked on separately? Yes.

One signal (two at most); one task, as a- and b- decided.

## Validation
- [ ] Design review completed (the plan review below)
- [ ] Integration points verified: `fix_clear`, `scan(… 'message' …)`, `update-ref --stdin` `option no-deref`, and `gc --prune=now` on a mirror pack, each to be confirmed by a d- probe or e- test

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed, but `HEAD` is read from ORIGIN, not the clone, and the identity check became one scan over ref names, headers and identities.

## Lessons Learned
A mirror clone does not keep every detached `HEAD` detached.
