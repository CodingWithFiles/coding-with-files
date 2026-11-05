# Review block write keeps the wf file's UTF-8 - Requirements
**Task**: 303.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.1-review-block-write-keeps-the-wf-files-utf-8
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define what "one consistent, decode-once/encode-once way to read and write" means for CwF
Perl, and how it is accepted.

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
Terms. **Channel**: anything CwF Perl reads or writes as text: files, git and other
subprocess output, STDIN/STDOUT/STDERR, `@ARGV` and environment values. **Text**: content
handled as characters. **Bytes**: content used as bytes (hashing, binary blobs, byte
offsets, every filesystem name, whatever channel it arrived on: `-z` git output,
`@ARGV`, environment values, hook payloads, `readdir`/`glob`; and repository content
copied verbatim, such as a changeset's diff body, which CwF does not control). **CwF Perl**: `.cwf/lib`, `.cwf/scripts` (helpers,
hooks, migrations) and `t/`.

Owner decisions (2026-10-13, at this phase's review round 1):
- *Model*: encoding is explicit at the boundary, independent of the environment. The
  `PERL5OPT=-CDSLA` encoding rule in `docs/conventions/perl.md` and
  `docs/conventions/git-path-output.md` is replaced, not kept beside the new one.
- *Channels*: every channel above is in scope, hooks included.
- *Invalid UTF-8*: strict where written back or integrity-checked; lenient (substituted,
  never written back) for display-only text.
- *Writes*: one write method with two modes, atomic replace and append.

### Core Features
- **FR1**: A v2.2 review round leaves every character of the phase file outside its
  review block unchanged, non-ASCII included.
- **FR2**: CwF Perl reads a text channel by one method, which decodes UTF-8 exactly once:
  files and subprocess output at each read; `@ARGV` and the standard streams once, at
  script entry (never in a module); environment values where they are used as text.
- **FR3**: CwF Perl writes a text channel by one method, which encodes to UTF-8 exactly
  once. Files are written in one of two modes: replace (a failed write leaves the target
  as it was) or append (logs and ledgers). Lock files keep their own handling.
- **FR4**: Git output read as text goes through FR2; `-z` path output used as paths stays
  bytes, per `docs/conventions/git-path-output.md`. Every filesystem name, from any
  channel, reaches the filesystem in its original byte form; where it is also compared or
  displayed as text, the comparison uses the same form as the open, and a name that is
  not valid UTF-8 still opens, displayed with substitution.
- **FR5**: FR1–FR4 hold whatever `PERL5OPT`, `-C` flags or the locale say, in a script
  and in a module alike.
- **FR6**: Strictness follows where the text goes, not where it came from. Text that
  reaches a file, or decides a gate or verdict, is refused when not valid UTF-8 (anywhere
  in the content), naming its source; it is never written with substitutions. Text that
  only reaches the terminal (display) decodes with substitution. A reviewer report that
  fails strict decoding classifies as `error`, never as an earlier block's verdict or
  `no findings`, and its summary is not transcribed (only its report path). A refused read
  is distinct from an absent or empty one, and is never reported as either. An integrity
  check that meets a refusal reports an error, never a pass.
- **FR7**: The review-round write and the v2.2 migration (`migrate-v2.1-to-v2.2`) check every input they will refuse
  before their first write, and if either fails part way it reports which files it wrote
  and which it did not. Other multi-file runs rely on FR3 replace mode and git state.
- **FR8**: The FR2/FR3 methods build on, and replace, the existing readers and writers
  (`CWF::ArtefactHelpers::atomic_write_text`/`read_file_raw`/`read_json_file`,
  `CWF::Common::read_regular`/`read_free_text_file`/`capture_git`, and the local copies in
  helpers); none is left beside them.
- **FR9**: A converted site keeps every open-time and write-time protection it has today:
  symlink refusal, non-regular-file refusal, size bound, short-read check, and a written
  file's mode (explicit or preserved, never the umask default).
- **FR10**: A gating hook's allow/deny decision is unchanged on input that is malformed or
  not valid UTF-8 on any channel it reads (STDIN, `@ARGV`, environment, files): it stays
  fail-closed.
- **FR11**: Any I/O primitive, or explicit `encode`/`decode` call (`Encode` and the
  `utf8::` forms), in CwF Perl outside the FR2/FR3 methods, the script-entry call, and
  the named bytes sites (each with its reason) fails `cwf-manage validate`. The
  check is an allowlist, not a list of known bad forms; it is a rule in
  `CWF::Validate::PerlConventions`, the bytes sites are an exemption set there in its
  existing style, and its scan roots extend to `t/`.
- **FR12**: The rule is stated once, in `docs/conventions/perl.md`, replacing its
  `PERL5OPT` I/O rule and the matching claim in `docs/conventions/git-path-output.md`.
  The code that enforces the old rule (`CWF::Common::check_perl5opt` and its callers, the
  `env.PERL5OPT` install in `cwf-claude-settings-merge`, the validator's `PERL5OPT`
  remediation messages) is removed, or kept with a stated reason. No shipped doc or skill
  keeps the old rule (`INSTALL.md`, the `cwf-init` skill,
  `.cwf/docs/skills/security-review.md`, `.cwf/docs/reference/cwf-markdown-reader.md`):
  each is updated or keeps a stated reason.

### User Stories
- **As a** CwF maintainer **I want** one way to read and write **so that** a new writer
  cannot reintroduce double encoding.
- **As a** CwF user **I want** my workflow files' non-ASCII text left intact by every
  helper **so that** reviews and records stay readable and checks stay green.

## Non-Functional Requirements
### Performance (NFR1)
- No helper's run time grows noticeably.

### Usability (NFR2)
- An FR6 or FR11 failure names the source (file, channel or code line) and what to do.

### Maintainability (NFR3)
- The methods are few and small; every converted site gets simpler or stays the same.

### Security (NFR4)
- Covered by FR6, FR9 and FR10; hashes per `.cwf/docs/conventions/hash-updates.md`.

### Reliability (NFR5)
- Covered by FR3 (replace mode, atomic per file), FR6 and FR7.

## Constraints
- Core Perl modules only; macOS system Perl.
- The parent's plan phases resume only after this subtask's f-.
- Until f- lands, plan-review rounds here and in 303 corrupt their phase file; each is
  repaired by a scratch script after its round.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one concern, I/O
- [x] **Risk**: Are there high-risk components that need isolation? Yes: FR9, FR10
- [ ] **Independence**: Can parts be worked on separately? No: one shared method

One signal; no decomposition.

## Acceptance Criteria
- [ ] AC1: A v2.2 review round over a phase file holding em dashes, en dashes and `§`
      leaves them byte-identical (FR1)
- [ ] AC2: A non-ASCII file round-trips byte-identically through the FR2 reader and each
      FR3 write mode, in a script and in a module, under `PERL5OPT=-CDSLA`, `PERL5OPT`
      unset, and `LC_ALL=C`; including a file with no final newline and one with a BOM
      (FR2, FR3, FR5). Callers are covered statically by FR11
- [ ] AC3: Non-ASCII on STDIN (a hook payload), STDOUT/STDERR and `@ARGV` arrives and
      leaves as the same characters (FR2, FR3, FR5)
- [ ] AC4: Git output with a non-ASCII commit message and path reads back as the same
      characters, and as the same bytes where used as a path; a non-UTF-8 commit message
      is displayed with substitution, not refused, and is not written into any file with
      substitutions (FR4, FR6)
- [ ] AC4a: A repository root and task path containing non-ASCII (and one filename that
      is not valid UTF-8) work under each FR5 environment (FR4, FR5)
- [ ] AC4b: A reviewer report with invalid UTF-8 in its summary or just before its
      verdict block classifies as `error`, and its summary is not transcribed (FR6)
- [ ] AC5: An invalid sequence mid-file in a file CwF rewrites is refused, naming the
      file, before any write of the run; a gate reading it reports an error, not absent
      or pass (FR6, FR7)
- [ ] AC5a: An injected write failure on the second file of a review-round write, and of
      a `migrate-v2.1-to-v2.2 --write` run, reports which files were written and which
      were not (FR7)
- [ ] AC5b: A changeset run over a window containing a non-UTF-8 file exits successfully,
      and that file's diff appears in the `.out` byte-for-byte as git produced it; any
      omission is a changeset record line naming the path, never silent (Bytes, FR6)
- [ ] AC6: A gating hook fed invalid UTF-8 on each channel it reads (STDIN, `@ARGV`,
      environment, files), one at a time, still denies (FR10)
- [ ] AC7: The FR11 check passes only the allowlisted primitives; seeded bypasses fail
      it, at least: plain/2-arg `open`, `>>`, pipe open, backticks/`qx`/`readpipe`,
      `sysopen`/`sysread`/`syswrite`, `binmode` in a module, `IO::File->new`,
      `IPC::Open2/3`, `File::Temp`, and an `encode`/`decode` call outside the methods
      (FR11)
- [ ] AC8: Every converted site keeps its FR9 protections (a test per protection), and the
      existing sealed records and disposition digests still verify (FR8, FR9)
- [ ] AC9: The phase files written by affected rounds (303 and 303.1) contain none of the
      double-encoded forms of the em dash, en dash or `§` (FR1)
- [ ] AC10: `docs/conventions/perl.md` states the rule, no shipped doc, skill or
      convention keeps the old one, and the old rule's enforcement is gone or its
      retention reasoned (FR12);
      `prove -rQ t/` and validate pass

## Review: requirements

Run key: `1ee158190912-1791925434`

### Improvements Review

**State**: findings

Summary: the round-trip acceptance test runs once per writer site to catch callers that encode before writing, but nothing stops a future caller doing the same; adding explicit encode/decode calls to the validator's allowlist rule catches that statically and lets the test cover the one write method once per mode

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/plan-reviews/requirements/1ee158190912-1791925434/improvements.md`

### Misalignment Review

**State**: no findings

Summary: the old PERL5OPT encoding rule is now retired in every shipped doc and skill as well as the code, and the other round-3 fixes reuse existing mechanisms; nothing duplicates or contradicts existing conventions

### Robustness Review

**State**: findings

Summary: the requirement to check inputs before writing and to report a part-way failure names "the migration" when three exist, and only the review-round write is tested; the test that a changeset with a non-UTF-8 file stays usable has no checkable pass condition (should require its diff copied byte-for-byte)

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/plan-reviews/requirements/1ee158190912-1791925434/robustness.md`

### Security Review

**State**: findings

Summary: a changeset containing a non-UTF-8 file only has to stay usable, so an implementation may drop that file's diff silently, letting code saved in Latin-1 escape review; require its diff verbatim or an omission record naming the path

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/plan-reviews/requirements/1ee158190912-1791925434/security.md`

### Best-Practice Review

**State**: no findings

Summary: explicit strict UTF-8 at every boundary, substitution only for display, filesystem names and copied diff content kept as bytes, no two-arg open, and fail-closed hooks all match the Perl I/O and hook guidance; round 3's narrower partial-failure reporting and wider hook tests conflict with nothing

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every AC met (g- table); NFR1 could not be compared, as no baseline was taken.

## Lessons Learned
An NFR with a "before" figure needs that figure recorded when the requirement is written.

## Review: Owner Choice (Waived)

**State**: waived

rounds converged; round-4 fixes tighten acceptance tests only; c- review sees them

```text
round 1ee158190912-1791925434 digest-of-round 168f9cefef20
superseded re-review
digest 4694f843514a
```
