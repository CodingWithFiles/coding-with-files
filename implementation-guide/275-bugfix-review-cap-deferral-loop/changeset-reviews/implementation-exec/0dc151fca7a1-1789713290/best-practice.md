<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 275
     Review anchor: 0dc151fca7a16f22e7753d782209b82c1ec131df   Run key: 0dc151fca7a1-1789713290
     Over cap: yes
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

Read the shared rules, the changeset (`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-275/manual-round-implementation-exec.diff`, 4554 lines, 27 files), and the source list at `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-275/best-practice-context-implementation-exec.out`. All five listed sources were readable.

## What I reviewed against

**Applicable.** `perl-best-practices/best-practice-analysis/` (21 files; read `subroutines.md`, `error-handling.md`, `control-structures.md`, `values-expressions.md`, `documentation.md` in full) and `claude-code-best-practice/` (`best-practice-analysis/` 25 files, `explainers/` 2; read `explainers/skill-smells.md` and `best-practice-analysis/prompt-engineering-implementation.md`).

**Not applicable, and I am saying so rather than claiming a review.** `golang-best-practice/best-practice-analysis/` (46 files, all Go-language topics: concurrency, context, api-design…) and `postgres-best-practice/best-practice-analysis/` (7 files, all SQL/engine topics). The changeset contains zero `.go`, `.sql` or `.mod` files — verified by grep over the diff's `+++ b/` lines (0 matches). Nothing in either source binds Perl or Markdown.

**A precedence note that changed three of my draft findings.** The changeset window is `0dc151fca7a1..008d575c`, and the working tree has moved past it. Per the shared rules, the changeset is authoritative for *what changed*, but the file is authoritative for *what is correct now* — so I re-checked every candidate against the current files. Three draft findings were already resolved in the tree and are **withdrawn**, not reported: `section_bounds` now carries a proper `=head2` in `MarkdownParser.pm`; `$window = $t and last if …` (a PBP #48 low-precedence-boolean-in-an-assignment) is now `$window //= $t if …` at `TaskState.pm:1936`; and the comment block orphaned onto `_has_waived_code_review` is gone with the sub. I mention them only so the record shows the checks were made.

## Findings

**1. A seven-line statement with a trailing postfix `if`.** `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset:678-684` (added by the diff at its line 1842):

```perl
    $breach = {
        anchor     => $anchor,
        phase      => $phase_letter,
        production => $production,
        cap        => $opt{max_lines},
        files      => scalar @included,
    } if defined $phase_letter;
```

`perl-best-practices/best-practice-analysis/control-structures.md` #63 says use block `if` "when the guarded statement carries the meaning", so "the reader meets the condition before the action, matching execution order"; #64 reserves the postfix form for control-transfer statements (`next`, `last`, `return`, `die`, `croak`) where "the *action* … is trivial and the *condition* is the interesting part". Here it is inverted: the reader constructs a five-field record and only then, after the closing brace, learns it is conditional. #64's stated cost — "the guarded action is off-screen right" — is realised in the worst direction, off-screen *down*. The rule is marked **Durable** in that file's "What has aged" table. A block `if (defined $phase_letter) { … }` costs one line and puts the guard where the code already has a long comment explaining it.

**2. An internal source location leaks into an operator-facing usage message.** `.cwf/lib/CWF/TaskState.pm:2150-2164` (`_validate_reason`) croaks five messages, none ending in a newline, so `Carp` appends ` at <file> line <n>.` to each. `_validate_disposition_reason` (`TaskState.pm:2030-2037`) catches that string, strips only trailing whitespace (`$err =~ s/\s+\z//`) and re-throws it verbatim as `_refuse(usage => $err)`. The CLI then prints it: `warn "$PROG: $text\n"` and exits 1.

The result an operator or agent sees on a too-long `--reason` is a message carrying both the internal sub name and a Perl file and line number — for a failure whose own POD `DIAGNOSTICS` entry reads "Fix the invocation and retry." `error-handling.md` #177 requires messages "in the vocabulary of whoever reads them" and distinguishes an end-user message from a developer one; #178 makes the documented message set "a stable API rather than incidental strings". This is the one path in the new code that leaks a location — every other refusal is composed by `_refuse` with clean text — so it is an internal inconsistency as much as a guideline divergence. The design comment at `TaskState.pm:2140-2149` is explicit that `$who` is "FOR THE MESSAGE ONLY", which makes the appended location doubly unintended. Cheapest fixes: terminate the `croak` strings with `"\n"` (Carp then appends nothing), or have `_validate_disposition_reason` strip the ` at … line N.` suffix rather than only whitespace.

**3. (Advisory, and partly unverified) `L<>` targets that are file paths.** `.cwf/scripts/command-helpers/cwf-record-code-review-disposition:353` and `:447` use `L<The over-cap halt|.cwf/docs/skills/security-review.md#the-over-cap-halt>`. POD's `L<text|target>` resolves the right-hand side as a module/manpage name or a URL, not as a repo-relative file path with a fragment, so the rendered `--man` output links somewhere that does not exist. `documentation.md` #98 is the relevant guideline ("Broken POD markup silently mangles the rendered manual"; "Never skip syntax checking — it is free").

Two qualifications, both of which lower this. First, **I did not run a renderer or `podchecker` against the file**, so I am reporting the form, not an observed failure — flagging that rather than dressing it as verified. Second, it follows an established in-repo pattern: `cwf-mark-off-record-evidence:181` uses the identical construction and predates this task, so the new file is *consistent* with house style, and "integration beats perfection" cuts toward leaving it. What is worth the owner's attention is the interaction with the new test at `t/cwf-record-code-review-disposition.t:456-472`, which constructs `Pod::Checker->new(-warnings => 0)` and asserts `num_errors == 0`. Link-resolution problems are the warning class, not the error class, so the gate the task added is precisely blind to this. If the `L<>` form is deliberate, the gate is fine; if not, the gate will not find it.

## What I checked and found consistent

- **Skill authoring (`explainers/skill-smells.md`, 26-smell checklist).** The exit-2 rewrite in both exec SKILLs closes the paper's top-prevalence smells rather than adding them. Rationalization Loophole (94%, the corpus's most prevalent) is closed explicitly — "The bar may not be skipped, rationalised away, or discharged by self-assessment … There is no fifth route." Never Asks Human (77%) is closed by "STOP and put the four routes to the owner". Missing Decision Tree (69%) — the exit-code branch is one. Missing Utility Script (66%) — the deterministic write moved *into* `cwf-record-code-review-disposition` and the retrospective surfacing into `status-aggregator-v2.1`, with the reasoning stated at `status-aggregator-v2.1`'s new comment ("an instruction telling a model to go and read each phase file asserts nothing, because nothing fails when it does not happen"). Buried Gotchas (81%) — `security-review.md` gains an explicit `#### Gotchas` header. Undelegated Detail (46%) — the SKILL bodies stay short and delegate to `.cwf/docs/skills/security-review.md`. Net: the changeset moves against five of the paper's eleven most-prevalent smells and introduces none I could identify.
- **Error handling (`error-handling.md` #171/#179-#184).** The `CWF::TaskState::Refusal` class with a structured `kind` is #179 done properly — the CLI maps kind to exit code and the comment at the helper's head says why it must not match on message text (#180). `use overload '""'` keeps `"$@"` working for callers that do not inspect (the chapter's "a bare blessed ref … is how a structured exception becomes worse than the string it replaced"). Hand-rolling rather than `Exception::Class` (#183) is correct here — the project is core-modules-only. The `eval { …; 1 } or …` idiom is used throughout instead of `if ($@)`, and `call_library` documents the destructor-clobbering rationale, which is exactly the chapter's headline drift ("the most-dated part of the chapter").
- **Return conventions (`subroutines.md` #124).** `code_review_disposition_get` returns `undef` explicitly rather than a bare `return;`. That looks like a #124 violation but is correct here and I am not reporting it: its sole caller is `code_review => CWF::TaskState::code_review_disposition_get(...)` inside a hashref constructor (`status-aggregator-v2.1:2084`), which is list context — a bare `return;` would yield the empty list and silently shift every subsequent key/value pair. This is #124's "when not" case, and the explicit form is the safe one.
- **Modern Perl preamble.** The new helper carries `use strict; use warnings; use utf8;` and `=encoding utf8`; `MarkdownParser.pm` gains the `=encoding utf8` it was missing. Core modules only throughout (`Getopt::Long`, `Pod::Usage`, `File::Spec`, `File::Basename`, `Cwd`, `FindBin`).
- **Regex and data handling.** `$FENCE_OPEN_BACKTICK_RE` / `$FENCE_OPEN_TILDE_RE` named once and shared by `fence_map` and `fence_opener` removes a transcription that "fails OPEN"; `$WINDOW_RE` is `\A…\z`-anchored (never `\Z`) with `/a`, and the reader uses the writer's grammar rather than a laxer read-back.

```cwf-review
state: findings
summary: a five-field record assignment hangs off a trailing postfix `if`, and a croak-derived message carries a Perl file/line into the CLI's operator-facing usage error
```