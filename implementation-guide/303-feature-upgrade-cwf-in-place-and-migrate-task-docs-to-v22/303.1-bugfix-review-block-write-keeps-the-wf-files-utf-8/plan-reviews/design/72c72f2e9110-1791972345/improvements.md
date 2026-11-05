<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 303.1
     Window start: 72c72f2e911013ca3ca145899ea71bcf13105f72   Run key: 72c72f2e9110-1791972345
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Improvements review: design plan for 303.1, round 8 (amendments A1–A10)**

**Inputs.** I read three files in full: `c-design-plan.md`, `a-task-plan.md` and `b-requirements-plan.md`. I read `site-inventory.md` in part (rows 135/154/177, §8 Pod::Text, §9 notes, the File::Temp counts) and took the changeset whole. The changeset's diffs touch only planning `.md` files (c-, d-, site-inventory, and parent 303's a- and b-), so there were no code paths to apply a code rubric to. `prior_round_lens_review` was not supplied because the previous round had no findings for this lens. The subject here is A1–A10. A10's split is owner-owned and I have not assessed it.

I checked these against the codebase myself:
- pod2usage is called in 7 scripts, 24 lines in all, and 5 of those scripts have non-ASCII POD with `=encoding`.
- File::Temp in shipped code is used at `Versioning.pm:299`, `ArtefactHelpers.pm:178`, `cwf-manage:19` and `cwf-apply-artefacts:907`.
- File::Temp in `t/`: 147 files, with 708 `tempdir(`, 39 `->newdir`, 24 `tempfile(` and 20 `File::Temp->new`.
- `tool-check-seed:251-286` is the exclusive write.

**Findings**

1. **A3 `temp_dir`: rewrites about 147 test files to wrap a call that does no content I/O (R3).** As written ("tests" among its users), A3 sends the roughly 750 `tempdir`/`newdir` calls in `t/` through a new `CWF::IO::temp_dir`, because D1 counts all of File::Temp as an I/O primitive. Creating a directory reads and writes no text and involves no encoding, so the guard gains nothing from it.
   - **Alternative**, named by the inventory itself (§9, line 963): `io_boundary` matches only the File::Temp forms that return a handle (`File::Temp->new`, `tempfile`) and leaves `tempdir`/`newdir` alone.
   - With that, `temp_dir` is not needed. `temp_file` can go too: its roughly 44 users, and `cwf-apply-artefacts:907`, become a `tempdir` plus `write_bytes`, which is also the inventory's suggestion at row 137.
   - AC7's seeded File::Temp bypass still fails under this.
   - **Trade-off:** the guard's list of primitives has one carve-out to explain. Against that, A3 as written means about 147 file edits now plus a wrapper to maintain. A3 should say which way it goes, because "tests" currently implies the expensive one.

2. **A3 `write_bytes(..., exclusive => 1)`: widens the shared writer for one caller whose failure handling it cannot express.** `tool-check-seed:265-279` needs EEXIST to be told apart from other `link()` failures: EEXIST maps to `EXIT_ALREADY` ("already armed"), anything else to `EXIT_REFUSED`. `write_bytes` dies with only a message, so the caller would have to parse that message or lose the distinction. Either the shared writer's contract grows, or behaviour drifts.
   - **Alternative:** keep `atomic_write`'s exclusive branch as a named `%IO_BYTES_EXEMPT` site, as D7 already does for the two lock sites. The non-exclusive branch moves to `write_bytes`.
   - **Trade-off:** one more exempt entry, against a mode and an error channel in the core writer that only one caller uses. If the owner prefers the mode, A3 has to say how EEXIST reaches the caller.

3. **A5: makes `raw_handle` around all 24 pod2usage calls unconditional, on a premise the inventory had not verified.** A5 states as fact that "Pod::Text 3.18 does not honour the output layer". The inventory (§8, line 578) says this was from memory and not checked, and its own recollection points the other way: 3.x/4.x print characters, which an `:encoding(UTF-8)` handle would encode correctly. D4's order was to verify first and add the wrapper only if verification fails; A5 reverses that.
   - **Two smaller options:**
     - (a) Keep D4's order: run the 5.20 check, then add the wrapper only if it fails.
     - (b) If the owner wants insurance regardless, export one `pod_usage(...)`, which runs pod2usage on a raw handle, instead of a general callback `raw_handle($fh, $code)` wrapped around 24 call lines. Each call site then only changes its name, and the 3 existing `binmode :raw`-before-pod2usage sites (inventory row 154) are deleted.
   - **Trade-off:** (b) means a single-purpose export instead of a general one. Nothing else needs the general one.

A1, A2, A4, A6, A7, A8 and A9 add nothing removable. Each one corrects a count, uses an existing mechanism (block-form exec, the existing hook handling for malformed input), or keeps today's output (A8 `->ascii`). `read_stdin_line` is a one-site function, but exempting that site would mislabel text as bytes, so it stays.

```cwf-review
state: findings
summary: the new temp-dir wrapper makes about 147 test files change for directory creation that has no encoding; the exclusive write mode widens the shared writer for one caller that needs an already-exists outcome it cannot report; the POD-output wrapper is made unconditional on a claim the inventory left unverified
```