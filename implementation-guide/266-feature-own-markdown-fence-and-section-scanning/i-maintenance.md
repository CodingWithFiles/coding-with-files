# Own markdown fence and section scanning - Maintenance
**Task**: 266 (feature)

## Task Reference
- **Task ID**: internal-266
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/266-own-markdown-fence-and-section-scanning
- **Template Version**: 2.1

## Goal

Define what has to stay true for `fence_map` to remain the one fence walk and
`section_bounds` the one section-scoping rule — and give the runbook for the
failure modes this task actually produced, on both sides of the boundary: the
code that reads documents, and the documents themselves.

## What Is Mechanically Enforced

Three checks. All three run on `.cwf/scripts/cwf-manage validate` or `prove -r t/`,
so a violation is caught at the point of the edit rather than at review.

| check | where | fires on | why |
|---|---|---|---|
| `line_model` | `PerlConventions` | a `split` on file content that is not `split /^/` | A split that discards terminators forces the writer to re-invent them on reassembly, and re-invention is where a document's line model gets replaced by the author's assumption. |
| `pod_wellformed` | `PerlConventions` | `Pod::Checker->num_errors > 0` | The module's own POD is now the contract home for `fence_unclosed` (FR9), so malformed POD is a broken contract, not a cosmetic defect. `num_errors` returns **-1** for a file with no POD — that is not a failure, and most files here have none. |
| corpus fences | `t/markdown-fences.t` | any tracked `.md` that ends inside a fence | The document-side half. The code got a `PerlConventions` row in the same changeset; the document defect had a repair and nothing standing behind it. |

### `%LINE_MODEL_EXEMPT` is a decision list, not a formality

Four entries, each with its stated reason in the module header. The
discriminator is **"does this split classify and discard, or does it own a
document's line model?"** — command output and token scans owe nothing to the
file's terminators; a document's own text does.

The entry worth knowing about is `plan-mechanical-check`. It is exempt for a
*different reason* from the two above it: it splits a **plan document's** text,
not git output. That distinction was recorded wrongly at first — the comment said
"git command output" — and Pass 2's review caught it. **Adding an entry means
writing the reason in the same commit**, and a reviewer re-checks the entry
against its stated reason, not against the list's length.

## What Is Not Enforced, and Must Be Watched

Four routes, and these are the real maintenance burden.

### 1. An assertion bound to an artefact, with nothing asserting the artefact was produced

**Seven instances in this one task.** It is the single most recurring defect
shape the task produced, it is not regex-detectable, and it is not closed.

The shape: a check binds to something a process *emits* — a POD string, a file's
absence, a wall-clock number, a row count, a delta — and passes when that thing
is absent for the wrong reason. A `qr/A/ && qr/B/` asserts only `B`. A corpus
comparison of `0 == 0` reports no delta. A timed child that failed to exec times
as a very fast run. Each targeted a real property; each **failed open**.

The sharpest instance is the seventh, because it was written *while fixing the
sixth*: the new `DIED` / `|skipped` sentinels were recorded correctly and
asserted on by nothing, so an environmental failure produced the same sentinel in
both passes, no delta, exit 0 — with one axis and three fixture families never
having run.

**The rule for a new check**: assert the artefact was produced *and* assert its
content. If you cannot state what would make the check fail, it does not have a
failure mode. And **verify the guard bites** by breaking the thing it guards —
every guard added in Pass 2 was verified that way (TC-48 and TC-49 observed red,
the corpus floor set to 99999, a validator made to die).

### 2. A new fence scan written by hand

Twelve scans converged onto `fence_map`. Nothing stops the thirteenth being
hand-rolled — a `$in_fence` toggle is not distinctive enough to make a
`PerlConventions` row without a false-positive rate that would get the row
exempted into uselessness.

**Four known sites remain outside**, split to a follow-up on three reviews'
recommendation: `CWF::ContextInheritance::Core::extract_headers`,
`::calculate_boundaries`, and the `context-inheritance-v2.0` / `-v2.1` script
copies. Note what they are: they have **no** fence rule rather than a wrong one,
and the two script copies are a duplication defect in their own right. They read
headings without skipping fenced blocks at all, so a `##` inside a fence is a
heading to them.

**The rule for a new scan**: call `fence_map` once over the lines you already
have and index it. Do not re-open the file, and do not re-derive the rule — the
naive toggle is wrong on indented closers and on longer-closer pairing, which is
precisely the pair of properties that made this task necessary.

### 3. `atomic_write_text` hands out `0644` regardless of umask

Not this task's defect, but this task **added a fifth caller** to it
(`cwf-apply-artefacts:438`, the `.gitattributes` destination). The helper writes
a new inode via temp+rename and then `chmod`s it, so umask never applies and an
existing mode is replaced rather than preserved.

Every new caller widens the surface. Tracked in the Very High BACKLOG entry
*"Close the permission-model contradiction once and for all"*, scope item 4.
**That entry carries an explicit correction**: the deferral rationale first
written into it was false — both halves are individually expressible today —
so do not read the deferral as "blocked on helper vocabulary".

### 4. The corpus detector cannot see an even-count mis-pairing

`t/markdown-fences.t` states this in its own header. It detects a document that
**ends** inside a fence, which catches a mis-pairing only when the malformation
leaves an odd delimiter count. An even-count mis-pairing reads as well-formed to
every parser, including this one — the twelfth of the twelve repaired documents
was exactly that case, and it was caught by a human reading the diff.

## Runbook

### Symptom: a task's status reads `Unknown`, or a task reports 0% after an upgrade
- **Diagnosis**: the task document's `**Status**` line is unreachable because an
  outer fence quotes a document that itself contains a fenced block. Under
  CommonMark the inner closer closes the **outer** fence.
- **Check**: `.cwf/scripts/cwf-manage validate` names the file as a `WORKFLOW`
  violation. Twelve such documents existed here, from tasks 4–142.
- **Resolution**: lengthen the outer delimiters. Mechanical, because intent is
  recoverable from the info string — a delimiter carrying one is always an
  opener, a bare one closes the innermost open block. **Read the resulting
  diff.** Where a quoted document contains its *own* fenced block, two bare
  delimiters are both openers and the heuristic pairs the wrong two. A
  byte-equality assertion over delimiter-stripped text is structurally blind to
  it: collapsing the runs erases the thing that changed.
- **Then**: ask `fence_map` for its verdict on the *result* before writing. That
  is the check that would have caught the twelfth.

### Symptom: a first `/cwf-set-status` produces a whole-file diff
Not a fault. `status_set` and `_task_reference_set` now read, normalise
(`s/\x0D\x0A?/\n/g`, CRLF and lone CR in one substitution) and rewrite the whole
document. On a CRLF or lone-CR file the first write is a whole-file
normalisation. It happens once per file.

Normalisation does **not** add a missing final terminator. That was decided, not
overlooked — do not "fix" it.

### Symptom: `SectionRefs` reports a different `line N` than it used to
Expected, on a host file that contained lone CRs. Lone-CR normalisation
renumbers lines. The comparison harness carries a reported-line-number axis for
exactly this; if a delta appears there for a file that had no CRs, that is a
real defect.

### Symptom: a wf file loses content rather than gaining terminators
- **Diagnosis**: a write site is not going through `_read_normalised_for_write` /
  `_write_normalised`, or is re-implementing the terminator rule.
- **Check**: `_replace_keeping_terminator` is **the one home** for "keep the
  terminator state of the line being replaced". Four write sites; three call it.
  The fourth — the splice in `_task_reference_set` — is the **named exception**
  and says so in place: it welds a terminator onto the previous last line rather
  than onto its own. Two of the four lacked the rule before Pass 2, and the
  failure mode was a splice at end-of-array welding two logical lines together,
  after which the `^`-anchored scan could never find either key again.
- **Regression tests**: `t/fence-convergence.t` TC-48 (the splice weld, 5
  assertions) and TC-49 (the loose branch). Both were observed **red** against
  the pre-fix code.

### Symptom: `validate` reports off-set files
Not a fault, and not from this task. Off-set files are reported, never blocking.
Five such lines are expected on this repository today.

## Scheduled Maintenance

### The follow-up this task deliberately left
The four context-inheritance sites (§2 above). They are the last fence-relevant
scans outside the one walk, and the two script copies should collapse into the
module in the same movement — converging them and deduplicating them is one
piece of work, not two.

### On the removal of the v2.0 format
The `context-inheritance-v2.0` copy above disappears with it, halving that
follow-up.

### Periodic
- **Dead-code audit** (`.cwf/docs/dead-code-audit.md`).
- **Re-run the differential comparison** if a fence-adjacent change lands. The
  harness is `evidence/compare-capture.pl` + `compare-run.pl`, 10 axes over a
  2511-document corpus, and it now aborts rather than reporting a false 0 when
  the corpus is empty, a validator dies, or a fixture family is skipped.
- **Re-check the `%LINE_MODEL_EXEMPT` entries against their stated reasons**, not
  against the list's length. One was already wrong once.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 266
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Maintenance surface documented. No automated monitoring applies — this is a
documentation-and-helper system with one maintainer and no runtime.

Three checks are mechanical and run on every `validate` or suite run. Four routes
are not enforceable and are named as such, with the in-task evidence for each.
The first of the four is the one worth carrying forward: it produced **seven**
defects in a single task, and the seventh was written while fixing the sixth.

## Lessons Learned

- **A defect shape that recurs seven times in one task is not seven mistakes, it
  is one missing habit.** Every instance was a check bound to an artefact with
  nothing asserting the artefact existed. Naming the shape is worth more here
  than the seven fixes, because the eighth instance will be in a file none of
  these touch.
- **A detector should state what it cannot see, in its own header.**
  `t/markdown-fences.t` catches odd-count mis-pairings and nothing else. Written
  without that sentence it would read as corpus-wide coverage, and the one
  document it structurally cannot see is the one that already needed a human.
- **"By construction" and "by a guard" are different maintenance obligations and
  should never be recorded as the same thing.** The never-touch-an-existing-
  `.gitattributes`-rule property holds because `apply_line_additive` has no
  removal path. Add a removal path and the property is gone with no test to fail.
