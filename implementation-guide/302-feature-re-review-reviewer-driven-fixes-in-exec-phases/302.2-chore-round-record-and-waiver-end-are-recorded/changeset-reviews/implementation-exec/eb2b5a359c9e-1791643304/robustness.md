<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 302.2
     Review anchor: eb2b5a359c9e605c308b684b014b2c11096a98cd   Run key: eb2b5a359c9e-1791643304
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Robustness review: Task 302.2 implementation-exec changeset

**What I checked.** I read the whole changeset. For context I also read the surrounding code in `.cwf/scripts/command-helpers/review-report-preserve` (lens loop and staging block), `.cwf/lib/CWF/ReportPreserve.pm` (`_in_run_dir`, `_write_once`, `preserve_lens`), `.cwf/lib/CWF/TaskState.pm` (`code_review_disposition_set`/`clear`, `_disposition_locate`, `reviewers_launched_get`, `_collect_review_states`, `_read_lines`), `CWF::Common::read_regular`, `CWF::SecurityReview::classify_dir`, and the "On resume" and "Preserving the reports" sections of `.cwf/docs/skills/security-review.md`.

**What is sound.** The readers fail closed throughout:
- **Run-directory listing:** `phase_round_records` returns the empty list only when the directory is genuinely absent (ENOENT). A symlink or a refused walk is `enumeration-failed`.
- **Reading a `round` file:** `round_record_read` validates the key before forming any path, walks without following symlinks, refuses symlinks and non-regular files, caps size at 4096 octets, and checks the whole grammar before the digest.
- **Digest identity:** the identity comes from the path, never from the file.
- **Run key:** two `Run key:` lines, or an empty one, read as unreadable, never as absent.
- **Shared writer:** `_write_once` keeps the existing no-overwrite rule and removes a file that fails its length check.
- **Waiver route:**
  - It requires the artefact, and refuses no record, two records, or a record whose window differs from the `# breach` window, naming the recovery.
  - Waivers written before this task still parse.
  - `--clear` never touches a waiver, and the resume comparison is field-based, so the new suffix breaks no consumer.
- **Mask:** duplicated headings, two plan blocks, two exec run keys and an unclosed fence all leave lines unmasked, so the hash differs and the later gate refuses rather than choosing one.
- **Missing inputs:** a missing masked hash or end produces a named refusal; nothing is invented.

**Findings**

1. **A round can be staged claiming `findings` for a lens whose report never reached the index.** This breaks the invariant the diff states itself.
   - The `$refused` check that skips the round ("A round must not claim `findings` for a lens whose report is not committed", review-report-preserve diff ~L1467–1471) runs before staging.
   - The round is then written and added together with the lens reports in one `git add` (diff ~L1503–1504), and its index check (~L1522–1534) is independent of the lenses'.
   - So if a lens report fails as `not-staged` or `stage-failed` while the `round` file stages, you get a staged, verifying round recording `lens <x> findings` and no committed report. A `.gitignore` pattern matching `*.md` but not `round` is the realistic trigger.
   - Exit 3 does signal the failure. But the re-run recovery cannot clear a `.gitignore` cause, and a checkpoint taken anyway commits a round whose own invariant is false.
   - Fix: write and stage the round only after the lens staging has verified (a second, round-only add), or mark it `not recorded (lens-refused)` and leave it unstaged when any lens fails staging.

2. **Every `destination-exists` is reported as `round-diverged`, which misnames a tamper signal.**
   - `preserve_round` (ReportPreserve diff ~L507) maps every `destination-exists` to `round-diverged`. That includes `_write_once`'s "is a symlink" and "exists and could not be read" cases.
   - review-report-preserve (~L1488) then appends "this round already recorded a different verdict; run a new round".
   - A symlink planted at the round path is a provenance problem, not a verdict divergence. The appended advice sends the operator to re-review rather than to the owner, which is how the `source-untrusted` case is handled.
   - Fix: map only the "holds different bytes" case to `round-diverged`.
   - Related, minor: a `compose_round` failure is reported under `write-failed` (~L1483), a cause whose meaning is I/O.

3. **The mask can hash differently depending on whether it is given bytes or characters (advisory; this fails closed).**
   - `review_record_masked` decides blank lines and heading tails with `\s` (`/\A\s*\z/`, `Review\s*\z`), with no `/a` flag.
   - On a byte string `\s` matches only ASCII whitespace. On a character string it also matches U+00A0, U+0085, U+2028 and similar.
   - `plan-mechanical-check` hashes raw octets (diff ~L1368–1369). The POD invites character input ("the content encoded first when it is characters"), and the 302.4 gate is described as calling the same function.
   - A line holding only a no-break space would then mask differently on the two sides, causing a false refusal.
   - Fix: add `/a` to those whitespace regexes, or normalise to octets on entry, so the function is independent of representation.

```cwf-review
state: findings
summary: the round file is staged with the lens reports in one add, so a lens that fails to stage (e.g. gitignored) leaves a committed round claiming findings with no report; symlinked round occupants mislabelled round-diverged; mask whitespace matching differs for bytes vs characters
```