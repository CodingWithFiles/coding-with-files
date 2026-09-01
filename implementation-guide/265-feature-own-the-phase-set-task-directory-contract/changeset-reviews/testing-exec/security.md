## What I reviewed

The artefact is the documentation portion only (7 wf files, `a-` through `g-`, all new in this window because the anchor fell back to the task baseline — context block: `anchor c7460f5b93a2 step 2 no-recorded-anchor`). The 2019 production lines are deferred.

Against the threat model in `.cwf/docs/skills/security-review.md` § "Threat categories":

**(a) shell/command construction** — the docs introduce no new `system`/backtick surface. The only shell in the record is the manual `sha256sum <path>` used to derive the new manifest digests, deliberately chosen so verifier and producer do not share an implementation (`f-` § Blockers Encountered). The three stated preconditions for the textual manifest edit — one digest per entry, old value asserted unique before substitution, `cwf-manage validate` clean immediately after each of the three refreshes — are the right ones, and the accompanying "this must not become a helper" is the correct posture, not a gap.

**(b) git/untrusted input parsing** — no new git-output consumption in the doc portion.

**(c) prompt injection / untrusted strings into agent-read sinks** — this is where the task's real surface is, and it is handled. `readdir`-derived names now reach `cwf-manage validate`'s output for the first time (the off-set report). `f-` Deviation 2 records that the sink moved from the violation structure to `log_msg` and that the FR4(c)/NFR4 obligation travelled with it. I verified there is exactly one clamp implementation and that the new sink reuses it rather than re-deriving: `CWF::TaskLayout::clamp_name` (single definition, exported, documented at its definition with the refuse-never-escape rationale) is called for both the entry name and the task directory name at `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Workflow.pm:101` and `:107`. `g-` TC-13's own honesty about the clamp being unreachable via the entry-name route (off-set membership already requires `/\A[a-j]-[a-z-]+\.md\z/`) is correct and the test exercises the function directly rather than a path that cannot be walked. The two new carps taking literal text, and the type being charset-validated before it becomes a path component (`WorkflowFiles.pm:240` croak, `$dir` formed at `:285`), are both closed explicitly in `g-` § Non-Functional.

**(d) environment variables** — untouched.

**(e) pattern risk** — `f-` Review Disposition already absorbed the one I would have raised (`security 3`: a surviving `-f` sitting beside a "never `-f`" membership rule, now carrying a comment saying why it does not bind there and what breaks if the line is copied into a membership check). FR9's invisible-omission hazard is closed: `CWF::TaskLayout` is registered in `.cwf/security/script-hashes.json:218`, `path` + `sha256` with no `permissions` key, which is right — recorded permissions are a ceiling and 14 of 15 sibling lib modules carry no key.

Two findings.

## Findings

**1. `c-design-plan.md` still argues against the code path that fixed a live fail-open, and it is the doc a future maintainer will consult for the "why".**

Two passages in the shipped design file say the completion metrics must **not** call `compare()`:

- Data Flow item 5: "`CWF::TaskState`'s completion metrics use **`resolve` plus their existing per-file status read — not `compare`.** Review caught the first draft routing the hottest path in the system through the classifier…"
- § Constraints: "the completion metrics do not call `compare` at all (NFR1)"

The shipped code does the opposite — `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm:995` calls `CWF::TaskLayout::compare($task_dir)`, with the in-file comment at `:1001-1007` naming the reason. `f-` Review Disposition (robustness 2) records why: the separate presence path was a live fail-open, because `status_get` follows a symlink, so a planted link under an expected phase name could inject a `Finished` status into the completion metric that the fail-closed subtask gate reads.

Three things make this actionable rather than pedantic. The performance argument the stale text rests on turned out to be wrong in the other direction — routing through `compare()` made the whole-tree median *faster*, +4.9% against +6.2% (`g-` § Non-Functional). This task demonstrably does write review corrections back into `c-` — D3's blast radius carries an inline "**BLAST RADIUS — CORRECTED at implementation-exec review**" block — so leaving these two uncorrected reads as an oversight, not as a policy of treating plan files as immutable history. And the residual risk is specific: the design doc as written hands the next maintainer a performance rationale for reverting a security fix, with no marker that it was overturned.

Fix: annotate both passages in the same style as D3, citing `f-` Review Disposition robustness 2 and `TaskState.pm:995-1007`. `d-implementation-plan.md`'s corresponding text should be checked in the same pass.

**2. The production code has been deferred for size at both exec phases, and nothing in the workflow reviews it before merge.**

`f-` § "Changeset Review — Code (Deferred)" records `cap exceeded: 1841 production lines > 1000` and states the gap plainly. This phase defers again at 2019 lines. The second deferral is not an accident and will not self-correct: `g-testing-exec.md` carries no `**Review Anchor**` field, so the window fell to step 2 (task baseline) and re-shipped all three tranches — and it would over-include even with a correctly carried-forward anchor, because `f-`'s `deferred` state correctly forbids the anchor advancing past an unreviewed phase (`security-review.md` § "The anchor"). So every later phase inherits the same over-cap window and defers again. The documented remedy — "split the task into a smaller changeset" — has no moment inside this workflow at which it can happen.

The concrete consequence: the four NFR4 surfaces this task ships are asserted in prose and by the task's own tests, and no reviewer has read the code implementing any of them — `lstat`-based presence in the fail-closed subtask gate (the fix for the symlink injection above), `clamp_name` and its two call sites, the two literal-text carps, and the validate-before-path-component ordering. The suite (96 files, 1720 tests) and `cwf-manage validate` are real gates but they check what the author thought to assert, which is exactly what a reviewer is for.

Two things to do. Before merge, either run one dedicated under-cap review of the ~1841 production lines, or record an explicit named acceptance in `h-`/`j-` listing those four surfaces as unreviewed — `f-`'s existing statement is honest but it is prose in one phase file, not a carried record. Separately, the propagation loop is a CWF-surface defect worth its own backlog entry: a size deferral at phase N guarantees deferral at N+1 and beyond, so the cap's stated remedy is unreachable and the anchor stalls permanently on a task that completes normally.

## Not raised

`g-`'s missing `**Review Anchor**` and `**Reviewers launched**` fields fail *wide* on coverage and are subsumed by finding 2. The accepted `status-aggregator-v2.0` residual (malformed `{"progress": }` for an explicitly named v2.0 task with an unsupported type) is a truncated emit to a machine consumer, not an injection surface; it is an owner decision, characterised by a test with its polarity corrected, and carried on the v2.0-removal backlog entry.

```cwf-review
state: findings
summary: the design doc still argues against the exact code path that fixed a live symlink-injection fail-open in the completion metric, and this task's production code has now been deferred for size at both exec phases with no reviewer having read a line of it
```