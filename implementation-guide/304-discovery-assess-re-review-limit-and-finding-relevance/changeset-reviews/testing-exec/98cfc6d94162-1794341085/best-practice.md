<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 304
     Window start: 98cfc6d9416221e7647e67fcb9b976fd143a5833   Run key: 98cfc6d94162-1794341085
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

# Author Response

- best-practice-1: applied — `$HIDE` is `[\p{Cc}\p{Bidi_Control}\x{2028}\x{2029}]`, closing U+061C and, from the security notes, the line and paragraph separators.
- best-practice-2: applied — `t/12-audit.t` covers U+202E, U+061C and U+2028; `t/08-shared.t` tests `$NAME_RE` accepting a hyphenated name, the one check both collectors now use.

Analysis tests 145 pass; the audit re-run on the real transcripts is byte-identical.

Best-practice review of the task 304 testing-exec changeset, as it stands now.

**What I checked.** The diff contains:
- the deletion of the stray `refs-start.tsv` at the doubled path, which settles last round's out-of-lens note;
- a new shared `$NAME_RE` in `analysis/lib/Analysis.pm`, used by `audit-judge-tools` and `make-packets`;
- a new `$HIDE` class in `audit-judge-tools`, which flags and escapes control and bidi characters in listed Bash commands;
- a fail-closed branch for a Bash `command` that is missing or not a string;
- new cases in `analysis/t/12-audit.t`;
- the g- record update.

I listed all six source directories with Glob. The Perl sources apply, and I read `regular-expressions.md`, `testing-debugging.md` and `modules.md` in full. The golang and postgres sources do not apply because the diff has no Go or SQL. The claude-code and requirements sources do not apply because no agent, skill, hook or requirements text changed. The prior-round report names this lens, and I read it as context only.

**What conforms.**
- Last round's best-practice-1 is fixed. `abc3`, `abc4` and `abc5` cover a non-UTF-8 line, content that is not a list, and a command that is not a string. Each asserts exit 3 and one unreadable count (PBP 232, `testing-debugging.md`).
- Last round's best-practice-3 is fixed. `$NAME_RE` is one `qr//` shared by both collectors (PBP 164/165, `regular-expressions.md`), anchored with `\A`/`\z` (149/150).
- The new `$HIDE` substitution reads `$1` only inside a successful `s///e` (161).
- Exporting `$NAME_RE` as an `our` variable is the same pattern as best-practice-2 (`modules.md` 225). The author raised that one as matching the module's convention, so I do not number it again.

**Findings**

1. **`$HIDE` lists code points by hand where the intent is a Unicode category, and the list misses one.** The comment says the class is for "Controls and bidi overrides". The class spells out `\x00-\x1f\x7f-\x9f` plus `\x{200e}`, `\x{200f}`, `\x{202a}-\x{202e}` and `\x{2066}-\x{2069}`. `\p{Cc}` is exactly the first range, and `\p{Bidi_Control}` is the rest plus U+061C ARABIC LETTER MARK, which the hand-written list leaves out. So a command containing U+061C is neither flagged nor escaped. `[\p{Cc}\p{Bidi_Control}]` states the intent and closes the gap. The source's caution about ASCII-only intent does not apply here, because these are Unicode categories by nature. Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/regular-expressions.md` (157, prefer Unicode properties to enumerated classes).

2. **Two behaviour changes have no regression test.**
   - (a) The bidi half of `$HIDE` has no case. `abc6` and `abc7` exercise only CR and ESC, so a typo in the bidi ranges would pass the suite.
   - (b) The fix for last round's finding 3 changes what `make-packets` does: it now names a hyphenated part type or tool instead of recording `part:unnamed`. Neither `t/10-packets.t` nor `t/12-audit.t` has a hyphenated name, so the divergence that motivated the shared regex could come back without a test failing.

   Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` (233 test the unlikely, including control characters; 234 add the failing test before the fix).

```cwf-review
state: findings
summary: the judge Bash listing's hide-character class hand-lists controls and bidi marks instead of using the Unicode properties, and so misses the Arabic letter mark; the bidi half and the packet maker's newly admitted hyphenated names have no test
```