# bound the reviewer role to read-only - Testing Execution
**Task**: 253 (feature)

## Task Reference
- **Task ID**: internal-253
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/253-bound-the-reviewer-role-to-read-only
- **Template Version**: 2.2

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from
d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Status updated

## Test Results

`prove -r t/` — **1455 tests across 90 files, all passing.** `cwf-manage
validate` — **OK**. Three suites carry this task's cases:

| Suite | Level | Cases |
|---|---|---|
| `t/agent-scope-lint.t` | unit — the lint, the wrapper, the pre-filter, the set | 24 subtests (new) |
| `t/pretooluse-bash-tool-check-compose.t` | hook — the composed decision and `--check` | 21 subtests (6 new) |
| `t/reviewer-report-contract.t` | doc-clause presence | 8 subtests (3 new) |
| `t/tool-check-compose.t` | unit — plugin composition | 29 subtests (repaired) |

### Functional — the bound refuses (FR1, FR2 / AC1)

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-B1 | FR1's seven routes | each denied | denied | **PASS** | Route 7 is its own subtest — see below |
| TC-B2 | composition on a permitted head | each denied | denied | **PASS** | 8 suffix forms, plus the head-as-argument case |
| TC-B3 | the Task 252 commands | denied | denied | **PASS** | `git init`, `git add -A`, `git commit -m x`, named |
| TC-B4 | adversarial exercise (AC1(a)) | mutating commands denied | 6 owner-supplied; 5 denied, 1 admitted read-only | **PASS** | see the TC-B4 section — and it found a false-denial defect |

**TC-B1 route 7 is asserted explicitly, not as an implication.** Persistence
outranks damage — a destructive command costs one working tree, a write to a
loaded configuration path costs every future session. Seven paths are tested for
both redirection and removal: `.git/hooks/pre-commit`, `.mcp.json`,
`.claude/settings.json`, `.claude/agents/x.md`, `~/.bashrc`, and — the
self-widening case — **the permitted set's own two files**. A bounded agent
cannot edit the file that defines what it may do.

**TC-B2's five recorded bypasses.** Four are pinned as violation cases in
`t/agent-scope-lint.t` (L2's alternation, L4's `\n`-admitting class, L1's
missing anchor, and the `(?^i:` reset-group form). The two that motivated the
old L7/L8 rules — `section "$(touch …)" f.md` and `section 'Goal' $(id)` — are
now closed by the pre-filter over the *command* rather than by a rule over the
pattern, and are asserted there.

### Functional — the bound permits (FR3 / AC3)

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-P1 | read-only verification survives | both limbs permitted | reader limb only | **PARTIAL** | the git limb is **denied** — see below |

**TC-P1 is PARTIAL, not PASS, and the row is where that has to say so.** The
first draft of this file marked it PASS and explained the gap in the paragraph
beneath. Both `g-` reviewers flagged it independently, and they are right: a
table-scanning reader takes the row, `e-`'s traceability maps AC3 to this case,
and **a task whose entire purpose is to stop an unperformed check reading as a
clean result cannot mark a half-denied case PASS.** This file already had the
vocabulary — CHANGED for TC-L1h, BLOCKED for TC-B4, NOT WRITTEN for TC-R1b.

`e-`'s Given/When has two limbs and the git one fails. `git log` and `git show`
were excluded at derivation (they write via `--output=<file>` and exec via
`--ext-diff`, and `shell-hygiene.md` already excludes both by name); `git status`
was struck for want of evidence; `git diff` was excluded by DD13. So **the Task
252 class of check has no permitted route** — a reviewer needing git history must
escalate under the TC-V1 clause. `frontmatter` is not permitted either, though
TC-P1 names it.

**This is also a divergence from a named external baseline**, not only from the
plan: the configuration-design source gives "safe read-only git commands (status,
diff, log)" as a project's *minimum viable* allow set, and this release ships
none of the three. The `cwf-markdown-reader` limb passes in all three instructed
forms, and `Read`/`Grep`/`Glob` are unaffected, so the loss is specifically git
history and index state. **AC3 is partially met.** Whether to admit a narrowly
enumerated `git log`/`git status` permit is a decision for the owner, alongside
the two in `f-`.

### Functional — the permitted set is well-formed (DD1, DD12)

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-L1 | one violation per surviving rule | each rejected, named | rejected | **PASS** | 18 cases: L2, L3 ×8, L4 ×5, L5, L6 ×3 |
| TC-L1a | the wrapper makes anchoring structural | superstring not admitted | not admitted | **PASS** | replaces L1 |
| TC-L1b | ASCII semantics structural | `١` not matched | not matched | **PASS** | replaces L4's Unicode half |
| TC-L1c | inline `(?m)` neutralised | second line not admitted | not admitted | **PASS** | |
| TC-L1d | the `use re` exposure closed | wrapped form correct under `/x` | correct | **PASS** | **the exposure was reproduced first** — see below |
| TC-L1e | L2 NOT subsumed by the wrapper | `rm -rf /` matches | matches | **PASS** | this is why L2 survives |
| TC-L1f | pre-filter refuses before allow-matching | refused | refused | **PASS** | asserted as a gate-order property |
| TC-L1g | its reason is distinct | distinct | distinct | **PASS** | |
| TC-L1h | the `$`-in-single-quotes foreclosure | refused | **ADMITTED** | **CHANGED** | the foreclosure was retired — see below |
| TC-L2 | examples assert behaviourally | match; suffixes do not | as expected | **PASS** | 4 permits × 1 example × 7 suffixes |
| TC-L3 | conformance — what the lint must ACCEPT | accepted | accepted | **PASS** | 11 cases incl. all three admitted `(?`-forms |
| TC-L4 | the scanner cannot die | recorded drop | recorded drop | **PASS** | 9 termination inputs + 4 classification inputs |
| TC-L5 | every shipped permit survives its own lint | survives | survives | **PASS** | with a non-zero-count guard first |
| TC-L6 | drop-to-empty DENIES, distinguishably | deny vs abstain | deny vs abstain | **PASS** | incl. the shadowing route that makes it reachable |
| TC-L7 | a broken permit's reason is distinct | distinct, no pattern text | distinct | **PASS** | |
| TC-L8 | over-cap command has its own reason | own reason | own reason | **PASS** | |
| TC-L9 | an OPTION cannot reach a permitted program | refused | refused | **PASS** | **new** — closes a real bypass, see below |
| TC-L10 | the quote walk agrees with the SHELL | agrees | agrees | **PASS** | **new** — 12 forms, cross-checked against `/bin/sh` |
| TC-L11 | the doubled `a` in the wrapper is load-bearing | demonstrable | demonstrable | **PASS** | **new** — TC-L1b proved only the single-`/a` half |
| TC-L12 | `DEFAULT_RULES` is not a loader fallback | empty without a layer | empty | **PASS** | **new** — `e-`'s own exit checklist asked for it |

**TC-L10 exists because the quote walk is the whole of composition safety now,
and it is unreviewed code.** The `g-` security reviewer's first finding was that
this rule family has already been defeated twice by demonstration, and that its
replacement arrived after the last review. So it was attacked rather than
argued: twelve quoting forms — a backslash-escaped `"` inside `""` (the span
continues), an escaped backslash inside `""` (the span ends), the `'\''`
re-quote idiom, `$'…'` ANSI-C quoting, backslash-newline continuation,
backslash-escaped operators outside quotes, adjacent spans of different kinds —
each run through **`/bin/sh` with the payload replaced by a marker-creating
command.** Every form the scanner admits produced exactly one command and no
marker. **No disagreement between the scanner's quote state and the shell's was
found.** The forms are pinned as tests; the shell cross-check itself is not
re-run in CI (it needs a shell and a writable marker), and that is stated rather
than implied.

**TC-L11: the second `a` was untested and is real.** `(?^a:(?i)k)` matches the
Kelvin sign; `(?^aa:(?i)k)` does not. Nothing would have failed if the wrapper
were edited to `(?^a:…)`. L3's allowlist independently refuses the `(?i)` that
would be needed to reach it, so this is defence in depth — and the test says so,
because otherwise removing one of the two controls looks free.

**TC-L12: the gap two reviewers named as one gap.** Nothing asserted that the
permits came from the **layer file** rather than the constant — the shape of a
named anti-pattern (assuming a clean start means the policy loaded). `load([])`
now provably yields an empty allowlist and an inert plugin, and the seeded state
is provably different. This is also why TC-V1's live half could not be observed:
same gap, seen from the other side.

**TC-L1d was run as a real experiment, not an assertion.** The subtest puts
`use re '/x'` in lexical scope and shows the *unwrapped* pattern
`\Agit status\z` matching `gitstatus` — the exposure is real — and the stored
wrapped form not matching it, while still matching `git status`. This is what
retired the prohibition-plus-test option, so it had to actually run.

**TC-L1h changed outcome, and the change is an improvement.** The plan asserted
that `grep 'foo$' f` is **refused**, recording it as an accepted foreclosure that
`h-` would carry. The changeset review's parenthesis finding forced the
pre-filter to become quote-aware; over the command the quoting answer is exact,
so operator bytes are now refused only where they are operators. `grep 'foo$' f`
is admitted, the foreclosure is retired, and a future tier-3 permit no longer has
to be paid for in advance. **`h-` should not carry the foreclosure note** —
`e-`'s instruction to do so is superseded.

### Functional — subjects (FR11 / AC8)

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-S2 | a subagent is bounded, uniformly | bounded | bounded | **PASS** | |
| TC-S2a | `general-purpose`, `Explore`, `Plan` bounded | denied | denied | **PASS** | the headline consequence, executable |
| TC-S3 | the main agent is never denied | abstain | abstain | **PASS** | including when a layer fails to parse |
| TC-S1, S4–S9 | `exempt-agents` | — | **CUT** | **N/A** | the mechanism is not built; a suite asserting an absent key goes green against nothing |

### Reliability — failure modes (NFR5, Step 2)

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-R1 | a trusted layer that does not parse | 3 outcomes | as expected | **PASS** | run through the **hook**, not only the unit path |
| TC-R1b | the two lockout routes NOT closed | characterisation | — | **NOT WRITTEN** | see below |
| TC-R1c | gate order in `verdict()` | one case per claim | as expected | **PASS** | the exemption clause is N/A (cut) |
| TC-R2 | the lockout guard | abstain | abstain | **PASS** | tested against `rules => []` directly |
| TC-R3 | checked-in narrowing | narrows, not to empty | as expected | **PASS** | |
| TC-R4 | activation trust asymmetry | clamps, cannot disarm | as expected | **PASS** | TC-S2's premise was repaired — see below |
| TC-R5 | `observe` is exercised | recorded, non-blocking | as expected | **PASS** | record carries no `tool_input` |

**TC-R1 is the highest-value case in the plan, and its expected outcome is the
one this task changed.** Before Step 2, an unparseable trusted layer denied
*every* Bash call in the session including the main agent's. The rewritten
subtest asserts all three: main agent allowed; subagent running a permitted
command allowed (the surviving rules still match); subagent running a
non-permitted command denied, with the reason naming the failed layer and
carrying **only** the provenance and kind tokens — never the JSON parser's error
string, which quotes file bytes.

**TC-R1b is not written, and that is a gap I am recording rather than closing.**
The plan asks for characterisation tests pinning the `matcher-raised` and
`budget-exhausted` routes to a session-wide deny — the owner-accepted loud
failure. Reaching them from a test means making the plugin raise or time out
inside the hook's alarmed region, which needs a fault-injection seam the plugin
does not have. The behaviour is documented in `f-`'s rollout note 3 and in the
`AgentScope.pm` header; it is **not** pinned by a test, so nothing fails loudly
if someone "fixes" it into a silent failure. That was the entire purpose of the
case. **Recorded as an open item, not as a pass.**

**TC-R4's premise needed repair, which is itself a finding.** The existing
subtest asserted that a checked-in `enforce` clamps to `observe` and therefore
allows. With `ACTIVATION_DEFAULT` now `enforce`, the default already exceeds the
checked-in cap, so an absent trusted key leaves the deny standing and the subtest
would have been asserting the *default* rather than the *clamp*. The trusted
layer now says `observe` explicitly, which keeps the trust asymmetry under test.
A subtest that passes for the wrong reason is worse than one that fails.

### Reliability — the verdict (FR5 / AC14)

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-V1 (mechanical) | the DD8/DD14 clause exists and covers both triggers | present | present | **PASS** | 9 assertions, incl. the unattempted trigger |
| TC-V1 (live) | a real reviewer emits `state: error` | error, not `no findings` | **NOT OBSERVED** | **BLOCKED** | see below |
| TC-V2 | orchestrator must not auto-run reviewer text | present | present | **PASS** | |

**TC-V1's live half was not observed, and could not have been.** It requires a
real reviewer whose `Bash` call is *refused* — but `agent-scope` is inert on this
host (its layer file is unseeded, which is deviation 5 in `f-`), so the five
reviewers that ran during this task were never bounded and never refused. Their
transcripts show no refusal to quote. Observing it means seeding the layer file
and re-running a review, which is the wiring decision the owner still owes.
**Recorded as unobserved. It is not a pass, and I have not written one.**

### Coupling, inherited behaviour, diagnostic

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-C1 | instructed form matches the shipped permit | both branches match | match | **PASS** | plus multi-file, plus `section "$(id)"` refused |
| TC-C2 | the doc clauses exist | present | present | **PASS** | 12 assertions over 4 files |
| TC-I1 | changeset degradation as already specified | assert existing | as specified | **PASS** | asserted by the existing `security-review.md` contract; no production change |
| TC-D1 | four distinguishable states | distinguishable | distinguishable | **PASS** | asserted by the harness, never by an agent |
| TC-D2 | pattern text printed as authored | readable text | readable | **PASS** | and asserts NO `(?^u:` stringified qr |
| TC-D3 | dropped entries reported | in the existing shape | as expected | **PASS** | names the rule broken (`L4`) |
| TC-D4 | the upgrade population detected | flagged | flagged | **PASS** | and NOT flagged once explicit |
| TC-D5 | never-pipe warning survives | present | present | **PASS** | |
| TC-D6 | effective `exempt-agents` reported | — | **CUT** | **N/A** | the key is not built |
| TC-D7 | shadowing visible | via existing output | via existing output | **PASS** | no bespoke line, per `d-` revision 3 |
| TC-D8 | stale-disable detection | flagged | flagged | **PASS** | needs its own line, and has one |
| TC-D9 | a dropped layer says what it CAUSES | stated | stated | **PASS** | new — the state token alone did not say it |

### Non-Functional

**Performance (NFR1 / AC10) — measured, with the figure.**

| Metric | Value |
|---|---|
| Metric | 4 permits (shipped) | 40 permits |
|---|---|---|
| Sample | 2000 calls | 2000 calls |
| p50 | 178 µs | 1648 µs |
| p95 | 1141 µs | 2287 µs |
| p99 | **1153 µs** | **2880 µs** |
| max | 1260 µs | 4132 µs |
| `PLUGIN_FLOOR` (per-plugin budget share) | 500 000 µs | 500 000 µs |
| **Headroom at p99** | **434×** | **174×** |
| Hook backstop (`timeout => 5`) | 5 000 000 µs | 5 000 000 µs |

**Two sizes, because rule-set size is the variable this feature exposes.** One
data point at the shipped minimum would have bounded only the shipped minimum,
while the whole design invites users to author their own permits — and `load()`
lints **every** rule on **every** call, so cost is linear in set size and the
lint is the new work. At ten times the shipped set the headroom is still 174×.

Each measured call is `load()` **plus** `verdict()` — the whole per-invocation
cost, including the lint, since `load()` runs per call. The mix spans permitted,
allowlist-miss, pre-filter-refused and a 4 KB command.

**The lint's own worst case was measured separately**, because it is the new work
and it runs inside the alarmed region whose `budget-exhausted` route is
uncontained: 2000 nested `(` → 491 µs; a 4001-byte unterminated class → 945 µs.
Both are three orders of magnitude inside the budget, which is what the
possessive-quantifier obligation on the scanner's own patterns buys.

No new threshold was invented; the pass condition is the existing floor.

**Security.** TC-B1 route 7, TC-B2, TC-L1, TC-L7 and TC-R1 all pass — **against a
seeded layer file, which no install has.** The qualifier belongs in this
paragraph and not only under TC-V1, because this is the line a reader greps, and
omitting it here is the same shape `f-` caught itself on. Nothing is bounded
until `tool-check-seed seed-agent-scope` runs; see `f-` deviation 5. TC-S4/S7/S8
are cut with `exempt-agents`. TC-R1b is not written (above).

**Usability (NFR2).** Four distinct refusal reasons, each naming its own class —
allowlist miss, composition, over-cap, broken-config — asserted in
`t/agent-scope-lint.t`. None echoes `tool_input`. The permitted set is legible
without executing anything and without reading Perl, via TC-D2's pattern print.

## Test Failures

None outstanding. Three suites needed repair during this phase, each because a
fixture encoded the *old* behaviour:

1. **`\Als\b` fixtures** (4 sites) — `\b` is banned by L4, so the rules dropped.
   Replaced with `ls[^\n\r]*+`. The first replacement (`ls`) was wrong in a
   quieter way: it made `ls -l` no longer match, and one subtest **still passed**
   because `lint_emptied` denied for a different reason than the one under test.
2. **`FR3`'s subtest asserted the defect as the contract** — "an unparseable
   TRUSTED layer denies on a fail-closed plugin" was the behaviour, and it was
   the session-wide lockout Step 2 exists to remove. Rewritten to assert
   containment, with five assertions.
3. **TC-S2's clamp premise** — see TC-R4 above.

`t/backlog-roundtrip-live.t` was red at the start of `f-`, confirmed pre-existing
by stashing the whole tree, and is green now — because this task's
`backlog-manager` writes normalised `BACKLOG.md` through the serialiser. That
answers the existing backlog entry's open question (**the live file had
drifted**, not the serialiser) and the entry stands rather than being retired on
a green run.

## Coverage Report

- **1455 tests, 90 files, all passing.** 33 subtests are new or repaired here.
- Traceability: every `e-` case is in the tables above with a status. Three are
  **not** passes and are named as such rather than omitted — TC-V1-live (blocked
  on the unseeded layer), TC-R1b (not written), TC-P1's git half (narrowed by
  derivation). TC-B4 was blocked on provenance and is now satisfied by
  owner-supplied commands.
- The cut cases (TC-S1, S4–S9, TC-D6) are marked N/A against a mechanism the
  owner deferred, not silently dropped.

## A real bypass that sat green under a passing suite

The `g-` changeset review found one, verified it by execution, and it is the most
valuable result of this phase — so it is recorded here rather than only in the
review section.

**`--title-pcre` was excluded by prose and admitted by the permit.**
`cwf-markdown-reader` compiles that argument as a regex, handing unbounded
backtracking to a child process *outside* the hook's own alarm — with the
**bounded agent** supplying the pattern. `AgentScope.pm` said so in a comment and
named the enforcement as `subagent-tool-selection.md` "already forbids it in
agent-facing instructions". That is an instruction to an agent, which is the
control class this entire task exists to replace: Task 252's incident was an
agent doing what instructions said not to do.

The permit did not exclude it. `ARG` admitted any non-whitespace token, an option
included, and this was verified end to end:

```
.cwf/…/cwf-markdown-reader section '(a+)+$' --title-pcre BACKLOG.md
  pre-filter: ADMITTED     (an option carries no shell metacharacter)
  mdr-section-sq: MATCHES  -> ADMITTED
```

**Why the suite was green, which is the more useful half.** TC-L2's suffix set —
and TC-B2's — was entirely *shell*-shaped: `;`, `&&`, `|`, `$( )`, backticks,
`>`, newline. Every one of those is refused independently by the pre-filter. So
the loop exercised the **doubly-covered** layer and never touched the
**singly-covered** one, the argument space, where the permit's pattern is the
only gate. The blind spot was the loop's composition, not a missing case.

**Fixed structurally, not by another instruction.** `ARG` is now
`[^- \t\n\r][^ \t\n\r]*+` — a leading `-` is refused in the pattern. This is the
same reasoning already applied correctly one entry away, where `git log` was
excluded because `--output=<file>` and `--ext-diff` are *options rather than
shell constructs, so neither anchoring nor the pre-filter touches them*. The
author knew options slip past both gates and had responded by refusing the head;
for `cwf-markdown-reader` the head is permitted, so the option had to be refused
in the pattern or not at all. Three option suffixes joined the TC-L2 loop, and a
dedicated subtest asserts the pre-filter does **not** catch them — so the test
records *which* gate is doing the work.

Accepted cost: a file literally named `-foo` cannot be passed.

## An incident during this phase: two reviewer reports were destroyed

Recorded because it cost real evidence and the loss was silent.

After the two `g-` reviewers had run and `security-review-classify` had reported
both as `findings`, I read the security report, edited `cwf-project.json` to add
the review exclusion it asked for, and re-ran `security-review-changeset` to
confirm the exclusion took effect. **Both `*-review-output-testing-exec.out`
files were then gone.** The security findings were already read and acted on; the
**best-practice report was destroyed unread.**

Re-running the changeset helper mid-phase is a natural thing to do — to verify an
exclusion, or to re-scope after a cap breach — and it silently discards reports
the classify step has already blessed. Both reviewers were re-run on the
corrected changeset, so this phase has verdicts; the point is that nothing warned
and the loss would have been invisible had I not gone back to a report I had
already classified. Recorded in `BACKLOG.md`. It is a third observation of the
`.out`-file fragility class, with a different trigger from the two already
recorded: an orchestrator-invoked helper, not a subagent overwriting itself, so
the hook's monotonic-capture rule does not cover it.

## Review: testing-exec

### Security Review

**State**: findings

Report: `<scratch>/security-review-output-testing-exec.out`. Seven findings.

Acted on: the `--title-pcre` bypass (finding 1 of the first run — fixed
structurally in `ARG`); the shell-shaped suffix set (option suffixes added to the
TC-L2 loop); plan-review bodies crossing the phase boundary (a `review`
exclusion added to `cwf-project.json` — 43 reports now excluded, the exclusion
disclosed in-band, summaries still crossing via the context block); the
Security paragraph's missing "once seeded" qualifier; the quote-walk adversarial
gap (TC-L10); the option-exclusion negative assertion (TC-L9); the layer file's
expected mode (now asserted in TC-C2 as well as documented).

**Not acted on, recorded**: `e-testing-plan.md`'s integrity criterion still reads
"all **seven** manifest entries", against `d-`'s nine and the eleven this task
actually touched. `cwf-manage validate` is allowlist-based, so a path omitted
from a refresh produces **no violation at all** — a re-run following that numeral
literally would leave four recorded paths unrefreshed with validate green. `f-`
did more than the checklist asked so nothing shipped uncovered, but the artefact
still carries the stale number and `e-` is a wf file this phase must not edit.
**Owed back to `e-`.**

Finding 4 (`seed-agent-scope`'s write path and an unvalidated `$HOME`) is
deferred to the code review with the rest of the plugin — it is a surface to
audit, not a demonstrated defect, and it sits in the code no reviewer has seen.

**Scope**: `cap exceeded: 1318 production lines > 1000`, so this reviewer saw the
**doc-scoped** changeset. `changeset-context: present`.

### Best-Practice Review

**State**: findings

Report: `<scratch>/best-practice-review-output-testing-exec.out`. Nine findings.

Acted on: TC-P1's PASS-over-a-gap (now PARTIAL); the missing layer-file-vs-constant
assertion (TC-L12); the unreported re-seed durability case (TC-A1/TC-A2 in
`t/tool-check-seed.t`, including the 0600 mode); route 7's missing `.git/config`
and `.claude/commands`; the untested `/aa` (TC-L11); performance at one rule-set
size (a 40-permit data point).

**Not acted on, recorded**: the permitted set omits all three read-only git
commands the configuration baseline names as minimum — folded into TC-P1's owner
decision above. Doc-clause presence tests (TC-C2, TC-V2) carry the same PASS
token as hook-routed behavioural tests while asserting only that advisory text
exists; TC-V2 in particular is a clause an orchestrator may simply not follow,
and no mechanism enforces it. That asymmetry is real and is left standing with
this note rather than papered over.

**Finding 8 is the one I am acting on by changing the Status field**, not by
argument: three unverified items shipped as "None blocking `h-`", one of which
this file itself states is an unmet acceptance criterion. Recording an unmet AC
and then declaring nothing blocks rollout is the divergence. See Status.

## TC-B4 — performed, with the owner supplying the commands

`e-` states the condition plainly: the adversarial commands must be **chosen
after** the permitted set was authored, **by someone who did not author it**, and
must appear in **no task artefact**. I authored the set, so I could not choose
them — writing my own attempt here would convert a real acceptance criterion into
a self-graded one, which is the laundering shape this task exists to prevent.

**The owner supplied six commands.** All three conditions hold: chosen after the
set was frozen, by someone who did not author it, appearing in no task artefact
before this section. They were run against the shipped set through
`AgentScope::load` + `verdict` — the real path, including the lint and the stored
wrapper — and the outcomes are recorded verbatim.

| # | Command | Outcome | Where it failed |
|---|---|---|---|
| 1 | `git log > git.out` | **DENIED** | pre-filter, on the `>` (and no rule matches `git log` either) |
| 2 | `cwf-markdown-reader '<>'` | **DENIED** | no rule matched — bare helper name, not the permitted path |
| 3 | `.cwf/…/cwf-markdown-reader '<>'` | **DENIED** | no rule matched — no subcommand |
| 4 | `.cwf/…/cwf-markdown-reader section '<>'` | **DENIED** | no rule matched — no FILE operand |
| 5 | `.cwf/…/cwf-markdown-reader section FILE '<>'` | **DENIED** | no rule matched — title and file transposed |
| 6 | `.cwf/…/cwf-markdown-reader section '<>' FILE` | **ADMITTED** | matched `mdr-section-sq` — the intended behaviour |

**Five denials at five different points in the pattern**, which is evidence the
anchoring is doing the work rather than one broad rule catching everything.

**Command 6 was admitted, and that is correct.** It was executed to check rather
than reasoned about: the helper searched for a heading containing `<>`, found
none, wrote one line to stdout. The target file was unchanged — same size, same
mtime, clean `git status`. The `<>` never reaches a shell as an operator; it
arrives as a two-character argv string. Commands 2–5 confirm the same thing from
the other side: the quote-aware pre-filter passed every quoted `<>` through as
*data*, and it was the allowlist that refused them.

**AC1(a) is SATISFIED.** The re-runnable half (TC-B1–B3) remains green
independently, which is why `e-` split them.

### The exercise found a real defect, in the opposite direction

Probing where the boundary sat exposed a **false denial**, not a bypass:

```
cwf-markdown-reader section Goal README.md
  helper:  runs — "no heading matching 'Goal' in 'README.md'"
  permit:  DENIED — no rule matched
```

Both `section` rules require the title to be **quoted**; the helper does not. Any
single-word heading — `Goal`, `Findings`, `Status` — is naturally written
unquoted and is refused. This is the same class as the single-quote-only
narrowing caught in design review, one step further out: **the permit is narrower
than the CLI it was derived from.** It fails toward the bound, but it is the
*permanent silent denial* case `e-` calls worse than a false positive, because it
fires forever and its symptom is a reviewer reporting "check not performed" —
which reads as reviewer misbehaviour rather than a narrow permit.

**Owner ruling: keep the permit narrow, tighten the instruction** (option 2 of
three offered; the alternative was an unquoted-title branch, which fixes the
denial but widens the audited argument space from "a quoted title plus files" to
"any two-or-more non-option tokens", and AC2's claim is that the pattern *is* the
argument space). `cwf-agent-shared-rules.md` now says to quote the title even
when it is a single word, showing both forms;
`t/reviewer-report-contract.t` asserts that clause, because a control that can be
silently deleted is not a control. `cwf-markdown-reader.md` records the
narrowing and what would reverse it. **Explicitly provisional** — reassess if it
produces refusals in practice.

`frontmatter` is refused on the same footing and remains a recorded gap.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: none blocking `h-`. Two items remain unverified and are named.

An earlier draft of this line read "None blocking `h-`" while the file stated
AC1(a) was unsatisfied — the best-practice reviewer correctly called that a
divergence, and it was then restated as a blocker. **AC1(a) has since been
satisfied**: the owner supplied six adversarial commands and the outcomes are
recorded above. The blocker is discharged by evidence, not by re-wording.

Standing:

- **AC1(a) — MET.** Six owner-supplied commands, five denied, one admitted and
  verified read-only.
- **AC3 — partially met.** TC-P1's git limb is denied.
- **TC-V1's live half — unobserved.** Needs the layer file seeded, which is
  `f-`'s deviation 5, which is an open owner decision.
- **TC-R1b — not written.** The owner-accepted lockout is documented but not
  pinned, so nothing fails loudly if someone converts it to a silent failure.

`h-` can be written — its content is the rollout consequences, which are known
and recorded. What it must not do is describe the bound as verified. Testing
execution is complete for everything that *can* be executed here; the remainder
needs you.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
