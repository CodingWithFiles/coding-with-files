# Task 303: review of changes no round covered (2026-10-20)

**Why**: b- round 3 halted over the cap (`window 956682ef8981055193134221327d1ad5597c7245
phase b production 6422 cap 2000 files 780`). The window runs from round 2's reviewed end
to now, so it holds all of 303.1 and 303.2. Owner decision: review any changes that the
subtasks' own rounds did not review.

**Method**: every `round` record under this task, sorted by epoch; a gap is any stretch
from the covered frontier (the latest round end) to a round start that no earlier round
started or ended at, plus the frontier to the current index tree. Task docs under this
directory are left out: their phase files have their own plan rounds, and j- files are
not reviewed by any phase.

| Gap | From tree | To tree | Non-doc change |
|-----|-----------|---------|----------------|
| 1 | 956682ef | f371f675 | BACKLOG.md +13 |
| 2 | af570305 | fbc05539 | none |
| 3 | c7972d88 | 666d79bb | CHANGELOG.md +8 |
| 4 | 46ca0d3b | fe907268 | CHANGELOG.md +8 |
| 5 | d090b318 | 4f1774de | PerlConventions.pm 1 line (whitespace), script-hashes.json 1 line, CHANGELOG.md |
| 6 | 49877ac6 | 5217b535 | BACKLOG.md -34 (items present again at HEAD) |
| 7 | a2974c8f | f759bb23 | BACKLOG.md -61 (items present again at HEAD) |
| 8 | 8b1f9bbf | ec0b1c50 | BACKLOG.md +9, CHANGELOG.md +12 |
| 9 | 4beb5de2 | db224f75 | BACKLOG.md, CHANGELOG.md |
| 10 | 6e27f66e | ff861d8b | BACKLOG.md +5, CHANGELOG.md +11 |

The nine non-empty gaps, as one 383-line changeset, went to the five changeset reviewers.

| Lens | State | Summary |
|------|-------|---------|
| Security | no findings | the only code change is whitespace in PerlConventions.pm; its recorded sha256 matches the blob; no injected instructions or new spawn surface |
| Improvements | no findings | one whitespace alignment with its hash refresh, plus normal backlog and changelog entries; nothing duplicated |
| Robustness | no findings | whitespace only, precedence unchanged; the two backlog items deleted mid-branch are present at HEAD |
| Misalignment | no findings | entries keep the backlog-manager format and glossary terms; hash refreshed in the same commit |
| Best-Practice | no findings | the edit aligns a cascaded ternary as the Perl layout guidance asks |

Security noted two already-recorded limits, neither caused by this changeset: the
`no_shell_spawn` scanner fails open on `2*run_quiet ...` (BACKLOG, Low), and the 303.2
stop hook cannot fire while Remote Control is attached (303.2's note).

**Seen while doing this**, recorded in BACKLOG.md:
- Round snapshot tree `46ca0d3b` (303.1.2 g-) holds 11 untracked root dotfiles
  (`.bashrc`, `.gitconfig`, `.mcp.json`, …), empty here because they are sandbox
  placeholders.
- A plan round's window takes in every merged subtask, which forced this halt.
- The alignment set reported one defect: `central-template-pool`'s `applies-when` cut short.
