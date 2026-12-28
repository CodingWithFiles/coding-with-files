<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 347
     Window start: 173eda916e88ea9e012c0b3765ca3cb0d6b5dcfe   Run key: 173eda916e88-1798455209
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; as best-practice-2 (Correct)
- misalignment-2: applied — minor; the header, the glossary entry and the two refusals are brought up to date (Correct)
- misalignment-3: applied — minor; the record is read by its one reader, and a record that does not parse refuses. The improvements lens notes that a bad line would hide the others; refusing on it answers that (Simple)
- misalignment-4: declined — minor; not real as a fault today: the module's one caller is the hook, its tests pass the root to `check`, and the hook runs the command from the same expression, so the two agree by construction; remains: a caller at another depth would be refused, which is the safe side (Correct)

# Misalignment review: Task 347, implementation-exec

I read the whole changeset, code and tests, and the alignment set. This is the first round, so there was no earlier report.

**State of the alignment set.** 18 entries, `dropped: 0`, `defects: 1`. The defect is that the `applies-when` of `central-template-pool` was cut short. The part that survives covers templates, per-type file selection and phase sets. The change touches none of these, so the cut does not affect the result.

## What was checked and found aligned

- **`docs/conventions/perl.md`**
  - New I/O goes through `CWF::IO`: `write_json`, `read_json`, `read_tty_line`, `confirm_typed`, `capture_cmd`, `encode_text`, `display`.
  - Lines are split with `split /^/`. There are no shell spawns, and only core modules are used.
- **`docs/conventions/git-path-output.md`**: every new git call that lists paths uses `-z` and splits on NUL. `_before_v22` moved from `diff --quiet` to `--name-only -z` correctly.
- **`.cwf/docs/conventions/hash-updates.md`**: every changed file that the manifest records has its entry refreshed in the same changeset. I checked that the entries are there. The digests themselves are for `cwf-manage validate`.
- **Reuse**
  - The message hash uses `git stripspace --strip-comments`, as `CWF::Seal` already does.
  - The note's path uses the established `rev-parse --path-format=absolute --git-path` form.
  - The new question kind extends the existing tap gate, so there is no second gate.
  - The wording has one source, `note_wording`. The duplicated `unvouched_why` was moved into `CWF::Privacy`.
  - The copied choice labels in `OwnerTap` follow that file's own precedent: a copy, with the reason stated and a test that pins it.
- **`docs/conventions/design-alignment.md`**
  - I searched for the removed options and for the scanner's `baseline` command. Outside `BACKLOG.md` entries and tests that assert the refusal, no live reference remains.
  - The preflight in `cwf-privacy-accept` resembles the one in `cwf-privacy-check`. That is two copies, and it predates this task, so I do not raise it.

## Findings

1. **A new cross-reference points the wrong way**

   `.cwf/docs/skills/security-review.md:621`, in "Putting an owner choice", says "a privacy finding of the scanner's (next section)". The section it means, "Putting a privacy finding to the owner", is at line 571, before this one. The next section is "Seal signing". An agent that follows the text lands on the wrong rules.

   `docs/conventions/cross-doc-references.md` asks for a markdown link for a reference within a file. Use `[Putting a privacy finding to the owner](#putting-a-privacy-finding-to-the-owner)`, as line 762 of the same file already does.

   Grade: Correct, minor

2. **Descriptions of the ledger and the record no longer match the code or the glossary**

   - `.cwf/lib/CWF/Privacy.pm:1400-1404`: the header of `acceptance_vouch` still says that lines match on id and glob. It also lists the commit check, the privacy step and `cwf-history-scrub` as the only users. The function now takes `whole => 1`, and `CWF::Seal` calls it twice that way (`Seal.pm:820` and `:839`). The option is explained only in the header of another function, `acceptance_additions`, which does not accept it.
   - `.cwf/docs/glossary.md:574`, "acceptance ledger": the implementation plan lists this entry as one to change, but it is unchanged. It names only the commit check as a reader of the ledger. The closure gate and the squash now read it too, by a stricter match.
   - The glossary now calls the record's second column "scope" (`id<TAB>scope<TAB>reason`). Two refusal texts, `Privacy.pm:1326` and `:1342`, and the comment at `:55` still say "glob". `:message:<hash>` is not a glob.

   The relevant source is `.cwf/docs/glossary.md`, which settles what a term means.

   Grade: Correct, minor

3. **`_unheld_accepts` parses the acceptance record itself instead of using its one reader**

   `.cwf/lib/CWF/Seal.pm:829-842` splits the record, strips `\n`, and keeps the lines that match `$ACCEPTANCE_LINE_RE`. `CWF::Privacy::acceptance_lines` already does this. Its header calls it "the one reader of the record's grammar", and the scanner, the history scrub and the accept command all use it.

   The two already differ. `acceptance_lines` strips `\r?\n`, so the scanner honours an entry that ends in CRLF. The new code skips that entry silently, because the pattern refuses `\r`. It also skips a malformed line, where the shared reader reports one.

   I found no way past the gate through this today, because `_added_accepts` refuses such a line separately. It is still a second grammar that can drift. Call `acceptance_lines` and treat its error as a refusal. `_added_accepts` is stricter on purpose and should stay as it is.

   Grade: Simple, minor

4. **`OwnerTap` finds the repository from the calling script's directory**

   `.cwf/lib/CWF/ToolCheck/Plugin/OwnerTap.pm:210` passes `"$FindBin::Bin/../../.."` as the work tree, and the module now loads `FindBin`. No other tool-check plugin does this. `CWF::Common` (`Common.pm:1805-1813`) records why library code resolves from `__FILE__`: `FindBin::Bin` is the entry script's directory, so a caller under `t/`, or at any other depth, gets a wrong path.

   Here it works only because the one live caller is in `.cwf/scripts/hooks/`. From anywhere else, `verdict` would look for the note outside the repository and refuse a valid question. Resolve it from `__FILE__`, or have the hook supply the root through the `$ctx` argument that plugins already receive. The same expression in `posttooluse-owner-tap` is fine, as that is a script.

   Grade: Correct, minor

None of these proposes removing or weakening a security control.

```cwf-review
state: findings
findings: 4
summary: a doc cross-reference to the privacy question section points the wrong way; ledger-matching descriptions are stale; the seal code parses the acceptance record itself instead of using the shared reader; the owner-question plugin locates the repository from the calling script's directory
```