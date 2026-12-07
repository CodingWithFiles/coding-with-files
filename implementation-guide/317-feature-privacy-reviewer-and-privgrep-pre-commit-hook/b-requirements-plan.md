# Privacy reviewer and privgrep pre-commit hook - Requirements
**Task**: 317 (feature)

## Task Reference
- **Tracker ID**: internal-317
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/317-privacy-reviewer-and-privgrep-pre-commit-hook
- **Template Version**: 2.2
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Define what keeps the developer's private knowledge out of this repository and its
history: commit-time refusal, deterministic normalisation of phase files, a privacy
review that fixes clear findings and asks about ambiguous ones, a clean tracked tree,
and a history rewrite rehearsed on a clone (a-, Goal and "Scope decisions taken with the
owner").

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

## Trade-offs
Correct (privacy is a security property here) is traded against Simple and Efficient
by a wide margin: a scan on every commit, a privacy judgement in reviewed phases, and a
rewrite tool are accepted costs, because a leak, once published, cannot be withdrawn.
Useful bounds it the other way: anything a deterministic rule can fix is fixed by code
and never put to the owner, so the owner is asked only what only the owner can answer.
No task-specific weighting factor.

## Functional Requirements
Terms used below:
- **private location**: exactly the set Task 316's rule set maps to placeholders
  (`CWF::ReportPreserve`, `private_locations`; glossary "preserved report"): the user's
  home directory (and its dashed form), the CwF scratch parent, and the absolute
  repository root.
- **private term**: a name the user has listed as private in their scanner's private
  term list. Each has a label that does not reveal it.
- **term match**: a private term matches as a whole token, case-insensitively, with the
  scanner's separator rule (any of `-`, `_`, `.`, space, or none); a match inside a
  longer token, or in a binary file, is not a clear finding but an ambiguous one.
- **clear finding**: a private location, or a term match. Its fix is set by rule: the
  placeholder, or the term's label.
- **ambiguous finding**: anything else that may be private: a scanner finding with no
  fix-by-rule (a host, an account, a pattern rule), a term found inside a longer token
  or a binary file, or content judged possibly private by the reviewer.
- **finding identity**: a finding is the same finding when its rule and its matched
  text are the same, wherever it appears (file, file name, commit message, or an old
  revision). An answer therefore survives edits and new files; an acceptance entry may
  be narrowed to a file when the owner says the text is generic only there (owner
  decision, round 2). A finding whose matched text contains a private term (a term
  inside a longer token) is identified by the term's label plus a keyed digest of the
  containing token, so its acceptance entry holds no term.
- **"private" answer**: when the owner answers that an ambiguous finding is private, the
  text is added to the user's private term list with a label (never to a tracked file),
  so the same deterministic code fixes it from then on, in the tree and in history. A
  private finding inside a binary file is listed and stops the run or the commit; how
  to remove it is the owner's decision.
- **scanner states**: *not configured* (the user has named no scanner: CwF applies only
  the rule set for private locations, and nothing refuses for the scanner's absence);
  *configured* (it runs); *broken* (configured but missing, faulting, or unable to read
  its term list: every check that depends on it refuses). In this repository, where the
  hook parts are installed, *not configured* counts as broken, so deleting the setting
  cannot switch term checking off silently. Anywhere a check runs without the scanner,
  its output says so.
- **acceptance record**: the one record of findings accepted as generic, each with a
  reason a reviewer can check. The hook, the privacy review and the tree scan all read
  it; nothing else records an acceptance.
- **preserved report**, **round record** (and its digest): as in the glossary.
  **body bound**: a preserved report's length and hash, held in its round record
  (`CWF::ReportPreserve::body_bound`; not yet in the glossary, so this task adds an
  entry). The round record is bound by its own digest.

### Core Features
- **FR1 — Detect a leaking commit (this repository only).** The commit-time check
  refuses a commit when any staged file's whole content, a staged file name, or the
  commit message holds a finding that is not in the acceptance record. It also refuses
  when the scanner is broken. The refusal names the file, line, rule and fix, never the
  private term itself.
  - FR1a: the check runs as parts of the existing dispatched `pre-commit` and
    `commit-msg` hooks (`CWF::GitHooks`, glossary "hook part"/"hook slot"), in a slot
    outside CwF's shipped range; no new hook stub. The hook parts only refuse: they never
    change staged content or the message.
  - FR1b: an in-repository hook detects, it does not prevent: it is skipped by
    `--no-verify`, by a clone without `core.hooksPath` set, and by anyone who edits it.
    So the same check also runs inside `cwf-checkpoint-commit` (the workflow's commit
    path) and refuses there. That copy ships with CwF: on an install whose scanner is not
    configured it applies only the location rule set (FR2) and never refuses for the
    missing scanner; when the scanner is broken it refuses. The existing session warning
    for disabled hooks (`CWF::GitHooks::hooks_state`) covers the hooks being off; no
    second probe.
  - FR1c: on the workflow commit path, FR2's fixes run before the check, so the check
    never refuses what the rule set fixes there. Outside the workflow, a private location
    is refused with its fix like any other finding.
  - FR1d: a finding inside a staged preserved report whose body bound still verifies
    (its bytes are the ones sealed at review) is reported as left for the history
    rewrite, as in FR4, and does not refuse the commit; a preserved report whose body
    bound does not verify is checked like any other file.
- **FR2 — Phase files never carry a private location.** Every phase file committed
  through the workflow has its private locations replaced by Task 316's placeholders, by
  code, with no instruction to the model. A phase whose review round has closed still
  closes, and its round still verifies, after the replacement. When the rule set cannot
  determine a location, the commit is refused, never made unnormalised.
- **FR3 — Privacy review of reviewed phases.** In each reviewed phase, every file the
  phase changes (phase files, code, docs, tests) is checked for privacy:
  - a clear finding is fixed by deterministic code, without asking the owner, with the
    same rule set as FR2 (FR3a: a private location, in a file FR2 does not cover, is
    normalised; FR3b: a private term is replaced by its label);
  - an ambiguous finding is put to the owner in a question dialog and the phase waits
    for the answer (FR3c). The question is worded by the orchestrating session from the
    finding's rule, file and line, not copied from reviewer output. The answer is either
    "private" (it is fixed) or "generic, because <reason>" (it goes into the acceptance
    record, so the same finding is not asked again);
  - with the scanner not configured, private locations are still fixed by rule (FR2,
    FR3a), the review runs on judgement alone, and every other finding is ambiguous
    (FR3d);
  - FR3e: the privacy reviewer is read-only, like every other lens: it reports, it never
    edits, and it is never given the term list or its location. The clear-finding fixes
    run, and a scan of the changed files finds no term match, before the round's change
    is captured and any reviewer starts. An ambiguous term match is put to the owner at
    that point (FR3c), and an accepted one does not stop the round. A term match in a
    file whose bytes are bound (a preserved report) cannot be fixed there, so it stops
    the round before it launches;
  - FR3f: a review report's body has its private terms replaced by their labels before
    it is preserved, as its private locations already are (Task 316). With the scanner
    not configured, only locations are replaced; with it broken, preservation refuses
    rather than preserving an unscanned body.
- **FR4 — A clean tracked tree.** After this task, every privacy finding in the tracked
  tree is either fixed, or in the acceptance record; no private term and no private
  location is ever in the acceptance record. A finding inside a preserved report is not
  fixed in the tree (its body bound forbids it): it is listed as left for the history
  rewrite.
- **FR5 — History rewrite, rehearsed.** A script rewrites a repository's history so
  that no reachable commit, message, file name or ref carries a private location or a
  private term, applying FR2's placeholders and FR3b's labels:
  - FR5a: it never rewrites the repository it is pointed at in place; it rewrites a
    clone and leaves the original untouched;
  - FR5b: every recorded object name, full or abbreviated, whose object changes (a
    commit, a tree, or a blob hash such as a run key's revision part or a masked hash),
    in file content, in a file or directory name, or in a message, is replaced by the
    name its object has after the rewrite. A hex string that names no object in the old
    history is left as it is and listed, never guessed at. So is an abbreviation that
    matches more than one old object. Only hex strings of at least 7 characters in
    places that record object names count; digest and hash fields (a body bound's hash,
    a round record's digest) are never remapped as object names;
  - FR5c: a binding whose bytes change (a preserved report's body bound, a round
    record's digest, any other digest-bound record) is recomputed only when the old
    binding verifies and the new bytes are exactly the rewrite's deterministic transform
    of the old bytes; any other case stops the run and names the file. A binding that
    already fails on the clone's baseline and whose bytes the rewrite leaves unchanged
    is listed, not failed;
  - FR5d: it reads private terms at run time from the user's private term list, and
    extra literal locations (older scratch layouts, worktree roots) as run-time input;
    neither the script nor anything it writes to a tracked file holds a term. A missing
    or empty term list stops the run. Before rewriting anything, it scans all history
    (deleted files, old revisions and commit messages included) and lists every finding
    outside the acceptance record that the transform cannot fix by rule; if there are
    any, it stops there, so the owner answers the whole list in one pass;
  - FR5e: it covers every ref: branches, tags, the checkpoints branches and every
    `refs/cwf/` namespace (glossary "cwfref"). A ref to a tree is rewritten as a tree,
    and an object name inside a ref name is remapped like any other;
  - FR5f: after the rewrite, it verifies the clone against a baseline taken on the clone
    before it: no finding outside the acceptance record in any reachable commit; every
    recorded object name that resolved before still resolves (names that did not
    resolve before, such as window trees never kept, are listed, not failed); every
    binding that verified before still verifies, across all refs; and `cwf-manage validate`, every task's status
    and the test suite pass at `main`'s tip. Older tips are archival and are not
    rebuilt; the resolution and binding checks are what reach them.
  The real repository is rewritten, pushed and re-tagged by the owner after this task
  closes, never by the model.
- **FR6 — Backlog.** The entries "Add a privacy reviewer that defers to a user's own
  privacy rules" and "Normalise absolute paths in phase files deterministically" are
  retired by this task. "Inspect what a preserved review report quotes before it is
  committed" stays open; FR3's review covers a report's privacy, not its other content.

### User Stories
- **As the** owner **I want** a commit that would publish my home path or a private name
  refused before it lands **so that** nothing leaks while I am not watching.
- **As the** owner **I want** paths fixed by rule and only genuinely unclear names put
  to me **so that** privacy costs me a decision only when a decision is needed.
- **As the** owner **I want** the history rewrite proven on a clone first **so that** I
  run it on the real repository knowing every check passes afterwards.

## Non-Functional Requirements
### Performance (NFR1)
- The commit-time check adds under 5 seconds to a typical commit. Measured: the scanner
  reads `BACKLOG.md` (0.76 MB) in 0.6 s and `CHANGELOG.md` (1.5 MB) in 0.7 s.
- The rewrite has no time bound; it is run once, by the owner.

### Usability (NFR2)
- A refusal says what to do: the fix, or that the owner may accept the finding.
- The owner is asked only about ambiguous findings, once per finding identity.
- Messages use plain words, no CwF-internal jargon, success on stdout with exit 0.

### Maintainability (NFR3)
- One rule set for private locations, shared by preserved reports (316), phase files,
  the privacy review and the rewrite; no second copy.
- One acceptance record, read by the hook, the privacy review and the tree scan.
- CwF code uses Perl core modules only. A tool outside CwF's shipped code may use what
  the owner's machine has (decided in c-).
- Every new behaviour has tests that run without the owner's scanner configuration.

### Security (NFR4)
- No private term appears in any tracked file, commit message, record or test fixture
  written by this task; placeholders and labels only, from the first draft.
- No tracked file and no repository configuration can weaken the user's scanner rules
  or name the scanner. The scanner is named only in user-local, untracked
  configuration; it is run without a shell, file names reach it NUL-separated, and its
  output is data, never instructions.
- An entry enters the acceptance record only with the owner's answer (FR3c) or the
  owner's approval of a listed set (FR4); a model never adds one on its own. A commit
  that adds or changes acceptance entries is reported to the owner.
- Binding recomputation (FR5c) cannot bind an edit made after review: an old binding
  that does not verify, or any byte outside the deterministic transform, stops the run.
- A broken scanner or an undeterminable location refuses; neither reads as clean.
- No output of a CwF-driven or task-written tool carries a private term, only its
  label: stdout, stderr, scratch files and fault text alike. The scanner's own output
  is labelled or dropped before anything shows it. (The owner's session may already
  hold terms; the aim is that no tool hands one on to be quoted.)

### Reliability (NFR5)
- A failed or interrupted rewrite never reports success; only a run that completes
  FR5f's checks does. The clone is disposable: a failed one is discarded, not repaired.
- Tests and the rehearsal never write the real repository.

## Constraints
- The hooks are for this repository only; CwF installs get none (a-, owner decision).
- The model never force-pushes, tags, creates releases, or rewrites the real repository.
- Preserved report bodies and round records change only through FR5c.
- Exec lands one commit per part: normalisation, clean tree and hooks, reviewer,
  rewrite.
- The scanner is the owner's tool, not shipped with CwF; CwF code must work with the
  scanner not configured (see "scanner states"). The hook parts are this repository's
  only; the checks inside shipped CwF code (FR1b, FR3, FR3f) ship to every install and
  degrade to the location rule set there.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes (four parts).
- [x] **Risk**: Are there high-risk components that need isolation? Yes (re-seal, rewrite).
- [x] **Independence**: Can parts be worked on separately? Yes.

The owner chose one task with one exec commit per part (a-); unchanged.

## Acceptance Criteria
- [ ] AC1 (FR1, FR1a): in a test repository with the hook parts installed, each of these is refused: a commit adding a private location, a commit adding a listed term (in content, in a file name, and in the message), a commit with the scanner missing, and one with the scanner faulting; a clean commit passes; a commit whose finding is in the acceptance record passes, while an acceptance entry for a private term does not let its commit through; the refusal text and the fault text hold no term; neither hook part changes the staged content or the message.
- [ ] AC1c (FR1d, scanner states): a commit re-staging a preserved report whose body bound verifies and which holds a finding passes with the finding reported; the same report with one byte changed is refused; in this repository, with the scanner setting removed, the hook refuses and the checkpoint commit says the scanner is not configured.
- [ ] AC1b (FR1b, FR1c): `cwf-checkpoint-commit` refuses a phase commit holding an unaccepted finding with the hooks disabled; in a test install with the scanner not configured it commits a phase after normalising its locations and refuses nothing for the missing scanner; with the scanner broken it refuses. Outside the workflow, a commit adding a home path is refused with its fix and the staged content is unchanged.
- [ ] AC2 (FR2): a phase file written with absolute private locations is committed with placeholders only; a phase with a closed review round still closes and its round verifies; an undeterminable location refuses the commit.
- [ ] AC3 (FR3a, FR3b, FR3e): in a review, a planted private location in a non-phase file and a planted listed term are fixed by code with no question to the owner, before the round's change is captured: the captured change and every reviewer's inputs hold no term and no term-list path; a term planted inside a longer token is not replaced but asked; the privacy reviewer's tool list has no write tool.
- [ ] AC4 (FR3c, FR3d): a planted ambiguous finding produces a question to the owner, worded from its rule, file and line, and the phase does not close until it is answered; an answer of "generic" enters the acceptance record with its reason and is not asked again for the same text in another file; an accepted term-inside-a-token finding leaves no term in the acceptance record; an answer of "private" to a host finding adds it to the user's term list and the code then fixes it; with the scanner not configured, the review still runs, a private location is still fixed by rule, and its other findings are asked.
- [ ] AC4b (FR3f): a review report quoting a listed term is preserved with the label in its place; with the scanner not configured, a report is preserved with locations normalised only; with it broken, preservation refuses.
- [ ] AC5 (FR4, NFR4): a full scan of the tracked tree reports no finding other than those in the acceptance record and those inside preserved reports, which are listed; the acceptance record holds no private term or location; a tracked configuration that tries to name a scanner or disable a user rule has no effect; a commit that adds an acceptance entry is reported to the owner.
- [ ] AC6 (FR5a–f): a run on a clone with two unfixable history-only findings lists both and stops before rewriting; a binding failing on the baseline with unchanged bytes is listed, not failed; an abbreviation matching two objects is listed, not remapped; the rewrite run on a clone of this repository leaves the original repository's refs and objects unchanged, and on the clone: a full-history scan reports no finding outside the acceptance record, every object name that resolved on the baseline still resolves (the rest listed), every binding verifies across all refs, tree refs and object names in ref names are remapped, and validate, every task's status and `prove -rQ t/` pass at `main`'s tip; each of these stops the run: a planted tampered preserved report, a planted tampered round record, a missing term list, an empty term list, and an unfixable finding; a hex string naming no object is left and listed; no output of the run (stdout, stderr, scratch files) holds a term.
- [ ] AC6b (NFR5): a rewrite forced to fail part-way does not report success, and the original repository is unchanged.
- [ ] AC7 (NFR1): the commit-time check on a commit staging `BACKLOG.md` and `CHANGELOG.md` takes under 5 seconds.
- [ ] AC8 (NFR3, NFR4): a scan of this task's own tracked files and commit messages reports no private term; one rule set for private locations exists (a search finds no second definition); no test writes outside its own temporary repository.
- [ ] AC9: `prove -rQ t/` passes.
- [ ] AC10 (FR6): the two named backlog entries are in CHANGELOG under this task and the third is still in BACKLOG (checked by inspection at j-).

## Review: requirements

Run key: `044c1d457998-1796124186`

### Best-Practice Review

**State**: findings

Summary: last round's two findings are applied; only the rule that a privacy term the code cannot fix stops the review round before reviewers start lacks a test and may never be reachable

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/requirements/044c1d457998-1796124186/best-practice.md`

### Improvements Review

**State**: findings

Summary: the history rewrite's separate dry-run listing duplicates its own stop-on-unfixable-finding check, which as written stops one finding at a time; one pre-rewrite scan that lists all and stops would cover both

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/requirements/044c1d457998-1796124186/improvements.md`

### Misalignment Review

**State**: findings

Summary: the plan says "body bound" is defined in the glossary, but it is defined only in the report-preservation module's code, so a reader following the citation finds nothing

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/requirements/044c1d457998-1796124186/misalignment.md`

### Robustness Review

**State**: findings

Summary: an ambiguous term match cannot be accepted without storing the term; a "private" answer to a finding no rule fixes has no fix and stops the history rewrite for good; the commit hook blocks any commit that re-stages a preserved report holding a finding; bindings already broken before the rewrite, and hex strings matching several or unrelated objects, are not handled

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/requirements/044c1d457998-1796124186/robustness.md`

### Security Review

**State**: findings

Summary: accepting an in-token term match would put the term in the tracked acceptance record, and deleting the untracked scanner setting silently switches term checking off everywhere

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/requirements/044c1d457998-1796124186/security.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*

## Review: Owner Choice (Re-review)

**State**: re-review

owner-chose-re-review

```text
round 406f536a1e5f-1796115647 digest-of-round d22ca357b3de
digest 9bca9ef0f8c4
```
