<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 311
     Window start: b0b8f0dfe8ee46d6a30dadb59d223156b3552bbf   Run key: b0b8f0dfe8ee-1795351207
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — read_config takes ($cfg, $why) and dies with fixed absent/unusable lines before checking major_minor; TC-V1/TC-V2 kept with updated messages.
- robustness-2: applied — cache dropped (with improvements-1); _reset_config_warning() lets each subtest assert its own line.
- robustness-3: applied — one absent return, ({}, 'absent'), stated once; consumers treat it as silent. e- adds the cwf-apply-artefacts "nothing at the path" case.
- robustness-4: applied — absent config → seed exit 1; a third stdout source names the tags-unreadable/check-failed fallback.
- robustness-5: applied — only calls with prog set the latch, and the hook's dynamic warn handler routes whichever call reaches it first.

I read the design plan, my requirements-phase robustness report and the changeset. The changeset holds only the b- and c- plan files, so it has no code to check against the FR4 rubric. I also traced the design against `.cwf/lib/CWF/Versioning.pm` (`read_config`, `trunk_ref`, `base_path_checked`, `bump_to`), `cwf-apply-artefacts` `derive_base_path`, `CWF::ReviewCapture`, `CWF::ReportPreserve` and `t/versioning.t`.

All three requirements-round robustness findings are carried into the design:
- the capture hook's sink goes to the log (D3);
- the seed is checked before it is written and prints its source (D5);
- NFR5's exception is stated.

The issues still open are new and come from the design itself.

## Findings

1. **`read_config` loses its "file missing" and "file unusable" errors.** Location: D1 and Data Flow step 3.
   - Today `read_config` dies with "not found at" for a missing file and "Invalid JSON in" for a broken one. `t/versioning.t` TC-V1 and TC-V2 pin both.
   - Under D1, `read_config` is `project_config()` followed by `major_minor_problem`. An absent file returns `{}`, so the helper reports `versioning-absent` when the real problem is that there is no config file.
   - An unusable file makes `project_config` return `undef`, and its interface returns no reason. So `read_config` cannot say why, and D2's tokens have no value for this case either. Called without `prog`, it also emits no FR3 line.
   - Fix: have `read_config` take `($cfg, $why)` from `project_config_at`, or have `project_config` return the reason too. It should die with a fixed phrase for each class, absent and unusable, before checking `major_minor`. Keep TC-V1 and TC-V2 passing, with their messages updated.

2. **The per-process cache hands out one mutable hashref and is never invalidated.** Location: D1 (`project_config`, "cached per process per path"), D5 and `bump_to`.
   - `read_config` would return the cached object, and `bump_to` (`Versioning.pm:361`) mutates `$cfg->{versioning}{last_released}` in place before `write_json`.
   - If the write dies, the cache holds a value that was never written. Every other consumer in the process then sees it.
   - The seed writes the config too, so a later read in the same process would see the stale copy.
   - In-process tests rewrite configs (for example `t/versioning.t:323`). AC3 also needs the "once per process" line to fire once in each subtest, which a process-wide latch prevents.
   - Fix: return a copy from the cache, or drop the cache. Only the emit-once latch needs process scope. Invalidate the cached path in `write_json` callers (`bump_to`, the seed). Expose a test-only reset for the cache and the latch.

3. **The two descriptions of the absent case disagree.** Location: D1 versus Interface Design.
   - D1 says absent returns `({}, 'absent')`. Interface Design says `($cfg_or_empty_hash, undef)`.
   - `derive_base_path` (`cwf-apply-artefacts:470`) and `trunk_ref` (`Versioning.pm:111`) branch on `$why ne 'absent'`. Under one reading, moving them onto `project_config_at` makes absent look like an unusable token, so `derive_base_path` would warn on the documented silent case.
   - Fix: pick one return for absent and state it once. Add an AC3 "nothing at the path prints nothing" case for `cwf-apply-artefacts`.

4. **The seed's behaviour on a missing config and on a git failure is not fully specified.** Location: D5 and the Helper CLI section.
   - (a) "Exit 1 on a config it cannot read" does not cover absent, which reads as `{}`. The seed would then create a config holding only `versioning`, with no template keys. State that absent means exit 1, because `/cwf-init` must have written the template first.
   - (b) After a git failure, D5 gives the stdout line only for the "from tag" and "no release tags found" cases. The warning goes to stderr, but the SKILL relays the stdout line. The owner could therefore see a plain `v0.1` with no sign that the tags were never read, which is the outcome FR5 forbids.
   - Fix for (b): define a third stdout form, for example "(tags could not be read; check this value)". Use it for the git-failure fallback and for the fallback when the seed fails its check. Assert it in AC5.

5. **The emit-once latch depends on which caller reaches it first.** Location: D3.
   - The first unusable read in a process emits through that caller's sink. If anything in the hook process calls `project_config(prog => …)` without the log sink before `preserved_run_dir`, the line goes to hook stderr and the later log-sink call stays silent.
   - Fix: state that only calls that pass `prog` set the latch. Make the hook path's call site the only config reader in that process, or make the hook pass its sink everywhere it reads. AC3 already asserts empty hook stderr, which would catch this, so keep that assertion.

```cwf-review
state: findings
findings: 5
summary: versioning reader would misreport a missing or unreadable config as an absent versioning key; the per-process config cache hands out one mutable hashref that a failed version bump can poison and that writes and tests never invalidate; the absent-config return is specified two ways, which can make the gitattributes path warn on the silent case; the init seed has no stated outcome for a missing config and no printed line for its git-failure fallback; the warn-once latch routes by whichever caller reads first
```