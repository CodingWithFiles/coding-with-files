<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 303.1
     Window start: 3675324e5dbede906d892c396e96c6363d7fd774   Run key: 3675324e5dbe-1791926665
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Misalignment review of c-design-plan.md (design), Task 303.1, fix round 2.

**What I checked.** Whether the four round-1 items were applied, by reading the current file and not just the changeset. I also checked D1's helper table against the I/O helper `sub` definitions that exist today under `.cwf/lib` and `.cwf/scripts`, and checked the plan against the alignment set (it has one defect, a truncated `applies-when` on central-template-pool, which this plan does not touch) and the dead-code plan-time heuristics. The changeset window holds only wf files, so there was no code to apply a rubric to.

**Round 1 is resolved.**
- D1 now has a Today → Becomes table. It covers `read_json_file`/`atomic_write_json`, `read_file_raw`, the two `_slurp` copies, the script-local `read_file`s, the `cwf-detect-merges` `capture_git`, and the `security-review-changeset` wrapper, which is kept.
- The stale `SectionRefs::_slurp` comment is named for removal.
- D11 retires ROW 7 along with its tests and its line in the header map.
- D13 adds the `PerlConventions.pm` header rule map.
- The `lock_file` abstraction is gone (D7 keeps the two lock sites as named exemptions).
- D2's `display` reuses `CWF::Common::printable` instead of inventing a new escaper.

**Findings:**

1. **D1's table still leaves out three existing I/O helpers, and two of them share a name with a new `CWF::IO` function.** This is the "Parallel implementation" heuristic in `.cwf/docs/dead-code-audit.md`.
   - `CWF::Backlog::_read_bytes` (`.cwf/lib/CWF/Backlog.pm:116`) is a plain `open '<:raw'` slurp with no `O_NOFOLLOW`, no `-f` check and no size bound, and it dies on failure. It is a second `read_bytes` with weaker protections. D8 says sites gain the protections, but this helper is not in the table.
   - `plan-round-resolve`'s local `write_bytes` (`.cwf/scripts/command-helpers/plan-round-resolve:1097`) wraps `atomic_write_text` and turns a die into a return of 0. Once that script imports `CWF::IO::write_bytes`, the local sub collides with it by name, and its contract is the opposite: it returns 0 where the new one dies.
   - `CWF::Common::read_free_text_file` (`Common.pm:1642`) is the scratch-file text reader from Task 299. It is a policy wrapper, like the `security-review-changeset` row, so it probably stays and reads through `read_text`. The table should say so.

   Fix: add rows. `Backlog::_read_bytes` becomes `read_bytes` and is deleted. The `plan-round-resolve` `write_bytes` is renamed (or inlined as an `eval` around `CWF::IO::write_bytes`) so the names cannot collide. `read_free_text_file` is kept and reads via `read_text`. Other sites, such as `TaskStack::_write`, `record-phase-sets::_write`, `GitHooks::_read_copy` and `cwf-manage`'s `read_version_file`/`write_version_file`, can reasonably go in d-'s per-site list under D8, but the plan should say the table covers helpers only.

2. **`display` depending on `CWF::Common::printable` creates a Common ↔ IO import cycle.** Today `Common.pm` uses no other CWF module. After the moves, `CWF::Common`'s `capture_git`, `append_record` and `append_diagnostic` call into `CWF::IO`, while D2 has `CWF::IO::display` call back into `CWF::Common::printable`. The cycle is avoidable: `printable` is a display primitive and belongs with `display`.

   Fix: move `printable` into `CWF::IO`, add it to the D1 table, and update its callers, so that `CWF::IO` depends on no other CWF module.

No other misalignment against the alignment set.

```cwf-review
state: findings
summary: the new I/O module's replacement table still misses the backlog module's own unprotected byte reader and a script-local write_bytes whose name and opposite failure contract would collide with the new function; the display function reaching back into Common creates a circular module dependency, avoidable by moving printable into the I/O module
```