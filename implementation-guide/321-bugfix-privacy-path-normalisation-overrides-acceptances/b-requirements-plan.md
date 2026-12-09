# privacy path normalisation overrides acceptances - Requirements
**Task**: 321 (bugfix)

## Task Reference
- **Tracker ID**: internal-321
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/321-privacy-path-normalisation-overrides-acceptances
- **Template Version**: 2.2
- **Reviewers launched**: best-practice,improvements,misalignment,privacy,robustness,security

## Goal
A consumer install's recorded CwF source (`cwf_source` in `.cwf/version`) survives a
review round's privacy step and still resolves. Route fixed by the owner (a- "Owner
decision"): the record becomes home-free; the Task 317 rule that the user's own location
cannot be accepted, and the privacy step's rewriting of it, are **not** changed.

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
**Correct over Simple and Efficient**, by a small margin of code: the source reader gains
a home expansion it does not have today (a few lines plus tests) so that a committed record
the privacy step has rewritten keeps working. The declined alternatives (an acceptable own
location; a privacy step that skips non-report files) would trade **Correct (security)**
for that, which the standing order rules out. No task-specific weighting factors.

## Terms
Each form is defined by its spelling, the only thing a reader of the record sees.
- **Home form**: a value that is exactly `~` or `file://~`, or begins `~/` or
  `file://~/`. It stands for the running user's home, or a path under it. Nothing else
  carrying `~` is a home form.
- **Unresolvable form**: a value that begins with a placeholder the privacy step writes
  and that names no directory: `{homedir}`, `<repo>`, `<scratch>` or `/tmp/claude-{uid}`,
  each with or without a leading `file://`.
- Every other value, a relative `./…` path included, is neither, and is used as given.

## Functional Requirements
### Core Features
- **FR1 — a fresh install records what the privacy step would write.** When a fresh
  install's source is a local path under the installing user's home directory,
  `.cwf/version` holds the value the privacy step would leave there: a home form, with no
  home-directory path. Only the home is replaced; any other source is recorded as given.
  When the laid-down tree cannot apply the home rule (an older pinned release without it,
  or the rule fails), the installer records the source as given today and logs a note: it
  never aborts the install and never records an empty value. *Accept*: AC1.
- **FR2 — a home form resolves.** Once this version is installed, every `cwf-manage`
  command that uses the CwF source reaches, from a home form, the same repository as the
  absolute path it stands for, whether the value came from `.cwf/version` or from
  `CWF_SOURCE`. This covers the `file://~/…` records sibling installs hold today, with no
  hand repair. *Accept*: AC2.
- **FR3 — a home form names the running user's home.** It resolves against the home of
  the user running `cwf-manage`, so the committed record means "this path under whoever
  runs the update". This is accepted: the absolute form named a directory only its owner
  could use in practice. The run names the resolved absolute source in its output.
  *Accept*: AC2.
- **FR4 — every other value is unchanged.** A value that is neither a home form nor an
  unresolvable form (a network URL, an absolute or relative local path, a URL holding `~`
  elsewhere) is recorded and used exactly as today. *Accept*: AC3.
- **FR5 — what cannot be resolved fails plainly.** An unresolvable form, or a home form
  when the running user's home cannot be used (empty, not absolute, or `/`), stops
  `cwf-manage` before cloning, with a message naming the value and saying `CWF_SOURCE`
  overrides it, as `cwf-manage`'s existing no-source failure does; never a raw `git
  clone` failure. A source inside the consumer's own repository or the scratch parent is
  not a supported install source: its `<repo>` or `<scratch>` record fails here, and a
  record the privacy step wrote as `./…` is not detected. The installer, given a home form
  in `CWF_SOURCE`, refuses it before cloning with the same message rather than resolving
  it. *Accept*: AC4.
- **FR6 — the Task 317 rule stands.** An own-location finding still cannot be accepted, and
  the privacy step still rewrites it in every file it rewrote before; both other routes
  (an acceptable own location, a privacy step that skips non-report files) were declined
  by the owner (a-, "Owner decision"). *Accept*: AC5.
- **FR7 — affected installs are told how to take this update.** An install whose record
  is already a home form runs its old `cwf-manage`, which cannot resolve it, for the
  update that delivers this fix. The release's CHANGELOG entry says to run that one update
  with `CWF_SOURCE` set to the source's absolute path. *Accept*: AC6.

### User Stories
- **As a** maintainer installing CwF from a local clone in my home directory **I want**
  my committed `.cwf/version` to keep working after a review round **so that** an upgrade
  task is not blocked by CwF's own privacy step.
- **As an** owner **I want** my home path kept out of committed files without an
  acceptance I cannot give **so that** the Task 317 guarantee holds unchanged.

## Non-Functional Requirements
### Usability (NFR2)
- No new option, variable or step for the user beyond FR7's one-off note. FR5's message is
  the only new output.

### Security (NFR4)
- One rule, by construction: the writer (FR1) produces its value with the privacy step's
  own home lookup and home replacement, and the reader (FR2) resolves a home form with the
  same home lookup. Neither side carries a second copy of that rule, takes the home
  from the environment, or lets a shell evaluate the value (no tilde, parameter or glob
  expansion, no `~user` form).
- The resolved source is passed to git as before (a single argument, not through a shell).
  A committed `.cwf/version` can already name any source; this adds no capability.
- `CWF_SOURCE` from the environment keeps its precedence (Task 115, decision 2: a
  transient override, never persisted).

## Constraints
- FR6 is the binding constraint on route.
- Perl core modules only. The installer script stays Bash; it may call a CwF Perl helper
  from the tree it has just laid down, as it already does for other helpers.
- An install or update never rewrites an existing record: `cwf-manage update` keeps the
  `cwf_source` it loaded (it does not re-record the transient `file://<clone>` source it
  hands the installer). Existing records become home-free through the privacy step, and
  FR2 resolves them.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one record, its writer, its reader.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No — writer and reader must agree.

## Acceptance Criteria
- [ ] AC1 (FR1, NFR4): with a test home set through the privacy step's own home hook
  (the one the privacy tests use), a fresh install from a source under it records a home
  form that the privacy step's normalisation leaves unchanged; the same with `HOME` set to
  a different directory; a source in a sibling directory sharing the home's leading
  characters is not recorded as a home form; with a home of `/`, nothing is recorded as a
  home form; installing a ref whose tree lacks the home rule records the source as given,
  with a note, and the install completes.
- [ ] AC2 (FR2, FR3): `cwf-manage list-releases` reaches the test source from
  `file://~/…`, `~/…` and bare `file://~`, both from `.cwf/version` and from
  `CWF_SOURCE`, naming it as an absolute path; one `cwf-manage update` from a
  `.cwf/version` holding `file://~/…` succeeds and names the absolute source.
- [ ] AC3 (FR4): URL, absolute and relative local sources are recorded and used
  byte-for-byte as before; a URL holding `~` elsewhere passes through.
- [ ] AC4 (FR5): each unresolvable form, and a home form when the home is empty, not
  absolute or `/`, stops before cloning with the message naming `CWF_SOURCE`; so does the
  installer given a home form in `CWF_SOURCE`.
- [ ] AC5 (FR6): the privacy step's behaviour is unchanged: `CWF::Privacy` and
  `cwf-privgrep` are untouched, `CWF::ReportPreserve` may only expose its existing home
  lookup and home replacement for reuse, the privacy tests pass unmodified, and the full
  suite (`prove -r t/`) passes.
- [ ] AC6 (FR7): the task's CHANGELOG entry carries the one-off `CWF_SOURCE` instruction
  for installs whose record is already a home form.

## Review: requirements

Run key: `26cd65044783-1796817607`

### Best-Practice Review

**State**: no findings

Summary: requirements now define home and unresolvable source forms by spelling and keep each rule in one place; plan is consistent with the requirements best-practice set

### Improvements Review

**State**: findings

Summary: the acceptance test for resolving home-form sources runs every form and origin through the slow clone-and-install update path, though both commands share one resolver; the cheap list path plus one update run covers the same

Report: `implementation-guide/321-bugfix-privacy-path-normalisation-overrides-acceptances/plan-reviews/requirements/26cd65044783-1796817607/improvements.md`

### Misalignment Review

**State**: findings

Summary: sharing the privacy step's home rule means calling a function that also needs a scratch directory a fresh install lacks, while the plan freezes the module that could expose the home part alone

Report: `implementation-guide/321-bugfix-privacy-path-normalisation-overrides-acceptances/plan-reviews/requirements/26cd65044783-1796817607/misalignment.md`

### Privacy Review

**State**: no findings

Summary: the requirements plan and its changeset name only public modules, task numbers, placeholders and made-up example home paths; nothing about the owner's machine, people or organisation

### Robustness Review

**State**: findings

Summary: the installer's call to the privacy normaliser has no defined fallback when the installed release lacks it or it fails, and a ~ source given straight to the installer still ends in a raw git clone failure

Report: `implementation-guide/321-bugfix-privacy-path-normalisation-overrides-acceptances/plan-reviews/requirements/26cd65044783-1796817607/robustness.md`

### Security Review

**State**: no findings

Summary: home-free cwf_source stays safe: one user-database home lookup on both sides at a path boundary, nothing shell-evaluated, source still passed to git as one argument, bad homes stop before cloning

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
