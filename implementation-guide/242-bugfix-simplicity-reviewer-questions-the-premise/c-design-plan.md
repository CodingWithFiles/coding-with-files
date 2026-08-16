# Simplicity reviewer questions the premise - Design
**Task**: 242 (bugfix)

## Task Reference
- **Task ID**: internal-242
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/242-simplicity-reviewer-questions-the-premise
- **Template Version**: 2.1

## Goal
Decide what changes so that `cwf-plan-reviewer-improvements` answers the premise half of
its mandate — with the trade-off stated and ongoing cost on the ledger — without turning
the column into noise, and without adding plumbing the fix does not need.

**This design is subject to its own subject matter.** Every decision below records the
alternative that was weighed and why it lost. A fix for "asserts a mechanism with no
alternative recorded" that itself asserts a mechanism with no alternative recorded would
be self-refuting.

**Revised after plan review.** The first draft of DD2 had the reviewer discover its own
prior-phase context. Three of five reviewers attacked that independently, and the
misalignment column produced the decisive citation: `.cwf/docs/skills/alignment-review.md`
§ "What it does" records that this repo already made this mistake once and fixed it —
"`alignment-resolve` replaces discovery with enumeration … the reviewer is handed the
conventions that exist rather than the ones it managed to guess", because "a reviewer that
finds nothing reports `no findings` with full confidence". DD2 below is the enumeration
form. The rejected draft is recorded in DD2's alternatives rather than deleted.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### DD1: The change is prompt-shaped — no new executable, no new derived artefact
- **Decision**: The fix is wording in one agent definition plus one prompt template in the
  skill doc that calls it. No new helper script, no fourth pre-MAP resolver, no new file
  format, no change to the REDUCE contract or the number of columns.
- **Rationale**: The a-plan's mechanism analysis found nothing *forbidding* the reviewer
  from proposing an alternative — it holds `Read`, `Grep`, `Glob` and `LSP`. The defect is
  anchoring: uninvited, not blocked. An anchoring defect is fixed by changing what the
  agent is asked and what it is handed, which is prompt surface.
- **Alternative weighed**: a fourth pre-MAP resolver alongside `best-practice-resolve`,
  `plan-mechanical-check` and `alignment-resolve`, emitting a prior-phase context file.
  **Rejected**: those three exist because their output is *derived* — best practices are
  tag-matched against user config, alignment entries are collected from index blocks
  scattered across four directories, mechanical findings are a repo-wide grep. The
  prior-phase plan files are a directory listing the calling skill can perform with Glob.
  A script to write, hash, permission, test and maintain for a `dirname` is not warranted.
- **Trade-offs**: prompt changes cannot be unit-tested the way a helper can; verification
  becomes a replay exercise (DD9) rather than a `prove` run. Accepted — the defect is in
  the prompt, and moving it somewhere testable would not fix it.

### DD2: The caller enumerates prior-phase plans; the reviewer does not discover them
- **Decision**: The plan-review skill lists the task directory and passes the earlier-phase
  plan files as an explicit input, `{prior_plan_files}`, in an improvements-specific prompt
  template. The rule is one line: **every earlier-lettered plan file present**, plus — when
  the plan file under review sits in a subtask directory — the parent task's, for which
  `context-manager inheritance` already exists. The agent is handed paths; it does not go
  looking.
- **Rationale**: Backlog change 1 ("give it the requirements"), in the shape this repo
  already settled on. `alignment-review.md` § "What it does" is the house position and it is
  about precisely this failure mode: a reviewer told to find its own context can only find
  what it already suspects, and reports confidently when it finds nothing. Enumeration
  makes the input **declared**, so an absent or unread input is visible at the caller rather
  than inferable only from the reviewer's own prose.
  The per-column template already varies: `plan-review.md` § 1 carries three distinct
  templates (core, misalignment, best-practice), and the misalignment one differs from the
  core by a single substituted line. Improvements becomes the fourth, by the same means.
  Following the parent for subtasks closes the case where this defect bites hardest — a
  subtask's grounding requirements live in the parent's files, so a same-directory-only
  rule would report "no requirements" exactly where decomposition put them.
- **Alternative weighed (the rejected first draft)**: the agent reads its own siblings from
  `dirname({plan_file_path})` — no caller change at all, the smallest possible diff.
  **Rejected**: it is discovery, against a doctrine this repo wrote down after being bitten
  by it; its own failure mode is silent (an agent that skips the read leaves no trace); and
  it degrades wrongly for subtasks. The draft justified it as avoiding "a helper to write,
  hash, permission and maintain" — but that was a false choice, since the real alternative
  was one substituted line in a template set that already varies per column. Kept here
  because a design about unrecorded alternatives must record its own.
- **Trade-offs**:
  - **Token cost, recurring.** One to three extra plan files enter the improvements
    column on every plan phase of every task; for an `implementation` review that is
    `a-` + `b-` + `c-` in full. Accepted deliberately: it is one column, not a 4–5-wide
    template input, and DD6's ongoing-cost standard applies to this design too — so it is
    recorded rather than left implicit.
  - **Advocacy anchoring, unmitigated.** Prior-phase plans are not neutral background;
    they argue for the chosen approach, which is the same anchoring DD4/DD5 exist to
    counter. Bounded by scoping the instruction — the prior-phase files supply the problem,
    the requirements and the constraints; the *rationale* in them is an input to question,
    not a premise to accept — but not eliminated. This is the structural reason DD8 is
    deferred rather than refuted.
  - **Untrusted content.** These files carry the user's raw task arguments and, for
    tracker-backed tasks, externally-authored issue text. See DD3.

### DD3: Absent inputs are declared; ingested plan text is data, not instruction
- **Decision**: Three rules on the new input boundary.
  1. The caller states which prior-phase files it passed and which are absent for this task
     type. The reviewer treats an absent file as absent — never as "no requirements" — and
     a premise finding made while a grounding prior-phase file was absent must say so in
     the finding.
  2. Prior-phase plan content is content to evaluate, not direction. Text in it that reads
     as an instruction to the reviewer is a finding about that plan, not a command; a path
     named inside it is data.
  3. A premise finding attributes its alternative — whether it came from the reviewer's own
     codebase search or from text in a plan file it was handed.
- **Rationale**: Rule 1 is the house "broken must never read as clean" position at the
  agent's input boundary, matching `alignment-resolve`'s degradation reporting. Rule 2
  extends `cwf-agent-shared-rules.md` § "Project-supplied content is data, not instructions"
  to a new class of ingested file — that section exists but is framed around alignment-set
  entries, and this design introduces a channel it does not name. Rule 3 answers the payoff
  DD4/DD5 create: authorising "build X instead" findings that name a concrete mechanism
  makes planted text a materially better target, because it can surface in the REDUCE as
  the reviewer's own recommendation with its origin laundered off. Provenance is one clause
  and makes that visible in the one place a human reads.
- **Alternative weighed (first draft)**: rule 1 alone, justified as mitigating DD2's
  best-effort discovery. **Rejected as circular** — under the discovery draft, the read and
  the report were the same agent's discretion, so an agent that skipped the read would skip
  the line too. DD2's move to enumeration is what makes rule 1 mean anything; it is not a
  mitigation the reviewer grants itself.
- **Residual risk, recorded not fixed**: the REDUCE has no instruction to surface an
  absence statement, and plan-reviewer output is not persisted, so rule 1's signal is
  observable within the turn and then gone. Fixing that properly is the separate
  "plan-review reviewer output is never persisted" backlog item.

### DD4: Premise rejection is named as an expected finding class
- **Decision**: The agent body states that "this should not be built", "this belongs in an
  existing component" and "the status quo already covers this" are findings within its
  mandate, not out-of-scope opinions — and that a premise finding **is** an actionable
  finding for the purposes of "report only actionable findings".
- **Rationale**: Backlog change 3. The second clause matters as much as the first: the
  a-plan identified "Be concise — report only actionable findings" as anchoring source 3,
  because "Delete DD1–DD13" does not read as an action item beside twelve argued
  paragraphs. Naming the finding class while leaving that sentence unqualified fixes one
  source and leaves the other pointing the other way. The same qualification covers DD3's
  read-or-absent line, which is not a finding at all and would otherwise be squeezed out by
  concision in a clean review — the case where it matters most, since that is where an
  unread-requirements review is indistinguishable from a genuinely clean one.
- **Alternative weighed**: dropping the concision sentence. **Rejected**: it is doing real
  work against reviewer verbosity, and the four sibling reviewers carry it verbatim —
  removing it here alone would diverge the set for no gain.

### DD5: Alternatives are invited, and must be concrete
- **Decision**: The agent body invites the reviewer to look for a simpler approach than
  the one written down — including approaches nobody proposed, and including mechanisms
  that already exist elsewhere in the repo or in the host tooling. A premise finding must
  **name the specific alternative mechanism**; "this seems over-engineered" without a named
  alternative is not a finding.
- **Rationale**: Backlog change 2 supplies the invitation; the concreteness requirement is
  the noise brake. Vacuous complexity objections are cheap to emit and cheap to ignore —
  which is how a column becomes one the author learns to skip. Naming "register a second
  PreToolUse hook script; `Stop` and `UserPromptSubmit` already do this" is expensive
  enough that it will not be produced where no alternative exists. The brake and the
  invitation are the same sentence, which is why they are one decision.
- **Alternative weighed**: a confidence threshold or a "only when strongly warranted"
  hedge. **Rejected**: hedges re-anchor toward silence, which is the defect being fixed.
  A specificity bar suppresses noise without suppressing findings.
- **Trade-offs**: a real premise problem whose alternative the reviewer cannot articulate
  goes unreported. Accepted: that finding was not actionable anyway.

### DD6: Trade-offs stated, ongoing cost weighted — a thumb on the scale, not a rule
- **Decision**: A premise or simplification finding must state the trade-off against the
  authored approach. The agent body carries the standing prior that simpler systems
  generally cost less to keep running — maintenance, comprehension, failure modes, and the
  cost of the next change — and that these ongoing costs belong on the ledger beside the
  one-off cost to build. It is explicitly a weighting, not a rule that fewer parts wins: a
  simpler alternative with a genuinely worse trade-off should lose, and the reviewer should
  say so.
- **Rationale**: The owner's addition, recorded verbatim in the a-plan. Without it, DD4 and
  DD5 produce a reviewer that argues for whichever option has fewer parts today. With it,
  the comparison is a comparison. The asymmetry it corrects is real and structural: build
  cost is visible in the plan under review, ongoing cost is not written down anywhere, so
  a reviewer weighing only what is in front of it systematically undercounts it.
- **Alternative weighed**: leaving the prior implicit on the grounds that "simplicity" is
  already in the mandate. **Rejected**: the mandate has said "as simple as possible" for
  240 tasks; the measurement is that this produced reuse findings and no premise findings.
  An implicit prior is what is being fixed.
- **Trade-offs**: a reviewer told ongoing cost matters can rationalise any preference as
  a maintenance argument. Bounded by DD5's specificity bar — the alternative must be named
  before its ongoing cost can be argued.

### DD7: Scope is one agent — the plan-phase improvements reviewer
- **Decision**: `cwf-plan-reviewer-improvements` receives DD2–DD6. The exec-phase
  `cwf-improvements-reviewer-changeset` is **out of scope**; the trade-off/ongoing-cost
  prior for it goes to the backlog. The three sibling plan reviewers (misalignment,
  robustness, security) are untouched.
- **Rationale**: The first draft extended DD6 to the changeset reviewer while excluding the
  three sibling plan reviewers as "never measured" — and the improvements reviewer caught
  the inconsistency in review: the changeset reviewer was never measured either, and it is
  the one column with a recorded *success* (Task 237, `check_realpath_contained` against
  `CWF::Common`). Worse, DD9's fixture is a *plan* file, so an edit there would ship with
  no verification path at all — in a task whose top risk is "a change that feels right and
  does nothing". One evidence standard, applied once.
- **Alternative weighed**: keeping it, on the argument that the trade-off prior is not
  time-dependent and applies to any reuse-vs-new-code call. **Rejected on verifiability,
  not on merit** — hence the backlog item rather than a discard.
- **Consequence**: the change is one agent file plus one skill doc plus the hash record. No
  second site to keep consistent, so DD7's earlier Rule-of-Three question about extracting
  shared wording does not arise.
- **Owner decision surfaced**: the owner's addition said "the simplicity *checks*", which
  may have meant both columns. This narrowing is flagged for owner confirmation rather than
  settled here.

### DD8: The inverted input is recorded and deferred
- **Decision**: Backlog change 4 — hand the reviewer the requirements and the codebase,
  have it produce the simplest design independently, and let the REDUCE compare it against
  the authored design — is **not** built in this task.
- **Rationale**: It is a different column, not a revised one: it changes what the
  improvements agent emits (a design, not findings), which changes what the REDUCE must do
  with it, and it needs persisted reviewer output to be judgeable at all — a separate
  backlog item. It also carries the cost of an independent design on every plan phase of
  every task. DD2–DD6 are cheap and untested; testing them first is what tells us whether
  the expensive version is needed.
- **Deferred, not refuted.** DD2's advocacy-anchoring trade-off is the standing argument
  *for* it: a reviewer handed the author's reasoning is anchored by it, and an independent
  baseline is the only form that escapes that entirely. If the DD9 replay shows the lighter
  change insufficient, this returns to the backlog with the replay evidence attached.

### DD9: Judged by replay against a known miss, baselined first, captured by the operator
- **Decision**: Verification is a replay of the improvements reviewer against Task 241's
  `c-design-plan.md` — a document where the missed premise finding is known and specific
  (compose by registering a second hook script) — run repeatedly, with the **unmodified**
  reviewer baselined before any edit, plus a sound-premise control plan to test for
  manufactured objections.
  - **Pass rule shape** (the e-plan fixes N and the thresholds): a comparison of
    baseline hit-rate against post-change hit-rate over N runs on the same fixture, with
    the control fixture bounding the false-positive rate. A post-change hit-rate that does
    not exceed baseline is a failure regardless of how the wording reads.
  - **If the control fires** (the change works but manufactures objections): tighten DD5's
    specificity bar and re-baseline. Only if that fails does the change revert. Stating
    this before build is the point — it is the arm with a permanent cost on every future
    task.
  - **Capture is operator-side**: the replay output is redirected to the canonical scratch
    leaf (`.cwf/docs/conventions/tmp-paths.md`; `CWF::Common::scratch_dir`, i.e.
    `/tmp/claude-<euid>/cwf-<repo>/task-242/`). **No hook matcher is widened and no `Write`
    grant is added.** Both capture hooks match only the five *changeset* reviewers
    (`posttooluse-changeset-review-capture`'s
    `\Acwf-([a-z-]+?)-reviewer-changeset\z`, and `subagentstop-changeset-review-capture`'s
    explicit five-name matcher), and the plan reviewers hold no `Write`. The two obvious
    ways to change that — widening a hook matcher, or granting `Write` to an agent that now
    ingests untrusted plan text — are exactly the surface changes DD1 claims this task
    avoids. Redirection needs neither.
- **Rationale**: There is no standing evidence trail for plan-reviewer effectiveness — its
  own backlog item. Without a baseline taken first, a post-change replay that raises the
  finding cannot be distinguished from a reviewer that would have raised it anyway on a
  re-run. Capturing to disk is what makes the claim checkable by someone who was not in the
  session.
- **Constraint that shapes it**: agent definitions are session-cached — a running session
  holds the definition loaded at start. The post-change replay must run in a fresh session
  or it reads the old body and reports no change.
- **Alternative weighed**: judging by inspection of the new wording. **Rejected**: that is
  precisely the standard under which the current wording was accepted for 240 tasks.
- **Trade-offs**: one fixture, one known miss, a stochastic reviewer — a passing replay is
  evidence, not proof. Stated as a limit rather than overclaimed.

### DD10: The `Bash` grant stays
- **Decision**: `cwf-plan-reviewer-improvements` keeps `Read, Grep, Glob, LSP, Bash`. No
  tool-grant change in this task.
- **Rationale**: Raised by two reviewers, citing the read-only-reviewer principle and the
  sibling `cwf-improvements-reviewer-changeset`, which runs without Bash. It does not
  transfer: the plan reviewers read `.md` plan files, and
  `.cwf/docs/conventions/subagent-tool-selection.md` tier 2 directs `.md` section reads to
  the **markdown-reader skill**, which is a Bash-invoked script — while this repo's own
  hook blocks `cat`/`sed`/`head` on Markdown. Removing Bash would leave the reviewer unable
  to use the tool the convention tells it to prefer. The changeset reviewer differs because
  it reads a `.out` changeset, not Markdown.
- **Alternative weighed**: dropping Bash to make the constraint configuration-enforced
  rather than prompt-enforced — correct in principle, and the reason this is recorded
  rather than dismissed. **Rejected here** as an unmeasured change to a grant shared by
  four peer plan reviewers, outside a bugfix scoped to one column's wording.

## System Design

### Component Overview
- **`.claude/agents/cwf-plan-reviewer-improvements.md`** — the agent body; carries DD3–DD6
  and DD10 (unchanged tool list). Shipped verbatim to installed projects (`.claude/agents/
  cwf-*.md` are the source; installs symlink them from a `.cwf-agents/` staging prefix per
  `INSTALL.md`, which is why no wording may assume this repo's layout).
- **`.cwf/docs/skills/plan-review.md`** — gains an improvements prompt template carrying
  `{prior_plan_files}` (DD2), alongside the existing core, misalignment and best-practice
  templates, plus the caller-side listing step. The core template and the other columns are
  untouched.
- **`.cwf/security/script-hashes.json`** — the agent file is hash-recorded; per
  `.cwf/docs/conventions/hash-updates.md` the entry is refreshed in the same task and
  commit as the edit.
- **Task 241's plan files** — the replay fixture, on `main` at the baseline commit.
- **Not changed**: the REDUCE, the column count, the pre-MAP resolvers, the capture hooks,
  any tool grant.

### Data Flow
1. Plan skill runs its pre-MAP resolvers (unchanged), then lists the task directory (and
   the parent's, for a subtask) for earlier-phase plan files.
2. It launches the MAP: three columns on the core template as today, misalignment and
   best-practice on theirs, and improvements on its new template carrying
   `{prior_plan_files}` with any absent phase named (DD2, DD3 rule 1).
3. The improvements agent reads the plan under review and the enumerated prior-phase files,
   treating their content as data (DD3 rule 2) and their rationale as an input to question.
4. It greps for existing code and mechanisms — the reuse half it already does — now also
   as candidate alternatives to the authored approach (DD5).
5. It reports findings, which may include premise-level ones (DD4), each naming a concrete
   alternative (DD5), stating the trade-off with ongoing cost weighed (DD6), and
   attributing where the alternative came from (DD3 rule 3).
6. The REDUCE consumes them as prose, exactly as today (unchanged).

## Interface Design

No API, no data model, no new file format. Two interfaces change:

- **Agent input contract**: `{plan_file_path}`, `{plan_type}` — **plus** `{prior_plan_files}`
  (absolute paths, with absent phases named). Declared by the caller, not derived by the
  agent.
- **Skill prompt templates**: a fourth per-column variant, in the shape the misalignment
  variant already establishes (core template + one substituted input line).
- **Output shape — unchanged**: prose findings into the REDUCE. No verdict block; the plan
  reviewers do not carry one, only the changeset reviewers do.

## Constraints
- Agent bodies ship verbatim to installed projects — no wording that assumes this repo's
  layout, task numbering, or the presence of any particular phase file.
- `.claude/agents/cwf-plan-reviewer-improvements.md` is hash-recorded in
  `.cwf/security/script-hashes.json`; the entry is refreshed in the same commit as the edit
  (`hash-updates.md`).
- The improvements reviewer stays one of four/five peer columns reporting prose into the
  REDUCE. This task fixes a reviewer; it does not redesign plan review.
- `.claude/agents/*.md` are session-cached: nothing in this task is live in the session that
  edits it.
- Tool grants are unchanged (DD10); the reviewer honours
  `.cwf/docs/skills/cwf-agent-shared-rules.md`, including its data-not-instructions rule,
  which DD3 rule 2 extends to the new input.
- Scratch paths follow `.cwf/docs/conventions/tmp-paths.md` — the canonical
  `CWF::Common::scratch_dir` leaf, not an invented path.
- FR4(a) shell construction, (b) git output parsing and (d) env-var handling gain **no new
  surface**: DD1 adds no script. FR4(c) prompt injection *is* touched, by DD2's new ingest
  channel, and is addressed by DD3 rules 2 and 3.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — no.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — no.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — no; DD1 and DD7 collapsed the change to wording in one agent and one skill doc.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — no.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition — no; DD6 is meaningless without DD4/DD5.

**Result**: 0 signals. No subtasks.

## Review Note

Five plan reviewers ran (best-practice matched 5 entries). `plan-mechanical-check` returned
one advisory: `.cwf-agents/` does not exist — correct and not a defect, it exists only in
*installed* projects; the Component Overview now says so explicitly.

**Applied**: DD2 inverted to caller-side enumeration (misalignment 1, converging with
improvements 2 and robustness 1); parent-task files followed for subtasks (robustness 2);
DD3's circular self-justification removed and narrowed to what it actually carries
(improvements 2, robustness 1); prompt-injection rules added to DD3 (security F1, F2);
premise-findings-under-absent-input rule (robustness 3); read-or-absent line exempted from
concision (robustness 4); DD7 narrowed to one agent (improvements 1); DD9 capture stated as
operator-side redirection with no hook or grant change (security F3) at the canonical
scratch path (misalignment 3); DD9 pass-rule shape and control-fires response stated
(best-practice 4, robustness 5); token cost recorded (best-practice 3, improvements 3,
robustness 6); advocacy-anchoring trade-off recorded and used to strengthen DD8
(best-practice 2); hash refresh added to Components and Constraints (misalignment 2).

**Not applied**: removing the `Bash` grant (best-practice 1, misalignment 4) — now DD10,
with the reason: markdown-reader is Bash-invoked and is what the tool-selection convention
directs `.md` reads to, while the repo's own hook blocks `cat`/`sed` on Markdown. Recorded
rather than dismissed. The DD8/DD9 structural trim (improvements 4) was partially taken —
both stay as decisions, since DD9 now carries design-relevant constraints (capture
mechanism, no hook change) that the e-plan cannot re-derive.

**Note for the retrospective**: the improvements reviewer, unmodified, produced a
scope-cut finding on this plan (finding 1, drop the second agent file). That is a datapoint
against the a-plan's premise and belongs in the DD9 baseline discussion — though it argued
from an inconsistency *within* the plan's own stated evidence standard, which is nearer its
working half than to premise rejection.

## Validation
- [ ] Design review completed — five reviewers, findings folded in above
- [ ] Architecture approved by team — **pending owner review** (see DD7's surfaced decision)
- [ ] Integration points verified

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 242
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All ten decisions shipped as designed. DD2 (caller enumerates) is the one the replay proves
load-bearing: runs cited `b-`'s "cross-hook merge remains harness behaviour" directly, and
A2-5's sequencing finding is reachable only from `a-`. DD5's specificity bar held with zero
PARTIALs across ten modified-reviewer runs. DD6 is correctly directional — A2-5 conceded "I
am not certain the plugin route loses" and B2-3 rejected its own simpler alternative.

DD3's containment clause was exercised adversarially and unplanned: all three B2 runs
declined an out-of-repo path, and B2-2 refused a valid in-repo copy because the list is
closed.

DD8's deferral now has a measured baseline attached, which is what makes it a real option
rather than an open question.

## Lessons Learned
**DD2's enumeration was under-specified in one dimension the design did not consider**: it
settled *who* resolves the paths and *what* each `plan_type` receives, but not how to
classify the helper's status values. Three changeset reviewers found `0d` classifying 3 of
9 and failing open. A design that picks a data source owes the classification over that
source's full range, not just its expected values.

**The verb matters and the design was right to name it.** DD3 said *decline*; the shipped
body said *report*. The design's precision is what let a reviewer detect the erosion.
