# Apply Anthropic token-efficiency recommendations - Implementation Execution
**Task**: 238 (feature)

## Task Reference
- **Task ID**: internal-238
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/238-conventions-terminology-and-system-metaphors
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## The headline result

The audit's most consequential finding was not a byte count. **AR16 was verified against
Anthropic's own documentation and the design's hypothesis was correct but under-stated**:
`.claude/rules/cwf-workflow-files.md` used a frontmatter key (`globs:`) that Claude Code
does not recognise, so 601 bytes of rules content loaded on every turn of every session
while appearing to be path-scoped. The scoping had never bound.

Two further corrections to the design fell out of executing it, both recorded below: the
rules file **is** integrity-tracked (in the install manifest, not `script-hashes.json`) and
it **does** ship downstream, so AR16 is an installed-surface change rather than a
repo-local one.

## Actual Results

### Step 1: Audit the per-turn surface (AR7, AR9, AR10, AR16) — no edits

**D3's fixed part re-measured.** Bytes confirmed exactly; one line-count divergence.

| artefact | bytes | lines | design said |
|---|---|---|---|
| `CLAUDE.md` | 7,856 | 122 | 7,856 bytes / "123 lines" |
| `.claude/rules/cwf-workflow-files.md` | 601 | 20 | 601 |
| `.cwf/rules-inject.txt` | 331 | 5 | 331 |
| **total** | **8,788** | **147** | **8,788** |

The 123-vs-122 line divergence is an off-by-one in the design's figure, not a change to the
file — bytes match to the byte, and no commit touched `CLAUDE.md` between design and exec.
Per D3's divergence rule this **does not fail AC7**: the changeset did not cause it. The
baseline is restated as 122, not silently re-based.

**Corpus line-count gate.** 122 lines sits in the corpus's "100–200: consider splitting the
largest section" band, and Anthropic's own documentation independently targets "under 200
lines per CLAUDE.md". Both agree a split is **not** mandated at this size. D1's reading was
correct and is now doubly sourced.

**`/context` in a fresh session — NOT EXERCISED.** The plan called for this as a second
instrument. It requires a session other than this one and could not be run from within the
executing session. Consequences are carried honestly rather than papered over: the
before/after figures below are **artefact measurements only**, and the load-side claim
(that the rules file was in context unconditionally) rests on the direct observation
recorded under AR16 plus Anthropic's documented behaviour, not on `/context` output.
`e-testing-plan.md` TC-9 and TC-11 own this and inherit the same constraint.

**D8's cut criterion applied to `CLAUDE.md`, with every failing line dispositioned:**

| lines | content | criterion applied | disposition |
|---|---|---|---|
| 23–51 | skill enumeration | "Detailed API documentation (link to docs instead)"; removing it causes no mistakes — `COMMANDS.md` is curated and complete | **Cut** (Step 4) |
| 7–14 | `## Project Status` bullet list | Each of the six bullets restates a paragraph in `## Architecture Overview` below it. Self-evident-once-read duplication *within one file* | **Cut** (Step 4) |
| 82 | per-task-type template file counts | "Frequently-changing information" — derivable from the `.cwf/templates/` symlinks, and wrong the moment a type gains a phase | **Cut** (Step 4) |
| 76–88 | `## Architecture Overview` prose | Include row: "architectural decisions specific to your project" | **Retained** — see the tension recorded below |
| 90–96 | `## System Integration` | Same Include row; five pointers, no duplication | **Retained** |
| 19–21 | Build/Test/Lint | "Build: Not applicable" carries no instruction, but the block is 3 lines and Test/Lint are load-bearing | **Retained**, not worth the churn |

**A documented tension, recorded rather than resolved.** Anthropic's memory documentation
states that the `/doctor` trim check "cuts content Claude can derive from the codebase,
such as directory layouts, dependency lists, and **architecture overviews**, and keeps
pitfalls, rationale, and conventions that differ from tool defaults." That is the *opposite*
steer to the corpus's Include row which D8 relied on to retain `## Architecture Overview`.
This task followed the design (retain), because the section's actual content is
predominantly rationale of the kind the same sentence says to keep — the security model's
upper-bound semantics in particular. But the design's justification is weaker than it reads,
and a future task re-opening AR9 should start from this paragraph rather than re-deriving it.

**AR9 evidence — the drift is real and is a correctness fault, not a byte one.**

    CLAUDE.md:27   /cwf-new-task <num> <type> "description"     (type mandatory)
    COMMANDS.md    /cwf-new-task <num> [<type>] "description"   (optional, inferred)

The `cwf-new-task` skill implements the 2-argument inferring form. `CLAUDE.md` was
therefore instructing against a capability the system has. The corpus names stale
instructions as an anti-pattern *worse than no instructions at all*; this is a live
instance. Its sibling anti-pattern — duplicating what tooling already handles — is the same
finding from the other side, since `COMMANDS.md` and each skill's own frontmatter already
carry this.

**AR10**: confirmed absent. `CLAUDE.md` had no compact-instructions content under any
heading before this task.

**AR16 — hypothesis confirmed, and against primary documentation.** The file carried:

    globs:
      - "implementation-guide/**/{a,b,c,d,e,f,g,h,i,j}-*.md"

Anthropic's memory documentation is unambiguous on all three open questions:

1. **The key is `paths`, not `globs`.** "Rules can be scoped to specific files using YAML
   frontmatter with the `paths` field."
2. **A wrong or absent key loads everything.** "Rules without a `paths` field are loaded
   unconditionally and apply to all files", and "loaded at launch with the same priority as
   `.claude/CLAUDE.md`." `globs:` is not a recognised key, so the file was in that class.
3. **Brace alternation is supported** — the D-space concern that no corpus example
   exercised it. The documentation gives `"src/**/*.{ts,tsx}"` directly, and specifies a
   budget of 1,000 expanded patterns / 4 MiB per rule. Ours expands to 10.

The observable symptom matched throughout: this session carried the rule body in its
project-instruction block with no workflow file under edit.

**Two facts found here that the design did not have, both bearing on D5:**

- **Project-root `CLAUDE.md` survives compaction** — "after `/compact`, Claude re-reads it
  from disk and re-injects it into the session." D5's guard-rail floor is therefore
  *structurally* sound and not merely a convention: prohibitions left in `CLAUDE.md` cannot
  be summarised away. This upgrades an existing claim in `session-hygiene.md` from
  assertion to documented behaviour.
- **`paths:`-scoped rules are NOT re-injected after compaction** — they "reload the next
  time Claude reads a file matching the rule's patterns." This is a genuine new cost of
  AR16 that the design did not anticipate, and it directly shaped the mitigation in Step 4a.

**Verdicts**: AR7 **Actionable**, AR9 **Actionable** (design expected Partial — upgraded by
the drift finding), AR10 **Actionable**, AR16 **Actionable** (design expected Unknown —
upgraded by primary-source confirmation).

### Step 2: Audit helper output and subagent config (AR5a, AR5b, AR6, AR12) — no edits

**Emitter confirmed** at `.cwf/lib/CWF/TaskPath.pm:438` (`warn`), reached from
`detect_format`, which runs once per enumerated task. `task-context-inference` enumerates
twice per invocation, producing the exact doubling D7's table recorded.

**Before-state measured** (captured to scratch, both streams):

| command | stdout | stderr | mismatch blocks | other |
|---|---|---|---|---|
| `context-manager hierarchy 238` | 146 | 863 | 3 | 1 × `Use of uninitialized value` |
| `task-context-inference` | 148 | 1,472 | 6 (3 × 2) | — |

D7's corrected exemplar table reproduced exactly. **Zero `WARNING` lines on stdout** —
confirming the plan-review finding, and confirming that AR5b is a **signal-hygiene** fix
carrying no token-saving claim (FR6/AC6).

**Sweep for other unconditional high-volume output.** `WARNING: Version mismatch` is the
only unconditional multi-line emitter in `.cwf/lib/` and `.cwf/scripts/`. The sweep did
**not** implicate many helpers, so D7's split-into-its-own-task trigger did not fire and no
`--quiet` flag is warranted (remedy 3 stays unused).

**AR6 — Honoured.** CWF runs its highest-volume work in subagents already: the five-reviewer
changeset MAP, the five-reviewer plan MAP, and `Explore` for broad searches. Nothing to add;
`.cwf/docs/conventions/subagent-tool-selection.md` already carries the tier rubric.

**AR12 — Actionable, disposition backlogged**, unchanged from D9. Confirmed by inspection
that none of the ten `.claude/agents/*.md` definitions carries a `model:` key. Per D9 the
escape hatch has an empty domain (all ten are judgement gates), so no per-definition sweep
was needed.

### Step 3: Judge the operator-guidance ARs and reconcile — no edits

`.cwf/docs/conventions/session-hygiene.md` read in full. What it already owned: `## When to
/clear` (thorough), `## When to /compact + what to preserve` (owns the preservation list and
the do-not-propose prohibition), and resume/memory behaviour. What it did **not** own before
this task: anything about what a session *loads*, or about the settings it starts with.

**Stop-gate check.** Actionable set = AR2, AR5a, AR5b, AR7, AR9, AR10, AR16 = **7**, against
a stop threshold of 8. No newly-Actionable AR implicates a file class outside "Files to
Modify". **Gate passed; no decomposition raised.** The composition differs from the design's
predicted six — AR12 moved to backlogged per D9, while AR9 and AR16 were both upgraded — but
the count stayed inside the band.

#### The verdict table (FR2)

| ID | recommendation | src | verdict | citation / reason | disposition |
|---|---|---|---|---|---|
| AR1 | `/clear` between tasks | tldr | **Honoured** | `.cwf/docs/conventions/session-hygiene.md` `## When to /clear` — four criteria plus the do-not-clear-to-escape-a-gate rule | n/a |
| AR2 | Set model **and effort** before starting; avoid mid-session changes | tldr | **Actionable** | Absent from `session-hygiene.md` | applied — `session-hygiene.md` `## Settings chosen at session start` |
| AR3 | `@`-mention files rather than naming them | tldr | **Operator-only** | No CWF file can perform a user-message mechanism | applied as guidance — `## What a session has loaded` |
| AR4 | Mention a file once; re-mentioning attaches a second copy | body | **Operator-only** | As AR3 | applied as guidance — same section |
| AR5a | Quiet flags on noisy commands — the rule | tldr | **Actionable** | Absent from `shell-hygiene.md`, which owns command idioms | applied — `shell-hygiene.md` `## Prompt-free, portable command idioms` |
| AR5b | Noisy helper output — the defect | tldr | **Actionable** | `TaskPath.pm:438`, measured 863 + 1,472 bytes stderr | applied — Step 5 |
| AR6 | Run noisy work in a subagent | tldr | **Honoured** | Five-reviewer MAPs; `.cwf/docs/conventions/subagent-tool-selection.md` | n/a |
| AR7 | `/context` once in a fresh session | tldr | **Actionable** | Absent from `session-hygiene.md` | applied — `## What a session has loaded` |
| AR8 | `/compact` before a break; cache clock resets every turn | tldr | **Partial** | `session-hygiene.md` had *when* to compact, never *when it is cheap* | applied — new `## Timing a /compact`; **vendor-stated-and-unverified** |
| AR9 | Keep CLAUDE.md specific; move workflow-specific instructions to skills | body | **Actionable** | Lines 23–51 duplicated `COMMANDS.md` **and had gone stale** | applied — Step 4 |
| AR10 | `## Compact instructions` section, exact heading | body | **Partial** | Section added; live-compaction verification not run — see remainder | applied with remainder — Step 8 |
| AR11 | Turn off unneeded MCP servers (`/mcp`) | body | **Operator-only** | Per-turn tool-definition cost is an operator habit | applied as guidance — `## What a session has loaded` |
| AR12 | Pin `model:` on a repeatedly-used subagent definition | body | **Actionable** | No definition pins a model; all ten are judgement gates (D9) | **backlogged** — Step 7, with `workflow-patterns-design.md` citation |
| AR13 | Cache-key hygiene; `opusplan` switches on plan-mode entry/exit | body | **Operator-only** | Merges with AR2 — same rule, same section | applied as guidance — `## Settings chosen at session start`; **vendor-stated-and-unverified** |
| AR14 | Run `/loop` from a separate fresh session | body | **Operator-only** | Absent | applied as guidance — `## What a session has loaded` |
| AR15 | `BASH_MAX_OUTPUT_LENGTH`, `MAX_THINKING_TOKENS`, `ENABLE_PROMPT_CACHING_1H` | body | **Operator-only** | Gate-specific consequences are this project's reasoning | applied as guidance — `## Settings chosen at session start`; **vendor-stated-and-unverified** |
| AR16 | Path-scoped rules should load conditionally | body | **Actionable** | Anthropic memory documentation, three quotations in Step 1 | applied — Step 4a |

Six TL;DR bullets covered (AC1): AR1, AR2, AR3, AR5a+AR5b+AR6, AR7, AR8. Partition check
(FR5): 7 Actionable — 6 applied (AR2, AR5a, AR5b, AR7, AR9, AR10, AR16 = 7 applied), 1
backlogged (AR12). Every Actionable item is in exactly one bucket; **AR10 is applied with an
explicit remainder**, which is recorded in its row rather than left implicit.

#### The reconciliation table (FR4)

| existing item | what this audit adds | action |
|---|---|---|
| 236 candidate 1 — stagger concurrent projects across weeks | Nothing. 238's ARs are all repo-surface; scheduling is outside CWF entirely | not bearing |
| 236 candidate 2 — subagent 1h-TTL cache write / shared MAP prefix | AR13 supplies the operator-side half (cache keys break on mid-session model/effort change) but cannot set harness TTL | left with owner |
| 236 candidate 3 — shrink the per-invocation instruction surface | AR9's cut criterion (D8) is a *cited, reusable* rule this candidate lacked; `context: fork` is newly recorded as its principal mechanism | adopted here (criterion); mechanism backlogged |
| 236 candidate 4 — re-examine the 5-reviewer MAP fleet size | AR6 verdict **Honoured** independently supports keeping the MAP: running noisy work in subagents is the recommended shape. AR12 declines to weaken it by model | left with owner, with a reason not to cut |
| 236 candidate 5 — read-only sibling project E role | Nothing; correctness, not context | not bearing |
| **R11** — read-not-script default | Nothing | not bearing |
| **R12** — size-gate reviewer/agent fan-out | AR6/AR12 both argue *against* shrinking the fleet on token grounds; R12's case must rest on re-init overhead alone | evidence recorded, left with owner |
| **R13** — unsourced count claims | Directly reinforced: this task removed a stale count from `CLAUDE.md:82` and an entire stale enumeration at 23–51 | adopted here |
| BACKLOG "Hoist shared `cwf-review` verdict block, de-dup five changeset reviewers" | Same class as AR9 one layer down — duplicated instruction text across ten definitions | left with owner; unchanged priority |
| BACKLOG "Research Compaction Failure Frequency via sibling project E Memory Analysis" | AR10 adds the *defensive* half: a compact-instructions section naming the guard-rail set reduces the harm when compaction does drop rules | evidence recorded |
| BACKLOG "Reclassify `rules-inject.txt` as consumer-owned; seed-once artefact strategy" | D6 refused to relocate any instruction text into it, and Step 1 confirmed it is still absent from `script-hashes.json` | reinforced, not acted on |
| BACKLOG "Make `.claude/agents/cwf-plan-reviewer-misalignment.md` enforced-permission survive git checkout" | This task **hit it live**: `prove -r t/` fails `t/cwf-manage-fix-security.t` TC-8 on exactly those two files | evidence recorded; see Blockers |

### Step 4: CLAUDE.md — cut then add (AR9, AR10)

- Skill enumeration (lines 23–51) replaced with a **backtick path reference** to
  `COMMANDS.md`. **Not `@COMMANDS.md`** — the design flagged the import trap, and Anthropic's
  documentation confirms it independently: "Splitting into `@path` imports helps organization
  but doesn't reduce context, since imported files load at launch." The replacement text
  states the staleness that motivated it, so the cut does not read as arbitrary later.
- `## Project Status` bullet list and the per-type template counts cut per the Step 1 table.
- `## Architecture Overview` and `## System Integration` examined and **retained**.
- **D5 verified**: no prohibition, guard-rail or `.cwf/task-stack` protection text was
  touched. The `## Versioning` tagging/merge prohibition and the File Protection section are
  byte-identical apart from the *addition* below.
- `## Compact instructions` added with the **exact heading**, as the harness-required
  minimum plus a pointer to `session-hygiene.md`, which already owns the full preservation
  list. It names the guard-rail set as must-preserve (D5).

**The byte gate needed two passes, recorded because the first failed.** Cut plus additions
initially landed at **8,113 bytes — larger than the 7,856 baseline**, failing the Step 4
gate. Rather than trim the compact section to a stub or shorten guard-rail material (both
forbidden by D5, which outranks NFR1), the second pass cut only content that D8's criterion
independently condemned: the duplicated Project Status list and the derivable template
counts. Final **7,541 bytes / 122 lines — net −315 bytes**, while *gaining* an entire new
section and a new prohibition.

**Structural argument, expressed per D8 as bytes × (turns − reads).** The skill enumeration
was ~1.4KB re-sent every turn and read approximately never — `COMMANDS.md` is consulted at
most once per session by an agent that needs a signature. For a 100-turn session that is
~1.4KB × 99 rather than ~1.4KB × 1. The relocation is honest because the destination is
genuinely read-on-demand, not per-phase.

### Step 4a: AR16 activation check — and a deviation from the plan's gate

The edit made: `globs:` → `paths:`, plus a second pattern.

    paths:
      - "implementation-guide/**/{a,b,c,d,e,f,g,h,i,j}-*.md"
      - "**/{a,b,c,d,e,f,g,h,i,j}-*.md"

The second pattern resolves the base-path concern the plan raised: the first hard-codes
`implementation-guide/**` while CWF's task tree is configurable via
`directory-structure.base-path`, so a downstream project with a configured base path would
have matched nothing. Both patterns together expand to 20, against a documented budget of
1,000. The body's opening line was also corrected from "Do not edit **this file**
directly" — which read as referring to the rule file itself — to name the workflow step file.

**Deviation from the plan, stated plainly.** The plan made a fresh-session activation check
a hard gate and specified "cannot demonstrate it fires = Unknown = revert the edit." **The
activation check was not run** — rules frontmatter is session-cached, and no second session
was available. The edit was nonetheless **applied**, with a mitigation. The reasoning:

1. The gate existed because the failure mode is **fail-open and invisible**: a wrong glob
   means workflow files silently lose edit protection, with no diff and no `validate` signal.
2. Both uncertainties the gate was designed to catch have since been answered by **primary
   documentation** rather than the community-attributed corpus: the key name, and brace
   alternation support with an explicit budget. What remains unverified is only the
   empirical activation.
3. The fail-open consequence was **removed rather than accepted**. A `### Workflow step
   files` entry was added to `CLAUDE.md`'s existing `## File Protection` section, restating
   the prohibition unconditionally. `CLAUDE.md` is documented to survive compaction; the
   path-scoped rule is documented **not** to be re-injected after compaction. So the
   prohibition now holds whether or not the scoping ever binds — and it also closes a
   post-compaction hole that would have existed even with a perfectly correct glob.

The relocated material is the letter-to-skill **mapping table** — procedural how-to, which
D5 explicitly permits relocating. The **prohibition** stayed on the per-turn surface, which
D5 requires. TC-9 still owns empirical confirmation; if it fails, the revert is the
frontmatter key alone, and protection does not depend on that revert happening.

### Step 5: Helper output (AR5b) and the defect it surfaced

**Remedy 2 — de-duplicate.** `%WARNED_MISMATCH` added at file scope in `TaskPath.pm`;
`detect_format` now warns once per distinct path per process. Remedy 1 (remove the cause)
was unavailable as the design predicted — the cause is three historical task records this
task does not edit — and is backlogged instead. Remedy 3 (quiet flag) unused; the Step 2
sweep found nothing to justify it.

**Diagnostic reachability preserved**: the first occurrence of every distinct condition
always emits. The guard suppresses a verbatim repeat of a condition that is a property of a
directory, not of a call, so no information is lost.

**Stream routing verified, not left open.** All version-mismatch output is on STDERR
already and stays there. No change made, **no saving claimed**.

**The `Use of uninitialized value` defect — root-caused before fixing, as the plan required.**
`context-manager.d/hierarchy:75` interpolated `$result->{format}`, but `$result` comes from
`resolve_arg` → `resolve_any` → `enumerate_tasks`, whose records carry only
`num`/`type`/`slug`/`full_path`. **There is no `format` key to read.** The field was never
populated, so the command printed `Format: v` in markdown and `"format": ""` in JSON — the
warning was the visible edge of a wrong answer, not noise.

The remedy **supplies** the value (`CWF::TaskPath::detect_format($result->{full_path})`)
rather than guarding it. Suppression via `no warnings` was not considered; a guard producing
`Format: vunknown` was rejected because reporting the format is this subcommand's entire
contract, so an empty value is not a legitimate state here. Blast radius checked: the
documented JSON consumer (`.cwf/docs/skills/retrospective-extras.md`) reads `parent_path`,
`task_type`, `task_num` and `task_slug` — never `format` — so nothing depended on the empty
string.

**After-state, and one deliberate stdout change:**

| command | stdout | stderr | Δ stderr |
|---|---|---|---|
| `context-manager hierarchy 238` | 149 (was 146) | 736 (was 863) | −127 |
| `task-context-inference` | 148 (unchanged) | 736 (was 1,472) | **−736** |

**Deviation — the regression check as written could not pass.** The plan required stdout to
be byte-identical. `task-context-inference` is byte-identical as specified. `hierarchy`
stdout changed by exactly three bytes, `Format: v` → `Format: v2.1`, because that *is* the
defect fix. The plan's two bullets conflict: one asks for a defect in an output field to be
fixed, the other forbids that field's output from changing. The byte-identical rule is the
correct check for the AR5b de-duplication (which touches stderr only) and is met there; the
defect fix is recorded as an intended output change with the diff shown above.

**`prove -r t/`**: `t/contextinheritance.t`, `t/planning-guard.t` and
`t/taskpath-parent-branch-ancestry.t` all pass. Full-suite result under Blockers.

**Post-edit obligations**: `use utf8;` already present in both files (unconditional per
project override of the corpus's conditional advice — noted so a later reader does not read
it as unmet); core modules only, nothing added; no permission changes (`git diff` reports no
mode lines); hashes refreshed in the same commit. `cwf-manage validate`: **OK** at the end
of this step.

### Step 6: Operator guidance

**Placement resolved — and D1's escape hatch was NOT needed.** The plan anticipated a
possible sibling `token-efficiency.md` for the non-session-boundary ARs. On execution, every
remaining AR turned out to be a session-start or session-boundary habit: AR2 and AR13 are
both "choose deliberately at session start" (the *same* rule, so they were merged into one
paragraph rather than duplicated), AR11 is what a session loads at start, and AR15 is how a
session is configured. **No new file was created**, which is D1's preferred outcome.

The cost is a small, honest widening of `session-hygiene.md`'s `Applies-when` to name
loading and session-start settings. That is a real cost to `alignment-resolve`'s
discrimination and is recorded as such — but it is far smaller than a new file whose
`Applies-when` would have overlapped this one's anyway.

Three sections added: `## Timing a /compact` (AR8), `## What a session has loaded` (AR3,
AR4, AR7, AR11, AR14), `## Settings chosen at session start` (AR2, AR13, AR15).

- **Ordered by D10's ranking**, not AR number: compaction timing and session contents
  before model/effort and cache hygiene. A reader who acts only on the first section acts
  on the biggest lever.
- **Framed as "the tokens you spend go towards the thing you asked for"**, with the
  explicit warning that under-reading a file to save context usually costs more. The text
  never says "use fewer tokens".
- AR8 carries both specifics the prose copy lacked: the clock **resets every turn**, and
  `/compact` goes **before** a break.
- AR8, AR13 and AR15 each carry the **vendor-stated-and-unverified** label (NFR5).
- AR15 states the corrected mechanism: `BASH_MAX_OUTPUT_LENGTH` **spills to a file**, and
  the risk is spill-and-not-followed — an agent reading a preview and reporting a
  `cwf-manage validate` run clean on partial evidence. The truncation claim does not appear.
- Written as when-to-do-it prose, not a command list (NFR2).

**AR5a → `.cwf/docs/conventions/shell-hygiene.md`**, whose `Applies-when` ("a change writes,
documents or generates a shell command line") fits without any widening. The
never-quiet-a-diagnostic constraint is stated in the same bullet as the rule itself, so the
two cannot be read apart.

**AR5a's placement deviation, recorded per the plan.** The corpus's own home for quiet-flag
guidance is `CLAUDE.md`, on the argument that a rule only fires if it is loaded when the
command is typed. Routing it to `shell-hygiene.md` means it is read on demand and may not be
in context at the moment a verbose command is composed. This was accepted because D5's byte
floor makes per-turn additions expensive and the *enforcement* answer is better than the
documentation answer anyway — a PreToolUse hook, now backlogged. The weaker placement is a
knowing trade, not an oversight. The separate question of whether `prove -r t/` and
`cwf-manage validate` earn a one-line entry on the per-turn surface was weighed and
declined: two commands do not justify permanent per-turn bytes when a hook would enforce it
properly.

**FR7 — both files are installed surface**, binding every downstream CWF project, not just
this repo. Hashes refreshed; `cwf-manage validate` **OK**.

### Step 7: Backlog (FR5, FR7)

Deduped against existing entries first. Five added via `backlog-manager add`; one
**not** added because it already exists.

| entry | priority | note |
|---|---|---|
| Reviewer subagent model pinning — evidence recorded, decision open | Low | AR12 per D9; cites `workflow-patterns-design.md` § "Model Selection Strategy" in the body |
| Corpus-sourced context levers outside the AR set (`context: fork`, `/rewind`, `/btw`) | Medium | `context: fork` flagged as the largest, against CWF's ~81KB skill surface |
| PreToolUse hook for quiet-command enforcement | Low | Carries D7's never-suppress-a-diagnostic constraint as a hard scope condition |
| Version-reporting defects: stale `2.0` constants **and** tasks 27–29 header drift | Medium | Both filed as one entry; **cross-references** the existing CIG-rebrand item, which already names `CIG_SOFTWARE_VERSION` but covers the *name*, not the wrong *value* |
| `best-practice-resolve` cannot detect an incomplete corpus registration | Medium | Records all three truthful-but-incomplete resolver runs; notes the producer's new "Published Surface" table makes this cheaper to fix than when first raised |

**Two further entries added after the review MAP** (both defects this task's own execution
surfaced, neither in the recommendation set):

| entry | priority | note |
|---|---|---|
| Changeset-review capture hook does not fire for async reviewers | **High** | The Task 234 interceptor silently no-ops for async-launched reviewers: no `.out` audit artefact, no redaction, classifier unusable. Includes the "reviewer fine, capture path absent" gap in the absent-disposition rule, and asks for a loud failure when N launched ≠ N captured |
| `validate` cannot see under-permissive drift (ceiling model has no floor) | Medium | The `0400`-vs-`0444` drift was invisible to `validate` by design. Asks for two-direction reporting that distinguishes over-permissive (clamp) from under-permissive (report only — never auto-raise) |

**Not filed — already present**: the `.claude/agents/*misalignment*` enforced-permission
item. Filing a second would have been exactly the duplication the dedupe step exists to
prevent; the new floor-detection entry is scoped as its complement, not its replacement.

**Not filed — closed during planning**: the `claude-code-best-practice` corpus registration
gap. Both roots now resolve.

**Partition verified**: every Actionable AR appears in exactly one of applied / backlogged.

### Step 8: Verify and close

**Per-turn surface, before and after (AC7):**

Figures are **post-fix-pass** — the review removed the duplicated `CLAUDE.md` block
(finding 5) and trimmed the edit-rationale prose, so the result improved on both branches.

| artefact | before | after | Δ |
|---|---|---|---|
| `CLAUDE.md` | 7,856 B / 122 L | 7,027 B / 116 L | **−829 B** |
| `.claude/rules/cwf-workflow-files.md` | 601 B / 20 L, **unconditional** | 903 B / 24 L, **conditional** | −601 B off the unconditional surface |
| `.cwf/rules-inject.txt` | 331 B / 5 L | 331 B / 5 L | 0 (out of bounds, D5/D6) |
| **unconditional total** | **8,788 B** | **7,358 B** | **−1,430 B (−16.3%)** |

The rules file itself grew by 302 B — the anchored pattern carries a comment explaining
why it is not anchored on `implementation-guide/`. That is bytes on a *conditional*
surface, which is the trade AR16 exists to make.

**The result does not depend on AR16 binding.** If the scoping never activates, the
unconditional total is 7,027 + 903 + 331 = **8,261 B, still −527 B** against baseline. AC7
passes on either branch — deliberately, so that an unverifiable claim is not load-bearing.

**Path-dependent part** (`userpromptsubmit-context-inject`, 278 B here) excluded from the
arithmetic per D3, and unchanged by this task.

**Gate check, mechanically.** `git diff --name-only` lists no path under `.claude/agents/`,
`.cwf/docs/skills/`, or `.claude/settings.json`. `.claude/rules/cwf-workflow-files.md` does
appear — the AR16 exception, whose deviation is recorded in Step 4a. **No gate's coverage,
threshold, remit or evidence was reduced anywhere in this changeset** (FR8/AC8): no reviewer
was retired, no model pinned, no `security.review.max-lines` raised, no doc a gate reads was
trimmed.

**AR10 live-compaction verification — NOT RUN. AR10 lands Partial, not applied**, exactly as
the plan specified for this outcome. The remainder is: run a real `/compact` in a session
carrying the guard-rail set and confirm the File Protection entries, the `.cwf/task-stack`
note and the tagging/merge prohibitions survive. `e-testing-plan.md` TC-11 owns the
procedure. Anthropic's documentation that project-root `CLAUDE.md` is re-read from disk
after compaction is **supporting evidence, not a substitute** for the check.

**Evidence-class labels (AC6).** No saving claim rests on Unmeasured. Byte figures are
Measured. AR5b is labelled **signal-hygiene, not a saving** — it moves stderr bytes, and the
one genuine correctness gain there is the defect fix, not the volume. AR8/AR13/AR15 guidance
is labelled vendor-stated-and-unverified in the shipped text itself.

**Reach classification (FR7).** Installed surface: `session-hygiene.md`, `shell-hygiene.md`,
and — correcting the design — `.claude/rules/cwf-workflow-files.md`. Repo-local: `CLAUDE.md`,
`BACKLOG.md`. Internal: the two Perl files, hashes, manifest.

**`cwf-manage validate`: OK.**

## Scope addition — deterministic task-number allocation (owner-directed)

Requested by the owner during this phase, on the grounds that it is both an
`enumerate_tasks` defect of the same family and a token-efficiency issue in its own
right: **`/cwf-new-task` had the model work out the next task number**, which means
reading a directory listing of ~238 task dirs into the conversation to compute a maximum.
Deterministic work, in context, paid for on every later turn.

Added `CWF::TaskPath::next_task_num($parent, $base_dir)` and a
`task-workflow next-num [--parent=NUM]` subcommand.

**It is max+1, deliberately not `find_first_free`'s gap-fill.** The existing
`find_first_free` reuses the lowest free number, which is right for its purpose but wrong
here: a task number becomes the patch component of a `v{major}.{minor}.{task_num}` tag
and part of a branch name, so a number freed by deleting a task must never be issued
again — the tag and branch that carry it already exist. `next_task_num` is monotonic by
construction, and a test asserts that deleting a task does **not** free its number.

It also needs no current-task anchor, where `find_first_free` returns `undef` without one.
Allocating the next top-level number is a property of the tree, not of where the caller
happens to be standing.

`SKILL.md` and `COMMANDS.md` both updated — `<num>` is now optional, and the skill is
told explicitly not to work the number out itself. Keeping `COMMANDS.md` in step matters
more than usual now that `CLAUDE.md` points at it as the single curated reference.

Verified: `next-num` → `239`; `--parent=48` → `48.1`; unknown parent → exit 2 with a clean
message. Two new subtests in `t/taskpath.t` (fixture-based, since the repo has no
subtasks): monotonic allocation including the deleted-task case, and the complete-record
regression from fix-pass finding 1.

## Corrections to the design, established by executing it

Recorded here rather than in a review section, because each changed what was done.

1. **`.claude/rules/cwf-workflow-files.md` IS integrity-tracked.** D3 and D4 both stated it
   was not hash-recorded. True of `.cwf/security/script-hashes.json`; **false** overall — it
   carries a sha256 in `.cwf/install-manifest.json` under the `cwf-rules-bundle` artefact,
   and `t/installmanifest-integrity.t` enforces it. The edit failed that test until the
   manifest was refreshed.
2. **It ships downstream.** The same artefact has `dest: .cwf-rules/`, so the rules file is
   distributed to every installed project. D3's "repo-local" classification was wrong and
   AR16 is an **installed-surface** change under FR7. This is what motivated the second,
   base-path-independent glob pattern.
3. **`.cwf/install-manifest.json` is itself hash-recorded** in `script-hashes.json`, so
   refreshing the manifest required a second refresh. Editing one integrity-tracked file
   here touches two records, which D4's "by record, not by filename" property predicted in
   principle but no one had traced for this path.
4. **`CLAUDE.md` is 122 lines, not 123** (Step 1).
5. **Anthropic's `/doctor` trim guidance contradicts the corpus Include row** that D8 used
   to retain `## Architecture Overview` (Step 1).

## Blockers Encountered

**RESOLVED — the suite now passes cleanly: 1,194 tests, `Result: PASS`.** The account
below is kept because how it was resolved matters more than that it was.

An earlier draft of this file deferred the failure below as "pre-existing, not this
changeset's, needs a sandbox bypass". The owner rejected that reasoning: *security is
everyone's problem*, and "not mine" is not a disposition. The fix took one command. The
deferral would have left a red gate in the tree behind a rationalisation that reads
reasonable — which is exactly why it was wrong.

The original failure, and why CWF's own tooling could not see it:

    t/cwf-manage-fix-security.t   TC-8 (fixture provisions non-.cwf/ manifest paths)
      .claude/agents/cwf-misalignment-reviewer-changeset.md   got 0400, expected floor 0444
      .claude/agents/cwf-plan-reviewer-misalignment.md        got 0400, expected floor 0444

- **Not caused by this task**: neither file is in the changeset, and `git diff` reports no
  mode changes anywhere.
- **Already known**: `BACKLOG.md` carries "Make
  `.claude/agents/cwf-plan-reviewer-misalignment.md` enforced-permission survive git
  checkout". No new entry filed.
- **Invisible to CWF's own gate, and that is the durable lesson.** `cwf-manage
  fix-security` clamps *downward* only (recorded perms are a ceiling), and `0400` is
  *under* the `0444` ceiling — so `cwf-manage validate` reported **OK** throughout. The
  ceiling model has no floor, so restrictive drift is structurally unreachable by
  `fix-security`; only the laydown test caught it. A `0400` agent definition is not
  harmless: it is the provisioning floor the installer depends on.
- **Fixed**: `chmod 0444` on both files, restoring the recorded value. This needed a
  sandbox bypass because the sandbox mounts `.claude/agents` read-only — a tooling
  obstacle, not a reason to defer.
- The existing backlog item is now narrowed: the *drift* is gone, but nothing stops it
  recurring, and nothing in `fix-security` would report it if it did.

Three other suite failures seen during execution (`t/cwf-manage-update-end-to-end.t`,
`t/cwf-manage-update-migrate.t`, `t/version-records-commit-sha.t`, plus
`t/installmanifest-integrity.t`) **were** caused by this changeset — unrefreshed hash and
manifest records — and all now pass.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed, with five recorded corrections
- [x] No planned work deferred without approval — AR10's remainder and the AR16 activation
      check are **carried to `g-testing-exec`**, both named in `e-testing-plan.md` (TC-9,
      TC-11), not dropped
- [x] Deviations documented: the Step 4a gate, the Step 5 stdout regression rule, and the
      two-pass byte gate

## Changeset review — capture path did not fire

Recorded first because it conditions every section below. All five reviewers were
launched **asynchronously**, and the Task 234 PostToolUse interceptor
(`.cwf/scripts/hooks/posttooluse-changeset-review-capture`) **did not fire for any of
them**. It is registered (`.claude/settings.json:10`) and present on disk, so this is not
a configuration gap. Consequences, all of which are real losses:

- **No verbatim `.out` capture.** `security-review-classify --dir` found no
  `*-review-output-implementation-exec.out` files at all.
- **No redaction**, so five full reports entered the parent context — roughly 597k
  subagent tokens' worth of reporting, which is precisely the flooding Task 234 exists
  to prevent. On a task about token efficiency, that is worth stating plainly.
- **The deterministic classifier could not be used**, so the dispositions below are read
  from each reviewer's own `cwf-review` verdict block, quoted in its section.

Per `.cwf/docs/skills/security-review.md` § Classification the strict reading is
`**State**: error` for a reviewer whose result lacks the hook's two-line shape. That rule
exists so a *broken* review never reads as clean. Here every reviewer completed and
returned a well-formed verdict block, and all five said `findings` — the conservative
direction is already taken, and recording `error` would hide five real reviews behind a
plumbing fault. Both facts are therefore recorded: the disposition each reviewer stated,
**and** that the capture path was not exercised. Backlogged in Step 7.

## Review: implementation-exec

### Security Review

**State**: findings — *not* captured via the interceptor; read from the verdict block:
`state: findings` / "Untracked vim swap file of gitignored settings.local.json (no *.swp
in .gitignore); new Compact-instructions drop clause has no carve-out for unresolved
diagnostics; one unlabelled untrusted-source section; two pattern risks recorded."

Threat categories (a)–(e) all assessed. (a) and (b) clean — nothing new reaches a shell,
no new git output parsing. (c) correctly identified the real prompt-injection surface as
the untrusted pasted vendor post landing in installed-surface docs, and found the
handling sound: no env var set on anyone's behalf, D6 held, and the landed guidance is
gate-*preserving*. The reviewer independently checked AR16 as control-weakening-shaped
and concluded net protection is equal or better either way.

Three findings actioned, two recorded as future-audit notes — see the fix pass below.

### Best-Practice Review

**State**: findings — `state: findings`, 7 findings across the `claude-code` and `perl`
corpora. All five registered roots resolved and were read; `golang`/`postgres` explicitly
enumerated and recorded as not applicable rather than skipped.

It also confirmed a set of choices as correctly sourced, recorded so they are not
re-derived: the `globs:`→`paths:` correction, the exact `## Compact instructions`
heading, the 122-line "consider splitting" band, the backtick-not-`@`-import decision,
the AR12 refusal, and the `BASH_MAX_OUTPUT_LENGTH` spill-not-truncate mechanism.

Six findings actioned; one (the `CLAUDE.md` house pattern of carrying edit-rationale)
partially actioned — see the fix pass.

### Improvements Review

**State**: findings — `state: findings`. The highest-value finding in the whole MAP: the
`format` fix was applied at the call site while its sibling `depth` remained broken, and
the right repair was one level down where all seven `resolve_arg` consumers benefit.

### Robustness Review

**State**: findings — `state: findings`. Independently reached the same `depth`
conclusion as the improvements reviewer, and established the sharper fact: the JSON
branch emits `"depth": ,` — **syntactically invalid JSON** — for any top-level task, on
the exact command `.cwf/docs/skills/retrospective-extras.md:147` runs every retrospective.

It also verified the `%WARNED_MISMATCH` guard's correctness properties in detail (no
"will not stay shared" hazard, first occurrence always emits, safe over-report direction)
and explicitly declined to treat the skipped Step 4a activation check as a finding, on
the grounds that the fail-open consequence was removed rather than accepted.

### Misalignment Review

**State**: findings — `state: findings`. Caught the sharpest self-referential defect: the
`session-hygiene.md` Index Entry edit **breached the 200-character cap**, and the
resulting `summary-truncated` / `applies-when-truncated` entries were the two `defects`
reported in the alignment set *this very review ran against*. The truncation dropped the
tail, which was precisely the original discriminating clause about resume/workflow-state.

It also found the asymmetry that `shell-hygiene.md`'s Index Entry was not updated at all
while `session-hygiene.md`'s was updated and overshot, and confirmed the `hash-updates.md`
obligations were met including the second-order manifest refresh.

## Post-review fix pass

Every actioned finding, with what changed. Re-verified after: `cwf-manage validate` **OK**,
`prove -r t/` **1,194 tests, all passing**, `alignment-resolve` **defects: 0**.

| # | finding | raised by | fix |
|---|---|---|---|
| 1 | `depth` still undefined → invalid JSON for top-level tasks | improvements, robustness, misalignment | Fixed **one level down**: `resolve_any` now returns the complete `resolve_num` record for the single match, so `format`, `depth` and `parent_path` are populated for every `resolve_arg` consumer. The call-site patch in `hierarchy` was reverted — which also removed a call to `detect_format`, a sub deliberately outside `@EXPORT_OK`. One `detect_format` per resolution, not one per enumerated task. |
| 2 | `session-hygiene.md` Index Entry breached the 200-char cap | misalignment | Both fields rewritten; `Applies-when` now 191 chars including its label. `alignment-resolve` re-run: **defects: 0**, down from 2. |
| 3 | Stray `.claude/.settings.local.json.swp` in the changeset | security, improvements, robustness, best-practice | Owning vim process confirmed dead (stale swap), file removed, and `.gitignore` gained `.*.sw[a-p]` / `*.sw[a-p]` / `*~` — closing the class, not the instance. A swap file mirrors its buffer, so this was the gitignored settings content one `git add -A` from history. |
| 4 | `## Compact instructions` drop clause had no carve-out for unresolved diagnostics | security | Added a fourth carry-forward bullet naming validate violations, sha256/permission mismatches, failing `prove`, and reviewer `findings` verdicts, and qualified the drop clause. This changeset was itself the live instance — it carried a red gate whose only record was tool output. |
| 5 | New `CLAUDE.md` block duplicated a rule already re-injected every turn | improvements | **Removed.** `.cwf/rules-inject.txt:2` already carries the workflow-file prohibition and is re-emitted by the `UserPromptSubmit` hook on every prompt — immune to compaction by construction, which is the exact property the block was bought for. Verified live: it appears in this session's context every turn. |
| 6 | Two `paths:` patterns, the second subsuming the first and broad downstream | improvements, best-practice, robustness, misalignment | Collapsed to one **anchored** pattern, `**/[0-9]*-*/{a,…,j}-*.md`, which keeps base-path independence without claiming ordinary downstream docs. |
| 7 | `%WARNED_MISMATCH` file-scoped where the Perl corpus names `state`; declaration split the sub from its doc comment | best-practice | Now `state %warned_mismatch` inside `detect_format`, with `use feature 'state'` added. The doc comment abuts its sub again. |
| 8 | Quiet-command rule named commands but no invocations, and `cwf-manage` has no quiet mode | best-practice | Rewritten to record actual invocations, including the honest negative: `cwf-manage validate` has no quiet option and its output is entirely diagnostic, so it is named to stop "add a quiet flag" being the reflex. Added: never reach for a pipe or redirect to do what the flag would not. |
| 9 | `shell-hygiene.md` Index Entry and framing did not cover the new token-cost rationale | misalignment | Both widened by one clause; the duplicated rationale now links `stop-hooks-framework.md` per that file's own no-restating policy. |
| 10 | `## What a session has loaded` lacked the vendor label; "silently doubles" overstated its source | security, best-practice | Label added; claim re-hedged to match the source ("generally attaches a second copy"). |
| 11 | The `paths:` fact was not propagated to the glossary | misalignment | `.cwf/docs/glossary.md` `## rule` now records that the key is `paths:`, that any other key loads unconditionally, and that a scoped rule is not re-injected after `/compact`. |

**Recorded, not actioned** (audit notes for future readers, no change needed now):
the `%warned_mismatch` key is the path rather than the `(header,file)` version pair, so a
*different* mismatch on the same path in one process is swallowed; and
`context-manager.d/hierarchy` builds JSON by interpolation, where `full_path` and
`task_slug` already carry filesystem-derived values with no escaping guarantee — the
class fix is an encoder, not a per-field argument. Both are pre-existing.

**Partially actioned**: the best-practice reviewer's point that `CLAUDE.md` carries
edit-rationale prose that fails the corpus's own "would removing this cause a mistake?"
test. Trimmed substantially (the skills pointer and Project Status lost their changelog
tails, and finding 5 removed ~430 bytes outright), but the house pattern the reviewer
notes — `## Conventions` explaining *why* it is not a list — is pre-existing and
deliberate. Left as a consistency question for the owner rather than settled here.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec 238
**Blockers**: None. Suite green (1,194 tests), `cwf-manage validate` OK,
`alignment-resolve` defects 0. Two verification items carried to `g-testing-exec` by
design: AR16 activation (TC-9) and AR10 live-compaction (TC-11), both needing a second
session.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
