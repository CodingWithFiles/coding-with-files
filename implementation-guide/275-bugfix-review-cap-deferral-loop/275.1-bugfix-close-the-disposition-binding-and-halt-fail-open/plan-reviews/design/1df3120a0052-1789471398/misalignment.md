<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 275.1
     Plan revision: 1df3120a005290026f062b53cd936ac87412de8e   Run key: 1df3120a0052-1789471398
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 second fence parser: applied — `_disposition_block` takes `fence_map`'s map from the locator; the close is the end of the fenced run.
- 2 second task-number reader: applied — `_task_num_of_path` extracted; `_wf_file_task_num` strips its result.
- 3 glossary gaps: applied — D8 lists new entries (Reviewed/discharge with the display-label note, supersession, disposition-unverified) and the two amended entries.

My review found three places where the design sits badly with what already exists. None is a correctness bug; each is about reusing existing code or the glossary.

1. **Finding the end of the record's code block.** The plan says the record ends at the closing ``` of its text block. `fence_map` in `CWF::MarkdownParser` already knows how blocks close, including `~~~` fences and longer closing runs. `_disposition_locate` already computes that map. Matching a literal closing ``` would be a second, weaker version that can disagree with the locator. The plan should say `_disposition_block` uses that map. It should also say `_disposition_digest_line`, which currently scans the whole section, only looks inside the block.

2. **Getting the task number from the path.** `_wf_file_task_num` already parses the task directory name and checks the number is valid. The plan adds a second parse for `_disposition_identity` because it needs the full `275.1`, not `275`. Wanting the full number is right, but it should come from one sub that returns it. `_disposition_identity` uses that directly, and `_wf_file_task_num` cuts it down to the leading part.

3. **Glossary.** The plan only mentions the glossary for the digest wording. Several new terms need entries or amended wording:
   - the new `(Reviewed)` kind;
   - the `disposition-unverified` refusal;
   - the `superseded` history lines;
   - the `HALT DISCHARGED` label.

   Two existing entries also go stale:
   - "over-cap halt" doesn't say how a halt is resolved, which this design adds.
   - "code-review waiver" says a waiver is never removed, but a later halt now replaces it with a `superseded waived` line.

   "Discharged" also reuses a word from ideas the parent task retired. The glossary should call it a display label only, or a different word should be used.

The rest checks out: the cited line numbers are accurate, deleting the two heading checks removes duplicate code, and the new refusal class follows how `code-review-halted` was added.

```cwf-review
state: findings
summary: disposition block end risks a second fence parser beside fence_map; identity re-parses the task dir beside _wf_file_task_num; glossary lacks the new Reviewed kind, supersession and unverified class
```