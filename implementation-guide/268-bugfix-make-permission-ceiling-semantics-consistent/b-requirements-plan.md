# Make permission ceiling semantics consistent - Requirements
**Task**: 268 (bugfix)

## Task Reference
- **Task ID**: internal-268
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/268-make-permission-ceiling-semantics-consistent
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Make permission ceiling semantics consistent.

Carried from `a-task-plan.md` § Goal: one recorded-permissions semantic, held the same way
by `cwf-manage validate`, `cwf-manage fix-security`, the test suite and every CwF write
path, with the nine-entry backlog cluster collapsed to one entry or none. The owner chose to
run this as a single task rather than splitting the read and write halves.

**Locators are locators.** Every `file:line` below was verified against the tree at task
start and is a navigation aid, not part of the specification. The durable identity of a site
is its description; a line number that has drifted by exec time is stale, not authoritative.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Definitions

Two words in this file were used loosely enough that two reviewers read them opposite ways.
Fixed here, once:

- **Ceiling-satisfying** — a file's mode carries no bit outside the recorded mask
  (`actual & ~recorded == 0`). This is what `validate` enforces and what "compliant" means
  throughout.
- **Reachable** — a recorded mode is *reachable* under a given umask when the ordinary
  checkout-then-clamp sequence produces a **ceiling-satisfying** file under that umask. It
  does **not** mean the file equals the recorded mode: under `umask 0077` no group or other
  bit is ever produced, so a `0444` file lands at `0400`, which is reachable and compliant
  but not equal. Any requirement below that says "reachable" means exactly this.

## Functional Requirements
### Core Features

- **FR1 — One authoritative statement, and nothing in the repository contradicts it.**
  The recorded-permissions semantic has a single authoritative home. Every other prose
  statement of it is either reduced to a pointer or made consistent with it, **including
  under a restrictive umask**.
  - *Not* "exactly one place, everything else a pointer". Code comments at the
    implementation stay where they are: `CWF::Validate::Security` states the model at the
    lines that implement it, correctly, and turning that into a cross-file pointer moves the
    explanation away from the code a reader is standing on. The defect is one **false**
    sentence, not three **true** restatements.
  - *Acceptance*: the audit is enumerated and its result recorded, including "none found"
    where that is the answer. Known sites at task start:
    - `.cwf/docs/conventions/hash-updates.md` § "Recorded permissions are a ceiling" — holds
      the false sentence *"Working perms therefore match the recorded value"*. Under
      `umask 0077` a `0444`-recorded file converges to `0400`, which does **not** match.
      Verified live while planning this task: `cwf-manage fix-security` clamped four
      `0444`-recorded docs from `0600` to `0400`.
    - `CLAUDE.md` § "Architecture Overview" — a second full restatement in the repo's own
      instruction file, which additionally *enumerates* the recorded range ("`0700`/`0500`
      (executables) to `0444` (read-only data)"). FR3 may narrow a recorded value, which
      would falsify that enumeration and re-open the second-home drift FR1 exists to close.
    - `.cwf/docs/glossary.md` — carries **no** entry for recorded permissions, ceiling or
      clamp today.
    - `.cwf/docs/skills/security-review.md` — checked for a restatement.
  - *Decision this requirement forces*: name the authoritative home. Either the glossary
    holds the **definition** and `hash-updates.md` the **procedure**, or `hash-updates.md`
    holds both. "Stated once" without saying where is not acceptance-testable.
  - *Covers*: backlog Scope item 1 (prose half), and the "which semantic is authoritative"
    question raised by the Task 252 entry.

- **FR2 — Every permission assertion in the suite is ceiling-shaped and umask-invariant.**
  A permission assertion states "carries no bit outside the recorded mask". No assertion in
  `t/` changes verdict between `umask 0077` and `umask 0022`.
  - *Acceptance*: `t/cwf-manage-fix-security.t` TC-8 asserts the ceiling; the `t/` tree is
    audited for other floor-shaped permission assertions and the result recorded.
  - *Expected audit size, stated so exec does not re-derive it as open-ended work*: exactly
    one floor-shaped assertion exists — TC-8. Every other mode assertion in that file is an
    exact-equality against a mode the test itself `chmod`s. If the audit finds more, that is
    a finding; if it finds none beyond TC-8, record that.
  - *Constraint on the mechanism, not a design choice*: the assertion must be parenthesised.
    `perms & ~$recorded == 0` is a precedence trap (`==` binds tighter than `&`) that
    collapses to a constant and passes for compliant **and** violating files.
  - *Acceptance, second half — the new assertion must be shown to bite*: it is exercised
    against a deliberately over-permissive fixture and fails there. Scoped to the **new
    `fix-security` assertion**: the `validate` side is already discharged by
    `t/validate-security.t` TC-A1 (recorded `0444`, on disk `0666`, expects a violation),
    which is a ceiling assertion already exercised against an over-permissive fixture.
  - *Covers*: backlog Scope item 1.

- **FR3 — Every recorded mode this task touches is the narrowest that works, or carries a
  stated reason.**
  The burden of proof sits on the **wider** mode: keeping a bit requires naming what reads
  or executes through it.
  - *Scope*: the `.claude/agents/*.md` set, plus any recorded mode this task changes. **Not**
    all 89 manifest entries carrying a `permissions` key — the umask-dependence this task
    exists to kill is confined to the non-`.cwf/` set the TC-8 fixture provisions, and the
    standing rule for future entries already lives in `hash-updates.md` § "Recorded
    permissions are a ceiling" (see NFR4).
  - *Acceptance*: the `.claude/agents/*.md` recorded value is decided on that basis and the
    reason recorded in the changeset. Whatever value is recorded is **reachable** (as
    defined above) under **both** reference umasks — so the suite's verdict no longer
    encodes an assumption about the developer's umask.
  - *Consequential edit*: if the recorded value changes, `CLAUDE.md`'s enumeration of the
    recorded range moves with it, per FR1.
  - *Explicitly not acceptable*: `chmod`-ing files up to a recorded value to make a gate
    green, and requiring developers to set a umask. Both are restated as prohibitions under
    Constraints rather than left as a pointer.
  - *Covers*: backlog Scope item 2.

- **FR4 — A file below its recorded mode is not silently invisible.**
  Either restrictive drift is reported to the operator as a finding distinct from a security
  violation, or its invisibility is recorded as a deliberate decision that names what still
  detects it. Whichever is chosen, no **repair** command may raise a bit (see NFR4 for the
  laydown carve-out).
  - *Already pinned, so not re-commissioned*: the "never raises" half has two existing gates
    — `t/validate-security.t` TC-A2 (recorded `0500`, on disk `0400`, allowed) and
    `t/cwf-manage-fix-security.t` TC-10 ("file left at `0400`, not raised to recorded").
  - *Acceptance — the genuinely unpinned case*: a test over a `0444`-recorded, `0600`-drifted
    file, where the sanctioned repair **manufactures** the drift by clamping to `0400`. This
    repo reproduces that state on every edit of such a file. Prose alone does not satisfy it:
    three backlog entries already describe the behaviour and none is a gate.
  - *If the "report" branch is chosen*: reuse the reported-not-blocking pattern
    `cwf-manage` already has for off-set phase files and SECTION_REFS coverage gaps —
    `log_msg` with "reported, not a violation" wording, deliberately outside the exit code.
    Do not derive a new reporting shape. `CWF::Validate::Security`'s violation record already
    carries a `category` field.
  - *If the "record the invisibility" branch is chosen*: NFR2's exit-status clause becomes
    inapplicable rather than unmet — it is conditional on this branch, not a standing
    requirement.
  - *Sequencing constraint*: this lands in the same changeset as FR2. TC-8's floor is on
    record as the only detector that has ever fired for restrictive drift (Tasks 238, 243,
    both while `validate` reported OK). Inverting it first and adding a replacement later
    answers "why did nothing notice?" by removing the thing that did.
  - *Covers*: backlog Scope item 3, and the Task 238 entry held open for exactly this.

- **FR5 — No CwF write path leaves a host-owned destination more permissive than it found
  it, and none creates one wider than the caller's umask allows.**
  Stated as an outcome. **The mode-intent vocabulary is a design question, not a
  requirement**: `CWF::TaskState` already implements "preserve the destination's mode" today
  by `stat`-ing the target and passing an explicit `mode`, with a comment naming the exact
  widening this task is chasing — so no new helper API is *needed* for the preserve case.
  Whether six sites of that idiom justify one helper affordance is design's call.
  - *Scope — destinations CwF does not own*, i.e. files belonging to the host repository:
    the five `atomic_write_text` call sites that omit `mode`, verified at task start —
    `cwf-apply-artefacts:438` (host `.gitignore` / `.gitattributes`),
    `cwf-apply-artefacts:512` (installed artefact destination),
    `cwf-apply-artefacts:736` (host container file, e.g. `CLAUDE.md`),
    `cwf-claude-settings-merge:631` (`.claude/settings.json`),
    `CWF::Backlog:370` (`BACKLOG.md`).
    Every other `atomic_write_text` caller passes `mode` explicitly, which is what makes
    these five read as oversight rather than intent.
  - *Bounding the headline, so the suite can discharge it*: CwF-owned writes that hand-roll
    a fixed mode — `CWF::TemplateCopier::Core` and `template-copier-v2.1` `chmod 0600` a
    temp file before rename, and several helpers pass `mode => 0600` — can widen a `0400`
    destination by adding owner-write. They are **out of FR5's scope** because the
    destinations are CwF's own artefacts written to a mode CwF chose. This exemption is
    stated rather than assumed; if design disagrees, it widens the scope explicitly.
  - *The second writer must be ruled in or out by name*: `tool-check-seed` defines its own
    independent `sub atomic_write` (hard-coded `0600`, `link()`/`rename` publish) and uses it
    for host settings files. Giving one writer a mode intent and not the other is the
    divergence NFR3 warns about. Its fixed `0600` can only narrow, never widen — which is a
    reason to rule it out, but it has to be *stated* as a decision.
    (`cwf-claude-settings-merge` delegates to `ArtefactHelpers`, so it is not a third writer.)
  - *Two security properties, requirements rather than design details*: the destination's
    mode must be read **without following a symlink** — a planted symlink would otherwise
    have CwF copy an arbitrary file's mode onto the new inode it renames into place — and any
    preserved value must be masked so setuid/setgid/sticky on the destination is not carried
    onto the new inode. NFR4's suid/sgid prohibition covers *recorded* manifest entries only;
    the writer is otherwise uncovered.
  - *A mode that cannot be applied is an error, not a fall-through.* A write whose mode
    application fails must fail loudly and must not leave the destination at a mode the
    caller did not ask for. `atomic_write_text` already dies on a failed `chmod`; this is
    stated so the property survives the change rather than being discovered absent after it.
  - *Acceptance, existing destination — asymmetric on purpose*: the fixture must be a mode
    where **preserve**, **an explicit fixed mode** and **any single default** give three
    different answers. A `0600` destination under `umask 0077` does not: "preserve" and
    "default to `0600`" both pass it, so it cannot fail against the shortcut FR5 forbids.
    Use `0640` or `0400`.
  - *Acceptance, creation — its own criterion, not one artefact's open question*: creating a
    non-existent destination under `umask 0077` yields a mode with **no group or other
    bits** — in particular not `0644`. This is the branch where umask never applies today,
    and it is where CwF currently *creates* `.gitattributes` world-readable on a private
    host.
  - *Explicitly not acceptable*: changing the `0644` default to `0600` and stopping there.
    That swaps one inherited default for another and leaves the same "no way to say
    preserve" gap that produced the defect.
  - *Owner decision, now narrowed*: the `.gitattributes` question ("pass an explicit mode at
    `cwf-apply-artefacts:438`, or accept the new destination into this task") is an instance
    of the creation criterion above, not a substitute for it. It is answered in the
    changeset either way.
  - *Covers*: backlog Scope item 4.

- **FR6 — The cluster ends as one entry or zero.**
  The four superseded entries are retired against this task; the four fold-in candidates are
  each either folded into the survivor or kept with a stated reason. Nothing is dropped
  silently.
  - *Retire*: "fix-security TC-8 asserts a 0444 floor…" (Task 188), "Permission model
    contradiction: TC-8 asserts a floor…" (Task 245), "cwf-manage-fix-security.t TC-8
    asserts a permissions floor…" (Task 251), "Make `.claude/agents/cwf-plan-reviewer-
    misalignment.md` enforced-permission survive git checkout" (Task 149).
  - *Assess for folding rather than blind retirement*: "validate cannot see under-permissive
    drift" (Task 238), "Decide whether fresh install.bash should clamp perms to the recorded
    ceiling" (Task 185), "Install-time chmod 0444 on data/agents files" (Task 143), "A
    manifest entry is a blanket permission grant, unstated" (Task 239). Two more that the
    survivor's own text names — "Permission floor-vs-ceiling: five duplicate entries…"
    (Task 252) and "Recorded permissions: validate says ceiling…" (Task 252) — are duplicates
    of the survivor and retire with it.
  - *Acceptance, with the check named so it is not whatever search the author happens to
    run*: `.cwf/scripts/command-helpers/backlog-manager list` plus
    `grep -n '^## Task:' BACKLOG.md` filtered on `ceiling|floor|permission` returns at most
    one entry describing this contradiction, and each retired entry appears in `CHANGELOG.md`
    against task 268.
  - *Covers*: backlog Scope item 5.

### Requirements challenged and cut

Recorded so the cuts are visible rather than silent:

- **A new `cwf-manage` subcommand for permission reporting** — considered for FR4 and cut.
  Restrictive drift is a property `validate` already has every input to compute; a second
  command would be a second place to forget to run. FR4 now names the existing
  reported-not-blocking pattern instead.
- **A mandated three-intent mode vocabulary on the shared writer** — cut from FR5 as a
  *requirement*. Two of the three intents are expressible today (explicit mode; preserve via
  stat-and-pass, already done in `CWF::TaskState`), so requirements was pre-deciding a design
  question `a-task-plan.md` had correctly left open. The **outcomes** — never widen, never
  create wider than umask — are retained; how the writer expresses them is design's.
- **Justifying all 89 recorded modes** — FR3's original text commissioned a written
  justification for every manifest entry with a `permissions` key while its acceptance
  covered ten files. Narrowed to what this task touches.
- **Making `fix-security` raise to the recorded value** — not adopted. It contradicts the
  ceiling model's own justification for letting an agent run the repair unprompted. FR4
  leaves the door open only as a human action, if design argues for it at all.
- **Re-recording the diagnosis more precisely** — explicitly not a deliverable. Eight prior
  entries did that. The completion criterion is a green suite, not a better description.

**Not cut, though it looks cuttable**: FR5 is separable from FR1–FR4 and could have been
deferred to its own task. It is not, because deferring the write half and landing the read
half is precisely the shape that produced eight entries. The owner considered the split and
chose one task.

### A correction to the source backlog entry

The entry's Completion Criteria say *"`cwf-manage validate` clean, with no recorded mode that
only a permissive umask can produce"*, read by AC2's first draft as clean on a **fresh
clone**. That is unachievable under either reference umask and no recorded value can make it
so: `git clone` sets modes from umask, not from the manifest, so under `0022` data files land
`0644` (owner-write is outside a `0444` mask) and executables `0755`; under `0077` data files
land `0600` (owner-write again). `validate` is clean only *after* the sanctioned repair runs.
AC2 below states the achievable property. This is also precisely what the two install-path
fold-in candidates (Tasks 143, 185) are about — whether `install.bash` should clamp at the
end of `post_install` — which is why FR6 assesses them here rather than leaving them to
collide with this task later.

### User Stories
- **As a CwF maintainer** I want `prove -r t/` to give the same verdict whatever my umask is
  **so that** a red test means my change broke something rather than that I run
  `umask 0077`.
- **As a CwF maintainer** I want a file that has drifted *below* its recorded mode to show up
  somewhere **so that** I find out from a tool rather than from a confusing failure in an
  unrelated test three tasks later.
- **As an adopter of CwF** I want CwF's writers to leave my `.gitignore`, `CLAUDE.md`,
  `.claude/settings.json` and `BACKLOG.md` no more permissive than it found them, and to
  create new ones no wider than my umask would **so that** installing CwF does not quietly
  widen files in my repository.
- **As a reviewer** I want the permission model stated in one place that matches the code
  **so that** I can tell a violation from a convention I have misremembered.

## Non-Functional Requirements
### Performance (NFR1)
- `cwf-manage validate` stays allowlist-based: it may compute more per recorded entry, but
  it must not gain a full-tree scan. Whole-tree traversal is a different feature with a
  different cost profile and is out of scope.
- No measurable change to `prove -r t/` wall-clock beyond the fixtures a new test needs.

### Usability (NFR2)
- A permission finding names the file, the actual mode, the recorded mode, and the single
  command that repairs it — the shape `validate` already emits.
- **Conditional on FR4's "report" branch**: a restrictive-drift report must be visibly not a
  security violation — distinct wording, and an exit-status contract stated explicitly rather
  than inherited. An operator must not learn to ignore a red validate because half of what it
  reports is benign. If FR4 resolves to the "record the invisibility" branch this clause is
  inapplicable, not unmet.
- Error text stays greppable and stable; the checkpoint helper parses nothing, but humans do.

### Maintainability (NFR3)
- The ceiling arithmetic exists twice today — `CWF::Validate::Security` computes
  `actual & ~expected`, `cwf-manage::_apply_recorded_perms` computes `actual & recorded`.
  **Hard requirement**: it must not become three. **Preference, not mandate**: a single owner
  for the rule. Two occurrences is under the Rule of Three, and "duplication is cheaper than
  the wrong abstraction" applies; the counter-argument — that this is one security invariant
  expressed two ways, where divergence is an R1 defect rather than untidiness — is real but
  is design's to weigh, not requirements' to pre-decide.
- **The suite is where this multiplies, and it is in scope.** `file_perms` and
  `_read_recorded_perms` exist in exactly one `.t` file today; FR2, FR4 and FR5 land
  assertions in at least three more. A shared ceiling-assertion helper belongs in the
  existing `t/lib/CWFTest/Fixtures.pm`, not copied per file — which also makes FR2's
  precedence-trap constraint enforceable in one location rather than by review of each copy.
- The mode intent at each write call site is readable at the call site (this is the
  maintainability half of FR5, cited rather than restated).
- Perl core modules only; POSIX targets; `use utf8;` in every `.cwf/` Perl file.

### Security (NFR4)
- **No repair command may raise a permission bit.** Clamping-only is the property that
  justifies letting an agent run `fix-security` without asking.
- **The carve-out, stated by name because it is reachable from an ordinary command.**
  `_apply_recorded_perms`'s `exact` mode **does** raise (`0400` → `0444`), and it is reached
  not only from `install.bash` laydown but from `cwf-manage update`, via
  `apply_exact_perms_or_die`. The earlier draft of this file asserted `exact` was "reserved
  for install-time laydown"; that is false as written, and FR1 would have carried the false
  statement into the one authoritative text. The requirement is therefore: `exact` is a
  **laydown** mode, its callers are enumerated, and whatever invariant keeps it laydown-only
  is stated — or `update`'s exact pass is gated. Silence here reproduces the defect this task
  exists to fix.
- No recorded ceiling for an **executable** entry may carry group/other write or execute
  bits, nor setuid/setgid/sticky. Data entries may keep group/other **read** only where FR3's
  burden of proof is met. (Restated rather than cited because it is a prohibition; the
  citation is `.cwf/docs/conventions/hash-updates.md` § "Recorded permissions are a ceiling",
  so a later divergence between the two texts is detectable.)
- FR5 is a security requirement, not a tidiness one: the destinations include a host's
  `.claude/settings.json`, and its symlink and suid/sgid properties are stated there.
- `validate` must not become able to exit 0 on an over-permissive file. Whatever is added for
  restrictive drift is additive to the existing violation path.

### Reliability (NFR5)
- Repair stays idempotent: running it twice changes nothing the second time.
- The suite's verdict is independent of the developer's umask (FR2, cited) — the task's
  primary reliability property, since a conditionally-green gate is what hid the defect.
- A `sha256` violation continues to block permission repair from being *claimed* as a
  success; surfacing content drift loudly is unchanged by this task. (Whether a mode may be
  clamped on a content-drifted file is a live backlog entry from Task 256 and is **not** in
  scope — named here so it is not mistaken for an omission.)

## Constraints
Restated in full rather than cited, because each is a prohibition and a prohibition reduced
to a pointer reads as permission. Each carries its source so a divergence is detectable.

- **Do not `chmod` files up to a recorded mode to green a gate.** It inverts the security
  posture, produces no git diff (only the exec bit is tracked), and under `umask 0077` the
  next checkout or clamp undoes it. (Source: the backlog entry's own prohibition.)
- **Do not require a umask.** Making the suite green by telling developers to run
  `umask 0022` fixes the symptom by loosening the environment. (Same source.)
- **Do not close this by recording it more precisely.** A better-written deferral is still a
  deferral.
- **Do not relax TC-8's floor without a replacement detector in the same change.**
- **Never recompute a hash to clear a `validate` warning**, and never propose tooling that
  turns a tampering signal into a no-op. (Source: `hash-updates.md` § fix-on-sight and
  § "What NOT to build".)
- Technical: git tracks only the executable bit, so no recorded mode may depend on a checkout
  preserving anything else. This repo runs `umask 0077`; the reference environments for
  acceptance are `0077` and `0022`.
- Integration: `install.bash` laydown applies exact recorded perms afterwards
  (`apply_exact_perms_or_die`), so narrowing a recorded value changes what a fresh install
  converges to — and the same entry point is reachable from `cwf-manage update` (NFR4).

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [x] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition

Unchanged from `a-task-plan.md`: three signals fire, and the split was put to the owner as a
decision. **The owner chose a single task.** Recorded here rather than re-litigated, with the
residual risk named: the failure mode this choice accepts is a long exec phase, and the
failure mode it avoids is landing the read half and re-recording the write half as a ninth
entry.

## Acceptance Criteria
- [ ] **AC1**: `prove -r t/` is green under `umask 0077` **and** under `umask 0022`, each arm
      run on a checkout made under that umask — setting `umask` before `prove` does not
      change modes of files already on disk, so a single-worktree double run proves nothing.
      No permission assertion in the suite changes verdict between the arms. (FR2, FR3)
- [ ] **AC2**: On a fresh clone under each reference umask, `cwf-manage fix-security` followed
      by `cwf-manage validate` is clean, and no recorded mode requires a permissive umask to
      be **reachable** (as defined above). Whether the clamp should also run at install time
      is FR6's fold-in assessment, not a precondition of this criterion. (FR3)
- [ ] **AC3**: The new ceiling assertion is demonstrated to fail against an over-permissive
      fixture, and the `t/` audit for other floor-shaped permission assertions is recorded,
      including a "none beyond TC-8" result if that is what it finds. (FR2)
- [ ] **AC4**: A file below its recorded mode is either reported by a tool or documented as
      deliberately invisible with its detector named; and a test pins the clamp's output on a
      `0444`-recorded, `0600`-drifted file either way. If the report branch is taken, a
      fixture whose only anomaly is restrictive drift asserts (a) the exit status, named and
      distinct from the over-permissive case, and (b) that the wording does not match the
      security-violation text. (FR4)
- [ ] **AC5**: For each host-owned write destination in FR5's scope: writing to an existing
      destination whose mode distinguishes preserve from any fixed default (e.g. `0640` or
      `0400`) leaves that mode unchanged; and creating a non-existent destination under
      `umask 0077` yields a mode with no group or other bits. Both asserted in the suite,
      since `validate` cannot see these paths. The second-writer decision
      (`tool-check-seed`'s own `atomic_write`) and the `.gitattributes` question are each
      answered explicitly in the changeset. (FR5)
- [ ] **AC6**: `backlog-manager list` and a heading grep over `BACKLOG.md` return at most one
      entry describing the floor/ceiling contradiction; each retired entry appears in
      `CHANGELOG.md` against task 268, and each folded or kept entry's disposition is stated.
      (FR6)
- [ ] **AC7**: The permission model is stated once, the enumerated audit sites are recorded,
      and no prose statement in the repository contradicts it — including the
      restrictive-umask case and the `exact`-mode carve-out. (FR1, NFR4)

## Plan Review — requirements

Plan revision reviewed: `e0ad6e343c4932fd02191503a4a5132a70835c32`
Run key: `e0ad6e343c49`

### Security Review

**State**: findings

Summary: NFR4's "no agent-runnable command may raise a bit" is contradicted by cwf-manage update's exact-perms pass (cwf-manage:560); FR5's preserve-mode intent is unbounded on symlink-following and suid/sgid carry-over, and its acceptance omits the create-under-umask case.

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/requirements/e0ad6e343c49/security.md`

### Best-Practice Review

**State**: findings

Summary: write path can silently fall back to a wider default because no requirement demands a failed mode application be surfaced; unifying duplicated permission arithmetic is mandated at two occurrences without the correctness argument that would justify it; file-creation mode is left unasserted while only the overwrite case is pinned

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/requirements/e0ad6e343c49/best-practice.md`

### Improvements Review

**State**: findings

Summary: requirements pre-decide a three-intent write-helper API where a stat-and-pass-mode pattern already used elsewhere in the tree suffices, and one of the three intents has no caller; the recorded-mode justification requirement spans 89 manifest entries while its acceptance covers 10; and several acceptance clauses commission tests and audits the suite already contains

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/requirements/e0ad6e343c49/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/requirements/e0ad6e343c49/robustness.md`

### Misalignment Review

**State**: findings

Summary: plan fixes the permission model's prose in one file while a second full restatement in the repo's own instructions file goes unnamed, and proposes new reporting and writer machinery where a reported-not-blocking pattern and a second atomic writer already exist

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/requirements/e0ad6e343c49/misalignment.md`

**Mechanical check**: 1 advisory finding — a `path:line` citation form read as a path. Addressed by the § "Locators are locators" note; the file exists.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 268
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every FR and NFR was met and traced; `g-testing-exec.md` § "Requirement traceability"
carries the per-requirement table, including NFR3's recorded variance. AC2's correction
made here — that a bare clone is **never** `validate`-clean under either umask, so the
criterion is clamp-*then*-validate rather than validate-on-checkout — was confirmed
empirically in `g-`: both arms report violations on a raw clone and both are OK after one
`fix-security`. AC6 asked for "one entry or zero"; the result is one.

## Lessons Learned
- **This phase is where the task got small.** Reducing nine backlog entries to the single
  reachability property `(recorded & 077) == 0` is what turned four of five scope items
  into a data change. No prior entry named the property, though eight described its
  symptoms — the requirements question "what is the one thing all of these are?" was worth
  more here than any amount of further detail.
- **Correcting the source entry is part of requirements work.** The backlog entry's AC2
  assumed a fresh checkout could validate clean. It cannot, under any umask, and saying so
  here prevented `g-` from chasing an unreachable green.
