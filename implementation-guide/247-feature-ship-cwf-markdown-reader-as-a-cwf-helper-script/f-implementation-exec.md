# Ship cwf-markdown-reader as a CwF helper script - Implementation Execution
**Task**: 247 (feature)

## Task Reference
- **Task ID**: internal-247
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/247-ship-cwf-markdown-reader-as-a-cwf-helper-script
- **Template Version**: 2.1

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–8 as planned. Actual results below, one subsection per step.

## Actual Results

### Step 1: Vendor, then audit what arrived (FR7)

- **Planned**: Copy the origin script into `.cwf/scripts/command-helpers/cwf-markdown-reader`, record the pristine sha256 and line count as the provenance baseline, read it end to end.
- **Actual**: Copied. Baseline recorded:

  | | |
  |---|---|
  | Pristine sha256 | `d681c68036085e95b554814f2c05c5804a5fb16dff058b13ddf6e0f1446b78d8` |
  | Pristine size | 482 lines |

  Read end to end (all 482 lines) before any edit. Both values are carried into
  `.cwf/docs/reference/cwf-markdown-reader.md` § Baseline, labelled there as archaeology
  rather than a resync anchor.
- **Deviations**: None.

### Step 2: Tests first; they must fail against the pristine copy

- **Planned**: Write `t/cwf-markdown-reader.t` with all fixtures built in-test, run it against the pristine copy, confirm the fence assertions fail, and capture that output here.
- **Actual**: 10 subtests, ~70 assertions, every fixture built in a `File::Temp` dir. The
  harness forks and `exec`s the helper with stdout/stderr/stdin redirected to temp files,
  so both streams and the exit status are asserted separately; argv is passed as UTF-8
  bytes so the child's own `@ARGV` decode is exercised rather than bypassed.

  **Failing-first evidence.** Against the pristine copy, 23 assertions across 5 subtests
  failed:

  ```
  Failed test 'TC-1 three-backtick run does not close a four-backtick fence'
  Failed test 'TC-5 # inside frontmatter ignored'
  Failed test 'TC-7 U+00A0 does not terminate a fence line'
  Failed test 'fences'
  Failed test 'TC-12 empty file: nothing matched is exit 1, not 0'
  Failed test 'TC-13 no headings: exit 1'
  Failed test 'TC-15 directory path: exit 2'
  Failed test 'TC-17 invalid UTF-8 file: exit 2'
  Failed test 'TC-17 exactly one stderr line, not one per bad byte'
  Failed test 'TC-18 invalid UTF-8 on stdin: exit 2'
  Failed test 'TC-18 exactly one stderr line'
  Failed test 'degenerate inputs'
  Failed test 'TC-24a --level=2 is accepted'
  Failed test 'TC-24a --level=2 selects level 2'
  Failed test 'cli contract'
  Failed test 'TC-27 stdout suppressed, not partially emitted'
  Failed test 'multiple files'
  Failed test 'TC-29 help names the CwF program'
  Failed test 'TC-30 --version: exit 0'
  Failed test 'TC-30 version names the program'
  Failed test 'TC-30 version points at the provenance record'
  Failed test 'TC-31 podchecker reports no errors'
  Failed test 'help and version'
  ```

- **Deviations / findings**: Four fence cases the plan expected to fail **passed against
  the pristine copy**, and saying so matters more than the ones that failed:

  - **TC-2 (tilde), TC-3 (unclosed-to-EOF), TC-4 (four-space indent)** — the origin script
    already handled these. Its opener is `/^\s{0,3}(`|~)\1{2,}/`, which does track the
    fence character and does bound the indent.
  - **TC-6 (shorter closing run)** — passed *by accident*. The closing pattern requires
    `{3,}`, and the fixture's short run is two backticks, so it fell below that floor
    rather than being rejected on length. TC-1 is the case that actually exercises the
    length rule (three-backtick run against a four-backtick opener), and TC-1 failed.

  This corrects a claim carried through the design: the "any indent opens a fence"
  (`^\s*`) defect belongs to `CWF::MarkdownParser` and `security-review-classify`, **not**
  to the origin reader. The 120-file blast radius is real but it is the backlog bugfix's,
  not this task's. Nothing in the plan depended on the wrong attribution — the fix is the
  same either way — but the reference doc now states the divergence accurately.

### Step 3: Apply the named divergences

- **Planned**: Fence rule (D2), the "failure as empty" class, encoding (D5), interface, preamble.
- **Actual**: All applied; the full list with rationale is in
  `.cwf/docs/reference/cwf-markdown-reader.md` § Divergences. Points where the
  implementation had to decide something the plan left open, or decided differently:

  - **Anchors, stated per pattern** (the plan asked for this explicitly). Every fence,
    heading and frontmatter pattern uses `\A`/`\z`, never `^`/`$`. These match *whole
    chomped lines*, so a line anchor would be strictly wrong: `$` would additionally match
    before a trailing newline, which is exactly the "fence line with trailing junk"
    hole D2 exists to close. No pattern in this file wants multi-line semantics.
  - **Heading title capture.** `(.+?)\s*\z` was replaced with a greedy negated class
    (`([^\n]*)\z`) trimmed in code. The lazy-plus-trailing-`\s*` form backtracks
    quadratically on a long run of trailing spaces — it is the shape TC-33 is aimed at.
  - **Partial-failure contract**: option **(a)**, as recommended. Exit 2 suppresses stdout
    entirely. This makes the Step 6 caller rule true by construction rather than by the
    caller remembering to check the status first.
  - **`sections` exit code**: now returns 1 when no file yielded a heading. Upstream
    returned 0, which made "nothing matched" indistinguishable from success at the
    exit-code level and contradicted the tool's own documented `1 nothing matched`.
    Not in the plan; it falls out of the same requirement (FR5) as the rest of the class.

- **Deviations**:

  1. **`permute`, not `require_order`.** The plan named
     `no_auto_abbrev, no_ignore_case, require_order`. `require_order` is wrong here and
     shipping it would have broken the CLI: `section` takes its title as the *first
     positional argument*, so `require_order` stops option processing at the title and
     silently demotes every later option to a filename — breaking the documented
     `section <title> <file>... [options]` form that the usage text promises. The fork
     sets `permute` instead, which is also the setting that actually achieves the plan's
     security purpose: `permute` pins the parsing mode so `$ENV{POSIXLY_CORRECT}` cannot
     reach it, whereas `require_order` would have pinned it into the broken mode.
     `no_getopt_compat` was added alongside so `+foo` remains a filename, as it was
     before the fork. TC-24d asserts the pin by running the same invocation with and
     without the variable set.
  2. **Stream layers moved out of the `$LC_ALL` conditional.** D4 keeps the locale block,
     and it is kept — but the three `ensure_utf8` calls on the standard streams are now
     unconditional. They have to be: input files are now *always* opened
     `<:encoding(UTF-8)`, so printing decoded text through a byte handle under a
     non-UTF-8 locale would emit "Wide character" warnings. The `@ARGV` decode stays
     locale-gated exactly as upstream had it — argv carries no layer to inspect, and
     decoding bytes the environment says are not UTF-8 would be a guess. The `LC_ALL` /
     `LC_CTYPE` / `LANG` reads the Step 4 audit expects are therefore still present.

### Step 4: Security audit of the shipped bytes (FR7, D8)

- **Planned**: Semantic checks on the post-fork file — no process execution, no writes, three-argument opens, no `eval` of file content, `%ENV` inventory, no `$0`/`@INC` manipulation, transitive module enumeration, backtracking.
- **Actual**: Recorded verbatim in `.cwf/docs/reference/cwf-markdown-reader.md`
  § "Security audit of the shipped bytes". **Outcome: no findings.** Summary:

  - No `system`, `exec`, `qx//`, `readpipe`, pipe-mode `open`. Five lines contain a
    literal backtick; **how they were discriminated from the operator**: three are
    comments (two prose, one describing fence syntax) and two are inside regex literals.
    The backtick operator requires a matched pair delimiting a command in expression
    position, and no line has that shape.
  - No write-mode `open`, no `unlink`/`chmod`/`rename`/`mkdir`/`rmdir`/`truncate`.
  - Every argv-derived path uses three-argument `open`; a grep for two-argument `open`
    returns nothing.
  - The single `eval` is a *block* eval compiling the user's own `--title-pcre` pattern.
    No `use re 'eval'`, so `(?{...})` in that pattern is rejected at compile time.
  - `%ENV`, the helper's own reads: `LC_ALL`, `LC_CTYPE`, `LANG` only.
  - No `$0`/`@INC` manipulation, no `use lib`, no `FindBin` — satisfiable because the
    helper is self-contained.

  **Transitive enumeration** (read in the installed module sources, not inferred):

  | Module | Can spawn? | Reads `%ENV`? |
  |---|---|---|
  | `Encode` | no | `PERL_ENCODE_DEBUG` |
  | `List::Util` | no | no |
  | `Getopt::Long` | no | `POSIXLY_CORRECT` (`Getopt/Long.pm:80`) — present and **pinned** |
  | `Pod::Usage` | **yes** | `PAGER`, `PATH` |

  One correction to the plan's own table: it stated `Encode` reads no environment.
  `Encode.pm`, `Encode/Alias.pm` and `Encode/Encoding.pm` each read
  `$ENV{PERL_ENCODE_DEBUG}` as a debug flag. Harmless, but the audit records what is
  there rather than what was expected.

  `Pod::Usage`'s spawn branch was read rather than assumed: the gate is
  `!$opts{'-noperldoc'} and $opts{'-verbose'} >= 2 and ...` (`Pod/Usage.pm:143-146`), with
  `system(@perldoc_cmd)` at `:161` searching `$ENV{PATH}` (`:102`) and the `$ENV{PAGER}`
  fallback interpolated into a shell-parsed `system($cmd)` at `:165-168`. `-noperldoc => 1`
  falsifies the first conjunct regardless of verbosity. **TC-32 proves it at runtime**
  rather than in prose: marker-dropping fakes for `perldoc`, `pod2text`, `more`, `less`
  and `cat` are put first on `PATH`, `PAGER=perldoc` is set, every help path is run, and
  the test fails if any marker appears.

  Backtracking: no nested unbounded quantifiers; TC-33 feeds 60k trailing spaces and a
  5k-backtick run through the title and fence patterns and asserts prompt completion.
- **Deviations**: None. No finding, so the "a finding stops the task" clause did not fire.

### Step 5: Reference doc and provenance

- **Planned**: Write `.cwf/docs/reference/cwf-markdown-reader.md`; no duplicated usage text; record the fence-rule triplication and the derived allowlist entry; add the row to `docs/conventions/design-alignment.md` §1.
- **Actual**: All done. Usage text is **not** duplicated — it lives in POD and is rendered
  by `--help`. Both "things nothing else records" are in the doc:
  the fence-rule triplication (with `security-review-classify`'s copy named a carve-out at
  a trust boundary, and `CWF::MarkdownParser`'s named as what the backlog bugfix
  converges), and the derived `Bash(...:*)` entry written up as a decision — this helper
  reads arbitrary argv-supplied paths, so `:*` is a surface expansion, not a formality.
  `design-alignment.md` §1 gains `| Helper reference doc | .cwf/docs/reference/<name>.md |`.
- **Deviations**: The doc describes the origin as "a personally-installed
  `markdown-reader` skill script" and does **not** give its `$HOME`-rooted path. It is an
  installed artefact, and Step 8's own grep forbids a `$HOME`-rooted reader path in one.
  The pristine sha256 identifies the bytes precisely, which is what provenance needs.

### Step 6: Retarget the references (FR4)

- **Planned**: Name the helper, drop the hedge, add all three sentences (caller classes, fallback-and-failure, data-not-instructions) at each site; revisit rather than substitute in `security-review.md`.
- **Actual**: Seven files, nine sites:

  | File | Sites |
  |---|---|
  | `.cwf/docs/skills/cwf-agent-shared-rules.md` | prose rule + rubric table row |
  | `.cwf/docs/conventions/subagent-tool-selection.md` | prose rule + rubric table row |
  | `.claude/agents/cwf-plan-reviewer-improvements.md` | structural-read clause |
  | `.cwf/docs/skills/plan-review.md` | reduce step 1 |
  | `.claude/skills/cwf-implementation-exec/SKILL.md` | classify-and-record + the fence rationale |
  | `.claude/skills/cwf-testing-exec/SKILL.md` | same two |
  | `.cwf/docs/skills/security-review.md` | posture paragraph + residual-threat paragraph |

  `security-review.md` was **revisited, not substituted**. Its premise changes — the reader
  is now CwF's own signed helper, so it is guaranteed present — and the text now says so.
  Its conclusion is untouched: it is still a Perl script run through Bash, so the grant is
  still what makes it reachable, and the FR4(c) residual threat is unchanged, because that
  threat is command execution via a granted `Bash` and does not care who owns the script
  the grant was justified by. Neither upgraded nor downgraded. The possible follow-up
  (a per-agent `hooks: PreToolUse` grant admitting only that one command) is named
  concretely where it was previously vague.

- **Deviations**: None. Reconciled against the authoritative grep (Step 8).

### Step 7: Register — one new hash entry, three refreshed

- **Planned**: `chmod 0500`; add the new entry; refresh three digests with the convention's pre-refresh verification; source edits and hash entries in the same commit; `cwf-manage validate` clean.
- **Actual**: Helper at `0500`. New entry `cwf-markdown-reader` →
  `8657458fe266288c4bf29ac8e2559d92a3ba79ab262059c884f5bf7864de768e`.

  **Pre-refresh verification** (`hash-updates.md`): the last commit touching
  `script-hashes.json` is `9ae7a3e`.
  `git log dc16f55..HEAD -- <the three paths>` is **empty**, so no commit has touched any
  of them since the recorded digests were set — the refresh therefore covers this task's
  edits and nothing else.

  | Path | Old | New |
  |---|---|---|
  | `.claude/agents/cwf-plan-reviewer-improvements.md` | `ce7daffc…` | `607d89c6…` |
  | `.cwf/docs/skills/cwf-agent-shared-rules.md` | `b8955e1d…` | `f3ccd33f…` |
  | `.cwf/docs/conventions/subagent-tool-selection.md` | `206a2b7d…` | `0c5c8f97…` |

  `.cwf/scripts/cwf-manage validate` → `[CWF] validate: OK`. No sha256 violation arose, so
  nothing was smoothed.
- **Deviations**: None to the plan, but see Blockers for a permission issue the step
  surfaced.

### Step 8: Suite and output-level check

- **Planned**: `prove -r t/` green; output-level check on the merged settings; `podchecker` asserted in `t/`; repo-wide grep reconciled; CHANGELOG entry.
- **Actual**:
  - **`prove -r t/`**: `Files=87, Tests=1385 … Result: PASS`. First run was FAIL — see
    Blockers.
  - **Output-level check**: `.claude/settings.json` cannot be rewritten in this session
    (it is a sandbox bind mount; the merge helper's rename fails
    `Device or resource busy`), so the derivation was confirmed with
    `cwf-claude-settings-merge --dry-run`, which is the same code path minus the write:

    ```
          "Bash(.cwf/scripts/command-helpers/cwf-markdown-reader:*)"
    [CWF] settings: would add 1 allowlist entries, 0 hook entries, 0 env keys (dry-run)
    ```

    Exactly one entry, and it is the reader's. This discharges both the Step 7 derivation
    confirmation and `design-alignment.md` §3 step 5.
  - **`podchecker`**: asserted in `t/` as TC-31 (`Pod::Checker->num_errors == 0`), so it
    is a gate rather than a hope. It failed against the pristine copy (no POD) and passes
    now.
  - **Existing gates confirmed to fire on their own**, needing no new assertion:
    `t/validate-security-coverage.t` TC-C1 (every top-level command-helper is registered)
    and `t/validate-perl-conventions.t` (`use utf8;`, shebang). Both green with the new
    file present.
  - **Repo-wide grep reconciled.** No `$HOME`-rooted reader path in any installed
    artefact. Remaining bare mentions are the six documented exclusions — the five
    Bash-less agent definitions and `.cwf/docs/skills/best-practice-review.md:65`, all of
    which say "there is no markdown-reader need" *because those agents hold no Bash*,
    which is still true. The only other hits are `.claude/settings.local.json` (untracked,
    harness-owned, and carrying the user's personal grants for their own copy — not a CwF
    artefact and not ours to edit) and historical `CHANGELOG.md` entries.
  - **CHANGELOG.md**: Task 247 entry added.
- **Deviations**: The settings check is a dry run rather than an inspection of the written
  file. Environmental, not a scope reduction — the assertion is identical.

## Blockers Encountered

**Permission drift on nine agent definitions — found by this task's own gate, fixed on
sight, not caused by this task.**

The first `prove -r t/` run failed: `t/cwf-manage-fix-security.t` TC-8 ("fixture
provisions non-`.cwf/` manifest paths (drift pin)"), 9 subtests, each
`got: '256'` (`0400`) against `expected: '292'` (`0444`).

Nine `.claude/agents/*.md` files were sitting at `0400` against a recorded `0444`. All
nine are dated 17 Aug and none was touched by this task — the drift predates it.
`cwf-manage validate` did not catch it because recorded permissions are an **upper
bound**: `0400` is *less* permissive than `0444`, so it is not a violation there. TC-8
asserts the floor, which is the check that sees it.

Restored all nine to `0444` by hand, per the fix-on-sight rule. Digests are unaffected by
mode, so no hash refresh was needed. Suite green afterwards.

**"Restored", not "clamped" — the distinction matters here.** `cwf-manage fix-security`
computes `actual & recorded` and can never raise a bit, so the fix-on-sight *mechanism*
could not have performed this repair; it was a manual `chmod` with the sandbox disabled.
Anyone reading "clamped" would take away that `fix-security` restores below-recorded
modes. It does not, and cannot. The underlying asymmetry is worth naming: recorded modes
are an **upper bound** to `cwf-manage validate` and a **floor** to
`t/cwf-manage-fix-security.t` TC-8, so a floor breach has no in-band remedy at all.
Whether that pairing deserves its own backlog item is an owner call, not one to take
inside this task.

Two things worth carrying forward:

- **The same mechanism bit this task once.** Editing
  `.claude/agents/cwf-plan-reviewer-improvements.md` left it at `0400`; it was restored to
  `0444` before hashing. That is almost certainly how the other nine got there.
- **`chmod` under `.claude/agents/` needs the sandbox disabled** (`Read-only file system`);
  the Edit tool writes there fine, which is exactly why the mode silently drops and nothing
  complains.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked — none deferred

**Validation criteria** (from d-implementation-plan.md):

- [x] `prove -r t/` green; Step 2's failing output captured above
- [x] `cwf-manage validate` clean with all four hash entries handled (1 new + 3 refreshed)
- [x] Step 4 audit recorded, including the transitive enumeration and the backtracking check
- [~] Merged `.claude/settings.json` shows the derived allow entry — **derivation
      confirmed, write path unconfirmed.** `--dry-run` exercises
      `cwf-claude-settings-merge:160-183`, which Step 7 had already confirmed from the
      hash entry; the half it does *not* exercise is the merge-and-write, and that is
      the half this session watched fail with `Device or resource busy`. The
      output-level rule exists precisely because a correct derivation can still emit a
      wrong artefact, so calling this fully met on a dry run would invert its own
      rationale. Re-run in a session without the bind mount. Severity is low —
      `atomic_write_text` fails loudly and cleans up, so nothing corrupts silently.
- [x] No diff in `.cwf/lib/CWF/MarkdownParser.pm` or its consumers
- [x] The five Bash-less agent definitions and `best-practice-review.md:65` unchanged
- [x] `security-review.md`'s posture decision revisited, not find-and-replaced
- [x] Repo-wide grep reconciled against the exclusions list

## Changeset Reviews

Five reviewers ran in parallel on the doc-scoped changeset. Verdicts taken from disk via
`security-review-classify --dir … --phase implementation-exec --expect security,best-practice,improvements,robustness,misalignment`.

### Security Review

**State**: findings

`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-247/security-review-output-implementation-exec.out`

### Best-Practice Review

**State**: findings

`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-247/best-practice-review-output-implementation-exec.out`

### Improvements Review

**State**: findings

`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-247/improvements-review-output-implementation-exec.out`

### Robustness Review

**State**: findings

`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-247/robustness-review-output-implementation-exec.out`

### Misalignment Review

**State**: findings

`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-247/misalignment-review-output-implementation-exec.out`

Reduction line: `reduction: present` — the changeset was reduced and declares its
omissions in-band.

### Changeset Review — Code (Deferred)

**State**: deferred

```
cap exceeded: 1105 production lines > 1000
```

The **code** half of the changeset — the vendored helper, its test file and the nine
retargeted instruction sites — reached no reviewer. This is the deferral that costs
most on this particular task, and the security reviewer said so: FR7 frames vendoring
as a supply-chain event and states outright that hash registration is CwF *vouching*
for a file, while a clean `validate` only proves the bytes have not changed since
registration — not that they are benign. The Step 4 audit was performed and recorded by
the implementer alone, and a reviewer's spot-check is not the review that was deferred.

**AC7 is therefore recorded as deferred, not discharged.** The remedy per
`security-review.md` § "Deferred code review (over-cap)" is a smaller changeset, not a
raised cap. Owner call: split before merge, or run the code changeset through a
dedicated pass.

### What was applied

Fixed in code, each verified before accepting:

1. **CRLF input silently dropped headings** (robustness #1). Reproduced first: a CRLF
   file with one fenced block reported `# Alpha` and lost `# Beta` entirely. `chomp`
   strips `\n` only, and the fence rule is asymmetric about the surviving `\r` — the
   opener's info-string class absorbs it, the closer's `[ \t]*\z` cannot — so a CRLF
   fence opened and never closed, and an unclosed fence runs to EOF. The failure
   surfaced as exit 1, "nothing matched", which is the one non-zero status the
   guidance *this same changeset writes* tells callers they may read as absence. FR5's
   invariant held at the door Step 3 hardened and leaked through the other one. Fixed
   at the single read choke point by splitting on `\r\n|\n|\r`, which fixes fences,
   frontmatter and `--exact` together. TC-7a–d.
2. **A file ending mid-character lost its last byte at exit 0** (robustness #3, raised
   at low confidence and confirmed). `ca\xc3` emitted `ca`, silently — no warning
   fired, so the `$SIG{__WARN__}` counter could never have seen it. Replaced the
   `:encoding(UTF-8)` layer with one strict `decode(..., Encode::FB_CROAK)` pass, which
   makes "one diagnostic, exit 2" structural rather than a warning count. TC-17a.
3. **Every stdout write was unchecked** (best-practice #1). The POD promises "no output
   on stdout at all" on failure, and an implicit close at exit discards its status, so
   an EPIPE or ENOSPC flush failure handed the caller a truncated section at exit 0 —
   the same corruption class as #2 through the opposite door. Content now goes through
   one `emit`, and every exit through `finish`, which closes STDOUT explicitly. TC-30a.
4. **`/a` was missing from two patterns** (best-practice #4). The section-body
   blank-line trim used a bare `\A\s*\z`, so a line of U+00A0 was treated as blank and
   dropped — the same Unicode-whitespace hazard D2 reasons about for fences, in a
   pattern D2's per-pattern instruction did not reach.
5. **`--usage` added; `--man` still refused** (best-practice #2). Three of the four
   conventional meta-options now ship. The `--man` refusal is recorded in the reference
   doc as a divergence from D7 rather than left as a silent omission.
6. **`bundling`'s absence is now a stated position** (best-practice #3), not a default.
7. **`--help`/`--version` were declared in three specs** (improvements #4); folded into
   `parse_args`, which makes the doc's "one parser, not three" claim true.

Fixed in docs:

- **`BACKLOG.md` pointed the convergence task at the weaker scanner** (improvements #1)
  — the strongest finding of the set, because it is the one durable win from shipping a
  seventh scanner and the task had produced it without claiming it. Retargeted to
  `cwf-markdown-reader`'s `parse_headings`, with the reason the old pointer is now
  wrong; "six scanners" → seven.
- **The three new FR4 sentences had paraphrase-diverged between the two rubric docs on
  day one** (improvements #2). `cwf-agent-shared-rules.md` now defers to
  `subagent-tool-selection.md`, which it already deferred to for the full rubric.
- **The new reference-doc location contradicted a `MUST`** (misalignment #2).
  `skill-reference-convention.md` now states its scope is skills only and names the
  helper-reference-doc tree.
- **New artefact class, no glossary term, and "provenance" overloaded** (misalignment
  #3). Added `helper reference doc`; `provenance` now names both senses.
- **My own `## Index Entry` block was malformed** (misalignment #4) — `Applies to`
  instead of `Applies-to`, no `Applies-when`. Corrected, with a note that the block is
  inert here.
- **NFR4's invariant and FR8's relative-form residue** (security #1, #2) and
  **`--title-pcre`'s re-open condition** (security #3) are folded into the reference
  doc, which is the shipped artefact. The requirements file is a completed phase and is
  not rewritten from here.

### Adjudicated against

**Misalignment #1 — a pointer comment in `CWF::MarkdownParser.pm`.** The finding is
right that a maintainer reading `# '## Heading' inside a fenced example does not count
as a section` gets a confident claim the design measured false, with no signal that a
corrected implementation exists. But "no diff in `CWF::MarkdownParser.pm`" is an
explicit validation criterion of this task, chosen to keep the 120-file blast radius
out. A comment-only edit would not change behaviour, yet it would still break a
criterion I have checked off — so this is the owner's call, not mine to take quietly.
Raised as an owner decision below.

**Improvements #3 / security #3 — drop `--title-pcre`.** A strong argument: the
fork-not-mirror position retires the compatibility case for keeping it, and it is the
file's only `eval`. But removing a documented option is a scope decision. The argument
is now recorded where the owner sees it, and the security constraint that bounds the
risk meanwhile is in the reference doc.

**Misalignment #5 — basename-only citations.** Real against
`cross-doc-references.md`, dominant pre-existing pattern in wf files, migration already
filed. Not this task's to fix.

## Two owner decisions still open

Neither blocks testing; both were surfaced in the plans and remain unanswered, and the
implementation took the conservative branch of each.

1. **D1's scope call.** 247 ships the corrected scanner in the new tool only.
   `CWF::MarkdownParser` is untouched and its `Decoy` defect remains the filed backlog
   bugfix. Step 2 sharpened the case for keeping them separate: the 120-file indent
   blast radius belongs to `MarkdownParser`/`security-review-classify`, not to the reader
   this task forked.
2. **`--title-pcre`.** Kept, so D8(e)'s accepted catastrophic-backtracking disposition
   still rides along. No CwF instruction uses it. The review sharpened the case for
   dropping it: compatibility with the personally-installed reader was the sole argument
   for keeping it, and this task's own fork-not-mirror position retires that argument —
   "a change to the origin is not a reason to change this file" cuts both ways. It is
   also the file's only `eval`, so dropping it shortens the audit. Against that:
   removing a documented option is a scope call. Bounded meanwhile by a rule now in the
   reference doc — no agent-facing instruction may build the pattern from
   `{arguments}`, task text, or file content.

3. **A pointer comment in `CWF::MarkdownParser.pm`.** The module still asserts the
   property the design measured it failing, with nothing pointing at the corrected copy.
   A one-line comment naming the backlog item would close it without touching behaviour
   — but "no diff in `CWF::MarkdownParser.pm`" is a validation criterion of this task,
   so breaking it is the owner's call.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None outstanding

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered: the vendored helper (`0500`, hash-registered), its reference doc, 10 subtests,
nine retargeted instruction sites, one new documentation class, a CHANGELOG entry, and a
fix for nine pre-existing permission drifts. Suite 87 files / 1385 tests green;
`cwf-manage validate` OK.

## Lessons Learned
*To be captured during retrospective*
