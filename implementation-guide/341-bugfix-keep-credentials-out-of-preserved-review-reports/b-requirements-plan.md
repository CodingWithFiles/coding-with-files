# Keep credentials out of preserved review reports - Requirements
**Task**: 341 (bugfix)

## Task Reference
- **Tracker ID**: internal-341
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/341-keep-credentials-out-of-preserved-review-reports
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Keep credentials out of preserved review reports.

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

## Trade-offs
Useful over Correct, by about 3×: a credential with no distinctive shape is missed, so that
ordinary reports are never altered or stopped. A control that misfires on hashes and run
keys would be switched off, and then it catches nothing.

Owner's strikes: none

Terms used below:
- **report**: a [preserved report](../../.cwf/docs/glossary.md#preserved-report).
- **covered credential**: a value of a kind listed under FR3.

## Functional Requirements
### Core Features
- **FR1** (security; named by the owner): No covered credential that a reviewer quotes is in
  the report when it is first written to the task directory, so none can be staged,
  committed or published from it.
  - *Dropped — purpose*: everything; no existing step matches a credential. *Task*: its
    reason to exist.
- **FR2**: A report that quoted a covered credential is still preserved and its round still
  seals. Only the credential is replaced, by the name of its kind; the rest of the report,
  its verdict block included, is unchanged.
  - *Dropped — purpose*: a quoted credential, which hostile input can induce, costs the whole
    review round. *Task*: one design choice, replace rather than refuse.
- **FR2a** (security): When a value is replaced, the preserve step's output names the
  reviewer and the kind, and says that the credential must be treated as exposed.
  - *Dropped — purpose*: a credential that is still live, and still in the file the reviewer
    read, is noticed only by someone who reads the report. *Task*: one line of output.
- **FR3**: The covered kinds are those recognisable from the value alone: a PEM private key,
  and a token whose issuer gives it a fixed, distinctive prefix. At least these are covered:
  PEM private keys (OpenSSH's included), AWS access key ids, and GitHub, GitLab, Slack,
  Anthropic, OpenAI, Google API and Stripe live secret keys. Passwords, and values
  recognised only by a nearby word such as `key:`, are not covered.
  - A private key is key material joined to a BEGIN or an END marker, whatever the layout:
    either marker may be missing, its lines may carry a prefix (a quote mark, a diff sign, an
    indent, a line number), and it may stand on one line with escaped newlines.
  - The design lists each token format covered, with the source it was checked against.
  - *Dropped — purpose*: FR1 has no testable meaning. *Task*: the boundary that keeps it small.
- **FR4**: None of the reports tracked at this task's baseline (4501) is altered by the
  inspection, unless the match is a real credential.
  - *Dropped — purpose*: reports lose evidence such as hashes, and nobody notices. *Task*:
    the measure that shows the kinds in FR3 are safe to match.
- **FR5**: FR1 to FR4 hold on an install with no privacy scanner configured.
  - *Dropped — purpose*: every install that has not set up a scanner stays exposed, as the
    default is none. *Task*: one constraint on where the inspection sits.
- **FR6** (named by the owner): The question "should we use gitleaks (or similar)?" is
  answered in this task's design, with the reason and the measurements behind it.
  - *Dropped — purpose*: nothing. *Task*: an answer the owner asked for.
- **FR7**: The glossary's "preserved report" entry says which kinds are covered, what is not,
  and what the inspection reaches. No other shipped document contradicts it: the privacy
  section of `security-review.md` points to it, and `plan-review.md` no longer says that
  whatever a reviewer quotes is committed. The entry says explicitly that:
  - an AWS secret access key is not covered, even where its id beside it was replaced;
  - a split or encoded value is not caught, nor are lines from the middle of a private key
    quoted with neither marker;
  - a replaced value means that the credential needs rotating and the text around it checking.
  - *Dropped — purpose*: a reader takes a report for free of secrets when it is not. *Task*:
    a few lines of prose.

### User Stories
- **As the** owner of a public repository **I want** a credential that a reviewer quoted
  removed before it is committed **so that** nothing I cannot un-publish is published while
  I am not watching.

## Non-Functional Requirements
### Security (NFR4)
- **NFR4a** (security): Nothing CwF prints, logs or commits while handling a covered
  credential contains it, in whole or in part. Anything CwF copies from a report, such as
  its summary line, comes from the cleaned text.
  - *Dropped — purpose*: the control becomes a second way to leak. *Task*: a test on each
    output route.
- **NFR4b** (security): If the inspection cannot be carried out, the report is not preserved
  and the reason is printed.
  - *Dropped — purpose*: a fault silently removes the protection. *Task*: one failure branch;
    the preserve step already refuses in this way for locations and terms.

Performance, usability, maintainability and reliability: none of this task's own; the
standing requirements cover them.

## Constraints
- Perl core modules only in what ships.
- A sealed report body cannot change afterwards.
- The hand-back hook and the preserve step must produce the same bytes from one report.
- No real or realistic credential is committed as a test sample, since a host's push
  protection may refuse it.

**Not in scope**:
- Text that a reviewer did not write: commits, commit messages, phase files, the author's own
  text in a report, and history. If the design's mechanism reaches any of them at no added
  cost, the design states the effect on each, the history rewrite above all.
- The reviewer's raw report in scratch, and the session transcript. Both stay on the
  machine, outside git.
- Rewriting reports already committed: none holds a credential that was found.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Acceptance Criteria
- [ ] AC1a (FR1, FR2, FR3), on the replacement alone: one sample of each format the design
      lists, in prose, in a code fence and in the verdict block's summary line, is replaced
      by its kind's name; no part of its secret is left, and every other byte is the same.
      For private keys the samples include one with no END line, one with no BEGIN line, one
      on a single line with escaped newlines, and one each with `> `, diff, indent and
      line-number prefixes; findings and a verdict block after it survive.
- [ ] AC1b (FR1, FR2, FR2a, FR5), end to end, once with a privacy scanner configured and once
      without: a report holding several kinds is placed by the hand-back hook, accepted
      unchanged by the preserve step and by a re-run of it, and sealed. The committed report
      holds no part of any secret, and the output carries FR2a's notice.
- [ ] AC2 (FR4): every report tracked at the baseline, and a near-miss set (a token prefix
      alone, a pattern that matches tokens, and a BEGIN line followed by, and an END line
      preceded by, text that is not key material), comes out of the inspection byte for byte
      the same, except where a match is a real credential, which is reported to the owner by
      file, line and kind only.
- [ ] AC3 (NFR4a): in the runs of AC1b and AC4, no part of any sample's secret is in stdout,
      stderr, CwF's logs or any file written to the task directory.
- [ ] AC4 (NFR4b): with a report that quotes a sample, no privacy scanner configured and the
      credential inspection itself failing, neither
      writer puts the report in the task directory: the hand-back hook logs the reason, and
      the preserve step prints it and exits non-zero. This uses the existing refusal route;
      no test-only switch ships.
- [ ] AC5 (FR6, FR7): the design records the gitleaks answer with its measurements, and the
      three documents say what FR7 asks.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every requirement is met; the owner struck none.

## Lessons Learned
Replacing rather than refusing keeps the review round, so hostile input cannot cost one by quoting a credential.
