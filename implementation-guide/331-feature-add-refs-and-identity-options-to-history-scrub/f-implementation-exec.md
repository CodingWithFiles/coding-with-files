# add refs and identity options to history scrub - Implementation Execution
**Task**: 331 (feature)

## Task Reference
- **Tracker ID**: internal-331
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/331-add-refs-and-identity-options-to-history-scrub
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)
d- Steps 1–8, in `.cwf/scripts/command-helpers/cwf-history-scrub`, `t/history-scrub.t` and the helper's `script-hashes.json` entry.

## Step Results
### Step 1: AC7 baseline
- **Actual**: `fixed_origin` fixture; the unchanged tool (`git diff 499fd6d8 --` on it empty) run twice gave identical refs, report and map, recorded as literals in TC-7.

### Step 2: options and usage
- **Actual**: `refs-from=s@`, `identities`; two `--refs-from`, or either option on `verify`, is exit 2. Usage and header comment name both options, the identity stops and the new `verify` checks.

### Step 3: selection
- **Actual**: `read_refs_file`, `detached_head`, `select_refs`, `git_quiet` as planned.
- **Deviations**: `select_refs` skips the transaction and gc when no ref is unlisted (nothing to prune).

### Step 4: identity redaction
- **Actual**: `transform_identity`, `redact_part` (memo `$R{ident}`), `identity_of` (notes `identity`), called from `rewrite_commit` and `rewrite_tag` only with `--identities`.

### Step 5: detached `HEAD`
- **Actual**: `$R{head}` joins the tips; `option no-deref` + `update HEAD` lead the transaction; the transaction, `reflog expire` and `gc` go through `git_quiet`.

### Step 6: report and strict reads
- **Actual**: `option\tidentities` noted (and not counted on stdout); `read_scrub_files` reads both files strictly and returns the rewritten commit and tag ids, checked against the existing `rev-list --objects --all` listing.

### Step 7: identity scan
- **Actual**: `verify_roots` returns `(\@roots, \%ident)`; `check_identities` does the acceptance-record check, the `i:` file, one `message` scan, unlink, re-raise.

### Step 8: hash and gates
- **Actual**: sha256 refreshed (mode `0500` kept); `cwf-manage validate` OK.

## Blockers Encountered
None.

## Changes from review round 1
- A symbolic `HEAD` whose branch name holds a term kept the old name, dangling, and `verify` passed (older than this task). `HEAD` now follows the new name, born or not, and `verify` scans it.
- A mirror clone makes a `HEAD` detached at a branch's tip symbolic, so D1's `detached_head` now reads whether `HEAD` is detached from ORIGIN and detaches the clone's again. This differs from d- Step 3, which read the clone.
- The SHA-1 check now runs before the `HEAD` and selection steps.
- e- TC-5 expects a run with an unchanged `a>b` committer to succeed. It cannot: `git fsck` refuses the name (`badName`), with or without `--identities`. The test asserts that this is the only failure and that the committer is unchanged.

## Changes from review round 2
- No part of `verify` read ref names, so a term inside a longer word in any branch or tag name passed (older than this task). `check_values` replaces `check_identities`: one scan over every ref name, the branch `HEAD` names, and the identities after an `--identities` run. The index-against-`HEAD` acceptance check therefore runs on every `verify`.
- An inherited `GIT_DIR` sent every git call after the clone to that repository, where `--refs-from` would delete refs and prune (the missing isolation is older than this task). The tool now removes the git location variables before any git call.
- A symbolic `HEAD` is read from ORIGIN and set in the clone, as a detached one is.
- A ref name git refuses is no longer shown in the stop message.

## Round 3: fixes made after this phase's checkpoint commit
The round limit closes the phase, so g-'s review covers these:
- `verify` scans every object header the history scan does not read (an annotated tag's own `tag` name among them), beside ref names.
- The refused-ref-name stop names the object, or `HEAD`, and has a test.
- The inherited-`GIT_DIR` test uses the shared `rewrites` check.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met: confirmed in g-
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed, but for the differences listed above
- [x] No planned work deferred without user approval
- [x] If work deferred: none deferred

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
- Both options, the detached-`HEAD` fix, the strict report and map reads and the ref-name scan are in the tool. Full suite at round 3's work commit: 193 files, 3931 tests, PASS; `cwf-manage validate` OK.
- Size: the tool is 307 lines added and 35 removed (net 272) against d-'s expected 160. The first version was already net 233; review rounds 1 and 2 added 39. Of the added lines, 50 are comments and 14 blank.

## Lessons Learned
A gap in what `verify` reads was fixed three times, one input at a time. List all the unread inputs first.
