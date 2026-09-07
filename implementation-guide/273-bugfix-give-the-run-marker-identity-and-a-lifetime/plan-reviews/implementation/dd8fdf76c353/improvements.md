<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 273
     Plan revision: dd8fdf76c3536fb0d7fbb61869e8f4830ee20db4   Run key: dd8fdf76c353
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- Factor the run-boundary procedure instead of editing two copies three more times: applied — `begin_review_run` in `CWF::ArtefactHelpers`, exactly where you placed it and for your reasons (both callers already import `atomic_write_text`; no cycle; D1's layering untouched). The testability argument carried it: the run boundary is now exercisable under `local $SCRATCH_BASE` rather than only by invoking a live helper.
- The sidecar is the largest discretionary block and the ledger took over its case: **put to the owner as you suggested, and the owner dropped it.** The mtime comparison against the epoch inside `run=` is now the mechanism, and with it go the write-ordering rule, the abort path, the upgrade rewrite and four classifier validation rules — and, unexpectedly, the whole `unattributed` migration case.
- The ledger records four fields with one reader: applied — `agent_id` and `run` only; family, task and phase are re-derivable from the marker at lookup.
- `cwf-claude-settings-merge` does carry an event allowlist: applied, and verified independently at line 128 before changing the plan. It is now a stated edit across four sites plus a test asserting the registration lands on `SubagentStart` and that an unknown event is not silently downgraded.
- Recorded, not re-litigated: your note that D8, the TTL and D5's direction are owner-mandated.

## What I read

- Plan under review: `/home/matt/repo/coding-with-files/implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/d-implementation-plan.md` (whole).
- Prior plans declared **written**: `b-requirements-plan.md` and `c-design-plan.md` whole; `a-task-plan.md` **not read** — the design restates the Task 239 scenario it carries verbatim at its head, and no finding below turns on it. Reporting that rather than implying I read it.
- `prior_lens_review` (design round, improvements): read whole; its marker names my lens. Of its four asks, three are visibly applied in `c-design-plan.md` (`started=` deleted, `/dev/urandom` fallback cut, `scratch_parent_checked` kept private and shared with `scratch_dir`) and carried into this plan. The fourth — the sidecar's discriminating power — was answered by adding the ledger, but the sidecar's *retention* was not argued; see finding 2. I am not re-litigating that as a design finding, only costing it in this plan.
- `prior_round_lens_review`: none — first round on this file. `plan_change_committed`: none. `plan_change_worktree`: not supplied (untracked).
- The five supplied `plan_source_history` artefacts were **not** read: every claim below is about the current state of the files, which I read directly. 16 of 24 cited paths were not supplied (path cap); none of them is a path I needed.
- Working tree, read to confirm the plan's claims: `.cwf/scripts/hooks/subagentstop-changeset-review-capture` (whole), `.cwf/scripts/command-helpers/security-review-classify:300-397` (discovery scan), `security-review-changeset:404-463` (sweep + marker write), `plan-mechanical-check:165-218` (same), `cwf-claude-settings-merge:100-147` (`read_hook_directives`), `.cwf/lib/CWF/Common.pm` (exports, `scratch_parent`/`scratch_dir`), `.cwf/lib/CWF/ArtefactHelpers.pm` (module deps).

## What is sound

Step 0 as a gate rather than a warm-up is right, and "no fallback is invented at this point" is the correct posture for an unverified harness fact. Step 1's "contract alone, red first, `$SCRATCH_BASE` localised" is the cheapest order available and keeps Task 272's failure out. The explicit "existing tests must stay green **unchanged**, a change there is a signal the design was misread" (Step 2) is a real cost-avoider. Moving `read_run_marker` into `CWF::Common` under the same name and deleting the hook's `%FAMILY` (lines 114-184 of the hook) is pure subtraction and confirmed available.

## Findings

**1. The plan shares the marker *grammar* between the two run boundaries but leaves the run-boundary *procedure* as two copies — factor it, and cut both the 75 projected lines and the test problem underneath them.**

`security-review-changeset:410-463` and `plan-mechanical-check:176-218` are today near-identical: same `opendir`/`readdir`/`\A[a-z-]+-review-output-\Q$phase\E\.out\z` sweep, same symlink-skip + ENOENT-tolerant `unlink`, same `warn`/`exit 1` posture, same `scratch_parent` → `atomic_write_text($marker, "task=…\nphase=…\n", mode => 0600)`. The only differences are the extra `security-review-changeset-<step>-docs.out` sweep entry and the option name (`wf_step` vs `plan_type`). This plan then applies **three** further parallel changes to each copy (sweep extended to `.run`, sweep the ledger, mint + conditional write) — line 55 and line 57, "~40 lines net" and "~35 lines net".

Named alternative: one `begin_review_run($family, $task, $phase, $scratch, extra_sweep => [...])` returning `($run_id, undef) | (undef, $err)`, in `CWF::ArtefactHelpers` — where `atomic_write_text` already lives, which **both** helpers already import (`security-review-changeset:135`, `plan-mechanical-check:53`), and which can `use CWF::Common` without a cycle (`Common` depends on no CWF module, `ArtefactHelpers` pulls `Digest::SHA`/`JSON::PP`/`File::Temp` already). Each call site becomes ~8 lines: call, `warn "$PROG: …"`, `exit 1`. D1's layering argument is untouched — nothing new reaches the hooks, which never call this.

Two gains beyond the ~40 lines. First, this is the *same* drift the task exists to fix: FR1 makes the grammar single-sourced, and this plan still leaves the procedure that uses it duplicated, so the next change to the sweep has two sites again. Second, testability — Design Priority 1. As written, the only way to test "non-run-boundary phase writes no marker and continues" is to invoke a run-boundary helper, which is what destroyed five reports in Task 272; a library sub is testable under `local $SCRATCH_BASE` alongside the Step 1 contract tests. Trade-off: one more exported name in `ArtefactHelpers` and a parameterised sweep list, against two divergent copies of a deleter. The copies lose.

**2. The sidecar is the plan's largest discretionary block and D8's ledger has taken over the case it was added for — replace it with an mtime comparison against the run id's own epoch, or record in this plan why it survives.**

The sidecar costs, across this plan: `review_sidecar_path` in `Common` (line 39), `.run` added to both sweeps (lines 54, 56), sidecar-before-report ordering plus abort-on-failure plus the monotonic-upgrade rewrite in the capture hook (line 50), the classifier's sidecar read with its symlink / non-regular / byte-cap / charset rules and the `unattributed`-vs-unreadable distinction (lines 60-61), and the red-first cases for all of it in Steps 4 and 5. On the plan's own projection that is a large share of the ~545 lines and the majority of Steps 4-5.

What it buys, now that the ledger refuses stragglers at write time, is one case: a prior-run report that survived the sweep (`security-review-changeset:426-427` skips symlinks and tolerates a failed `unlink`), plus a marker that rotated between capture and classify. Both are "this artefact predates the current run".

Named alternative, using only what D2 already mints: in the discovery scan at `security-review-classify:326-335`, `stat` each matched file and skip one whose `mtime` is earlier than the epoch field of the marker's `run=`. One `stat` per report — cheaper than an extra `sysopen` per report, so NFR1 improves — no new path shape, no `.run` in either sweep, no write-ordering rule, and no partial-write class in the capture hook (a class this plan currently has to design *around*, at line 50 and Step 4's first bullet). The classifier's `foreign-run` line shape stays; only its evidence changes.

The design's stated reason for not taking this — "`started=` is deleted" (`c-design-plan.md:9`) — does not hold: D2 keeps the epoch as field 1 of `run=`, and D3 already parses it for the TTL, so the comparison value is present and validated.

Trade-off, stated rather than assumed. `mtime` is settable by any same-uid process with `utime`, and a stale report *copied* into the directory gets a fresh mtime and passes; a sidecar catches that. But the sidecar's content is a run id copied out of a 0600 same-uid marker the same process can read, so an adversary who can copy a report can write a matching sidecar — NFR4 already says the identity is "not a secret… not a capability". Against the accidental case that actually occurs (sweep survivor, rotated marker) the two are equivalent. The sidecar's one genuine advantage is surviving an mtime perturbation from an unrelated tool touching the scratch tree; if that is the reason to build it, this plan should say so, because as written no line of it argues the sidecar against the timestamp.

This is a design decision (D4), so the action here is: put it to the owner before Step 4 rather than discover the cost mid-exec — the same route D8 took. If the sidecar is kept, add one sentence to the plan naming what it buys over the mtime comparison, so the exec phase is not building an unargued mechanism.

**3. The ledger records four fields and one has a reader — drop the other three or name their consumer.**

Line 45 says the start hook records `agent_id → {run, family, task, phase}`; line 50 and D8 describe exactly one use, comparing the ledger's run id to the marker's. `family`, `task` and `phase` are re-derivable from the marker at lookup time and, being written to a file under world-writable `/tmp`, each one carries a charset validation, a "required key" branch, a repeated-key case and a test in `t/subagentstart-changeset-review-ledger.t`. Record `agent_id=<id> run=<id>` and nothing else, or state in the plan which decision reads the other three. D8's own headline is "records `agent_id → run id`"; the parenthetical widened it without a caller.

**4. Scope correction: `cwf-claude-settings-merge` does carry an event allowlist, and `SubagentStart` is not in it.**

Line 66-68 says "no code change expected: it parses `cwf-hook-event: (\S+)` generically. **Verify, do not assume**." The hedge is right and the verification result is available now: `read_hook_directives` at `.cwf/scripts/command-helpers/cwf-claude-settings-merge:128` validates against `/^(?:Stop|SubagentStop|PreToolUse|PostToolUse|UserPromptSubmit)$/` and silently falls back to `'Stop'` otherwise — an unmodified merge would register the ledger hook on the wrong event with no error. Three further sites carry the same list in prose: lines 11-14 and line 52 of that helper, plus its test. Change "no code change expected" to a stated edit, and note that the failure mode is silent (default `Stop`, not a warning), which is what makes it worth a test assertion in `t/cwf-claude-settings-merge.t` rather than an eyeball at Step 3.

**5. Not a finding, recorded so it is not mistaken for one.** D8's ledger — a second hook, a registration, a harness dependency, roughly doubling the changeset — is an owner decision taken on evidence and recorded honestly at `c-design-plan.md:253-255`. The TTL, D5's convergence direction and the rejection of the filename carrier are requirements-phase mandates. I am not re-litigating any of them at implementation.

```cwf-review
state: findings
summary: the two run boundaries stay two copies of one sweep-plus-marker-write procedure while the plan applies three more parallel edits to each — factor it into CWF::ArtefactHelpers, where both callers already import atomic_write_text, cutting ~40 lines and making the run boundary testable without invoking a live helper; the sidecar is the plan's largest discretionary block and the ledger has taken over the case it was added for, leaving one case (sweep survivor / rotated marker) reachable by comparing report mtime to the epoch already inside run=, which also deletes the write-ordering and abort rules Step 4 is mostly about; the ledger records four fields with one reader; and cwf-claude-settings-merge does carry an event allowlist excluding SubagentStart, so "no code change expected" is wrong and its failure mode is a silent fallback to Stop
```