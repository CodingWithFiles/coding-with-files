<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 345
     Window start: 099ca8e1cf9744fd30a831e9df1695c1b9a5526e   Run key: 099ca8e1cf97-1798333915
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; the exception is gone, so there is no probe to name and no second definition of unborn (Simple)
- misalignment-2: applied — minor; c- names the separate function, and both functions take the numstat arguments from one place (Simple)

I checked the plan as it stands now against the alignment set, the design, and the code it changes: `CWF::Common`, `CWF::IO`, `security-review-changeset`, `plan-round-resolve`, `CWF::Validate::PerlConventions` and the migration's `own_git_dir`. I found two minor issues. Neither one blocks the plan.

The alignment set header shows `defects: 1` (`central-template-pool`, a truncated `applies-when`). That entry covers templates and phase sets, which this plan does not touch, so my judgement does not depend on it.

**Last round's two findings, checked against the current text**
- **Uncommitted plan diff and the `-z` rule:** resolved. Step 5 and Files to Modify now plan a second exemption. The exemption table is keyed by file, with a list of entries each, so a `plan-round-resolve` entry fits it. The comment about unseen calls is also to be corrected.
- **Writing attribute lines with `append_text`:** resolved. That function escapes line-breaking and control characters and encodes the rest as UTF-8, so a line that is already printable ASCII passes through unchanged.

**What is aligned**
- **Inline options:** the validator's option-hash pattern matches `{ %$isolated }`, so the new calls stay visible to the rule (`docs/conventions/git-path-output.md`).
- **`not-shown` as a note:** a token plus one word is the form the existing `upstream-ref` note uses. The block's `notes` list already feeds both the size check and the final block. It needs no new record type or reader.
- **Path in messages:** `scrub_token` is what the existing `clean-filter-configured` refusal uses, and `git_failed` is the shared failure text.
- **Direct `CWF::Common::capture_git` calls:** `refuse_clean_filters` and `resolve_anchor_from_fallback` already bypass the local wrapper when it does not fit.
- **Hashes:** they are refreshed in the same commit as the edits (`.cwf/docs/conventions/hash-updates.md`).

I worked by reading and by read-only `grep` searches through Bash, because I had no search tool. I ran no tests and no validator. The measurements the plan and design cite (the accented name, the round trips) are taken as recorded.

## Findings

1. **Step 4 describes a check for an unborn HEAD without naming the probe the code already uses**
   - **Where:** Step 4, first item: "the check is skipped only if HEAD names a branch that does not exist yet; otherwise the run exits 1".
   - **What is wrong:** `head_commit` returns undef for both an unborn and an unreadable HEAD, so a second probe is needed, and the plan does not say which. Three places already make this distinction the same way: `CWF::CommittedStore::load` (lines 47-51), `CWF::TaskState::known_to_git` (lines 2978-2984) and `tree_entries` in `cwf-privgrep` (lines 440-444). Each runs `pinned_git(..., 'rev-parse', '--verify', '-q', 'HEAD')` (`cwf-privgrep` adds `^{commit}`), reads exit 1 as unborn, and treats any other failure as a fault.
   - **Effect:** an implementer following the plan's wording could write a different test, such as `symbolic-ref` plus a ref lookup. That would be a second definition of "unborn" beside the existing one.
   - **Fix:** name the existing probe in Step 4. If it is judged too loose for this refusal, say why. I did not test how it answers for a damaged branch ref; settling that needs a scratch repository.

   Grade: Simple, minor

2. **The design still says the existing numstat reader returns the binary paths, but the plan now adds a separate function**
   - **Where:** Step 2, "A new function, named for its job, runs a numstat over a span ... and marks the paths"; and `c-design-plan.md`, Component Overview, which says `security-review-changeset`'s numstat reader "now also returns the binary paths".
   - **What is wrong:** the plan changed after the first round and this design line was not updated, although the same round did update the design for the `not-shown` record. The two files now give different structures.
   - **Related:** the new function runs the same `diff --numstat -z` call as `count_production_lines`, without the cap's exclusions. The plan does not say whether they share the argument list. Two hand-kept copies could drift, and the marks would then come from a different comparison than the count.
   - **Fix:** change the design line to match the plan. In Step 2, say that both functions take the numstat arguments from one place.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: the hidden-change refusal needs an unborn-HEAD test but does not name the exit-1 rev-parse probe three modules already share, and the design still says the existing numstat reader returns binary paths while the plan adds a separate function
```