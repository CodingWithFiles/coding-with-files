# Stop the test suite leaving temp files - Design
**Task**: 346 (bugfix)

## Task Reference
- **Tracker ID**: internal-346
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/346-stop-the-test-suite-leaving-temp-files
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Stop the test suite leaving temp files.

## Key Decisions
### Existing code (from a-)
- `t/lib/CWFTest/Fixtures.pm`: changes — it gains the clean-up below, and its `@SCRATCH_PARENTS` list with
  the `END` block that empties it goes. `scratch_leaf` still refuses the checkout itself, now only to keep a
  test out of live scratch. Every file in `t/*.t` loads this module, so one place serves them all (`Simple`).
- Tests that rely on what it changes: none found; the prototype below passed the whole suite.
- Found while designing: `pretooluse-payload-capture.t` changes, see D5.
- Found while designing: thirteen tests remove their own scratch, in an `END` block or, in
  `security-review-classify.t`, on the last lines — that one, `alignment-resolve.t`,
  `best-practice-resolve.t`, `limit-decision-agreement.t`, `plan-mechanical-check.t`, `plan-round-resolve.t`,
  `pretooluse-changeset-review-capture.t`, `report-preserve.t`, `retrospective-round.t`,
  `review-report-preserve.t`, `security-review-changeset.t`, `subagentstop-changeset-review-capture.t` and
  `v22-rounds.t`: that part goes, with the lists it reads. The parts of `END` blocks that restore the working
  directory stay, and so does every `CLEANUP => 1`.

### D1: each test process works in a temp directory of its own
- **Decision**: when `Fixtures.pm` loads, it makes a directory with a random name in the temp area and
  points `$TMPDIR` at it, for the process and the programs it runs. At exit the whole directory goes.
- **Rationale**: a test does not have to list what it made. A helper or hook that writes under `$TMPDIR` is
  covered as well, which is where 324 of the leftovers of one run came from.
- **Trade-offs**: `Correct` and `Simple` over `Efficient`: one more directory level a process, no
  measurable time. What a test makes at a fixed path in `/tmp` is not covered; one test does that (D5).

### D2: the scratch base is swept by the directory's own name
- **Decision**: when the module loads, ask `CWF::Common::scratch_parent` for the scratch directory that
  belongs to the test's own directory. At exit, remove that path, and each path beside it that starts with
  it and `-`.
- **Rationale**: `scratch_parent` names a repository's scratch after its path, `/` turned to `-`. A repository
  in the test's own directory therefore has scratch that carries that random name.
- **Guard**: given an empty path, `scratch_parent` answers for the current repository, and the sweep would
  remove the checkout's live scratch. So the resolved path is checked before `scratch_parent` is asked:
  loading dies unless it ends in the random name just made, and only then is anything kept for the exit.
- **How ownership is shown**: the name holds the ten random characters of a directory that this process
  itself created, which `mkdir` guarantees was new. A match could be another's only for a path that is that
  directory's name with more characters straight after it, which nothing makes. The checkout existed before
  the directory did, so its own scratch can never match.
- **Alternative**: make the scratch base movable, by a variable that shipped code reads. Rejected: it gives
  up what Task 229 fixed, for the sake of tests (`Correct`, security).
- **Alternative**: record each repository a test makes. Rejected: it is what the thirteen tests do by hand, and
  203 directories a run still got away (`Correct`).

### D3: what is still there fails the test file
- **Decision**: after removing, look again. Name each entry still there on stderr, and exit non-zero if the
  test was passing.
- **Trade-offs**: `Correct` over `Simple`, slightly: four lines so that a leak cannot return unseen.

### D4: only the process that made the directory cleans up
- **Decision**: the `END` block does nothing in another process than the one that loaded the module.
- **Rationale**: some tests fork a child that ends with a plain `exit` (`cwf-manage-update.t`,
  `hidden-submodule.t`). It would otherwise delete its parent's files.

### D5: the one test that makes `/tmp` its target cleans up there itself
- **Decision**: `pretooluse-payload-capture.t` gives the hook a relative `TMPDIR` to show that it falls back
  to `/tmp`. That subtest works out the directory the hook then makes, by the hook's own `state_dir` rule
  (each run of other characters than letters and digits becomes one `-`, then `-tool-check`), and removes it.
  Where `/tmp` is writable it asserts that the directory is there before and gone after, so a wrong name
  cannot leak unseen.
- **Trade-offs**: `Simple` over generality: a sweep of `/tmp` under a second naming rule would serve one case.

## System Design
### Data Flow
1. Load: make the directory, check its path, set `$TMPDIR`, keep the process id and the scratch path.
2. Run: `File::Temp`, `File::Spec->tmpdir`, helpers and hooks use `$TMPDIR`; helpers that keep scratch make
   it under the scratch base, named after the repository.
3. Exit: leave the directory if the process stands in it, remove own entries, look again, report.

## Constraints
- Removal does not follow a symbolic link: `File::Path::remove_tree` removes the link itself.
- `scratch_parent` is asked when the module loads, because tests replace the scratch base for a while.
- The directory's path is resolved first, since a repository's path in `scratch_parent` is, and a temp
  directory can sit behind a link (macOS) or be given relative.
- A test's own `END` blocks run before this one, as Perl runs them last-defined first.

## Decomposition Check
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no
- [ ] **Risk**: no
- [ ] **Independence**: no

## Validation
- [x] Prototype of D1 to D4, with only `Fixtures.pm` changed: a full run with `TMPDIR` set to a new, empty
  directory and `/tmp` writable left that directory empty, nothing new in the scratch base, and one new
  directory in `/tmp`, the one D5 is about; `Files=206, Tests=4391`, all passing, 84 s against 81 s before. A
  first run, in a sandbox where `/tmp` is read-only, could not show that directory
- [ ] Design review completed

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed, with one decision, D5, added when a run with `/tmp` writable showed one more leftover.

## Lessons Learned
The clean-up needs no list: a random directory name marks everything made from it.
