<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 352
     Window start: 54561ece5e3f6ec88547b1d22f2530290a51cdb1   Run key: 54561ece5e3f-1798566566
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; one removal step serves both cases, and an emptied list goes in both

**What I read.** In full: the design plan, a-task-plan.md, b-requirements-plan.md, the changeset, and my lens's round 1 report. In part: `cwf-claude-settings-merge` (lines 160-191 and 770-1129), `CWF::Common` (lines 450-499, `pinned_git`) and `CWF::IO` (lines 70-119, `display`). `{plan_source_paths}` and `{plan_source_history}` were not given. I ran no code.

**Round 1 findings**
- improvements-1: fixed. `reconcile_trust_denies` now only filters out the retired six and adds what is missing, and `is_cwf_owned_deny` goes. Step 7, the component list and the "Existing code" line agree.
- improvements-2: fixed. b- states the on-then-off-without-a-commit case as a limit, FR5 documents the restore-and-merge remedy, and AC5 tests it.

**Problem in one sentence.** The merge deletes `Read(...)` rules and the `sandbox` block by shape. It must delete only what CwF wrote, earlier releases' files included, and say so.

**Moving parts.**
- one record reader (three git reads)
- one entry-by-entry edit
- type checks with the feature on
- the printed lines

**Is the solution more complex than the problem?** No, apart from the small point in finding 1. I weighed what this round added:
- **Reading the committed settings as well as `cwf-project.json`:** earns its place. It costs one more read through the same call, and stops the merge deleting a user's own entries when the feature was set on but never merged. Reading either file alone loses: the configuration shows only what was asked for, and the settings file alone means judging by shape again.
- **The empty-list and undef return values:** both are needed. A feature that was on with no paths still has two keys to remove.
- **Splitting the decode step out of `read_latin1_json`:** this is reuse, and smaller than a second decoder.
- **Turning a value back into octets before `display()`:** needed. `display()` takes a character string as it is, and the script holds one character per octet.
- **The commit advice on the `sandbox: on` line:** it prints even when there is nothing to commit. Printing it only on a change would need change tracking, so the unconditional line is the better trade.

**Reuse.** `pinned_git`, `@GIT_LOCATION_VARS` and `display()` all exist as the plan describes. `pinned_git` does not remove the location variables itself, so the plan is right to call for that separately.

## Findings

1. **Removal is described twice, and only the feature-off version tidies up after itself**

   Where: Data Flow steps 5 and 6.

   Step 5 removes the dropped paths' entries, and also any `denyRead`, `filesystem` or `sandbox` that this leaves empty. Step 6 removes the same kind of entries but says nothing about empty containers. Suppose the credential list is emptied while the feature is on. As written, the file keeps `"filesystem": {"denyRead": []}`, where today's merge writes no `filesystem` key (script lines 917-922). If that is committed and the feature is then turned off, step 5 did not empty that list itself. Read literally, it stays, and so does a `sandbox` block holding nothing else. This is harmless to the user's protection, but it is CwF residue that nothing prints.

   Do: make removal one step used in both cases: drop the paths' entries, then drop a `denyRead` or `filesystem` that this left empty. The off case then also removes the two keys and an emptied `sandbox`; the on case sets the keys and adds what is missing. This is less text and one code path. It loses nothing, since the on case recreates the containers when it has paths to add. AC3's list-shortening case could check it by taking the last path off.

   Grade: Simple, minor

**Otherwise.** The design is the smaller sound option. I found no existing mechanism in the merge script or `CWF::Common` that would replace the record reader, and a record file would still be the larger choice.

```cwf-review
state: findings
findings: 1
summary: git as the record remains the smaller sound option and both earlier findings are fixed; removing a path while the sandbox feature is on does not say it drops an emptied deny-read list, so an empty CwF container can stay behind, which one shared removal step would avoid
```