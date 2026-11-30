<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 315
     Window start: f08405a3ad7d2f8bfaee9feca1aaf9892f72b904   Run key: f08405a3ad7d-1795971780
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — the new entry was deleted, and its new facts were appended as "Update (Task 315)" to `kYV2BHwJSP6B02ngM3LLRQ`, naming the other two duplicates (Simple)

## Review: improvements, implementation-exec, Task 315

What I checked: the changeset adds no repository code. It touches four task files (d- plan edits, a new e- plan, a new f- exec record) and adds one BACKLOG entry. Since the scripts are scratch-only and get deleted at j-, the reuse question only applies to what gets committed: the BACKLOG entry and the f- record.

- **f- record.** The Method section restates much of c- D1–D8. AC6 requires the phase files to state the method well enough to repeat it, though, and the section also carries the as-run parameters and deviations: the cut-off, the store slug, the `.d/` dispatch words and the projection break. I found nothing in it that no reader uses, and no duplicated helper. No finding.
- **d- and e- edits.** They replace the byte-length table with a single cut-off timestamp, as the previous improvements finding asked, and they reuse `CWF::Common::scratch_dir`. No finding.
- **BACKLOG entry.** I searched `BACKLOG.md` for `applies-when-truncated`, `central-template-pool` and `FIELD_CAP`. The defect is already logged three times, so the new entry would be the fourth.

## Findings

1. **The new BACKLOG entry duplicates three open entries for the same defect.** The added "Truncated central-template-pool Applies-when field in every alignment set" (UID `iGF9r4214k3KXgidLeDvRw`, at `BACKLOG.md` line 11696 in the diff) describes the same defect as:
   - "alignment-resolve emits a truncated applies-when, and the plan phase adjudicates on it" (`kYV2BHwJSP6B02ngM3LLRQ`, line 7410). It already quotes the truncated text and the missing consumer-location clause, and lists fix candidates. It also has an "Update (Task 274)" paragraph recording that the defect recurs in every plan round.
   - "central-template-pool alignment entry is truncated, leaving template/phase-set alignment unassessed in every round" (`IjN-4WhoxxCHuItNDHHEaw`, line 8936, Task 275).
   - "The central-template-pool index entry's Applies-when is truncated by alignment-resolve" (`efvn5oSyu5leZ5FAujGkpw`, line 11142, Task 303). It already proposes "shorten the entry's `Applies-when` to fit, or raise the bound".

   The new entry adds three facts: a downstream install (v2.0.314) is carrying a local patch with re-pinned hashes; the cap is `$FIELD_CAP` = 200 (`.cwf/scripts/command-helpers/alignment-resolve:101`); and a self-test should check that every shipped index field fits the cap. Put these in an "Update (Task 315)" paragraph on `kYV2BHwJSP6B02ngM3LLRQ`, the same way Task 274's update was added, and drop the new entry. A fourth entry spreads one defect across more places where its priority and history have to be tracked. The downstream patch is a reason to raise that entry's priority, and a separate entry hides that. Merging the existing three is outside this changeset and is for the owner to decide.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the new backlog entry for the truncated central-template-pool applies-when field is the fourth for that defect; add its downstream-patch and self-test points as an update on the earliest entry instead
```