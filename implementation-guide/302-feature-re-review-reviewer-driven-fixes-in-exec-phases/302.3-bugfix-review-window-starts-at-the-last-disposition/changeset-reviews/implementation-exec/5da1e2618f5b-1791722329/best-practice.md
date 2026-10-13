<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 302.3
     Review anchor: 5da1e2618f5b8bf54001093d10a666fbd0fb5f45   Run key: 5da1e2618f5b-1791722329
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I read all five listed sources. Two of them do not apply to this changeset. The golang and postgres directories exist and could be read (I enumerated both and spot-read a file from each), but the diff contains no Go or SQL. That leaves the Perl sources (subroutines, control-structures, values-expressions, miscellanea, builtin-functions) and the Claude Code sources (best-practice-analysis/, explainers/skill-smells.md). The only skill-doc change is one sentence in `security-review.md` that states an existing rule more exactly, and it raises none of the skill smells.

**Consistent with the sources:**
- **List::Util:** `none`/`any` are used for boolean tests, `first` where the value is wanted, and `max` replaces a sort-then-take. The tip is now looked up once. This matches control-structures.md #73 and values-expressions.md #50.
- **Return values:** `wf_run_key` and the soft `count_production_lines` return an empty list on failure, as subroutines.md #124 asks. `count_production_lines` uses `wantarray` with an obvious scalar result (the line total), as #120 asks. The caller tests `defined $lines` rather than truth.
- **Behaviour kept across the refactor (miscellanea.md #255):**
  - The local `capture_git` returns `$out` only, so moving it into list context changes nothing.
  - The file count still counts binary rows.
  - `_wf_named_keys` reads raw octets, which is safe because run keys are ASCII.
  - `exec_run_key_get` and `plan_review_header_get` always return a defined `$found` for a file they can read, so `defined $found` correctly tells "unreadable" apart from "absent".
- **`$baseline_once`:** a module-level variable caches the result of a computation whose inputs (`$task_dir` and the git state) stay fixed for the whole run. That satisfies the purity condition in miscellanea.md #251. It also matches the existing `my $withheld;` in the same file, which uses no `feature 'state'`.
- **Tests:** the vacuous `latest_end` assertion is replaced by a test of the producer itself (TC-3.4), and D-B now covers both untracked shapes.

**Findings (advisory):**

1. `.cwf/scripts/command-helpers/security-review-changeset`, `round_records`: `defined $named_why && $named_why ne 'run-key-absent'` became `$named_why && $named_why ne 'run-key-absent'`. That swaps a definedness test for a truth test inside a refactor (sources: subroutines.md #117, miscellanea.md #255). It behaves the same today only because every reason token is a non-empty string.
   - The same condition is also written out twice on consecutive statements.
   - `$found` is bound and never used.
   - Fix: compute the predicate once with `defined`, e.g. `my $keyed = defined $named_why && $named_why ne 'run-key-absent';`, and bind only `$named`.
2. `.cwf/lib/CWF/Common.pm`, `preserved_rel`: `return exists $opt{key} ? undef : "$family-reviews" unless exists $opt{phase};` puts a value-selecting ternary behind a postfix `unless`. control-structures.md #64 and #66 keep postfix forms for simple bail-outs, and a reader has to decode both branches and the negated guard together. A block `unless (exists $opt{phase}) { ... }` with the two returns spelled out would read more plainly.

Both are about readability or keeping a refactor exact. Neither changes behaviour.

```cwf-review
state: findings
summary: one review-window helper now gates on truthiness where it tested definedness, repeats the guard, and binds an unused variable; a path builder hides a value choice behind postfix unless
```