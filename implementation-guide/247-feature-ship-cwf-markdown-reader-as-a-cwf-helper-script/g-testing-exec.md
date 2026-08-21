# Ship cwf-markdown-reader as a CwF helper script - Testing Execution
**Task**: 247 (feature)

## Task Reference
- **Task ID**: internal-247
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/247-ship-cwf-markdown-reader-as-a-cwf-helper-script
- **Template Version**: 2.1

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status

## Test Results

### Suite

```
prove -r t/  →  Files=87, Tests=1386  ·  Result: PASS
.cwf/scripts/cwf-manage validate  →  [CWF] validate: OK
```

`t/cwf-markdown-reader.t` is 11 subtests / ~85 assertions, every fixture built in a
`File::Temp` dir.

### Functional Tests

`prove` cases are grouped by the risk class the plan organised them around, not
re-listed one line per assertion — the assertion names in `t/cwf-markdown-reader.t`
carry the TC numbers.

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---|---|---|---|---|---|
| TC-1 | 3-backtick run vs 4-backtick fence | fence stays open | stays open | PASS | **failed first** against pristine |
| TC-2 | tilde fence | headings inside ignored | ignored | PASS | passed against pristine too — see below |
| TC-3 | unclosed fence | runs to EOF | runs to EOF | PASS | passed against pristine |
| TC-4 | 4-space-indented fence | does not open a fence | does not open | PASS | passed against pristine |
| TC-5 | `#` inside frontmatter | not a heading | not a heading | PASS | **failed first** |
| TC-6 | closing run shorter than opener | does not close | does not close | PASS | passed against pristine *by accident* — see below |
| TC-7 | U+00A0 after a fence line | does not close | does not close | PASS | **failed first**; the `/a` case |
| TC-7a–d | CRLF: fences, frontmatter, `--exact` | parse as LF | parse as LF | PASS | new — from the changeset review |
| TC-8–11 | trailing `#` run, `#foo`, indent 3 vs 4, 6 vs 7 hashes | per CommonMark | per CommonMark | PASS | |
| TC-12–14 | empty file, no headings, duplicate names | exit 1 / exit 1 / both emitted | as expected | PASS | TC-12/13 **failed first** (pristine returned 0) |
| TC-15 | directory as path | exit 2 + diagnostic | exit 2 + diagnostic | PASS | **failed first** — pristine printed nothing at exit 1 |
| TC-16 | mode-0000 file | exit 2 + `cannot open` | as expected | PASS | skipped as root |
| TC-17 | invalid UTF-8 in a file | exit 2, exactly one stderr line | as expected | PASS | **failed first** |
| TC-17a | file ending mid-character | exit 2, one stderr line | as expected | PASS | new — from the changeset review |
| TC-18 | invalid UTF-8 on stdin | identical to TC-17 | identical | PASS | **failed first** |
| TC-19–20 | non-ASCII title via `@ARGV`; round-trip to stdout | matches / round-trips | as expected | PASS | AC6, the Task 137 trap |
| TC-21 | unknown option; unknown command | exit 2 + stderr | as expected | PASS | |
| TC-22 | `--` terminator, file named `-n` | read as a file | read as a file | PASS | |
| TC-23 | bare `-` | reads stdin | reads stdin | PASS | |
| TC-24 | malformed `-n` spec | exit 2 | exit 2 | PASS | |
| TC-24a | `--level=2` | accepted, selects level 2 | as expected | PASS | **failed first** — pristine rejected it |
| TC-24b | `--exac` | rejected | rejected | PASS | `no_auto_abbrev` |
| TC-24c | `--Exact` | rejected | rejected | PASS | `no_ignore_case` |
| TC-24d | `POSIXLY_CORRECT` set vs unset | identical result | identical | PASS | the `permute` pin |
| TC-25–28 | multi-file grouping, single-file bare, partial failure, frontmatter | per contract | per contract | PASS | TC-27 **failed first** — pristine emitted partial output |
| TC-29 | `--help`, `--usage`, `--man` | 0 / 0 / 2 | 0 / 0 / 2 | PASS | `--man` deliberately absent |
| TC-30 | `--version` | names program + provenance path | as expected | PASS | **failed first** |
| TC-30a | write to a closed stdout | non-zero exit | non-zero | PASS | new — from the changeset review |
| TC-31 | `podchecker` | 0 errors | 0 errors | PASS | **failed first** (no POD) |
| TC-32 | no process execution via help paths | no marker file | no marker | PASS | `PATH` poisoned with fake `perldoc`/`pod2text`/`more`/`less`/`cat`, `PAGER=perldoc` |
| TC-33 | pathological input against the tool's **own** title/fence patterns | completes promptly | < 10 s | PASS | 60k trailing spaces, 5k-backtick run. **Does not discharge the accepted `--title-pcre` risk** — a caller-supplied pattern has no runtime bound and no test, by design per D8(e) |
| TC-31a | every accepted option documented, and vice versa | both directions agree | agree | PASS | new — found `--json` undocumented on first run |
| TC-34 | every non-zero exit writes ≥ 1 stderr line | none silent | none silent | PASS | asserted centrally, so no case can forget |

**Two honest notes on the failed-first evidence** (recorded in full in
`f-implementation-exec.md` Step 2):

- TC-2, TC-3 and TC-4 **passed against the pristine copy**. Its opener,
  `/^\s{0,3}(`|~)\1{2,}/`, already tracked the fence character and already bounded the
  indent. The "any indent opens a fence" defect belongs to `CWF::MarkdownParser` and
  `security-review-classify`, not to the origin reader, and the record now says so.
- TC-6 passed against the pristine copy **by accident**: its closing pattern requires
  `{3,}` and the fixture's short run is two backticks, so it fell below that floor
  rather than being rejected on length. TC-1 is the case that actually exercises the
  length rule, and TC-1 failed.

### Non-Functional Tests

| Test ID | Test Case | Expected | Actual | Status |
|---|---|---|---|---|
| TC-30/31 (plan) | FR7 security audit recorded, incl. transitive module enumeration | recorded clean | recorded, **no findings** | PASS |
| TC-32/33 (plan) | four hash entries handled; validate clean; **red on mutation** | red then clean | demonstrated — see below | PASS |
| TC-34 (plan) | derived settings entry present | present | present (`--dry-run`) | PARTIAL |
| TC-35 (plan) | repo-wide grep reconciled against exclusions | reconciled | reconciled | PASS |
| TC-36 (plan) | regression zero-delta — no existing test changes behaviour | zero delta | zero delta | PASS |

**TC-32/33 — red-on-mutation demonstrated, not assumed.** A gate that has only ever
been seen green is not evidence. Appending one byte to the helper:

```
[SECURITY] .../cwf-markdown-reader
  Field:    permissions      Actual: 0700   Expected: 0500
[SECURITY] .../cwf-markdown-reader
  Field:    sha256           Actual: fea85028…   Expected: a71afa81…
[CWF] 2 violation(s) found.
```

Both dimensions fire independently. Restored with `git checkout --` and `chmod 0500`;
`validate` → OK. The digest was **not** recomputed to silence it.

**TC-36 — zero delta confirmed.** `git diff --stat dc16f55..HEAD -- t/` shows exactly
one file, `t/cwf-markdown-reader.t`, 550 insertions, 0 deletions. No existing test
changed behaviour, which is the assertion that matters here because D1 chose not to
touch shared code — a changed existing test would mean the scope boundary leaked.

**TC-34 is PARTIAL, deliberately.** `--dry-run` confirms the derivation emits exactly
one new entry and that it is the reader's. It does **not** exercise the merge-and-write,
which is the half that failed in this environment (`.claude/settings.json` is a sandbox
bind mount; the rename fails `Device or resource busy`). The output-level rule exists
because a correct derivation can still emit a wrong artefact, so recording this as a
clean pass would invert its own rationale. Re-run in a session without the bind mount.

### Deferred cases from e-testing-plan.md

**TC-37 — degradation, helper absent.** Helper moved aside; invoking it exits **127**
with `No such file or directory` on stderr, under both `bash` and `sh`. Restored.

**TC-38 — degradation, helper non-executable.** `chmod 0000`; invoking it exits **126**
with `Permission denied`. Restored to `0500`; `cwf-manage validate` → OK, no permission
drift left behind.

Together these give the caller-observable ladder the FR5 rule depends on:

| Condition | Exit |
|---|---|
| nothing matched — a documented, trustworthy absence | 1 |
| usage error; an argument that is not valid UTF-8; or a file that could not be opened/read/decoded | 2 |
| helper not executable | 126 |
| helper absent | 127 |

The rule the changeset writes into six caller docs — "fall back to `Read` on anything
other than *nothing matched*, and never read a failure as an empty section" — is
therefore decidable from the exit status alone. **This is exactly where the review found
the one real hole**, and it is worth recording as the finding that testing did *not*
catch on its own: a CRLF file made a real heading unreachable and reported it as exit 1,
the one status in this table a caller is told it may trust. Fixed in `f`; TC-7a–d guard
it now.

**TC-39 — fresh session.** **Not executed. Cannot be, from here.** Agent definitions,
skills and session-start guidance load at session start, so the Step 6 retarget edits
are not observable in the session that made them. A negative result in the authoring
session would be a cache artefact, not a defect — a misreading that has cost this
project time before, which is why the plan pinned the procedure rather than leaving it
to discretion. **Owner action**: in a new session, confirm an agent reaches for the
helper by its new path.

## Test Failures

No test is failing at the close of this phase. Two failures occurred during it, both
real and both fixed rather than adjusted around:

1. **`t/cwf-manage-fix-security.t` TC-8, nine subtests** — nine `.claude/agents/*.md`
   at `0400` against a recorded floor of `0444`. Pre-existing drift, dated 17 Aug, none
   of the nine touched by this task. `cwf-manage validate` cannot see it, because
   recorded modes are an upper bound there and `0400` is *less* permissive; TC-8 asserts
   the floor. Restored by hand — `fix-security` computes `actual & recorded` and cannot
   raise a bit, so the fix-on-sight mechanism could not have performed this repair.
2. **Four test files failing on `git clone` errors** — `cwf-manage-fix-security.t`,
   both `cwf-manage-update-*.t`, `version-records-commit-sha.t`. The message
   (`Failed to clone file:///tmp/…`) reads as environmental, and writing it off as
   sandbox noise was the tempting move. It was not: the helper was sitting at `0700`
   from editing, above its recorded `0500` ceiling, so `validate` failed inside every
   cloned install. Restoring the mode and refreshing the digest turned all four green.
   Recorded because the misdiagnosis was one step away and would have shipped a red gate
   as "known environmental".

## Coverage Report

Against the plan's targets:

- **Critical paths — 100%.** All seven fence cases, plus CRLF as an eighth the plan did
  not anticipate. All three documented exit statuses, plus 126/127 for the degradation
  ladder. Every path that could emit empty-output-at-success is now covered: directory
  read (TC-15), invalid UTF-8 by file and by stdin (TC-17/18), truncated trailing
  multibyte (TC-17a), partial multi-file failure (TC-27), and a failed stdout write
  (TC-30a). The last two of those did not exist in the plan; both came out of the
  changeset review, and both were the same defect class the plan named.
- **Edge cases — enumerated, not sampled.** The degenerate and encoding cases are a
  closed list with named outcomes, executed as such.
- **Regression — zero delta.** Confirmed above.
- **No percentage target**, per the plan. Line coverage on a ~600-line filter would be
  satisfied by the happy path of each subcommand and would say nothing about the three
  risk classes.

## Changeset Reviews

Two reviewers, launched in parallel on the doc-scoped changeset. Verdicts taken from
disk via `security-review-classify --dir … --phase testing-exec --expect security,best-practice`.

### Security Review

**State**: findings

`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-247/security-review-output-testing-exec.out`

### Best-Practice Review

**State**: findings

`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-247/best-practice-review-output-testing-exec.out`

Reduction line: `reduction: present`.

### Changeset Review — Code (Deferred)

**State**: deferred

```
cap exceeded: 1266 production lines > 1000
```

**The same bytes are now deferred at both exec phases.** That is worth stating plainly
rather than as a repeated footnote: the vendored ~600-line helper has reached no
reviewer at any phase, and `security-review.md` § "Deferred code review (over-cap)" is
explicit that the remedy is a smaller changeset — a second deferral of the *same* code
is precisely the case that remedy exists to prevent. FR7 states the stake correctly:
hash registration is CwF **vouching** for a file, while a clean `validate` proves only
that the bytes are unchanged since registration, never that they are benign. The
vouching currently rests on the implementer's own Step 4 audit and on the two doc-scoped
reviews that read that audit's *record* rather than its subject.

**Owner decision** (carried, not taken here): split the code out for a dedicated pass
before merge, or accept a vendoring event that shipped unreviewed. AC7 stays recorded
**deferred**, not discharged.

### Manual security review of the deferred code half

Run at the owner's instruction, after both automated deferrals. A full line-by-line read
of the shipped helper, with the load-bearing claims probed rather than reasoned about.
The full record is in `.cwf/docs/reference/cwf-markdown-reader.md` § "Second pass".

**It found two defects the static Step 4 audit had missed**, which is the point worth
recording: the first pass was a token-level search for dangerous constructs, and both of
these are the *absence* of something rather than the presence of it — a class that kind
of audit cannot see.

1. **`json_string` emitted invalid JSON.** It escaped `"`, `\`, `\n`, `\t`, `\r` and
   stopped there; RFC 8259 requires every character below U+0020. A heading containing
   ESC/BEL/backspace was emitted raw, and core `JSON::PP` rejects the document
   (`invalid character 0x1B`). The input to that routine is heading text and filenames —
   content from the file being read — so it also passed terminal escape sequences
   through a channel that advertises itself as data. Fixed; TC-40/41 assert a strict
   parser accepts the output and that titles round-trip unchanged.
2. **`@ARGV` was decoded leniently while files were decoded strictly.** `decode_utf8`
   with no CHECK substitutes U+FFFD silently, so a non-UTF-8 `title` argument became a
   different string, matched nothing, and reported exit 1 — *"nothing matched"*. That is
   the failure-disguised-as-absence class this entire task is built against, surviving
   in the one place nobody had looked. Fixed to match `read_file`; TC-42 asserts exit 2
   with a diagnostic, and carries a control case so the assertion is about the bytes
   rather than some other usage error.

Three claims were probed and **held**:

- **`--title-pcre` cannot execute code.** Both `(?{ system(...) })` and the deferred
  `(??{ ... })` form are refused at compile time (*"Eval-group not allowed at runtime"*),
  caught by the block `eval`, reported as exit 2; neither created its marker file. This
  is the claim the whole D8(e) disposition rests on, so it is now measured.
- **No false "cannot read".** `$!`-after-readline is the classic Perl footgun, so it was
  exercised across every tracked `.md` in the repo — 1.5 MB of output, zero spurious
  read or decode errors. Theoretical, not observed.
- The static findings — no exec, no writes, no network, three-argument opens only, no
  `$0`/`@INC` manipulation — re-confirmed against current bytes.

**This does not replace the deferred review.** It was performed by the author of the
code, so it lacks exactly the independence the changeset reviewer would have brought.
Stronger than nothing; weaker than what was skipped. The split-or-accept decision above
still stands.

Also corrected: the reference doc's audit section said **"Outcome: no findings"**, which
stopped being true the moment this pass found two. It now records both passes separately
rather than carrying a clean verdict that the second pass contradicts.

### What was applied

1. **The FR7 audit record omitted `network`** (security #2). AC7 enumerates the audit
   surfaces and names network among them; the record covered every other item and
   silently dropped that one, so the tick stood against a shorter list than the
   criterion. Verified clean before recording it — no `Socket`/`IO::Socket`/`LWP`/
   `HTTP::*`/`connect`/`inet_*` token in the helper or in any of the four modules it
   `use`s — and added as an explicit bullet. This mattered more than a normal record
   fix because the audit record is the only artefact standing in for the deferred review.
2. **The reference doc is now hash-registered** (security #3). It carries the vouching
   statement *and* the rule that bounds an accepted risk ("no agent-facing instruction
   may construct `--title-pcre` from `{arguments}`…"). `cwf-manage validate` is
   allowlist-based, so an unregistered file is invisible to it: that sentence could have
   been deleted with no integrity signal at all. Registration under `.cwf/docs/` is
   selective rather than blanket, so the doc now states the policy for the new class —
   registered when it carries a security disposition.
3. **POD-vs-parser option-set equivalence is now a gate, not a claim** (best-practice
   #4). NFR2 said generating `--help` from POD makes drift "structurally impossible".
   True of the help *text*; false of the option *set*, which is two hand-maintained
   lists in one file. TC-31a asserts both directions and then actually invokes every
   documented option. **It found real drift on its first run**: `--json` was accepted by
   `sections` and had no `=item` anywhere in the POD. Documented.
4. **`t/validate-perl-conventions.t`'s gate now checks `use strict` / `use warnings`**
   (best-practice #1). The checker verified `use utf8;`, the shebang and `-z`, while its
   own remediation string told authors to add the pragma *"after `use strict; use
   warnings;`"* — presupposing a preamble nothing inspected. That gap bites hardest on
   exactly this task's shape, a file vendored from outside the repo where preamble
   discipline is an assumption rather than an inheritance. Two regexes, and TC-U2c shows
   them firing (each rule alone, and a bare `package` failing all three).
5. **ReDoS wording tightened** (security #5) — see the note under TC-33 below.

### Adjudicated to the backlog, not done here

- **`Devel::Cover` as a discovery instrument** (best-practice #2). The argument lands:
  this phase claims "critical paths — 100%" with no instrument, and the two defects that
  most justify the claim being doubted — CRLF and the truncated trailing character — were
  found by a *reviewer reading the code*, not by the enumeration. But `Devel::Cover` is
  non-core, so it is a maintainer-side tool and a separate decision.
- **`Perl::Critic` under `xt/` for the FR7 surfaces** (best-practice #3). Also correct in
  principle, and the reviewer identified the sharpest evidence: the audit record has to
  argue *in prose* why five literal backticks are not the backtick operator, which is a
  PPI parse performed by eye. `--theme "security || certrec || certrule"` would make the
  audit re-runnable instead of one-shot. Non-core, so `xt/` — a backlog item.
- **Mutating the live helper for the integrity demos** (security #4). TC-32/33/37/38 all
  mutate the registered file in the working tree and restore by hand, unlike
  `t/cwf-markdown-reader.t`, which builds every fixture in `File::Temp`. The sharp edge
  is TC-38: a helper left at `0000` is *less* permissive than recorded, and this task
  documented at length — via the nine drifted agent files — that `validate` cannot see a
  below-recorded mode. So the post-test `validate → OK` does **not** evidence TC-38's
  cleanup; it would print OK either way. Safe here because the end state was confirmed
  directly (`0500`, digest matching), but the recipe should not be copied without that
  check. Better shape: run red-on-mutation against a throwaway clone, as the
  `cwf-manage update` tests already do, or guard the mutation with an `END` restore.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None. Two items carried to the owner: TC-39 (fresh session) and TC-34's
write-path half.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Suite green (87 files, 1386 tests); `cwf-manage validate` OK; integrity gate shown red
on mutation and clean on restore; degradation ladder measured at 1/2/126/127. One
pre-existing permission drift found and fixed. TC-39 cannot execute from the authoring
session; TC-34 is partial by environment.

## Lessons Learned
*To be captured during retrospective*
