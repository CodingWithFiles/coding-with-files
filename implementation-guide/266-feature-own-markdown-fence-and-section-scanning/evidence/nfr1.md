# NFR1 — before and after

One file, both measurements. The Step-1 constraint is about *when* the "before"
numbers are taken, not how many files hold them: `cwf-manage validate` resolves
its own root with `find_git_root` and cannot be pointed at the Step 12
extraction, so a late "before" would mean a checkout at the end of the task for
an advisory number. It was therefore taken at Step 1, against the baseline tree,
and appended to at Step 14.

Method: `nfr1-measure.pl`, five `fork`/`exec` runs per command with output to
`/dev/null`, wall clock via `Time::HiRes::time`. Median is the third of five
sorted; spread is max − min.

| command | pass | runs | median | min | max | spread |
|---|---|---|---|---|---|---|
| `cwf-manage validate` | before | 0.881, 0.766, 0.798, 0.817, 0.777 | 0.798 | 0.766 | 0.881 | **0.115** |
| `cwf-manage validate` | after | 1.132, 1.028, 1.059, 1.036, 1.036 | 1.036 | 1.028 | 1.132 | **0.103** |
| `workflow-manager status 266 --workflow` | before | 0.059, 0.053, 0.064, 0.058, 0.051 | 0.058 | 0.051 | 0.064 | 0.013 |
| `workflow-manager status 266 --workflow` | after | 0.069, 0.059, 0.075, 0.071, 0.077 | 0.071 | 0.059 | 0.077 | 0.018 |

| command | before | after | delta |
|---|---|---|---|
| `cwf-manage validate` | 0.798 s | 1.036 s | **+0.238 s (+30%)** |
| `workflow-manager status` | 0.058 s | 0.071 s | **+0.013 s (+22%)** |

## Why the spread is recorded

A median over five runs cannot separate a real delta from noise on its own. For
`cwf-manage validate` the run-to-run spread is **0.115 s** before and 0.103 s
after, so an "after" median inside roughly ±0.06 s of 0.798 s would have said
nothing either way. The observed +0.238 s is about **2× the spread of either
sample**, which is what makes it readable as a real change rather than noise.

**Replicated at Pass 2**: an independent five-run measurement on the working
tree gave `1.139, 1.018, 1.073, 1.044, 1.050` — median **1.050 s**, spread
0.121 s. That is within 0.014 s of the recorded 1.036 s, so the breach holds
and is not an artefact of the original session. This replication was worth
taking rather than assuming: the *library-level* elapsed figure recorded
alongside it in `README.md` did **not** reproduce, and reversed direction on two
subsequent runs. The two measurements are consistent once you note they load
different callers — `validate` is dominated by `has_section`'s new whole-file
slurp, while the library sweep is dominated by the multi-field extraction path
the convergence made faster. Neither number generalises to "the library got
slower"; each names its caller.

## What the time is, and the argument for accepting it

NFR1 is **advisory**: a breach is recorded and argued, not gated.

- **This is not the library cost.** The comparison run (`README.md`, "Elapsed
  time, library-level") makes both passes over the same 2501-file corpus in the
  same process shape and measures 1.519 s → 2.276 s. That is the library change
  with process startup held constant.
- **Where it goes.** Three things were bought: `has_section` now reads the whole
  file where it used to stream and return at the first match; `fence_map` builds
  and returns a per-line state array where the old code carried a single boolean
  in a loop variable; and `PerlConventions` gained two checks that run per file
  (a `Pod::Checker` parse and the `line_model` row).
- **`has_section`'s slurp is a trade, not a necessity**, and this is where that
  matters. Fence state at line *i* depends only on lines 0..*i*, so the rule is a
  forward scan and *could* stream; what wants the whole list is `fence_map`'s
  lines-in/state-out shape. Accepted under R4-last. A later reader revisiting
  this number should know the streaming option was left on the table
  deliberately rather than ruled out.
- **What it bought.** The decoy defect is closed, the rule is written once
  instead of four times, and twelve historical documents whose `**Status**` was
  silently unreachable were found by the change that costs this 0.24 s.

A ~0.24 s addition to a command that already takes ~0.8 s and runs after a
workflow checkpoint commit is accepted. It is recorded so that if the corpus
grows and this becomes the wrong trade, the number to revisit and the option to
take (streaming `has_section`, at the cost of a second traversal shape in the
module) are both already written down.
