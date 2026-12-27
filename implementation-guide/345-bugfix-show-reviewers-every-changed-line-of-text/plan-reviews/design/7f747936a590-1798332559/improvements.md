<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 345
     Window start: 7f747936a59011c5fea10d7dc5f40790f7a5f29f   Run key: 7f747936a590-1798332559
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: no — one comes from an interface left over after the last round's simplification, the other from code D4 touches but did not mention, so they share no cause; reversal: none
- improvements-1: applied — minor; the function returns only success or the reason it failed (Simple)
- improvements-2: declined — minor; the probe stays as a second line of defence. It costs one call in a deprecated format, and taking out a guard against a filter rewriting reviewer input is not worth a test and a measurement. D4 says so (Correct)

**What I read**
- **In full:** the c- plan, a- and b- (both written), this lens's previous-round report, the changeset, `security-review-changeset`, and the shared rules.
- **In part:** `plan-round-resolve` (header and the three captures), `migrate-v2.1-to-v2.2` (`own_git_dir`), `CWF/Common.pm`, `CWF/IO.pm`, and the first 120 lines of the `phases.md` history.
- **Not read:** the `t/security-review-changeset.t` history. No finding turns on it.
- **Tools:** one read-only Bash `grep`, because I have no Grep tool. I ran no git experiments. Statements about git behaviour come from the plan's own measurements or from the code comments, unless marked otherwise.

## Assessment

All three findings from the previous round are applied in the current file. The separate not-shown list is gone, the directory is written by hand, every `GIT_` variable is dropped, and D2 is limited to cited files in D4.

The design is close to the smallest that meets b-. I weighed these simpler routes, and they lose:
- **D5, extending the existing filter check:** passing `anchor..HEAD` files to `refuse_clean_filters` before the add would catch the hidden-filter case with no new file selection. The round trip still needs a separate `smudge` check over D5's own files, so little is saved.
- **D5, refusing every file both committed and edited:** this needs no round trip, but it refuses the genuine undo that AC3 says must open.
- **Sharing one builder with `own_git_dir`:** that one also needs a work tree, an index, an exclude link and SHA-256 support. Two small builders are clearer than one with options.
- **`git diff --no-index` replaced by a tree diff in D4:** this would have to write objects to the repository.

Two small reductions remain. Neither changes the architecture.

## Findings

1. **`mark_text_paths` returns a list that nothing reads**
   - **Where:** D2 ("and returns those paths"), and the Interface Design entry `(\@marked, undef)`.
   - **What is wrong:** last round the return value told the caller whether to count again. D2 now marks before the body and the count, and D3 counts the body's own lines. No step in Data Flow, D3 or D4 uses the marked paths.
   - **What to do:** return success or `(undef, $why)` only.
   - **Alternative that gives the value a use:** the credit and `--measure` first run a numstat over the same span they then count. They could keep that first count and repeat it only when something was marked. This saves one git call in the usual case, but gives those two a different flow from the cap's. I would take the plain removal.
   - **What it loses:** a test would check the attributes file or the diff, not the returned list.

   Grade: Simple, minor

2. **D4 leaves a guard in the uncommitted-change capture that D1 makes redundant**
   - **Where:** D4, "the uncommitted capture loses its own attribute settings, which D1 covers".
   - **What is wrong:** `derive_worktree` in `./.cwf/scripts/command-helpers/plan-round-resolve` (lines 781-787) also runs `rev-parse --is-inside-work-tree` and refuses with "derivation directory is inside a work tree". The header (lines 95-107) says why: inside a work tree, a configured filter could still rewrite a side.
   - With D1's options, `GIT_DIR` is fixed and holds no configuration, so no filter can be configured wherever the directory sits. The plan does not say what happens to this probe.
   - **What to do:** say in D4 that the probe and its `not supplied` state go too, along with the three-condition explanation in the header. Keep the `chdir`, because the two file names are relative to it. Confirm with one test that has a filter configured and the scratch base inside a repository.
   - **What it loses:** a second line of defence if D1's options were later dropped from this call. The test above covers that. I reasoned this from the code and did not measure it.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: Design is near minimal; two small cuts remain: the text-marking function returns a path list no caller uses, and the uncommitted plan-change capture keeps an inside-a-work-tree probe that the settings-free git directory makes redundant.
```