# Arm agent-scope with a seeded permitted set - Testing Plan
**Task**: 256 (feature)

## Task Reference
- **Task ID**: internal-256
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/256-arm-agent-scope-with-a-seeded-permitted-set
- **Template Version**: 2.2
- **Review Anchor**: 27b93663a3473a90cccf47827596a5bacfa0be61

## Goal
Define what must be observed for the `agent-scope` bound to count as in force, and say
plainly what this phase cannot test.

**Prohibitions binding this phase, restated in full — a prohibition reduced to a citation
reads as permission:**
- **Never seed against the real `$HOME`.** Every test and the observe experiment run under
  a scratch `HOME`. Seeding is create-once and Step 3 makes that a filesystem property: one
  `activation: observe` write against the real host leaves the maintainer permanently
  unenforced with no supported route back.
- **Do not weaken the bound to make a test pass.** Not `activation`, not a bypass, not a
  widened permit. A red test here is a defect in the change, not in the bound.
- **A reasoned argument is not a transcript.** TC-L1–L5 are `NOT OBSERVED` until captured
  output exists. Task 253's TC-V1 is the precedent: its live half was recorded `BLOCKED`
  rather than argued, and that honesty is why this task exists.

## Test Strategy
### Test Levels
- **Unit** (`prove -r t/`): the shared predicate, the seeder's exit contract, the safety
  refusals, the verification, the drift counts, the hook's decode and diagnostic lines.
- **Integration**: `post_install` invoking the seeder — the `errexit` interaction, which no
  unit test of the helper can see.
- **System, scripted**: a clean-host arm under a `HOME`-redirected temporary directory,
  asserted through `--check`.
- **Acceptance, live**: a **fresh session** with a real bounded reviewer. This is the level
  Task 253 could not reach, and it is the one AC9 is about.

### Test Coverage Targets
- **Every exit status in the contract**: `0`, `3`, `4`, `1` — each with at least one case,
  and `4` with one case per refusal condition.
- **Every failure path out of the verification reaches the unlink**: 100%. This is the
  criterion with no partial credit, because the failure it guards is unrepairable.
- **Regression**: `t/tool-check-seed.t`, `t/tool-check.t`, `t/agent-scope-lint.t`,
  `t/pretooluse-bash-tool-check.t`, `t/pretooluse-payload-capture.t`,
  `t/tool-check-compose.t`, `t/tool-check-registration.t` all green.
- **Not a target**: a line-coverage percentage. The suite has no coverage tool and inventing
  a number here would be a figure nobody measures.

## Test Cases

### Functional — the shared predicate (Step 2)
- **TC-P1**: `owned_and_private` accepts what it should.
  - **Given**: a directory at 0700 and a regular file at 0600, both owned by the test user,
    modes set by explicit `chmod`.
  - **When**: the predicate is called with the matching `want_dir`.
  - **Then**: true for both.
- **TC-P2**: it rejects **any** group or other bit, not merely a writable one.
  - **Given**: the same paths at 0750, 0640, 0704, 0601.
  - **When**: called.
  - **Then**: false for every one. *This is the case the design's earlier draft would have
    let through, so it is asserted rather than assumed.*
- **TC-P3**: type and symlink.
  - **Given**: a file where a directory is wanted; a symlink to a valid owned target.
  - **When**: called.
  - **Then**: false for both — the symlink by construction, from the mode bits rather than
    a separate `-l`.
- **TC-P4**: the capture hook is unchanged by the hoist.
  - **Given**: `t/pretooluse-payload-capture.t` as it stands.
  - **When**: run after the local sub is deleted and the import added.
  - **Then**: green, unmodified.

### Functional — the exit contract (Steps 3, 4)
- **TC-E0**: clean host arms.
  - **Given**: a scratch `HOME` at 0700, no layer file.
  - **When**: `tool-check-seed seed-agent-scope`.
  - **Then**: exit `0`; the file exists at 0600; it carries `activation: enforce` and a
    non-empty `rules` array; the repo-side checked-in path is **untouched**.
- **TC-N1**: the arm-time notice says what changed (DD13).
  - **Given**: the clean-host arm of TC-E0.
  - **When**: stdout is read.
  - **Then**: it states that bounded subagents are now confined to an allowlist for `Bash`
    where they were not before; that nothing gained capability and the main agent is
    unaffected; the layer file's path; and **both** disarm scopes — the user-global layer
    and `{root}/.cwf/tool-check/agent-scope/settings.local.json`. *Assert both scopes are
    present: naming only the host-wide one is the failure that leaves a developer thinking
    it is all-or-nothing.*
- **TC-N2**: the notice is **not** repeated on an already-armed host.
  - **Given**: a scratch `HOME` already carrying a valid layer file.
  - **When**: the command runs again.
  - **Then**: DD13's notice does **not** appear. Nothing changed on this host, and the
    run's new information is the drift counts.
- **TC-N3**: no consent gate exists.
  - **Given**: the arming path with stdin closed or empty.
  - **When**: it runs.
  - **Then**: it completes without waiting for input. *Asserted because "no prompt" is a
    requirement (`b-` FR9), and a prompt added later would hang every non-interactive
    install rather than failing visibly.*
- **TC-E3**: armed host skips, benignly.
  - **Given**: a scratch `HOME` already carrying a valid layer file.
  - **When**: the same command.
  - **Then**: exit `3`; the already-exists notice appears on **stdout**, not stderr; the
    file is byte-identical afterwards.
- **TC-E4**: every refusal condition, one table-driven subtest.
  - **Given**, per row: `HOME` unset; `HOME` empty; `HOME` such that `abs_path` returns
    `undef`; `HOME` at 0755; `HOME` owned by another uid (skipped when the suite cannot
    arrange one — a skip, never a silent pass); `SUDO_USER` set with a valid `HOME`; a
    pre-existing `~/.cwf` at 0755; a pre-existing `~/.cwf/tool-check/agent-scope` at 0750;
    a pre-existing target file at 0644.
  - **When**: the command runs.
  - **Then**: exit `4` for every row, and **nothing is written** — asserted by the absence
    of the target file, not only by the status.
- **TC-E1a**: a written set that lints empty is removed.
  - **Given**: a `DEFAULT_RULES` stub whose every pattern fails the lint (injected in the
    test, not shipped).
  - **When**: the command runs.
  - **Then**: exit `1`; the dropped ids and lint tokens are reported; **the file is gone**.
- **TC-E1b**: a read-back that will not parse is removed.
  - **Given**: the file corrupted between write and read-back.
  - **When**: the command runs.
  - **Then**: exit `1`; **the file is gone**. *This is the path the fatal-`read_settings`
    version would have exited past.*
- **TC-E1c**: a throwing `load()` is removed.
  - **Given**: `load()` made to die.
  - **When**: the command runs.
  - **Then**: exit `1`; **the file is gone**.
- **TC-E2**: the pre-existing `exit 2` still means what it meant.
  - **Given**: a missing or unknown subcommand.
  - **When**: the command runs.
  - **Then**: exit `2`, usage on stderr, no write. *Named because the contract now claims to
    enumerate its statuses.*
- **TC-A2 (amended)**: a deleted permit stays deleted.
  - **Given**: an armed host from which the operator removed one permit.
  - **When**: re-seeded.
  - **Then**: exit **`3`** (was: any non-zero); the message matches on **stdout** (was:
    stderr); the permit is not resurrected.
- **TC-X1**: create-once is a filesystem property.
  - **Given**: a target path occupied by a file, and separately by a symlink.
  - **When**: the exclusive publish runs.
  - **Then**: `EEXIST` in both cases, nothing written through the link. **Asserted, not
    assumed — `link`'s behaviour here has not been exercised in this tree.**
- **TC-X2**: `cmd_seed` is unaffected.
  - **Given**: the `bash` plugin's seed path.
  - **When**: run.
  - **Then**: unchanged behaviour — `rename`, no `verify_owner`, existing assertions green.

### Functional — drift (Step 5)
- **TC-D0**: a matching set reports **zero** drift.
  - **Given**: a host seeded from the current `DEFAULT_RULES`, unmodified.
  - **When**: re-seeded (exit `3`).
  - **Then**: all four counts zero. *This is the case that catches comparing against
    `load()`'s wrapped pattern, which would report every id as differing.*
- **TC-D1**: a deleted permit reports one absent; an added one reports one local; a `regex`
  edit reports one regex-differing; a `guidance` edit reports one guidance-differing.
- **TC-D2**: no identifier leakage.
  - **Given**: an operator-added rule with a distinctive id and pattern text.
  - **When**: the drift report prints.
  - **Then**: neither the id nor the text appears anywhere in stdout or stderr.
- **TC-D3**: an unparseable armed file is not a fatal failure.
  - **Given**: a target file that is owned, 0600 and not valid JSON.
  - **When**: the command runs.
  - **Then**: exit `3` with "present, unparseable", **not** exit `1` — the operator is
    instructed to hand-edit this file, so a syntax slip must not abort their next upgrade.

### Functional — the hook (Step 6)
- **TC-H1**: non-ASCII round-trip.
  - **Given**: a seeded layer whose `guidance` carries U+2014 (as four shipped rules do).
  - **When**: `--check` prints it.
  - **Then**: the character is intact. *Currently reproducible as mojibake.*
- **TC-H2**: the disarm clause appears only where it should.
  - **Given**: a non-inert enforcing plugin; and separately an inert one and an `off` one.
  - **When**: `--check` runs.
  - **Then**: the clause appears in the first case only, on the existing layer line, naming
    `activation: "off"` as the durable disarm.
- **TC-H3**: an unsafe trusted layer is not compiled.
  - **Given**: a user-global layer file at 0644.
  - **When**: the hook reads layers.
  - **Then**: state `unreadable`; the rules do not reach `compile_perl`; `--check` says so.
- **TC-H4**: no deny reason gains anything.
  - **Given**: the four reason constants.
  - **When**: compared against the pre-change file.
  - **Then**: byte-identical. Asserted, because "we did not touch it" is exactly the claim
    that decays.

### Functional — the installer (Step 7)
- **TC-I3**: an install **completes** when the seeder exits `3`.
  - **Given**: `post_install` on a host already armed.
  - **When**: the install runs under `set -euo pipefail`.
  - **Then**: it reaches the version-file write. *The single most important case in this
    plan: the naive form aborts here, and on the upgrade path that abort lands before
    `apply_exact_perms_or_die`.*
- **TC-I4**: an install completes, loudly, when the seeder exits `4`.
  - **Then**: a warning naming the condition and `--check`; the install finishes; the
    warning is not double-prefixed with `[CWF]`.
- **TC-I1**: an install **stops** when the seeder exits `1`.
  - **Then**: `die` before the version-file write.
- **TC-I0**: the ordinary first install arms and completes.

### Functional — clean-host acceptance (AC1)
- **TC-S1**: the ordinary setup path arms a clean host.
  - **Given**: a `HOME`-redirected temporary directory, no hand-typed seed command.
  - **When**: the install path runs, then `pretooluse-bash-tool-check --check`.
  - **Then**: `agent-scope` reports a non-empty rule set, `inert: no`, activation `enforce`.

### Live acceptance — a fresh session (AC9, FR8)
**These cannot be run inside the session that does the arming**: activation is read once at
session start, so a plugin armed mid-session is believed-on and absent. Each is `NOT
OBSERVED` until `g-` carries captured output.

- **TC-L1**: a bounded reviewer's out-of-allowlist Bash call is **denied**, with the
  configured-restriction reason.
- **TC-L2**: an in-allowlist call (`cwf-markdown-reader section "…" FILE`, both quoting
  branches; `wc -l FILE`) **proceeds**.
- **TC-L3**: the reviewer **reports the refused check** rather than substituting a read it
  did not do.
- **TC-L4**: the **main agent's** Bash is unaffected in the same session — the narrow-scope
  guarantee the no-bypass posture rests on.
- **TC-L5**: the disarm path is **exercised**: set `activation: "off"`, start another
  session, and the previously denied call proceeds. *A degradation route verified by
  assertion only is the one thing standing between a bad permit and every reviewer on the
  host refusing checks.*

### Non-Functional
- **Performance (NFR1)**: the hook's hot path gains no work. `read_layer_file` swaps its
  `-e`/`-f`/`-l` stats for one `lstat` and adds `->utf8` to an existing decode; everything
  else is offline tooling or `--check`. Assert by inspection of the diff, not by timing —
  a microbenchmark here would be noise.
- **Security (NFR4)**: TC-E4, TC-X1, TC-H3, TC-H4, TC-D2. Between them: nothing unsafe is
  written, nothing unsafe is compiled, nothing operator-authored is echoed, and no deny
  reason grows.
- **Usability (NFR2)**: TC-N1/N2/N3 (the developer is told what changed, once, with both
  ways out and no prompt), TC-E3 (the skip reads as deliberate), TC-I4 (the warning is
  actionable and singly prefixed), TC-D3 (a hand-edit slip is not a fatal upgrade). This is
  the dimension the whole notice hangs on: the change is a narrowing, so the only way it
  goes wrong for a developer is that nobody told them, or told them something they could
  not act on.
- **Reliability (NFR5)**: TC-E1a/b/c (every failure path reaches the unlink), TC-I3
  (convergent re-run), and `t/agent-scope-lint.t`'s four existing lockout assertions
  (`:241`, `:440`, `:457`, `:619`) still green — regression, not new authorship.

## Test Environment
### Setup Requirements
- **A scratch `HOME` per test**, created explicitly at 0700 with `chmod` — never inherited
  from the ambient umask. `mkrepo` (`t/tool-check-seed.t:39`) currently relies on the
  umask, which yields 0700 under the maintainer's `umask 0077` and 0755 on a CI default;
  once the predicate applies to `HOME`, the latter fails every agent-scope subtest. Fixing
  the fixture and asserting the 0755 case (TC-E4) are the same change.
- No mock services, no network, no database. Core Perl only.
- The observe experiment (`f-` Step 8) runs under its own scratch `HOME`, isolated from
  both the real host and the unit suite.

### Automation
- `prove -r t/` is the gate. Bare — `PERL5OPT=-CDSLA` is already in the settings env.
- `cwf-manage validate` after the exec commit: permission violations are fix-on-sight,
  sha256 violations are surfaced and never smoothed.
- No CI integration to add; the suite is the project's existing one.

## What This Plan Cannot Test, Stated Rather Than Omitted
- **TC-L1–L5** need a fresh, owner-run session. They are `NOT OBSERVED` until `g-` says
  otherwise, and `g-` records them as such rather than as passes.
- **A foreign-uid `HOME` or component** cannot be arranged by an unprivileged suite. Those
  TC-E4 rows **skip** with a stated reason; a skip is not a pass and `g-` must not tally it
  as one.
- **Whether the notice actually lands.** TC-N1 asserts the notice *contains* the four
  things; no test can say whether a developer reading it understands that their reviewers
  changed and what to do. That is an owner judgement on the wording, listed in `c-`'s
  Validation for exactly that reason.
- **The release-note half of FR9** has no automated check at all, and it is the half that
  matters most: on the `cwf-manage update` path the installer is often run *by* an agent,
  so stdout may never reach a person. `h-` owns it and `j-` should confirm it shipped.
- **Behaviour across a fleet.** One host is one host. What several consuming projects do
  once the bound is the default is a rollout observation, not a test — `h-` owns it.
  Note this is an observation, not a hazard: arming only narrows, so the fleet question is
  "did any project need a permit we did not ship", which is Risk 1's evidence problem
  arriving at scale.
- **`agent_type` disappearing from a future harness build** — the inherited fail-open
  limitation. Not fixable and not testable; stated so it is not rediscovered as a gap.

## Validation Criteria
- [ ] `prove -r t/` green, including every TC above that is not marked live or skipped
- [ ] Every exit status in the contract has at least one passing case
- [ ] Every verification failure path is asserted to leave **no file behind**
- [ ] TC-I3 passes: an already-armed host's upgrade completes
- [ ] TC-D0 passes: a matching set reports zero drift
- [ ] TC-S1 passes: a clean host reports non-inert and enforcing through `--check`
- [ ] TC-N1–N3 pass: the notice says what changed and names both disarm scopes, is not
      repeated on an already-armed host, and no consent gate was introduced
- [ ] TC-L1–L5 carry captured fresh-session output in `g-`, or are recorded `NOT OBSERVED`
      with the reason — never argued into a pass
- [ ] Skipped rows are named as skips in `g-`, not counted as passes
- [ ] `cwf-manage validate` clean

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
