# Ship cwf-markdown-reader as a CwF helper script - Rollout
**Task**: 247 (feature)

## Task Reference
- **Task ID**: internal-247
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/247-ship-cwf-markdown-reader-as-a-cwf-helper-script
- **Template Version**: 2.2

## Goal
Define how the vendored helper, its reference doc and the new preamble validate rule
reach existing CwF installs, what has to be true before that happens, and how to undo
it.

## Deployment Strategy

### Release Type
- **Strategy**: Pull-based laydown. Not blue-green, rolling or canary — CwF has no
  server to deploy to. A release is a `v1.1.x` tag on `main`; an install acquires it
  when its owner runs `cwf-manage update` (or re-runs the quick installer). Nobody is
  upgraded without asking.
- **Rationale**: The strategy is a property of the distribution model, not a choice
  made here. The consequence that *is* a choice: because uptake is user-paced, there
  is no staged-percentage dial and no ability to halt a bad release mid-flight. Once
  a tag is public, the only lever is a follow-up tag. That pushes the risk budget
  entirely into the pre-merge gates below.
- **Canary in practice**: this repo. The helper has been the live `cwf-markdown-reader`
  since phase f, exercised by the exec-phase review paths that read reviewer reports
  through it. That is real usage, but by the code's author on one platform — it is
  evidence, not a substitute for the independent review AC7 still wants.

### What actually reaches an existing install

Traced through the code rather than assumed:

| Artefact | Mechanism | Manual step for the user? |
|---|---|---|
| `.cwf/scripts/command-helpers/cwf-markdown-reader` | Whole-`.cwf` subtree laydown (`CWF_PAIRS` in `scripts/install.bash:33-34` maps `.cwf:.cwf`) | None |
| `.cwf/docs/reference/cwf-markdown-reader.md` | Same laydown. A new *directory* needs no manifest entry — the prefix is read wholesale | None |
| `sha256` + `permissions` registry entries | Ship inside `.cwf/security/script-hashes.json`; `apply_exact_perms_or_die` (`cwf-manage:559`) enforces `0500` at update time | None |
| Derived `Bash(...:*)` allowlist entry | `cwf-manage update` calls `run_settings_merge` (`cwf-manage:555`), which re-derives the allowlist from the hash registry | **None** — this was the one I expected to need a manual step, and it does not |
| `use strict`/`use warnings` preamble rule | Ships in `.cwf/lib/CWF/Validate/PerlConventions.pm`; active on the next `cwf-manage validate` | None |

**The one exception**: the manual-copy install path (`INSTALL.md` §"Copy the CWF files
directly") lays down files without running `cwf-claude-settings-merge`. Those installs
get the helper but not its allowlist entry, so an agent invoking it hits a permission
prompt instead of a clean run. That is pre-existing behaviour for every helper CwF has
ever added, not a regression introduced here — recorded so the next person who reads a
prompt-on-first-use report does not go looking for a bug in this task.

### Pre-Deployment Checklist

- [x] All tests passing — `prove -r t/`: 87 files, 1389 tests, green
- [x] Integrity gate — `.cwf/scripts/cwf-manage validate`: OK
- [x] Documentation updated — reference doc, glossary, `COMMANDS.md` reachability,
      `design-alignment.md` §1, six caller-doc retargets
- [x] `CHANGELOG.md` updated (commits `6423db6`, `4e6efe4`)
- [x] Security scan — **two passes, both recorded**: the static Step 4 audit
      (no findings) and the manual line-by-line pass (two defects, both fixed:
      invalid JSON escaping, lenient `@ARGV` decode)
- [ ] **Code review completed and approved — NOT MET.** See AC7 below.
- [ ] **TC-39 — NOT MET.** Requires a fresh session; agent definitions and skills are
      session-cached, so it cannot be executed by the session that authored them.
- [ ] **TC-34 write path — PARTIAL.** `cwf-claude-settings-merge` was verified with
      `--dry-run` only; the real write could not be exercised because
      `.claude/settings.json` is a sandbox bind mount in this environment.

Three unmet boxes, all deliberately left unticked. The checklist is only worth having
if it is allowed to say no.

## Rollout Plan

There are no user cohorts to phase, so the phases below are gates on *this* repo's
path to a tag, which is the only sequencing that exists.

### Phase 1: Merge to main
- **Scope**: `main` only; no tag, so no install can acquire it yet
- **Blocking on**: the AC7 decision (below) — this is the last point at which the code
  half can be split out for an independent review at reasonable cost
- **Human-only**: the merge command is proposed by the retrospective, never executed
  by a model

### Phase 2: Tag `v1.1.247`
- **Scope**: makes the release acquirable by `cwf-manage update`
- **Human-only**: tagging, pushing tags and creating releases
- **Carries**: bump `implementation-guide/cwf-project.json` `versioning.last_released`
  to `v1.1.247` — part of the release commit, matching `dc16f55`'s shape

### Phase 3: Uptake
- **Scope**: user-paced; no action available or wanted from this end
- **Watch**: first-run reports of the manual-copy allowlist gap above

## Monitoring

Honest scope: CwF ships no telemetry and this task adds none. "Monitoring" means the
signals that would surface a defect through ordinary use.

### Key signals
- **`cwf-manage validate` failures on user installs** — the highest-value signal,
  because it covers all three shipped artefacts at once. A `sha256` mismatch means the
  laydown or the registry is wrong; a permission violation means `0500` did not take.
- **The new preamble rule firing unexpectedly** — it scans `.cwf/scripts` and
  `.cwf/lib/CWF` only (`PerlConventions.pm:52`), which are CwF-owned and identical
  across installs. The one way a user sees a new violation is a *user-authored* script
  placed under `.cwf/scripts`. Narrow, but non-empty, and it fires at `validate` time
  on a file the user did not change in this release — which will not look like our
  doing unless it is written down here.
- **Exit-1 reports that should have been exit 2** — the failure-disguised-as-absence
  class this whole task is built against. Any report of "it found nothing" where the
  input was malformed deserves treating as a defect, not a usage error.

### Alerting
None automated, and none proposed. Adding an alerting channel for a documentation-and-
helper release would be new unmaintained machinery for a signal that arrives through
issues anyway.

## Rollback Plan

### Triggers
- `cwf-manage validate` fails on a clean install of the tagged release
- The helper mis-parses a real reviewer report, degrading the exec review paths that
  now route through it
- The preamble rule flags files it should not
- Any exit-1-where-exit-2-was-correct report

### Procedure
1. **Assess blast radius per artefact** — the three ship together but fail
   independently. The helper is additive: nothing that worked before calls it, so a
   broken helper degrades the report-reading path back to `Read`/`Grep`, which the
   skills already document as a valid fallback. The reference doc cannot fail. The
   preamble rule is the only change that can turn a previously-green `validate` red.
2. **Prefer a narrow follow-up tag to a full revert.** Reverting the merge would also
   withdraw the six caller-doc retargets and the glossary work, which are not implicated
   by any of the triggers above. Revert the specific artefact.
3. **Rollback of last resort**: `git revert` the release commit, tag `v1.1.248`. Users
   on `v1.1.247` are not auto-updated, so a revert only protects installs that have not
   yet updated — another consequence of pull-based delivery, and the reason the
   pre-merge gates carry the weight.

### Not a rollback trigger
A permission prompt on first use in a manual-copy install. That is the documented gap
above, fixed by running `cwf-claude-settings-merge`, not by withdrawing a release.

## Open Decision Carried Into Merge

**AC7 — the deferred code review.** The changeset breached the review size cap at
*both* exec phases, so the vendored ~600-line script reached no independent reviewer;
only its audit record did. The manual pass closed part of that gap and found two real
defects, but it was performed by the author of the code and therefore lacks exactly
the independence the changeset reviewer would have brought. Stronger than nothing;
weaker than what was skipped.

Two options, owner's call:
- **Split** the code out into a dedicated smaller changeset for one independent pass
  before merge. Costs a cycle; discharges AC7 properly.
- **Accept** and record that this vendoring event shipped without independent review.
  Cheaper; leaves AC7 permanently deferred in the record rather than met.

The contract's own remedy for an over-cap breach is a smaller changeset, not a raised
cap — which is an argument for the first option, but the cost is real and the decision
is not a model's to take.

Also carried, smaller: whether to remove `--title-pcre` (the file's only `eval`; the
fork-not-mirror position retires the compatibility argument for keeping it), and
whether to add a pointer comment to `CWF::MarkdownParser.pm` (it would break the
"no diff in MarkdownParser" validation criterion).

## Success Criteria
- [x] Delivery mechanism traced to code, not assumed
- [x] Manual-copy allowlist gap identified and scoped as pre-existing
- [x] Rollback plan is per-artefact rather than all-or-nothing
- [x] Unmet pre-deployment gates left unmet and named
- [ ] AC7 decided by the owner
- [ ] Tagged and acquirable (human-only, after merge)

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None for this phase. AC7 blocks the *merge*, not the rollout record.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

No deployment has occurred and none can occur from here — Phases 2 and 3 are gated on
human-only actions. What this phase produced is the traced delivery path and the three
unmet gates, which is the whole of what was available to produce before a tag exists.

The one finding worth carrying: I expected the derived allowlist entry to need a manual
step for existing installs and wrote the checklist assuming so. Reading `cwf-manage:555`
showed `update` already re-runs the settings merge, so it does not. The residual gap is
narrower and lives somewhere else entirely — the manual-copy install path — and I would
not have found it by reasoning about the mechanism I assumed was there.

## Lessons Learned

- **"What reaches an existing install?" is a code question, not a design question.**
  The design plan said the helper ships with the subtree; it did not say whether the
  *derived* settings entry does. Those are different artefacts with different delivery
  paths and only one of them is in the subtree.
- **A rollback plan for a multi-artefact release should be per-artefact.** Writing
  "revert the merge" would have been faster and would have thrown away unrelated
  correct work on any trigger. The three artefacts here fail independently and only
  one of them can turn a green `validate` red.
- **A pre-deployment checklist that cannot say no is decoration.** Three boxes are
  unticked here, one of them (AC7) load-bearing enough to gate the merge.
