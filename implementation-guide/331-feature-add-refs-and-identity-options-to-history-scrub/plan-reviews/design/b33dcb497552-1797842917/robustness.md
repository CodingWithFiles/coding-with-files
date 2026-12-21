<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 331
     Window start: b33dcb4975523096ed1207c84faefe4a7972b150   Run key: b33dcb497552-1797842917
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; Efficient: the memo is keyed on the name and on the address separately, so scanner runs scale with distinct people, not commits, and D2's NFR1 note holds.
- robustness-2: declined — minor; Useful: an in-token identity term already fails closed in `verify`, and DEST is a disposable clone, so the cost is one wasted run. An early stop would need a second identity scan on the bare mirror clone, which has no index for `message` mode's acceptance record, so it is new code, not reuse.
- robustness-3: applied — minor; Correct: a value holding `\n` stops D2 and fails D5, and D5 writes each value as `i:<value>`, so no line can match the scissors marker.
- robustness-4: applied — minor; Correct: the scan file is removed on every exit path (cleanup in an `eval` guard around the scan), so a failing `verify` leaves no list of offending values behind.
- robustness-5: applied — minor; Efficient: FILE is read and its lines syntax-checked in option handling, before the clone (exit 2); the checks against the clone's refs stay after it.

- step-back: no — round 2's findings are all on D1 and D5's edges (error text, walk reuse, scan framing, cleanup, memo key); the architecture (extend in place, prune the clone, `fix_clear` for identities, a `message`-mode scan in `verify`) drew none, so the design stands and these are fixed in place; reversal: none

I reviewed the design plan for robustness: `./implementation-guide/331-feature-add-refs-and-identity-options-to-history-scrub/c-design-plan.md`. This is the second round on this file.

**Prior reports.** Both prior reports are marked robustness. All five of last round's design findings are in the current file:
- D2 redacts the name and the address separately and removes the angle brackets.
- D5 step 1 checks that the index and `HEAD` hold the same acceptance record.
- D5 follows tag chains.
- The non-UTF-8 stop says why it stops.
- D1 uses `--contains` and stops on a detached `HEAD` that names a non-commit.

The two requirements-phase findings are also in place: D3 makes a detached `HEAD` a rewrite tip, and D4 makes a lost map fail `verify`.

**What I compared it with.**
- In `./.cwf/scripts/command-helpers/cwf-history-scrub`: `rewrite_clone`, `write_report`, `note` kinds, `rewrite_object`, `rewrite_commit`, `rewrite_tag`, `transform_text`, `transform_name`, `verify`, `verify_roots`.
- In `./.cwf/lib/CWF/Privacy.pm`: `scan` and `fix_clear`.
- In `./.cwf/scripts/command-helpers/cwf-privgrep`: `matches`, `whole_token`, `$WORD`, `redact`, `scan_message`, `$SCISSORS`, `scan_history`.

The two source-history inputs refused for path shape did not hold anything I needed; I read those files directly.

**What is sound.**
- D1's stops fail closed, and the prune reuses the existing transaction and gc.
- D3 relies on `rev-list --objects --all` including `HEAD` and every tag in a chain, and it does.
- D4's strict reads match every report kind the tool writes today.
- D5 step 1's exit-code handling is explicit.

## Findings

1. **D2's identity memo is keyed on the whole header value, time and zone included, so it almost never hits.**
   - `transform_identity($value)` is "memoised per distinct value". The value is the full `author`/`committer`/`tagger` header, and its `<rest>` holds the timestamp. Nearly every commit's identities are therefore distinct.
   - `fix_clear` starts one scanner process per call (`Privacy.pm` `scan` → `_run`). That gives about four scanner runs per commit (name and address, for author and committer), on top of the one `transform_text` already costs for the message. That is roughly five times today's scanner runs.
   - It also contradicts D2's own NFR1 cost note ("typically a handful of values per repository").
   - Fix: memoise on the name and on the address separately, or on the value without `<rest>`. Since `<rest>` is kept byte for byte, the result is the same.
   Grade: Efficient, important

2. **An identity finding the redaction cannot fix is caught only by `verify`, after the whole rewrite.**
   - `redact` replaces whole-token terms only. A term inside a token is a finding of kind `ambiguous`, which is left in place. With `$WORD` = `A-Za-z0-9`, a typical case is a surname inside an email's local part (`jsmith@…` with the listed term `smith`).
   - The FR5d pre-scan (`scan_history`) never reads identity headers. So such a run rewrites everything, then fails in D5.
   - Text gets an early stop ("nothing was rewritten", with what the owner can do); identities get no such stop.
   - Fix: under `--identities`, run D5's collect-and-scan on the clone before rewriting. Stop on any finding not of kind `clear`, with the same "fix in ORIGIN, or accept it" message. This reuses the D5 code, so no new code path.
   Grade: Useful, minor

3. **D5's single `message`-mode scan can be cut short or misnumbered by crafted identity values.**
   - `scan_message` deletes everything from a two-line git scissors marker to the end of the file (`$SCISSORS`). That marker is a line like `# ------------------------ >8 ------------------------` followed by a `Do not modify or remove the line above.` line.
   - Two unchanged identity values with no `<…>` can be exactly those lines. D2 leaves values with no `<…>` as they are when the redaction does not change them, and sorted, the two lines sit next to each other. Every value after them is then silently not scanned, so `verify` passes without checking them.
   - A header continuation line also puts a `\n` inside a value. `split_headers` joins those lines, so the value spans two lines, and "line number names its value" breaks.
   - Fix: fail D5 (and stop D2) on any value containing `\n`. Write each line with a two-character prefix, such as `i:`, so that no line can match the scissors pattern; the `:` is a token boundary, so term matching is unchanged.
   - Test: an e- case with a commit pair carrying the two scissors lines as identities, then a later identity that holds a term.
   Grade: Correct, minor

4. **D5's temporary file makes `verify` write into DEST, and the plan does not say it is removed on every exit path.**
   - If the scanner faults or the process dies after `write_bytes`, the file of identity values stays in `DEST/.git/cwf-history-scrub/`. When `verify` is failing, that file is exactly the list of values that still hold terms.
   - `verify` also stops working on a DEST its runner cannot write to, though it only reads today.
   - Fix: say that the file is removed on every path (an `eval` with cleanup, or an `END`-safe guard). Or write it to the per-user scratch directory instead of DEST.
   Grade: Correct, minor

5. **D1 reads and checks FILE only after the mirror clone.**
   - An unreadable FILE, or a line that does not begin `refs/` or fails `check-ref-format`, can be found without the clone. As planned, each such error costs a full clone first.
   - Fix: read FILE and run step 1's syntax checks in option handling, before the clone, as exit 2. Keep the checks against the clone's refs (step 2 onward) after it.
   Grade: Efficient, minor

```cwf-review
state: findings
findings: 5
summary: the identity redaction memo is keyed on the header value including its timestamp, so it starts about four scanner processes per commit; in-token identity terms are caught only by verify after the full rewrite; a scissors line or newline in an identity can silently cut the verify identity scan; verify's temporary file has no cleanup on failure; the refs file is checked only after the clone
```