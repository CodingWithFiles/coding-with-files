# Install and upgrade release blockers - Requirements
**Task**: 292 (bugfix)

## Task Reference
- **Tracker ID**: internal-292
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/292-install-and-upgrade-release-blockers
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Specify the observable behaviour that clears the six install/upgrade defects verified in
`a-task-plan.md` § "Verification against current code". Mechanisms, and the five open
decisions (OD1–OD5) named there, are resolved in design. Review added **OD6** (FR6): task
creation and every task reader disagree on the task-tree root, so item 5 is either "honour
base-path end-to-end" (wider) or "refuse a non-default base-path loudly" — owner's call.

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

## Functional Requirements
### Core Features
- **FR1 — Upgrade leaves `.cwf/version` consistent and reviewable** (item 1). After an
  install or upgrade by either method — including the case that actually produces the
  defect, a repo whose HEAD already tracks `.cwf/version` from an earlier committed
  install — `git status` does not show `.cwf/version` as both deleted-in-index and
  untracked. Its end state is the same on every install/upgrade, is stated in
  `INSTALL.md`, and keeps changes to it **visible to review** (staged or tracked): the
  file carries `cwf_source` (the update clone URL) and `cwf_install_manifest_sha` (the
  manifest tamper anchor), so an untracked/ignored end state is ruled out.
- **FR2 — A fresh install passes its own validation** (item 2). Immediately after a fresh
  install by either method, under `umask 0077` and `umask 0022`, `cwf-manage validate`
  reports no permission violation. The install only **removes** bits (the recorded-ceiling
  clamp `actual & recorded`, gated on a sha256 match, as `cwf-manage fix-security` does);
  it never raises one, so the bit-raising `exact` mode keeps its single caller. If the
  owner instead declines installer clamping (OD2), FR2 becomes: the install's closing
  output and `INSTALL.md` name the one command that, run straight after the install, makes
  the tree validate-clean.
- **FR3 — No false conflict for an absent CwF block** (item 3). An upgrade whose
  container (`CLAUDE.md`) carries **no CwF block** — no start marker, no end marker, no
  legacy block, or no `CLAUDE.md` at all — does not stop for `CWF_UPGRADE_RESOLVE`,
  whether or not the installed manifest records the artefact. The outcome is the one design
  picks for OD3 (insert, or leave alone); either way the upgrade output says what it did,
  and, when it inserted the block into a container the installed manifest says had one,
  that the block was re-added and how to opt out. Any inserted bytes are the
  sha256-verified shipped artefact. Two cases still stop, exactly as today or louder: a
  block present and differing from both baseline and new (prompts), and an **incomplete
  marker pair** (one marker without the other) — never treated as "no block", because a
  silent insert would write a second pair beside the orphan.
- **FR4 — Settings merge under the sandbox is never a dead end, and never a bypass**
  (item 4). When `.claude/settings.json` cannot be replaced because the Bash-tool sandbox
  denies the write, the merge exits non-zero with a message that names the sandbox as the
  cause and the **one step** to re-run outside it. The merge never writes
  `.claude/settings.json` by a route the sandbox denies (no in-place or alternate-path
  fallback): the sandbox's protection of that file is deliberate. On every exit path
  `.claude/settings.json` is byte-identical to either the old file or the fully merged one.
  The named re-run must work **from the state the failure leaves** — when the failure
  happens inside an install/upgrade, following the message reaches a complete,
  validate-clean install (`.cwf/version` present and consistent per FR1, permissions per
  FR2). A generic `rename … Device or resource busy` with no cause is not acceptable.
- **FR5 — Sandbox requirement documented** (item 1, R5 residue). The statement of which
  install/upgrade steps still need to run outside the Bash-tool sandbox, and why, lives in
  `.cwf/docs/sandboxing.md` § "Limitations (read before relying on this)", CwF's existing
  home for sandbox limits; `INSTALL.md` links to it from its install and upgrade sections.
  Both direct the user to re-run only the named step outside the sandbox; neither advises
  disabling the sandbox wholesale or widening the settings allowlist.
- **FR6 — Task creation and task lookup agree on the task tree** (item 5). A new task
  (top-level and subtask) is created in the tree every task reader then finds it in
  (`/cwf-current-task`, status, delete — all resolve through `CWF::TaskPath::find_base_dir`,
  which hardcodes `implementation-guide`). A configured `directory-structure.base-path`
  that the readers would not honour is never silently ignored: task creation either
  honours it end-to-end or refuses with a named cause. An invalid value (rejected by
  `CWF::Versioning::base_path_checked`: `..`, absolute, under `.cwf`/`.claude`/`.git`)
  refuses task creation with a named cause; it never falls back to another tree. Which of
  "honour end-to-end" or "refuse non-default" ships is **OD6, an owner decision** — the
  first widens scope to every task reader.
- **FR7 — No shipped helper misreports a v2.1 task** (item 6). The helpers in scope are
  those a `git grep` for pinned template-version literals in `.cwf/scripts` finds — at
  baseline `context-manager.d/version` and `validate-migration.sh`. Each either accepts the
  current template version without a warning, a non-zero exit, or advice to "upgrade" to an
  older version, taking "current" from the pool templates' `Template Version` field
  (`.cwf/templates/pool/`, read by `CWF::WorkflowFiles` `$TEMPLATE_VERSION_RE`) rather than
  a new constant; or is retired with every reference removed or replaced (OD5). A genuinely
  older (v2.0) or malformed version is still reported.
- **FR8 — BACKLOG closed out.** Each of the six entries is closed, or narrowed to a named
  residue this task deliberately leaves, in `BACKLOG.md`.

### User Stories
- **As a** user upgrading CwF **I want** the upgrade to leave my index coherent and my
  `CLAUDE.md` untouched unless there is something to merge **so that** I can review and
  commit the upgrade without hand-repair.
- **As a** new user **I want** a fresh install to pass `cwf-manage validate` **so that**
  the first thing CwF tells me is not that its own files are insecure.
- **As a** user on the Bash-tool sandbox **I want** a failed settings merge to tell me
  why and which one step to re-run outside it **so that** I never have to turn the
  sandbox off to finish an install.

## Non-Functional Requirements
### Performance (NFR1)
- No new network access or full-tree pass beyond at most one permission sweep.

### Usability (NFR2)
- Every new failure message names cause and remedy (CwF `[CWF] ERROR:` shape), addressed
  to the user; any path inside a printed command is shell-quoted.

### Maintainability (NFR3)
- Reuse existing accessors and writers rather than adding parallel ones: the permission
  clamp is `cwf-manage fix-security`'s; the base-path validator is
  `CWF::Versioning::base_path_checked`; the current template version comes from the pool.
  Design states whether `install.bash`'s existing `chmod u+rx` pass (`install.bash:270`)
  is replaced by the clamp or kept, so one install does not grow two unrelated permission
  writers. Net new code kept small.
- A template-version check does not just move a pinned literal: a retained helper accepts
  a pool at a later version (e.g. a 2.2 fixture) with no code change.

### Security (NFR4)
- No permission is ever raised by the fresh-install path; no sha256 check is weakened or
  skipped to make install quieter.
- The settings write keeps its atomicity on every path; no non-atomic fallback.
- Text outside the CwF block markers in `CLAUDE.md` is never modified.

### Reliability (NFR5)
- A failure in any new install step is loud (non-zero exit, named cause) and does not
  write `.cwf/version` for an install that did not complete (existing invariant,
  `install.bash:290-291`) — subject to FR4's "re-run works from the state left".

## Constraints
- Perl core modules only; POSIX tools; macOS system-Perl portability.
- `install.bash` runs at bootstrap from a fresh clone; it may only depend on files it has
  just laid down.
- Hash-tracked files edited here refresh their `script-hashes.json` entry in-diff.
- Tests go in the existing `t/` harness; never against the live repo config without
  restore.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes (six defects).
- [ ] **Risk**: isolation needed? No.
- [x] **Independence**: separable? Yes.

Same two signals as the task plan; same recommendation (one task), raised for the owner at
plan review.

## Acceptance Criteria
- [ ] AC1 (FR1): an upgrade test in `t/install-bash-*.t`, starting from a repo with an
      earlier install **committed** (including `.cwf/version`), asserts `.cwf/version`'s
      index state after each method; no `D` + `??` pair; the file is staged or tracked.
- [ ] AC2 (FR2): a fresh-install test under both umasks asserts `cwf-manage validate`
      reports no permission violation and that no mode was raised (or, if OD2 declines,
      runs the printed command and then asserts validate is clean).
- [ ] AC3 (FR3): `cwf-apply-artefacts` tests cover: no block + no installed entry
      (regression); no block + installed entry (no prompt; output line asserted); no
      `CLAUDE.md`; a lone start or end marker (stops, no second pair written); block
      present and divergent (still prompts). Text outside markers byte-identical in every
      case.
- [ ] AC4 (FR4): a test simulating the sandbox's rename denial asserts: non-zero exit; the
      message names the sandbox and the one step, and contains no advice to disable the
      sandbox; `settings.json` byte-identical to the old file; no bypass write. Then,
      inside an install, running the named step reaches a complete install
      (`.cwf/version` present per FR1, validate clean). The ordinary path still writes
      atomically.
- [ ] AC5 (FR5): `.cwf/docs/sandboxing.md` § Limitations carries the statement;
      `INSTALL.md` links to it; neither advises disabling the sandbox or widening the
      allowlist.
- [ ] AC6 (FR6): template-copier tests — default base path (task created and found by
      `find_base_dir` readers); a non-default value (the OD6 outcome: found by the readers,
      or refused with a named cause); an invalid value (`../x`, `.claude/x`) refused, no
      directory created.
- [ ] AC7 (FR7): the `git grep` finds no pinned template-version literal in `.cwf/scripts`;
      each retained helper exits 0 with no warning on a v2.1 task, accepts a 2.2 fixture
      pool unchanged, and still reports a v2.0 or malformed version; no reference to a
      retired helper remains.
- [ ] AC8 (FR8): six BACKLOG entries closed/narrowed.
- [ ] AC9: `prove -r t/` green; `cwf-manage validate` OK.

## Plan Review — requirements

Plan revision reviewed: `5ed864ad706ed815069fa55192af61403b73853a`
Run key: `5ed864ad706e-1791029304`

Mechanical check: one `path-high` on `.cwf/version` — rejected: it is a consumer-side
runtime file, deliberately absent from the source tree (that absence is the defect).

### Security Review

**State**: findings

Summary: four open decisions could weaken a security control unopposed: an untracked .cwf/version hides the update-source URL and tamper anchor from review; the settings merge could write past the sandbox's deliberate protection of settings.json; an install clamp could add a second caller of the bit-raising exact mode; and re-inserting a removed CLAUDE.md block restores agent instructions without consent

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/requirements/5ed864ad706e-1791029304/security.md`

### Best-Practice Review

**State**: findings

Summary: a failed settings merge must leave settings.json whole and valid, never partial (invalid settings silently load sandbox defaults); the sandbox remedy should be re-running one step outside it, not turning it off

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/requirements/5ed864ad706e-1791029304/best-practice.md`

### Improvements Review

**State**: findings

Summary: requirements are minimal except the NFRs: an install-methods clause repeats the FRs, a per-run output line for each fix adds noise nobody asked for, and the performance NFR is unmeasurable and assumes the clamp decision

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/requirements/5ed864ad706e-1791029304/improvements.md`

### Robustness Review

**State**: findings

Summary: a sandboxed settings-merge failure leaves .cwf/version deleted, so the suggested re-run can die; non-default base-path tasks become invisible to every other task reader; a lone CLAUDE.md marker would get a second marker pair silently inserted

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/requirements/5ed864ad706e-1791029304/robustness.md`

### Misalignment Review

**State**: findings

Summary: sandbox guidance is put in INSTALL.md though .cwf/docs/sandboxing.md already owns it; the permission clamp to reuse (cwf-manage fix-security) and the installer's existing chmod pass are not named; the current template version has an existing pool source the plan omits

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/requirements/5ed864ad706e-1791029304/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Requirements held through every pass; Pass 3 (preflight, resume marker) and Pass 4
(tamper refusal) added behaviour under the existing FRs rather than new ones.

## Lessons Learned
Upgrade failure modes (partial laydown, tampered release) were not enumerated here;
they surfaced only in exec review. Name the failure states of a multi-step update
as requirements up front.
