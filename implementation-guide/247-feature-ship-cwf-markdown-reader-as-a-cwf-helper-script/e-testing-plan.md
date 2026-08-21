# Ship cwf-markdown-reader as a CwF helper script - Testing Plan
**Task**: 247 (feature)

## Task Reference
- **Task ID**: internal-247
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/247-ship-cwf-markdown-reader-as-a-cwf-helper-script
- **Template Version**: 2.1

## Goal
Define test strategy and validation approach for Ship cwf-markdown-reader as a CwF helper script.

## Test Strategy

### What this task actually risks

Test design follows the risk, not the template. Three risk classes, in order:

1. **The parser is wrong in a way that reads as right.** The whole justification for the
   tool over `grep '^#'` is fence handling, and the fence bug is *measured* in both
   candidate parsers. A fence test that passes before the fix is testing nothing.
2. **A failure reads as an empty result.** Six caller docs will say "never read a failure
   as an empty section". The helper must not be able to produce one — an unchecked
   readline, a directory argument, or a decode warning at exit 0 all do exactly that.
3. **The integrity gate goes red, or worse, stays green while wrong.** Three edited files
   are hash-recorded; `validate` is allowlist-based, so an unregistered helper is
   invisible to it.

Everything below serves one of those three. Coverage percentage is not a target — see
"Coverage targets".

### Test Levels

- **Unit / behavioural (`t/cwf-markdown-reader.t`)** — the helper invoked as a process
  against generated inputs. This is where nearly all new coverage lives. It is
  behavioural, not white-box: assertions are on stdout, stderr and exit status, so the
  vendored internals can be refactored without rewriting tests.
- **Existing repo gates (no new code)** — three already-automated checks fire on this
  change and must be *cited*, not duplicated:
  `t/validate-security-coverage.t:79` (TC-C1, every top-level command-helper registered),
  `t/validate-perl-conventions.t` (`use utf8;`, shebang),
  `t/install-bash-read-tree.t` (delivery via the tree copy).
- **Integration** — the merged `.claude/settings.json` gains the derived allow entry;
  `cwf-manage validate` clean across all four hash entries.
- **Acceptance / manual** — the two AC8 degradation cases and the fresh-session checks,
  pinned in `g-testing-exec` (below) because neither is expressible in `prove`.

### Test Environment

- **Fixtures are generated in-test** in a `File::Temp` directory. No `t/fixtures/` tree
  and no committed `bad-utf8.bin`: there is no `t/fixtures/` in this repo, 69 of 86
  `t/*.t` build inputs this way, and committed invalid-UTF-8 bytes are the fixture most
  at risk from editors, git attributes and future normalisation. Invalid bytes are
  written with `binmode`.
- **Core Perl only** — no CPAN test dependency (macOS system-perl constraint).
- `PERL5OPT=-CDSLA` is set from `.claude/settings.json` and inherited. **TC-16 runs
  without it deliberately.**
- **No database, no network, no external service.** The helper touches neither.

### Coverage Targets

- **Critical paths — 100%**: the fence rule (all seven cases), the three exit statuses,
  and every path that could emit empty-output-at-success.
- **Edge cases — enumerated, not sampled**: the degenerate and encoding cases below are
  a closed list, each with a named expected outcome.
- **Regression — zero delta**: `prove -r t/` must be green with **no existing test
  changing behaviour**. That is a meaningful assertion here precisely because D1 chose
  not to touch shared code; a changed existing test means the scope boundary leaked.
- **A percentage target is deliberately not set.** For a ~500-line vendored filter, line
  coverage would be satisfied by exercising the happy path of each subcommand and would
  say nothing about the three risks above.

## Test Cases

### Functional — fence rule (FR2, AC2). Risk class 1.

- **TC-1 — Nested longer fence does not close early**
  - **Given**: a file where a ```` ``` ```` block containing `# Not A Heading` is nested
    inside a ```` ```` ```` block.
  - **When**: `sections <file>`.
  - **Then**: `# Not A Heading` is **absent** from the heading list, and a `section` on
    the enclosing heading emits the fence intact.
  - **Note**: this assertion **must fail against the pristine vendored copy** — measured
    upstream behaviour is to report it at line 7. Capture that failure as evidence.

- **TC-2 — Shorter run does not close a longer fence**
  - **Given**: a ```` ```` ````-opened fence containing a lone ```` ``` ```` line.
  - **When**: `sections`.
  - **Then**: the fence remains open across it; no heading inside is reported.

- **TC-3 — Tilde fences**
  - **Given**: a `~~~`-delimited block containing `# Also Not A Heading`.
  - **When**: `sections`.
  - **Then**: excluded. **And**: a `~~~` does not close a ```` ``` ```` fence, nor vice
    versa (fence char must match).

- **TC-4 — Unclosed fence runs to EOF**
  - **Given**: a file with an opening fence and no closing fence, with `## Later`
    headings after it.
  - **When**: `sections`.
  - **Then**: those later headings are **not** reported (D2's stated rule), and the
    behaviour is the documented one rather than incidental.

- **TC-5 — Indent boundary**
  - **Given**: a fence indented 3 spaces, and another indented 4.
  - **When**: `sections`.
  - **Then**: the 3-space one opens a fence; the 4-space one does not (it is an indented
    code block, whose `#` is already excluded by the heading rule's indent ≤ 3).

- **TC-6 — Unicode whitespace does not close a fence (the `/a` case)**
  - **Given**: a fence line followed by ```` ``` ```` + U+00A0.
  - **When**: `sections`.
  - **Then**: the fence stays **open**. Under `PERL5OPT=-CDSLA` input is decoded, so a
    bare `\s` would match U+00A0 and close it — this is the assertion that pins `/a`.

- **TC-7 — Frontmatter is not headings**
  - **Given**: a file whose leading `---` block contains a `# comment` line.
  - **When**: `sections`.
  - **Then**: not reported as a level-1 heading. **And**: `frontmatter <file>` emits that
    block, including the `# comment`.

- **TC-8 — Heading edge cases**
  - **Given**: `## Title ###` (trailing run), `#foo` (no space), a heading at indent 3
    and one at indent 4.
  - **When**: `sections`.
  - **Then**: trailing run stripped from the title; `#foo` is **not** a heading;
    indent-3 is, indent-4 is not.

### Functional — the failure-as-empty class (FR5). Risk class 2.

- **TC-9 — Directory argument**
  - **Given**: a directory path as `<file>`.
  - **When**: `sections <dir>`.
  - **Then**: **exit 2** with a STDERR diagnostic — *not* silent empty output at exit 1.
    (A directory opens successfully on Linux and yields zero lines; upstream's
    `read_file` checks only `open`, so this is the concrete instance of the class.)

- **TC-10 — Unreadable file**
  - **Given**: a file at mode `0000`.
  - **When**: `sections <file>`.
  - **Then**: exit 2, STDERR diagnostic, no STDOUT content.

- **TC-11 — Nothing matched is distinct from failure**
  - **Given**: a well-formed file with no heading matching the title.
  - **When**: `section "NoSuchTitle" <file>`.
  - **Then**: **exit 1**, no STDOUT content. Distinguishable from TC-9/TC-10's exit 2 —
    this is the distinction the caller guidance depends on.

- **TC-12 — Partial failure across multiple files**
  - **Given**: one readable and one unopenable file in the same invocation.
  - **When**: `sections good.md missing.md`.
  - **Then**: per the D-plan's chosen option (a): **exit 2 and no STDOUT content**, so a
    caller cannot merge partial output as complete. If (b) is implemented instead, assert
    the documented partial-output shape explicitly.

- **TC-13 — Every non-zero exit writes at least one STDERR line**
  - **Given**: each failing invocation above.
  - **When**: run.
  - **Then**: STDERR is non-empty. An invariant, asserted across cases rather than once.

### Functional — encoding (NFR5, AC6). Risk classes 1 and 2.

- **TC-14 — Invalid UTF-8 from a file**
  - **Given**: a file containing invalid UTF-8 bytes.
  - **When**: `sections <file>`.
  - **Then**: **exit 2**, **exactly one** STDERR line, **no** substituted content on
    STDOUT. Asserting *exactly one* is what pins the `$SIG{__WARN__}` mechanism rather
    than default per-occurrence warn-and-substitute.

- **TC-15 — Invalid UTF-8 from STDIN**
  - **Given**: the same bytes piped to `-`.
  - **When**: `sections -`.
  - **Then**: identical outcome to TC-14. Separately necessary because under `-CDSLA` the
    `-S` layer is already on STDIN, so the file path's validating layer is not applied.

- **TC-16 — Non-ASCII heading as an argument, with and without `PERL5OPT`**
  - **Given**: a file with a heading containing `→`.
  - **When**: `section "→ Heading" <file>` — run **twice**: inherited `PERL5OPT=-CDSLA`,
    then `env -u PERL5OPT`.
  - **Then**: the section is found **both** times. This is the Task 137 regression (a `→`
    in `@ARGV` becoming `â†'`) and the direct test of D4's retained `$LC_ALL` block —
    which exists *only* for the second case, so a single-environment test would leave the
    block unexercised.

### Functional — degenerate input (NFR5).

- **TC-17**: empty file → exit 1, no output, no crash.
- **TC-18**: file with no headings → `sections` exit 1; `frontmatter` exit 1.
- **TC-19**: duplicate heading names → all matches emitted; `-n` selects among them.
- **TC-20**: file that is not markdown at all → clean exit 1, never a crash.

### Functional — interface contract (NFR2, AC5).

Option parsing moves from three hand-rolled loops to `Getopt::Long` with an explicit
`Configure`, so these cases are **regression guards on a rewrite**, not incidental
coverage. TC-21 to TC-24 assert upstream behaviours that must survive; TC-24a and TC-24b
assert what the rewrite is *for*.

- **TC-21**: unknown option → exit 2 (upstream `:296` behaviour preserved).
- **TC-22**: `--` terminates options; a title beginning with `-` is reachable.
- **TC-23**: a file literally named `-n` is treated as a file, not an option. This is the
  case `require_order` exists to protect; with `permute` it would be consumed as an
  option.
- **TC-24**: malformed `-n` spec → exit 2.
- **TC-24a — GNU equals form now works**: `--level=2` succeeds and is equivalent to
  `--level 2`. Measured to **fail** against the pristine copy
  (`unknown option '--level=2'`), so like TC-1 this must be evidenced failing first.
- **TC-24b — abbreviation stays rejected**: `--exac` → exit 2. Pins `no_auto_abbrev`;
  without it `Getopt::Long` would accept the abbreviation, silently widening a
  sha256-sealed CLI contract.
- **TC-24c — case stays significant**: `--Exact` → exit 2. Pins `no_ignore_case`.
- **TC-24d — `POSIXLY_CORRECT` does not change behaviour**: run TC-23 twice, with and
  without `POSIXLY_CORRECT=1` in the environment. Identical results. `Getopt::Long`
  reads it (`Getopt/Long.pm:80`) to flip option/positional ordering; the explicit
  `Configure` is what makes the helper immune, and this is the assertion that proves it
  rather than assuming it.
- **TC-25**: multi-file invocation groups output ripgrep-style under each filename.
- **TC-26**: `--no-line-numbers` suppresses the prefix; default includes it.
- **TC-27**: `--help` and `--version` exit 0 and emit to STDOUT; `--version` names the
  fork and points at the reference doc. **`--man` is absent** (dropped: its
  `Pod::Usage -verbose 2` path spawns `perldoc`/`$ENV{PAGER}` via `system`).
- **TC-28**: `podchecker` reports no POD errors — the POD now *drives* `--help`, so
  broken markup silently mangles functional output.

### Non-Functional

- **Performance (NFR1, AC9)** — **TC-29**: a 500 KB file generated at runtime; `section`
  completes within the bound. **Deliberately non-flaky**: report the timing, fail only on
  an order-of-magnitude miss. A tight wall-clock assertion inside `prove -r t/` goes red
  on a loaded machine for reasons unrelated to correctness, and a test that fails for
  unrelated reasons trains people to ignore it.
- **Security (NFR4, D8)** — **TC-30**: the Step 4 audit outcome is recorded and clean:
  no process execution (semantic check, not a token grep — the fence regexes contain
  literal backticks), no write-mode `open`/`unlink`/`chmod`/`rename`, three-argument
  `open` on every argv-derived path, no `eval` of content, no `use re 'eval'`, `%ENV`
  limited to `LC_*`/`LANG`, no `$0`/`@INC` manipulation, and the **transitive** module
  enumeration (which module can spawn or read `%ENV`).
  **TC-31 — backtracking**: a pathological input engineered against the title and fence
  patterns completes promptly. A security check that only looks for code execution passes
  a tool that hangs.
- **Usability (NFR2)** — covered behaviourally by TC-13 (every failure says something),
  TC-21/24 (actionable option errors) and TC-27/28 (help is complete and well-formed).
  No separate subjective assessment.
- **Reliability (NFR5)** — TC-9 through TC-20 are the reliability suite. The property
  under test throughout is: *no input produces silent wrong output at exit 0*.

### Integrity and integration

- **TC-32**: the helper's entry exists in `.cwf/security/script-hashes.json` with
  `permissions: "0500"`. **Already automated** by `t/validate-security-coverage.t:79` —
  cite it, do not duplicate. It will fail on its own until the entry lands, which is the
  point: `cwf-manage validate` is allowlist-based and cannot see an unregistered file.
- **TC-33**: `cwf-manage validate` clean with **all four** hash entries handled — one new
  plus three refreshed (`cwf-agent-shared-rules.md:67`,
  `subagent-tool-selection.md:107`, `cwf-plan-reviewer-improvements.md:25`). Then mutate
  the helper's content and confirm validate goes red; restore.
- **TC-34**: the merged `.claude/settings.json` gains
  `Bash(.cwf/scripts/command-helpers/cwf-markdown-reader:*)`, derived from the hash entry
  by `cwf-claude-settings-merge:181-183` — never hand-written. This is also the
  output-level artefact for `design-alignment.md` §3 step 5.
- **TC-35**: repo-wide grep — no installed artefact names a `$HOME`-rooted reader path;
  every remaining `markdown-reader` mention is the CwF helper or a documented exclusion
  (the five Bash-less agent definitions and `best-practice-review.md:65`).
- **TC-36**: no diff in `.cwf/lib/CWF/MarkdownParser.pm` or its three consumers. The
  scope-boundary assertion for D1.

### Deferred to `g-testing-exec` — cannot run in `prove`

Pinned here with concrete procedures so they are not left to a reader's discretion.

- **TC-37 — AC8 degradation, absent**: rename the helper away; run an agent-facing flow
  that would use it; confirm the caller falls back to `Read` and does **not** treat the
  failure as an empty section. Restore.
- **TC-38 — AC8 degradation, non-executable**: `chmod 0000` the helper (the realistic
  case — `fix-security` clamps modes); same expectation. Restore, then re-run
  `cwf-manage validate` to confirm no permission drift was left behind.
- **TC-39 — fresh session**: agent definitions and session-start guidance are
  **session-cached**, so the Step 6 retarget edits are not observable in the session that
  makes them. In a **new** session, confirm an agent reaches for the CwF helper by its
  new path. A negative result in the *authoring* session is a cache artefact, not a
  defect — that misreading has cost this project time before.

## Validation Criteria

- [ ] TC-1 through TC-31 (including TC-24a–d) pass in `t/cwf-markdown-reader.t`
- [ ] TC-1's fence assertion **and** TC-24a's `--level=2` assertion are evidenced as
      **failing first** against the pristine copy, with the output captured in
      `f-implementation-exec.md` Actual Results
- [ ] `prove -r t/` green **with no existing test changing behaviour** (TC-36's corollary)
- [ ] TC-32/33 — all four hash entries handled, validate clean, and red-on-mutation shown
- [ ] TC-34 — derived settings entry present
- [ ] TC-35 — grep reconciled against the exclusions list
- [ ] TC-30/31 — security audit recorded clean, including the transitive enumeration
- [ ] TC-37/38/39 executed and recorded in `g-testing-exec.md`
- [ ] Any reviewer `findings` verdict in the exec phases surfaced, not smoothed

## Decomposition Check
- [ ] **Time**: >1 week? — **No**.
- [ ] **People**: >2? — **No**.
- [ ] **Complexity**: 3+ concerns? — **No**; one test file plus cited existing gates.
- [ ] **Risk**: isolation needed? — **No**.
- [ ] **Independence**: separable? — **No**.

**Verdict**: 0 of 5. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Executed as `t/cwf-markdown-reader.t` — 13 subtests, all fixtures built in-test, the
helper exercised by fork/exec of the real script with stdout, stderr and stdin
redirected. Results are recorded case-by-case in `g-testing-exec.md`. Suite at close:
87 files, 1389 tests, PASS.

Cases added beyond the plan, each because something during exec made the gap concrete:
the CRLF group (TC-7a–d) after the changeset reviewer found CRLF input silently dropping
headings; TC-31a, an equivalence check between the POD and the parser's accepted options;
TC-32, a `PATH`-poisoning test proving no help path spawns a process; TC-40/41 for JSON
validity and round-tripping; TC-42 for non-UTF-8 argv.

Two cases earned their place immediately, in opposite ways:

- **TC-31a failed on its first run and was right to** — `--json` was accepted but
  undocumented in POD. Real drift, found by a test written to check for exactly that.
- **TC-42 passed on its first run for the wrong reason** — exit 2 came from the usage
  check (missing file argument), not the decode check, and the harness had re-encoded
  the invalid bytes into valid UTF-8 before they reached the script. Fixed by adding a
  `raw_args` path to the harness that bypasses encoding, passing the file, and adding a
  control case asserting the decodable variant reaches exit 1.

**TC-34 is PARTIAL, not passed**: `cwf-claude-settings-merge` was verified with
`--dry-run` only, because `.claude/settings.json` is a sandbox bind mount in this
environment. **TC-39 was not executed**: it requires a fresh session, since agent
definitions and skills are session-cached. Both are carried in `i-maintenance.md`.

## Lessons Learned

- **A test passing is not evidence until you know why it passed.** TC-42 was green,
  asserting the right exit code, for entirely the wrong reason — and the harness itself
  was the thing lying, by helpfully encoding the invalid bytes the test existed to send.
  Green tests that assert the wrong thing are worse than red ones, because nothing
  prompts you to look again.
- **Fork/exec the real script.** Testing the parser as a library would have missed the
  exit-code ladder, the stdout-write checks, the `PATH`-poisoning behaviour and the argv
  decode — which is to say, most of what actually broke.
- **Equivalence tests between documentation and behaviour pay immediately.** TC-31a is
  four lines of intent ("every option the parser accepts appears in POD, and vice versa")
  and found real drift on its first execution. It keeps paying every time an option
  changes.
- **Name a test PARTIAL when it is partial.** TC-34's write path could not be exercised
  here. Recording it as a pass would have been the easy move and would have retired a
  gate that is still open.
