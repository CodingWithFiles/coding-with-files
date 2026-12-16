<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 324
     Window start: 37157c6f99dce13cda638e2331175cfeefe66162   Run key: 37157c6f99dc-1797353509
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; the docs say untracked work counts (Correct)
- misalignment-2: applied — minor; as improvements-4 (Correct)
- misalignment-3: applied — important; the docs say closure refuses a failing tip seal, so no phase closes over one, and git log lists waivers (Correct)
- misalignment-4: applied — minor; owner_question, the validator and the project spec no longer name the removed routes (Correct)
- misalignment-5: applied — minor; round-file fields, the passing-waiver count and "sealed" corrected (Correct)
- misalignment-6: applied — minor; plan-review.md states once that a v2.1 task must be migrated (Simple)
## Misalignment review: Task 324, implementation-exec changeset (window 37157c6f..785141984)

**Alignment set degradation.** The header reports `defects: 1`, a truncated applies-when on `central-template-pool`. It does not apply here: nothing in this window reads or passes on a task's `phase_set`. `dropped: 0`.

**Previous round (run key 94381391f0e1-1797334663, misalignment lens, marker confirmed).**
- **Applied, and correct in the code:**
  - 1: `_round_problem` now uses `round_record_parse`, and `_sealed_round` reuses the result.
  - 2: `# end` is read through `context_records_of` and is listed in the legend.
  - 3: task numbers now come from `parse_dirname`.
  - 4: the phase-file lookup uses `review_wf_file`.
  - 5: chain letters come from `round_table`.
  - 9: there is now one `Seal::waive_line`.
- **6 (docs) is mostly applied.** The glossary, the security review doc, the checkpoint-commit doc, the plan-review doc, the retrospective extras doc and the sandboxing doc are rewritten, and the broken late-reports anchor is fixed. What remains is in findings 3–6.
- **7 was declined, on the grounds that a grep is enough.** The rewritten docs now say the status walk names a failing seal, and it does not (finding 3).
- **8 was declined.** I have not raised it again.

**Checked and consistent:**
- Every changed hashed file has a refreshed `sha256` (hash-updates.md).
- The Perl conventions are followed.
- The waiver uses `printable` for agent-written text.
- `Privacy::discard_plan` uses `pinned_git`.
- Code left without callers (the refresh subs, the anchor readers) is in d-'s slice D list, so I have not raised it.

Outside this lens: `security-review.md` § "Late reports" now has a line that starts with a stray `. One whose record…`.

## Findings

1. **The docs say untracked files are excluded; the code now includes them**
In this window, `Seal::changed_since` adds untracked work (`ls-files --others`) to closure and to the producer's `uncommitted` refusal. The producer's own header says "untracked included". The docs changed in the same window still say the opposite:
- the glossary's closure gate: "untracked files excluded";
- `checkpoint-commit.md` § "The closure gate": "(untracked files excluded)";
- `security-review.md` § "Closure, and what counts as a change after the round": the same words.

`checkpoint-commit.md` is the normative statement of the gate, so an agent that follows it is refused, and the refusal names a file the doc said does not count.
Grade: Correct, minor

2. **The seal's untracked-file rule differs from the producer's existing one**
`changed_since` keeps an untracked file only if it is a regular file, non-empty and not at the top level, and it drops symlinks (`!-l`). The producer's `list_untracked_files` keeps regular files and symlinks. Its comment says "untracked symlinks must stay reviewable (TC-GUARD1a / TC-209-1)", and it already handles the sandbox's `/dev/null` device placeholders.
- Under a seal, the producer sets `@untracked = ()`. So in a v2.2 task an untracked symlink under review is never reported as `uncommitted` and is never put in a window.
- Dropping every top-level file goes further than the placeholder case needs: `-f` already excludes the devices, and `-s` excludes empty files.
- Fix: use one classification for both sites, starting from `list_untracked_files`' rule.

Grade: Correct, minor

3. **The docs say the status walk names a failing review seal; nothing in the walk reads seals**
- `retrospective-extras.md` Step 6a says "A review seal that does not pass — the status walk names it".
- `security-review.md` § "What a refusal actually costs" says "`git log --grep='^CwF-Seal:'` and the status walk show it".
- But `status-aggregator-v2.1` hard-wires `code_review => undef`, and nothing under `CWF::StatusAggregator` calls `CWF::Seal`.

A retrospective agent that follows Step 6a will see no such line and report no unreviewed range. That is under-reporting, which is different from the over-reporting that was accepted when misalignment-7 was declined. Fix one side or the other: either the docs say only `git log` lists seals and that pass or fail has to be judged with `CWF::Seal::records`, or the walk reports it.
Grade: Correct, important

4. **User-facing text still names routes that this change removes**
`docs/conventions/design-alignment.md` requires an audit when something is removed. The rewritten docs say the one owner route is a waiver, and that `refuse-on-states`, the recorder and Re-review are gone. These places still name them:
- **`CWF::TaskState::owner_question`** (around lines 4002 and 4024) prints "the owner waives (cwf-seal waive) or re-review". `workflow-manager control` relays this text.
- **`CWF::Validate::Workflow::_agent_close_violation`** (around line 349) says "Put the round to the owner (waive or re-review) with cwf-record-code-review-disposition". d- lists this file under slice A.
- **`CWF-PROJECT-SPEC.md`** (line 109) still documents `closure.refuse-on-states` as a live strictness setting.

Grade: Correct, minor

5. **The round-file and round-limit docs do not match what the seal check now reads**
- **Round file fields.** The glossary's `round record` and `security-review.md` § "The `round` file" both say that a v2.2 round file holds "only" lens lines and `limit`. The actual file (for example this task's `…/94381391f0e1-1797334663/round`) also carries `task <n> phase <x>` and a `digest`. `_round_problem` now fails a seal whose round file does not verify against these, so the docs leave out the very fields a seal's pass depends on.
- **Round limit.** The glossary's `round limit` counts "since the chain's newest waiver seal". `_round_count` now counts only from the newest *passing* waiver.
- **"Sealed" still has two meanings.** The glossary's `body bound` still says the bytes "are sealed", next to the new `seal` entry.

Grade: Correct, minor

6. **`plan-review.md` mixes the v2.2 and v2.1 procedures**
- **The v2.2 intro.** It still says v2.2 has "one record, one block", but step 6 now says preserve writes no `## Review:` block.
- **The v2.1 procedure (deprecated).** This window rewrote parts of it to use v2.2-only routes:
  - "or the owner waives";
  - `--skipped` on preserve;
  - "an owner's waiver is a seal in git";
  - "put the waiver to the owner".

  But `Seal::task_context` refuses every v2.1 task ("seals review v2.2 tasks only: migrate it"), so a v2.1 reader is sent to routes that refuse.
- **Fix:** state once, at the top of the v2.1 body, that a v2.1 task must be migrated before it can close, rather than editing the v2.1 steps one by one.

Grade: Simple, minor

```cwf-review
state: findings
findings: 6
summary: docs say untracked files and the status walk behave in ways the code does not; seal's untracked-file rule drops symlinks the producer keeps reviewable; control, validate and the project spec still name re-review, the removed recorder and refuse-on-states; round-file docs omit the digest a seal now checks
```