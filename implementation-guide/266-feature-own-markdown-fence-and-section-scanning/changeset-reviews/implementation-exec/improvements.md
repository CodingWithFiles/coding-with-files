<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 266
     Reviewed the DOCUMENTATION half only: the changeset helper exited 2
     (cap exceeded, 1479 production lines > 1000) and code review is deferred.
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- one of the twelve repairs paired the wrong delimiters: APPLIED, and this is the finding of the run. VERIFIED against fence_map: task 123's c-design-plan.md had OPEN 86 / CLOSE 133, leaving 153-154 as an empty block and lines 134-152 - the quoted exec-phase prompt template - rendering as prose. The reviewer's reading of the author's structure (outer 86..154, inner 133/153) is the correct one: 154 sits immediately before a heading of the OUTER document, so it must be the outer closer. Corrected by hand to 86/154. The deeper point lands too - my byte-equality assertion is STRUCTURALLY blind to a delimiter changing role, because collapsing the runs erases exactly what changed - so the committed tool now also asks fence_map for its verdict on the result before writing. NOTE this directly contradicts the robustness reviewer's "I checked each of the twelve ... no orphaned delimiter"; the contradiction is what sent me to verify, and improvements was right
- comparison.md and README.md restate each other: APPLIED. comparison.md folded into README.md. The reviewer counted it accurately (~60 of 91 lines recoverable) and the argument is the one this task applies twice inside cwf-markdown-reader.md - a second copy is a rival source of truth, and a re-run that shifts a row count had two files to update with nothing to fail if the second was missed
- nfr1-before.md and nfr1-after.md could be one file: APPLIED, merged into nfr1.md with one table. The reviewer's reading of the Step-1 constraint is right: it is about WHEN the numbers are taken, not how many files hold them
- the fence rule is restated three more times in prose: APPLIED to the evidence files, which are the ones a later reader opens. README.md now points at the roster. f-'s Blockers section keeps a short statement because a dated exec record explaining why twelve files were edited needs to say what was wrong with them

## What I checked

This is the doc-scoped half of the changeset (21 files; 1479 production lines deferred), so I reviewed the exec-phase documents — `f-implementation-exec.md`, the four `evidence/*.md` files, and the twelve repaired historical task documents — against what the repo already owns. I grepped the fence/section surface (`.cwf/lib/CWF/MarkdownParser.pm`, `CWF/Validate/SectionRefs.pm`, `CWF/Backlog.pm`, `cwf-markdown-reader`), the scratch-guard helpers in `CWF::Common`, the roster doc at `.cwf/docs/reference/cwf-markdown-reader.md`, and the `evidence/` precedent set by tasks 257–259.

Several things I went looking for as duplication turned out to be reuse, and are worth naming so they are not re-chased: `Backlog::_build_fence_map` is deleted with its three call sites repointed and `SectionRefs::_blank_fenced_lines`' body is *moved* rather than retyped (`f-implementation-exec.md`, "Step 4-6"); `create_fence_fixtures` went into the existing `t/lib/CWFTest/Fixtures.pm`; `base_path_checked` is hosted in `CWF::Versioning` beside `read_config` rather than in a new module; and `/home/matt/repo/coding-with-files/implementation-guide/266-feature-own-markdown-fence-and-section-scanning/evidence/compare-run.pl:39-47` calls `CWF::Common::scratch_dir(266)` and `scratch_fail_hint` instead of re-deriving the guard triad, with `:51-56` stating exactly which guard `scratch_dir` does *not* supply. That is the reuse posture the lens asks for.

## Findings

**1. The historical-document repair re-derived a fence model instead of using the one this task ships — and one file is now wrong.**

`f-implementation-exec.md` records the repair as driven by a scratch `repair-nested-fences.pl` under its own model: *"intent is recoverable from the info string (a delimiter carrying one is always an opener; a bare one closes the innermost open block)"*, asserted safe by *"stripping every backtick/tilde run from both versions and requiring byte equality"*. That model is not the rule the same changeset canonises at `/home/matt/repo/coding-with-files/.cwf/docs/reference/cwf-markdown-reader.md#the-fence-rule-roster` ("closes on a run of the same character **at least as long as the opener**"), and the byte-equality assertion is by construction blind to a delimiter changing *role*, since stripping the runs erases exactly the thing that changed.

It went wrong in `/home/matt/repo/coding-with-files/implementation-guide/123-feature-add-security-review-subagent-to-plan-exec-skills/c-design-plan.md`. The delimiter lines are now:

```
86:````   107:  ```bash   109:  ```   133:````   153:```   154:```   176:```   188:```
```

Two *openers* were widened and no closer. Under the roster's rule, the bare 4-backtick run at 133 now closes the block opened at 86 — so lines 134–152, the quoted exec-phase prompt template, render as body prose (its `- \`findings:\`` items become a real list), and 153/154 become an empty code block. The author's structure was plainly outer `86…154` with inner pairs `107/109` and `133/153`; the correct repair is widening 86 and **154**, the same two-line cost. Compare the files the script got right, where opener and closer were both widened: task 13 `d-implementation.md` (97/130), task 24 `d-implementation.md` (89/110, 113/134), task 142 `f-implementation-exec.md` (103/139).

Nothing committed catches this: `**Status**` is reachable so `validate` is green, and the Step 12 comparison ran *after* the repair so both passes saw the same broken structure and reported 0 deltas. The reuse fix is to drive the check from `CWF::MarkdownParser::fence_map` (or `cwf-markdown-reader`, which `f-` itself calls the oracle) over each repaired file and assert delimiter *roles*, rather than a bespoke heuristic plus a role-blind byte assertion.

**2. `evidence/comparison.md` and `evidence/README.md` restate each other; the plan asked for one prose file.**

`d-`/`e-` specify "the driver and a **README**" under `evidence/`. The exec phase produced two prose files with a declared split (README table: `comparison.md` = "the run's result", README = method) that the files do not hold. Duplicated across both: the ten-row axis table (README's is identical to `comparison.md`'s bar a total row), the 2501-file corpus count with its "so an under-enumeration is visible rather than reading as 'no delta'" clause, the negative-control statement, the twelve-document repair narrative — each file re-derives the CommonMark inner-closer explanation independently — and the `5-templaterefs` lone-CR line-number note. Roughly 60 of `comparison.md`'s 91 lines are recoverable from README. Task 258 sets a workable precedent for a two-file split (`evidence/README.md` = method, `evidence/report.md` = result); either hold that line by cutting the result table and the repair narrative out of README, or fold `comparison.md` into README and ship one file.

**3. `nfr1-before.md` and `nfr1-after.md` could be one file.**

`nfr1-after.md` already tabulates *both* medians and *both* spreads in its comparison table, so the only content unique to `nfr1-before.md` (21 lines) is its five raw run times. Both files then independently argue the same point — "a median over five runs cannot separate a real delta from noise" — a sentence `d-implementation-plan.md` and `e-testing-plan.md` already carry as a directive; and "an advisory budget with no number is not a budget" appears verbatim in both `nfr1-before.md` and `evidence/README.md`. A single `nfr1.md` with one table (raw runs as rows) and one spread paragraph loses nothing. The Step-1 constraint is about *when the numbers are taken*, not how many files hold them — the file can be created at Step 1 and appended at Step 14.

**4. The fence rule is restated three more times in prose after this task gave it a single home.**

`.cwf/docs/reference/cwf-markdown-reader.md` now says in terms "**The rule, stated once, here**", and that enumerating it again "would make this hash-registered doc a rival source of truth". The changeset then re-derives the CommonMark explanation in `f-implementation-exec.md` ("Blockers Encountered"), in `evidence/README.md`, and again in `evidence/comparison.md`. Workflow documents are dated records, so this is weaker than a live-doc duplication — but the same phase already reduced "three in-code annotations to backticked `path.md#anchor` pointers", and the two evidence files are the ones a later reader opens. Applying the same treatment to them would be consistent and cost three lines.

```cwf-review
state: findings
summary: a repaired historical document had two openers widened and no closer, so a quoted block now renders as prose — the repair re-derived a fence model instead of using the parser this task ships; the two evidence prose files also restate each other's tables and narrative
```