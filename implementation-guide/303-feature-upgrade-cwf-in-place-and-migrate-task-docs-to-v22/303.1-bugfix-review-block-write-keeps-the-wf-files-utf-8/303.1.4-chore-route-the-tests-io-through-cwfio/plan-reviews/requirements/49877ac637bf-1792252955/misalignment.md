<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 303.1.4
     Window start: 49877ac637bfd0497d94d96a6d56e75f322c42f3   Run key: 49877ac637bf-1792252955
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Misalignment review: 303.1.4 b-requirements-plan.md (round-5 fixes)**

I checked the requirements against the alignment set. The entries whose condition applies are `standing-requirements.md`, `perl.md` (extended to `t/` here), `git-path-output.md` and `hash-updates.md`. I also checked them against the code that already exists in `.cwf/lib/CWF/IO.pm` and `t/lib/CWFTest/Fixtures.pm`, and against the two backlog items the plan cites. The set's header reports one defect, a cut-off `applies-when` on `central-template-pool`. That entry does not apply to this change, so the defect doesn't weaken this review.

**What is aligned:**
- **The text/bytes helper pairs.** `run_cmd`/`run_cmd_bytes`, `write_file`/`write_file_bytes` and a text `read_file` follow the existing split in `CWF::IO`: `read_text`/`read_bytes`, `write_text`/`write_bytes`, `decode_text`/`encode_text`.
- **`read_file` on invalid UTF-8.** It now dies naming the path. That matches how `must_read_text` already croaks, and the product's `invalid-utf8` outcome.
- **The sink runner.** A code ref per chunk follows the existing callback pattern of `CWF::IO::each_line`. The record sink that splits on `"\0"` follows `git-path-output.md`.
- **Scope.** The runner stays in `t/lib`, and moving it into `CWF::IO` is deferred to backlog item `yDIKIun7w6i5NxPg2oYgQA`, which exists and matches FR10. This respects owner decision 1 (no `t/`-specific code in `.cwf/`) and FR2 (`capture_cmd` unchanged).
- **The `use utf8;` check in `t/`** extends the rule `perl.md` already sets for `.cwf/`. It doesn't introduce a new convention.
- **The dozen or so per-test `sub run`/`sub run_cmd` copies** (e.g. `t/phase-set-consumers.t:51`, `t/subtask-gate.t:528`) are covered by FR4's rule that an inline copy is replaced by the call.

**Finding:**

1. **FR10 leaves the new runner's option names unpinned, though they will later have to match `capture_cmd`.** Backlog item `yDIKIun7w6i5NxPg2oYgQA` says `CWFTest::Fixtures::run_cmd` "collapses onto the product runner", which is `capture_cmd`'s successor. `capture_cmd` spells these options `stderr => 'merge'` and `chdir => <path>`. FR10 only says "an option merges stderr into stdout", and the existing `run_cmd` uses `cwd`. The d- plan already shows the drift: it specifies `merge => 1` and `cwd`, with `stdout`/`stderr` taking sink code refs. Under that design the key `stderr` would mean a sink in `run_cmd` but a mode string in `capture_cmd`. Every call site added by this task's conversion would then need rewriting when the backlog item lands, and the two runners would read differently in the meantime.
   - **Where:** FR10, second bullet ("An option merges stderr into stdout in the order written").
   - **Fix:** add one clause to FR10 saying that `run_cmd`'s option names follow `capture_cmd`'s (`stderr => 'merge'`, `chdir`), with sinks under keys that don't collide with them (e.g. `stdout_sink`/`stderr_sink`). Or, if the owner prefers the d- names, record in FR10 that the backlog item takes on the rename. Either way, settle it in b- so d- has a requirement to follow.

```cwf-review
state: findings
summary: the new test command runner leaves its option names open, and the implementation plan already uses merge and cwd keys where the product runner it is meant to merge into uses stderr merge and chdir, so the planned merge would mean rewriting every converted call site
```