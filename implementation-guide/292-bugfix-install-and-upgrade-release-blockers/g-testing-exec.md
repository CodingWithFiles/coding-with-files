# Install and upgrade release blockers - Testing Execution
**Task**: 292 (bugfix)

## Task Reference
- **Tracker ID**: internal-292
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/292-install-and-upgrade-release-blockers
- **Template Version**: 2.2
- **Review Anchor**: d8492c9572525454bef2171cdfdc3206aa6734d3
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

`prove -r t/` at `d8492c95`: 149 files, 3030 tests, **PASS**. `cwf-manage validate`: OK.

### Functional Tests

| Test ID | Where | Status | Notes |
|---------|-------|--------|-------|
| TC-1 | `t/install-bash-read-tree.t` (reinstall), `t/cwf-manage-update-end-to-end.t` (update) | PASS | `.cwf/version` staged or clean, never `D ` + `??` |
| TC-2 | `t/install-bash-read-tree.t` | PASS | gitignored `.cwf/version` still staged |
| TC-3 | `t/install-bash-read-tree.t` | PASS | copy: tracked, not deleted |
| TC-4 | `t/install-bash-read-tree.t` | PASS | both methods × umask 0077/0022: `fix-security --dry-run` would repair 0 |
| TC-5 | `t/install-bash-read-tree.t` | PASS | tampered recorded file ⇒ fatal, names `fix-security` + `CWF_FORCE=1`, no version |
| TC-6 | `t/cwf-apply-artefacts.t` | PASS | 10 subtests, one per outcome-table row and resolve value |
| TC-7 | `t/cwf-apply-artefacts.t` | PASS | no `CLAUDE.md` ⇒ created with exactly the block |
| TC-8 | `t/cwf-apply-artefacts.t` | PASS | four bad shapes ⇒ abort with counts, byte-identical |
| TC-9 | `t/cwf-apply-artefacts.t` | PASS | divergent block, `=abort` ⇒ abort |
| TC-10 | `t/artefacthelpers.t` | PASS | fifo case covered by a directory (one kind case) |
| TC-11 | `t/cwf-claude-settings-merge.t` TC-U5e | PASS | no bypass advice, byte-identical, no temp file |
| TC-12 | `t/cwf-manage-update-end-to-end.t` | PASS | no partial-state banner, tree unchanged |
| TC-13 | `t/install-bash-read-tree.t` | PASS | refuse, no `.cwf/`; re-run after chmod completes |
| TC-14 | `t/template-copier-base-path.t` | PASS | 9 subtests; legacy/non-scalar/non-object do not echo the value |
| TC-15 | `t/context-manager-version.t` | PASS | 13 assertions incl. bumped-pool copy and missing pool |

**Regression proof.** The baseline tree (`74e7fe20`) exported to scratch with this
task's `t/` overlaid: every new case above fails there, except TC-3 (the copy path is
unchanged by design). So the tests detect the defects they target.

### Manual checks (in this sandboxed session)

| ID | Result | Notes |
|----|--------|-------|
| M-1 | PASS | Perl predicate and a verbatim copy of the bash loop agree on the live repo: `.claude/settings.json`, `.claude/skills` **and `.claude/agents`** not writable. |
| M-2 | PASS | live `cwf-claude-settings-merge` exits 1 with the refusal; `settings.json` sha unchanged (`8ca1872f…`); no temp file. |
| M-3 | PASS | `git grep -nE '"2\.[0-9]"' -- .cwf/scripts`: no hits. A wider grep finds only the format-carrier maps in `TaskLayout.pm`/`PhaseSetHistory.pm` (file layout ⇒ format), which are not current-version pins. |
| M-4 | PASS | `sandboxing.md` § Limitations bullet and both `INSTALL.md` notes present; link anchor resolves; no disable/allowlist advice. Observation: the bullet names `settings.json` and `skills`, but M-1 shows `agents` is read-only here too. |
| M-5 | PASS | 297 R5 restage + sandbox-off marked delivered (runbook residue stays); 511, 1689, 1888, 3664, 11168 retired under Task 292 in CHANGELOG; no base-path residue entry (dropped per OD6). |

### Non-Functional Tests
- **Security**: TC-11/12/13 no bypass write, no disable advice; TC-4 nothing above
  ceiling; TC-6 no unprompted write without a sha; TC-14 no echo of unvalidated values.
- **Usability**: each refusal asserted for cause and remedy.
- **Reliability**: TC-13 re-run from the state left; TC-12 no partial state.
- **Performance (NFR1)**: one `fix-security` sweep added to install; update path
  unchanged apart from one `git add`. Inspected, not timed.

## Test Failures

None in the final run. During f-, TC-3 failed once in the full run: two installs in one
second write a byte-identical `.cwf/version`. Fixed in f- by accepting "unchanged".

## Coverage Report

Every row of the D3 outcome table, every D4 rule (Perl twin), every D5 refusal
branch and every D6 case has a test. Gap: the bash twin is exercised on its
not-writable branch only (TC-13); its symlink, kind and ancestor branches rely on M-1
agreement (also a best-practice f- finding).

## Pass 2 Results

Covers f- Passes 2 and 3 (`9efb6cc8`, `8297af8e`). `prove -r t/` at `8297af8e`: 149
files, 3045 tests, **PASS**. `cwf-manage validate`: OK.

| Test ID | Where | Status | Notes |
|---------|-------|--------|-------|
| TC-1 – TC-15 | as Pass 1 | PASS | rerun in the full suite |
| TC-16a–d | `t/cwf-apply-artefacts.t` | PASS | baseline from HEAD; corrupt HEAD manifest refused, never the on-disk fallback; untracked ⇒ on-disk |
| TC-17 | `t/cwf-apply-artefacts.t` | PASS | dry run over work for every strategy: tree snapshot unchanged |
| TC-18 | `t/cwf-apply-artefacts.t` (bad-shape subtests) | PASS | each marker's lines located; refused, untouched |
| TC-19 | `t/cwf-manage-update-end-to-end.t` | PASS | refused before laydown; tree clean; no resume marker |
| TC-20 | same | PASS | killed and exit-3 preflights refuse |
| TC-21/22 | same | PASS | both failure points resume on re-run; marker removed; upstream source recorded |
| TC-23 | same | PASS | stale, clean, truncated, symlink, forged, pin-mismatch, not-committed |
| TC-24 | same | PASS | changed preamble replaces an untouched block, unprompted |
| Task 156 regression | same | PASS | banner says re-run; resume marker left for the re-run |

**M-6**: PASS. INSTALL.md § "Recovering an install stuck on an old `cwf-manage`" opens
with the re-run rule, names the two cases that cannot re-run, and gives the
restore-then-re-run commands. **Deviation from e-**: the BACKLOG `cwf_source` entry is
removed, not narrowed (recorded in f- Pass 3), since a re-run takes the source from HEAD.

**Regression proof.** Today's `t/cwf-apply-artefacts.t` run on the f- Pass 2 tree
(`9efb6cc8`, exported to scratch): TC-16a, TC-16c, TC-17 and all four TC-18 shapes fail;
TC-16b and TC-16d pass, as they should, since both outcomes are unchanged by Step 8.
f- Pass 3 records TC-24 failing before Step 8. TC-19 – TC-23 test new behaviour.

**Not tested**:
- the TTY branch of the `cmd_update` preflight: the `keep` override, its log line, and
  `CWF_UPGRADE_RESOLVE=prompt` read as unset;
- the failed `git add -f -- .cwf/version` branch (held for the owner since f- Pass 2).

**Pass 1 gaps now closed**: the bash twin is exercised on every branch
(`t/install-bash-read-tree.t`), and `sandboxing.md` names `.claude/agents` (the M-4
observation).

## Pass 3 Results

Covers f- Pass 4 (`c72ae783`) plus the fixes this round's reviews asked for (below).
`prove -r t/`: 149 files, 3048 tests, **PASS**. `cwf-manage validate`: OK.

| Test ID | Where | Status | Notes |
|---------|-------|--------|-------|
| TC-1 – TC-24 | as Pass 2 | PASS | rerun in the full suite |
| TC-20 (exit 2) | `t/cwf-manage-update-end-to-end.t` | PASS | the preflight now refuses exit 2, as the real run does |
| TC-25 | same | PASS | a release failing its own manifest: refused, "do not re-run", no re-run banner, no resume marker |
| TC-26 | same | PASS | a tampered release whose install.bash has no gate (a pre-292 target): the `apply_exact_perms_or_die` route refuses, warns against starting Claude Code, no banner, no marker |
| TC-27 | same | PASS | the release's `fix-security` exits 1: install.bash says "without finding a changed file", not tampering; re-run banner and marker kept |
| fix-security exit 3 | `t/cwf-manage-fix-security.t` TC-3/4/5, FR2 dry-run | PASS | sha256/missing ⇒ 3; unparseable hashes still 1 |

**Deviation from e-.** TC-20 in e- says the preflight accepts `{0, 2}`. f- Pass 4
(robustness 3) narrowed it to `{0}`, and the TC-20 exit-2 case asserts the narrower set.

**Regression proof.** Today's two test files run on the pre-Pass-4 tree (`a6bb17b2`,
exported to scratch): TC-25's four assertions and the four exit-3 assertions fail. Four
other fix-security subtests fail there (TC-1, TC-8, TC-10 and FR4, all permission-ceiling
checks). The same four also fail on an export of the fixed tree (`c72ae783`), so the
export's file modes cause them, not the code.

**Fix applied at g-** (security finding 1). The `$refuse_tampered` message now also says
not to start Claude Code until the tree is restored, because hooks in
`.claude/settings.json` run scripts from it. On the pre-292-target route the laid-down
settings merge has already run, and install.bash prints nothing. TC-26 asserts this.
`cwf-manage` is resealed.

**Not tested** (in addition to Pass 2's list): a real chmod failure inside `fix-security`.
TC-27 reaches the same install.bash branch through a stubbed exit 1.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/changeset-reviews/testing-exec/d8492c957252-1791109871/security.md`

Summary: the tamper refusal reached after the laid-down settings merge (pre-292 targets)
omitted install.bash's "do not start Claude Code" warning. Applied at g- (above). A
side note: f- Pass 3's Step 11 text says `--git-common-dir`, but the code uses
`--git-dir`, as the Pass 3 Review Disposition records. The code is correct. Previous
round: `d8492c957252-1791108400` (blocking, fixed in f- Pass 4). Changeset-context:
present; run-attribution: ok.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/changeset-reviews/testing-exec/d8492c957252-1791109871/best-practice.md`

Summary: the preflight's exit-2 refusal was untested and e- still said exit 2 passes;
the pre-292-target tamper route and install.bash's chmod-only branch were untested on
reasons that did not hold; the regression-proof attribution had no evidence. All four
applied (TC-20 exit 2, TC-26, TC-27, e- deviation noted, attribution re-run).

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Three passes; final 149 files, 3048 tests PASS; validate OK. One security fix ("do
not start Claude Code") was applied at g- and asserted by TC-26 without its own
five-reviewer round.

## Lessons Learned
The testing-exec security review is worth its cost: it found the blocking finding
after f- had passed five reviewers.
