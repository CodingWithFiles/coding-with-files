<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 346
     Window start: f549604394ac9f932f209bebe0c6e6bb0a61e09a   Run key: 74b7b1d197ec-1798369823
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; `security-review-classify.t` joins the list (Simple)
- misalignment-2: applied — minor; the name comes from `scratch_parent`, so no second derivation can drift (Correct)

I reviewed the current design plan, using the changeset as context. I checked it against the alignment set, `t/lib/CWFTest/Fixtures.pm`, `CWF::Common`'s scratch functions, `tmp-paths.md`, and every `END` block and scratch-removal site under `t/`.

**Degradation:** the alignment set reports `defects: 1` (`central-template-pool`, `applies-when-truncated`) and `dropped: 0`. That entry covers template and phase-set changes, which this plan does not make.

**Previous phase's finding:** it is applied. The requirements now limit removal to hand-written scratch clean-up, and this design keeps `CLEANUP => 1` and the code that restores the working directory.

**What aligns**
- Every `t/*.t` file does reference `CWFTest::Fixtures`, so using that one module as the home matches the existing pattern (its privacy-home block already works this way at load).
- The twelve files listed are exactly the `t/*.t` files whose `END` blocks remove scratch.
- Leaving `$SCRATCH_BASE` independent of `$TMPDIR` follows `.cwf/docs/conventions/tmp-paths.md`. The rejected alternative is argued correctly.
- The plan says what goes as well as what is added, so it leaves no parallel implementation, apart from finding 1.

I did not re-run the prototype. Its reported result is taken from the plan.

## Findings

1. **A thirteenth hand-written scratch clean-up is missing from the removal list**

   Where: "Existing code", the bullet "Found while designing: twelve tests remove their own scratch in an `END` block".

   `t/security-review-classify.t` does the same job without an `END` block. It declares `@SCRATCH_LITTER` (line 53), pushes each scratch parent to it (line 76), and removes them all at the end of the file (line 895, with its comment at 891-894). Its repositories come from `tempdir(CLEANUP => 1)`, so D2's sweep covers them. The requirements say hand-written removal goes where this change makes it redundant, and do not limit that to `END` blocks. As written, the implementation plan would inherit a list that leaves this one behind.

   Fix: add `security-review-classify.t` to the list, and word the bullet as "remove their own scratch at the end, in an `END` block or inline". The comment at lines 66-68, which explains a guard by that later delete, needs adjusting too. Inline removals that are part of a test case stay, such as `t/plan-round-resolve.t:833` and `:1505`.

   Grade: Simple, minor

2. **D2 writes out the scratch-name derivation instead of using `scratch_parent`**

   Where: D2's Decision ("`cwf` + the directory's path with each `/` turned to `-`"), and Data Flow step 1 ("remember … the scratch base's value").

   `.cwf/docs/conventions/tmp-paths.md` (lines 71-74) says code that needs to derive scratch calls `CWF::Common::scratch_parent()` or `scratch_dir`, "the one Perl implementation of this derivation". `scratch_leaf` in the same module already calls it. The Rationale names the function, but the Decision reads as an instruction to repeat its string transform. A second copy could drift from the first, and the sweep would then match nothing. D3 would not notice, because its second look uses the same name.

   Fix: say that at load the module calls `CWF::Common::scratch_parent($dir)` on the resolved directory and keeps the returned path. The sweep removes that path and its siblings that start with it plus `-`. The one call gives both the base as it was at load and the name, so there is no separate base value to remember.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the list of hand-written scratch clean-ups to remove misses the inline one in security-review-classify.t, and the exit sweep should get its directory name from CWF::Common::scratch_parent rather than repeat the path-to-name transform
```