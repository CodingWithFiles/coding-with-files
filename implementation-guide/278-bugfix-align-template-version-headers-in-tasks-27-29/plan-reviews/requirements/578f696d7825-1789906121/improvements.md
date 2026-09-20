<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 278
     Plan revision: 578f696d7825ce9a26d5871ce8abf606324cfcd7   Run key: 578f696d7825-1789906121
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

All three findings applied.

1. **Bespoke fixture dropped.** FR4's demonstration is now a direct
   `detect_format($tmpdir)` call against a temp directory outside the repository
   (`t/taskpath.t:145-168` pattern), and the durable half became FR6: S7 in
   `t/task-reference-template-version.t` captures the warning instead of swallowing it.
   The reviewer offered this as optional; best-practice independently recommended the
   same edit, and the two together carried it. FR6 records that it widens the owner's
   "18 lines of task records" framing and is the owner's call.
2. **Correction 1's rationale rewritten.** The "would not remove the cause, only its
   current trigger" claim was mechanically wrong — `last if $header_version` means only
   `a-task-plan.md` is read, so three lines would silence it. The 18-line scope survives
   on internal consistency alone, which is what the paragraph now says.
3. **Correction 2 re-cited** to `:629-630`, the branch that actually fires. Misalignment
   and robustness raised the same point independently.

The AC6 note was superseded by security's finding on the same criterion: AC6 is now a
before/after byte comparison rather than "reports OK", so it is no longer near-vacuous.

---

I reviewed the requirements plan under the improvements lens.

**What I read**: `b-requirements-plan.md` (whole), `a-task-plan.md` (whole, the one prior plan file declared written), the worktree change record (whole). `plan_source_history[#1]` arrived as `not supplied — refused: path shape`, which I report rather than work around; the supplied history for `.cwf/docs/workflow/workflow-steps.md` I did not need for this lens (the plan cites it only for status-value vocabulary) and left unread.

**What I verified in the codebase**: the inventory table (`grep -rn "Template Version"` over the three directories — 5 + 8 + 5 = 18 `2.0` lines; confirmed exactly), `detect_format` at `.cwf/lib/CWF/TaskPath.pm:613-656`, `CWF::VersionRouter::detect_version:21-54`, and the existing test coverage in `t/task-reference-template-version.t` and `t/taskpath.t`.

The premise is sound: 18 lines of static text, no production code, a false warning removed rather than silenced. I am not arguing this should not be built. Three findings, all about the acceptance work rather than the change itself.

---

**1. FR4's acceptance builds a disposable fixture that two cheaper, existing mechanisms already cover.** (`b-requirements-plan.md` FR4 / AC4: "demonstrated against a disposable fixture, not asserted".)

The named alternatives, both confirmed present:

- **`t/task-reference-template-version.t:86-98`** already constructs precisely the mismatched directory FR4 wants — it writes an `a-plan.md` (a 2.0 file set) carrying a 2.1 header, so header and layout genuinely disagree — and then discards the diagnostic with `local $SIG{__WARN__} = sub { };`. Capturing into an array and asserting one `/Version mismatch/` is a ~3-line edit to a fixture that already exists and is already run by `prove -r t/`.
- For the "unmodified" half of FR4, `git diff --stat` showing nothing outside the three task directories settles it completely; no fixture can add to that.

Trade-off, stated rather than assumed: the disposable fixture and the test-file edit cost about the same to write, but the disposable one leaves nothing behind and the test edit leaves a durable guard on the one diagnostic this task depends on. Against that, the test edit widens a "quick bugfix" changeset past the task-record-only shape, and NFR3 argues explicitly against new test surface. That NFR3 argument is however aimed at the wrong target: it reasons that a regression guard "would be guarding three frozen historical directories against an edit nobody will make" — a warn assertion guards `detect_format`, which is live code, not the frozen directories. **Recommendation**: make AC4 the `git diff --stat` assertion plus a green `prove -r t/` (zero new work), and put the S7 warn assertion to the owner as an optional ~3-line durable addition. Either way, drop the bespoke fixture.

**2. Inventory Correction 1's rationale for the 18-line scope is mechanically wrong, and a design phase may over-build on it.** (`b-requirements-plan.md`, Correction 1: "Leaving any of them would… not remove the warning's cause, only its current trigger.")

`detect_format` (`TaskPath.pm:620-625`) iterates `list_md_files` in sorted order and `last if $header_version` — it reads the **first** header it finds, which for all three directories is `a-task-plan.md`. Changing three lines (one `a-` file per directory) removes the warning permanently, not just its current trigger; no reachable file-ordering change alters that. The 18-line scope is still right, but for the reason the same paragraph gives first — internal consistency of each directory, and the owner's stated intent of one version per directory — not because a smaller edit would leave the cause in place. Fix the sentence; leave the scope. I am not proposing narrowing it: the owner named the wider set (13 lines) and the widening to 18 is already surfaced as a decision, which is correct handling.

**3. Correction 2 cites the wrong branch of the detector.** (`b-requirements-plan.md`, Correction 2, citing `TaskPath.pm:629-637`.) The 2.0 test it quotes (`a-plan.md` / `d-implementation.md`) is the `elsif`; what actually classifies these three directories as 2.1 is the preceding branch at `:629-630`, `-f e-testing-plan.md || -f f-implementation-exec.md`. The conclusion holds — all three have both files — but the cited evidence is the branch that does not fire. One-line correction.

Minor, not worth a numbered finding: AC6 (`cwf-manage validate` reports OK) is near-vacuous given NFR4 FR4(e) establishes task records are not hashed, but it costs one command, so leaving it is defensible.

```cwf-review
state: findings
summary: the acceptance work builds a throwaway fixture that an existing test's identical mismatch fixture already stands up, and the stated reason for the 18-line scope misreads the detector, which reads only the first file's header
```