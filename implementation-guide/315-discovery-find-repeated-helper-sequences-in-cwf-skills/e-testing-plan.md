# find repeated helper sequences in cwf skills - Testing Plan
**Task**: 315 (discovery)

## Task Reference
- **Tracker ID**: internal-315
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/315-find-repeated-helper-sequences-in-cwf-skills
- **Template Version**: 2.2
- **Review Anchor**: 4cbf4021366def69b295e5863de5deaf88072749

## Goal
Show that the discovery's numbers can be trusted: the scratch scripts do what c- D1–D8
specify on known input, the corpus run reproduces from the committed record, and nothing
private reaches git. The deliverable is evidence (a- Goal), so the tests check the
evidence, not shipped code.

## Test Strategy
### Test Levels
- **Fixture tests (unit level)**: each script against the hand-written fixture (d- Step 2),
  with each expected value asserted by a scratch check script (amended in g-: no
  expected files were written, and `g-check.sh` makes the assertions instead; it must
  also be seen to fail on a deliberately broken script). These are the cases below.
- **Reproduction (system level)**: a re-run of extract and analyse on the corpus, under
  the f- cut-off, compared with f-'s recorded counts.
- **Acceptance**: each b- AC checked against the committed f- record.
- **Regression**: `prove -rQ t/`. No repository code changes (d- Expected size 0), so
  this only confirms that nothing outside scratch was touched.

### Test Coverage Targets
- Every rule c- D3, D4, D5, D6 and D8 states has at least one fixture case. The cases
  are listed below, and each names its rule.
- No percentage target: the scripts are scratch-only and are deleted at j-.

## Test Cases
### Functional Test Cases (fixture)
Each case: **Given** the fixture lines it names, **When** extract then analyse run,
**Then** the check script's assertions for it hold, including the named count.

- **TC-1 Start forms (D3)**: a `Skill` call start, a `<command-name>` start, and a command
  start followed by a tool start for the same skill with no call between → three runs
  in all, the last pair merged into one run of form `command`.
- **TC-2 Run ends (D3)**: runs ended by the next skill start, an owner prompt, a
  compaction summary and the end of the session → one run each, and each end reason
  counted once.
- **TC-3 Not-owner strings (D3)**: local-command output, an interrupt marker, a task
  notification, a hook notification and a system reminder inside a run → the run is not
  ended, and each class is counted.
- **TC-4 Nesting (D3)**: a skill started inside a run → the outer run ends, and the
  next-start end count is 1. (Amended in g-: analyse has no separate nested-end counter,
  and a nested start is a next start, so this checks only that the outer run ends there.)
- **TC-5 Resume duplicates (D3)**: a second file repeating earlier entries with the same
  `entry_uuid`s → the repeats are removed and counted; a file left with no unique
  entries is not counted as a session.
- **TC-6 Zero-call guard (D3)**: a fixture variant with over 5% zero-call runs → analyse
  halts mining and reports the share.
- **TC-7 Bash splitting (D4)**: `&&`, `||`, `;`, `|`, a lone `&` and the redirections `2>&1`, `>&2` and `&>`, which must not split (added in f-), and newline separators, a separator
  inside quotes, a heredoc body holding helper-like text, a leading `sleep 1`, and a
  leading `NAME=value` → the expected components only; the quoted separator and the
  heredoc body give no components.
- **TC-8 Name sets (D4)**: a helper in the set, a helper path not in the set, an unknown
  skill, an unknown agent type and an MCP tool → `cwf:<helper>`, `cwf:other`,
  `Skill:other`, `Agent:other` and `other`. No unlisted name appears in any output.
- **TC-9 Subcommands (D4)**: a dispatching helper with a dispatch word, the same helper
  with a non-dispatch first argument, and a non-dispatching helper with an argument →
  `cwf:<helper> <sub>`, `cwf:<helper>`, `cwf:<helper>`.
- **TC-10 Mis-shaped rows (D4)**: a bad id, a non-ISO timestamp and an undecodable line
  → marker rows with no fields, counted by kind; a marker between two helpers breaks
  the n-gram across it.
- **TC-11 Retries (D4)**: two identical consecutive calls with the first errored, and two
  identical consecutive calls with neither errored → the first pair collapses, the
  second stays; the collapse count is 1.
- **TC-12 Subagent calls (D2)**: a subagent transcript with helper calls → counted as a
  subagent file, and none of its calls appears in a main-agent sequence.
- **TC-13 Confinement (D2)**: an entry whose `cwd` is outside the repo root → excluded
  and counted.
- **TC-14 Mining (D5)**: runs built so that one 3-gram has exact support 5 across 3
  sessions, one has 5 across 2, one appears only within distance 1, and a 2-gram has the
  same support as a 3-gram containing it → only the first meets minimum support; the
  near case is reported as near only; the 2-gram is dropped as non-maximal.
- **TC-15 Opaque break (D5)**: helpers either side of a `cwf:other` → no n-gram spans it;
  `Skill:other` runs are left out of the tables and counted.
- **TC-16 Turns and calls (D5, D6)**: an occurrence over three `requestId`s holding five
  calls → turns saved 2, calls saved 4 (amended in g- to match the fixture, which has
  five); a run with the n-gram twice, overlapping →
  counted once, left to right; the rate is checked by hand against D6.
- **TC-17 Cross-skill (D5)**: one n-gram meeting minimum support in two skills → reported
  in the cross-skill table with both skills.
- **TC-18 Adherence (D7)**: a reference and runs with one extra step, one skipped step and
  one adjacent swap → one of each counted; with no reference, pass 1 skips only the
  adherence section and says so.
- **TC-19 Cut-off (d- Step 3)**: fixture rows either side of a cut-off timestamp, and a
  file whose last line is half-written past it → only rows at or before the cut are
  read and the half line is not counted as malformed; removing a fixture file and
  re-running reports a shortfall, not a skip.

### Leak-control Test Cases (D8)
- **TC-20 Deny-list build**: fixture project directories with `cwd`s under and outside the
  repo root, one whose last component occurs in tracked text, one with no readable `cwd`,
  and an MCP tool name → the outside paths are listed in full; the tracked-text
  component is path-only; the fallback is counted; the tool name is listed; nothing
  under the repo root is listed.
- **TC-21 Deny-scan**: a staged diff and a commit message holding a listed path, a listed
  last component containing `_`, `.` and `-`, and a tool name → each hit is reported by
  file, line and class, with no matched text in the output; a clean diff passes.
- **TC-22 No text out**: every message and `die` from the three scripts, run over the
  fixture including its malformed lines → none carries fixture text. Checked by planting
  a unique marker string in each fixture text field and grepping all script output for
  it.

### Non-Functional Test Cases
- **Reproduction (b- AC6, NFR5)**: re-run extract and analyse on the corpus under the f-
  cut-off → the local-source counts equal f-'s. Store counts are taken from f-'s record
  (d- Step 3b). Any difference is a failure, explained in g-.
- **Duration (b- NFR1)**: the corpus extract's wall time is recorded; over the f- budget
  means the date cut applies.
- **Scratch permissions**: each script exits 1 when the leaf is group-readable, and when
  the base is group-writable (fixture leaf in a test directory).
- **Leak scan before each commit (b- AC5)**: the g- commit's staged diff and message pass
  deny-scan before it is made.

## Test Environment
### Setup Requirements
- The task scratch leaf from `CWF::Common::scratch_dir(315)`, with the scripts, the
  fixture and `names.tsv` kept from f- (d- Supporting Changes).
- The f- record: cut-off timestamp, per-source counts and baseline sha.
- No database and no network. The memory store is not queried again.

### Automation
- None committed. The check script runs every case from the leaf, and its result is
  recorded in g- (amended in g-; the plan first had each case run by hand).
  The scripts are deleted at j-, so a `t/` test would test nothing that ships.

## Validation Criteria
- [ ] TC-1 to TC-22 pass on the fixture
- [ ] The corpus reproduction matches f-'s local-source counts
- [ ] Each b- AC (AC1–AC6) is met by the committed f- record
- [ ] `prove -rQ t/` passes
- [ ] The g- commit passes deny-scan

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All 22 cases pass (82 of 82 assertions); the corpus run reproduces f-. See g-.

## Lessons Learned
Plan a scripted oracle and a mutation run from the outset; hand-run cases were replaced by one in g-.
