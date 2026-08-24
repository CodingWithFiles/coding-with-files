<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 252
     Plan revision: d19b9b77cddce72c57a025e17a6373b4eb23f6df   Run key: d19b9b77cddc
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 (always-present blocks contradict the shipped empty-changeset contract; three consumers
  unlisted): applied — D2.1 decides it explicitly and takes the costlier branch: the block is
  emitted always and `alignment-resolve` plus both exec SKILLs are updated in the same commit,
  because an all-excluded changeset with no record of why is precisely the evasion outcome D4.3
  exists to bound. All three are now in § Components.
- 2 (exec phases use a different review-record shape, so the feature never fires where it was
  measured): applied — D1.4 is a per-shape table covering `b/c/d`, `f/g`, and the phases with no
  review concept, with `deferred` named as incomplete.
- 3 (ancestry is a lower bound only; a too-new sha passes and narrows): applied — D1.5 adds an
  upper bound (the sha must touch the previous phase's wf file) and says in terms why the other
  two checks cannot see this failure.
- 4 ("next phase's file" undefined for the shipped type sets): applied — resolution is the next
  `expected_files` entry; `j-` and short type sets are a silent no-op.
- 5 (the write target is not always untracked; re-runnable checkpoints and a non-linear state
  machine): applied — write only when the target is untracked, else warn and leave the older,
  wider value.
- 6 (byte contract enforced on one artefact, consumed from another): applied — see security F2.
- 7 ("every launched lens" needs its denominator named): applied — the denominator is the fixed
  five-lens set, so a missing section is a missing state rather than an absent lens.
- 8 (dangling D8 and D4.4 references): applied — D7 now exists and carries the measurement; the
  D4.3 cross-reference is corrected.

Prior-lens marker confirms `Reviewer: robustness / Plan type: requirements / Task: 252` — my lens. All eight of its findings are visibly applied in this design (D5.1 rule-text class, D3 byte contract + failure path, D1.1 forward record, D1.4 lens aggregation + last-block, D4.3 floor, § Degradation discriminator, D4.4 unknown-step). None were dropped. The findings below are new to this artefact.

## What I checked

Read the design whole, then verified its factual claims against the surfaces it changes: `security-review-changeset` (anchor resolution `:836-930`, empty-artefact path `:411-473`, exclusion pathspec `:487-496`, `:972-996`), `cwf-checkpoint-commit:48-73`, `alignment-resolve:481-482`, `plan-review.md` §§ "The fixed lens set" / "The section block in the plan file", `security-review.md:124-160`, `CWF/WorkflowFiles/V21.pm:49-98`, and a real exec-phase record (`251-…/f-implementation-exec.md:139-171, 384-417`). The design's account of today's behaviour is accurate where I checked it, and the D0 root-cause argument holds. The failure-direction discipline (every fallback widens; under-supply is the one forbidden direction) is the right frame and is applied consistently in D4/D5.

## Findings

**1. The always-present blocks contradict the empty-artefact contract, and that contract has three consumers the plan does not list.** § Degradation says a clean run and an all-excluded run both have "exclusion block present". But `security-review-changeset:462-470` deliberately emits *no* block when the body is empty, and the comment there states why: the exec SKILLs read a 0-line count as "empty changeset" (`security-review.md:128` — `no findings: empty changeset`), and `alignment-resolve:481-482` treats a 0-byte changeset as not-a-fault while **a non-empty one yielding no parseable paths raises a defect**. A block-only artefact — which is exactly what D2+D5 produce on an empty body — breaks the first and trips the second. This gets worse under D1, not better: per-phase windows make empty and near-empty changesets routine rather than rare. Decide it explicitly in D5: either blocks are suppressed on an empty body (and the "everything excluded" row of the degradation table needs a different discriminator — a count on the confirmation line, not block presence), or the artefact carries blocks always and the exec SKILLs' count-based reading plus `alignment-resolve`'s zero-paths defect rule are changed in the same commit. Either way, § System Design § Components must gain `alignment-resolve` and the two exec SKILLs; today it lists neither.

**2. D1.4 and D2 are specified only over `## Plan Review — <type>` blocks, but the phases the plan measured are exec phases, which do not use that shape.** `f-`/`g-` record `## Changeset Review` with `### Security Review` … sub-blocks, and re-reviews append `## Changeset Review — Pass 2` (`251-…/f-implementation-exec.md:139-171, 384-417`). Under the rule as written, `f-` never carries a `## Plan Review` block, so it never counts as reviewed, so D1.4's walk-back steps over it — every exec changeset falls back toward the wide window. That is fail-safe, but it means the feature does not fire in the case D0's table sizes it against (7 reviewer-events, 111KB, "195k tokens/task" — predominantly exec). State the exec block shape alongside the plan block, including which pass is "last" and how a `deferred` code state (`security-review.md:155-160`) counts for completeness — `deferred` is neither `no findings` nor `findings`, and the safe reading (unreviewed ⇒ walk back) needs to be the stated one.

**3. D1.3's checks cannot detect the failure D1.3 itself names.** The section says "a sha from another branch, **a later commit than the phase it claims**, or one edited in by hand … all resolve fine and narrow wrongly", then specifies format plus `git merge-base --is-ancestor <sha> HEAD`. Ancestry is a *lower* bound only: a sha that is too new is still an ancestor of HEAD, passes both checks, and narrows the window past this phase's own content. That is the single under-supplying failure in the whole design and it is the one the validation lets through. Add an upper bound the helper can compute cheaply — e.g. require the recorded commit to touch the previous phase's wf file (`git diff-tree --no-commit-id --name-only -r <sha>`), or require it to be an ancestor of the earliest commit touching the current phase's wf file — and make failure a fallback trigger like the others.

**4. "The next phase's file" is undefined for the file sets CwF actually ships.** `WorkflowFiles/V21.pm:62-97`: `bugfix` has no `b-`, `hotfix`/`chore` have neither `b-` nor `c-`, and several types omit `h-`/`i-`; `j-` has no successor in any type. D1.1 says "phase N+1's wf file" against the a–j alphabet. Implemented literally, `cwf-checkpoint-commit` writes into a path that does not exist for the type, creating an untracked wf file the task type should not have — which then lands in windows and skews `expected_files`-derived logic including D4.4's own glob. State that "next" is the next entry of `expected_files($task_dir, $type)`, and that no successor (`j-`) is a silent no-op. Also say what a `Skipped` phase (`workflow-steps.md:33-47`) contributes to both the write chain and D1.4's walk.

**5. The write target is not always untracked, and when it is not, the write narrows an already-reviewed window.** D1.1 relies on N+1's file being "still untracked at that moment", and D1.5 asserts "one checkpoint commit per phase". Neither holds unconditionally: `cwf-checkpoint-commit` is re-runnable, plan reviews re-run (`plan-review.md:489-495`, `<rev12>-2`/`-3`), exec phases run multiple passes, and the workflow is an explicitly non-linear state machine. Re-checkpointing phase N after N+1 is committed rewrites a *tracked* file with a *later* sha, so any re-review of N+1 anchors after its own content — under-supply, via the sanctioned workflow rather than via tampering. Give the write a stated precondition: write only when the target is untracked; otherwise warn and leave the existing (older, wider) value.

**6. D3's byte contract is enforced on one artefact and consumed from another.** The table puts enforcement on "the capture path", but D3's last bullet and D2's § Source say the helper reads a `Summary:` line in the `## Plan Review` block — a value a model transcribed into a markdown file after capture. Every property the byte contract buys (single line, no delimiter, no record-line syntax) is re-openable at that transcription step, and the result is adjacent to the two structures the system parses for truth. Re-apply the byte contract at the consumer: the helper validates the `Summary:` line it reads and, on failure, takes D3's existing absent-summary path (name the on-disk report) rather than emitting the bytes.

**7. D1.4's "every launched lens" needs its denominator named.** If completeness is computed over the lens sections *present* in the block, a lens that died before its section was written leaves no trace and the phase reads complete — under-supplying for exactly the lens whose content most needs to stay in the window, which is the hazard D1.4 exists to close. State that the denominator is the fixed five-lens set (`plan-review.md` § "The fixed lens set"), so a missing section is a missing state, not an absent lens.

**8. Two dangling internal references.** D1.5 twice cites "D8's measurement"; there is no D7 or D8 in this document (sections run D0–D6). D4.3's table cites "D4.4's at-or-earlier rule"; D4.4 states a later-lettered rule and contains no at-or-earlier rule. Both sit in the justification for failure-handling decisions, so a later reader cannot check the reasoning. Fix or drop the citations.

## Sound for this lens

The monotonic-widening fallback chain with in-band recording of the step used (D1.5), the opposite-but-both-conservative fail-safe directions in D4, D4.4's empty-class-on-unknown-step, D5's insistence that breadth be stated and that the record be self-sufficient for a `Read`-only reviewer, D5.1's positive-test requirement, and D6's explicit refusal to justify the deletion with an unreachable bug are all correctly shaped. The three pathspec assumptions being verified empirically rather than assumed is the right treatment for load-bearing behaviour.

Sandbox note: `bwrap` failed with `loopback: Failed RTM_NEWADDR: Operation not permitted`, and the `Grep` tool is not available in this session, so all searches above ran via Bash with the sandbox disabled. Manage this with `/sandbox`.

Files: `/home/matt/repo/coding-with-files/implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/c-design-plan.md`, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset`, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/cwf-checkpoint-commit`, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/alignment-resolve`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/WorkflowFiles/V21.pm`, `/home/matt/repo/coding-with-files/.cwf/docs/skills/plan-review.md`, `/home/matt/repo/coding-with-files/.cwf/docs/skills/security-review.md`

```cwf-review
state: findings
summary: The always-present context/exclusion blocks break the shipped empty-changeset contract that three consumers rely on, and the anchor's ancestry check cannot catch a recorded sha that is too new — the one under-supplying failure the design forbids.
```