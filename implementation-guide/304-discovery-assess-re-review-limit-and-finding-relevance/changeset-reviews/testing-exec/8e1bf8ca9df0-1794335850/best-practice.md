<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 304
     Window start: 8e1bf8ca9df0f54243ea24dc768b59cbe1784420   Run key: 8e1bf8ca9df0-1794335850
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

# Author Response

- best-practice-1: applied — `t/12-audit.t` adds a non-UTF-8 line, an assistant entry whose content is not a list, and a Bash call with a non-string command; each exits 3 and counts unreadable.
- best-practice-2: raised — it follows the module's existing exported `@FIX_EXCLUDE`/`$GRADE_RE` pattern; changing only this one would split the convention.
- best-practice-3: applied — `$NAME_RE` in `Analysis.pm` is shared by both collectors.

Best-practice review of the task 304 testing-exec changeset.

**What I checked.** The changeset's substantive code is `analysis/scripts/audit-judge-tools` (it now fails closed, walks transcripts with `list_transcripts`, and has wider write patterns), the shared `@NON_TOOL_PARTS` in `analysis/lib/Analysis.pm`, its use in `make-packets`, and the extended `analysis/t/12-audit.t`. The rest is records: the regenerated `analysis/data/judge-tool-audit.tsv`, the f-/g- phase files and `report.md`, plus a new untracked `refs-start.tsv`. All six source directories listed and opened. I read the Perl sources that apply in full: error-handling, testing-debugging, regular-expressions, command-line and io; modules.md I read through Grep. The golang and postgres sources do not apply because the diff has no Go or SQL. The claude-code and requirements sources do not apply either: no agent, skill, hook or requirements text changed.

**What conforms.**
- Failures now count against the audit and exit 3 instead of being skipped, as PBP 171/175 ask (`perl-best-practices/best-practice-analysis/error-handling.md`).
- The usage header now lists `--out`, so options and docs agree (PBP 190, `command-line.md`).
- The regexes anchor with `\A`/`\z` and the agent-id class is narrowed to hex (`regular-expressions.md` 149/150).
- Six of the new failure paths have negative tests (PBP 232, `testing-debugging.md`): a cut-off line, an empty transcript, a duplicated id, a missing transcript, a malformed map line, and a part type outside the list.

**Findings**

1. **Two claimed fail-closed paths have no test.** The f- round-3 record lists five conditions that "are counted, and any of them exits 3 (`analysis/t/12-audit.t`)". Two of them have no case in `t/12-audit.t`:
   - a line that is not valid UTF-8: the only unreadable-line case, `eee1`, is valid UTF-8 with cut-off JSON, so the decode branch is never reached;
   - an assistant entry whose `message.content` is not an array: the second `$c{unreadable}++` branch in `audit-judge-tools`.

   The last round's best-practice finding was that these fail-open paths were untested, so the record overstates what the tests cover. Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` (232 write tests that fail; 233 test the unlikely).

2. **The shared constant is a mutable package array.** `@NON_TOOL_PARTS` is an `our` array exported from `Analysis.pm`, and both the audit and `make-packets --collect` read it as an allow-list. Any importer can change it, and that would quietly widen the allow-list in the other script. It follows the module's existing `@FIX_EXCLUDE` / `$GRADE_RE` pattern, so this is low severity. A constant or an accessor sub would match the source. Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/modules.md` (225 never make variables part of a module's interface).

3. **The name check is still duplicated, and the copies now differ.** The record says the improvements-2 finding is fixed, but only the part-type list was shared. The audit's new `$NAME` is `[A-Za-z0-9_-]{1,64}`, while `make-packets` still checks inline with `[A-Za-z0-9_]{1,64}` (no `-`). So the two collectors now label the same odd part type differently: one names it, the other records `part:unnamed`. A single shared `qr//` would fix it. Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/regular-expressions.md` (164/165 build regexes from shared `qr//` pieces).

**Outside this lens (no cited source).** The changeset adds an untracked 754-line file at a doubled path: `/home/matt/repo/coding-with-files/implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/analysis/implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/analysis/refcheck/refs-start.tsv`. The shape suggests a relative output path resolved from the `analysis/` working directory. The g- record says the ref check used `analysis/data/refs-start.tsv`, so this file looks like a stray. It needs deleting, or committing on purpose, before the squash.

```cwf-review
state: findings
summary: the judge tool audit's new fail-closed handling is untested for non-UTF-8 lines and content-less assistant entries though the record says the tests cover them; the shared non-tool part list is an exported mutable array; the part-name check is still copied and now differs between the audit and the packet maker
```