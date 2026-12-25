<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 343
     Window start: b0ec995c97e6e48155e68fd1b8a4cfb57c7e2df4   Run key: b0ec995c97e6-1798209292
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; real: `at_head` returns undef for any failed read, and the tree would then be skipped with a success exit. A new requirement makes an unreadable object a refusal with a cause and a failure status. Corner case: it exists only in a partial clone, and refusing at the one place that reads objects keeps it to one check (Correct)
- robustness-2: applied — important; FR4 becomes one list of every refused and accepted case, untracked and ignored files and a changed symlink included, each with a test (Correct)
- step-back: yes — FR4 described the change as exceptions to an unstated whole, so each round found another case left out; it now states the whole rule as one table. Reversal: none; reversal: none

I read the plan, its changeset, last round's robustness report, the migration script, its shared git helpers in `./.cwf/lib/CWF/Common.pm`, and the assertions in `./t/migrate-v21-to-v22.t`. I did not open the supplied history of `phases.md`: the plan cites that file only for status values, and no finding turns on it. I ran no git experiments; the findings rest on reading the code.

All four of last round's findings are resolved in the current text:
- AC1 derives a route list, including the partial-clone fetch.
- AC2 names the run that reaches the old status call.
- A target program is defined by where its command comes from.
- AC5 gives an expected result per case.

FR2, FR3 and the constraints are sound for this lens. Two gaps remain, both in what happens once the fix replaces or restricts today's git calls.

## Findings

1. **No outcome is stated for a missing object once its fetch is closed, and today's code would read it as "absent at HEAD"**
   - Where: AC1 (the partial-clone route) and FR4.
   - What is wrong: AC1 requires the fetch of a missing object to be closed or passed to FR2, and AC2 checks only that no marker starts. Neither says what the migration then does with the object it cannot read.
     - `at_head` (line 345) returns undef for any `cat-file` failure, with stderr discarded. Its callers treat undef as "HEAD has none". Only `record_state` tells a failed read from an absent file (line 574).
     - `tree_version` (line 444) passes that undef to `template_version_of_text`, which reads it as empty text, so a phase file looks header-less. The tree can then be classed as something other than v2.1 and skipped with "not v2.1", and that path sets no failure status.
     - `plan_task` reports the same undef as "not valid UTF-8", which is the wrong cause.
     - In a partial clone that works today, the fix could therefore turn a successful migration into a silent skip or a misleading message, and every criterion would still pass.
   - What to do: require that an object the migration cannot read from the local repository makes it refuse the tree, exit non-zero, and say that the object is missing and how to get it (for example, fetch it first in a repository the operator trusts). Add this case to AC5, or to AC2's partial-clone target.
   Grade: Correct, important

2. **FR4 and AC5 do not cover untracked files, so a fix that stops detecting them would pass**
   - Where: FR4 ("every other tracked file in the tree") and AC5.
   - What is wrong: today an untracked, non-ignored file in the tree refuses `--write`, because the status call runs with `--untracked-files=all` and `changed_paths` counts each `??` record as dirty.
     - FR4 describes the new comparison only for tracked files. It implies that untracked files are unchanged, by listing just two changes of behaviour, but does not say so.
     - No existing test asserts the refusal. The dirty-tree tests use edited tracked files and a staged rename. The one untracked file in the suite (`plan-reviews/design/notes`, line 446) is in a stopped-elsewhere run, which refuses anyway.
     - Replacing the status call with a byte comparison of HEAD's paths is an obvious fix, and it would drop this refusal unnoticed. The same listing also supplies the "remove these untracked files it created" remedy.
   - What to do: say in FR4 that an untracked, non-ignored file is still refused by name and that an ignored one still is not. Add one AC5 case for each. Also add a tracked symlink whose target has changed: the existing test covers only an unchanged link, and the current byte-comparison helper does not compare link targets.
   Grade: Correct, important

```cwf-review
state: findings
findings: 2
summary: closing a partial clone's on-demand fetch leaves missing objects read as absent, so a tree could be silently skipped with a success exit; and no requirement or test keeps today's refusal of untracked files if the status call is replaced
```