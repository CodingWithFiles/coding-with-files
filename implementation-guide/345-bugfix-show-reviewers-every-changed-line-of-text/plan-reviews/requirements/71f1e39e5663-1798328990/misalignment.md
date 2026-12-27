<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 345
     Window start: 71f1e39e566386012abb560f86b887daea2a5eac   Run key: 71f1e39e5663-1798328990
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; FR3 names both existing refusals, says the one under a seal already satisfies it, and AC3 says its cases are not under a seal (Simple)
- misalignment-2: applied — minor; FR5 uses the glossary's two terms and says which format each belongs to (Correct)

I read the plan, the alignment set, the changeset, and the code the plan extends: `security-review-changeset` and `plan-round-resolve`. I also read the two backlog entries and the glossary terms involved.

**Alignment set:** the header shows one defect, `central-template-pool (applies-when-truncated)`. This task touches no template, so the defect does not affect the result. The entries that apply at this phase are `.cwf/docs/conventions/standing-requirements.md` and `.cwf/docs/glossary.md`. The standing block is present and the trade-off is stated in its terms.

**Overlap:** FR1, FR2 and FR4 duplicate nothing that exists. `security-review-changeset` already passes `--no-ext-diff --no-textconv` for the body (line 1020), and nothing there handles a `-diff` or `binary` attribute. A grep of `CWF::Common` and `cwf-privgrep` found no existing "is this file text" helper to reuse. The two findings below concern FR3 and FR5.

## Findings

1. **FR3 and AC3 do not mention the refusals that already exist, and as worded they contradict one of them**

   Location: FR3, AC3.

   `security-review-changeset` already has two controls here:
   - `refuse_clean_filters` (lines 1284-1312) refuses with `clean-filter-configured <path> <driver>`. That is already "names the file and the filter". It misses the a- case because it is given only `@included`, a list the filter has already emptied (line 720).
   - Under a seal, the `uncommitted` refusal (lines 529-535) fires first. It names the file but not the filter.

   FR3 says "No round opens ... The refusal names the file and the filter", with no limit to unsealed rounds. Read literally, a sealed round fails FR3 today, although a- records that route as closed. A design could then add a second filter check, or reword the seal refusal, for no gain.

   Fix:
   - Say that FR3 extends the existing `clean-filter-configured` refusal to files committed since the round's start.
   - Say that under a seal the existing `uncommitted` refusal satisfies it.
   - State in AC3 that its case is a round not under a seal.

   Grade: Simple, minor

2. **FR5 says "plan history", which leaves out the cited source files that its own AC tests**

   Location: FR5, AC5.

   The glossary (`.cwf/docs/glossary.md`) separates two inputs from `plan-round-resolve`:
   - "plan change input" is the plan file's own history, and is marked v2.1 only.
   - "plan source history" is the history of the source files the plan cites.

   FR5's requirement sentence covers only "the plan history", while its *Dropped* note and AC5 also cover cited source files. In a v2.2 task the source history is the only one of the two that reviewers receive. The sentence as written therefore names the deprecated half and omits the live one. The captures are separate call sites (`git log -p` at about lines 699 and 1009), and the helper's header warns that a per-invocation list missing one invocation is the recurring defect here.

   Fix:
   - Use the glossary terms: "The plan change input (v2.1) and the plan source history that `plan-round-resolve` derives meet FR1 as well."
   - Say in AC5 that the plan-file half is a v2.1 case.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the filter requirement ignores the existing clean-filter and uncommitted refusals and so contradicts sealed rounds, and the plan-history requirement omits the cited source files' history, the only such history current-format reviewers get
```