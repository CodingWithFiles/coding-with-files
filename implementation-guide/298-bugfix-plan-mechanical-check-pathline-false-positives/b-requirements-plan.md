# plan-mechanical-check path:line false positives - Requirements
**Task**: 298 (bugfix)

## Task Reference
- **Tracker ID**: internal-298
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/298-plan-mechanical-check-pathline-false-positives
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for plan-mechanical-check path:line false positives.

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
**Terms.**
- A **citation** is a backtick-quoted token in a plan file. The sanctioned forms are those
  in `docs/conventions/cross-doc-references.md`: `path`, `path:line`, `path:line-range`,
  `path#anchor`.
- A **line suffix** is `:` followed by one or more ASCII digits `[0-9]`, optionally
  followed by `-` and one or more ASCII digits, and it must end the token. Unicode digits
  do not count.
- The **cited path** is derived textually, in this order:
  1. remove everything from the first `#`;
  2. remove one line suffix, if present.
  Nothing is read or probed to derive it.

**Edge cases.** Each row is part of the contract.

| Citation | Cited path | Why |
|---|---|---|
| `p:12#a` | `p` | `#a` is removed first, which exposes `:12` |
| `p#a:12` | `p` | `#a:12` is removed |
| `p:0` | `p` | line values are not checked |
| `p:30-12` | `p` | line values are not checked |
| `p:` | `p:` | no digits, so not a suffix |
| `p:12:3` | `p:12` | only one suffix is removed |

**Requirements.**
- **FR1 — Line-suffixed citations of existing files are silent.**
  - If the citation exists in the repository exactly as written, it is silent. This keeps
    today's behaviour for a filename that genuinely ends in `:<digits>`.
  - Otherwise, if its cited path exists, it is also silent.
  - Duplicate citations are counted on the cited path, so `x/y.md:12` and `x/y.md:40`
    produce at most one finding.
  - AC: `x/y.md:12` and `x/y.md:12-30`, with `x/y.md` present, yield no path findings.
  - AC: each edge-case row above resolves to the cited path the table gives.
- **FR2 — Missing paths are classified on the cited path's basename, and only an
  unambiguous basename names a target.** A citation whose cited path does not exist is
  reported. What happens next depends on how many tracked files share its basename:
  - exactly one: report it in the strong ("likely a wrong path") class, naming that file;
  - none or several: report it in the weak class, naming no file.
  - AC: `wrong/dir/TaskState.pm:99`, with exactly one tracked `TaskState.pm`, is strong and
    names it. Before this task it was weak.
  - AC: `nope/SKILL.md`, with several tracked `SKILL.md`, is weak and names no `SKILL.md`
    path. Before this task it named an arbitrary one.
- **FR3 — Bare `file.ext:N` citations are checked, in `plan-mechanical-check` only.** A
  citation with no `/` is a candidate only when all of these hold:
  - it carries a line suffix;
  - its cited path has the shape `name.ext`, where `ext` begins with an ASCII letter;
  - some tracked file has that same extension.

  A candidate is reported, in the weak class, only when no tracked file has its basename;
  otherwise it is a shorthand citation and stays silent. This admission is local to
  `plan-mechanical-check` and does not widen the shared token extractor.
  - AC: `TaskState.pm:99` is silent; `NoSuchFile.pm:3` yields one weak finding.
  - AC: `example.com:443`, `localhost.localdomain:8080`, `v1.1:3`, `1.2:3` and `n/a` yield
    nothing.
  - AC: when the tracked-file listing is unavailable, bare candidates are skipped, not
    reported.
- **FR4 — Out-of-tree citations are not probed.** A citation or cited path with a `..`
  segment, or an empty interior segment (`a//b`), is not tested against the filesystem.
  A `.` segment and a trailing `/` are allowed (owner decision, 2026-10-05): neither can
  leave the tree, and committed plans cite `./t/...` and directories. It is reported in the weak class as not
  resolving within the repository. Today the probe follows `..` outside the repository, and
  whether a finding appears reveals whether the file exists.
  - AC: `../../etc/hostname` and `a/../../b.md` yield a weak finding without any filesystem
    probe of the joined path.
  - AC: `./<existing file>` and `a/./b` (existing) stay silent.
- **FR5 — `plan-round-resolve` derives the same cited path (owner decision pending).**
  `plan-round-resolve` derives source history from the same citations and strips only the
  anchor, so it misses the history of every `path:line` citation. It applies the same
  textual cited-path rule as FR1, and only that rule.
  - Its own refusal of unsafe paths still runs on the result.
  - Bare candidates (FR3) are not admitted.
  - AC: a plan citing tracked `x/y.md:12` and `x/y.md:40` has `x/y.md` as one source path,
    using one slot of its path cap.
  - Widens the goal beyond `plan-mechanical-check`; adopted by owner decision, 2026-10-05.

### Out of scope (deliberately)
- Validating that a line number lies within the file. It was not requested, and the scan is
  a path check.
- Any change to the symbol or standing-requirements checks, the output format, exit codes,
  or the run boundary.

### User Stories
- **As a** plan author **I want** my conventional `path:line` citations to pass the
  mechanical check **so that** the findings it reports are worth reading.
- **As a** plan reviewer **I want** a mistyped path to be reported in the strong class
  whatever citation form it uses **so that** real wrong paths stand out.

## Non-Functional Requirements
### Performance (NFR1)
- No additional repository scans: at most the one tracked-file listing the check already
  makes per run.

### Usability (NFR2)
- Finding wording stays as today for unchanged cases. The weak, no-target case says the
  path does not resolve without suggesting one.

### Maintainability (NFR3)
- The textual cited-path rule is defined once and used by both consumers.
- The decision of which tokens to admit stays with each caller, because they need
  different answers.
- The shared extractor's refusal set (TC-40) is unchanged by construction.

### Security (NFR4)
- Filesystem access is limited to the existence probe of in-tree cited paths (FR4). Nothing
  reads file contents.
- **Symlink escape closed (owner decision, 2026-10-05, reversing the earlier acceptance).**
  A cited path any prefix of which is a symlink resolving outside the repository is not
  probed. This covers any working-tree symlink, tracked or not. It is reported with the
  out-of-tree finding, and an existing or a missing outside target gets the same finding.
  - Why it was reversed: the risk was first accepted on the premise that it needed a
    *committed* symlink. The exec security review showed that the probe follows any
    working-tree symlink, so the owner chose to close it.
  - AC: a citation through an untracked link to an outside directory, and one through a
    dangling outside link, both give the out-of-tree finding. A link that stays inside the
    repository is an ordinary citation.
- Edited hash-recorded files have their recorded sha256 refreshed in the same commit, and
  recorded permissions stay a ceiling.

### Reliability (NFR5)
- The scan's existing fail-open, advisory behaviour is unchanged.

## Constraints
- Core Perl only; POSIX.
- `plan-mechanical-check`, `plan-round-resolve` and `CWF::MarkdownParser` are hash-recorded
  in `.cwf/security/script-hashes.json`.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No.

0 signals triggered.

## Acceptance Criteria
- [ ] AC1: every FR AC above is a test in `t/plan-mechanical-check.t`, or in
      `t/plan-round-resolve.t` for FR5.
- [ ] AC2: the regression tests for FR1 and FR2 are shown failing against the
      pre-fix code before the fix lands.
- [ ] AC3: as a smoke check, running the check on this task's own `c-` and `d-` plans
      reports no citation of an existing file.
- [ ] AC4: `prove -r t/` green; `cwf-manage validate` clean.
- [ ] AC5: the five BACKLOG entries named in `a-task-plan.md` are retired to CHANGELOG
      under Task 298.

## Plan Review — requirements

Plan revision reviewed: `03809ac38bd087b9c07749420723668d67e412c4`
Run key: `03809ac38bd0-1791193362`

### Security Review

**State**: findings

Summary: the existence probe the security NFR calls repo-contained follows ../ outside the repo, and widening the shared extractor for slash-less name.ext:N citations would change what plan-round-resolve feeds to git log, with nothing stating its allowlist stays the final check

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/requirements/03809ac38bd0-1791193362/security.md`

### Best-Practice Review

**State**: findings

Summary: line-suffix "decimal digits" needs pinning to ASCII [0-9] end-anchored, bugfix tests not required to fail before the fix, and edge cases (anchor/suffix order, :0, reversed range) left undefined

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/requirements/03809ac38bd0-1791193362/best-practice.md`

### Improvements Review

**State**: findings

Summary: sharing the whole citation rule with plan-round-resolve would feed bare file.ext:N tokens into its 8-path history cap; share only the line-suffix strip, and merge the duplicated basename-class and literal-probe requirements

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/requirements/03809ac38bd0-1791193362/improvements.md`

### Robustness Review

**State**: findings

Summary: bare file.ext:N admission reports every shorthand when git ls-files fails and catches host:port/version literals; line-suffix dedup and the 8-path history cap are unspecified across both consumers

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/requirements/03809ac38bd0-1791193362/robustness.md`

### Misalignment Review

**State**: findings

Summary: bare file.ext:N admission must stay local to plan-mechanical-check; folding it into the shared citation rule would widen the extractor's load-bearing refusal set and feed basenames to plan-round-resolve's history lookup

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/requirements/03809ac38bd0-1791193362/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- FR1–FR5 are implemented and tested.
- FR4 was narrowed by owner decision.
- The NFR4 symlink risk was first accepted, then closed in code at exec.

## Lessons Learned
The review moved bare-citation admission out of the shared extractor. Settling which rule is
shared and which stays local, at requirements level, avoided a design conflict.
