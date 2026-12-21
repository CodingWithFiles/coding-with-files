<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 331
     Window start: b33dcb4975523096ed1207c84faefe4a7972b150   Run key: b33dcb497552-1797842917
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; Simple: as misalignment-1, one walk; d- states that D5 runs before `close_batch`.

Improvements review, design: Task 331, c-design-plan.md (round 2).

**What I read.** I read the whole plan file, and a-task-plan.md and b-requirements-plan.md (both marked written) in full. I read the previous round's improvements report for this file; its marker names this lens. All three of its findings are applied in the current file: `transform_text` is now "stays", D1 uses a single `for-each-ref --contains` call, and D5 follows tag chains. I read the b- requirements-phase improvements report; its finding, the general FR8 rule, is in b- FR8 and D3. I read the whole changeset. It covers the b- FR3/FR8/AC10 edits, the D2 rewrite (the name/address split and bracket removal), and the new D5 step 1 (the index-vs-`HEAD` acceptance-record check). I did not read the four source-history artefacts, because nothing turned on history. Entries #5 and #6 were refused for their path shape, and I did not need them.

In the code I read `verify`, `verify_acceptances` and `verify_roots` in `cwf-history-scrub` (lines 1050–1140), `scan` and `%MODE_ARGS` in `.cwf/lib/CWF/Privacy.pm`, and `cwf-privgrep`'s per-mode acceptance-record selection (lines 130–151).

**What I checked and accepted.**
- **D5 step 1 is needed.** `message` mode always reads the acceptance record from the index (`read_allow(undef)`), and only `history` takes `--allow-rev`. The only other option is a scanner change, which the plan rules out. It is also a security control, so I do not propose cutting it.
- **D2's no-`<…>` branch and the output-shape guard** come from FR4 as written.
- **D3 reuses an existing list.** It looks up the `rev-list --objects --all` list that `verify` already builds (line 1069).
- **D4 strictens the report read `verify` already does** (line 1062).

One finding.

## Findings

1. **D5 step 2 repeats the commit and tag-chain walk that `verify_roots` already does**
   Location: D5 step 2 ("each commit of `rev-list --all` … following every tag chain from `for-each-ref`, with the `%tag_seen` loop `verify_roots` uses … through the existing `cat_file_batch`").
   Problem: `verify_roots` (1121–1140) already runs `rev-list --all`, reads every commit object with `read_object`, and follows every tag chain from `for-each-ref` with `%tag_seen`, reading each tag object. Those are exactly the objects whose `author`, `committer` and `tagger` headers D5 needs. As written, D5 makes a second copy of that walk: two more git processes and a second read of every commit, plus a second tag-chain loop that can drift from the first. If one copy changes and the other does not, the identity scan and the root check cover different object sets. NFR3 asks for "one implementation of each behaviour".
   Fix: collect the identity values during the walk `verify_roots` already makes. The plainest form has `verify_roots` also return the commit and tag ids it read, and D5 takes their headers from the batch it already has open. The alternative is a small walker, used by both, that yields each commit and tag object once. Either way, say in D5 that it reuses the walk rather than copying it.
   Trade-off: `verify_roots` takes on a second output, so it is a little less single-purpose. In return there is one walk, one tag-chain loop and half the reads. D5 must then run while the batch is open (before `close_batch` at line 1083), which is an ordering constraint d- has to state.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: verify's new identity scan re-walks every commit and tag chain that verify's existing root walk already reads; collecting identities in that walk removes a duplicate loop that could drift from it
```