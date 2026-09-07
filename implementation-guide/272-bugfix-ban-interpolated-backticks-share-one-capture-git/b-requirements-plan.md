# Ban interpolated backticks, share one capture_git - Requirements
**Task**: 272 (bugfix)

## Task Reference
- **Task ID**: internal-272
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/272-ban-interpolated-backticks-share-one-capture-git
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Ban interpolated backticks, share one capture_git.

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

## Resolved Owner Decisions

Recorded here rather than numbered as requirements: both were put to the owner during
the requirements review round and answered. They bound FR5 and FR10 respectively.

1. **Migration set — all seven copies are retired, `cwf-detect-merges` included.** The
   owner chose the full set knowing the cost: `cwf-detect-merges` loads only `POSIX`
   today and gains a `use lib` + `CWF::Common` load, in a helper whose contract is
   never to abort its caller. FR5 therefore carries an **empty** exception list, and
   FR2 is what keeps the no-abort contract intact across the change.
2. **The FR4(a) threat-model correction is in scope.** `.cwf/docs/skills/security-review.md`
   is the FR4(a) detection surface for Perl the new rule never scans — everything
   outside `.cwf/`, in every repository CwF is installed into. Correcting it is FR10.

## The Current State This Task Changes

Recorded here because every requirement below is stated against it, and a reader who
does not have these variants in front of them cannot judge whether "behaviour
unchanged" has been met. The counts are the reviewed, corrected ones: **seven** copies
across **six** files, in **five** incompatible return encodings.

| Site | Signature | Fork failure | Non-zero exit | Signalled child |
|---|---|---|---|---|
| `alignment-resolve:646` | `(@args)` → `($out,$code)` | `('', -1)` | `($?>>8)\|\|1` | reported as 0 — **indistinguishable from success** |
| `cwf-detect-merges:41` | `(@args)` → `($out,$?)` | — | raw `$?`, undecoded | caller must decode; none does |
| `plan-round-resolve:516` | `(\%opt,@args)` → `($out,$code)` | `('', -1)` | `WEXITSTATUS` | `('', -2)` — **the only copy that gets this right** |
| `plan-mechanical-check:386` | `(@args)` → `($blob,$code)` | `(undef, -1)` + warn | `$?>>8` | reported as 0 |
| `security-review-changeset:733` | `(@args)` → `$out` | `exit 1` | `exit 1` | `exit 1` |
| `security-review-changeset:762` | `(@args)` → `($out,$ok)` | `('', 0)` | `('', 0)` | `('', 0)` |
| `cwf-manage:79` | `(@argv)` → `(\@chomped,$code)` | `die_msg` | `$?>>8` | reported as 0 |

**The existing primitive this builds on.** `CWF::Common::run_quiet` (`Common.pm:279`) is
already a shell-free list-form runner: fork/exec, `POSIX::_exit(127)` in the child per
the Task-159 convention, and a list-context return of `($code, $raw_status)` documented
**specifically** so a caller can tell signal death from exit 0. It discards output; that
is the only reason it is not already the answer. It is the sibling the new function must
be, not a precedent to work around.

Three invocations additionally build a shell command string from a variable:

| Site | Form | Quoting |
|---|---|---|
| `.cwf/lib/CWF/Versioning.pm:278` | `git tag -l '<interpolated>'` | single-quoted — a value containing `'` escapes |
| `.cwf/lib/CWF/TaskPath.pm:933` | `git branch --list '<interpolated>'` | single-quoted — same |
| `.cwf/scripts/command-helpers/task-workflow.d/delete:167` | `git rev-parse <interpolated>` | **unquoted** — whitespace splits, metacharacters execute |

**Stderr is currently a shell behaviour.** Every capture above suppresses or redirects
stderr *inside* the command string — mostly `2>/dev/null`, but `checkpoints-branch-manager:23`
and `context-manager.d/location:14` use `2>&1` and **fold stderr into the captured
value**. That redirection is performed by the shell and disappears the moment a site
becomes a list-form spawn. `cwf-manage:79` already records the same point in its own
header comment. This is why FR1 must state a stderr disposition and FR3 must make it
per-call: without it, "behaviour unchanged" is not a testable claim.

## Functional Requirements
### Core Features
- **FR1 — One capture, one contract, stated in full.** A single git-capture entry point
  exists in `CWF::Common`, as the output-capturing sibling of `run_quiet` and sharing its
  child-exit convention. Its contract states, at its definition:
  - **Four outcomes, distinguished**: the child could not be started; the child did not
    exit normally; the child exited non-zero (with the status); the child exited zero
    (with its output).
  - **The exit/signal distinction is drawn by `POSIX::WIFEXITED`/`WEXITSTATUS`**, never by
    shifting `$?`. `$? >> 8` is 0 for a signal-killed child, which is the defect itself;
    an implementation that hand-shifts can otherwise pass a black-box outcome test while
    reproducing the bug.
  - **Stderr disposition is part of the contract**: discarded by default, with a per-call
    option to merge it into the captured output, because two current sites depend on the
    merge.
  - **Output is raw bytes**, `:raw` on the handle, not decoded text. `PERL5OPT=-CDSLA`
    sets process-wide default layers, so a piped `open` would otherwise acquire decoding
    that the backtick sites did not have, and a non-ASCII ref name is exactly where
    "byte-identical" and "correctly decoded" diverge.
  - **All four outcomes are returned, not thrown.** Recorded rather than left implicit:
    a non-zero git exit is an ordinary expected result at several call sites (`git grep`
    returns 1 for no match), the callers already reason in return codes, and FR2 requires
    the function never to terminate. The cost is accepted — a returned failure can be
    ignored where a thrown one cannot — and FR5's per-site tests are what cover it.
  - **One collapse is accepted and stated**: a failed `exec` after a successful fork
    reports 127 via `POSIX::_exit`, indistinguishable from git's own 127. This is
    unavoidable across a fork boundary; it is named so FR1's "no outcome collapses" is
    read as the four outcomes above, not as a claim about 127.

  *Acceptance*: each of the four outcomes is reachable in a test and yields a distinct,
  documented result. The signal case is induced by a stub executable earlier on `PATH`
  that signals itself, or by invoking the capture on a non-git command that does — the
  mechanism is named in the testing phase and reused by each caller's test. The
  fork-failure path is exercised by injected failure at the one `open`/`fork` call the
  sub makes; if that proves impractical it is **documented as untested and why**, never
  silently skipped.
- **FR2 — Fatality belongs to the caller.** The shared entry point never terminates the
  program. A caller that aborts today continues to abort, by its own decision at its own
  call site. This is what preserves `cwf-detect-merges`' never-abort contract now that it
  loads shared code.
  *Acceptance*: `security-review-changeset`'s abort path still aborts with the same exit
  status, demonstrated by test; the shared function contains no exit or die path.
- **FR3 — Working directory, environment and stderr are opt-in.** A caller that asks for
  none of the three gets the behaviour it has today, byte for byte.
  *Acceptance*: for every migrated call site, the child's working directory, environment
  and stderr destination match what that site produced before the change. The two sites
  that fold stderr into their output still do.
- **FR4 — No interpolated value reaches git through a shell.** No git invocation under
  the scanned Perl roots constructs its command by interpolating a value into a shell
  string. A ref, tag, branch or path containing a space, a quote, `$`, `;`, `*` or a
  newline is passed as one argument with those bytes intact.

  **This is an interpolation ban, not an operator ban** — corrected from an earlier
  draft that read "every git invocation … passes its arguments to the process directly",
  which would have mandated converting roughly fifteen non-interpolating backtick
  invocations, contradicted this file's own bootstrap-helper constraint, and been
  untestable as written. Non-interpolating captures are outside FR4 and stay as they are.

  *Acceptance*: the three sites in the table accept such values and return the same
  answer they return for a benign value; a value that would have escaped the old quoting
  does not execute.
- **FR5 — Seven copies retired, exception list empty.** All seven definitions in the
  table are removed and their callers use the shared entry point: `alignment-resolve`,
  `cwf-detect-merges`, `plan-round-resolve`, `plan-mechanical-check`,
  `security-review-changeset` (both), and `cwf-manage`. Each migrated caller's observable
  behaviour — output, exit status, what it treats as fatal, what it degrades on — is
  unchanged, except where FR1 makes a previously-invisible outcome visible.
  *Acceptance*: the existing test suite passes unchanged; no definition of the idiom
  remains beside the shared one; the sites that today cannot see a signalled child are
  the only behavioural differences, and each is covered.
- **FR6 — The interpolating form is reported if it returns.** The project's source
  validation reports a command capture that interpolates a value, naming the file and
  stating the fix. Backticks and the interpolating `qx` delimiter forms are covered; the
  non-interpolating `qx''` is not reported.

  **Stated limit, load-bearing**: this rule detects interpolating *captures* only. A
  `system("git … $x")`, an `exec` on a single string, or `open($fh, "cmd |")` carries the
  same FR4(a) threat and is **not** reported by it. Widening the rule to those call forms
  is deliberately out of scope here; the limit is stated so NFR4's closure claim is not
  read as covering them.

  *Acceptance*: a deliberately introduced interpolating capture is reported; the
  argument-passing equivalent is not; the check runs from the existing validation entry
  point, `CWF::Validate::PerlConventions::validate`.
- **FR7 — The rule ships clean, and survives the roots as they actually are.** No existing
  file needs an exemption entry for the report to be empty, and the file defining the rule
  does not violate it — including in the text of its own messages.

  The stripper (`PerlConventions.pm:497`) removes whole-line comments and POD but **not**
  string literals or trailing inline comments, and the roots already contain the shapes
  that break a naive pattern: `AgentScope.pm:209` holds a lone escaped backtick inside a
  double-quoted string (`index(";|&<>()\$\`", $ch)`), which a pairwise backtick regex
  pairs with the next backtick anywhere in the file; `PerlConventions.pm:268` and
  `plan-mechanical-check:298-364` carry backticked prose containing `$` inside message
  strings. The existing `-z` rule survives these only because it additionally anchors on
  `git <subcommand>`; a rule keyed on interpolation alone has no such anchor.
  *Acceptance*: validation reports zero instances at this task's tip with an empty
  exemption set, and the negative cases in AC5 are each demonstrated not to fire.
- **FR8 — The `-z` rule's coverage does not shrink.** `_find_git_captures`
  (`PerlConventions.pm:529`) matches literal spellings only — backticks, `qx` forms, and
  `open … '-|' … 'git' … <path-subcommand>` — and the whole block is gated by
  `return unless $is_script` (`:454`). So a call rewritten as `capture_git('ls-files', '-z')`
  matches nothing, and one that moves from a script into a `.pm` leaves the rule's scope
  entirely. Migrating path-emitting callers (`security-review-changeset`,
  `plan-mechanical-check`, `stop-uncommitted-changes-warning`) would silently disable the
  enforcement of `docs/conventions/git-path-output.md` while the test suite stayed green —
  a failure mode becoming quieter, which NFR5 forbids.
  *Acceptance*: a path-emitting call made through the shared entry point without `-z` is
  still reported.
- **FR9 — The rule has a documented home.** The convention the rule enforces is written
  into a convention file under the appropriate root — `docs/conventions/perl.md` is the
  existing home for this class — carrying an `## Index Entry` block, and the rule's `fix`
  message cites it. Every existing `@SOURCE_RULES` row does this; `alignment-resolve`
  derives the review-time convention set from those blocks, so a rule with no documented
  home is invisible to every future alignment review.
  *Acceptance*: the convention file carries the rule and its reasoning; the `fix` message
  names it; `alignment-resolve` emits it.
- **FR10 — The FR4(a) threat model matches reality.** `.cwf/docs/skills/security-review.md`
  § "(a) Bash injection / unsafe command construction" gains the interpolating
  capture spelling alongside its `system("<string>")` anti-pattern, and its parenthetical
  claim "no real instance in current CWF source" is corrected. That section is the FR4(a)
  detection surface for all Perl the new rule never scans — everything outside `.cwf/`, in
  every repository CwF is installed into — so for consumer code it is not a residual, it
  is the whole of the coverage.
  *Acceptance*: a reviewer reading only that section would recognise the three sites this
  task fixes; the section states no claim contradicted by the tree.

### User Stories
- **As a CwF maintainer** I want a branch or tag name containing whitespace or a quote
  to be handled as data **so that** a checkout path or ref I did not choose cannot
  change what command runs.
- **As a CwF maintainer** I want a git child killed by a signal to be reported as a
  failure **so that** a helper does not read a crash as a successful empty answer.
- **As the next person to add a git call** I want one capture function with a stated
  contract **so that** I neither copy a fork nor invent an eighth encoding.
- **As a reviewer** I want the interpolating form reported by the project's own
  validation **so that** catching it does not depend on my noticing it in a diff.
- **As a CwF consumer** I want the threat model's example to show the spelling that
  actually occurs **so that** a review of my own Perl can recognise it.

## Non-Functional Requirements
### Performance (NFR1)
- No new process is spawned that was not spawned before; the change is one of argument
  passing, not of process count. Removing the shell removes one `/bin/sh` per call at the
  three converted sites.
- **Preference, not a requirement**: the added rule should fold into the existing
  single-pass rule table rather than adding a traversal. Demoted from a requirement after
  review — it is an unmeasured optimisation over a few dozen files at review time, and R4
  ranks behind R2 and R3. If folding it in costs clarity, clarity wins.

### Usability (NFR2)
- A report from the new rule states the file, the offending construct and the correction,
  in the `@SOURCE_RULES` row shape the other rules use — `field`, `pattern`, `exempt`,
  `actual`, `expected`, `fix` — so it needs no separate explanation.
- The shared function's contract is stated once, at its definition, in enough detail that
  a caller does not need to read its body to know what a given return means.

### Maintainability (NFR3)
- Exactly one definition of the **capture function** exists under the scanned roots
  afterwards. This is not a claim about the backtick operator, which remains in
  non-interpolating use at roughly fifteen sites by design.
- Each migrated call site keeps its own reasoning about failure at the call site, where
  the disposition is decided, rather than pushing it into shared code.
- Exemption for the new rule follows the existing pattern — a hard-coded list in the
  module, a source edit visible in review, never an in-band marker anyone can add.

### Security (NFR4)
- Threat category FR4(a) is closed for **interpolating git captures** under the scanned
  Perl roots: no partly-controlled string is parsed by a shell in that form.
- The change introduces no new shell invocation, no new environment variable read, and no
  new file written outside the repository.
- The integrity manifest is updated in the same change as the files it covers, and
  recorded permissions are treated as a ceiling — never raised. `security-review.md` binds
  agent behaviour and is registered in `script-hashes.json`, so FR10's edit carries a hash
  update.
- **Stated limits, not claims of coverage.** Each is a thing this task does *not* make
  safe, and none may be read as done:
  - Shell scripts are outside the scanned roots and untouched.
  - Non-git command captures are untouched.
  - `system`/`exec`/piped-`open` single-string forms are **not** detected by FR6.
  - **Consumer-authored code outside `.cwf/` is never scanned at all.** The roots are
    `.cwf/scripts` and `.cwf/lib/CWF` — CwF's own shipped code. A CwF user's project Perl
    gets no coverage from this rule, which is precisely why FR10 exists.

### Reliability (NFR5)
- No failure mode becomes quieter than it is today. A condition that aborts continues to
  abort; a condition that degrades continues to degrade to the same value. FR8 exists
  because migration would otherwise breach this through the validator rather than the
  helpers.
- The one direction of change permitted is a previously-silent failure becoming visible
  (the signalled child).
- The contract is total: every path returns a defined result of the documented shape,
  never a bare `return` that binds to `undef` under list assignment. This is a property of
  *this* multi-value contract, not a general ban — a bare `return;` remains the correct
  failure idiom elsewhere.
- **A failed `close` or a read error on the pipe** is a distinct path from the child's
  status, is currently unhandled in all seven copies, and carries a defined result.

## Constraints
- Perl core modules only; POSIX targets; macOS system Perl must run it. `POSIX` is core,
  so `WIFEXITED`/`WEXITSTATUS` cost nothing. Perl::Critic is **not** core and is therefore
  ruled out as the enforcement mechanism, which is why FR6 is a bespoke rule row.
- Bounded by the existing scan roots: Perl under `.cwf/scripts` — **including
  `.cwf/scripts/hooks/`**, which holds three non-interpolating backtick captures
  (`pretooluse-planning-write-guard:109`, `stop-uncommitted-changes-warning:20`,
  `stop-stale-status-detector:36`) that are in scope and clean — and `.cwf/lib/CWF`.
- Helpers that run before library resolution cannot reach shared library code and keep
  their current form: `checkpoints-branch-manager:15,23`, `task-stack:14`,
  `context-manager.d/location:14`. They interpolate nothing, so FR4 does not reach them.
  `cwf-detect-merges` is **not** in this class — it has no `use lib` today by choice, not
  by necessity, and by owner decision it acquires one.
- `stop-stale-status-detector` is in `@GRANDFATHERED` for the existing rules; that
  exemption is not extended to the new rule by default.
- Recorded permissions are a ceiling; edited scripts return to their recorded mode.
- Out of scope, restated in full because an omission here reads as permission:
  **no git pre-commit hook**, and **no GitHub Actions workflow**. Both are deferred by
  owner decision recorded in `a-task-plan.md`, "Goal".

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — No.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — Triggered; unchanged from `a-task-plan.md`.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — No.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition — No; FR6/FR7 cannot land clean before FR4.

**Outcome**: 1 of 5. No decomposition. The review round grew the requirement set from
seven to ten but added no new concern — FR8/FR9 are consequences of the migration already
in scope, and FR10 is a two-line documentation correction.

## Acceptance Criteria
- [ ] AC1: A ref name containing a space, a single quote and a `;` is looked up correctly
      by each of the three converted sites, and executes nothing.
- [ ] AC2: A signalled child is detected once against the shared function, and each
      **distinct disposition** is asserted at a site that holds it — abort
      (`security-review-changeset`), degrade (`plan-mechanical-check`,
      `alignment-resolve`), and `cwf-detect-merges`' never-abort. Not once per caller:
      after FR1 there is one decode, so per-caller repetition buys the same evidence
      seven times.
- [ ] AC3: `security-review-changeset` still aborts on git failure with the same exit
      status.
- [ ] AC4: An introduced interpolating capture is reported by validation; the
      argument-passing equivalent is not.
- [ ] AC5: The detector does **not** fire on any of: a lone escaped backtick inside a
      string literal (`AgentScope.pm:209`); backticked prose containing `$` inside a
      message string; a backtick in a trailing inline comment; `qx''`. It **does** fire on
      `qx{}`, `qx()` and `qx[]` carrying interpolation.
- [ ] AC6: A path-emitting call through the shared entry point without `-z` is still
      reported by the `-z` rule.
- [ ] AC7: Non-ASCII bytes in a ref name survive the capture unchanged.
- [ ] AC8: Validation reports zero instances of the new rule at this task's tip, with an
      empty exemption set for it.
- [ ] AC9: `prove -r t/` green and `cwf-manage validate` OK, with the integrity manifest
      updated in-diff.

## Plan Review — requirements

Plan revision reviewed: `91bb76152fd020fd1efada7100e5e943d6264c7d`
Run key: `91bb76152fd0`

### Security Review

**State**: findings

Summary: the new validation rule catches only interpolating backtick/qx captures, so a shell-string system()/exec()/piped-open regression stays undetected while the security requirement claims the injection category closed

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/requirements/91bb76152fd0/security.md`

### Best-Practice Review

**State**: findings

Summary: shared git-capture contract fixes a return encoding without arguing against exceptions, never names WIFEXITED as the exit-vs-signal decode so a shifted-status implementation can pass the test and keep the bug, leaves output encoding unstated where a process-wide -C default can break the byte-identical guarantee, and makes an unmeasured single-traversal rule a requirement

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/requirements/91bb76152fd0/best-practice.md`

### Improvements Review

**State**: findings

Summary: one requirement mandates converting every shell-form git call under the scan roots, which contradicts the plan's own bootstrap-helper exemption and adds ~9 unrequested file conversions; an unadopted owner decision is numbered as a requirement; and the shared capture contract can be the existing correct copy rather than a new design

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/requirements/91bb76152fd0/improvements.md`

### Misalignment Review

**State**: findings

Summary: migrating git captures into a shared function makes them invisible to the existing textual -z validation rule, and the plan neither names the existing shared runner it should extend nor requires the new rule's convention to be documented

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/requirements/91bb76152fd0/misalignment.md`

### Robustness Review

**State**: findings

Summary: capture-fork inventory misses a seventh copy in cwf-manage; the "exactly one definition" and "every git invocation" requirements contradict the stated constraints and cannot pass; detector acceptance omits the false-positive cases already present in the roots (a lone backtick inside a string literal); migrating to a named shared function silently removes path-emitting calls from the existing -z rule's view while tests stay green; signalled-child criterion names no way to induce one; stderr disposition and pipe-close failure are uncovered observables

Report: `implementation-guide/272-bugfix-ban-interpolated-backticks-share-one-capture-git/plan-reviews/requirements/91bb76152fd0/robustness.md`

### Mechanical Reference Check

`plan-mechanical-check` reported 3 `path-advisory` findings — `Versioning.pm:278`,
`TaskPath.pm:933`, `task-workflow.d/delete:167` "does not exist". All three are false
positives: the files exist and the checker cannot resolve a `path:line` citation. Two
reviewers independently reached the same conclusion, and the same shape caused
`plan-round-resolve` to refuse those three source-history derivations for "path shape".
No plan change made.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None — both owner decisions resolved (see "Resolved Owner Decisions").

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All functional and non-functional requirements met; no requirement was descoped. The
standing requirements held: R4 (security) drove the one substantive in-flight addition,
`GIT_CONFIG_PARAMETERS` in the environment scrub, raised by the exec security reviewer and
verified independently before acceptance.

## Lessons Learned
The requirement that each caller's *observable behaviour including which failures are
fatal* be unchanged was the load-bearing one: it is what forced the delegating-adapter
shape rather than a single function trying to carry five return contracts. Writing it as a
behavioural constraint rather than a structural one is why the design had a defensible
answer.
