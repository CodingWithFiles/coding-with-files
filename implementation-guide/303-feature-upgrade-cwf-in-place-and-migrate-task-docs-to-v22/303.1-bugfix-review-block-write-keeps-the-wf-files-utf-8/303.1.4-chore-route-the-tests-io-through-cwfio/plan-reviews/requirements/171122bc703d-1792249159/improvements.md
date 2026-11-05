<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 303.1.4
     Window start: 171122bc703d09905f4fa4c3b8a7ff3f931b3c97   Run key: 171122bc703d-1792249159
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**What I read.** I read the plan file and `a-task-plan.md` (the only written prior file) in full. I read my lens's previous-round report in full; its marker names the improvements lens. I read the changeset whole. Its window holds `BACKLOG.md` (the new `tt7UQyAX3KJSeJo3_heV5Q` entry) and the b-, d- and e- plan docs, with review records and derived stubs excluded. There is no code in it, so no changeset rubric applied. I did not read the three supplied source histories because no finding depends on them. 14 cited paths were not supplied because of the path cap, so I read the code directly:
- `t/lib/CWFTest/Fixtures.pm`: `write_file`, `read_file`, `must_read_*` and `run_cmd`, lines 87–207.
- `.cwf/lib/CWF/IO.pm`: `capture_cmd` and `run_quiet`, lines 566–678.
- Every `is_utf8` and `capture_cmd` site in `t/`.
- d-'s references to the new helpers.

**Last round's findings, checked against the current file.** All three are applied:
1. FR1 adds a line naming the `t/lib` table, and FR3 points to it.
2. The separate non-TAP list is gone. FR5 relies on its `*.t` definition, and `perl.md` records why the two scripts fall outside it.
3. The untracked-file carve-out is dropped. An untracked Perl file now fails the test.

NFR1–3's pointer sentence has also been removed.

**This round: owner decision 4, FR10 and AC12.** The owner decision itself is not reviewed here. FR10 is the smaller option for most of what it covers:
- **Seven inline flag sniffs go to zero.** There are 7 `utf8::is_utf8` sniff-and-encode copies in `t/`: `backlog-tree-mutators.t`, `backlog-tree-parse.t`, `backlog-tree-validate.t`, `alignment-resolve.t`, `migrate-v21-to-v22.t`, `plan-round-resolve.t`, and `write_file` itself. A text default removes all of them.
- **The two kept flag assertions are confirmed.** They are `t/task-state.t` and `t/capture-git-migration.t`.
- **The `capture_cmd` wrapper has real callers.** I first suspected it had none: the only `capture_cmd` users in `t/` today are `t/io.t` and `t/common.t`, both tests of `capture_cmd` itself, which FR3 keeps raw. But d- (as `capture_text`) uses the wrapper for converted backtick sites with merged streams. Adding `stderr => 'merge'` to `run_cmd` instead would duplicate `capture_cmd`, so the wrapper is cheaper.
- **The universal `use utf8;` rule is worth its cost.** Only 30 files need it, but one universal rule is easier to check than "non-ASCII files only". It matches the `.cwf/` Perl rule, and most of these files are being edited anyway.

1. **The f- register of byte-variant calls is a second, unchecked copy of a fact the call already carries.** (FR10, "f- lists each such site with its reason"; AC12, "every byte-variant call in `t/` is in f-'s list")
   - **The problem.** A `_bytes` name at the call already marks the choice. The reason is what a reviewer needs, and a prose list in f- holds it away from the code. Nothing checks that list after this task, so it goes stale with the next test that adds a byte call. AC12's "is in f-'s list" is also a manual cross-check of an unbounded number of sites.
   - **Alternative (an existing pattern in this codebase).** Put a one-line reason comment at each byte-variant call. The `follow => 1` comment on `read_file` in `Fixtures.pm` is the existing example. AC12 would then read "every byte-variant call carries a reason comment", which can be checked with a grep and stays with the code.
   - **Trade-off.** f- loses its single list to read. If the list is wanted for review of this task, d- can generate it from a grep rather than having it maintained by hand. A third option is a per-call table like FR3's, with the FR1 test enforcing it. That catches drift, but it costs test code, and it loses under R3, because the `_bytes` name already makes misuse visible to review.

Everything else in FR10 and AC12 is sound for this lens.

```cwf-review
state: findings
summary: the text-by-default test helpers are the smaller option and last round's three simplifications are all applied; the one remaining excess is a hand-kept prose list of byte-variant call sites, which a one-line reason comment at each call would replace and keep in step with the code
```