<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 303.1.2
     Window start: de76c45d14652a00bd12a5bec29546c62e08654d   Run key: de76c45d1465-1792049931
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

robustness-1: applied. Each helper is deleted only when git grep -w finds no caller in .cwf or t; capture_cmd/run_quiet originals go in Step 5.
robustness-2: applied. t/security-review-changeset.t:3100 named in Step 2 JSON.
robustness-3: applied. Fixtures read_file passes follow => 1, keeping today's behaviour (303.1.3 exemption).
robustness-4: applied. init_script cannot die (it checks nothing it could fail on); stated, and an AC7 case added in e-.
Robustness review of the 303.1.2 implementation plan (`d-implementation-plan.md`).

**What I checked.** I read the plan, this task's b-, the parent's c- (D4, D7–D9), the parent d- "Rules for every step" and `site-inventory.md` §1, §6 and §7. I grepped `.cwf/` and `t/` for every helper the plan deletes. The changeset window holds only b- and d- prose, so there was no code in it to apply the changeset rubric to.

**Mechanical findings (0a).**
- The two `path-high` hits (`task-workflow.d/create:20`, `context-manager.d/location:14`) are shorthand. Each resolves to exactly one file under `.cwf/scripts/command-helpers/`, so they are harmless.
- The two `path-advisory` hits (`IO.pm`, `t/io.t`) are new files.
- The `symbol` hits are the live callers this task converts. They are expected, but finding 1 below comes from them.

**Findings**

1. **Step 2 deletes `run_quiet`/`capture_cmd` from `Common.pm` while callers outside the library still use them, so that commit goes red.** This breaks b- NFR5 and the inherited rule "deleted in the commit that converts its last caller". The callers are converted only in Step 3 or Step 5:
   - `.cwf/scripts/command-helpers/task-workflow.d/delete:30` imports `run_quiet` from `CWF::Common` at compile time (Step 3).
   - `t/lib/CWFTest/Fixtures.pm:467,496` calls `CWF::Common::run_quiet`, and most git-backed tests go through it (Step 5).
   - `t/migrate-v21-file-order.t:26` and `t/task-reference-template-version.t:28` `use CWF::Common qw(run_quiet)`, so the whole file fails to compile.
   - Direct utility calls also sit in `t/artefacthelpers.t:748`, `t/capture-git-migration.t:52,272`, `t/cwf-active-hours.t:38`, `t/task-state.t:2348–2386` and `t/common.t:475,531,670`.

   Fix: either move the deletion of the old `capture_cmd`/`run_quiet` to the last step that converts a caller (Step 5), or put those script and `t/` callers into the Step 2 Spawns commit. Apply the same check to every helper deleted in Steps 2–4. Before each deletion commit, run `git grep -w <helper> -- .cwf t` and require it to come back empty apart from the deletion itself.

2. **A test asserts source text that the JSON conversion removes.** `t/security-review-changeset.t:3100` requires `trunk_ref`'s body in `Versioning.pm` to match `read_json_file($path)`. Converting it to `read_json` in Step 2 JSON fails that assertion. The general rule "tests that pin a converted site go in its commit" covers it in principle, but a regex over source is easy to miss. Name it in Step 2 JSON and rewrite it to `read_json($path)`, keeping its intent: `trunk_ref` reads only the path it is given.

3. **Fixtures `read_file` on `read_bytes` quietly stops following symlinks.** Step 5 keeps the scalar undef-on-failure contract. But today's `open '<:raw'` follows a symlink, and `read_bytes` defaults to refusing one (and FIFOs). A test reading through a symlink then gets `undef`. Callers written as `read_file(...) // ''` (for example `t/cwf-check-tree-symlinks.t:55`) or `is(read_file(...), undef)` would then pass vacuously instead of failing. Fix: Step 5 should either
   - pass `follow => 1` inside Fixtures `read_file` to keep today's behaviour (the 303.1.3 guard will need a `%IO_BYTES_EXEMPT` entry for it), or
   - keep refusal and state it, with a check that no `t/` caller reads through a symlink.

4. **Where `init_script()` sits in the gating hooks is not stated.** Step 3 puts it "first in all 61 scripts" (c- D4: "after its `use` lines"). That is outside each hook's malformed-input `eval`, for example `pretooluse-bash-tool-check:807` and the planning guard's handling. A die there exits non-zero before the hook's own decision logic runs. For the fail-closed `pretooluse-planning-write-guard` that is an allow where today's path would reach deny, which goes against b- FR9. Fix: either state that `init_script` cannot die (its binmode and `@ARGV` encode return nothing checked), or put the call in the three §6 hooks inside the existing handling. Add an AC7 case for it.

The rest is sound for robustness:
- The test order (kept-protection tests green on the unconverted code, defect tests failing first).
- The defined-check-and-die conversion for the dying helpers, with failure-path tests.
- The fail-closed `absent`-only branching.
- The `wrote:`/`not written:` reporting for multi-file runs.
- The per-site symlink decisions for `read_file_raw` callers carried by the inventory.

```cwf-review
state: findings
summary: deleting the old run_quiet/capture_cmd in the library step breaks a script and many test files that still import or call them, so that commit goes red; a test regex pins read_json_file in Versioning source; the Fixtures read switch silently stops following symlinks; init_script placement in fail-closed hooks unstated
```