<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 299
     Plan revision: a7a6c72621382b77138525edc6cb30ee8ac9e510   Run key: a7a6c7262138-1791200872
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 stale reused scratch files: applied — inputs are one-shot (helpers unlink on success; git -F templates `&& rm -f`).
- 2 normalise advice dead-ends on CRLF/BOM/errors: applied — GLOBAL-003 and mutator refusal only on a fully clean parse; otherwise the blocking rule is reported.
- 3 missing file misreported, empty values: applied — existence tested first; empty/whitespace-only values refused for every key.
- 4 add checks keys only: applied — title and every (key, value) pair must round-trip, else refused naming the field.
- 5 eager resolution before help/dispatch: applied — resolved after dispatch and --help, per subcommand key set.

I checked the design against `backlog-manager` (`assert_structure`, `parse_args`, `cmd_add`, `_canonicalise_entry_inplace`, `_normalise_one`), `CWF::Backlog` (`_check_and_split`, `parse_tree_string`, `METADATA_KEY_RE`), `CWF::Common` (`scratch_parent`, `path_contained`), `cwf-checkpoint-commit`'s argv handling and `template-copier-v2.1`'s `--description` parse. The predecessor's robustness marker is correct. Its findings 3–8 are carried through by FR8/FR9, D3, D6 and D7. Finding 1 (no repair path) is only partly closed: see item 2. I did not read the supplied source-history artefacts. None of the findings below depends on how those files got to their current state.

1. **Fixed scratch file names will leave a stale-message failure mode (D4, D1, D3).** `why.txt`, `commit-msg.txt` and `description.txt` are reused on every phase and every task step, and the helpers only read them. If the model's Write is skipped, fails, or goes to another directory, the helper silently uses the previous phase's text. That means a wrong checkpoint message, or a squash commit on the task branch carrying an old message. There is a second route to the same outcome: the Write tool can refuse to overwrite an existing file that has not been read in this session (for example after a new session or compaction). A model that sees that refusal and carries on also lands on the stale file. **Fix:**
   - make each file one-shot: the consuming helper unlinks it after a successful run;
   - the `git commit -F` templates delete their file after the commit;
   - add a test that a second run with no fresh Write fails with "cannot read".

2. **GLOBAL-003's "run `backlog-manager normalise`" repair advice can be a dead end (D5, D6).**
   - `_normalise_one` dies when the parse returns any error, and GLOBAL-001 (BOM or CRLF) and GLOBAL-002 are among them.
   - It also dies on any post-canonicalisation validate error or AC5c failure.
   - `_check_and_split` keeps `\r` in `_source_lines`, so on a CRLF file `canonical_diff` may also be defined. In that case both validate and the new mutator check in `assert_structure` would send the user to `normalise`, which then refuses.

   D5 suppresses GLOBAL-003 only on structure errors. **Fix:**
   - emit GLOBAL-003, and the mutator canonical refusal, only when the parse produced no errors at all, which is normalise's own precondition. Otherwise name the blocking rule instead.
   - add a test: a CRLF file gives GLOBAL-001 alone and a mutator refusal that names GLOBAL-001, not normalise.

3. **`read_free_text_file` gives the wrong cause for a missing file, and does not handle empty values (D2).**
   - Step 1 runs `path_contained`, which returns 0 for a nonexistent path. The commonest real failure (forgot to Write, or wrong directory) would then be reported as "not under the CwF scratch directory or the repository". That contradicts D2's own "dies naming the cause". **Fix:** check existence first, or make the containment message distinguish an unresolvable path.
   - After the trailing-newline strip, an empty or whitespace-only file gives `""`. `cmd_add` checks only `defined`, so an empty `--title-file` gives an empty title, and an empty `--message-file` gives an empty why-message. The inline `--description=(.+)` already rejects empty input, so the file form would be weaker. **Fix:** refuse an empty value for every single-line key and for the message. State whether an empty `--body-file` is allowed, and test both.

4. **D7's acceptance check is too narrow: "the supplied metadata keys unchanged" does not cover values or title.** The parser can trim trailing whitespace in a value. It can also read a title differently from what was supplied: leading/trailing whitespace, or a `~~`-struck title that reads as inactive. `write_tree`'s backstop compares canonical with canonical, so it will not see either. **Fix:** require the parsed entry's title and every metadata (key, value) pair to equal the supplied ones, and refuse with the field name otherwise. Add a test with a trailing-space `--status` value.

5. **Minor: D3's `parse_args` file resolution runs before subcommand dispatch and `--help`.** An unreadable `--note-file` on `add`, or alongside `--help`, dies before the subcommand can ignore it or print usage. **Fix:** resolve only the keys the subcommand uses (via `%FREE_TEXT_KEYS` per subcommand), or document that the eager refusal is intended.

```cwf-review
state: findings
summary: fixed reused scratch filenames let a skipped Write silently commit a stale message; normalise repair advice dead-ends on CRLF/BOM or other errors; missing file misreported as containment failure and empty values accepted; add verifies only metadata keys, not values or title
```