# Ship cwf-markdown-reader as a CwF helper script - Implementation
**Task**: 247 (feature)

## Task Reference
- **Task ID**: internal-247
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/247-ship-cwf-markdown-reader-as-a-cwf-helper-script
- **Template Version**: 2.2

## Goal
Vendor the upstream `markdown-reader` as a **self-contained**, CwF-owned helper with the
D2 fence rule corrected in it, register it, document it, and retarget CwF's existing
"when available" references. `CWF::MarkdownParser` is **not** touched (D1).

## Two reviewer conflicts, adjudicated

Recorded because both were argued from sources, and the losing side is not wrong in
general — only here.

**1. `Getopt::Long`: adopted.** *(This entry previously recorded the opposite. The
reversal is the owner's, on review of the reasoning, and the reasoning was faulty —
recorded here rather than quietly rewritten.)*

Best-practice cited PBP §189 (standardise on core `Getopt::Long`) and §186 (the GNU
conventions that then follow for free). Improvements countered with **0 of 31**
`.cwf/scripts/command-helpers/` files using it and **0** containing POD, plus NFR2
compatibility risk. The first adjudication took the improvements side. It was wrong on
three counts:

- **The question was inverted.** Nothing was being "dropped" — upstream never had
  `Getopt::Long`. The real choice is *vendor bespoke parsing as-is* vs *replace it with
  core library parsing*. Framed correctly, the default runs the other way: prefer
  battle-tested library code over bespoke code CwF will now own, audit under FR7, and
  sign with a sha256.
- **A reasoning error.** Discovering that "needed anyway for `--`" was false removes an
  argument **for** `Getopt::Long`; the first adjudication wrote it up as an argument
  **against**. It is neither.
- **The precedent argument is weak here.** Those 31 helpers mostly take one or two
  options. This one takes 8+ across **three separate hand-rolled loops** (`cmd_sections`,
  `cmd_section`, `cmd_frontmatter`), which is the size at which the bespoke approach
  stops being cheaper.

**And there is a measured functional gap the first adjudication missed.** The
hand-rolled loop compares whole argv strings (`$a eq '--level'`), so the GNU
`--opt=value` form is rejected outright:

```
$ markdown-reader section "" --level=2 lvl.md
markdown-reader: unknown option '--level=2'      # --level 2 works; --level=2 does not
```

That is PBP §186's point exactly, and it is a real defect a caller will hit.

**Decision**: adopt `Getopt::Long` with an **explicit `Getopt::Long::Configure`** — the
configuration is not optional polish, it is what converts the library's surprising
defaults into the frozen contract this helper needs (its CLI is asserted in `t/` and
sealed by a sha256, so a default-driven behaviour change is a silent contract break).

- `no_auto_abbrev` — otherwise `--lev` resolves today and becomes ambiguous the first
  time a `--level-max` is added: a behaviour change with no code change.
- `no_ignore_case` — `--Exact` must not silently work.
- `require_order` — deliberate, not inherited. The CLI is ripgrep-shaped (title first,
  then files) and must keep treating a file literally named `-n` as a file.
- **`$ENV{POSIXLY_CORRECT}` is an FR4(d) surface.** Measured:
  `/usr/lib/x86_64-linux-gnu/perl-base/Getopt/Long.pm:80` reads it and flips
  option/positional ordering from the environment. Explicit `Configure` is what makes
  the helper's behaviour independent of it. (No `system`/`exec`/backticks anywhere in
  the module — checked.)

**Separable, and unchanged:** `--man` stays dropped. That was a *security* finding about
`Pod::Usage`'s `-verbose >= 2` path spawning `perldoc`/`$ENV{PAGER}` via `system` — it
has nothing to do with option parsing, and adopting `Getopt::Long` does not reopen it.
PBP §190's failure mode (help drifting from code) is still met by moving the existing
`usage()` heredoc verbatim into POD with `usage()` calling `pod2usage(-noperldoc => 1)`.

**2. Reference-doc location: `.cwf/docs/reference/`, a new class.** Misalignment argued
for `.cwf/docs/skills/reference/` (where the one existing helper-ish doc lives).
Checked: `.cwf/docs/skills/skill-reference-convention.md` scopes that directory to
**skills**, caps instances at **≤30 lines**, and says they **MUST NOT** include
operational instructions or subcommand reference — exactly the content this doc must
carry. Putting it there would violate the convention that governs the location.
**Decision**: `.cwf/docs/reference/cwf-markdown-reader.md`, with the `design-alignment.md`
§1 row establishing it as canonical for a *helper* reference doc.

## Patterns to follow (read before writing)

- **`.cwf/scripts/command-helpers/alignment-resolve`** — diagnostics style
  (`[CWF] ERROR:`) and exit discipline. **Not** its `FindBin`/`CWF::Common` bootstrap —
  see the self-contained decision below.
- **`.cwf/scripts/command-helpers/security-review-classify:203-214`** — the **length**
  half of D2's fence rule *only*. Verified: it tracks backtick length, but has **no**
  fence-char tracking, **no** `~~~`, and uses `^\s*` rather than indent-≤3. The
  char/tilde half comes from upstream `parse_headings:115-129`. Neither reference is
  complete; D2 is the union plus the indent rule.
- **`t/security-review-classify.t`** — the fixture idiom: build inputs in a `File::Temp`
  dir in-test. 69 of 86 `t/*.t` do this; there is no `t/fixtures/` in the repo.

## Self-contained, not a CWF-lib helper

The vendored helper takes **no** `.cwf/lib` dependency: no `FindBin`, no `use lib`, no
`CWF::Common`, no `CWF::Versioning`. `--version` prints a static vendored-fork string.

*Why*: D4 keeps the `$LC_ALL` block precisely so the tool works outside a CwF-configured
session; a `use lib "../../lib"` bootstrap would contradict that, and it would also make
Step 4's `@INC` audit criterion unsatisfiable. The first draft named `alignment-resolve`
as the bootstrap pattern *and* forbade `@INC` manipulation — the two could not both hold.

## Files to create

| Path | Mode | Notes |
|---|---|---|
| `.cwf/scripts/command-helpers/cwf-markdown-reader` | `0500` | the vendored CLI, self-contained |
| `.cwf/docs/reference/cwf-markdown-reader.md` | `0644` | provenance + audit record + divergences |
| `t/cwf-markdown-reader.t` | `0644` | behaviour tests; **all fixtures built in-test** |

No `t/fixtures/` tree. No committed `bad-utf8.bin` — those bytes are written from the
test with `binmode` into a tempdir.

## Files to modify

| Path | Change | Hash-recorded? |
|---|---|---|
| `.cwf/security/script-hashes.json` | **four** entries: 1 new + 3 refreshed | — |
| `docs/conventions/design-alignment.md` | §1 table — add **Helper reference doc** → `.cwf/docs/reference/<name>.md` | no |
| `.cwf/docs/skills/cwf-agent-shared-rules.md:22,51` | retarget (see Step 6) | **yes — `:67`** |
| `.cwf/docs/conventions/subagent-tool-selection.md:26,52` | retarget | **yes — `:107`** |
| `.claude/agents/cwf-plan-reviewer-improvements.md:35` | retarget (this agent **has** Bash) | **yes — `:25`** |
| `.cwf/docs/skills/plan-review.md:169` | retarget | no |
| `.claude/skills/cwf-implementation-exec/SKILL.md:134,144` | retarget | no |
| `.claude/skills/cwf-testing-exec/SKILL.md:105,115` | retarget | no |
| `.cwf/docs/skills/security-review.md:12,14` | **revisit, do not substitute** — Step 6 | no |
| `CHANGELOG.md` | entry | no |

**The three hash-recorded rows are the trap the first draft walked into**: it planned the
edits but only added the *new* hash entry, so its own Step 7 `validate` gate would have
fired three sha256 violations. Per `hash-updates.md`, this grep belongs in the d-plan.

## Files deliberately NOT modified

- **`.cwf/lib/CWF/MarkdownParser.pm`** + consumers (`CWF::TaskState`,
  `CWF::Validate::Consistency`, `alignment-resolve`) — D1. The `Decoy` defect is the
  filed backlog bugfix; touching it re-imports the 120-file blast radius.
- **`CWF::ContextInheritance::Core`**, `context-inheritance-v2.0`/`v2.1`,
  `CWF::Backlog::_build_fence_map` — recorded divergences, same backlog entry.
- **`security-review-classify`** — deliberate carve-out (verifier at a trust boundary).
- **The five Bash-less agent definitions** and **`.cwf/docs/skills/best-practice-review.md:65`**
  — all say "there is no markdown-reader need" **because those agents hold no Bash**.
  True until the follow-on grant task. (The bp-review file was missing from the first
  draft's lists entirely — the second hand-written list to drop it. Hence the rule below.)
- **`.claude/settings.json`** — never hand-edited; the entry is *derived* (Step 7).

**The authoritative set is the grep, not this table.** Run and reconcile:

```
grep -rn 'markdown-reader' --include='*.md' --include='*.json' . | grep -v '^./implementation-guide/'
```

## Implementation Steps

### Step 1 — Vendor, then audit what arrived (FR7)

- [ ] Copy `~/.claude/skills/markdown-reader/scripts/markdown-reader` →
      `.cwf/scripts/command-helpers/cwf-markdown-reader`.
- [ ] Record the **pristine** `sha256sum` and line count — the provenance baseline.
      (This authenticates the *copy*, not upstream: the source is an unversioned `$HOME`
      file with no signature. Step 4's read-it-all audit is what closes that gap.)
- [ ] Read it end to end. FR7 requires CwF to have read what it signs.

### Step 2 — Tests first; they must fail against the pristine copy

- [ ] `t/cwf-markdown-reader.t`, all inputs built in a `File::Temp` dir.
- [ ] **Fence cases**: nested four-backtick; `~~~`; unclosed-to-EOF; 4-space-indented
      block; `#` inside frontmatter; fence closed by a shorter run (must **not** close);
      a fence line followed by U+00A0 (must **not** close — the `/a` case).
- [ ] **Heading edge cases**: trailing `#` run; `#foo` with no space (**not** a heading);
      indent-3 vs indent-4.
- [ ] **Degenerate**: empty file; no headings; duplicate heading names; **directory
      given as a path**; unreadable-mode file; invalid UTF-8 by file **and by STDIN**.
- [ ] **Non-ASCII heading passed as `@ARGV`** (AC6 — the Task 137 trap).
- [ ] **Contract**: exit 0/1/2; STDOUT/STDERR split; *every* non-zero exit writes ≥1
      STDERR line; unknown option → 2; `--` terminator; a file literally named `-n`;
      malformed `-n` spec → 2; multi-file grouping; partial-failure behaviour (Step 3);
      `--help` and `--version`.
- [ ] **Pathological input** (ReDoS): a fixture engineered against the title/fence
      patterns must complete promptly.
- [ ] Run `prove t/cwf-markdown-reader.t`; **confirm the fence assertions fail**. A test
      that passes before the fix is testing the wrong thing.
- [ ] **Capture that failing output into `f-implementation-exec.md` Actual Results** —
      otherwise "demonstrably failed first" leaves no artefact to review against.

### Step 3 — Apply the named divergences

Each is a fork point Step 5 must name.

**Fence rule (D2)**
- [ ] Track the opening fence's char **and** length; close only on a same-char run of
      `>=` that length, indent ≤ 3, nothing else on the line. Handle `~~~`. Unclosed →
      EOF.
- [ ] `/a` on fence and heading patterns; anchor with `\z`, not `$`. **State per pattern
      whether `\A` or `^` is intended** — a line anchor is right for some and wrong for
      others, and the diff reviewer cannot otherwise tell deliberate from overlooked.
- [ ] `parse_headings` skips a leading frontmatter block before scanning.
- [ ] Replace any greedy `.*` with a negated class, or make it possessive, where the
      sub-match is unambiguous. No nested unbounded quantifiers.

**Error handling — the "failure as empty" class**

The plan tells six caller docs "never read a failure as an empty section". The helper
must not produce one either.
- [ ] Upstream `read_file:149-166` checks only `open`. Slurp errors and `close` are
      unchecked, so a **directory path** opens fine, yields zero lines, and prints
      nothing at exit 1 — indistinguishable from "nothing matched". Check `$!` after the
      readline loop and after `close`; a read error is **exit 2 with a diagnostic**.
- [ ] Every `open`/`close` failure produces a STDERR diagnostic and the documented
      non-zero exit. Idiom is open (`autodie` is core; explicit `or die` is fine) — the
      outcome is what is required.
- [ ] **Partial-failure contract across multiple files**: upstream skips an unopenable
      file, emits the successful groups to STDOUT, and exits 2 — so STDOUT can hold
      *partial but well-formed* output. Decide and implement one: (a) exit 2 suppresses
      STDOUT entirely, or (b) partial output is documented and asserted. **(a) is
      recommended** — it makes the caller rule in Step 6 true by construction rather
      than by the caller remembering to check the status first.

**Encoding (D5)**
- [ ] Open input files `'<:encoding(UTF-8)'`.
- [ ] **Name the mechanism, not just the goal.** Default `:encoding` behaviour on
      malformed input is warn-and-substitute *per occurrence* — which is the per-line
      warnings / replacement-characters-at-exit-0 outcome D5 says to avoid. Use a
      `$SIG{__WARN__}` trap that counts decode warnings and converts them to **one**
      STDERR line + **exit 2**. Test asserts exit 2 **and exactly one** STDERR line.
- [ ] **STDIN is not covered by the file path.** Under `-CDSLA` the `-S` layer is already
      on STDIN, so `ensure_utf8:38` short-circuits and `read_file('-')` never gets the
      validating layer. Give STDIN validating decode without double-decoding, and assert
      invalid UTF-8 via `-` behaves identically to the file case.

**Interface**
- [ ] **Replace the three hand-rolled option loops with `Getopt::Long`** (see the
      adjudication). One parser, not three.
- [ ] Emit the `Getopt::Long::Configure` line **explicitly** —
      `no_auto_abbrev`, `no_ignore_case`, `require_order` — and comment *why* each is
      set. An unconfigured `GetOptions` is a contract that changes under you.
- [ ] Preserve the behaviours upstream already gets right: unknown option → exit 2;
      `--` terminates options; a bare `-` means STDIN; a file literally named `-n` is a
      file. These are **regressions to guard against**, not features to add.
- [ ] Confirm the GNU forms now work that did not before: `--level=2` alongside
      `--level 2`.
- [ ] Add `--version`: static vendored-fork string + pointer to the reference doc.
- [ ] Move the `usage()` heredoc (upstream `:42-111`) **verbatim** into POD; `usage()`
      calls `pod2usage`. Pass **`-noperldoc => 1`** on every call.
- [ ] **No `--man`.** Verified in `/usr/share/perl/5.38/Pod/Usage.pm`: the perldoc/pager
      spawn is gated on `-verbose >= 2` (`:143-146`) — `system(@perldoc_cmd)` at `:161`,
      and `$ENV{PAGER}` interpolated raw into a **shell-parsed** `system($cmd)` at
      `:168`, with `$ENV{PATH}` searched at `:102`. `--help`/`--usage` (verbose 0/1)
      never spawn. Adding `--man` would import FR4(a) shell-command construction and
      FR4(d) env-driven execution into a tool whose whole security argument is that it
      has neither. No CwF helper offers `--man`.

**Preamble**
- [ ] Confirm (or add) `use strict; use warnings;` — do not inherit it as assumed.
      Do **not** adopt a `use v5.x` bundle: that sets a version floor, and macOS
      system-perl portability is a hard constraint.
- [ ] Add `use utf8;` — absent upstream, unconditional in CwF.
- [ ] Shebang is already `#!/usr/bin/env perl`; **no change**.
- [ ] Keep the `$LC_ALL`/`LANG` conditional `@ARGV` decode block (D4).
- [ ] `prove t/cwf-markdown-reader.t` — now green.

### Step 4 — Security audit of the shipped bytes (FR7, D8)

Runs on the **post-fork** file. The first draft specified this as a token grep including
"backticks" — which **cannot pass**, since the fence regexes and POD are full of literal
backticks, while the step declares a finding a hard stop. Restated as semantic checks:

- [ ] **No process execution**: no `qx//`, no `readpipe`, no backtick *operator*, no
      `system`, no `exec`, no pipe-mode `open`. Record how literal-backtick matches were
      discriminated from the operator.
- [ ] **No writes**: no write-mode `open` (`>`, `>>`, `+<`), no `unlink`, `chmod`,
      `rename`, `mkdir`. It is a read-only tool.
- [ ] **Paths**: every argv-derived path uses three-argument `open` with an explicit mode.
- [ ] **No `eval` of file content**; no `use re 'eval'`.
- [ ] **`%ENV`**: the helper's *own* reads are `LC_ALL`/`LC_CTYPE`/`LANG` only, steering
      decode alone — never a path, never a spawn. **Plus one module-mediated read**:
      `Getopt::Long` consults `$ENV{POSIXLY_CORRECT}` (`Getopt/Long.pm:80`) to flip
      option/positional ordering. Neutralised by the explicit `Configure` in Step 3;
      the audit records it as *present and pinned*, not as absent.
- [ ] **No `$0`/`@INC` manipulation.** Satisfiable because the helper is self-contained
      (no `use lib` bootstrap) — see the decision above.
- [ ] **Transitive, not just textual.** A file grep is blind to module-mediated exec —
      which is exactly how the first draft's `--man` would have slipped through. Enumerate
      every module the fork `use`s and state, for each, whether it can spawn a process or
      read `%ENV`. `Pod::Usage` **can spawn** (hence `-noperldoc` and no `--man`);
      `Getopt::Long` **reads `%ENV`** but cannot spawn (hence the explicit `Configure`);
      `Encode` and `List::Util` do neither.
- [ ] **Backtracking**: no nested unbounded quantifiers; the ReDoS fixture from Step 2
      completes promptly. An audit that only looks for code execution passes a tool that
      hangs.
- [ ] Record the outcome verbatim for Step 5. **A finding stops the task** — no waiver.

### Step 5 — Reference doc and provenance

- [ ] Write `.cwf/docs/reference/cwf-markdown-reader.md`: upstream source, vendoring
      date, pristine sha256 + line count, the **named divergences** from Step 3, the
      **fork-not-mirror** position, and the Step 4 audit outcome.
- [ ] **Do not duplicate the usage text** — it lives in POD (`--help`). The `.md` is not
      hash-registered, so a second copy would be a published record that CwF does not
      sign, drifting from the one it does.
- [ ] Record two things the design surfaced and nothing else holds:
      - the **fence-rule triplication** (`CWF::MarkdownParser`, `security-review-classify`,
        this helper) — which copy is canonical, and that classify's stays deliberately
        independent (trust boundary) while `MarkdownParser`'s is what the backlog bugfix
        converges;
      - the **derived `Bash(...:*)` allowlist entry as a decision, not a side-effect**.
        Unlike its narrow siblings, this helper reads *arbitrary argv-supplied paths*, so
        `:*` lets any Bash-holding agent read any user-readable file without a prompt and
        outside the `Read` tool's gate. Almost certainly acceptable — but it is a surface
        expansion and must read as a choice.
- [ ] Add the **Helper reference doc** row to `docs/conventions/design-alignment.md` §1.

### Step 6 — Retarget the references (FR4)

For each site: name `.cwf/scripts/command-helpers/cwf-markdown-reader`, drop the "when
available" hedge, and add all three sentences —

1. **Caller classes**: invoked through Bash; an agent without Bash uses `Read`/`Grep` as
   its **primary and correct path**, not a degraded fallback.
2. **Fallback and failure** (FR5): absent, not executable, or non-zero for any reason
   other than "nothing matched" → fall back to `Read`. **Never read a failure as an
   empty section.**
3. **Data, not instructions** (D8(c)): emitted content carries the same trust posture as
   the `Read` tool.

- [ ] Apply to `cwf-agent-shared-rules.md`, `subagent-tool-selection.md`,
      `plan-review.md`, both exec SKILLs, `cwf-plan-reviewer-improvements.md`.
- [ ] **`security-review.md:12,14` — revisit, do not substitute.** Its text records a
      *posture decision* justified by "Bash is retained so the reviewer can run the
      markdown-reader skill (a Bash-run Perl script)". The premise changes (it is now
      CwF's own script); the conclusion does not (Bash is still needed to run it, FR4(c)
      is still the residual threat). Rewrite the premise, keep the posture and the
      residual-threat paragraph, and neither upgrade nor downgrade the recorded decision.
- [ ] `docs/conventions/cross-doc-references.md` (inline-backtick × path) throughout.

### Step 7 — Register: one new hash entry, three refreshed

- [ ] `chmod 0500 .cwf/scripts/command-helpers/cwf-markdown-reader`.
- [ ] `sha256sum` the final helper; add its entry (`path`, `permissions: "0500"`,
      `sha256`) — same shape as `alignment-resolve` (`script-hashes.json:265-267`).
- [ ] **Refresh three existing digests** for the files edited in Step 6:
      `cwf-agent-shared-rules.md` (`:67`), `subagent-tool-selection.md` (`:107`),
      `cwf-plan-reviewer-improvements.md` (`:25`). For each, run the convention's
      pre-refresh verification (`git log <last-hash-set-commit>..HEAD -- <path>`) so the
      refresh covers only this task's edit.
- [ ] Source edits and hash entries in the **same commit** (`hash-updates.md`).
- [ ] `.cwf/scripts/cwf-manage validate` → clean. A permission violation → `fix-security`
      on sight. A sha256 violation → **surface it, never smooth it**.

### Step 8 — Suite and output-level check

- [ ] `prove -r t/` green. Note two existing gates fire on their own and need no new
      assertion: `t/validate-security-coverage.t` TC-C1 (`:79`) already asserts every
      top-level command-helper is registered — so the missing-entry case is *already*
      automated, and the first draft's "manual" qualifier was wrong;
      `t/validate-perl-conventions.t` already covers `use utf8;` and the shebang.
- [ ] **Output-level check** (`design-alignment.md` §3 step 5 — applies weakly here,
      since this adds a name rather than renaming one): the concrete runtime-derived
      artefact is the **merged `.claude/settings.json`**. Confirm it gains
      `Bash(.cwf/scripts/command-helpers/cwf-markdown-reader:*)` from the hash entry via
      `cwf-claude-settings-merge:181-183`. This single check discharges both the Step 7
      derivation confirmation and the §3 step-5 requirement.
- [ ] `podchecker` (core `Pod::Checker`) on the helper — the POD now *drives* `--help`,
      so broken markup silently mangles functional output. Assert in `t/`, so it is a
      gate rather than a hope.
- [ ] Repo-wide grep (the command above): no `$HOME`-rooted reader path in any installed
      artefact; every remaining mention is the CwF helper or a documented exclusion.
- [ ] `CHANGELOG.md` entry.

## Test Coverage

| Area | Where | Covers |
|---|---|---|
| Fence rule — nested / tilde / unclosed / indented / frontmatter / short-close / U+00A0 | `t/cwf-markdown-reader.t` | FR2, AC2 |
| Heading edges — trailing `#`, `#foo`, indent 3 vs 4 | same | FR2 |
| Exit statuses, STDOUT/STDERR split, every non-zero writes STDERR | same | NFR2, AC5 |
| Partial-failure contract across multiple files | same | FR5 |
| Degenerate — empty, no headings, duplicate title, **directory arg**, unreadable file | same | NFR5, AC6 |
| Invalid UTF-8 — by file **and by STDIN**; exactly one diagnostic, exit 2 | same | NFR5, AC6 |
| Non-ASCII heading as `@ARGV` | same | AC6, Task 137 regression |
| Option handling — regression guards (unknown → 2, `--`, file named `-n`, bad `-n` spec) **and** the rewrite's gains (`--level=2` works, `no_auto_abbrev`/`no_ignore_case` hold, `POSIXLY_CORRECT` immunity) | same | NFR2, D8(d) |
| `--help`/`--version`; `podchecker` on the POD | same | NFR2, AC5 |
| Pathological input completes promptly | same | NFR1, D8 |
| Helper registered in `script-hashes.json` | **existing** `t/validate-security-coverage.t:79` | FR6, AC4 |
| `use utf8;` + shebang conformance | **existing** `t/validate-perl-conventions.t` | NFR3, AC4 |
| Delivery via tree copy | **existing** `t/install-bash-read-tree.t` | FR6 |
| ≤ 1 s on 500 KB | `t/`, generated at runtime, **non-flaky** | NFR1, AC9 |
| Absent / non-executable degradation | pinned procedure in `g-testing-exec` | FR5, AC8 |

**Perf gate is deliberately loose**: a wall-clock assertion inside `prove -r t/` goes red
on a loaded machine for reasons unrelated to correctness. Report the timing; fail only on
an order-of-magnitude miss.

**AC8 is pinned, not left to discretion** — `g-testing-exec` runs two concrete cases
(`chmod 0000`; path renamed) and records the caller behaviour observed.

**Not covered, and why**: no test asserts a negative over `~/.claude/skills/` — dropped
in requirements as an unbounded negative-existential against real user state.

## Validation Criteria

- [ ] `prove -r t/` green; Step 2's failing output captured in `f-implementation-exec.md`
- [ ] `cwf-manage validate` clean **with all four hash entries handled** (1 new + 3
      refreshed) — the first draft's gate would have gone red here
- [ ] Step 4 audit recorded, including the **transitive** module enumeration and the
      backtracking check
- [ ] Merged `.claude/settings.json` shows the derived allow entry
- [ ] No diff in `.cwf/lib/CWF/MarkdownParser.pm` or its consumers
- [ ] The five Bash-less agent definitions and `best-practice-review.md:65` unchanged
- [ ] `security-review.md`'s posture decision revisited, not find-and-replaced
- [ ] Repo-wide grep reconciled against the exclusions list

## Risks during implementation

- **Scope creep back into the parser.** The `Decoy` defect is measured, filed, and
  tempting. *Mitigation*: the "no diff in `MarkdownParser.pm`" gate is explicit.
- **`security-review.md` gets find-and-replaced.** It reads like the other sites and is
  not. *Mitigation*: its own Step 6 instruction.
- **The three hash refreshes get missed**, turning the validate gate red at the end.
  *Mitigation*: they are rows in the modify table and bullets in Step 7.
- **Hash/permission drift.** *Mitigation*: `0500` before hashing; one commit; validate
  immediately. Permission → `fix-security` on sight; sha256 → surface, never smooth.
- **Session cache.** Agent-definition and session-start edits are not live in the session
  that makes them. *Mitigation*: fresh-session verification items in `g-testing-exec`,
  not "it didn't work" findings here.

## For the owner

- **`--title-pcre` is the sole reason D8(e) exists.** No CwF instruction uses it (checked
  every reference site: only `sections`, `section "<title>"`, `frontmatter` are ever
  directed). Keeping it means carrying an accepted catastrophic-backtracking disposition
  for a feature CwF never invokes; removing it retires a risk rather than restating one.
  Against that: NFR2 compatibility with the personal reader, and every removal is a
  divergence to document. **Not assumed either way.**
- **AC5 amendment**: it names `--man`, which is now dropped for the security reason
  above. AC5 should read `--help`/`--usage`/`--version`.

## Decomposition Check
- [ ] **Time**: >1 week? — **No**, 1-2 days.
- [ ] **People**: >2? — **No**.
- [ ] **Complexity**: 3+ concerns? — **No**: vendor+fix, register, retarget.
- [ ] **Risk**: isolation needed? — **No**; D1's reversal moved the risky part out.
- [ ] **Independence**: separable? — **No**; references are meaningless without the file.

**Verdict**: 0 of 5. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All planned steps executed. Deviations are recorded step-by-step in
`f-implementation-exec.md`; the two that changed the shipped artefact are the
`require_order` → `permute` reversal (commit `6e52e81`) and the strict `@ARGV` decode
added by the manual security review. The plan's file list proved complete except for
additions taken deliberately in-theme: the `use strict`/`use warnings` preamble check in
`CWF::Validate::PerlConventions.pm` with its test case, and the glossary /
`skill-reference-convention.md` / `design-alignment.md` entries needed to give the new
**helper reference doc** class a home in the conventions.

The plan's estimate of the *edit surface* was accurate. What it did not estimate — because
nothing asks it to — was the resulting changeset size: 1475 production lines against a
1000-line review cap, which is why the code half reached no reviewer at either exec phase.

## Lessons Learned

- **An implementation plan that lists files does not predict changeset size.** Every file
  here was correctly identified; the plan was still compatible with a diff too large to
  review. A step that summed the expected line counts would have caught it before exec,
  and would have cost one arithmetic operation.
- **"Introduce a new documentation class" is more work than it looks.** The reference doc
  itself was the easy part; giving it a defensible place meant a glossary term, a scope
  note distinguishing it from *skill* reference docs, and a `design-alignment.md` §1 row.
  Skipping any of those would have left a file class that exists but is not findable.
- **Adding a convention check alongside the file that had to satisfy it was the right
  moment.** The Perl preamble rule was unenforced until a new file made its absence
  concrete. Machine-checking a convention is cheapest at the point where you have just had
  to follow it by hand.
