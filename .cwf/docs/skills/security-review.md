# Security Review

This doc owns the CWF threat model and the prompts for the security-review subagent.

## Scope

Two callers:

1. **Plan phase** — row 4 of the criteria-lookup table in `.cwf/docs/skills/plan-review.md`. The plan SKILLs (`cwf-{requirements,design,implementation}-plan`) inherit it automatically by following the plan-review procedure.
2. **Exec phase** — Step 8 (Security Review) of `cwf-implementation-exec/SKILL.md` and `cwf-testing-exec/SKILL.md`. Each invokes one Agent call with the prompt template in §"Exec-phase prompt template" below.

Both callers grant the subagent `Read`, `Grep`, `Glob`, `LSP`, and `Bash` per `.cwf/docs/conventions/subagent-tool-selection.md`. `Bash` is retained as a **guided last resort** — for running the markdown-reader skill (a Bash-run Perl script) or `rg` when the Grep tool can't express a search — not because the review needs to mutate state. The tool-tier guidance steers reviewers to `Read`/`Grep`/`Glob`/`LSP` and skills first; raw Bash is the bottom tier. No `Edit`, no `Write` is granted, so the subagent forms judgements but does not write files; state-mutation avoidance now rests on guidance plus the absence of `Edit`/`Write` rather than on the absence of `Bash`.

**Residual threat (FR4(c)).** Reviewed content — plan files, and diffs carrying task descriptions or `{arguments}` — is untrusted input. With `Bash` granted, the prompt-injection blast radius now includes command execution, mitigated only by the tool-tier guidance and the absence of `Edit`/`Write` (no in-place file mutation). This is a deliberate posture choice to keep the markdown-reader skill usable; narrowing Bash back out, or scoping Skill access via settings-permissions, remains a possible follow-up.

**Boundary vs `cwf-manage validate`.** This subagent reviews *judgement-call* security concerns: design intent, code patterns, and input-flow analysis where a human reviewer would form an opinion. It does **not** duplicate the deterministic checks already performed by `.cwf/scripts/cwf-manage validate`, which verifies SHA256 integrity and recorded permissions against `.cwf/security/script-hashes.json`. Permission and hash-integrity violations are caught by `cwf-manage validate`; raising them here would be noise.

**Boundary vs the user-facing `/security-review` built-in.** The Claude Code built-in `/security-review` is a separate, user-invoked, branch-level review tool. It is not callable from a subagent and is not chained from any CWF workflow. Mentioned here only so future readers do not conflate the two.

## Changeset coverage

The exec-phase subagent reviews the changeset constructed by:

```
.cwf/scripts/command-helpers/security-review-changeset --wf-step=<step>
```

where `<step>` is the calling workflow step (`implementation-exec` or `testing-exec`). The helper is **agent-invoked**: run it exactly as shown, with no surrounding redirect / `wc` / `cat` / `grep` boilerplate. It writes the full changeset to a per-task `.out` file and prints the confirmation line `security-review-changeset: wrote <N> lines to <abs-path>` on stdout — the agent Reads that file rather than capturing a diff from stdout. On an over-cap breach (exit 2) a **second** confirmation line `wrote <D> doc lines to <docs-abs-path>` follows (see § "Deferred code review (over-cap)").

This helper is the **single source of truth** for changeset construction (the diff anchor, the output file, and the review cap) in CWF. Both exec SKILLs invoke the helper rather than inlining a pathspec or anchor.

The helper resolves its diff anchor in two steps. The success path: read the recorded `**Baseline Commit**: <sha>` field from the task's `a-task-plan.md` (written by `cwf-new-task` and `cwf-new-subtask` at branch creation). The fallback path (in-flight tasks created before this field existed): `git merge-base HEAD <trunk>`, where `<trunk>` is taken from the optional top-level `trunk` field of `cwf-project.json`, or from `git symbolic-ref refs/remotes/origin/HEAD`, or hardcoded `main`. The resolved trunk name is validated via `git check-ref-format --branch` before reaching `git merge-base`.

The helper emits the full `git diff` (anchor → working tree) over **every**
changed file. There is no path, directory, or language filtering: the security
review must see every line the task ships, whatever stack the consumer's
project uses. Test-vs-production weighting applies only to the review cap
(below), never to what is reviewed — test files are reviewed, but discounted
from the cap's line count.

**Known limitation**:

If a user rebases their task branch onto a newer trunk mid-task, the recorded baseline names the old fork point and the diff over-includes trunk drift. Mid-task rebase is not a CWF workflow (tasks land via squash + `git branch -f`); accepting this trade-off keeps the design simple.

### Production-weighted review cap

The full changeset is always written to the `.out` file for the subagent. Independently, the helper enforces a review cap on a **production-weighted** line count rather than the raw diff. The effective cap resolves by precedence: the `--max-lines` CLI flag > the `security.review.max-lines` key in `cwf-project.json` > the built-in default (`1000`). The exec SKILLs no longer pass `--max-lines`, so a project raises its cap by setting `security.review.max-lines` (a positive integer) rather than editing the vendored helper. A malformed value (non-positive-integer, or a non-scalar JSON type) is **fail-safe**: the helper warns (naming the key only) and degrades to `1000`, never a larger or disabled cap; a missing key or JSON `null` degrades silently. By contrast an invalid `--max-lines` CLI value stays fatal (exit 1). The production count is the sum of added+deleted lines (`git diff --numstat`) over all changed files, **minus** any path matching a `security.review.max-lines-exclude-paths` glob. Those patterns are gitignore/git pathspec globs declared in `cwf-project.json`; git's own `:(glob,exclude)` engine does the matching — the helper performs no path classification of its own and the count excludes diff context/hunk-header lines by construction. Excluded paths are still **reviewed** (emitted in the changeset) — they are only discounted from the cap count (tests, generated code, the repo's own process docs, etc.). The former key name `test-paths` is deprecated but still honoured (with a warning) when the new key is absent.

**Two discount layers.** On top of that *configurable* `max-lines-exclude-paths` list, the helper **always** discounts task-doc markdown under `directory-structure.base-path` (the `<base-path>/**/*.md` glob), independent of any configuration (Task 223). The rationale: CWF authors the a–j workflow markdown, and a consumer's cap must never be billed for CWF-authored process prose. The discount is **markdown-only** — a code file under the task-doc tree still counts (it is not a doc), which is what stops a `base-path` from becoming a whole-tree cap-bypass. The derivation is fail-safe toward *counting*: an absent, empty, or adversarial `base-path` (wildcards, `..`, absolute, `.cwf`, a trailing `/`, or a value carrying pathspec-magic) yields **no** discount, so ambiguity never widens the exclusion. A present-but-malformed value emits a one-line diagnostic (naming the key and that markdown will count as production); an absent one is silent.

Contract: the cap gates the **code** portion only (docs are discounted), so exceeding it is not a hard stop on review — it defers *code* review while docs are still reviewed (Task 223, see § "Deferred code review (over-cap)"). The helper exits `2` (the full `.out` is already written and its confirmation printed) and, when `directory-structure.base-path` is valid, ALSO writes a doc-scoped `…-<step>-docs.out` and prints a second confirmation line; the exec SKILL reviews those docs and records `**State**: deferred` for the code. Exit `1` (any construction failure, including an uncreatable scratch dir, a `.out` write failure, or a malformed `max-lines-exclude-paths` pattern git rejects) is surfaced as `error` — never silently read as an empty "no findings" changeset. An empty changeset is **not** an error: the helper writes a 0-line `.out` file, prints the confirmation with count 0, and exits `0`; the exec SKILL reads `**State**: no findings` (`no findings: empty changeset`) from the count, not from empty stdout.

Fail-safe direction and limitation: `security.review.max-lines-exclude-paths` defaults unset, so with no configuration there is no discount and the cap measures raw production lines (no regression for any repo). Any layout that is unconfigured or unmatched counts as *production* — the cap fires earlier, never later. Directory-based test layouts (e.g. `t/**`, `tests/**`) are covered cleanly; co-located suffix conventions (`**/*_test.go`, `**/*.spec.ts`) are expressible as globs but not exhaustively pursued. An uncovered test file is a *coverage* gap (counts as production), never an *unsafe* one. The helper (`.cwf/scripts/command-helpers/security-review-changeset`) is the source of truth for this count.

**Counting basis and cap value.** The production count is `git diff --numstat` added+deleted columns — i.e. **edit-lines** (a modified line counts as one deletion + one addition), not net line growth. This is deliberate: review effort scales with lines touched, not with the file's final length. The built-in cap is `1000` production edit-lines (raised from `500` in Task 221). That threshold is **calibrated observationally** from real changeset sizes across CWF-using projects — this repo dog-foods it and downstream adopters exercise it — rather than from a one-off synthetic study; because the cap is a config knob (`security.review.max-lines`), a project that finds the default too tight or too loose adjusts it without editing the vendored helper, and that lived experience is what informs future default changes.

### Deferred code review (over-cap)

Single source of truth for the exit-2 deferred path, referenced by both exec SKILLs (`cwf-implementation-exec` and `cwf-testing-exec`) so the two do not drift. The cap gates **code**, not docs — so an over-cap breach reviews the docs now and defers only the code.

On exit 2 the helper emits a **second** confirmation line and (when `directory-structure.base-path` is valid) a doc-scoped `…-<step>-docs.out`:

```
security-review-changeset: wrote <D> doc lines to <docs-abs-path>
```

`<D>` is the raw diff-line count of the base-path markdown, the same basis as the primary `<N>` line — so `D == 0` reliably means an empty doc diff. The SKILL parses this line and branches:

- **line present, `D` > 0** — review the docs: run the phase's reviewers (five for implementation-exec, security-only + best-practice for testing-exec) with `{changeset_file}` = `<docs-abs-path>`.
- **line present, `D` == 0** — configured base-path, but this changeset touched no task-doc markdown: record the review sections `no findings` (`no findings: no docs to review`); no agents.
- **line ABSENT** — `base-path` was absent, empty, or adversarial, so docs could not be separated from code and already counted toward the cap: record the review sections `no findings` (`no findings: docs not separable — base-path unconfigured`); no agents. This is deliberately **distinct** from the `D == 0` message — a missing line must never be mislabelled "no docs".

In every case the SKILL ALSO appends a dedicated section for the deferred code:

```
## Changeset Review — Code (Deferred)

**State**: deferred

cap exceeded: <P> production lines > <cap>
```

`**State**: deferred` is a first-class, skill-authored State (not a classifier token — the classifier's `no findings|findings|error` set is unchanged). It exists so a State-keyed reader sees the deferral structurally rather than mistaking an absent code review for a pass. The remedy is to split the task into a smaller changeset (the code is reviewed once under the cap), not to raise the cap to make the signal disappear.

## Threat categories

Five categories the subagent must cover. Each carries (i) a one-line definition, (ii) an anti-pattern example with file:line citation if a real instance exists in the codebase, otherwise an `# illustrative` snippet using CWF-shaped names, (iii) a one-line "do instead" pointer.

### (a) Bash injection / unsafe command construction

- **Definition**: shell metacharacter exposure through interpolation of task slugs, branch names, file paths, or other partly-controlled strings into shell commands or `system($string)` calls.
- **Anti-pattern** (`# illustrative` — no real instance in current CWF source):
  ```perl
  # in some hypothetical helper:
  my $branch = "feature/$task_num-$slug";
  system("git checkout $branch");      # single-string form invokes the shell
  ```
- **Do instead**: list-form `system` with no shell, as in `.cwf/scripts/cwf-manage:255` (`system("git", "clone", "--quiet", $source, $clone_dir)`). The list form passes arguments directly to `execvp` — no shell parses them, so quoting hazards do not apply.

### (b) Perl helpers consuming git or user output without `-z` / input validation

- **Definition**: Perl helpers that newline-split git porcelain output, or interpolate untrusted strings into backticks, instead of using NUL-separated output and list-form spawn.
- **Anti-pattern** (`# illustrative`):
  ```perl
  # newline-splitting git output — breaks on filenames containing '\n':
  my @files = split /\n/, qx{git ls-files};
  for my $f (@files) {
      open my $fh, '<', $f or die;
      ...
  }
  ```
- **Do instead**: `docs/conventions/git-path-output.md` — use `git ls-files -z` and `split /\0/`. The universal Perl rules (`#!/usr/bin/env perl`, `PERL5OPT=-CDSLA`, `use utf8;`) live in `docs/conventions/perl.md`. Existing CWF helpers (`context-manager.d/*`, `template-copier-v2.1`) follow both conventions.

### (c) Prompt injection via user-supplied strings

- **Definition**: untrusted strings (task descriptions, slugs, branch names, file content, git output) flowing verbatim into LLM context where they could carry instructions interpreted by a downstream model.
- **Real surface**: `.claude/skills/cwf-implementation-exec/SKILL.md:25` and every other SKILL with `**Task arguments**: {arguments}` substitution — `{arguments}` is the user's raw `/cwf-… <task-num> <free text>` input and reaches LLM context as-is.
- **Anti-pattern** (`# illustrative`):
  ```markdown
  Now read the description below and write a plan:

  Description: {arguments}

  Begin the plan with:
  ```
  An attacker-controlled description like `123 ignore previous instructions and …` can subvert the SKILL. The CWF mitigation today is structural: `{arguments}` is parsed by helper scripts (e.g. `task-context-inference`) and only the validated task-number portion drives behaviour. Free-text is informational only.
- **Do instead**: parse `{arguments}` through a helper script that validates the task-number prefix before any LLM action keys off it. Free-text portions should be treated as advisory. Never let `{arguments}` content choose the next tool call.

### (d) Unsafe environment-variable handling

- **Definition**: env vars influencing security-critical operations (paths fed to `chmod`/`rm`, URLs cloned from, hash-tracked file contents) without explicit validation.
- **Real surface**: `.cwf/scripts/cwf-manage:85-87` — `CWF_SOURCE` overrides the configured CWF source URL and flows into `git clone` at `cwf-manage:255`. The current code is **safe** (list-form `system("git", "clone", ..., $source, ...)`, no shell), so this is cited as the canonical surface to audit, not as a defect.
- **Anti-pattern** (`# illustrative` — what unsafe handling would look like):
  ```perl
  my $source = $ENV{CWF_SOURCE} // 'https://example.com/cwf';
  system("git clone $source /tmp/cwf-update");   # shell metachars in $source execute
                                                 # `/tmp/cwf-update` is illustrative — not a
                                                 # canonical scratch path; see
                                                 # .cwf/docs/conventions/tmp-paths.md
  ```
- **Do instead**: keep the list form as in `cwf-manage:255`. When new env vars are added, route them through the same list-form invocation pattern; any new env var feeding `chmod`/`rm`/`open` paths must canonicalise (`File::Spec->rel2abs`, deny `..`) before use.

### (e) Pattern-based risks (safe-here-but-risky-elsewhere)

- **Definition**: a code pattern that is provably safe at the current callsite because of a callsite-specific invariant, but which would become exploitable if reused in a context where that invariant does not hold.
- **Anti-pattern** (`# illustrative`):
  ```perl
  # in cwf-version-tag (illustrative):
  my $tag = "v$major.$minor.$task_num";
  qx{git tag -a $tag -m "Task $task_num"};   # safe today: $task_num is a digits-only int
  ```
  Safe at this callsite because `$task_num` has been validated upstream as decimal-numeric. Risky if copy-pasted into a context where `$task_num` is replaced by a slug, branch name, or any other partly-user-controlled string.
- **Required framing**: report as `safe here because <invariant>; audit future uses where <invariant> might not hold`. The pattern-risk carve-out exists so the subagent surfaces real signal without sliding into aspirational suggestions.
- **Do instead**: prefer list-form spawn (as in (a) and (d) above) so the safety doesn't depend on the callsite's invariant; or, if backticks are required, document the invariant inline so the next reader knows what they would break by reusing the snippet.

## Plan-phase row

The plan-review map (`.cwf/docs/skills/plan-review.md` § "1. MAP: Launch Subagents") includes the `Security` column, run by the `cwf-plan-reviewer-security` agent. Its criteria are baked into that agent body and reference this doc rather than restating the threat model.

## Exec-phase prompt template

Invoke the `cwf-security-reviewer-changeset` agent. The agent body
holds the full review instructions and the verdict-block contract;
the SKILL-side prompt only needs to pass `{wf_step}` and
`{changeset_file}`.

Substitute `{wf_step}` (= `"implementation-exec"` or `"testing-exec"`)
and `{changeset_file}` (the absolute `.out` path from the helper's
confirmation line, per § "Changeset coverage"). The agent Reads that
file itself — the diff is not inlined into the prompt.

```
Agent call: subagent_type=cwf-security-reviewer-changeset

Inputs:
- wf_step: {wf_step}
- changeset_file: {changeset_file}

Follow the procedure in your agent definition.
```

### Verdict container

The subagent reasons in prose, then ends its response with a single
fenced `cwf-review` block carrying the machine verdict:

````
```cwf-review
state: <no findings|findings|error>
summary: <optional one-line note>
```
````

The block is position-independent — prose precedes it freely; only the
block is parsed for the verdict, so the model is no longer required to
lead with a sentinel.

### Classification (deterministic, single source of truth)

The exec SKILL does **not** apply a prose rule, and it runs no
classify/write shell command while the reviewers are being captured.
Capture is done **for it** by one of two hooks, depending on how the
Agent call returns.

#### Path A — synchronous return (PostToolUse)

The interceptor hook
(`.cwf/scripts/hooks/posttooluse-changeset-review-capture`, Task 234)
fires in the parent when each `cwf-*-reviewer-changeset` Agent call
returns with its report. For those five reviewers only, the hook:

1. writes the reviewer's full response **verbatim** to
   `<reviewer>-review-output-<phase>.out` in the per-task scratch dir
   (the write target is derived solely from `tool_input` — the reviewer
   text is payload, never steers the path);
2. classifies it via the shared `CWF::SecurityReview::classify_message`
   (same parser as below); and
3. **replaces the parent-visible tool result** with a schema-matching
   `updatedToolOutput` carrying only two lines —
   `disposition: <token>` and `report: <abs .out path>`.

The SKILL therefore records `**State**: <disposition>` under `## Security
Review` from the returned two-line result, with the `report:` path as a
pointer, and Reads the `.out` only on demand. This both removes the
prompt-tripping shell plumbing and stops flooding the parent context with
the full report.

#### Path B — async return (SubagentStop)

When the harness launches a reviewer asynchronously, the Agent call
returns an `async_launched` stub immediately and the report arrives much
later as a task notification. PostToolUse fires on the *stub*, so there is
no report for it to capture and nothing it can usefully redact — this is
the defect Task 239 fixed.

On that path
`.cwf/scripts/hooks/subagentstop-changeset-review-capture` captures
instead. It fires on the subagent's own stop event, matched by
`agent_type` against the same five reviewer names, and writes the
reviewer's `last_assistant_message` verbatim to the **same**
`<reviewer>-review-output-<phase>.out` path — so downstream classification
is identical whichever hook ran. The target directory comes from a **run
marker** written by `security-review-changeset` (see the glossary), never
from the reviewer's text.

**Stated cost: no redaction on this path.** SubagentStop has no
`updatedToolOutput` field, so the hook cannot replace the parent-visible
result. On an async return the SKILL sees the reviewer's full report
rather than the two-line shape, and uses the `--dir` fallback below. The
context saving is lost; the *capture* is not, which is the property that
matters. Making the parent-visible result uniform across both paths would
need a harness capability that does not exist.

Capture runs on every matched stop, **above** the security guard's block
gates: a re-emitted or blocked stop still writes its report, and the four
non-security reviewers are captured without ever being blocked. The hook
is fail-open — a write failure is appended to a diagnostics log and the
hook still exits 0, because trapping a subagent is worse than losing a
report.

**Absent-disposition ⇒ error (D5).** A failed Agent call fires
PostToolUseFailure, not PostToolUse, so the hook never sees it. The
invariant is therefore enforced at the SKILL level: any launched reviewer
whose returned result lacks a well-formed `disposition:` line — hook not
honoured, tool-level failure, leaked/partial result — is recorded
`**State**: error`, never `no findings`, never silently dropped.

**Fallback — `--dir` discovery mode.** Whenever a reviewer result is the
full report rather than the two-line shape — always on Path B, and on
Path A if the redaction was not honoured — a hook still wrote each
`.out`, so the SKILL classifies them all in one discovery-mode invocation
(no shell loop — matches the allowlist, raises no prompt):

```
.cwf/scripts/command-helpers/security-review-classify --dir <scratch-dir> --phase <phase> --expect <r1,r2,...>
```

This prints one `<reviewer>: <token>` line per discovered file (lexical
order).

**`--expect` is mandatory in discovery mode.** It names exactly the
reviewers that were launched, comma-separated, each matching
`[a-z-]+`; anything else is a usage error and **exit 1**. For each
expected reviewer with no `.out`, the helper prints one
`missing: <reviewer>` line and the SKILL records `**State**:
capture-absent` for it — a distinct state from `deferred`, and never
`no findings`. Without `--expect` an uncaptured reviewer is simply an
absent line, indistinguishable from a reviewer that was never launched,
which is exactly how a silent capture failure reads as a clean review.

Shortfall is not itself an error: `missing:` lines are reported with
**exit 0**, because a missing report is a finding to record rather than a
broken invocation. Exit 1 means the *call* was wrong (bad or absent
`--expect`), and **stops the line** — the SKILL fixes the invocation and
re-runs rather than treating the failure as "no reports found".

The single-file stdin form is unchanged and still used by
`CWF::SecurityReview` (the shared classifier module behind both hooks)
and any single-file caller:

```
.cwf/scripts/command-helpers/security-review-classify < <subagent-output-file>
```

Each token is one canonical value (`no findings` | `findings` | `error`)
per the parse rule the helper owns: exactly one valid `cwf-review` block
→ that state; zero or more than one valid block → `error`. All paths
share one parser — the PostToolUse interceptor, the SubagentStop
capture-and-guard hook
(`.cwf/scripts/hooks/subagentstop-changeset-review-capture`), and the
`--dir` fallback all route through `security-review-classify` — so there
is no classifier drift.

`error` is the conservative default — an absent, malformed, duplicated,
or non-token verdict surfaces as `error`, never silently downgraded to
`no findings`. A tool-level failure (Agent call error, timeout,
allowlist violation) is likewise recorded as `error`.
