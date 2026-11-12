<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 305
     Window start: 70501dc9f9f4f74857220b137b46897ca31bf470   Run key: 70501dc9f9f4-1794415647
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- best-practice-1: applied — limit_owner_text is the one lookup; every reader calls it.
- best-practice-2: applied — a failed count is condition uncountable, and its explanation does not claim the limit.
- best-practice-3: applied — the lens-detail captures are bound at the match; the unused mode capture is gone.
- best-practice-4: applied — _at_limit croaks when the family is not the letter's.

Lens: best-practice. Wf step: implementation-exec. Prior round: none, this is the first.

**Sources.** I read every listed directory:
- **Perl:** all 21 files. The three OO files (objects, class-hierarchies, object-systems) don't apply because the change adds no classes.
- **claude-code:** best-practice-analysis plus explainers. I read the skill-smells, workflow-patterns-design, prompt-engineering-implementation and coding-best-practices files in full, and grepped the rest for `settings.local.json`.
- **requirements:** enumerated and read the headings. They are about authoring requirements, so they don't bear on an f- code changeset.
- **golang and postgres:** enumerated, readable, and they don't apply. The changeset contains no Go and no SQL.

**What I checked and found consistent with the sources:**
- `use strict/warnings/utf8` in both new tests; core modules only.
- `/a` on the new ASCII grammars; `\A`/`\z` anchoring; named captures in the resolutions grammar.
- `Getopt::Long` with `no_ignore_case`/`no_auto_abbrev`; `@EXPORT_OK` only.
- `if (my $e = $@)` capture at the new preserve and probe catch sites; failure-path tests for every refusal.
- `return undef` is TaskState house style (40 uses), and the static-analysis source records `ProhibitExplicitReturnUndef` as a routinely vetoed policy, so I raise nothing on it.
- The `settings.local.json` handling (gitignored, digested, fail-safe) matches configuration-requirements and configuration-design.
- The five skills' copied "At the round limit" paragraph follows the existing per-skill Step 8a pattern and links the glossary for the rule. It has anti-rationalisation wording ("never argue one down to minor") and an owner route. I raise no skill-smell finding.

## Findings

1. **The owner-condition text is a package variable, looked up at four sites with two different fallbacks.** `our %LIMIT_OWNER_TEXT` in `.cwf/lib/CWF/TaskState.pm` is read directly by:
   - `owner_question` and `closure_refusal_explain`, falling back to `'unknown condition'`;
   - `CWF::Validate::Workflow::_agent_close_violation` and `status-aggregator-v2.1`'s `limit_code_review_text`, falling back to the raw condition key.

   This diverges from perl `modules.md` 225 (never make variables part of a module's interface) and `variables.md` 51–52, and the four copies of one lookup fail `modules.md` 220 (Rule of Three). An exported `limit_owner_text($condition)` gives one fallback and one place to change. Precedent exists (`@CWF::TaskState::GIT_LOCATION_VARS`), but none of it is a user-facing message table.

2. **`limit_decision` turns every failure into "a review record cannot be read", including failures that happen before the limit is established.** The `eval` in `limit_decision` also wraps `at_limit`. So if the rounds cannot be counted or the round limit cannot be read, `closure_refusal` returns `limit-needs-owner`, which explains it as "the phase is at its review round limit, and a review record cannot be read (…)". That holds for a phase that may be nowhere near its limit. A code defect gets the same label too. This is the same mislabelling the d- best-practice finding fixed at preserve time with `is_manifest_failure`.

   The source is perl `error-handling.md` 182: always rethrow failures you don't recognise rather than folding them into one class. Failing safe to the owner is fine; the problem is the claim. Suggestions:
   - Answer `not-at-limit` (or a distinct condition) when `at_limit` itself dies, so the existing below-limit refusals keep their own causes (FR1).
   - Give non-record deaths their own label.

   Worth confirming against TC-1 with a below-limit fixture whose migrated-rounds record is unreadable. I have not run one.

3. **`_round_parse` reads positional captures late, across an intervening `split`.** After `$state =~ $LENS_DETAIL_RE`, `$1` to `$4` are read inside one hash constructor, and `split /,/, $2` runs before `$3`/`$4` are read. This diverges from perl `regular-expressions.md` 161–162 and `variables.md` 57 (bind captures at once, or name them). The same diff uses named captures for `$SECURITY_LINE_RE` and `$RESOLUTION_LINE_RE`. `my ($count, $sec, $blen, $bsha) = $state =~ $LENS_DETAIL_RE` removes the dependence on evaluation order. A related small point: `_manifest_at` captures `$mode` and never uses it (`regular-expressions.md` 160).

4. **The new decision functions take four or five positional arguments, two of them adjacent strings.** `at_limit`, `limit_decision`, `_limit_decision` and `_round_count` all take `($task_dir, $family, $letter, $file_path, …)`. Swapping `$family` and `$letter` would not be caught. Perl `subroutines.md` 116 says to use named arguments past three. The neighbouring readers this code calls (`phase_round_records`, `round_record_read`, `resolutions_read`) already take `family =>`/`letter =>`. `third_round_refusal` is a positional precedent, so this is minor. `$family` can also be derived from `round_family($letter, $task_dir)`.

Minor, not counted: `cwf-record-finding-resolution` checks the flag vocabulary with its own `qw(applied backlog raised dropped)`, while `TaskState` holds a private `%RESOLUTION`. Adding `dropped` meant editing four places (perl `values-expressions.md` 50).

Files reviewed:
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Security.pm
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Workflow.pm
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/status-aggregator-v2.1
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/cwf-record-finding-resolution

Sources cited:
- /home/matt/analysis/perl-best-practices/best-practice-analysis/{modules,variables,error-handling,regular-expressions,subroutines,values-expressions}.md

```cwf-review
state: findings
findings: 4
summary: a failure to count rounds below the limit is reported as being at the round limit with an unreadable record; the owner-condition text is a shared package variable looked up four times with two fallbacks; captures are read late across a split; the new decision functions take ambiguous positional arguments
```