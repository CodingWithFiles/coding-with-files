<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 304
     Window start: 19be589ad76b519c69c2d2bfca568263fdda2b50   Run key: 19be589ad76b-1794051594
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Rework class: 1, 3 new-code (round-1 fixes); 2 old-code (c- technology stack).

- misalignment-1: applied — `CWF::IO`'s `$why` tokens are written as-is; `is_content_fault` for the split; new codes only where the library has none.
- misalignment-2: applied — transcripts decoded as `CWF::ActiveHours` does; `$@` never read after a JSON decode.
- misalignment-3: applied — step range removed.

**Misalignment review: Task 304 implementation plan (fix round 2)**

What I checked:
- The plan file, the changeset and the alignment set. The set has 18 entries, 0 dropped and 1 defect: a truncated `applies-when` on `central-template-pool`, which does not bear on this plan.
- The alignment entries that apply here:
  - `docs/conventions/git-path-output.md`
  - `.cwf/docs/conventions/tmp-paths.md`
  - `docs/conventions/perl.md`, in spirit only, because the scripts are task-local
  - `.cwf/docs/conventions/shell-hygiene.md`
- `.cwf/docs/dead-code-audit.md` § Plan-time heuristics.
- The library behaviour the new text relies on, in `.cwf/lib/CWF/IO.pm`, `Common.pm` and `ActiveHours.pm`.

Predecessors:
- **Design-phase misalignment report:** all three findings were applied in `c-`, and this plan does not reopen them.
- **Round-1 implementation finding (scope check parsed `--stat` output):** applied. Step 7 now uses `git diff --name-only -z`, splits on NUL and checks the prefix.
- **Other new claims, all correct:**
  - `find_git_root` does return the main checkout from a worktree (`Common.pm:72-94`).
  - `read_text` and `each_line` do report failure by return value (`IO.pm:226-250`).
  - The `$FindBin::Bin` four-levels-up root matches the `use lib` path.

The plan is broadly aligned. Three small gaps remain.

**Findings**

1. **Read failures are re-mapped into a coarser, parallel vocabulary.**
   - Where: Code Changes, "Returned failure".
   - What is wrong: the plan keeps `invalid-utf8` and folds every other `$why` into `unreadable`. `CWF::IO` already defines a fixed reason vocabulary (`absent`, `symlink`, `not-regular`, `oversize`, `unreadable`, `invalid-utf8`; `IO.pm:121-134`). It also exports `is_content_fault` for the access-vs-content split, which is the split this mapping is trying to make by hand. Folding `symlink` or `not-regular` into `unreadable` loses a signal that matters in a read-only audit of committed files.
   - Fix: write the `$why` token from `CWF::IO` straight into the errors file as the reason code, and use `is_content_fault` where an access/content split is needed. Add only the codes the library does not have (`unparsed`, `library-croak`, `injection-like`).

2. **Transcript decoding departs from the existing transcript reader.**
   - Where: Code Changes, the `JSON::PP->new->utf8` sentence.
   - What is wrong: `CWF::ActiveHours` (`ActiveHours.pm:160-173`) already decodes each `each_line` line with `decode_text`, then `JSON::PP->new->decode`. That separates bad UTF-8 from bad JSON, which the plan's single `->utf8` decode cannot do. ActiveHours also deliberately never reads `$@` after a JSON decode, because JSON::PP quotes the input in it. The plan's success-flag form captures `$@` into `$err`. For transcript lines, that puts corpus text into a variable that sits next to the errors file, which conflicts with the plan's own "never by content" rule.
   - Fix: decode the way ActiveHours does. Map a `decode_text` failure to `invalid-utf8` and a JSON failure to `unparsed`. State that `$err` is never written for JSON decode failures, and say whether it is written for any other call.

3. **The scrub rule names steps that do not exist.**
   - Where: Workflow, "Every commit in Steps 1–8".
   - What is wrong: the steps were renumbered to 0–7 in this round, so "Steps 1–8" no longer matches the step list.
   - Fix: change it to "Steps 1–7", or "every commit in f-/g-".

```cwf-review
state: findings
summary: read failures are folded into a coarser home-made reason set instead of passing through the shared reader's reason codes and content-fault test; transcript JSON decoding departs from the existing transcript reader and captures decoder errors that quote corpus text; the scrub rule cites a step range that no longer exists
```