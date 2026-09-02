# Own markdown fence and section scanning - Rollout
**Task**: 266 (feature)

## Task Reference
- **Task ID**: internal-266
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/266-own-markdown-fence-and-section-scanning
- **Template Version**: 2.1

## Goal

Land one fence walk and one section-scoping rule, and record what a deployer
must know before this reaches a repository that is not this one — because two
of the changes are **corpus-facing**: they change how already-written documents
parse, and how already-written documents are rewritten.

## Deployment Strategy

### Release Type
- **Strategy**: Direct merge. Single-maintainer project, no staged rollout, no
  canary population.
- **Rationale**: CwF eats its own dog food, so the primary deployment surface is
  this repository. Unlike most tasks, though, it is **not the only one** — see
  *The host-facing half* below.
- **Rollback plan**: `git revert` the squash commit on main. No data migration
  and no on-disk format change, with one qualification: any wf file this build
  has already rewritten is **left normalised** by a revert (see Rollback Plan).

### What actually ships

| area | what landed |
|---|---|
| `CWF::MarkdownParser` | `fence_map` / `fence_unclosed` — one correct CommonMark-shaped walk; `section_bounds` as the one section-scoping rule, with `has_section` and `find_field_line_lines` composed onto it |
| `CWF::TaskState` | Both writers (`status_set`, `_task_reference_set`) read through `_read_normalised_for_write` and write through `_write_normalised`; `_replace_keeping_terminator` is the one home for the terminator rule |
| line model | `docs/conventions/perl.md` gained the rule; `PerlConventions` gained the `line_model` and `Pod::Checker` rows |
| base-path ladder | `base_path_checked` hosted in `CWF::Versioning`, one resolved config path, each caller supplying its own consequence clause |
| `.gitattributes` | `<base-path>/** text eol=lf` as a `cwf-apply-artefacts` `line-additive` inventory row |
| corpus | 12 historical task documents repaired; `t/markdown-fences.t` added as the standing detector |

Two exec passes. Pass 1 (`c372c87f`, `788bf3e6`, `8531b96a`, `393b17a6`) built
it; Pass 2 (`94afec1c`) fixed what the manually-run deferred-code review found.

## The host-facing half

Most CwF tasks deploy only to this repository. **This one does not.** Three of
its changes act on documents a host already has on disk, and each will look like
a regression to someone who was not told.

### 1. The fence fix can make a host's existing documents fail to parse

The convergence made `CWF::MarkdownParser` agree with CommonMark, and with
`cwf-markdown-reader`, on a case the old naive toggle got right only by
accident: an outer fence quoting a document that itself contains a fenced block.
Under CommonMark the inner closer closes the **outer** fence, so the rest of the
file reads as fenced and the `**Status**` line becomes unreachable.

**The rule is right and the documents are wrong** — but the documents are what a
host has. On this repository the count was **12**, across tasks 4–142. Left
alone they would have dropped into `StatusAggregator`'s warning-suppressed 0%
rather than erroring.

**Pre-migration check, and it is already wired**: run `.cwf/scripts/cwf-manage
validate` after upgrading. The malformed documents surface as `WORKFLOW`
violations naming the file. This repository is now clean; an installing project
may not be. The repair is mechanical — lengthen the outer delimiters — but
**one of this repository's twelve needed a human**, because two bare delimiters
were both openers and the pairing heuristic chose wrong. Read the diff; do not
trust the tool's byte-equality assertion, which is structurally blind to exactly
that error (collapsing the delimiter runs erases the thing that changed).

**A gap a host inherits**: `t/markdown-fences.t` is the standing corpus-wide
detector, and it lives in **this repository's** `t/`, which is not installed. A
host gets `validate` as its detector and nothing that runs on every commit.

### 2. Any wf file CwF writes is normalised in full, not in one line

`status_set` and `_task_reference_set` now read, normalise (`s/\x0D\x0A?/\n/g` —
CRLF and lone CR in one substitution), and rewrite the **whole document**. Two
consequences a deployer should hear before a diff surprises them:

- A host with CRLF or lone-CR wf files will see the **first** `/cwf-set-status`
  or reviewer-roster write produce a whole-file diff, not a one-line diff. This
  is the intended behaviour and the reason FR4a exists; it is also why both
  writers were moved onto the `atomic_write_text` contract in the same task —
  the blast radius went from one line to the document.
- Lone-CR normalisation **renumbers** `SectionRefs`' `line N` reports on host
  files. The comparison run carries a reported-line-number axis for exactly this.

Normalisation does **not** add a missing final terminator. That was decided, not
overlooked.

### 3. `cwf-apply-artefacts` now writes a `.gitattributes` row

`<base-path>/** text eol=lf`, appended. `.gitattributes` was added to both
mirrored destination allowlists, and a rejected base path **drops the row**
rather than failing the apply.

**Not** inserted, and never touched if present: a repo-root `* text=auto eol=lf`.
The never-touch half is satisfied **by construction** — `apply_line_additive`
only appends and has no removal path — not by a guard, which is a distinction
that matters because the two fail differently.

## Pre-Deployment Checklist

- [x] `prove -r t/` — 101 files, 1782 tests, **PASS** (re-run in this phase)
- [x] `.cwf/scripts/cwf-manage validate` — **OK** (five advisory off-set lines,
      pre-existing, `reported, not a violation`)
- [x] Hash-recorded files edited in both passes; every digest refreshed in the
      same commit
- [x] Recorded permissions unchanged — no mode was raised. One drift introduced
      mid-phase by a `git stash` recovery was clamped on sight with
      `cwf-manage fix-security`
- [x] 12 repaired documents committed with the change that made them fail
- [x] Deferred code review **discharged manually** — nine reviewers, 71 findings,
      11 confirmed, 10 fixed, 1 refuted by measurement, 1 deferred by owner
      decision
- [x] Measurement correction recorded rather than quietly applied (see below)
- [ ] Merge to main — **maintainer action, not executed here**

## Rollout Actions

### The one measurement this task got wrong, and where it is still wrong

Pass 1 recorded a library-level elapsed figure of **1.519 s → 2.276 s**. It does
not reproduce, and it **reverses**: two consecutive Pass 2 runs agree within 8 ms
on before 2.220 / 2.222 and after 1.562 / 1.554. A single unreplicated
wall-clock sample had been committed as a directional finding.

The correction lives in `evidence/nfr1.md`, `evidence/README.md` and `f-`'s
Pass 2 section, recorded as a replication rather than as a quiet edit, because
the lesson is the n=1.

**`g-testing-exec.md`'s Non-Functional Tests section still quotes the superseded
1.519 → 2.276 pair.** Named here rather than corrected, because correcting it
means re-running `g-` and its review MAP for one stale figure. A reader of `g-`
alone will take the wrong number; a reader who reaches `h-` or the evidence will
not. **Flagged for the maintainer as a decision** — the cheap fix is a `g-`
re-run whose only content is this line.

NFR1's headline **+30%** (`cwf-manage validate`, 0.798 s → 1.036 s) **does**
replicate — Pass 2 median 1.050 s. The two figures are consistent once you note
they load different callers: the convergence made the many-fields-per-file path
faster and `has_section` slower. NFR1 is advisory and R4 ranks last; the option
left on the table (streaming `has_section`) is written down with its cost.

## Rollback Plan

### Triggers
- A host's task statuses read `Unknown` or 0% after upgrade and `validate` does
  **not** name the file — meaning the mis-pairing left an even delimiter count
  and is invisible to every parser, the case `t/markdown-fences.t` states in its
  own header that it cannot see
- A wf file is rewritten with content loss rather than terminator normalisation
- `cwf-apply-artefacts` writes a `.gitattributes` row into a destination outside
  the allowlist

### Procedure
1. `git revert` the squash commit on main — the whole task is one commit there.
2. **Normalisation is not undone by the revert.** Any wf file already rewritten
   stays LF. This is harmless (the pre-change code reads LF fine) but it means
   the revert is not byte-symmetric, and a reviewer expecting a clean round trip
   should be told so.
3. The 12 document repairs should **not** be reverted with the rest. They are
   corrections to malformed documents that were latently wrong before this task;
   only the parser's willingness to notice is new.
4. The per-phase checkpoints branch retains full reasoning if the revert needs to
   be partial rather than wholesale.

## Open on Merge

Recorded here so that merging does not read as closing them. **None is a
demonstrated live exploit; none is blocking.**

### Needing the maintainer's decision

1. **`atomic_write_text` hands out `0644` regardless of umask** — a new inode via
   temp+rename, then an explicit `chmod`, so umask never applies and an existing
   mode is replaced rather than preserved. Deferred by owner decision into the
   Very High BACKLOG entry *"Close the permission-model contradiction once and
   for all"*, as a new write-path section, scope item 4 and a completion
   criterion. **That entry carries a correction**: the deferral rationale
   originally written there — that no call site could be fixed before the helper
   gained mode vocabulary — was **false**, and a reviewer verified both halves
   are individually expressible today. The deferral is worth re-confirming on a
   rationale that holds.
2. **This task adds a *new* `0644` destination.** `cwf-apply-artefacts:438`
   creates `.gitattributes` under the same default. Either pass an explicit
   `mode` now, narrowing the entry to the four pre-existing callers, or accept
   the new destination into the deferral deliberately. Stated in the BACKLOG
   entry rather than absorbed.
3. **The `g-` stale figure** above.

### Carried forward as work

4. **The four `ContextInheritance` sites did not converge.** Split to a follow-up
   per `c-`, on three prior reviews' recommendation. They remain the last fence
   scans outside the one walk.
5. **The artefact destination allowlist is a prefix match, not anchored.**
   BACKLOG'd with the three strings that currently pass it.

### Structural, and larger than this task

6. **The review anchor still does not advance on a deferred code review**, and
   this task is the second consecutive one to hit it — the code half was deferred
   at both `f-` and `g-`, and the window grew each time. Already filed **High**
   in task 265. The coverage gap is closed for this task by the manual round; the
   mechanism is not.
7. **I deviated from the skill's over-cap branch in Pass 2, deliberately.** At
   1647 production lines the helper would have deferred code a *third* time,
   purely because the anchor had not moved. The MAP was given the 607-line Pass 2
   delta instead — the only genuinely unreviewed part — rather than re-deferring
   code nine reviewers had just covered. Recorded in `f-`; the maintainer's to
   endorse or reject.

## Success Criteria
- [x] Deployment surface identified, and the host-facing half named rather than
      assumed absent
- [x] Pre-migration check identified and confirmed already wired (`validate`)
- [x] Rollback plan documented, including the two places it is **not** symmetric
- [x] Every open item recorded, with the owner decisions separated from the work
- [ ] Merge — maintainer action

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance 266
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Suite re-run green (101 files / 1782 tests); `validate` OK. No code changed in
this phase — the rollout work was identifying that this task has a host-facing
deployment surface at all, which the template's prompts do not ask about and
which every previous CwF rollout could honestly answer "none".

Ready for merge after maintenance and retrospective. **The merge is the
maintainer's to run** — this phase does not execute it and does not tag.

## Lessons Learned

- **"The only deployment surface is this repository" stopped being true, and
  nothing in the workflow would have said so.** Every prior CwF rollout could
  write that line honestly. This task changes how *existing documents parse* and
  how *existing documents are rewritten*, so a host upgrading gets both effects
  on data it already has. The signal was in `f-`'s blockers — twelve documents
  broke *here* — and the inference "then they will break there too" was
  available from the first day of the exec phase and made in the last.
- **A repair tool's assertion can be blind to the error it is most likely to
  make.** Byte-equality after stripping delimiter runs proves no prose moved and
  is structurally incapable of proving the pairing was right, which is the only
  thing that was in doubt. Eleven of twelve were right; the twelfth was caught by
  reading, not by the check.
- **A revert that is not byte-symmetric should say so in the rollback plan, not
  be discovered during one.** Normalisation persists through a revert. It is
  harmless, and someone reverting under pressure should not have to work that out
  on the spot.
