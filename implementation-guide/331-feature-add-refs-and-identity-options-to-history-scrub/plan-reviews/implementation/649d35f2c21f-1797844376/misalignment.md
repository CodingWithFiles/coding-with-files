<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 331
     Window start: 649d35f2c21fe44e3172cd9bf4d8ab20c13e7365   Run key: 649d35f2c21f-1797844376
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; Correct: c- D1 step 3 and D3 now state d-'s rule (raw id, type must be `commit`, otherwise stop); the peeling `HEAD^{commit}` wording is gone. Made after the checkpoint (round limit).

Misalignment review of `./implementation-guide/331-feature-add-refs-and-identity-options-to-history-scrub/d-implementation-plan.md` (implementation), round 3 on this file.

**Inputs.** I read the plan whole, the changeset and the alignment set. The changeset holds this round's edits to d-, b- FR2/AC2 and c- D1; the plan-review files are excluded by the builtin rule. The alignment set has 18 entries, 0 dropped and 1 defect: a truncated `applies-when` on `central-template-pool`, which does not apply here. I read the prior-round report and the design-phase report, and both markers name this lens. I checked the current `.cwf/scripts/command-helpers/cwf-history-scrub`:
- `rewrite` lines 169–189, `git_read`/`git_ok` lines 207–220 and `rewrite_clone` lines 222–302;
- the imports at lines 84–85: `read_bytes`, `write_bytes`, `capture_git` and `pinned_git` are all already imported.

No plan-source history artefacts were supplied, and none was needed.

**Prior round.** misalignment-1 is applied. `detached_head()` is now called once, right after `remote remove`. It always uses `git_read` `cat-file -t`, and both `select_refs` and Step 5 read its result from `$R{head}`, so the `$R{type}` branch is gone. The design-round findings are still applied: identities are collected in `verify_roots`, and the exit-2/exit-1 split is stated consistently.

**Aligned:**
- `git_quiet($why, $stdin, @args)` now absorbs the stdin form that the line-289 transaction uses, so both transactions and every `reflog expire`/`gc` pair share one wrapper, not a new copy each.
- Step 7 cites the tool's own eval capture pattern at lines 181–182.
- The b-/c- removal of symbolic-ref handling is consistent across FR2, AC2, D1 and Step 3. The `--contains` call with no patterns, intersected in Perl, matches c- D1.
- `for-each-ref --format=%(refname)` emits ref names, not paths, so `git-path-output.md` does not apply. Ref names cannot hold a newline.

## Findings

1. **c- D1 still defines `detached_head()` with a peeling `HEAD^{commit}` that returns undef, but d- implements a raw-id rule that stops**
   c-design-plan.md line 44 (D1 step 3, edited this round) says `detached_head()` uses "`rev-parse --verify -q HEAD^{commit}` gives the commit id (or undef)". d- Step 3 does something different: it takes the raw `rev-parse --verify -q HEAD` id, requires `cat-file -t` to say `commit`, and otherwise stops with "HEAD is detached at an object that is not a commit". The two behave differently when `HEAD` is detached at an annotated tag:
   - c- peels the tag and carries on;
   - d- stops.

   d-'s rule is the one Step 5 needs, because `update HEAD <new> <old>` must carry `HEAD`'s raw value as `<old>`. The design that this round's c- edit touched still states the other rule, so the chain contradicts itself on a single helper. c- line 70 ("when `detached_head()` … gives a commit") also reads as though a non-commit outcome were possible and not a stop.
   Fix: in c- D1 step 3, state d-'s rule: raw id, type must be `commit`, otherwise stop. Drop "`HEAD^{commit}` … (or undef)".
   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the design still defines the detached-HEAD helper as peeling HEAD to a commit or returning nothing, while the implementation plan takes HEAD's raw id and stops unless it is a commit, so the two disagree on a HEAD detached at an annotated tag
```