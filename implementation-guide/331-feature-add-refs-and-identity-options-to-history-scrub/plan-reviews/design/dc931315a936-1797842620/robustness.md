<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 331
     Window start: dc931315a9360188bd82ddf3382923925cef4006   Run key: dc931315a936-1797842620
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; Correct: confirmed in `cwf-privgrep` `redact` (an unnamed term becomes `<private>`). D2 now redacts the name and the address separately and removes any `<` or `>` the redaction puts in either, so `<private>` becomes `private`; the form check stays as the guard. A label is therefore written without angle brackets in an identity, a narrowing of "the term's label" the identity syntax forces; e- tests an unnamed term in a name and in an address.
- robustness-2: applied — important; Correct: as security-1, `verify` fails unless the index and `HEAD` hold the same acceptance record; e- stages an extra line to test it.
- robustness-3: applied — minor; Correct: D5 follows tag chains as `verify_roots` does (same as misalignment-1 and improvements-3).
- robustness-4: applied — minor; Useful: the stop is kept (fail closed) and its message and the header comment say why: the identity is not UTF-8, which this tool cannot redact, so the owner converts that history first. Decoding a declared `encoding` is left out: one more code path for a rare history (Simple).
- robustness-5: applied — minor; Correct: D1 uses one `for-each-ref --contains` call over the listed names (misalignment-2), which skips refs that do not peel to a commit and has no per-call exit codes to misread; a detached `HEAD` that names a non-commit stops the run.

Robustness review: design plan, Task 331 (`./implementation-guide/331-feature-add-refs-and-identity-options-to-history-scrub/c-design-plan.md`). First round on this file.

**What I checked.** The predecessor file is marked robustness, requirements phase. Both of its findings are applied here. D3 makes a detached `HEAD`'s commit a rewrite tip. D4 makes `verify` read the map strictly and fail when it is lost. I compared D1–D5 with these parts of `./.cwf/scripts/command-helpers/cwf-history-scrub`:
- `rewrite_clone`, lines 222–302
- `write_report`, 357–373
- `rewrite_commit` and `rewrite_tag`, 486–523
- `transform_text` and `transform_name`, 944–962
- `verify`, 1050–1100

I also read the scanner's `redact`, `scan_message`, `read_allow` and `tree_entries` in `./.cwf/scripts/command-helpers/cwf-privgrep`. The changeset and source-history inputs were not needed, and none of the gaps below is in a file I could not read.

**What is sound.** D1's stops fail closed, name only line numbers, and leave `verify`'s `fsck --unreachable` as the backstop for the prune. D3 narrows FR8 to commits and tags and gives its reason, and the reason holds against `rewrite_tree`'s per-path memo. D4's lost-file rule closes the hole that silently skipped checks.

## Findings

1. **The identity shape check in D2 stops any run that redacts a term without a named label.** `redact` in `cwf-privgrep` replaces an unnamed term with the literal `<private>` (line 801). D2 stops when a changed value fails `\A[^<>\n]*<[^<>\n]*>\z`. A redacted name gives `<private> <a@b>`, and a redacted email gives `Name <<private>>`. Both fail the check. So the most common redaction, the very thing `--identities` exists for, ends in "an identity would be rewritten to a malformed one". A named label that the owner wrote with `<` or `>` in it fails the same way.
   - Fix: in D2, redact the name part and the email part separately. Replace any `<` or `>` the redaction puts in a part with a safe spelling, or have the identity path pass the scanner an identity-safe default label. Keep the shape check after that as the guard.
   - Test: an e- case where an unnamed term sits in a name and in an email. Assert that the run succeeds and that `verify` passes.
   Grade: Correct, important

2. **The D5 identity scan reads the acceptance record from DEST's index, and `verify_acceptances` checks only the record at `HEAD`.** `scan_message` gets its acceptances through `read_allow(undef)`, which reads them with `ls-files` from the index (`tree_entries`, lines 421–431). The Constraints section says the index and `HEAD` agree "after the rewrite's `reset --hard`". That holds only for the `verify` that `rewrite` runs. A later standalone `verify` on a DEST whose index has a changed `.privgrep-allow` staged would honour unvouched acceptance lines for identities alone. `verify` would then report clean while a listed term is still in an identity. That is the same silent check-off that D4 closes for the report.
   - Fix: in D5, before the scan, fail `verify` unless the record in the index equals the one at `HEAD`, for example with `diff --cached --quiet HEAD -- .privgrep-allow`. Alternatively, run the scan against a temporary index built from `HEAD`.
   - Test: stage an extra acceptance line covering an identity finding in DEST's index, then run `verify` and assert that it fails.
   Grade: Correct, important

3. **D5 collects taggers only from the tag objects `for-each-ref` names directly, so a nested tag's tagger is never checked.** `rewrite_tag` rewrites the inner tag of a tag-of-a-tag through `rewrite_object`, so D2 does redact it. D5 never reads that tagger back, so a failure of D2 there goes unseen, and FR5's scan has a hole.
   - Fix: take tag objects from `rev-list --objects --all` filtered to type `tag`, since it lists every tag in a chain. Or follow each chain, as `verify_roots` does with `%tag_seen`.
   - Test: an annotated tag of an annotated tag whose inner tagger holds a term.
   Grade: Correct, minor

4. **Under `--identities`, D2 stops on any identity that is not UTF-8, with no way for the owner to proceed.** The stop applies to every value, changed or not. An older repository with commits that carry an `encoding ISO-8859-1` header has Latin-1 author names, and every such run stops with "cannot be read as text". The owner has no remedy short of rewriting ORIGIN by other means.
   - Fix: either decode a value in the commit's declared `encoding` before `clear_text`, or keep the stop and write it into the usage text and the stop message as a known limit. Then the owner learns why and what to do. Failing closed is correct; failing without saying why is not `Useful`.
   Grade: Useful, minor

5. **D1 step 3 does not say how `merge-base --is-ancestor` is read, or what a listed ref that is not a commit does.** `--is-ancestor` exits 0 for yes, 1 for no, and 128 on an error. A listed ref can name a tree or a blob, or an annotated tag of one, and that gives 128. If the call goes through `git_ok` or `git_read`, the run stops with "git merge-base failed" when it should try the next listed ref. If any non-zero exit is taken as "no", a real fault is hidden. D3's "names a commit" test also leaves a detached `HEAD` that names a non-commit undefined.
   - Fix: state that 1 means try the next ref, any other non-zero exit stops the run, and only listed refs that peel to commits are tried. State that a detached `HEAD` naming a non-commit stops the run.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 5
security: 2
summary: identity redaction labels like <private> fail the plan's own identity-shape check, so every redaction stops the run; a standalone verify honours unvouched index-staged acceptances for identities; nested tags, non-UTF-8 identities and merge-base exit codes are unhandled
```