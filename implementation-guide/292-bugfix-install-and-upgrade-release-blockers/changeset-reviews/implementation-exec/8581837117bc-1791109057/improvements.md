<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 292
     Review anchor: 8581837117bc38c8972e0d7862e7e8f3d301ca48   Run key: 8581837117bc-1791109057
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 Third snapshot walker: held for the owner (touches two other test files).
- 2 Task 156 subtest commits by hand: held for the owner.
- 3 Four-directory literal list: held — literals kept for grep.

## Improvements review: Task 292 implementation-exec changeset

**What I checked.** I read the whole changeset (4163 lines). For each new helper I grepped the codebase for existing equivalents: HEAD reads, file reads that refuse a planted path, atomic writes, exit-status decoding, the template-version reader, the `.claude` writability check, the version-file parser, test fixtures and tree snapshots.

**Reuse is good overall.** The previous rounds' reuse findings have been applied:
- HEAD reads go through `CWF::CommittedStore::load`. Its only other callers are in `PhaseBaseline.pm:81` and `PhaseSetHistory.pm:440`.
- The marker read goes through `CWF::Common::read_regular`, and the marker write through `atomic_write_text`.
- `parse_version_text` and `dirty_records` are extracted from the existing functions, not copied.
- `run_apply_artefacts` is generalised and used for both calls.
- `context-manager.d/version` uses the existing `template_version`.
- `reseal` lives in `CWFTest::Fixtures` and uses `compute_file_sha256`.

Two thin wrappers each turn a `CommittedStore::load` result into a value: `head_blob` in `cwf-manage` and `committed_manifest` in `cwf-apply-artefacts`. They are in different scripts and their error paths differ (`die_msg` against `log_error` plus `$EXIT_ABORT`), so the pair stays below the Rule of Three. `committed_manifest` also checks for a non-repo before calling `load`. That check is needed, because `load` reports a non-repo as `unreadable`, not `none`. I found no existing helper for the CLAUDE.md marker-shape check, the pool-template path or the copier refusal.

**Findings** (advisory, minor; all three are about less new code or fewer copies, R3):

1. **A third whole-tree snapshot walker in `t/`.** TC-17's `$snapshot` closure in `t/cwf-apply-artefacts.t` (diff lines 3339-3352) is the third of its kind. The other two are `t/cwf-apply-artefacts-hooks.t:462` `snapshot`, a sibling test of the same helper, and `t/record-phase-sets.t:48` `snapshot`. The new one is the most complete: it records type, mode, size, content digest and link target, while the hooks copy drops link targets. That meets the Rule of Three for a `CWFTest::Fixtures::tree_snapshot`. Moving it there would mean editing the other two test files, though, so leaving it local is a defensible choice. It is your call.

2. **The Task 156 subtest still commits and tags by hand.** In `t/cwf-manage-update-end-to-end.t`, the subtest at `:296-299` was edited in this diff, but it still runs `add` / `commit` / `tag` itself. The new `release($upstream, $tag, $change)` helper defined at `:174` does exactly that. The subtest could call `release($upstream, 'v0.0.2', sub { write_file("$_[0]/scripts/install.bash", ...) })` and drop three lines.

3. **Pass 4 adds another copy of the four CwF directory names.** The `$refuse_tampered` message (`cwf-manage:713-714`) spells out `.cwf .cwf-skills .cwf-rules .cwf-agents` twice. The same list already appears at `:187` (the clean-tree message) and `:207` (the `dirty_records` pathspec), and TC-23's `$restore` adds one more (`t/cwf-manage-update-end-to-end.t:546`). One `my @CWF_TREES` could feed the pathspec and both messages. This is optional: literals are easier to grep, and these are message strings.

**Raised before and held by you, so not re-raised.** `cwf-manage` now has three ways of reading a child's exit status:
- the POSIX-based decode in `run_apply_artefacts` (`:427-436`);
- the shift-based decode after the install.bash call (`:718-721`), which Pass 4 extended with an exit-4 branch;
- `run_settings_merge` (`:445`), which still shifts.

`cwf-git-hook-dispatch:124-128` has an equivalent "undef, `signal N` or `exit N`" describer. Other items you are already holding: the `.claude` target-list copies, the end-to-end test's local `write_file`/`slurp`, `tasks_named`, the copier test's hand copy, and `mkdir -p`.

```cwf-review
state: findings
summary: reuse is good overall; three small optional cuts: a third whole-tree test snapshot walker that could move into the shared fixtures, a test that still commits and tags by hand beside the new release helper, and a further literal copy of the four CwF directory names in the tamper-refusal message
```