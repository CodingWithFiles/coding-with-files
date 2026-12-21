# add refs and identity options to history scrub - Maintenance
**Task**: 331 (feature)

## Task Reference
- **Tracker ID**: internal-331
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/331-add-refs-and-identity-options-to-history-scrub
- **Template Version**: 2.2

## Goal
Define ongoing maintenance, monitoring, and support requirements for add refs and identity options to history scrub.

## Monitoring Requirements
None is automatic: this is a tool run by hand, with no service behind it. Each run reports through its exit code (0 verified, 1 stopped or not verified, 2 usage error or a fault before cloning) and its stderr lines.

## Maintenance Tasks
No schedule. Look at the tool again when one of these changes:
- **`cwf-privgrep`'s history scan**: `verify` covers what the scan does not read (ref names, headers, identities). If the scan starts reading one of these, `check_values` is scanning it twice.
- **The report or map format**: `verify` reads both strictly, so a new line shape must be added to `read_scrub_files` in the same change. A newer report fails an older tool's `verify`.
- **TC-7's literals**: they pin the output of a run without the options. A change to them means that output changed; find out why before updating them.
- **Any edit to the tool**: refresh its sha256 in `script-hashes.json`. It checks its own recorded hash.

Open follow-up, in `BACKLOG.md`: "History scan misses a file name whose content another path already had" (High). Until it is fixed, file names need the hand check in h-.

## Incident Response
After any stop, or a `verify` failure inside `rewrite`, discard DEST, fix the cause and run again into a fresh one. ORIGIN is unchanged.

| Message | Cause | What to do |
|---------|-------|------------|
| `--refs-from line N names a ref ORIGIN does not have` | the ref is misspelt or gone | correct line N; names are full (`refs/heads/…`) |
| `HEAD names a branch --refs-from does not list` | ORIGIN's checked-out branch is not selected | list that branch, or check out a listed one in ORIGIN |
| `HEAD is detached at a commit no listed ref reaches` | as above, with a detached `HEAD` | check out a listed branch in ORIGIN |
| `an identity in object … is not UTF-8 text` | old commits in another encoding | convert that history's encoding first |
| `an identity in object … is malformed and holds text the scrub would change` | an identity with no `<address>` | repair that commit in a separate clone, and scrub the clone |
| `… holds a finding` | a term inside a longer word: the scan sees it, but only whole words are replaced | add the longer word to the term list, then run again |
| `git fsck failed: …` naming a bad name | an identity git refuses, such as `a>b`, that was already in ORIGIN | repair that commit in a separate clone, and scrub the clone |
| `the report cannot be read`, or `is malformed` (also the map) | DEST's `.git/cwf-history-scrub/` was lost or edited | nothing shows which checks apply, so scrub again; do not rebuild the file by hand |

A run without `--identities` does not check identities and says nothing about them (the owner's decision in b-). A term in an author line then stays, and `verify` passes.

## Performance Optimisation
Nothing planned. Each distinct identity is redacted once, and all names, headers and identities share one scan.

## Documentation
The tool's usage text and header comment are its reference. No other shipped document describes the options.

## Success Criteria
- [x] Common stops and failures documented with what to do
- [x] What must change together is named
- [x] The open follow-up is in `BACKLOG.md`

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The messages above are quoted from the tool as committed in g-. No run on a real repository has happened yet, so the list comes from the code and its tests, not from use.

## Lessons Learned
Most stops need a change in ORIGIN or the term list, so the table says which.
