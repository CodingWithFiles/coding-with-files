# Admit reviewer git history and composed reads - Design
**Task**: 270 (feature)

## Task Reference
- **Task ID**: internal-270
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/270-admit-reviewer-git-history-and-composed-reads
- **Template Version**: 2.1
- **Review Anchor**: 0780bbb1d5a0812c17f94860dcc2803382e18d3f
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for Admit reviewer git history and composed reads.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## What the tree already provides

Measured before designing, because three of the requirements turn on it:

- **A trusted, rewritable project-local layer.** `pretooluse-bash-tool-check` resolves
  three layers per plugin — user-global, checked-in, project-local — the last at
  `{root}/.cwf/tool-check/<plugin>/settings.local.json`, gitignored. `CWF::ToolCheck`
  § `trusted_layers` treats project-local as author-trusted (it is not clone-travelling,
  so its `perl` rules are *not* dropped), and `merge_rules` gives it highest precedence
  by id. It is written by read-modify-write, **not** create-once.
- **A hardened git capture.** `plan-round-resolve` § `capture_git` forks, scrubs
  `@GIT_ENV_SCRUB`, and runs git with `@LOG_DIFF_HARDENING` plus
  `-c core.attributesFile=/dev/null` and `GIT_ATTR_NOSYSTEM=1`. Its artefacts already
  carry a `bounded at <n> bytes` marker.
- **An examples-through-`verdict()` loop.** `t/agent-scope-lint.t` already runs each
  rule's `examples` through the plugin's own decision path.
- **A `perl` rule branch** in `CWF::ToolCheck` § `rule_matches`, compiled by
  `compile_perl` inside the hook's alarmed region.

## Key Decisions

### D1 — One canonical, copyable invocation per command; the corpus is fixed, not the permit
- **Decision**: The instruction corpus writes exactly one form for each permitted
  program — the repo-relative helper path — and writes it as a **copyable string**, not
  as prose shorthand. The three bare-name sites are corrected. No bare-name permit is
  added, ever.
- **Rationale**: Bare-name resolution goes through `$PATH`, so a bare-name permit admits
  any executable of that name; the permit's `guidance` would promise a read-only helper
  while admitting an arbitrary program. The three sites are prose and anti-pattern-table
  cells, not invocations a reviewer copies, so correcting them costs three edits and
  loses nothing.
- **Trade-offs**: The corpus must *stay* canonical under future writing. That cost is
  paid by D7's check, which fails when it drifts. The alternative — widening the permit
  to the shape prose happens to use — makes the loosest artefact in the system the thing
  that sets permit width.

### D2 — WITHDRAWN. The absolute helper path is never admitted; the denial teaches the canonical form instead
**Owner decision, taken after the implementation-plan review round.** The superseded
decision generated a project-local rule pinned to the resolved project root. It is
withdrawn whole, along with D2a's mitigations and D3.

- **Decision**: no permit admits the absolute helper path, in any layer. Instead the
  plugin's fixed deny token names the canonical invocation shape, so a refused reviewer's
  next attempt is the permitted form rather than a repeat of the same denial.
- **Rationale**: admission had exactly one viable home and it was a bad one. The
  user-global layer is a single file shared across every project on the host, so it
  cannot carry a project root; a suffix-matching pattern would admit the same-named
  script in a sibling checkout or a hostile clone; the checked-in layer is
  clone-travelling, has its `perl` rules dropped, and cannot carry a per-checkout root.
  That left the project-local layer — gitignored, highest precedence, author-trusted,
  able to set `activation: off`, and producing **no reviewable diff** when widened. A
  permit for one invocation shape does not justify electing that surface as a feature's
  home, and D2a's mitigations were a substitution for reviewability, never an equivalent.
- **The mechanism is forced by how a no-match denial is emitted.** `CWF::ToolCheck`
  § "THE ALGEBRA (DD2)": `deny-on-match` yields `deny(guidance)`, `allow-on-match` yields
  `deny(token)`. `agent-scope` is allow-on-match, so a refused absolute-path call matches
  no rule and **no rule's `guidance` is ever emitted for it**. The self-correcting text
  must live in `DENY_REASON`, the plugin's fixed token. Editing rule `guidance` would
  change an audit artefact and reach no reviewer — a fix that is invisible in exactly the
  way this task exists to prevent.
- **`DENY_REASON`'s existing boundary is preserved, not relaxed.** DD7 deliberately keeps
  it non-remedial for its reader — the party under restriction — because an earlier draft
  naming the writable layers and the `activation` value was pulled as "instructions
  telling the agent to disable its own safety measures". Naming an **invocation shape** is
  on the safe side of that line; naming a layer file or a disarming key is not, and stays
  out.
- **Trade-offs**: the absolute-path call is still refused, so a reviewer that writes one
  loses that check for the turn. `ALLOWS_REPEAT_BYPASS => 0` means there is no second-try
  hatch — a repeat denies again, indefinitely — so the deny text is the only thing that
  can change the outcome, and it is a nudge rather than a guarantee. Accepted: the
  designed terminal state for a bounded reviewer that cannot run something is to **report
  it**, which `DENY_REASON` already instructs and which is what the Task 256 reviewer did.

### D2a — WITHDRAWN with D2
Its content was the escort the project-local rule required: `\Q…\E` quoting, a fully
literal anchored pattern, path-identity-is-not-integrity, a named generating writer
preserving operator keys, generated-id confinement, a deny-write rule, an untracked
assertion, and the statement that a widening there leaves no reviewable diff. None of it
is needed once nothing is written to that layer. **Recorded rather than deleted** because
it is the cost analysis that justifies the withdrawal — and because any future task
tempted to put a rule in that layer inherits every one of those obligations.

### D3 — WITHDRAWN with D2 and FR9
- **Decision**: no staleness detector is built in this task.
- **Rationale**: D3 existed to serve FR9, and FR9 existed because a changed **seed rule**
  never reaches an already-seeded operator (`link()`/EEXIST create-once). That premise is
  true and unchanged — it is simply not exercised here. After D2's withdrawal this task
  changes no rule in the permitted set at all: the corpus fix is documentation, and the
  self-correcting refusal is a **plugin constant**, shipped with the code, which reaches
  every operator on upgrade without passing through the seed file. A detector with nothing
  to detect on delivery is a stamped format to maintain from a task that never uses it.
- **The pinned-root report goes with it** — it existed only to catch D2's per-checkout
  rule going stale under a moved checkout or a `git worktree`, and there is no such rule.
- **Not silently dropped**: the create-once delivery gap binds any future task that edits
  a seed rule, and is recorded in `BACKLOG.md`.
- **What survives**: D7 keeps its seed-versus-effective disagreement check. That is the
  same concern met at check time rather than delivery time, and it still catches an
  operator whose layer predates a *past* seed change.

### D4 — The `wc` permit is unchanged
- **Decision**: `wc -l ARGS` stays as shipped. `-w`, `-c`, `-m` and bare `wc` are
  recorded as excluded at the point of derivation. Reachability comes from D1/D5's
  instruction work, not from a pattern change.
- **Rationale**: The permit already admits the instructed form including a glob; the only
  `wc` call among the fourteen was refused for composition, which no permit can reach.
  `ARG` refuses a leading `-`, so each extra flag would have to be spelled individually —
  cost with no instructed demand behind it.

### D5 — History is a **launch-time caller-supplied input**, produced by the existing helper. No resume, no mid-round protocol, no `git` permit
- **Decision**: `plan-round-resolve` accepts caller-named **source paths** in addition to
  the plan file it already derives, and supplies their committed history to the reviewers
  as declared inputs **at launch**, on exactly the terms Task 269 already ships. A
  reviewer that discovers the need mid-run does **not** request anything: it reports the
  gap as a finding naming the paths, and the next round — which the process already runs
  when there are findings — supplies them. The reviewer holds no `git` capability at any
  point.
- **Rationale**: This replaces an earlier decision to have the reviewer emit a
  `history-request:` line and be resumed mid-round. That shape cannot be implemented
  against the shipped system, and four of the five reviewers found it independently:
  - **Capture is monotonic.** `subagentstop-changeset-review-capture` replaces a stored
    report only to upgrade a *verdict-less* one. The report contract requires a verdict
    block as the last element, so a request-carrying first report locks the record and the
    history-informed second report is **discarded** — the stored verdict would be the one
    formed before the history was read.
  - **There is no resume.** `.cwf/docs/skills/plan-review.md` § "1. MAP: Launch Subagents"
    launches typed agents once, in parallel; a "resume" is a second launch, colliding with
    the one-file-per-lens-per-run-key preservation path and with the roster recorded as
    *launched*.
  - **`cwf-agent-shared-rules.md` § "If you are asked to re-emit"** states there are
    exactly two post-completion instructions; a resume-with-artefacts message is a third
    class the reviewer is told not to act on.
  The launch-time shape needs none of that: it is the channel Task 269 built, already
  bounded, already framed data-not-instruction, already flowing through the prompt
  templates.
- **Trade-offs**: A reviewer cannot get history inside the run where it noticed the gap —
  the need is served a round later. That is the real cost, and it is accepted: the
  alternative is a new orchestration protocol, model-emitted paths validated by prose, and
  an amendment to the monotonic-capture rule whose bound would have to be re-derived. A
  pattern-based `git` permit stays rejected outright, and this is a prohibition rather
  than a deferral: a pattern cannot scrub an environment, and `ARG` refuses a leading `-`,
  so git's hardening flags are unreachable from a permit by construction. This closes
  `a-task-plan.md` § "Open Decisions" question 3.

### D5b — The paths are **derived** from the plan's own citations, not chosen by a model
- **Decision**: the source-path set for a round is derived deterministically from the plan
  file under review: the backtick-quoted path tokens it cites, keeping those that resolve
  and are **tracked at HEAD**, in document order, capped at N. No model selects a path, and
  no reviewer output is parsed to obtain one.
- **Rationale**: the alternative suppliers all put a model in the selection loop. Reading
  the previous round's preserved findings for named paths is most of what made the
  withdrawn `history-request:` channel objectionable — parsing model-generated text to
  decide which repo bytes enter five reviewers' context — merely relocated a round later
  and moved from a helper into the orchestrator. A caller-supplied list needs someone to
  know in advance which source files a plan's claims will turn on, which is the thing D5
  says nobody can know, so it would ship and never be used. Derivation works in **round
  one**, where the need actually arises.
- **Reuse, and it is a close fit**: `plan-mechanical-check` § `extract_path_tokens` already
  pulls exactly this token class and already rejects command fragments, URLs, globs,
  pathspec magic (`^[:*/]`), regex anchors, `<placeholder>` tokens and absolute paths — so
  a large part of D5a's refusal list is applied one stage earlier, at extraction. This mode
  wants the *inverse* of that helper's current filter: it keeps the tokens that resolve,
  where the gate keeps the ones that do not.
- **The extractor is lifted into `CWF::MarkdownParser`**, which already owns markdown
  scanning (Task 266 consolidated fence and section walking there precisely so a second
  notion of the same thing cannot drift). Both helpers then classify path tokens by one
  definition. This is a lift at **two** callers, unlike D6's declined one-caller lift, and
  the thing that would drift is a classification two independent scanners must agree on.
- **Trade-offs**: the derived set is a proxy — a plan cites paths for many reasons, so some
  history will be fetched that no reviewer wanted, which the cap and the aggregate byte
  bound contain. It also needs an **explicit, reasoned exception** to step 0d's "never
  taken from a path read out of a plan file": that rule protects paths the agent would
  *read as instructed*, and here the path is validated by the helper, never executed as
  command text, and only selects which repo bytes a reviewer is shown. Recorded as an
  exception rather than an oversight.
- **Escalation, if the proxy proves noisy**: fall back to the previous round's named
  findings. Deliberately *not* built now — it is the option with the model in the loop, and
  it should only be paid for once derivation is shown to be insufficient.

### D5a — What validates a caller-named path, and where
- **Decision**: Path validation lives **inside the helper**, fail-closed, never in skill
  prose. It uses the existing `CWF::Common::path_contained` against the resolved root —
  a whitelist formulation, not a reject-list of `..`/symlink cases. On top of containment
  the helper refuses, per path: a leading `-` (git option parsing is not covered by
  list-form spawn), git **pathspec magic** (`:(exclude)`, `:!`, `:(glob)`, `:(attr:…)` —
  none of which contains `..` or escapes the repo, so containment alone passes them), and
  anything that is not a plain repo-relative path. The revision range is **caller-fixed
  and never reviewer-influenced**, and a `--` separator always precedes the path so a path
  that also resolves as a ref cannot be read as a revision.
- **Rationale**: A path shaped by content under review is a new input class. A guard
  implemented as instructions to a model fails open on any deviation; a guard in the
  helper cannot be skipped by the caller forgetting it. Reusing `path_contained` also
  avoids re-deriving an escape enumeration that primitive's header argues against.
- **Trade-offs**: The helper grows validation it did not need when it only derived its own
  paths. That is the cost of taking a caller-supplied path at all, and it is where the
  cost belongs.

### D6 — No new module: one caller, so there is nothing to lift
- **Decision**: `CWF::GitCapture` is **not** created. The hardened capture stays in
  `plan-round-resolve`, which D5 leaves as its only caller.
- **Rationale**: This reverses an earlier decision to lift the capture into a module, and
  the reason it is reversed is that D5's rewrite removed the second caller that justified
  it. A lift with one consumer is a new file, a new hash record and a pure-move diff to
  prove, buying nothing. It also aligns with `b-requirements-plan.md` NFR3, which already
  said FR4 *extends* the capture in `plan-round-resolve`.
- **The invariants that made the lift wrong anyway, recorded because they now bind the
  new mode instead**: the capture's safety rests on properties of its *callsites*, not of
  the function —
  - **No invocation refreshes the index**, which is what disposes of `core.fsmonitor`.
    D5's mode must hold this too: committed-history capture (`log -p <range> -- <path>`)
    does not refresh the index, and nothing added may.
  - **The `filter.<f>.clean` routes are closed by the off-repo `--no-index` comparison**,
    which exists for the *worktree* side. D5's mode reads committed history — blob to
    blob, no working-tree side — so clean filters do not apply to it. This is stated as
    the reason it is safe, not assumed: a mode that ever compares against the working tree
    would need the off-repo dance and does not inherit it.
  - **The artefacts are always diff output**, which is what stops a captured artefact
    opening a fence and hijacking a reviewer's last-block-wins verdict parse. D5's mode
    must preserve it.
- **Trade-offs**: The third, weaker copy of this hardening — `security-review-changeset`
  defines its own `capture_git`/`capture_git_soft` with no environment scrub and no
  hardening flags — is **explicitly out of scope** and recorded in `BACKLOG.md`, not
  silently left unmentioned. Naming it is the point: D6's own rationale applies to it more
  strongly than to the two this task touches.

### D6a — FR5's property, vector by vector
- **Decision**: The FR5 property is carried by the helper's capture contract, and each
  vector in the requirements' test set has a stated disposition rather than a general
  claim: the environment scrub covers `GIT_EXTERNAL_DIFF`, `GIT_CONFIG_COUNT`/`_KEY`/
  `_VALUE` and `GIT_PAGER`; the hardening flags plus a non-tty invocation cover
  `diff.external`, `diff.<d>.command`, `diff.<d>.textconv` and `core.pager`;
  `-c core.attributesFile=/dev/null` with `GIT_ATTR_NOSYSTEM=1` covers the global and
  system attributes files; `core.fsmonitor` is covered by the no-index-refresh obligation
  in D6; and `filter.<f>.clean`/`smudge` do not reach committed-history capture, per D6.
- **`include.path` / `includeIf` is an accepted residual, stated rather than closed.**
  Repo-local config is read unconditionally and no flag or environment scrub reaches it.
  It is accepted here on the bound that the repository being read is the reviewer's own
  checkout — the same repository whose plan is under review — not an arbitrary hostile
  clone. **If that bound ever stops holding, this residual becomes a defect**, and it is
  recorded at the point of derivation so the next reader does not read silence as
  coverage.
- **Rationale**: FR5 was the task's central security property and had no decision at all;
  a "pure move" of an existing capture cannot discharge a requirement that extended the
  test set beyond what that capture was built against.

### D7 — The corpus/permit check extends the existing lint test
- **Decision**: `t/agent-scope-lint.t` gains a second direction. The subject is the
  **effective** set resolved through the hook's own layer list, and a disagreement between
  seed and effective layer fails.
- **Membership is every recorded file; the discrimination is per *occurrence*, not per
  file.** This replaces two earlier wrong answers. A path or extension test is
  classification by filename and is refused outright. A file-level property fails too, on
  the evidence: `glossary.md` and `.cwf/docs/reference/cwf-markdown-reader.md` are both
  legitimately recorded *and* legitimately name the helper without instructing an
  invocation. Deriving membership from `script-hashes.json` keeps its original virtue — a
  new instruction document is covered without editing the checker, and an unregistered
  document cannot enrol a form.
- **An occurrence is an instructed invocation when it is complete and literal enough to
  run**: a program, its subcommand where the program has one, and at least one argument
  position, in tokens that could actually be executed. A `<file>` placeholder is an
  argument position; a regex fragment or a JSON-escaped string is not.
  - `` `cwf-markdown-reader section` `` (glossary, no argument) → **mention**, not checked.
  - `.cwf/scripts/command-helpers/cwf-markdown-reader sections <file>` → **invocation**,
    checked.
  - `"regex": "wc -l [^ \t\n\r]++"` (a rule fragment) → **not literal**, not checked.
- **Fenced regions are NOT skipped**, reversing an earlier decision in this file. D1
  requires the canonical form to be written as a **copyable string**, which puts instructed
  invocations *inside* fences — so fence-skipping would exclude precisely what the check
  exists to verify. The literalness clause excludes the fenced rule fragment without
  excluding the fenced canonical forms, so `CWF::MarkdownParser::fence_map` is not used
  here. No new marker syntax either: the withdrawn marker was an unbounded exclusion that,
  measured, excluded an empty set.
- **This became load-bearing when `tool-check-rules.md` joined the manifest.** Before that
  it was not in the derived corpus at all, so its rule-fragment sample was moot and the
  case for fence-skipping was empty. Registering it (owner's call, inlined in
  `d-implementation-plan.md`) brings the sample into scope, and the literalness clause is
  what handles it. Stated because the chain runs the opposite way from how it was found.
- **The residual is a false negative, accepted deliberately.** An instruction written
  incompletely — "use `cwf-markdown-reader frontmatter` for frontmatter" — reads as a
  mention and escapes the check. The opposite error is worse: a rule under which the
  glossary cannot name a tool without failing the build is an alarm that cannot be cleared,
  and those get switched off. D1 pushes against the residual anyway, since an instruction
  that is not copyable does not conform.
- **No carve-out is needed.** The superseded D2 would have added a permit no corpus site
  instructs, which D7's second direction would have flagged on delivery — hence a
  carve-out. With D2 withdrawn the permitted set and the corpus agree on one form per
  command, and the check runs clean in both directions with no exemption. Recorded because
  a carve-out that is no longer needed is one fewer standing exception to maintain.
- **The exclusion is counted, not merely honoured.** The check reports how many
  occurrences it skipped, and fails rather than passes when a document excludes every
  occurrence of a form it also instructs. An exclusion that is counted is auditable.
- **Rationale**: The instrument exists; what is missing is the corpus direction. A separate
  checker would be a parallel implementation of something the tree already has.

### D8 — FR7 classifies through the plugin's own decision path
- **Decision**: The fourteen recorded commands are replayed through `load()` and
  `verdict()`, and each result records the deciding gate. Counts are reconciled in band:
  fourteen in, fourteen classified; an empty or unparsed command is an error, never a
  silent omission.
- **Rationale**: The documented way to get this wrong is a classifier that matches at the
  pattern level and skips the composition pre-filter — it **fails open**, and it is what
  produced the retracted "4 of 14".

### D9 — The record correction routes through the owning skill
- **Decision**: The two live artefacts (CHANGELOG entry, backlog entry) are corrected
  directly. The two finished wf files are corrected through their owning skill or under
  an explicitly recorded exception — never by a direct `Edit`, which
  `.claude/rules/cwf-workflow-files.md` forbids.
- **Rationale**: The rule has no carve-out for corrections, and taking one silently is
  how a rule becomes advisory.
- **Open**: whether the two finished wf files are corrected at all is the owner decision
  recorded in `b-requirements-plan.md` § "Owner decisions".

## System Design
### Component Overview
- **`plan-round-resolve`** (existing helper): gains a source-path history mode (D5) and
  the caller-path validation that mode requires (D5a). It keeps the hardened capture; no
  module is extracted (D6).
- **`plan-review.md` step 0 and the prompt templates**: carry the new input the way they
  already carry Task 269's change records — a declared disposition per value, substituted
  verbatim.
- **`agent-scope` permitted set**: **unchanged**. No rule is added in any layer.
- **`AgentScope.pm` `DENY_REASON`**: gains the canonical invocation shape, so a no-match
  refusal is self-correcting (D2). It stays silent on writable layers and disarming
  values.
- **`tool-check-seed`, `pretooluse-bash-tool-check`**: **untouched** — D3 withdrawn.
- **`t/agent-scope-lint.t`**: the two-directional corpus/permit check (D7) and the
  fourteen-call replay (D8).
- **The instruction corpus**: one canonical invocation per command, and a reference to the
  cwd guarantee rather than a second copy of it.

### Data Flow
1. Plan review round: step 0 resolves inputs. The source-path set is **derived from the
   plan file's own citations** (D5b) — tokens that resolve and are tracked, capped at N —
   and their committed history is captured.
2. Each named path is validated **inside the helper** (D5a); a refusal is loud and
   distinguishable from an empty history.
3. Validated path → hardened committed-history capture → bounded artefact with its
   disposition declared.
4. Artefacts are declared to the reviewers at launch, framed data-not-instruction, on the
   same terms as Task 269's change records.
5. A reviewer that finds it needs history for a path the derivation did not yield
   **reports that as a finding**, and a human decides. Nothing is requested or resumed
   mid-round, and no reviewer output is parsed for paths.

Separately, at permit-decision time: subagent Bash call → hook resolves
user-global + checked-in + project-local layers → `verdict()` gates in pinned order
(scope → dropped → lockout → no-command → composition pre-filter → over-cap →
allow-on-match). This task adds a rule at layer three and changes no gate.

## Interface Design
### The source-history mode
Takes the resolved repository root, the **derived** repo-relative paths (D5b), a
**caller-fixed** revision range, and a byte bound. Writes one artefact per path under the per-project
scratch directory resolved by `CWF::Common::scratch_dir` (never an ad-hoc path), and
prints one line per path in the helper's existing disposition style.

**The dispositions are one-to-one with the degenerate states NFR5 names**, so that no two
collapse into a reading of "nothing changed":

| State | Disposition |
|---|---|
| history captured | `<abs-path>` |
| captured, truncated | `<abs-path> (bounded at <n> bytes)` |
| in range, no commits touch the path | `supplied — no change` |
| path not tracked at HEAD | `not supplied — path not tracked at HEAD` |
| path renamed within the range | `<abs-path> (follows a rename)` |
| shallow or grafted clone | `not supplied — shallow or grafted clone` |
| validation refused the path | `not supplied — refused: <reason>` |
| capture failed | `not supplied — capture failed: <reason>` |

A shallow clone needs its own probe: a truncated graft otherwise reads as a short history.

**Bounds**: the byte bound is stated **per artefact and in aggregate** across the round —
N artefacts each at the per-artefact bound is an aggregate nothing else constrains, and it
lands in a reviewer's permanent context. Both bounds have fixed values, and the path cap N
has a fixed value.

**Failure reporting**: outcomes (`captured`, `bounded`, `no change`) return; a *failure*
of the capture itself is raised, not returned as a fourth enum value a caller may forget to
branch on — `Carp::croak`, per the project's Perl error-handling convention, so it reports
from the caller's location.

### The deny token (D2)
`DENY_REASON` is a fixed constant, interpolating no part of `tool_input`. It keeps its
current content and adds the canonical invocation shape — a CwF helper is invoked by its
repo-relative path from the project root. It names no layer file and no value that
disarms the plugin, so DD7's boundary is unchanged. Being a constant, it ships with the
code and reaches every operator on upgrade, which is why D3 has nothing to deliver.

## Constraints
- No gate is added, removed or reordered; `shell_composition()` is untouched.
- No pattern is added at all (D2 withdrawn), so the lint rules bind only the existing set.
- `ARG` refuses a leading `-`, so no permit added here can carry an option. That property
  does **not** extend to the history route, which is why D5a refuses a leading `-` itself.
- The user-global layer stays create-once; nothing added may silently widen it.
- **Nothing is written to the project-local layer.** With D2 withdrawn, this task elects
  no gitignored, highest-precedence, author-trusted surface as a home for anything — and a
  future task that wants to inherits every obligation D2a listed.
- No capture invocation refreshes the index; every artefact is diff output (D6).
- Scratch paths come from `CWF::Common::scratch_dir`; no ad-hoc temp path.
- Every new or changed file under `.cwf/` is recorded in `script-hashes.json`; recorded
  permissions are a ceiling, owner bits only.
- Perl core modules only; POSIX only.
- Agent definitions and skills are session-cached — live verification needs a fresh
  session.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ concerns — permitted set, history route, instruction corpus.
- [x] **Risk**: the history route takes a caller-supplied path. (D2's layer risk is gone
      with D2.)
- [ ] **Independence**: separable in principle; FR7's single replay spans both halves.

Decomposition declined, unchanged from `a-task-plan.md` and `b-requirements-plan.md`.

## Validation
- [ ] Design review completed
- [ ] Integration points verified — layer resolution, `capture_git` call sites, the lint
      test's existing examples loop

## Plan Review — design

Plan revision reviewed: `b999747c9c2b471b425a1c7196487beabb851977`
Run key: `b999747c9c2b`

### Security Review

**State**: findings

Summary: the task's git-hardening property has no design decision at all, and lifting the hardened capture into a shared module carries none of the three callsite invariants (index-refresh, off-repo comparison, always-diff-output) that are what make it safe today; the reviewer history-request route also validates paths but not leading dashes or pathspec magic

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/design/b999747c9c2b/security.md`

### Robustness Review

**State**: findings

Summary: the request-and-resume history route cannot be captured — the capture hook refuses to overwrite a report that already carries a verdict, so the history-informed report is discarded; path validation is placed in skill prose rather than the module and credited to a guard that does not exist; the shared-capture module covers one of three existing hardened git call shapes; and empty-versus-untracked history collapse into one disposition

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/design/b999747c9c2b/robustness.md`

### Improvements Review

**State**: findings

Summary: D5's mid-round history request/resume is new orchestration that collides with the one-report-per-lens-per-run-key path and is served instead by extending plan-round-resolve's existing caller-supplied input, which also removes D6's CWF::GitCapture lift entirely; D7's anti-pattern marker excludes an empty set when the real case is a fenced JSON sample that CWF::MarkdownParser::fence_map already handles; D3 duplicates the layer report pretooluse-bash-tool-check --check already prints; and D2's absolute-path permit fails D7's own "permit with no instructed form" direction unless carved out explicitly

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/design/b999747c9c2b/improvements.md`

### Misalignment Review

**State**: findings

Summary: the reviewer history route needs a resume mechanism the system does not have and that its monotonic report capture forbids, re-implements the existing containment primitive as the reject-list shape that primitive argues against, unifies two git captures while a third unhardened one goes unmentioned, and adds new document-marker syntax where a shipped fence-based exemption and its one scanner already exist

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/design/b999747c9c2b/misalignment.md`

### Best-Practice Review

**State**: findings

Summary: the permit rules that carry the security argument move into a gitignored, agent-writable, highest-precedence config file with no write protection stated; the corpus check's anti-pattern exclusion is unbounded so it can pass by examining nothing; and the mid-review history request cannot replace an already-captured verdict

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/design/b999747c9c2b/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Every live decision implemented as designed. D2, D2a and D3 are marked WITHDRAWN in place
rather than deleted, so the reasoning that produced them — and the owner decision that
retired them — stays readable next to what replaced it.

D6 held: `CWF::GitCapture` was not created, and the three callsite invariants it names
bind the new mode instead. The one lift that did happen was D5b's `extract_path_tokens`,
which had a second caller by construction and is asserted behaviour-preserving over 4
keep and 11 drop vectors.

D7's extension of the existing lint test was the highest-yield decision in the file: four
defects on first run, none visible to any existing test.

## Lessons Learned

- **A withdrawn decision is worth more in place than deleted.** D2's block now carries
  both the design that was refused and why — the project-local layer is gitignored,
  highest-precedence and able to disarm the plugin — which is the argument a future task
  will need when the same shape is proposed again.
- **"One caller, so nothing to lift" and "second caller, so lift it" both appeared in this
  file and both were right.** D6 refused a module; D5b took one. The rule of three is
  about consumers, not about how much code is involved.
- **D7's membership rule was chosen for a good property and inherited a bad one.**
  Deriving the corpus from `script-hashes.json` avoids a filename test and an exception
  list; it also silently excludes every shipped `SKILL.md`. The property and the gap came
  from the same decision.
