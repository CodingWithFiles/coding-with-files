<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Plan type: design   Task: 275.3
     Plan revision: 700cd009201c6dcb8cf8f5784d9be7cf2c3bfe83   Run key: 700cd009201c-1789632073
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- 1, the write refusal depends on each caller: applied. `write_tree` croaks on a tree marked `_structure_invalid`, with a direct test; the per-writer assertions stay for their messages.
- 2, GLOBAL-002 is not mentioned: applied. It is kept and runs on the raw heading line before `heading_of` trims, with a trailing-control-character fixture.
- 3, the shifts are not stated as fence-aware: applied. D11 shifts only unfenced lines, and D14 records the exact rewritten line numbers, normalises prefixes only there, and compares every other line byte for byte. D15 no longer shifts body lines at all (improvements 1), so the point is moot there.

Security review, round 2, of `/home/matt/repo/coding-with-files/implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/c-design-plan.md`.

The round-1 security report's marker names this lens. All three round-1 findings have been applied in the current file:
- D5 now makes the round undecidable, and AC5a tests `closure_refusal`.
- The D6 terminator is wider and covers empty-title lines.
- `anchor_get` in scalar context now croaks.

D1–D10 raise nothing new. D12's messages carry no heading text, D13 accepts a task number only through `CWF::TaskPath::validate` (and fails closed to a stray error), `retire` checks both trees, and D14 quotes the script's text in `f-`. For D11–D15 I checked `.cwf/lib/CWF/Backlog.pm` (`_check_heading_control`, `_parse_tree`) and `.cwf/scripts/command-helpers/backlog-manager` (the `write_tree` callers, `cmd_list`). Three findings.

**1. D12's write refusal depends on each caller remembering to check (a pattern risk).** D12 says a tree with structure errors is "refused as a write source". But the refusal lives in `assert_backlog_structure` and `assert_changelog_structure`, which each writer in `backlog-manager` has to call. `write_tree` itself does not refuse.
- After D12, such a tree silently loses content: "subsequent lines up to the next entry heading go nowhere".
- `write_tree` is exported, and the module's own POD example (`Backlog.pm:845-850`) parses and writes with no check. Any future writer that skips the check would delete the lines after a stray heading from `BACKLOG.md` or `CHANGELOG.md` without a warning.
- `cmd_list` (`backlog-manager:242`) already ignores `$g_errs`, so the read side hides the loss as well.
- **Fix:** make `write_tree` croak when the tree carries `_structure_errors`, so the refusal holds by construction. Keep the per-writer checks for their on-disk messages, and add a test that calls `write_tree` directly with a bad tree.

**2. D12 drops the GLOBAL-002 control-character check without saying so.** Today `_parse_tree` runs `_check_heading_control` on the heading text it captures (`Backlog.pm:233`, `:253`). D12 replaces that recognition with `heading_of`, which trims the title and the closing `#` run, and never mentions GLOBAL-002.
- If the check is kept but run on the trimmed title, a control character at the end of a heading can be trimmed away before the check sees it. Whether that happens depends on the pattern's `/a` whitespace class. If the check is lost entirely, the input-handling check goes with it.
- **Fix:** state in D12 that GLOBAL-002 is kept, run it on the raw heading line minus its line terminator (not on the trimmed title), and add a D8 or AC fixture with a control character in the title.

**3. D11, D14 and D15 don't say their level-shift skips fenced lines, and D14's first check would not catch it if it didn't.** D14 finds strays with "a fence-aware scan". But neither D11's shift of headings inside a stray's region nor D15's two-level shift is stated as unfenced-only. A `# comment` line inside a code block in an entry would be rewritten.
- D14's check 1 compares lines "with the rewritten `#` prefixes normalised", so it would not notice that change. This one check is the evidence the one-off rewrite of two committed files rests on.
- **Fix:** state that D11's and D15's shifts apply only to lines where `fence_map` is 0. Also have check 1 compare fenced lines byte for byte, normalising prefixes only on unfenced heading lines.

```cwf-review
state: findings
summary: D12's refusal to write a damaged backlog tree must be called by each writer, and write_tree itself does not refuse, so a writer that skips it silently deletes content; D12 does not say it keeps the GLOBAL-002 control-character check on raw heading text; the D11/D15 level-shift is not stated as skipping code blocks, and D14's content check normalises # prefixes, so it would not catch rewritten lines inside a fence
```