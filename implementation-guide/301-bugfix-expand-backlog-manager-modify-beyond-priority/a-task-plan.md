# Expand backlog-manager modify beyond --priority - Plan
**Task**: 301 (bugfix)

## Task Reference
- **Tracker ID**: internal-301
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/301-expand-backlog-manager-modify-beyond-priority
- **Baseline Commit**: e5beb163310c3faa1c265ddac6d9d41dac413292
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make every routine edit to `BACKLOG.md` and `CHANGELOG.md` possible through
`backlog-manager`, so no skill or user has to hand-edit either file.

**Why (intent):** The `cwf-backlog-manager` reference forbids direct Edit/Write on
`BACKLOG.md` / `CHANGELOG.md` (the helper enforces the heading-tree contract; direct
edits skip it), yet the helper cannot do the edits that are actually needed. Two
places tell the agent to hand-edit anyway: `modify`'s own usage ("other fields can be
edited manually") and retrospective Step 8.1 (`retrospective-extras.md:129`, "the one
hand Edit here"). Tasks 248, 258, 259, 273 and 300 each routed around the gap: by
hand-editing, by `delete` + `add`, or by putting findings outside the backlog.
Separately, the title-derived slug is not a stable identifier. It is already ambiguous
between entries, a rename breaks it, and `retire` drops it altogether, so a reference
in a committed wf file dangles once the entry ships.

**Explicit request:**
1. Deliver the BACKLOG entry "Expand backlog-manager modify beyond --priority" in full
   (owner: "create a task to fix this"):
   - `--append-body` / `--body` / `--body-file`
   - `--task-type`, `--status`, `--identified-in` and `--title`
   - the stable-UID design (minting, collision policy, carrying the UID into CHANGELOG
     on retire)
2. (Owner decision, this session: "fold it into 301") A `backlog-manager` path that
   writes a task's CHANGELOG entry, so retrospective Step 8.1 stops hand-editing
   `CHANGELOG.md`.
3. (Owner decision, this session: "Fold in, retire both") Also deliver and retire the
   overlapping entry "Extend backlog-manager modify to amend entry bodies, not just
   priority".

The owner chose a single task over subtasks (see Decomposition Check).

## Success Criteria
- [ ] Every field of a live BACKLOG entry (title, task type, priority, status,
      identified-in, body: append and replace) can be changed through the helper.
      The result passes `validate`, and the entry keeps its position in the file.
- [ ] Replacing a whole body takes an explicit confirmation. Appending does not.
- [ ] Every BACKLOG and CHANGELOG entry carries a stable identifier. It is minted
      once and never changes when the title changes. It survives retirement into
      CHANGELOG, so a reference written while the entry was live still resolves
      after it ships.
- [ ] A duplicate title on a new entry is refused unless explicitly allowed.
      Historical duplicates get deterministic, reproducible identifiers. A UID
      collision is never resolved by rehashing. A duplicate identifier is reported by
      `validate`.
- [ ] A task's CHANGELOG entry can be written through the helper.
      `retrospective-extras.md` Step 8 contains no hand-edit instruction, and
      `modify`'s usage no longer tells anyone to edit manually.
- [ ] Both source BACKLOG entries are retired under Task 301. `prove -rQ t/` passes.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1.5 h · c Design: 2 h · d Implementation plan: 1.5 h
- e Testing plan: 1 h · f Implementation: 6 h · g Testing: 2 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 1 h · **Total**: 15.5 h
**Complexity**: High
**Dependencies**: `.cwf/scripts/command-helpers/backlog-manager`, its parser/writer
library, `retrospective-extras.md`, `reference/cwf-backlog-manager.md`, existing
`backlog-manager` tests

## Major Milestones
1. **Metadata and body editing**: `modify` covers every field except title. The
   "edit manually" text is gone.
2. **Stable identifiers**: mint rule, collision policy, a reproducible backfill of
   both files, `validate` checks, the UID carried on retire. Rename via `--title`
   then becomes safe.
3. **CHANGELOG entry writer**: retrospective Step 8.1 uses the helper, and the
   reference-doc contradiction is gone.
4. **Close-out**: tests green, both source entries retired.

## Risk Assessment
### High Priority Risks
- **Backfill rewrites all of `BACKLOG.md` and `CHANGELOG.md`.** A bad backfill
  corrupts history across hundreds of entries.
  - **Mitigation**: deterministic and idempotent (re-running it is a no-op), run it
    on a copy first, keep the diff as evidence, and require `validate` to pass
    before and after.
- **A UID "repair" tool appearing by accident**: re-minting to silence the rename
  mismatch would destroy every reference.
  - **Mitigation**: restate the "report, never fix" prohibition as a requirement,
    and add a test asserting that no code path rewrites an existing UID.

### Medium Priority Risks
- **Scope size in one task** (owner chose not to decompose): large plan files and
  changesets, and more review rounds.
  - **Mitigation**: the order follows the milestones, each milestone leaves the
    suite green, and reviews are scoped per milestone where the anchors allow.
- **Ambiguous mint input**: trailing whitespace or case changes the digest, so a
  tidy-up reads as a rename.
  - **Mitigation**: settle the byte normalisation in design (open decision below)
    and pin it with a test.
- **Changelog writer duplicates or conflicts with `retire`'s
  `bootstrap_changelog_entry`.**
  - **Mitigation**: design must reconcile the two paths into one entry-creation
    route.

## Dependencies
- Both source BACKLOG entries, whose recorded measurements and owner-specified UID
  shape are inputs: base64url of the first 16 bytes of sha256(title) = 22 chars;
  minted once; refuse duplicates on `add`; ordinal suffix on backfill; never rehash;
  mint-time scan covers both files.
- Core Perl only (`Digest::SHA`, `MIME::Base64` confirmed core).

## Constraints
- Core Perl modules only; POSIX-portable (macOS system Perl).
- Free text (titles, bodies, notes) reaches the helper by file, never argv.
- A stored UID is never recomputed or rewritten after minting. A mismatch with the
  current title may be reported, never fixed.
- On a UID collision, never rehash or salt.
- `CHANGELOG.md` history must not need rewriting beyond adding identifiers.
- Not in scope: merging or consolidating entries, or `delete` behaviour (from the
  body-amend entry).

## Open Decisions
- Mint input bytes: normalise (trim + NFC) before hashing, or hash the exact
  recorded title and treat tidy-ups as renames?
- Body-edit surface: append, replace, targeted replacement, or a subset? How is
  replace confirmed?
- Where does the UID sit in a retired CHANGELOG block (which now carries no
  metadata), and in a `## Task N:` entry?
- Does `--id` resolve by UID, by slug, or both? What happens to existing slug
  references in committed wf files?
- CHANGELOG entry writer: a new subcommand or an extension of `retire`/bootstrap? Is
  it create-only, or can it also amend an existing task entry? How does it relate to
  the `## Task N:` bootstrap stub?
- Backfill delivery: a one-off migration in this task, or a `normalise` step that
  installed projects also run?
- Is a `--status` value enumerated and validated, or free text?
- The existing duplicate `## Task 243:` section in `CHANGELOG.md`: leave it (ordinal
  suffix) or report it as a defect?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No: ~15 active hours.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: field and body
      editing, stable identifiers, the CHANGELOG entry writer.
- [ ] **Risk**: Are there high-risk components that need isolation? The backfill,
      contained by the mitigations above.
- [x] **Independence**: Can parts be worked on separately? Yes: field editing and
      the CHANGELOG writer do not depend on UIDs.

Two signals were triggered and three subtasks were recommended. **The owner chose a
single task**, so the milestones above are the internal ordering instead.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered as planned; see `j-retrospective.md` for outcome and variance.

## Lessons Learned
*To be captured during implementation*
