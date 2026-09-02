# Own markdown fence and section scanning - Requirements
**Task**: 266 (feature)

## Task Reference
- **Task ID**: internal-266
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/266-own-markdown-fence-and-section-scanning
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define what a single correct markdown fence rule must do, and how a convergence of the
tree's fence-deciding sites onto it is judged safe to land.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Core Features
- **FR1 — One fence rule, with one definition.** Whether a given line of a markdown file
  is inside a fenced code block is decided by a single rule defined in one place. That
  definition covers, and states, all of:
  - a closing fence uses the same character as its opening fence and is at least as long;
  - tilde fences count, and a backtick fence's info string may not contain a backtick;
  - an opening fence may be indented up to three spaces (four is an indented code block);
  - a trailing non-ASCII space does not close a fence;
  - **line endings** — whether CR is stripped before matching, and by whom;
  - **YAML frontmatter** — whether a leading `---` block is suppressed, and by whom.

  The last two are named because the tree's two existing correct implementations
  *disagree* on them: `cwf-markdown-reader::parse_headings` strips CR and suppresses
  frontmatter, `CWF::Validate::SectionRefs::_blank_fenced_lines` does neither. A
  convergence that leaves them unstated moves behaviour by accident.

  **Both disagreements take a stated answer, not merely a stated position.** The
  line-ending half got a rule-difference category, fixtures in AC2/AC3a and a dedicated
  FR4a bullet; the frontmatter half previously got only "state it", which a plan satisfies
  while *either* donor's behaviour silently moves. Suppression is structural:
  `parse_headings` begins its scan at `frontmatter_end($lines)`
  (`cwf-markdown-reader:194,238-243`), so backticks inside a leading `---` block cannot
  open a fence there, while `SectionRefs::_blank_fenced_lines` has no frontmatter concept
  at all (`:223-248`). Converging either way **moves one donor**, so FR1 names which:
  frontmatter is **not** suppressed by the shared rule — `SectionRefs`' behaviour — and
  `cwf-markdown-reader` keeps its suppression as a **caller-level** concern, consistent
  with FR4's rule that section scoping stays with the caller and with D8 leaving that
  reader unconverged.

  The **unterminated** case is part of the answer: `frontmatter_end` returns 0 when the
  opening `---` has no closer, so the whole file including the `---` line is scanned. That
  is the edge deciding behaviour for a truncated or hand-edited file, and it interacts with
  FR4's positional guarantee — suppressed lines must still occupy their index, or line *n*
  stops meaning line *n*.

  *Acceptance*: a line-by-line fence classification of a file containing a nested
  four-backtick block, a tilde fence, a three-space-indented fence, a four-space-indented
  code block and a CRLF line ending agrees with `cwf-markdown-reader`'s existing
  classification of the same file; the frontmatter and line-ending positions are **stated
  as answers** in the definition; and **frontmatter fixtures — terminated and
  unterminated, each with a fence inside — exist alongside the line-ending ones**, with
  frontmatter carried as a rule-difference category in FR6 rather than as prose.

- **FR2 — Field reads and writes see only live content.** Locating a `**<Field>**:` line
  — for reading its value *or* for rewriting it — ignores every line inside a fenced
  code block, including a fence nested inside a longer fence.
  *Acceptance*: the Task 247 fixture (an example `**Status**: Decoy` block inside a
  nested fence, followed by the real `## Status` / `**Status**: Finished`) yields
  `Finished` on read; a write to that field changes the real line and leaves the decoy
  untouched.

- **FR3 — Section queries see only live headings.** Deciding whether a section exists,
  and scoping a search to it, ignores headings inside fenced code.
  *Acceptance*: a file whose only `## Status` heading is inside a fence reports the
  section as absent; a file with a fenced example heading *and* a real one reports the
  real one's position.

- **FR4 — Fence state is obtainable over a caller-held line list, positionally, without
  touching the bytes.** A caller that has already read a file can obtain fence state for
  the lines it holds, indexed so that line *n* of the input corresponds to state *n* —
  no line is deleted, inserted or reordered — and the list it later writes back is
  unchanged in every line the caller did not deliberately change, including non-ASCII
  content.

  **Line endings are governed by FR4a, not by this requirement.** An earlier form of FR4
  required the write-back be byte-identical "including line endings", making preservation
  universal. That is now true only for files CwF does not own; for CwF-generated files the
  contract is normalisation. The two are stated separately because they are different
  guarantees, and a single requirement claiming both would be self-contradictory.

  Three clauses qualify it:
  - **Positional correspondence is required, not incidental.** `SectionRefs` blanks
    fenced lines rather than deleting them precisely so that a reported "line N" stays
    correct; a converged form that shifts indices silently breaks its violation
    reporting.
  - **The input contract is one contract, not one per caller.** Whether the scan is
    given decoded text or raw bytes, and who decodes, is stated once and holds for every
    converged caller. Under `PERL5OPT=-CDSLA` these differ, and `/a` behaves differently
    on each; a per-caller answer means FR1 is not one rule.
  - **State is derived from the line list it is given, never cached against a path.**
    `CWF::TaskState` reads and rewrites the same file in one process; a path-keyed cache
    would return pre-write state after a write, with no error.

  **Section scoping is not part of this shared surface.** What differs between the
  converged sites is section logic — in-section *and* out-of-section indices, a last
  field line, block bounds at two heading depths, bare presence — so moving it into the
  shared unit is the flag matrix arriving under another name (NFR3). FR2 and FR3 are met
  by callers consuming fence state, not by the shared unit growing section modes.

  *Acceptance*: a round-trip (read → locate field → rewrite that one line → write) over
  fixtures with non-ASCII content, no final newline, a leading BOM and an empty file
  differs from the original in exactly the changed line's bytes, **line endings aside,
  which FR4a governs**; a read-modify-read sequence in one process observes the
  modification.

- **FR4a — CwF-generated files take git `input` semantics: accept LF, CRLF and lone CR;
  emit LF. The obligation is carried by the *writers*, not by a path test.** CwF reads
  all three line terminators and every CwF-authored file is LF on disk. This **replaces**
  byte-identity for the workflow-file write path; it does not sit alongside it.

  - **Scoped by function, because the measurement says a path predicate is unnecessary.**
    An earlier form of this requirement enumerated an owned path set (`.cwf/`,
    `implementation-guide/**`, `BACKLOG.md`, `CHANGELOG.md`) and made every write site
    classify its target. The inventory shows that mechanism has almost nothing to
    classify:

    | CwF-authored target | how it is written | LF today? |
    |---|---|---|
    | workflow files, line-wise | `CWF::TaskState:328` and `:781` (`print $wfh @lines`) — **the only two line-*wise* markdown write-backs in the tree** | **no** — inherits the file's endings |
    | workflow files, at creation | `template-copier-v2.1:685-717`, whole-blob `>:encoding(UTF-8)` from the LF pool with substitution and the standing-requirements splice | **yes, by construction** |
    | `plan-reviews/**` reports | `subagentstop-changeset-review-capture:295`, whole-blob `atomic_write_text` | **yes** — captured body is model-generated text, but checked: no live defect (below) |
    | `BACKLOG.md`, `CHANGELOG.md` | `CWF::Backlog:380`, whole-blob `atomic_write_text(… serialize_tree …)`; the serialiser contains no `\r` at all | **yes, by construction** |
    | `.cwf/` artefacts | copied wholesale from shipped LF sources | **yes** |
    | `CLAUDE.md`, `.claude/` `cwf-` artefacts | `cwf-apply-artefacts:634` (`_write_container`) and `:342`/`:416` | **carve-out** — FR4b governs |

    Every row but the first already emits LF unconditionally, and `BACKLOG.md`
    additionally *rejects* CRLF input (`CWF::Backlog` `GLOBAL-001b`). **Exactly one writer
    changes behaviour.** So the requirement binds that writer rather than erecting a
    classification mechanism whose only real customer is the site that could have been
    named directly.

    **The `plan-reviews/**` row's terminator question is closed, not left open.** Those
    files are the input to `read_verdicts`, a carved-out verifier that splits on `\n`
    alone, so a CRLF captured report looked like a hazard. It is not: that reader's field
    patterns terminate `\s*$` (`security-review-changeset:1146-1148`) and `\s` matches
    `\r`, so a CRLF report parses correctly. Recorded as checked rather than left as a
    noted-but-unresolved clause, which is how a next reader re-opens a settled question.

    **The table is an enumeration, and it is stated as complete on that basis.** An
    earlier form listed three rows and called the first "the only two line-wise markdown
    write-backs" — true of *line-wise* writes, but read as a claim about CwF's markdown
    writers in general it omitted the creation-time copier, the review-report capture and
    the `cwf-apply-artefacts` targets. None of them changes the conclusion, which is why
    this is an omission rather than a contradiction; but FR4b's polarity requires every
    writer be placed on a side, and a declaration covering the whole task-doc path covers
    files these writers produce. Derived, not asserted — the same basis FR5 demands of
    fence sites.
  - **The two workflow-file writers normalise unconditionally, and the partition they
    rest on is a *content* guard — not a path guard.** `status_set` and
    `_task_reference_set` proceed only when the target carries a `**Status**:` line
    (`TaskState.pm:322`) or a `## Task Reference` heading; neither performs any path
    check. `cwf-set-status` passes `@ARGV` straight through after an arity test
    (`cwf-set-status:11-16`), and the recorded behaviour is that such a path resolves
    against the caller's cwd. **So any file anywhere carrying a `**Status**:` line is in
    the normalising set.** Owner position: that is accepted, because a file carrying that
    line is a workflow file by the only definition CwF has. It is stated here rather than
    left implicit — an earlier form of this bullet claimed there was "no `..` or symlink
    boundary to defend", which is false and was the argument the rest of the requirement
    leaned on.

    FR4a is what makes the residual risk material: under the superseded contract a
    mistargeted write cost one line, and under FR4a it rewrites every terminator in the
    target. Two consequences are therefore requirements, not implementation notes:

    - **The normalising write is all-or-nothing, and its outcome is checked.** Same-
      directory temp plus `rename`, with `print` and `close` both checked — the
      `atomic_write_text` contract (`CWF::ArtefactHelpers:54-87`) that every other CwF
      markdown writer already uses. `status_set:327-329` today opens `'>'` (truncating),
      then discards the return of both `print` and `close`; a flush failure loses the
      file and still reports success. Its sibling `_task_reference_set:776-782` already
      checks both, and its comment states the reason — *"the one path in this mechanism
      where failure destroys the artefact rather than widening the window"*. The
      reasoning exists in-tree and was applied to one of the two writers; FR4a extends it
      to the other, because a whole-file rewrite is exactly the case that comment
      describes.

      **The write preserves the target's existing mode, and the helper's default must not
      be taken.** `atomic_write_text` `chmod`s the temp file to `mode => 0644` unless the
      caller overrides (`ArtefactHelpers.pm:56,77`), whereas `open '>'` on an existing
      inode preserves whatever mode it has. Under this project's `umask 0077` every
      workflow file on disk is **0600**, so adopting the helper naively would turn each one
      **group- and world-readable on the first `status_set`** — a silent, permanent
      widening produced by a line-ending change, and a breach of NFR4's "no file's
      recorded permissions are widened" that NFR4 cannot catch, because workflow files are
      not in `script-hashes.json`.

      The in-tree norm settles the shape and splits by ownership: every writer of CwF's own
      artefacts passes `mode => 0600` explicitly (`alignment-resolve:297`,
      `plan-mechanical-check:144`/`:209`, `security-review-changeset:455`/`:578`/`:671`,
      `subagentstop-changeset-review-capture:295`); only the host-visible writers take the
      default (`Backlog.pm:380`, `cwf-apply-artefacts:342`/`:416`/`:634`). Workflow files
      are CwF's own artefacts. **Stronger than the norm and required here**: because
      `status_set` only ever rewrites a file that already exists, the mode is read by
      `stat` before the write and passed through, which cannot widen even a deliberately
      chosen `0640`. A failed `stat` aborts rather than falling back to the default.

      **Two further `rename` consequences, stated because the bullet above names only the
      favourable one.** `rename` detaches a hard link, and it replaces a symlinked target
      with a regular file rather than writing through it. The second is safer against a
      hostile link and destructive of a legitimate one — the read still resolves the link,
      so the sequence deposits a normalised copy of the referent's content at the link's
      own path. Both writers therefore refuse a symlinked target outright (`-l`), matching
      `backlog-manager:455-460`, whose comment records the same reasoning and the residual
      TOCTOU window.
    - **A refused write leaves the file byte-identical.** NFR5's unclosed-fence refusal
      must not be reachable after truncation. Writing through temp-plus-rename gives this
      by construction, and it also stops the write following a symlink into a truncate:
      `rename` replaces the link rather than the file it points at.
  - **A task tree outside the git root is normalised too — unconditionally, and the
    question is not asked.** `CWF::TaskPath::find_base_dir` probes `implementation-guide`,
    `../implementation-guide` and `../../implementation-guide` before the git root, so a
    genuine workflow tree can legitimately sit outside the repository. Owner position: a
    tree out there is CwF's to write and nothing else's, so it is smashed to LF with no
    further test. This is what makes the writer-scoped rule total rather than
    conditional — the `..`-located case, which a path-prefix formulation got *wrong*, is
    the case with the least doubt about who owns the file.
  - **Inside the git root, the configured task-doc path is additionally declared to git.**
    The `.gitattributes` entry is derived from `directory-structure.base-path`, not
    written as the literal `implementation-guide` — that key is per-project
    (`cwf-project.json`), and `security-review-changeset:1500-1524` already derives from
    it with a hardened fail-safe for absent, empty or adversarial values. So the
    tool-level normalisation and the git-level declaration name the *same* configured
    path, and a consumer whose base path is `docs/tasks` gets both rather than neither.

    - **Applied through `cwf-apply-artefacts`, as an inventory row — not by a bespoke
      writer.** The mechanism for "CwF-managed content merged into a host-root dotfile"
      exists: strategy `line-additive`, whose current customer is `gitignore-entries`
      (`cwf-apply-artefacts:82-83`), with an install-manifest baseline and the tool's
      existing diff-and-prompt handling. This answers *who writes it and when* — the same
      answer as every other host-root artefact — and supplies the merge discipline a
      bare append lacks. `.gitattributes` is **not** in `@ALLOWED_DEST_PREFIXES`
      (`:64-69`), so this is a deliberate allowlist extension and goes through the
      `docs/conventions/design-alignment.md` audit FR9 already invokes.
    - **The base-path validator is shared, not restated — and "shared" is a deliverable,
      not a citation.** The requirement is a second *caller* of the ladder at
      `security-review-changeset:1500-1524`, not a second copy of it: a duplicated security
      validator gating content written into a file git reads as control is FR1's own defect
      one layer up.

      **As first written this was unsatisfiable, and the gap is named so an implementer
      does not close it with a copy and a comment.** The derivation is `sub doc_pathspec`,
      a **private sub inside a script** (`security-review-changeset:1493`) — not `use`-able
      — and it returns git pathspec magic (`{exclude => ":(glob,exclude)$bp/**/*.md", …}`),
      not the bare validated `$bp` a `.gitattributes` line needs. `grep -rn "base-path"
      .cwf/lib/` returns **nothing**: no library validates this key at all. So sharing it
      means *extracting the ladder into a module, repointing the existing caller, and
      calling it from the new producer* — with the FR8 registration obligation that follows,
      including FR8's own warning that `cwf-manage validate` is allowlist-based and an
      unregistered module passes silently.
      *Acceptance*: one definitional site, two callers — asserted structurally, not by the
      phrase "the same validator", which a copy satisfies.
    - **This write is on the preserving side**, since it merges into a host-owned file —
      the Constraints' "a site that cannot tell is a design defect" requires the side be
      named, and this is the naming.
    - **The Constraint "no new configuration file" is amended, explicitly.** A
      `.gitattributes` at a host root is one. The amendment is recorded rather than left
      for a reader to reconcile against a constraint the requirement contradicts.
    - **The entry's *content* is pinned, not just its path** — `<base-path>/** text
      eol=lf`. A criterion naming only the path passes on an entry declaring the wrong
      thing.
    - **Consequence of the fail-safe, stated because it is the reverse of its source's.**
      In `security-review-changeset` an omitted entry fails towards *more* review. Here,
      omitting the entry on a host with `core.autocrlf=true` means checkout re-introduces
      CRLF and every subsequent write re-smashes it — so the "one whole-file diff, once"
      promise below becomes *recurring* for exactly the configurations that most need the
      declaration. The fail-safe is still right (no entry beats a wrong entry), but the
      cost is not symmetric with its source and must not be inherited unexamined.

    **Considered and rejected: dropping the git-level declaration entirely.** The
    argument for dropping it is real — after the writers normalise unconditionally, every
    CwF-authored file is already LF, so the declaration changes no byte CwF writes, and it
    adds a config-derived artefact that must stay in step with `base-path`. What it buys
    is the case the writer cannot reach: a workflow file whose CRLF came from a user's
    editor and which CwF never subsequently writes stays CRLF in the index. That is an
    owner decision already taken — inside the root, the path is declared — so it is
    recorded here as a considered alternative rather than reopened.
  - **`BACKLOG.md` and `CHANGELOG.md` are not normalised on write, and `GLOBAL-001b`
    stays live.** Their output is already LF, so normalising them would buy nothing and
    cost something real: any write would silence the CRLF violation the validator exists
    to raise, making the rule self-healing and unreachable. That is the
    surface-never-smooth posture inverted, and it is avoided here by construction rather
    than by rule.
  - **`.cwf/` needs no runtime normalisation, because LF is the only form it is ever
    shipped in.** CwF writes its own code and docs as LF, one accepted form, and does not
    rewrite those files at runtime — so no runtime write changes the sha256 of a file
    recorded in `script-hashes.json`, and the FR8 collision does not arise.

    **A CRLF file under `.cwf/` is therefore a user modification, and `cwf-manage
    validate` reporting a mismatch is correct behaviour** — not a false positive to be
    engineered around. Owner position, recorded because the opposite reading is the
    tempting one: if a user converts CwF's own files, they keep the pieces. Normalising
    them on read to make the check pass would convert a tampering-shaped signal into a
    silent no-op, which is the one thing the integrity model exists to prevent.
  - **Rationale — CwF is the author, so CwF defines the format.** These are files CwF
    generates and rewrites; declaring one canonical on-disk form for them is the same
    move git makes with `core.autocrlf=input`, applied at the layer that actually writes
    them. It is not a policy imposed on content CwF merely reads.
  - **The encoding layer is part of this contract, not left to the environment.** Both
    workflow-file writers open bare (`TaskState.pm:327`, `:776`), so today their encoding
    comes entirely from `PERL5OPT=-CDSLA`, which supplies the *lax* `:utf8` rather than a
    validating `:encoding(UTF-8)`. A requirement that promises specific bytes on disk
    cannot rest on an environment variable: the converged read and write paths state
    their layer explicitly, and the non-ASCII round trip holds with `PERL5OPT` unset.
  - **Accepting lone CR is a widening, and it closes a divergence rather than adding
    one.** `cwf-markdown-reader`, this task's conformance oracle, already splits
    `/\r\n|\n|\r/a`. Under the superseded contract a bare-CR file was one line to the
    converged rule and *n* lines to the oracle — a permanent carve-out with its own
    fixture. Accepting CR makes the two agree, so the carve-out and its fixture are
    **removed**, not maintained.

    **Its basis is the owner's explicit enumeration, NOT the git analogy — and the
    difference was measured.** The headline says CwF takes git `input` semantics, and an
    earlier form of this bullet let that carry the lone-CR clause too. Git does not do
    that. In a throwaway repo under `* text=auto eol=lf`:

    | file | working tree | index |
    |---|---|---|
    | `crlf.md` | `a \r\n b \r\n` | `a \n b \n` — **normalised** |
    | `cr.md` | `x \r Y \r` | `x \r Y \r` — **untouched** |

    So `input` semantics covers CRLF and stops. The third terminator is here because the
    owner enumerated it directly — "accept LF, CRLF, and CR but **smash** to LF on output"
    — which is a stronger warrant than the analogy, not a weaker one. Recorded because the
    mis-attribution invites a reviewer to conclude the clause is unentailed and can be
    dropped to shed its costs (FR6's line-number axis, NFR4's second bullet, the lone-CR
    fixtures). Those costs are real and are the price of a stated instruction; they are not
    the residue of an over-read analogy.

    **The widening is universal, and it reaches files CwF never writes.** An earlier
    revision limited it to an owned path set, and that limit was deleted along with the
    path predicate without being replaced — so it is restated here as a consequence
    rather than left to be rediscovered. FR1 mandates one rule for every reader, and the
    converged readers scan arbitrary host markdown: `CWF::Validate::SectionRefs` splits
    `/\n/` today (`SectionRefs.pm:226`) and reports violations as `"line $lineno"`
    (`:117`, `:124`, `:139`, `:146`). On a host file containing a bare CR, a CR-accepting
    split renumbers those against what git, an editor and a human reviewer all count.
    That is accepted — one rule is the point of FR1 — but it is a **rule-difference
    category in its own right**, and FR6's enumeration must carry a *reported line
    number* axis so the delta is visible in the corpus comparison. The axes as previously
    written (field extraction, section presence, heading set) could not have shown it.
  - **`CWF::TaskState`'s mixed-terminator write is fixed by this requirement, not
    deferred.** `TaskState.pm:325` writes its replacement as a literal
    `"**Status**: $new_status\n"`, so on a CRLF file that one line diverged from its
    neighbours. Under FR4a every line is LF, so the defect ceases to exist. The BACKLOG
    entry filed for it is closed by this task rather than left standing.
  - **Normalisation does not add a missing final terminator.** A workflow file whose last
    line has no terminator keeps it that way: normalisation rewrites the terminators that
    are present, and does not manufacture one that is not. Stated because the requirement
    was previously undecidable for this shape — "every line ends `\n`" and "content is
    otherwise unchanged" give opposite answers for a file with no final newline, and
    `<$fh>` preserves the absence today, so it is a live case rather than a hypothetical.
    AC3a carries a no-final-newline **workflow-file** fixture so the reconciliation is
    pinned here rather than settled at test-writing time.
  - **A changed `base-path` leaves a stale declaration, and that is stated rather than
    discovered.** `line-additive` is append-only with exact-string dedupe
    (`cwf-apply-artefacts:327`) and has no managed-block boundary — which is what makes it
    safe for merging into a host file and wrong for a *config-derived* line.
    `gitignore-entries`' lines are static manifest data; this one is not. A consumer who
    moves `base-path` from `implementation-guide` to `docs/tasks` ends up with **both**
    entries, so git keeps normalising a directory CwF no longer owns — FR4b's posture
    inverted, arriving through the mechanism chosen for being conservative. The tool also
    runs only at install and upgrade, so a project that sets `base-path` *after* install
    gets no entry until its next upgrade.
    *Acceptance*: a **changed** `base-path` is covered, not only an absent or adversarial
    one — either the stale entry is removed, or the requirement states that the user must
    remove it and says so where they will read it.
  - **The first write to an existing CRLF file rewrites that whole file, and this is
    intended.** "Smash" means the normalisation is not confined to lines the caller
    changed. Anyone holding CRLF workflow files sees one whole-file diff, once. Stated as
    a requirement so it is a known consequence rather than a surprise discovered in a
    review of a large diff. **"Once" is conditional on the git-level declaration being
    present**: where the `.gitattributes` fail-safe omits the entry and the host sets
    `core.autocrlf=true`, checkout re-introduces CRLF and the diff recurs on every write.
    See the fail-safe consequence recorded above.

  *Acceptance*: for each of an LF, a CRLF, a lone-CR and a mixed-terminator workflow-file
  fixture, a `status_set` read-modify-write produces a file in which every line ends `\n`
  — not only the changed one — and whose content is otherwise unchanged. **Normalisation
  is write-triggered only**: running the read-only commands (`workflow-manager status`,
  `alignment-resolve`, `cwf-manage validate`) over a CRLF workflow fixture leaves the file
  byte-identical, so no scan rewrites a file as a side effect of adopting the internal
  representation.

- **FR4b — LF is the default output form; preservation is a single named carve-out.**
  Owner position, and the polarity matters: CwF normalises **wherever it can get away
  with it**, and a writer preserves only where it is named as preserving. An earlier form
  of this requirement made preservation the rule and normalisation the exception, which
  inverted the intent and made every new writer a question. There is one carve-out.

  - **The carve-out is `CLAUDE.md`, written by `cwf-apply-artefacts` — owner decision,
    taken.** CwF writes a managed block into it, but it sits at the host root and is
    predominantly the host's file, so that writer **preserves** terminators rather than
    normalising. Everything else CwF writes is LF. Recorded explicitly because it is the
    one site where the two contracts meet and the wrong reading silently rewrites a
    user's file.

    **Revisit condition, stated so the decision is reversible rather than forgotten**: if
    preserving here proves problematic — most likely because the preserve path becomes the
    *only* consumer of terminator-preserving machinery and so carries its whole cost for
    one site — the owner has said `CLAUDE.md` may be moved into the normalising set. That
    is a scope change to FR4a's enumeration, not a silent reinterpretation of FR4b.
  - **The carve-out costs nothing structurally, because it does not share a reader with
    the normalising path.** `cwf-apply-artefacts` reads and rewrites `CLAUDE.md` through
    its own block-wrapping code, not through the workflow-file writers, so the hazard of
    a single normalising reader destroying the terminator information a preserving writer
    needs — which would make preservation *unimplementable* rather than merely
    unimplemented — does not arise. If the two ever did share a reader, the shared reader
    would have to stop normalising, not the carve-out stop preserving.
  - **The lines CwF *authors* into the carve-out are LF today, and this task does not
    change that.** An earlier form of this requirement demanded an authored line adopt the
    host's terminator convention. That reads as a restatement of the status quo and is
    not: `_write_container` builds `$ms . "\n" . $block . $me . "\n"`
    (`cwf-apply-artefacts:633`) with hard-coded LF markers and an LF block read from the
    shipped source, so **on a CRLF `CLAUDE.md` CwF already emits LF marker lines and an LF
    block into a CRLF host file** — the same mixed-terminator defect FR4a closes in
    `TaskState`, present before this task touches anything.

    Requiring the fix here would acquire an unrelated write-path change inside a
    thirteen-site convergence, and would make FR4b — whose entire purpose is to assert
    that nothing changes — the requirement that mandates new code. **It is recorded as a
    BACKLOG entry instead**: a real defect, not caused by this work, and not needing this
    work's fence convergence to fix. FR4b therefore asserts only that host lines are
    preserved, which is what the carve-out is for and what passes today.
  - **Adding a second carve-out is a requirements change, not an implementation
    choice.** Recorded so the exception list cannot grow by precedent.
  - Any host content merely scanned — convention documents, source files, cited targets —
    is never rewritten by these paths at all.

  *Acceptance*: `cwf-apply-artefacts` over a CRLF `CLAUDE.md` fixture leaves every line
  ending unchanged, including in the block it rewrites.

- **FR5 — Every fence-deciding site in the tree is accounted for.** Each site either
  obtains fence state from FR1's single definition or carries, beside the code, a
  recorded reason for not doing so. The enumeration is derived, not asserted: the
  starting inventory is **fifteen** sites under three rules — one correct in a script
  (`cwf-markdown-reader`), one correct in a module (`SectionRefs::_blank_fenced_lines`),
  one length-only carve-out (`security-review-classify`), nine naive toggles, and three
  with no fence awareness at all (the `ContextInheritance` sites, split to a follow-up) —
  and the derivation must confirm or correct it.

  **The count is corrected here rather than left to the derivation.** An earlier form said
  "thirteen sites" above a breakdown summing to fifteen, against `BACKLOG.md`'s "twelve
  implementations" over a table summing to fourteen: three numbers across two documents.
  FR5's derived-not-asserted clause makes this self-healing at execution time, but the
  *stated* baseline is what an implementer diffs against, and a wrong one turns a correct
  enumeration into an apparent discrepancy to explain away. Of the fifteen, **twelve are in
  scope** — the three fence-unaware sites are the split.

  **`CWF::MarkdownParser` is named explicitly, and the rule lands inside it.** It is the
  designated shared abstraction for exactly this (its own header: "Section-scoped,
  code-block-aware markdown field extraction … Ignores code blocks"), it carries two of the
  nine naive toggles, and it has three consumers (`CWF::TaskState:11`,
  `CWF::Validate::Consistency:22`, `alignment-resolve:89`). NFR2's central clause already
  quotes its comment verbatim without attribution. **No new markdown module is created**:
  the source backlog entry is explicit that "the fix is a lines-taking variant, not a new
  module", and landing a second fence module beside it would be FR1's own defect one layer
  up. FR8's "new-module case" therefore covers any *shared-validator* extraction, not a
  parser.
  *Acceptance*: an enumeration of fence-deciding sites shows none that is neither
  converged nor annotated. **Three** sites are known non-obvious members and must appear
  by name: `CWF::Validate::SectionRefs::_blank_fenced_lines` (a second *correct*
  implementation, so it converges rather than being left as a rival definition);
  `security-review-changeset::read_verdicts` (see Constraints); and
  `CWF::Backlog::_build_fence_map` (`Backlog.pm:129-147`), whose own comment claims
  **"Single source of fence truth — never rebuild per-rule"** while implementing the
  naive toggle over a line list and sharing it "across parsers, serialiser, validators".
  It is a third claimant to the role FR1 creates, so converging the code while leaving
  the comment would reinstate the rival-definition problem in prose — the retirement of
  that comment is part of the acceptance, not a tidy-up.

  **A fourth claimant exists in prose, and is named for the same reason.**
  `.cwf/docs/reference/cwf-markdown-reader.md:333-352` is headed *"The fence rule is
  triplicated"* and carries a table naming `cwf-markdown-reader` **canonical**,
  `security-review-classify` a carve-out, and `CWF::MarkdownParser` "known-wrong; converged
  by the filed backlog bugfix". Three problems, all of which this task creates or inherits:
  the Constraints below demote that canonical to *conformance oracle* and port from
  `SectionRefs` instead, so the doc asserts a different answer; the table omits
  `SectionRefs::_blank_fenced_lines` and `CWF::Backlog::_build_fence_map` entirely, making
  it a stale inventory a later reader will trust; and the file is registered in
  `.cwf/security/script-hashes.json`, so editing it carries an FR8 obligation in the
  landing commit. **This task is the "filed backlog bugfix" that table promises**, so
  correcting it is part of the acceptance on exactly the reasoning applied to the
  `Backlog.pm` comment one paragraph above — a rival definition in prose is still a rival
  definition.

- **FR6 — The behaviour change is enumerated before it lands, and costs nothing
  permanent to enumerate.** Every difference in observable result between the current
  scanners and the new rule is produced as a list and each entry classified as
  intended-fix or regression.
  - The comparison introduces **no production code path and no selector**: the old
    behaviour is obtained from the baseline commit, not from a switch inside the new
    code. Nothing exists afterwards that has to be remembered and removed.
  - **How the baseline tree is obtained is part of this requirement.** If it is a second
    checkout, `.cwf/docs/conventions/worktree-process.md` binds — worktree use goes
    through the guarded `EnterWorktree`/`ExitWorktree` path with its pre-flight allowlist
    scan, and a raw `git worktree` invocation is prohibited. Naming it here because an
    unstated mechanism defaults to the prohibited one, and because the convention exists
    precisely to prevent the silent-data-loss class a disposable checkout invites.
  - Two axes carry real consumers and are required: **field extraction** for
    `**Status**`, `**Task**`, `**Branch**` and `**Reviewers launched**`, and **section
    presence** for the index-entry pattern *and* the review-record headings and
    `**State**:` lines. The roster and review-record axes are not decorative: they feed
    `review_complete`, which decides whether the review anchor advances — a delta there
    changes how much code the next phase's security review sees.
  - **A heading-set axis is required only for callers that consume a heading set.** If
    the reader itself does not converge, that axis compares the reader with itself and
    is dropped.
  - **A *reported line number* axis is required**, because FR4a's lone-CR widening changes
    line numbering on host files CwF never writes and none of the axes above can see it.
    `CWF::Validate::SectionRefs` reports violations as `"line $lineno"` (`SectionRefs.pm`
    `:117`, `:124`, `:139`, `:146`) against arbitrary host markdown; a CR-accepting split
    renumbers those. Without this axis the one delta that reaches a user's own files would
    be invisible in the enumeration built to catch exactly that.
  - **The corpus is enumerated with NUL-separated git output** and the count of files
    compared is recorded, so an under-enumeration is visible rather than reading as
    "no delta".
  - **A clean corpus is not a clean result.** Two naive errors can cancel within a file,
    so the comparison is additionally classified by *rule-difference category* — nested
    fence, tilde fence, indented opening, info string, CRLF, unclosed — with a
    purpose-built adversarial fixture for each, covering what this repository's own
    files happen not to contain.

  *Acceptance*: the recorded comparison exists, covers those axes and categories, every
  delta carries a classification, no unexplained entries remain at the point of landing,
  and the comparison output is **retained in the task record** rather than deleted with
  the apparatus that produced it.

- **FR7 — The consumers that degrade silently are enumerated and checked.** The set is
  derived, not asserted: every converged consumer that answers a failed query with a
  value rather than an error is listed, and each is measured before and after. Known
  members, not the whole set: the alignment review set (a doc dropping out of review
  when a section stops being found), the paths that substitute a placeholder status for
  an unparsable one, the backlog entry scan, and `review_complete`'s per-phase verdict.
  *Acceptance*: the enumeration exists; for each member a before/after measurement is
  recorded and any change explained.

- **FR8 — The change is registered where integrity checking can see it.** Every file
  added or edited under `.cwf/` has its `script-hashes.json` entry present and refreshed
  in the same commit as the edit; no entry is recomputed to silence a mismatch. This is
  the standing obligation in `.cwf/docs/conventions/hash-updates.md`, cited rather than
  restated — a task-level copy of a project-wide rule is a second definition that can
  drift, which is FR1's own defect one layer up and the argument FR9 makes about
  reference docs. Retained as an FR only because AC7 needs something to reference; the
  *new-module* case is the one clause worth naming here, since `cwf-manage validate` is
  allowlist-based and an unregistered new module passes silently rather than failing.

- **FR9 — The converged contract is written down where a caller finds it.** The single
  definition documents what it guarantees, not only what it is: the fence rule of FR1
  including the frontmatter and line-ending positions, FR4's positional and byte
  guarantees and input contract, **which writers normalise and which preserve (FR4a/FR4b)
  and the encoding layer both state**, the unclosed-fence outcome (NFR5), and the failure
  distinctions of NFR2. The normalise/preserve split is named explicitly because the
  requirement makes it load-bearing for correctness: a caller that reuses the wrong writer
  either silently rewrites a host file's terminators or leaves a workflow file
  mixed. Names added, moved or removed are audited against the project's
  design-alignment checklist, and any reference documentation that currently states the
  rule points at its single home rather than restating it.

  **That home is `CWF::MarkdownParser`'s own POD**, and the sections are named because two
  items in the enumeration above fit neither of the obvious two:

  | contract item | POD section |
  |---|---|
  | the fence rule, CR and frontmatter positions | `DESCRIPTION` |
  | the unclosed-fence outcome, NFR2's failure distinctions | `DIAGNOSTICS` |
  | the caller-facing input contract and the positional guarantee (line *n* ↔ state *n*) | `SYNOPSIS` / `SUBROUTINES` |
  | the **encoding layer** and the `PERL5OPT`-unset position (FR4a) | `CONFIGURATION AND ENVIRONMENT` |

  The last two matter: an implementation otherwise satisfies FR9 by burying an
  *environment* contract in narrative prose. FR9's own rationale is that an unstated home
  readmits the second definition — an under-specified home has the same effect one notch
  down. This is not a demand for the full CPAN skeleton; it is four sections carrying real
  content.

  Named rather than left as "beside the definition", which also permits a separate
  `.cwf/docs/` page: a second file that can drift from the code, and one FR8 would then
  oblige to carry a `script-hashes.json` entry. POD travels with the code and cannot fall
  out of sync with it.

  **And the surviving home must be checked to parse.** FR9 deletes the alternative
  specifically so the contract cannot drift, which leaves POD as the *only* copy — so a
  missing `=cut` or malformed `=head1` leaves the converged contract with no readable home
  at all, and nothing currently fails. `prove -r t/` and `cwf-manage validate` do not see
  POD markup. **`Pod::Checker` is core** (verified present, 1.75) and is the compatible
  route; **`Test::Pod` is not core** (verified absent) and is barred by the project's
  core-only constraint. The module choice is recorded because the obvious tool is the one
  the constraint forbids.
  *Rationale*: a reference doc that keeps its own copy of the rule is the second
  definition FR1 exists to remove, one layer up — and an unstated home readmits it.

### User Stories
- **As a CwF maintainer** I want a wf file to be able to *document* a status block or a
  reviewers roster inside a fenced example **so that** writing CwF's own documentation
  cannot corrupt the status the tooling reads or the anchor it records.
- **As a CwF maintainer** I want one place to fix a markdown-parsing defect **so that**
  the next such defect is fixed once rather than in nine places, eight of which will be
  missed.
- **As a reviewer of this change** I want the behavioural delta enumerated **so that** a
  correctness fix touching 120 files is landed on evidence rather than on the absence of
  test failures.

## Non-Functional Requirements
### Performance (NFR1)
- **Advisory, and explicitly ranked last (R4).** The commands affected run infrequently
  over roughly 120 small files, no profile motivates this change, and its dominant cost
  is elsewhere: `cwf-manage validate`'s markdown time is dominated by process spawns
  this task does not touch.
- Budget: `cwf-manage validate` and `workflow-manager status` over this repository stay
  within 20% of their current time — median of five runs, same machine, same tree, warm
  cache, measured before and after.
- **A breach is a design discussion, not a gate.** A correctness fix is not blocked by
  this number; it is recorded and argued. Stated so the budget is not read as enforcement
  it does not have.
- No requirement is made here about how many passes the implementation takes. That is a
  design choice, to be justified by measurement if it is made at all.

### Usability (NFR2)
- A caller needing fence-aware scanning reaches it without choosing between rules — a
  correct result is what it gets by default, and there is no option returning the
  superseded behaviour.
- **The existing separation of failure reasons is preserved, not replaced.** Today
  `has_section` returns false for an unopenable file *by documented contract*, because
  the caller is expected to have probed readability separately — and `alignment-resolve`
  does exactly that, which is how it tells a dropped (unreadable) doc from a skipped
  (no such section) one. After convergence that separation must still hold, and the
  shared scan does not acquire an error channel of its own.

  **The permitted consumers of that sentinel are enumerated, not assumed.** An unopenable
  file is a *failure*, not an ordinary "not found", so returning false for it is a
  sentinel that only holds because some caller probed readability first — and "the caller
  is expected to have probed separately" is exactly the opt-in check callers skip. This
  requirement therefore names which converged callers may consume false-on-unreadable and
  on what basis; every other caller gets NFR5's distinguishable failure. Without that
  enumeration NFR5's first bullet has no enforceable scope, and the two requirements give
  opposite answers for the same input.

  **Membership is evidenced, not asserted.** For each enumerated consumer the readability
  probe is located and recorded by file and line — `alignment-resolve`'s is the worked
  example. A caller for which no probe can be found is **moved to NFR5's distinguishable-
  failure path**, not added to the list with a note. An enumeration that records
  permission without checking the precondition the permission rests on is the opt-in
  check one level up, which is the failure this bullet exists to prevent.
- Existing callers keep working: no caller has to change how it asks its question in
  order to get the corrected answer. Where R1 forces a caller to change anyway, R1 wins
  and the affected callers are named in the design rather than discovered in test
  failures.

### Maintainability (NFR3)
- The fence rule has exactly one definition; a change to it is a change to one place.
- Per-caller behaviour that differs between sites — section scoping above all — stays
  with the caller rather than becoming configuration of the shared unit.
- The rule is testable on its own, without a task directory, a git repository or any CwF
  domain object.
- The rule's own suite covers nested fences, tildes, indent ≤ 3, four-space indentation,
  CRLF, **lone CR, mixed terminators**, no final newline, an empty file and an unclosed
  fence; each converged caller tests its own logic separately, so the suites do not
  multiply against each other. Lone CR and mixed terminators are named here, not only in
  AC3a, because FR4a makes them accepted *inputs to the rule* — and NFR3's whole point is
  that the rule is testable without a task directory, a git repository or a filesystem
  round trip, which a round-trip-only criterion would not deliver.

### Security (NFR4)
- **Two verifiers sit at the review trust boundary, not one**, and this task keeps both
  independent: `security-review-classify` (the carve-out) and
  `security-review-changeset::read_verdicts`, whose output crosses the phase boundary
  into the next reviewer's context. For each, the reason is recorded beside the code and
  **the direction in which the divergence fails is stated** — a boundary where two
  readers disagree about what is fenced must fail towards under-trusting, never towards
  treating a fenced example as a live record.
- **The same failure-direction rule binds the *line-terminator* axis, which FR4a newly
  opens.** The fence axis above was the only divergence when both sides split on `\n`.
  Accepting lone CR gives the converged readers strictly *more* lines than
  `security-review-classify`, which splits `split /\n/, -1` (`:199`) and which the
  Constraints forbid changing. **Both** carved-out verifiers have this blindness, by
  different mechanisms, and both are named so a design fixing the cited one does not miss
  the other: `read_verdicts` (`security-review-changeset:1128-1132`) reads with
  `while (my $line = <$fh>)`, and `$/` is `"\n"`, so `readline` splits on `\n` alone just
  as the explicit `split` does. A `**State**:` or `**Reviewers launched**` line separated
  by a bare CR would then be a live record to `CWF::TaskState` and invisible to the
  verifier — and `review_complete` gating the review anchor means that direction
  **advances the anchor past code no reviewer saw**. The requirement therefore states the
  direction explicitly rather than inheriting it: the review-record readers must not
  count a record the verifier cannot see. Whether that is met by keeping those two
  readers on `\n`-only splitting, or by an argued exemption, is a design decision — but
  it may not be left unstated, because the widening is a consequence of FR4a and would
  otherwise arrive unexamined.
  *Acceptance*: a lone-CR fixture carrying a CR-separated `**State**:` line does not
  produce a `review_complete` verdict of 1 that the verifier's own reading contradicts.
- Markdown content remains data. Nothing in the scan interprets file content as a path,
  a command or an instruction.
- No file's recorded permissions are widened, and no content hash is recomputed to
  silence a mismatch.
- Fence and heading patterns stay line-anchored and bounded, so a large or hostile
  markdown file cannot drive pathological backtracking. Named because NFR4 enumerates
  its threats, and an omission from an enumeration reads as a considered exclusion.
- No existing write-path defence is dropped in the course of the refactor.

### Reliability (NFR5)
- A file that cannot be read, or a query that cannot be answered, produces a
  distinguishable failure rather than a value that reads as a valid answer.
- The status write path either changes the intended line or fails visibly; it never
  writes to a line inside fenced content.
- **An unclosed fence runs to end of file *and* is reported as such.** This is not an
  open choice: the tree already has a shipped precedent — `SectionRefs` returns an
  `unclosed` flag alongside its blanked lines and its caller surfaces the file as
  unscanned rather than as clean. The requirement is that a converged caller can tell
  "this file had an unclosed fence" from "this file had no such section".
  It matters twice over, and in opposite directions: `## Status` is the last section of
  every wf file, so a dangling fence earlier in the file makes the status unreadable —
  which today degrades to a placeholder that reads as an answer, exactly what the first
  bullet forbids; while the review-record sections sit in the same tail region, where
  losing them fails *safe*. Both consequences are stated so the behaviour is chosen
  knowing it cuts both ways.
  *Acceptance*: a file with an unclosed fence preceding `## Status` produces a
  **distinguishable** failure on read, and a write to a field inside the unclosed region
  produces a **distinguishable** failure too — not merely a visible one.

  **The write-side clause previously asked only that the write "fail visibly rather than
  silently no-oping or appending", and today's code already passes that** while the
  distinction NFR5 exists to create stays absent: `status_set` dies
  `No **Status**: field found in $file_path` (`TaskState.pm:322`) — the *identical* message
  a genuinely field-less file produces. A criterion satisfied by the unfixed behaviour is
  not a criterion, so the write side is held to the same standard as the read side: the
  caller can tell "this file had an unclosed fence" from "this file had no such section".

## Constraints
- **Do not re-derive the fence rule.** It exists, correct, in this repository — twice.
  Port it. This is the user's stated constraint for the task: "text parsing has existent
  for aeons we're not reinventing the wheel here."
- **Port from `CWF::Validate::SectionRefs::_blank_fenced_lines`, not from the script.**
  Both copies implement the same rule, but that one is already a module (so the port is
  a move, not a transcription), already takes lines and returns per-line state, already
  preserves line indices, and already returns the `unclosed` signal NFR5 requires — and
  converging it costs nothing, satisfying part of FR5 for free. `cwf-markdown-reader`
  remains the **conformance oracle** for FR1's acceptance, and it contributes the two
  behaviours `SectionRefs` lacks (CR stripping, frontmatter suppression), which FR1
  requires be stated explicitly.
- Perl **core modules only** (macOS system-Perl portability), so no CommonMark
  distribution. `use utf8;` in every `.cwf` Perl file; `#!/usr/bin/env perl` with
  `PERL5OPT=-CDSLA`, never a `-C` shebang. Patterns use `/a` and anchor with `\z`.
- Paths from git are read NUL-separated (`-z`), never split on newlines.
- **Fence strictness must not be selectable.** In eight of the nine naive sites the naive
  rule is simply a bug; an option to keep it lets a caller opt back into the defect and
  forces every future caller to make a choice it has no basis for.
- **`security-review-classify` is carved out and stays unchanged.** It is a verifier at a
  trust boundary, where an independent implementation is the property being bought. The
  reason is recorded beside it so a later consolidation pass does not "finish the job".
  This is a prohibition, not a preference.
- **Out of scope, explicitly** — neither is folded in, and neither is a defect of this
  work:
  - the duplicated review-record reader (`security-review-changeset::read_verdicts`) —
    its own backlog entry, "Two independent readers of the same wf review record". Its
    fence scan is naive today and this task widens the divergence with
    `security-review-classify`, so FR5's annotation for it is a **security** annotation
    naming that widening and its failure direction, not a bookkeeping note;
  - `CWF::TaskState::status_percent` vs `CWF::WorkflowFiles::status_to_percent`
    divergent case handling — separate entry, same file, different subject.
- The write-path contract (FR4/FR4a/FR4b) is a **signature**, not an implementation
  detail: `alignment-resolve` records that decoding is the caller's job and
  `CWF::TaskState` writes the line list back to disk. Note the contract is now **two**
  contracts partitioned by **writer**, not by path — the two workflow-file writers
  normalise, `cwf-apply-artefacts` preserves — so a converged site must know which side it
  is on. A site that cannot tell is a design defect, not an implementation choice, and
  every writer named in FR4a's table is placed on a side there.
- No new external dependency and no new user-facing command. **"No new configuration
  file" is amended by FR4a**: the `.gitattributes` entry is one, deliberately, applied
  through the existing `cwf-apply-artefacts` inventory rather than by a new writer. The
  constraint is amended in the open because a requirement and a constraint that
  contradict each other are reconciled at implementation time by whoever notices last.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — No; 2-3 days.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — Yes, but sequential (rule → shared fence state → converge callers); splitting would create a subtask that builds something nothing calls.
- [x] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — Yes, and it is concentrated in FR6/FR7, which cannot be separated from the change that causes it.
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition — Yes, for the fence-*unaware* context-inheritance sites only.

**Re-derived after FR4a/FR4b, not carried over.** An earlier form of this block was marked
"Unchanged from `a-task-plan.md`" and was indeed identical to it — an analysis written when
the task was "one rule, one walk, nine callers converge", predating FR4a, FR4b and the
seven `AC3a*`/`AC3b`/`AC3c` criteria that are now roughly a third of this document. It
concluded the only genuine boundary was the `ContextInheritance` trio, which was true of
the task it described.

**A second boundary now exists, and it is surfaced rather than absorbed: the line-ending
contract.** FR4a's own inventory names its subjects — `CWF::TaskState`'s two writers,
`cwf-apply-artefacts`, `.gitattributes` — and **none of them needs the fence rule to
exist**. The atomicity work is a `status_set` write-path fix reusing `atomic_write_text`;
AC3c closes a standing BACKLOG entry; AC3b is a control over a script this task otherwise
does not touch. The only coupling is the input contract in FR1/FR4 — the split — and that
is one shared clause, not a shared implementation.

**Not proposed for splitting, and the reason is the sweep.** FR6's differential comparison
is the acceptance gate for a behaviour change across the markdown corpus. Splitting means
two sweep set-ups, two review budgets, and whichever half lands second absorbing a merge
against a `TaskState` the other half rewrote. Against that, the reviewer's argument is
real: one sweep is currently asked to cover two unrelated delta classes — fence
classification and line terminators — which is the condition under which a delta gets
classified by the wrong lens. **Mitigation instead of decomposition**: FR6's categories keep
the two classes separately named, so a terminator delta can never be adjudicated as a fence
delta. Recorded as an owner-visible boundary that was declined with a reason, not one that
went unnoticed.

Three signals trigger, and beyond the boundary above one genuine boundary exists
(the fence-unaware context-inheritance sites, which have **no** rule rather than a wrong
one, so their delta differs in kind). **Owner decision, not taken here**: keep them in
this task or split them out. Recommendation remains to split.

## Acceptance Criteria
- [ ] **AC1** (FR2, FR3): the Task 247 decoy fixture is committed as a test that fails
      on the current code and passes after the change, for read *and* write. Written
      failing, before the fix.
- [ ] **AC2** (FR1): the fence rule's own suite covers nested fences, tilde fences,
      indent ≤ 3, four-space indentation, CRLF, **lone CR, mixed terminators**, a large
      hostile fixture (a very long backtick run and an unterminated info string), no final
      newline, empty file and an unclosed fence, and agrees with `cwf-markdown-reader`'s
      existing classification on every case it already covers.
- [ ] **AC2-redos** (FR1, NFR4): the hostile fixture's scan cost is asserted as a
      **scaling** property — elapsed time grows no worse than linearly across the same
      hostile input at 1×, 10× and 100× length — **and the bound is argued from the
      pattern's own structure and named**: a negated character class (not `.*`), `\A`/`\z`
      anchors, and repetition operands whose character sets are **disjoint**. Both halves
      are deterministic.

      **The earlier wall-clock ceiling is still rejected** — a single-run elapsed-time
      assertion is the flaky-test anti-pattern: it fails under load, on slower CI and under
      coverage instrumentation with no defect present, and it tests the machine rather than
      the pattern.

      **An earlier form of this criterion additionally required "possessive quantifiers or
      an atomic group", and that conjunct is withdrawn.** It was a generic ReDoS recipe
      written into this criterion without checking it against the patterns the task
      actually ports, and it made the criterion unsatisfiable: the design's D3 mandates the
      donor body (`SectionRefs.pm:236-241`) move verbatim with exactly two changes, and the
      donor contains neither construct — so an implementer had to violate this criterion or
      that decision.

      It was also unnecessary. Catastrophic backtracking requires two repetition operators
      whose character sets **overlap**, letting the engine re-partition the same input many
      ways. Here they are `` ` `` and `` [^`] ``, complementary by construction, so there is
      exactly one way to split any input and nothing to re-try. Measured on the donor
      patterns verbatim, forced-failure input, 20 iterations: 1,000 chars → 0.0007 s;
      10,000 → 0.0067 s (9.6×); 100,000 → 0.0653 s (9.7×). Linear. Adding possessive
      constructs to a pattern with no ambiguous repetition changes matching semantics and
      buys nothing — the "add them blindly" case.

      Recorded at this length because the withdrawn conjunct is the plausible-sounding one:
      a later reader who knows the generic advice but not these patterns will propose it
      again.
- [ ] **AC3** (FR4): a read-modify-write round trip over non-ASCII, no-final-newline, BOM
      and empty fixtures differs from the original only in the deliberately changed line,
      **line endings excepted — AC3a governs those**; line indices are preserved across
      the scan; a read-modify-read in one process sees the modification.
- [ ] **AC3a** (FR4a): a `status_set` read-modify-write over LF, CRLF, lone-CR,
      mixed-terminator and **no-final-newline** **workflow-file** fixtures yields a file in
      which **every terminator present** is `\n` — not only the changed one — and whose
      content is otherwise unchanged. The no-final-newline fixture keeps its missing final
      terminator: normalisation rewrites terminators, it does not add one. The lone-CR
      fixture additionally agrees with `cwf-markdown-reader`'s line count, which the
      superseded contract recorded as a permanent divergence.
- [ ] **AC3a-atomic** (FR4a, NFR5): the normalising write is all-or-nothing and its
      outcome is checked — a simulated failure at `print` or at `close` leaves the target
      **byte-identical**, and the call reports failure rather than success. Asserted
      because FR4a turns this writer's blast radius from one line into the whole document,
      and because `status_set:327-329` discards both return values today while its sibling
      `_task_reference_set:776-782` does not. A refused write (NFR5's unclosed-fence case)
      is covered by the same criterion: refusal must not be reachable after truncation.
- [ ] **AC3a-mode** (FR4a, NFR4): the target's mode is **unchanged** across the write —
      asserted on a `0600` fixture *and* a `0640` one, so the criterion distinguishes
      "preserved" from "hardcoded to 0600". Bytes-only assertions cannot see this, and the
      helper's `0644` default is a widening on every workflow file this project produces.
- [ ] **AC3a-symlink** (FR4a): a symlinked workflow file is **refused**, not followed and
      not replaced — the link survives and the referent is untouched.
- [ ] **AC3a-noop** (FR4a): `cwf-set-status <crlf-fixture> <its-current-status>` — the
      idempotent path — leaves the file **LF**, not CRLF. This sits between AC3a (a
      read-modify-*write* criterion, which cannot reach the early return at
      `TaskState.pm:323`) and AC3a-ro (which asserts the opposite for read-only commands),
      so without it the no-op write has no requirement over it at all and "every
      CwF-authored file is LF on disk" holds only for files that happen to change status.
- [ ] **AC3a-ro** (FR4a): the read-only commands (`workflow-manager status`,
      `alignment-resolve`, `cwf-manage validate`) over a CRLF workflow fixture leave it
      byte-identical — normalisation is triggered by a write, never by a scan.
- [ ] **AC3a-out** (FR4a): a CRLF workflow file in a task tree resolved *outside* the git
      root (the `../implementation-guide` case `TaskPath::find_base_dir` supports) is
      normalised to LF on write, unconditionally — the case a path-prefix formulation got
      wrong is asserted to behave the same as the in-root case.
- [ ] **AC3a-attr** (FR4a): the `.gitattributes` entry names the path from
      `directory-structure.base-path`, not the literal `implementation-guide`, **and
      declares `text eol=lf`** — an entry naming the right path and the wrong directive
      fails. With the key set to a non-default value the generated entry follows it, and
      with the key absent, empty or adversarial no entry is emitted rather than a wrong
      one. The value is screened by the **same** validator as
      `security-review-changeset:1500-1524`, not by a second copy of it.
- [ ] **AC3a-attr-apply** (FR4a): the entry is applied through `cwf-apply-artefacts` as a
      `line-additive` inventory row with `.gitattributes` added to
      `@ALLOWED_DEST_PREFIXES` — an existing host `.gitattributes` keeps its own rules and
      is merged into, never replaced. Asserted against a fixture carrying a pre-existing
      `*.md -text` line, which a replace-shaped writer would silently destroy.
- [ ] **AC3b** (FR4b): `cwf-apply-artefacts` over a CRLF `CLAUDE.md` fixture leaves every
      **host** line's terminator unchanged. This is the negative control for AC3a: it fails
      if normalisation reaches a preserving writer. It deliberately says nothing about the
      marker and block lines CwF authors, which are LF today (`:633`, hard-coded) and stay
      LF — bundling that in would make one criterion fail for two unrelated causes, and
      would make it fail even against a perfect implementation of FR4a. The authored-line
      mixed-terminator defect is a BACKLOG entry, not a criterion here.
- [ ] **AC3c** (FR4a): the `TaskState.pm:325` mixed-terminator status line is asserted
      fixed — after `status_set` on a **CRLF** workflow fixture, no line ends `\r\n` or a
      bare `\r`; every line ends `\n`. (An earlier wording asked for "no LF-only line …
      but uniformly LF", whose first clause excluded the state the third required; it was
      unsatisfiable and would have been quietly reinterpreted at test time.) Written
      **failing against the current code before the change**, per AC1's discipline: on an
      LF fixture this test passes either way, so without a CRLF fixture and a fail-first
      run it pins nothing. Its BACKLOG entry is closed in this task.
- [ ] **AC4** (FR6, FR7): the old-vs-new comparison is recorded and retained, its corpus
      NUL-enumerated and counted, its axes covering field extraction (including
      `**Reviewers launched**`), section presence (including review-record headings and
      `**State**:` lines), **reported line numbers** and, if the reader converges, the
      heading set; every delta is classified; the adversarial per-category fixtures exist;
      and the enumerated silent-degradation consumers carry before/after measurements.
- [ ] **AC5** (FR5, NFR4): every fence-deciding site is converged or annotated;
      `SectionRefs::_blank_fenced_lines` is converged; `CWF::Backlog::_build_fence_map` is
      converged **and its "Single source of fence truth" comment retired with it**; the
      `security-review-classify` and `read_verdicts` carve-out reasons — with failure
      directions on **both** the fence and line-terminator axes — are recorded beside the
      code.
- [ ] **AC6** (FR6): no selector for the superseded fence behaviour ever entered the
      production tree.
- [ ] **AC7** (FR8, FR9): every file added or edited under `.cwf/` has a refreshed
      `script-hashes.json` entry in the same commit — including
      `.cwf/docs/reference/cwf-markdown-reader.md`, whose roster this task corrects; the
      contract of FR9 lives in `CWF::MarkdownParser`'s own POD across the four named
      sections rather than in a separate page that could drift from it; **the POD passes a
      `Pod::Checker` syntax check in `t/`** (core; `Test::Pod` is not and is barred);
      `prove -r t/` passes and `cwf-manage validate` is clean.

## Plan Review — requirements (superseded runs `05a42f3c62ac`, `c6ec04de7754`, `fc0a1e6e2031`, retained as evidence)

**Headings qualified and States stripped to prose deliberately**, per
`.cwf/docs/skills/plan-review.md` § "The section block in the plan file": a retained block
carrying live `**State**:` lines puts the superseded-run hazard back on the one channel the
next phase's resolver trusts. Each run's reports remain under
`plan-reviews/requirements/<run-key>/`.

- **`05a42f3c62ac`** — the first review. Five findings, all applied.
- **`c6ec04de7754`** — reviewed the FR4 split after the owner directed git `input`
  semantics. Its outcome was a **collapse, not a patch**: four lenses independently found
  blocking defects in the path-ownership mechanism, and improvements then measured the
  thing that resolved all of them at once — exactly one writer changes behaviour. FR4a was
  rescoped by *function* rather than by path.
- **`fc0a1e6e2031`** — reviewed the five owner clarifications. Established the content-guard
  partition, the atomic write, the `cwf-apply-artefacts` route for `.gitattributes`, the
  reported-line-number axis, and the AC3/AC3a no-final-newline reconciliation.

## Plan Review — requirements

Plan revision reviewed: `5f763d1c3c9200b7c9c913564311f714dbcc2cf3`
Run key: `5f763d1c3c92`

**Fourth review of this phase**, triggered by a single amendment: AC2-redos withdrew its
"possessive quantifiers or an atomic group" conjunct, which was unsatisfiable alongside the
design's verbatim-port decision and unnecessary on measurement (the fence patterns' repetition
operands are complementary, so there is nothing to re-partition; 1×/10×/100× scaling measured
at 9.6×/9.7×). The amendment itself was confirmed sound by the lens that raised it. **The rest
of what the run found had been in the file for three rounds.**

**The finding of the run was a permissions widening hidden inside a reuse.** FR4a mandates
`atomic_write_text`, which `chmod`s to `mode => 0644` unless overridden
(`ArtefactHelpers.pm:56,77`), while today's `open '>'` preserves the target's mode. Measured:
every workflow file in this task directory is **`0600`** under `umask 0077`. So the requirement
as written turned every task document group- and world-readable on the first `status_set` — a
silent, permanent widening produced by a line-ending change, and a breach of NFR4's own "no
file's recorded permissions are widened" that NFR4 structurally cannot catch, because workflow
files are not in `script-hashes.json`. Two lenses found it independently, and robustness
supplied the shape: every writer of CwF's **own** artefacts passes `mode => 0600` explicitly;
only the **host-visible** writers take the default. The requirement now preserves the target's
mode by `stat`, which is stronger than the norm — it cannot widen even a deliberately chosen
`0640`.

**A requirement I wrote turned out to be unsatisfiable.** "The base-path validator is shared,
not restated" reads as a citation; it is a deliverable. `doc_pathspec` is a **private sub in a
script** (`security-review-changeset:1493`), returns git pathspec magic rather than a bare
validated value, and `grep -rn "base-path" .cwf/lib/` returns **nothing**. "Share it" therefore
means extract, repoint, and register — with FR8's own warning that an unregistered module
passes `cwf-manage validate` silently. Left as written, an implementer satisfies the words with
a copy and a comment.

**One challenge was right on the fact and wrong on the conclusion, and both halves are
recorded.** Improvements measured that git does *not* normalise a lone CR — confirmed
independently here: under `* text=auto eol=lf`, `crlf.md` reaches the index as `a \n b \n`
while `cr.md` stays `x \r Y \r`. So FR4a's attribution of lone-CR acceptance to "git `input`
semantics" was wrong. The requirement stands anyway, because the owner enumerated the three
terminators directly — an explicit instruction is a stronger warrant than the analogy, not a
weaker one. The mis-attribution is exactly what invited the conclusion that the clause was
unentailed and could be dropped to shed its costs, so the correction says so in place.

**Two lenses caught the plan asserting standards it already failed.** NFR5 required a caller
to distinguish "unclosed fence" from "no such section", then accepted a write that merely
"fails visibly" — which today's code passes, dying with the *identical* message in both cases
(`TaskState.pm:322`). And FR1 named two donor disagreements, gave the line-ending half a
category, fixtures and a dedicated bullet, and gave the frontmatter half only "state it" —
a criterion satisfiable while either donor's behaviour silently moves. Both are now held to
the same standard as their siblings.

**⚠ Three items are put to the owner rather than decided here:**

1. **A per-directory `<base-path>/.gitattributes`** containing the literal `* text eol=lf`,
   instead of the config-derived host-root entry. Measured by the reviewer to give the same
   effective attributes. It dissolves the base-path derivation, the validator extraction
   (security's blocking finding), the `@ALLOWED_DEST_PREFIXES` change, the fail-safe branch
   **and** the staleness problem — at the cost of covering only the task tree and being less
   discoverable at the repo root. Not taken unilaterally because the host-root append route
   was affirmed by the owner this session.
2. **Section scoping as composition** (`within($section_re)` over the walk, `from_file`/
   `from_lines` as two doors) — the backlog's own root-cause diagnosis, which FR4 excludes.
   FR4 rejects the *flag* reading correctly but never engages the *composition* reading, so
   the narrowing should read as a decision rather than as an absence of alternatives.
3. **Splitting the line-ending contract from the fence convergence.** Re-deriving the
   Decomposition Check (which had been carried over verbatim from before a third of this
   document existed) shows it is genuinely separable. Declined here with a stated reason —
   one differential sweep, and the merge cost of whichever half lands second — plus a
   mitigation: FR6 keeps the two delta classes separately categorised.

**Mechanical check (step 0b)**: 3 findings, all `path-advisory`, all adjudicated as
correct-to-surface and not defects — `../implementation-guide` and `../../implementation-guide`
are quoted *from* `TaskPath::find_base_dir`'s probe sequence, and `docs/tasks` is the
illustrative non-default `base-path`.

### Security Review

**State**: findings

Summary: the mandated atomic writer chmods to 0644, so adopting it silently widens every task document from owner-only to world-readable; the validator the plan says must be shared lives in a script and returns pathspec globs, so the only reachable implementation is the copy it forbids; and the append-only merge strategy leaves a stale line-ending declaration over a directory the tool no longer owns when the configured path changes.

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/requirements/5f763d1c3c92/security.md`

### Best-Practice Review

**State**: findings

Summary: the module POD is made the sole home for the write/encoding contract but no criterion checks that POD parses, and the environment and caller-interface halves of that contract have no named section to live in

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/requirements/5f763d1c3c92/best-practice.md`

### Improvements Review

**State**: findings

Summary: accepting lone CR is attributed to git input semantics but git demonstrably leaves lone CR alone (measured), and that unentailed widening is what forces a host-file line-renumbering exposure, an extra comparison axis and a trust-boundary divergence the plan cannot close; the config-derived git-attributes entry needs three new pieces of machinery in a tool that reads no config today, where a literal attributes file inside the directory it governs gives the same measured outcome; and the decomposition analysis was carried over verbatim from before a third of the requirements existed

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/requirements/5f763d1c3c92/improvements.md`

### Robustness Review

**State**: findings

Summary: FR4a mandates atomic_write_text whose default mode 0644 silently widens every 0600 workflow file, with no mode/ownership clause and no criterion covering it; frontmatter is named as one of the two donor disagreements but gets no fixture, no FR6 category and only a "state it" criterion where CR got all three; status_set's idempotent no-op path leaves a CRLF file CRLF while reporting success, unseen by AC3a and AC3a-ro; and NFR5's write-side acceptance ("fails visibly") passes on today's indistinguishable die message.

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/requirements/5f763d1c3c92/robustness.md`

### Misalignment Review

**State**: findings

Summary: the existing general-purpose fence-aware markdown module and its three consumers are never named, so the plan reads as authorising a new module beside it where the source backlog entry says the fix is a lines-taking variant of the existing one; a hash-registered in-tree doc still names a different canonical fence copy

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/requirements/5f763d1c3c92/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All FRs and NFRs addressed. Two exceptions, both decided rather than dropped:

- **FR4's exclusion of section scoping was overruled by the owner** mid-design.
  The *flag* reading FR4 rejected stays rejected; the *composition* reading was
  adopted, and `section_bounds` is now the one section-scoping rule with
  `has_section` and `find_field_line_lines` composed onto it. This file was
  deliberately **not** amended — git history carries the override, per the
  owner's instruction that later edits show the way.
- **AC2-redos was amended in place** (the only change ever made to this file
  after its first review round): the "possessive quantifiers or an atomic group
  PLUS negated character classes" conjunction was unsatisfiable alongside the
  design's verbatim-port constraint and unnecessary on measurement. Restated as a
  structural argument plus a scaling assertion.

NFR1 came in at **+30%**, over its 20% advisory budget, argued rather than
accepted silently and replicated in a second pass.

## Lessons Learned
- **A generic security recipe imported without checking it against the actual
  patterns cost a requirements re-run.** AC2-redos demanded possessive
  quantifiers or an atomic group. Catastrophic backtracking needs two repetition
  operators whose character sets **overlap**; here the operands are `` ` `` and
  ``[^`]``, complementary by construction, so there is exactly one way to split
  any input. Measured linear at n=1,000/10,000/100,000. Adding the constructs
  would have changed matching semantics for no gain.
- **An acceptance criterion should name the property, not the mitigation.** The
  original named a *technique*; the amended one names the structural reason plus
  the scaling observation that would falsify it. The second survives a design
  that reaches the property another way.
- **An exclusion can be right about one reading and wrong about another.** FR4
  rejected section scoping as a *flag* — correctly. It also excluded section
  scoping as *composition*, which was a net reduction and one subject up from the
  rule this task existed to converge. Saying which reading an exclusion is about
  would have avoided the override.
