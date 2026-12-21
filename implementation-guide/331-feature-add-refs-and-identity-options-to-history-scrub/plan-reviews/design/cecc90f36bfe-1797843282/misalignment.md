<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 331
     Window start: cecc90f36bfe6f14df4abddca08d2a5fd4ecb979   Run key: cecc90f36bfe-1797843282
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; Efficient: `verify_roots` collects the identity values, with their first object, from the commit and tag data it already holds and returns them beside the roots; D5 reads no objects of its own. Made after the checkpoint (round limit); d-'s review covers it.
- misalignment-2: applied — minor; Correct: Interface Design and Data Flow now say FILE's own stops are exit 2 before the clone and every other new stop is exit 1 after it (same as improvements-2, robustness-1).
- step-back: no — round 3 found only wording drift and one redundant read, no flaw in D1–D5's approach; reversal: none

Misalignment review of `./implementation-guide/331-feature-add-refs-and-identity-options-to-history-scrub/c-design-plan.md` (design), round 3.

**Inputs.** I read the plan whole, the changeset (this round's c- edits), the alignment set and the prior-round misalignment report, whose marker names this lens. The alignment set has 18 entries, 0 dropped and 1 defect: a truncated `applies-when` on `central-template-pool`, which does not apply here. Sources #5 and #6 were refused for their path shape, and I did not need them. I checked the plan against `.cwf/scripts/command-helpers/cwf-history-scrub`: option parsing (lines 124–136), `note`, `write_report`, the ref transaction (lines 289–291), `read_object`, `transform_ref`, `verify` and `verify_roots`.

**Prior finding.** misalignment-1 has been applied. D5 now collects identities in `verify_roots`'s walk, and D3 uses the `rev-list --objects --all` listing `verify` already builds (line 1069). The b- finding (a lost map fails `verify`) is still applied in D4.

**Aligned.** Nothing else in this lens needs a change:
- D1 step 1 now runs before the clone and exits 2, as the existing usage errors do.
- `check-ref-format` discards stderr the way `transform_ref` does (line 987).
- D3 replaces the pass-through of git's stderr at line 291, and the line reference is correct.
- D5 runs `diff-index` through `pinned_git`, following the tool's existing pinning pattern.
- D4 reuses `note` and the `<kind>\t<value>` report format.
- The memo keyed per name and per address follows the `transform_name` pattern.
- The hash refresh is planned, and leaving `security-review.md` unchanged is right.

## Findings

1. **D5 reads every commit and tag a second time when `verify_roots` already has their bytes**
   D5 step 2 has `verify_roots` return "the commit and tag ids it read", and D5 then "reads their headers through the open `cat_file_batch`". `read_object` (line 400) has no memo, so this fetches every commit and every tag on every chain twice in one `verify` run. A history is "tens of thousands of objects", as the comment on `cat_file_batch` says. `verify_roots` already holds each commit's data (line 1125) and each tag's data (line 1133) when it parses `tree` and `object`. Last round removed the duplicate walk, but the duplicate reads are still there.
   Fix: have `verify_roots` collect the `author`, `committer` and `tagger` values from the data it already reads, and return them, with their first object, next to the roots. D5 then reads no objects of its own.
   Grade: Efficient, minor

2. **The exit-code statements now contradict D1 step 1**
   D1 step 1 was moved before the clone, with "exit 2 on a stop". Two other places still say the old thing:
   - Interface Design still says "Every new stop is exit 1, after the clone".
   - Data Flow step 2 still says "With `--refs-from`: … on any stop, exit 1".
   An unreadable or invalid FILE is now exit 2 before the clone, which matches the tool's existing contract (header line 69: exit 2 for "a usage error or a fault before the clone"). The plan should state that one contract consistently.
   Fix: in Interface Design, say that the FILE checks are exit 2 before the clone and every other new stop is exit 1 after it. Make Data Flow step 2 cover only the post-clone checks (steps 2–4).
   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: verify's identity collection re-reads every commit and tag that verify_roots has just read, since read_object has no memo, so the values should be collected from bytes already held; and the plan's exit-code statements still say every new stop is exit 1 after the clone, though the refs-file checks now run before it with exit 2
```