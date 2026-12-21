# add refs and identity options to history scrub - Plan
**Task**: 331 (feature)

## Task Reference
- **Tracker ID**: internal-331
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/331-add-refs-and-identity-options-to-history-scrub
- **Baseline Commit**: 499fd6d82f9f10ecc35c091e5472688497e59604
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
add refs and identity options to history scrub

**Why (intent):** a repository may need to scrub only some of its refs, and may hold private text in author, committer or tagger lines. Today `cwf-history-scrub rewrite` copies every ref and keeps those lines byte for byte. Setting `GIT_CONFIG_GLOBAL` cannot hide refs from it, because the git wrapper drops that variable (`CWF::IO`, the environment scrub). A downstream project cannot do its real run until this ships.

**Explicit request:** the owner's spec, a file in the downstream project's scratch directory (outside this repository; restated here so the spec need not be fetched):
1. "`--refs-from=FILE`": limits the run to the refs named in FILE, one full ref name per line. The other refs, and the objects only they reach, are gone before the acceptance check and the pre-scan. Stop if FILE is empty or unreadable, if a line is not a full ref name, if a named ref does not exist, or if the branch `HEAD` points to is not named. `verify` is unchanged.
2. "`--identities`": replaces listed terms in author, committer and tagger lines, with the same redaction as text, but object ids in them are not remapped. Time and zone kept byte for byte. The result is computed once per distinct value. Stop if a result is not a well-formed identity. Each changed object is reported as `identity`. With the option, `verify` also scans every distinct identity value and fails on a finding, and the report records that the option was used, so a later `verify` alone does the same.
3. Both: without the options the output is identical to today's; ORIGIN is never changed; no option takes private text as its value; the replacement is the term's label.
4. Tests in `t/history-scrub.t`, the seven the spec lists (see Success Criteria).

**Useful?** Yes. The alternative is a hand-run `git filter-repo` or a pre-pruned copy of ORIGIN. Both bypass the checks the scrub runs (the acceptance ledger, the bindings, the id remap, `verify`), and a pre-pruned copy is a second history to keep straight. The cost is two options on an owner-only tool (~1,180 lines) and their tests.
- "`--refs-from=FILE`": the alternative is deleting refs in a scratch clone and scrubbing that. It works, but `rewrite` then reads a clone the owner prepared by hand, with nothing checking what the prune left.
- "`--identities`": no alternative inside CwF. Without it a scrubbed history still carries the private text in every commit's author line, and `verify` passes, because the history scan does not read identity lines (`cwf-privgrep` `scan_history` reads `%B` message bodies, blobs and ref objects only).
**Existing code touched:** `.cwf/scripts/command-helpers/cwf-history-scrub` (option parsing, `rewrite_clone`, `rewrite_commit`, `rewrite_tag`, `write_report`, `verify`, the usage text and header); `t/history-scrub.t`; `.cwf/security/script-hashes.json` (the helper's hash); `.cwf/docs/skills/security-review.md` if it describes the tool's options; `CHANGELOG.md`.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [x] The owner can scrub a chosen subset of a repository's refs. The rest, and every object only they reach, are absent from DEST, and no finding held only by them is reported or stops the run.
- [x] A selection that is empty, unreadable, malformed, names a missing ref, or leaves out the branch `HEAD` points to stops the run before anything is rewritten.
- [x] A listed term in an author, committer or tagger line is replaced by its label, with time and zone unchanged and the identity well formed. A label that would make it malformed stops the run. A document quoting a commit changed only by its identity names the new commit.
- [x] After an identity scrub, `verify` fails on a term left in an identity line, whether it runs as part of `rewrite` or on its own later.
- [x] Without either option, the same ORIGIN gives the same object ids as before this change.
- [x] The spec's seven tests are in `t/history-scrub.t` and the full suite passes.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.4 h · b Requirements: 0.7 h · c Design: 0.7 h · d Implementation plan: 0.6 h
- e Testing plan: 0.4 h · f Implementation: 2.0 h · g Testing: 1.0 h · h Rollout: 0.1 h
- i Maintenance: 0.1 h · j Retrospective: 0.4 h · **Total**: 6.4 h
**Complexity**: Medium (two independent changes in one owner tool. Each touches a privacy guarantee: what leaves the repository, and what `verify` vouches for)
**Dependencies**: `CWF::Privacy::fix_clear` and the scanner's term list; git ≥ the version the tool already needs.

## Major Milestones
1. **Ref selection**: a run limited to the named refs, with every stop tested.
2. **Identity scrub**: identity lines redacted in commits and tags, and `verify` checking them.
3. **Release**: suite green, hashes and docs current, ready for the downstream real run.

## Risk Assessment
### High Priority Risks
- **A selection prune that leaves old objects behind**: the acceptance check, the pre-scan and the object index read every object in the clone, so any object only an excluded ref reached would be scanned, remapped against or kept.
  - **Mitigation**: the prune must leave no unreachable object before those steps run. Test that a finding held only by an excluded ref is neither reported nor present in DEST. `verify`'s unreachable-object check stays as the backstop.
- **`verify` passing over an identity term**: the history scan does not read identity lines today, so an unscrubbed identity passes silently.
  - **Mitigation**: success criterion 4, tested both inside `rewrite` and as a later `verify` on its own.

### Medium Priority Risks
- **Changing today's output by accident**: commit bytes depend on every header kept as it is.
  - **Mitigation**: success criterion 5, tested by object id against the same ORIGIN.
- **A redacted identity that git rejects or misreads** (a label holding `<`, `>` or a line break).
  - **Mitigation**: check the form and stop on failure; `git fsck --full` in `verify` checks it too.
- **Scanner cost**: one scanner process per call.
  - **Mitigation**: one call per distinct identity value, as the spec asks.

## Dependencies
- A downstream project depends on this task. It needs a CwF release carrying these options, then an update in that repository. Tagging is the maintainer's.

## Constraints
- ORIGIN is never written; DEST must be fresh, as today.
- No option takes private text as its value (the term list stays in the scanner's configuration).
- Nothing printed or written by the tool holds a term.
- SHA-1 repositories only, as today.

## Open Decisions
- Does `--refs-from` take a file only, or also standard input (`-`)? The spec names FILE.
- When `HEAD` is detached, or names no branch, what does the `HEAD` check require?
- What counts as a "full ref name": `refs/…` only, or `HEAD` too? And are names checked with git's own ref-format rules?
- Should a plain `verify` (without `--identities` at rewrite) also scan identity lines and fail on a finding? That would widen the spec, which scans them only when the option was used. Put to the owner in b-.
- Is the identity check run before the rewrite (so an identity term stops the run as "no rule can fix" when the option is off), or only in `verify` afterwards?
- Is the identity's name redacted separately from its address, or the whole `name <address>` string at once?
- Are `--refs-from` and `--identities` owner-only like `--reseal-broken`, or open to the agent?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No: about 6 hours.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: two options in one tool.
- [ ] **Risk**: Are there high-risk components that need isolation? No: both are tested against one fixture history, and `verify` backs both.
- [x] **Independence**: Can parts be worked on separately? Yes: the two options touch different code.

One signal is triggered, under the two-signal bar. One task, with the two options as separate milestones.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All six success criteria are met; g- has the evidence. A label cannot make an identity malformed, because its angle brackets are removed, so the malformed stop is reached only by an identity with no address.

## Lessons Learned
Hours were overestimated about threefold.
