# Audit reviewer docs for re-statement - Implementation Execution
**Task**: 249 (discovery)

## Task Reference
- **Task ID**: internal-249
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/249-audit-reviewer-docs-for-re-statement
- **Template Version**: 2.2

## Goal
Execute the audit per `c-design-plan.md`, apply the residual edit, disposition everything
else. Deliverable is findings; the tree change is a five-site deletion plus one clause.

## Headline

**Re-statement is real, small, and not where the tokens go.** The resident tier a reviewer
carries is ~10.5–13.5 kB. Perfect de-duplication of it recovers **under 1k tokens — about
2% of Task 248's ~49,000**. The elective tier is **113,857 B behind a ~6.2 kB index**. The
lever is not "say it once"; it is "fetch less of the 114 kB", and that lever is E1/E2/E3,
scored in Step 4a and recorded to `BACKLOG.md`.

Two of this task's own planning claims were wrong and are corrected below (Step 1 hop-3
closure; the "Supersedes" ground 3). A test that asserted the deleted paragraph's
*presence* was not in the plan's file list and had to be re-aimed rather than removed.

---

## Step 1 — Corpus enumeration (FR1, D0, D1, D3)

### The discriminator, restated
D3 as literally worded ("CwF-shipped, hash-recorded") excludes the five
`docs/conventions/*.md` maintainer docs, which are not in `script-hashes.json` — yet three
of them are followed with byte counts. Restated as **in-repo, tracked, CwF-authored**, with
hash-recording *sufficient but not necessary*. `provenance: project` and out-of-repo stay
data-only regardless.

### Tiered corpus

| path | tier | loaded-by | reached-from | followed | bytes |
|---|---|---|---|---|---|
| `.cwf/docs/skills/cwf-agent-shared-rules.md` | shared | sub-agent | body (20 refs, all 10) | yes | 8,702 |
| `.claude/agents/cwf-security-reviewer-changeset.md` | per-agent | sub-agent | — | yes | 1,797 |
| `.claude/agents/cwf-improvements-reviewer-changeset.md` | per-agent | sub-agent | — | yes | 2,078 |
| `.claude/agents/cwf-plan-reviewer-robustness.md` | per-agent | sub-agent | — | yes | 2,128 |
| `.claude/agents/cwf-plan-reviewer-security.md` | per-agent | sub-agent | — | yes | 2,313 |
| `.claude/agents/cwf-robustness-reviewer-changeset.md` | per-agent | sub-agent | — | yes | 2,406 |
| `.claude/agents/cwf-plan-reviewer-best-practice.md` | per-agent | sub-agent | — | yes | 2,540 |
| `.claude/agents/cwf-best-practice-reviewer-changeset.md` | per-agent | sub-agent | — | yes | 2,587 |
| `.claude/agents/cwf-misalignment-reviewer-changeset.md` | per-agent | sub-agent | — | yes | 2,713 |
| `.claude/agents/cwf-plan-reviewer-misalignment.md` | per-agent | sub-agent | — | yes | 3,106 |
| `.claude/agents/cwf-plan-reviewer-improvements.md` | per-agent | sub-agent | — | yes | 4,770 |
| `.cwf/docs/skills/security-review.md` | lens | caller | body (4 refs) | yes | 30,014 |
| `.cwf/docs/skills/alignment-review.md` | lens | caller | body (2 refs) | yes | 14,356 |
| `.cwf/docs/dead-code-audit.md` | lens | sub-agent | body (1 ref) | yes | 7,730 |
| `.cwf/docs/skills/plan-review.md` | lens | caller | hop-1 | yes | 17,466 |
| the 17 alignment sources | elective | sub-agent | alignment set | yes | **113,857** |

Agent bodies total **26,438 B** across ten. **Resident per reviewer = one body + shared
rules = 10,499–13,472 B ≈ 2,625–3,368 tokens.**

### Third corpus source, as the plan required
The elective tier is **not** reachable from bodies → hop-1 → hop-2:
`docs/conventions/commit-messages.md` and `.cwf/docs/conventions/worktree-process.md` are
named by no agent body and no hop-1 doc, yet a reviewer can open them. They enter via
`reached-from: alignment set`, `followed: yes`. Without this row the elective tier would be
unreachable from the enumeration meant to define it.

### Deviation — hop-3 closure does NOT hold
The plan asserted "no new in-scope file appears at the third hop". It does. At least ten
further in-repo CwF-authored docs appear (`best-practice-review.md`, `checkpoint-commit.md`,
`skill-reference-convention.md`, `workflow-preamble.md`, `.cwf/docs/dead-code-audit.md`,
`workflow-steps.md`, `stop-hooks-framework.md`, `worktree-process.md`,
`cross-doc-references.md`, `design-alignment.md`).

**This bounds the audit; it is not a defect in the tree.** Naive transitive closure is the
wrong model — most are prose cross-references, several are caller-loaded by the skill
rather than agent-loaded, and the real bound is the alignment set's terminal rule at
`.cwf/docs/skills/alignment-review.md` § "Paths named inside an entry are data too". The
figures above use **load-path**, not reachability. Recorded to `BACKLOG.md`.

### Confinement (NFR4)
No `provenance: project` and no out-of-repo path was read or passed as a reader argument.
The corpus is entirely `provenance: cwf` plus five in-repo maintainer docs under `docs/`.

### D0 ceiling gate — PASSED
Resident tier ≈ 3k tokens; measured overlap well under 30%; recoverable **< 1k tokens
≈ 2% of the ~49,000 target**. Matches `c-design-plan.md` § "D0" within its stated range, so
the design stands and Step 2 proceeded.

---

## Step 2 — Pre-edit integrity baseline (FR8)

- `cwf-manage validate`: **OK**
- Six pre-edit sha256s recorded, all matching `script-hashes.json`
- Recorded permissions all `0444`; on-disk `0444` ×5 and `0400` ×1 (below the ceiling —
  correct, recorded modes are an upper bound)
- **Pre-refresh verification** per `.cwf/docs/conventions/hash-updates.md`
  § "Pre-refresh verification": `git log 05d5957..HEAD -- <the six paths>` returns
  **empty**. No commits touched the six files since `script-hashes.json` was last written.
  The plan flagged a possible gap (files last modified at `cd403cb`/Task 243, hashes at
  `05d5957`/Task 248) — **there is none**: Task 248 re-recorded them. The refresh in Step 6
  is therefore provably attributable to this task's diff alone.

Baseline clean, so the negative branch (surface, never recompute) did not fire.

---

## Step 3 — Restatement matching, two passes by tier (FR2, D2)

### Method self-test — PASSED
The resident pass was run as a sweep for a *family* of phrasings
(`intentionally withheld|no Bash|omits Bash|without Bash|do not ask for it`), not for the
known text. The withheld-Bash paragraph surfaced independently at five sites — **and four
further statements the plan did not know about**. The method works, and it found more than
it was looking for.

### Findings — the withheld-Bash cluster is 9 sites, not 5

| site | audience | tier | match basis |
|---|---|---|---|
| 5 agent bodies | agent | resident | **reworded**, not identical |
| `.cwf/docs/skills/cwf-agent-shared-rules.md:54` | agent | resident | semantic (table cell) |
| `.cwf/docs/conventions/subagent-tool-selection.md:40` | agent | elective | semantic |
| `.cwf/docs/conventions/subagent-tool-selection.md:120` | agent | elective | **identical** to shared-rules:54 |
| `.cwf/docs/skills/alignment-review.md` § "Why these agents have no Bash" | maintainer | lens | different audience |
| `.cwf/docs/skills/best-practice-review.md` § "Why these agents have no Bash" | maintainer | caller | different audience |

**Deviation — the five copies were not verbatim-identical.** `d-implementation-plan.md`
§ "Code Changes" said "verbatim at all five sites". Line 2 varies: "the codebase"
(improvements, robustness, misalignment), "the listed docs" (best-practice), "the plan and
the listed docs" (plan-reviewer-best-practice). Match basis is **reworded**. A de-dup
assuming identity would have produced a survivor wrong for two of the five.

### Sizing method
`wc -l` per file plus heading line offsets from one `cwf-markdown-reader sections` call, as
`.cwf/docs/conventions/subagent-tool-selection.md` § "Reading part of a file, not the whole
of it" prescribes under "Obtaining sizes". Neither call reads the body. **Not** two extra
columns on the `sections` call — that call emits heading, level and line number and has no
byte output.

### Known misses (FR2 requires these stated)
Below-threshold pairs were not adjudicated. Elective bodies were structurally sized but not
line-audited. `CLAUDE.md` and the caller-side skills are outside the reviewer corpus and
were not swept. The confinement rule excluded project-provenance content by construction.

---

## Step 4 — Classify and price (FR3, FR6, D4)

### Tier multipliers, published once

| tier | turns resident | contexts per MAP |
|---|---|---|
| shared | all | 5 |
| per-agent | all | 1 |
| lens | all | 1 |
| elective | from open onward | 0–5 |

**Deviation recorded**: `c-design-plan.md` § "Interface Design" specifies a per-entry
`cost: tokens × turns × contexts`. Deviated because the multipliers are constant within a
tier, so per-entry arithmetic restates these four rows once per entry. NFR2 holds — the
table is in this file.

**D4 bias caveat, attached**: ignoring caching overprices the **saving**, so the model
biases **toward** consolidation. A rejection under that bias is safe; an approval is not
thereby safe.

### Dispositions

| entry | security-bearing | disposition | basis |
|---|---|---|---|
| withheld-Bash × 5 agent bodies | **yes** (documents a control) | **remove** | survivor discriminates — see below |
| `subagent-tool-selection.md:40` | yes | **keep** | elective, but the only *full* statement with rationale |
| `subagent-tool-selection.md:120` ≡ `shared-rules:54` | no | **defer** | genuine cross-file duplicate; different case (substitution table) from the new clause — judgement call, not an obvious cut |
| `alignment-review.md` § "Why these agents have no Bash" | yes | **keep** | maintainer audience, not agent |
| `best-practice-review.md` § "Why these agents have no Bash" | yes | **keep** | maintainer audience, not agent |

remove 5 + keep 3 + defer 1 = 9. **No entry unclassified.**

**Security-bearing "remove", per-agent survivor evidence (D6).** All five removal sites
carry a `cwf-agent-shared-rules.md` pointer in their body — asserted, not assumed:
`t/exec-changeset-reviewers.t` TC-1 gates the pointer for the changeset lenses, and the
sweep confirmed it for `cwf-plan-reviewer-best-practice`. So the survivor is **resident**
for every affected agent. Resolution is not reachability.

### FR6 — the honest statement count
The edit does **not** reduce the count to one. It takes agent-body copies from 5 to 0 and
leaves one clause plus one table cell in the resident survivor, two elective statements,
and two maintainer-facing sections. Recorded to `BACKLOG.md` rather than claimed as FR4
satisfied-in-full.

---

## Step 4a — The elective tier's three levers (D7)

Static only. **All 17 alignment sources scored** — the completeness gate is met; the set is
11 conventions + 4 abstractions + `glossary.md` + `task-nesting.md`, totalling **113,857 B**.

### M3 coverage — 8 of 17, confirmed at HEAD

`grep -c '^## Convention'` over all 17. **Present in 8**: `session-hygiene`, `hash-updates`,
`tmp-paths`, `subagent-tool-selection`, `docs/git-path-output`, `docs/cross-doc-references`,
`docs/perl`, `docs/design-alignment`. **Absent in 9.**

The design predicted the three convention-file absences (`shell-hygiene`,
`docs/commit-messages`, `worktree-process`) — **confirmed, no deviation**. The other six
absences are all the non-convention sources: the four abstractions use
`## Index Entry` / `## What it is` / `## Where it is realised` / `## Where it leaks`; the
glossary and `task-nesting.md` have no such shape at all. **Scoring 8-of-11 would overstate
E2/E3's reach by roughly half.**

### Four-part test, per source

| source | bytes | §§ | sections *needed* | verdict |
|---|---|---|---|---|
| `.cwf/docs/glossary.md` | 18,351 | 31 | **unknowable** | **stays whole — fails crit. 1** |
| `.cwf/docs/conventions/tmp-paths.md` | 15,747 | 8 | 1 | clears |
| `docs/conventions/design-alignment.md` | 9,214 | 9 | 1 | clears |
| `.cwf/docs/conventions/shell-hygiene.md` | 9,333 | 5 | 2 | clears (marginal, no `## Convention`) |
| `.cwf/docs/conventions/subagent-tool-selection.md` | 8,144 | 6 | 1–2 | clears |
| `.cwf/docs/conventions/worktree-process.md` | 7,592 | 7 | 2 | clears (marginal, no `## Convention`) |
| `.cwf/docs/conventions/hash-updates.md` | 7,186 | 11 | **6** | **stays whole — fails crit. 4** |
| `.cwf/docs/conventions/session-hygiene.md` | 7,113 | 9 | 1 | clears |
| `docs/conventions/cross-doc-references.md` | 6,968 | 6 | 1 | clears |
| `docs/conventions/commit-messages.md` | 4,822 | 15 | **5** | **stays whole — fails crit. 4** |
| `.cwf/docs/system-metaphors/task-nesting.md` | 4,149 | 5 | whole | stays whole — metaphor, read end-to-end |
| `docs/conventions/perl.md` | 3,468 | 5 | 1 | clears |
| `docs/conventions/git-path-output.md` | 2,857 | 6 | 1 | clears |
| `.cwf/docs/abstractions/wf-phase.md` | 2,453 | 4 | whole | **nothing to save — fails crit. 4** |
| `.cwf/docs/abstractions/decimal-hierarchical-numbering.md` | 2,234 | 4 | whole | nothing to save |
| `.cwf/docs/abstractions/structural-map-context-inheritance.md` | 2,184 | 4 | whole | nothing to save |
| `.cwf/docs/abstractions/central-template-pool.md` | 2,042 | 4 | whole | nothing to save |

**17 of 17 rows present with an outcome and a reason.** Sections *needed* is measured, not
the largest section — the two diverge on exactly `hash-updates.md`, the file that has
already caused one mis-score.

The two pre-scored cases held on re-derivation and are not silently re-scored:
- **glossary** — 18,351 B, always in the set (`applies-when: n/a (terminology)`), fails
  criterion 1 because which term is needed is not knowable in advance. **16% of the tier;
  caps E2's ceiling on its own.**
- **`hash-updates.md`** — imperatives across **six** sections, not the four the design
  estimated. Worse for E2 than predicted; the break-even case, and evidence against blanket
  conversion coming from the most convertible-looking file.

### Lever verdicts

- **E1 — fetch fewer files: *unmeasurable from static evidence*.** Both filters already
  exist; residual headroom depends on per-run open counts. **Needed**: reviewer transcripts
  captured fresh. **Sufficiency guard, recorded alongside the saving**: E1's failure mode is
  an applicable source that did not load — a false negative invisible to the reviewer and
  to every gate. Correctness precedes cost.
- **E2 — fetch less of each file: *confirmed, bounded*.** Convertible remainder ≈ 70 kB
  across nine files; at ~25% section fraction the ceiling is ≈ 53 kB ≈ 13k tokens, and only
  on files a given review opens. Four files (glossary, `hash-updates`, `commit-messages`,
  the four abstractions) are excluded on the test's own criteria.
- **E3 — inline the section body: *rejected, with figures*.** It moves content from
  elective (opened by choice, once, ~0.1× cached) into resident (every reviewer, every
  parallel MAP, every turn). ~6.4 kB of inlined `## Convention` bodies against a ~6.2 kB
  index roughly doubles a structure whose purpose is to be small, buying one fetch turn per
  opened file. Worst of the three on the trust boundary. A narrow CwF-provenance-only
  variant is not refuted; the general form is.

### Both cost terms, with price factors
Saving = resident bytes × turns resident × parallel contexts, at **~0.1×** for cached
re-reads. Cost = each added fetch turn at **~5×** output, plus its tool result and every
subsequent re-send. **"Context is cheap, turns are expensive" is a trade-off, not a law** —
it inverts as the fetch count climbs, which `hash-updates.md` (6 fetches) and
`commit-messages.md` (5) demonstrate directly.

Worth noting: `.cwf/docs/conventions/subagent-tool-selection.md` § "Reading part of a file,
not the whole of it" states the slogan bare as the opening of criterion 4 — and then
immediately requires counting **both** terms. The convention is right; the quotable
half-sentence is what travels, and it travelled into this task's own design before review
caught it. Not filed as a defect (the qualification is co-located and sufficient), recorded
here as the observed failure mode.

The four constraints every recommendation must carry — trust boundary, fail-open, consumer
edit, abstraction relationship — are specified in Step 7 and detailed in `c-design-plan.md`
§ "D7 — The elective tier's levers, and what the audit can actually establish". Cited, not
restated.

---

## Step 5 — The residual edit (FR4)

Arithmetic by citation: `c-design-plan.md` § "D5 — Withheld-Bash residual: delete the
copies, add nothing (FR4)", as amended by `d-implementation-plan.md` § "Supersedes
`c-design-plan.md` § "D5": the clause is required, not optional".

**Write sequence held**: `chmod u+w` → edit → `chmod 0444`. All six back at `0444`; none
raised. The known failure mode (bump to 0644, forget the clamp) did not occur.

**Deleted** at five sites — paragraph plus its single trailing blank line. `grep -rn
"intentionally withheld" .claude/agents/` returns **zero hits**. No replacement text; the
preceding "Shared rules: see …" paragraph and the following `## Inputs (from caller)`
heading close up.

**Added**, inside `.cwf/docs/skills/cwf-agent-shared-rules.md` § "Tool-tier preference",
tier 2:

> **If your grant omits Bash**, the reader is invoked through Bash and so is unavailable to
> you: use `Read`/`Grep`, which for you are the primary and correct path, not a degraded
> fallback. Do not ask for Bash.

Placed *inside tier 2* rather than at the section foot, because tier 2 is the
markdown-reader nudge that makes the caveat necessary. Co-location is the point — see the
ground-3 correction below.

**Wording corrected after review.** The first draft read "this tier is unavailable to you:
use Read/Grep instead, and do not ask for Bash." Two defects, both found by the misalignment
reviewer:

1. **It over-claimed.** Tier 2 is "Skills", which also covers slash-command skills needing
   no Bash. Only the *helper* is Bash-invoked. The canonical statement at
   `.cwf/docs/conventions/subagent-tool-selection.md` § "Convention" is helper-scoped; the
   clause is now too.
2. **It restored the reading the convention exists to deny.** "unavailable … use Read/Grep
   instead" is the degraded-fallback framing; the convention says those tools are for that
   agent "the **primary and correct path**, not a degraded fallback", and
   `b-requirements-plan.md` § "Constraints" quotes exactly that wording. The requirement
   captured the framing and the first draft lost it. Since the whole point of the change is
   that this is now the single resident statement, this is the copy that gets read.

A few bytes against a ~2% ceiling is the right trade. `t/reviewer-report-contract.t` TC-C1a
now asserts the framing survives, so a future re-word cannot quietly drop it again.

**Inclusion bar** (`cwf-agent-shared-rules.md` § "Inclusion bar"): passes both gates — binds
five agent roles (≥2), and is rooted in `.cwf/docs/conventions/subagent-tool-selection.md`
§ "Convention".

### Correction — "Supersedes" ground 3 was wrong
`d-implementation-plan.md` ground 3 claimed the markdown-reader Bash caveat "lives only in
the elective hop-2 doc". **False at HEAD**: `.cwf/docs/skills/cwf-agent-shared-rules.md:54`
already carried "(or `Read`/`Grep` without Bash)". The accurate statement: the caveat was
**resident but not co-located** — a parenthetical in a *different* section's anti-pattern
table, forty lines from the tier-2 nudge, phrased as a substitution note rather than
addressed to a Bash-less reader. **Grounds 1 and 2 are unaffected and the clause remains
justified**; the ground-3 wording did not survive contact with the tree, and the corrected
version is what the `BACKLOG.md` item records.

### The other side of the trade, priced (added after review)
The best-practice reviewer's charge was that the changeset priced one term and decided on
the other. Fair. The arithmetic, from word counts rather than a measurement:

The deleted paragraph is ~40 tokens; the added clause ~35. Per Bash-less reviewer: −40 in
its own body, +35 in shared rules ⇒ **≈ −5**. Per Bash-granting reviewer: **+35** (shared
rules is loaded by all ten, five of which grant Bash). Across one exec MAP — four Bash-less
lenses plus `cwf-security-reviewer-changeset` — that is `4×(−5) + 35` ≈ **+15 tokens. The
byte case is net zero within the error of the estimate, and possibly slightly negative.**

**So the edit is not justified on bytes, and this file should not have implied it was.**
What it buys is single-sourcing (FR4, `docs/conventions/design-alignment.md`): five copies
that had *already* drifted apart in wording become one statement that cannot. What it costs
is **position** — the rule moved from a bold-led paragraph at position 2 of a short agent
body to a sentence inside item 2 of a five-item list in an 8,702 B doc. That is a real loss
of salience and it is not recovered by the byte argument.

Weighed: correctness outranks cost, the drift the copies had already suffered is evidence
the single-source concern was live rather than theoretical, and TC-C1a now gates the clause's
content. The trade stands — but it stands on single-sourcing, not on tokens.

**And "resident" was doing too much work in Step 4's survivor argument.** Shared rules is
one Read behind a pointer, not text carried in the definition itself; the rule moved from
guaranteed-loaded to pointer-conditional. What makes that acceptable is **co-location** with
the nudge that creates the hazard, not residency. Worth recording because the
mis-classification inflates the resident tier — which makes de-duplication look *better*
than it is, and the conclusion drawn was that de-duplication is **not** the lever. A
rejection reached under a bias favouring the rejected option is safe, so the finding stands;
the reasoning under it now says co-location.

### NFR3 not met, recorded rather than quietly dropped
`b-requirements-plan.md` NFR3 asks that each consolidated rule be addressable as a named
section, so a Read/Grep-only reader can fetch it without reading the file entire. The clause
landed *inside* § "Tool-tier preference", not under a heading of its own — so it is
addressable only at whole-section granularity. This is the lever the audit itself recommends
(E2) being weakened for the one file the audit edits.

Accepted deliberately: a heading per clause would fragment a five-item list that reads as a
sequence, failing partial-read criterion 2 for the sake of criterion 1. The trade is the
same one Step 4a scores against `hash-updates.md`. Recorded as an unmet NFR, not as a
satisfied one.

### Residual risk, framed correctly
The deleted paragraph **documented** a control; it was not the control. The enforced
boundary is the frontmatter `tools:` allowlist — prose cannot grant Bash and its absence
cannot revoke it. What remains is a **noise** risk (an agent wasting a turn asking for a
tool it cannot have), not an escalation risk. Recorded so a future reader does not restore
the paragraph on a mistaken security rationale.

### FR5(a)/AC5 disposition
Option C-minimal leaves no text at the five sites, so AC5 is satisfied **vacuously** there.
Adding a citation per site purely to satisfy the gate would land ten `SectionRefs`-scoped
citations for no reader benefit and contradict the arithmetic. Stated, not resolved
silently.

---

## Step 5a — Unplanned: a test asserted the deleted paragraph's presence

**Not in `d-implementation-plan.md` § "Files to Modify".** `t/exec-changeset-reviewers.t`
TC-2 carried `like($txt, qr/Bash is intentionally withheld/)` for all three lens reviewers.
`prove -r t/` went red: 1 failure, 3 sub-assertions.

The plan's file list was derived from `script-hashes.json` and a `grep` of `.claude/` and
`.cwf/` — **it never swept `t/`**. A test that encodes the *presence* of text a task
intends to delete is invisible to that method.

Fixed, not disabled — the standing rule is to fix tests, never disable them. **The first fix
was wrong and the review caught it** — recorded here because the second version is the one
that holds:

**First attempt (rejected).** Invert TC-2's assertion in place and add a TC-2a beside it.
Three reviewers independently killed this:

- **It gated 3 of the 5 edited files.** `@LENSES` in `t/exec-changeset-reviewers.t` is a
  hardcoded `qw(improvements robustness misalignment)`. `cwf-best-practice-reviewer-changeset`
  (present only as `$PRECEDENT`, read for its `tools:` line) and
  `cwf-plan-reviewer-best-practice` are outside the loop. A restored copy in either would
  have passed green — while the comment I had written claimed the gate guarded against
  exactly that.
- **TC-2a's second assertion never checked what its name claimed.**
  `qr/If your grant omits Bash.*?do not ask for Bash/s` mentions neither `Read` nor `Grep`,
  so deleting the substitute would have left it green — and the substitute is the fail-safe
  half, the part that keeps a Bash-less reviewer *working* rather than merely stopping it
  asking. Worse, `/s` over the whole file let the two phrases match across a section
  boundary, defeating the co-location the clause depends on.
- **It hand-rolled a Markdown section parser** (`/^## Tool-tier preference\n(.*?)^## /ms`)
  in a repo that ships two fence-aware extractors — inside a task about single-sourcing,
  scraping the very section that tells agents to use the reader *because* `#` inside a fence
  is not a heading.

**Second attempt (shipped).** The gate moved to `t/reviewer-report-contract.t`, which was
written for Task 243's structurally identical de-duplication and already derives all ten
definitions from `CWF::Common::changeset_reviewers()` — one owner, no second list:

- **TC-C2** gains one `unlike` inside its existing ten-definition loop. That covers all five
  removal sites *and* the five that must never grow one, for one line.
- **TC-C1a** (new) asserts the rule survives at its single home, with the section body taken
  from `cwf-markdown-reader section` rather than a regex, and every assertion scoped to the
  section rather than the file. Four checks: the clause is in § "Tool-tier preference", it
  names `Read`/`Grep`, it forbids the ask, and it keeps the "primary and correct path"
  framing.
- `t/exec-changeset-reviewers.t` simply **drops** the old `like`, with a comment recording
  why the assertion does not live there.

Net: −15 lines against the first attempt, five sites gated instead of three, no hand-rolled
parser. One live failure was found and fixed in the process — `qr/primary and correct path/`
failed against the hard-wrapped source; the pattern is now whitespace-tolerant, so a re-flow
cannot redden the gate for the wrong reason.

Neither test file is hash-tracked, so no hash entry follows.

---

## Step 6 — Integrity reconciled in the same change (FR8)

Per `.cwf/docs/conventions/hash-updates.md` § "How (mechanical, in order)": `sha256sum` →
hand-edit the six `sha256` entries → `cwf-manage validate`.

| file | pre → post sha256 (first 8) |
|---|---|
| `cwf-best-practice-reviewer-changeset.md` | `4d5fd1c9` → `95d6f445` |
| `cwf-improvements-reviewer-changeset.md` | `43251e35` → `485ee796` |
| `cwf-misalignment-reviewer-changeset.md` | `c99323e9` → `13969ee7` |
| `cwf-robustness-reviewer-changeset.md` | `b02c1f24` → `c9de80bd` |
| `cwf-plan-reviewer-best-practice.md` | `9fd7b0db` → `1ded950f` |
| `cwf-agent-shared-rules.md` | `ac5697e8` → `cdb465f5` |

- `cwf-manage validate`: **OK**
- Permissions: all six `0444`, **none raised**
- `prove -r t/`: **PASS**, 89 files, 1,424 tests (was 1,423 — TC-2a adds one)
- `git diff --name-status`: six `M` for the edited files + `M script-hashes.json` +
  `M t/exec-changeset-reviewers.t`. **No `A`, no `R`.**

**Deviation from the plan's own check**: the plan predicted "exactly six `M` lines and
nothing else". Eight, because of the hash file (always expected) and the unplanned test fix
(Step 5a). No new or renamed path, so FR8's property — no unrecorded instruction home —
holds; the narrowed name-status check establishes it, and the full enumeration stays
deferred as the plan recorded, to be reinstated the moment a task here adds a file.

---

## Step 7 — Dispositions (FR7)

Written to `BACKLOG.md`, committed with this phase:

1. **Hoist item — RESOLVED.** Verdict block by Task 243, withheld-Bash residual by Task 249.
   Two corrections recorded with it: the population is the five *Bash-less* reviewers (not
   "the five changeset reviewers" — `cwf-security-reviewer-changeset` grants Bash), and the
   copies were reworded, not byte-identical.
2. **Audit item — disposition recorded**: the four-tier table, the ~2% ceiling, the
   ~114 kB-behind-6 kB finding, all three lever verdicts with both cost terms and price
   factors, the four mandatory constraints, and the known misses.
3. **Hop-3 closure fails** — filed as a bound on the audit, with the load-path-vs-reachability
   question to settle.
4. **The withheld-Bash rule is stated at four further sites** — with the ground-3
   correction, and the two maintainer-facing sections explicitly *not* proposed for removal.
5. **`docs/conventions/design-alignment.md` has no row for `.cwf/docs/skills/`**.
6. **`SectionRefs` does not reach `implementation-guide/**`** — filed **as a boundary with
   its rationale**, not as a gap: widening it would fail an adopter's `cwf-manage validate`
   on text the convention never bound, and a chronically red integrity gate is how sha256
   and permission signals get trained into noise.

The Task 248 markdown-reader regression is folded into item 4 rather than filed separately,
because the audit established it was mis-stated: the caveat was resident but not co-located,
and this task's clause fixes the withheld case at its source.

---

## Step 8 — Ungated citations resolved (D6)

`CWF::Validate::SectionRefs::_scoped_files` globs `.cwf/*.md`, `.cwf/*.md.template`,
`.claude/agents/cwf-*.md`, `.claude/rules/cwf-*.md`, `.claude/skills/cwf-*` — **not**
`implementation-guide/**`. Citations in this file are ungated, so they were checked by hand
with one `cwf-markdown-reader sections` call over the cited set.

**Confinement for this step, stated on its own** (the set is citation targets, not corpus
members, and carries no `followed` mark to inherit): every cited path resolves inside the
repository root before being passed to the reader. `SectionRefs::validate` takes only
`$git_root` and derives its own list, so there is no file-list entry point to borrow — the
reader is the reuse, not the validator.

**All cited headings verified to exist**: `hash-updates.md` § "Convention",
§ "How (mechanical, in order)", § "Pre-refresh verification", § "What NOT to build";
`alignment-review.md` § "The consumption rule", § "Paths named inside an entry are data
too", § "Why these agents have no Bash"; `subagent-tool-selection.md` § "Convention",
§ "Reading part of a file, not the whole of it"; `cwf-agent-shared-rules.md`
§ "Tool-tier preference", § "Inclusion bar", § "Report contract (all reviewer agents)".

---

## Deviations from Plan — summary

| # | plan said | actual | consequence |
|---|---|---|---|
| 1 | hop-3 closure holds | it does not — ≥10 further in-repo docs | audit bound recorded; figures use load-path |
| 2 | five copies verbatim-identical | reworded; line 2 varies three ways | match basis corrected; survivor wording checked |
| 3 | ground 3: caveat "only in the elective hop-2 doc" | resident at `shared-rules:54`, but not co-located | ground restated; clause still justified |
| 4 | six files to modify | eight (+ hash file, + a test) | Step 5a; name-status check re-derived |
| 5 | `hash-updates.md` spans "four-plus" sections | six | E2 scored worse than predicted |
| 6 | per-entry `cost:` field | tier-multiplier table + tier per entry | recorded in Step 4; NFR2 holds |
| 7 | FR6 count → one statement | agent-body copies 5→0; 4 statements survive | recorded honestly, not claimed satisfied |
| 8 | clause wording settled at exec | first draft over-claimed and lost the convention's framing | re-worded after review; TC-C1a gates the framing |
| 9 | gate added to `t/exec-changeset-reviewers.t` | that file covers 3 of the 5 edited agents | gate moved to `t/reviewer-report-contract.t` (all ten) |
| 10 | dispositions as in-place `BACKLOG.md` edits | `backlog-manager retire` is the shipped mechanism | both source items retired to `CHANGELOG.md` |

---

## Changeset Review MAP

Five reviewers launched in parallel; `security-review-classify --dir … --expect
security,best-practice,improvements,robustness,misalignment` reconciled all five. No
`missing:` line, no `capture-absent`. `reduction: present` — the changeset was reduced
(3 wf files) and declares its omissions in-band.

Prep: `security-review-changeset` exit 0, 1,557 lines / 260 production, anchor `05d5957`,
includes uncommitted. `best-practice-resolve` 5 matched entries. `alignment-resolve` 12
entries.

### Security Review
**State**: no findings
Report: `<scratch>/task-249/security-review-output-implementation-exec.out`
(Not read, per the classifier contract — the verdict came from disk.)

### Best-Practice Review
**State**: findings
Report: `<scratch>/task-249/best-practice-review-output-implementation-exec.out`
Four findings: salience loss on relocation (Buried Gotchas); effective density halves as the
clause reaches five readers for whom it never fires, with the net-delta arithmetic unstated;
NFR3 per-rule section addressability unmet; TC-2a hand-parses Markdown (raised at low
weight, with a counter-argument stated).
**Actioned**: net delta now priced in Step 5 and the byte case withdrawn as the
justification; NFR3 recorded as unmet; parser finding folded into the Step 5a rework.

### Improvements Review
**State**: findings
Report: `<scratch>/task-249/improvements-review-output-implementation-exec.out`
Five findings plus one advisory: the gate belongs in the existing all-ten
`t/reviewer-report-contract.t` (and covered only 3 of 5 edited agents where it was);
TC-2a hand-rolls section slicing over two shipped extractors; ~105 `BACKLOG.md` lines
restate `c-design-plan.md` § D7 against an established citation pattern in the same file;
two new backlog items duplicate open ones.
**Actioned**: all five. Test moved and widened; backlog analysis retired to `CHANGELOG.md`
and replaced with a compact citing item; both duplicates cross-referenced.

### Robustness Review
**State**: findings
Report: `<scratch>/task-249/robustness-review-output-implementation-exec.out`
Five findings: the gate covered 3 of 5 edited files while its comment claimed otherwise;
TC-2a's substitute-naming assertion never checked the substitute and was whole-file scoped;
hand-rolled section extraction; only one of the two source items dispositioned in the fields
the tooling reads; "resident" overstates the delivery mechanism (advisory, bias-safe).
**Actioned**: all five. Findings 1 and 2 were the ones it flagged as worth acting on and
both were real — see Step 5a.

### Misalignment Review
**State**: findings
Report: `<scratch>/task-249/misalignment-review-output-implementation-exec.out`
Five findings: the surviving clause diverged in scope and framing from
`.cwf/docs/conventions/subagent-tool-selection.md` § "Convention"; `backlog-manager retire`
exists for the disposition the changeset hand-edited; hand-rolled section extraction; the
new four-tier vocabulary is unglossed; one abbreviated intra-repo citation.
**Actioned**: all five. The clause was re-worded, both source items retired via the helper,
the vocabulary seeded as a backlog item ordered behind the abstraction question, and the
citation expanded to repo-relative form.

### Post-review state
`cwf-manage validate`: **OK**. `prove -r t/`: **PASS**, 89 files, 1,424 tests.
`.cwf/docs/skills/cwf-agent-shared-rules.md` re-hashed after the wording correction
(`cdb465f5` → `734e32de`); permissions back at `0444`.

**No finding was rejected.** Where a reviewer's charge was partly wrong it is recorded with
the correction rather than dropped — the "resident" finding is the example: the reviewer was
right that the classification is loose, and right that the resulting bias favours the
option the audit rejected, which is why the conclusion survives.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**
