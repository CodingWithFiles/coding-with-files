<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 302.6
     Review anchor: 7c35afe3908dd44c1cb152a3c2cf4f556fff44f0   Run key: 7c35afe3908d-1791906946
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Best-practice review of the implementation-exec changeset for Task 302.6 (round-5 fixes in `CWF::Common`, `CWF::PhaseSetHistory`, `CWF::TaskState`, `migrate-v2.1-to-v2.2` and two test files). I found three minor issues, all advisory.

**Inputs.**
- I read the changeset, the source list, and `.cwf/docs/skills/cwf-agent-shared-rules.md`.
- The caller did not supply `{prior_round_lens_review}`. Without it I could not check this round against the last round's best-practice report. The review covers the changeset as it stands.

**Sources consulted.**
- **Perl:** every source that applies was read in full. That is all of them except the three object-oriented files and the later part of `command-line.md`. The OO files have nothing to apply to, because the diff contains no OO code.
- **Claude Code:** I read `coding-best-practices.md`. The rest of that set and the explainers were enumerated but not read, because the diff touches no agents, skills, hooks or settings.
- **Go and Postgres:** both directories were enumerated and a sample file from each was readable. Neither applies, because the diff contains no Go and no SQL.

**What I checked and what holds up.**
- **Failure returns** (`subroutines.md` #124): `status_record_fields` returns an empty list on failure. Both callers rely on that with `my (...) = f() or return`, which works correctly in list context.
- **Captures** (`regular-expressions.md` #149, #161, #162): `$1` and `$2` are read only after a successful match. Patterns are anchored with `\A` and `\z`. Positional captures are acceptable for a small fixed pattern.
- **Extracting shared code** (`modules.md` #220): moving the record parser into `CWF::Common` at its second use fits #220's exception for correctness-critical code.
- **Error signalling** (`error-handling.md` #171/#175): `index_flagged_paths` returns `(undef, $why)` and `_records_changed` returns `{ error => ... }`, rather than throwing. This extends the module's existing `status_records` convention, and Schwartz's dissent under #175 covers it. I am not raising it as a new divergence.
- **Control flow** (`control-structures.md` #64–#66): postfix `for`, `next … if` and a single-condition `unless` block all fall within the milder rules.
- **Tests** (`testing-debugging.md` #232/#234): the skip-worktree test in `t/migrate-v21-to-v22.t` first dirties a file and then hides it from `git status`. It would fail without the fix, which is the right shape of test.

**Findings**

1. **The POD "re-wrap" left an overlong line.** In `.cwf/lib/CWF/TaskState.pm` at line 3456, the `round_open_refusal` POD line beginning `C<('count-failed', {cause =E<gt> …})> when the rounds cannot be counted. A round is…` is about 140 columns. The surrounding text wraps at about 80–100.
   - The f-file's round-5 dispositions record "POD re-wrapped (bp3)" as applied. The diff moved the overlong text onto a new line rather than wrapping it.
   - Sources: `code-layout.md` #9 (keep *a* line limit, whatever number the project picks) and `documentation.md` #98 (check your documentation's syntax and sanity).

2. **The `changed_paths` header comment names a hash the code no longer has.** In `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` at line 427 the comment says "Returns (\@dirty, \%forms): %forms maps each such path to HEAD's bytes".
   - The sub actually returns `\%head` (line 461), and `roll_back` receives it as `$head_of` (line 472).
   - `%forms` was the name of the old hash, which held every allowed form of a path. This diff deleted it and replaced it with a hash that holds only HEAD's bytes, so the comment now names something that does not exist. That is three names for one value, and one of them is stale.
   - Source: `documentation.md` #96 (a comment can lie; it drifts from the code it describes). The fix is to name the return `%head` in the comment, or rename the variable to match.

3. **Assume-unchanged is claimed but not tested.** The f-file's round-5 dispositions and the `index_flagged_paths` comment both say a file hidden by skip-worktree **or** assume-unchanged is caught. Both new tests (`t/migrate-v21-to-v22.t` and `t/phase-set-history.t`) set only `--skip-worktree`.
   - Assume-unchanged shows up as the lowercase `h` tag in `git ls-files -v`. It is handled only by the general `$tag ne 'H'` branch, and no test exercises it.
   - Source: `testing-debugging.md` #233 (test both the likely and the unlikely case). One extra `git update-index --assume-unchanged` case, in either test file, would cover it.

```cwf-review
state: findings
summary: a ~140-column POD line was left in the round-limit refusal docs after a claimed re-wrap; the migration's changed_paths comment names a removed %forms hash while returning HEAD bytes; assume-unchanged hiding is claimed but only skip-worktree is tested
```