<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: requirements   Task: 299
     Plan revision: 3d049e47d7e4306e6f65cfb533680759c9b93ca0   Run key: 3d049e47d7e4-1791200459
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 validate strict with no repair path: applied — new FR7 (every report has a repair path); error-vs-warning raised to the owner as OD1.
- 2 FR7 vs legacy conversion: applied — FR8 now requires legacy fixtures still convert.
- 3 FR8 acceptance vacuous: applied — asserted on a file normalise changes; count = entries changed; sizes in bytes.
- 4 mutators rewrite untargeted entries: applied — new FR9 with acceptance.
- 5 probe gaps and loose acceptance: applied — probe extended (", \, multi-line, EOF line, leading -, non-ASCII); byte-equality; exercised via the prescribed command form in a test.
- 6 FR5 outcome unpinned: applied — test asserts whichever branch design picks, with per-branch assertions.
- 7 NFR1 baseline missing: applied — measured 0.17 s; bound stated as < 1 s.
- 8 titles have no file route: applied — recorded in Measured State as a site for design.

I checked the requirements against the code they constrain: `.cwf/scripts/command-helpers/backlog-manager` (`cmd_add`, `cmd_validate`, `_canonicalise_entry_inplace`, `_normalise_one`), `.cwf/lib/CWF/Backlog.pm` (`serialize_tree`, `write_tree`, and parser blank-trimming at :365-368) and `t/backlog-roundtrip-live.t`. Most FRs are testable and the baseline evidence is good. The robustness gaps are below.

1. **FR6 has no repair path, so a failing `validate` can be a dead end.** FR6 makes `validate` fail on any file that does not round-trip. That includes files that are clean today but were hand-edited, such as the plan's own blank-line-after-`###` probe. FR7 then fixes `normalise` so it only rewrites when legacy patterns are present (`$changed` is only set there). On the blank-line file, `normalise` would report "already canonical" while `validate` fails, and nothing in the tool fixes it. This matters because `validate` runs before commits for adopters. Add a requirement plus acceptance: every round-trip failure `validate` reports has a tool-provided fix (for example `normalise` rewrites to canonical form, showing a diff), or the message states the exact edit. Also, an adopter whose existing file now fails needs a defined upgrade outcome. Per the "guide, don't hamstring" stance, whether the new check starts as error or warning is a decision for the owner to make explicitly.

2. **FR7 conflicts with the legacy conversion `normalise` exists to do.** "Never moves body prose into metadata" and the legacy `**Key**: value` promotion match the same lines (`_canonicalise_entry_inplace`, :559). The plan doesn't say what happens to a real legacy-format file: still converted (then how is it told apart from prose like `**Repro**:`?) or conversion retired. Add an edge-case acceptance for legacy input, or state explicitly that conversion is dropped.

3. **FR8's acceptance can't be reached.** It requires equal before/after figures "on a file it would not change". But on that path `_normalise_one` prints "already canonical" and returns before printing any sizes (:642-645), and FR7 requires exactly that. As written, FR8 passes without testing anything. Restate it against a file that *does* change: both figures are in the same unit (bytes) and "after" matches the written file's size. Also add an AC that the reported entry count is the number of entries changed, which the baseline shows is wrong (336 = all entries).

4. **NFR5 has no AC, and a current violation sits outside every FR.** The parser trims blank lines in every entry (Backlog.pm:367-368). `write_tree`'s check compares canonical to canonical, so it can't see changes to the original bytes. So `add`, `modify`, `delete` or `retire` run on a non-canonical file silently rewrite entries they didn't target. That is exactly what NFR5 forbids, yet no FR or AC covers it. Add an FR plus acceptance: a mutator run on a file that fails the round-trip either refuses (naming file and line) or leaves untargeted entries byte-identical. Test it with the blank-line probe file plus an `add`.

5. **The FR1 probe misses key hostile classes, and the acceptance is loosely worded.** The probe has no `"`, `\`, newline (commit messages and bodies are multi-line), leading `-` (option injection via `--title`) or non-ASCII. `"` matters most, because three of the sites are double-quoted `-m "…"`. Add these characters to the probe. Separately, "no `A`, `B` … appears" contradicts "recorded verbatim", because the verbatim probe itself contains `A` and `B`. State the acceptance as byte-equality between the artefact and the probe. Also say how a model-followed template "surface" is exercised: by running the exact command form the template prescribes in a test, not by a live model run. Otherwise AC1 can't be checked deterministically.

6. **FR5 allows two outcomes and doesn't pin either.** "A defined, tested outcome" can't be checked until design picks one. Require that whichever branch is chosen, the test asserts it. If accept: the stored entry round-trips and the body text is preserved. If refuse: the message contains the body line number and the fix, and the file is unchanged. NFR2 (every refusal names file and line) also covers the `modify`/`delete`/`retire` refusals through the shared `write_tree` message, but no AC checks those. Add one.

7. **NFR1 has no baseline figure.** "At most 1 s longer than at baseline" needs a measured baseline in § Measured State at Baseline, which records none.

8. **Titles have no free-text route.** FR1 covers backlog titles, but `--title` is argv-only, and NFR3's "reuse `--body-file`" doesn't cover it. Flag this so design doesn't miss it: the title needs either a route that avoids the shell or an explicit argument for why argv is safe there.

```cwf-review
state: findings
summary: validate made strict with no repair path (normalise reports canonical on a non-round-tripping file); FR7 contradicts legacy conversion; FR8 acceptance is vacuous; mutators silently rewrite untargeted entries with no AC; FR1 probe omits double quote, backslash, newline, leading dash
```