<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 274
     Review anchor: 1443fb00d70156c02ee7104545e153e974d7a6d5   Run key: 1443fb00d701-1788863462
     Over cap: yes
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

## What I checked

I read the changeset at `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-274/security-review-changeset-implementation-exec.out` and the four source roots listed in `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-274/best-practice-context-implementation-exec.out`.

- **perl** (`/home/matt/analysis/perl-best-practices/best-practice-analysis/`) — enumerated all 21 files; read `error-handling.md`, `io.md`, `builtin-functions.md`, `control-structures.md`, `values-expressions.md`, `testing-debugging.md` in full. This is the load-bearing source: the changeset's substance is one new ~557-line Perl helper, edits to `CWF::Common`/`security-review-changeset`, and two `.t` files.
- **claude-code** (`best-practice-analysis/`, `explainers/`) — enumerated both; read `explainers/skill-smells.md` against the Step 8b additions to `cwf-implementation-exec/SKILL.md` and `cwf-testing-exec/SKILL.md`. Those additions come out well: the objective is stated rather than a bare command sequence, the gotchas/exit codes/cause vocabulary are delegated to `.cwf/docs/skills/security-review.md` § "Preserving the reports" rather than embedded (the fix for Undelegated Detail), and `--phase` is present in the command as shipped in both SKILLs, matching what the reference doc insists on. No finding there.
- **golang**, **postgres** — enumerated and spot-read (`golang .../error-handling.md`, `postgres .../indexing.md`) to confirm readability. Both readable; neither applicable, as the changeset contains no Go and no SQL.

The two changes flagged as new in this pass are where the findings land. I also checked the derived-prefix change against `CWF::Versioning::base_path_checked` in the working tree, and the `git add` status change against `CWF::Common::capture_git`'s documented return contract.

## Findings

**1. The `not-staged` cause is documented, in three places, as being caused by the very condition this changeset's own new test proves yields `stage-failed`.**

`review-report-preserve`'s header cause vocabulary — which is also its `--help` output, and which the helper declares CLOSED so "a caller matches a cause, never wording" — says:

```
#   not-staged          `git add` reported success but the path is not staged —
#                       a .gitignore rule is the ordinary cause
```

The block comment above the staging loop repeats it ("a path matched by a .gitignore rule is the ordinary way a preserved report silently fails to reach the commit"), and the added text in `.cwf/docs/skills/plan-review.md` says the closed staging gap "refuses `not-staged`". But `t/review-report-preserve.t`'s ignored-path subtest now asserts the opposite, and says why: "git ERRORS on an explicitly-named ignored path rather than silently no-opping". The new code comment knows this too — it lists the ignored path among the conditions that made `stage-failed` necessary. Only the cause descriptions were left behind.

This matters more than ordinary comment rot because the cause set is an API. `error-handling.md` § 177–178 (`/home/matt/analysis/perl-best-practices/best-practice-analysis/error-handling.md`) is explicit that documenting every error a component can emit "is what makes messages a stable API rather than incidental strings", and 177 requires the message be composed in the recipient's dialect. The recipient here is an operator deciding where to look, and the split was introduced precisely because "one token for two conditions sends an operator looking for a .gitignore rule when git never ran" — the stale text now does exactly that, from the other direction.

**2. `not-staged` appears to have lost its test, and `g-testing-exec.md` still claims it has one.**

The coverage block added to `g-testing-exec.md` asserts that `marker-unusable`, `task-mismatch`, `no-rev`, `task-unresolved`, `allocation-failed`, `source-unreadable`, `destination-exists`, `size-mismatch` "and `not-staged` each have one", with `source-missing` and `write-failed` annotated as the two exceptions. The subtest that used to carry `not-staged` (the `.gitignore` case, planned as TC-15) now ends `unlike($e, qr/not-staged/, 'and NOT not-staged, which means the opposite')`, and the new `.git`-chmod subtest covers `stage-failed`. I found no remaining assertion that produces `not-staged`, and it is not in the annotated-exception list either.

`testing-debugging.md` § 232 ("write test cases that fail" — assert the error paths, not just the happy path) is the standard the coverage block was written against, and the stated target was "every named refusal cause is reachable by a test". Either `not-staged` needs a test, or it needs the same one-line "why it is not reachable" annotation `source-missing` and `write-failed` got. What it should not keep is a coverage claim the suite no longer supports — and the branch is genuinely worth a moment's thought, because with `--` and explicit pathspecs it is not obvious what still reaches it now that git errors on the ignored-path case.

**3. `stage-failed` discards the only two things that would say *why* git failed.**

```perl
my (undef, $add_status) = capture_git({ stderr => 'discard' }, 'add', '--', @paths);
```

`CWF::Common::capture_git` returns `($stdout, $code, $detail)`, and its header states that `$detail` "exists so a caller can still say WHY: `$!` is a global that any intervening operation resets, so a bare -1 cannot reproduce the message a local fork copy used to print." This call drops `$detail` and also discards git's stderr, so the diagnostic an operator gets is:

```
[CWF] ERROR: review-report-preserve: stage-failed: <path>: `git add` exited 128 — it never ran to completion
```

For the condition the new comment names as recurring in this environment — index.lock contention — the actionable content is git's own line (`Unable to create '.../index.lock': File exists`) and it is thrown away. On a fork failure the code is `-1` and `$detail` held the `$!` that explains it; the message then reads "`git add` exited -1", which is neither an exit code nor a reason. That is the failure `error-handling.md` § 177 warns against (a developer-dialect message must carry the errno/context, not just the fact) and the reason § 178 treats documented messages as the interface. The whole point of splitting `stage-failed` out was to send the operator to the right place; keeping `$detail`, and letting git's stderr through on the failure path, is what tells them *what* to do once they get there.

**4. `.cwf/docs/skills/security-review.md` still describes the built-in exclusions as hardcoded.**

The added § Exclusions text says the built-in list "holds the two preserved-review prefixes, `implementation-guide/**/plan-reviews/**` and `implementation-guide/**/changeset-reviews/**`", and never mentions `directory-structure.base-path`. That is the pre-derivation description. The code comment in `security-review-changeset` argues at length that a literal would leave a project configuring that key with "NO built-in exclusion at all… and the failure would be silent" — but the shipped documentation for the control still tells exactly that project the prefix is `implementation-guide/**`. `t/security-review-changeset.t`'s TC-274b and the template both moved; this section did not. Same class as finding 1, same citation (`error-handling.md` § 178 — the documented behaviour is the stable part of the interface), and it is the one user-facing doc a project reads before deciding whether it needs its own `.review` entry.

**5. `unless … else` with a ~60-line `else` branch, where a guard clause fits.**

```perl
unless (sysopen(my $fh, $src, Fcntl::O_RDONLY() | Fcntl::O_NOFOLLOW())) {
    ... $refused++; next;
}
else {
    binmode($fh, ':raw');
    ... ~60 lines: fstat, read, compose, write, verify, push @written
}
```

`control-structures.md` § 66 is the one place in that chapter where the contested blanket ban narrows to something both authorities agree on: the milder community line is "**Avoid:** `unless`/`until` … with an `else`", and Schwartz's rule is stated as *only* "don't use `unless … else`". This is the changeset's single instance, and the `unless` branch already ends in `next`, so the `else` carries no logic — § 81 ("reject as many iterations as possible, as early as possible… flattens nesting, and the expensive work sits at the least-indented level") describes the shape it wants. Hoisting `my $fh` out of the condition converts it directly to a guard clause and de-indents the body. Worth noting the current form also relies on the lexical declared in the `unless` condition remaining in scope through the `else` — correct, but a subtlety the guard-clause form removes.

The other `unless` uses across the helper (`unless (defined … && …)`, `unless ($f eq 'changeset' || $f eq 'plan')`) sit on the same section's "avoid with `&&`/`||`" line, but they are simple two-term guards and they match the established idiom throughout `.cwf/lib` and `.cwf/scripts`, so I am not raising them — consistency is worth more than the marginal readability here.

**6. Minor: a magic `stat` index, and a doubled config diagnostic.**

- `my @st = stat $fh; … my $want = $st[7];` — `values-expressions.md` § 37's durable half is "name your magic values". The comment explains *why* the length comes from fstat on the descriptor but not what `7` is. `-s $fh` on the open handle is the self-documenting form of the same fstat and preserves the stated rationale exactly; if you prefer to keep `stat`, a named constant for the index carries the intent.
- `_builtin_review_excludes` calls `CWF::Versioning::base_path_checked` at file scope and `doc_pathspec()` calls it again later, each supplying its own consequence clause. On a *rejected* base-path the same run now emits two different stderr lines about one config value. Both consequences are true, so this is defensible; flagging it only so it is a decision rather than a surprise.

None of the above is blocking. Findings 1, 2 and 4 are the ones I would act on: all three are places where a document or a coverage claim now asserts something the changeset's own code or tests contradict, and all three were introduced by the two changes this second pass exists to review.

```cwf-review
state: findings
summary: three docs still name a .gitignore rule as the cause of `not-staged` while the new test proves that case now yields `stage-failed`, and the shipped exclusions doc still describes the derived task-tree prefix as hardcoded
```