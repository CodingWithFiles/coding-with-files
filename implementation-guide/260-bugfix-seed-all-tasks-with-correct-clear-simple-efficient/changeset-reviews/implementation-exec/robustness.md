<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 260
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

Finding 1 duplicates the security lens's finding 1 and was fixed once; finding 2 is unique to this lens and was a real latent break.
- 1 template-side 'empty' gives the splice an undefined range and aborts after the directory is written: **applied.** See the security response for the fix. Both lenses landed on it independently, which is the strongest signal in this review.
- 2 `find_git_root()` unguarded in the copier where its sibling consumer guards it: **applied, and this was the sharpest finding of the five.** The reasoning is what makes it: this script deliberately supports a non-git tree — `find_templates_directory` carries three relative fallbacks for exactly that — so a git-root dependency in the new half hard-aborts the case the old half exists to serve. Fixed the way the finding proposed: the .cwf root is now derived from the already-resolved $templates_dir (`dirname`), which fails safe AND keeps both halves of the script reading from one tree, without disturbing standing_requirements_path as the single named resolution point.
- 3 advisory, the probe mutates process-global STDERR and its own failure path destroys the diagnostic channel: **applied** — and taken further than advisory. The reviewer's own preferred remedy (do not redirect the global handle at all) is what shipped, via run_quiet. See security 2.
- 4 advisory, the two retroactive consumers were treated asymmetrically and only one says so: **applied as documentation.** Correct that the asymmetry is currently only inferable. The reason is now stated in f-: SubtaskGate fails CLOSED with no override, so a legacy directory is permanently blocked and needs a carve-out; cwf-checkpoint-commit degrades LOUDLY and falls back to no-recorded-anchor, so it needs a comment, not a mitigation.

## What I checked

I read the changeset (44 files) and then went to the live sources for the paths where the diff's prose makes a claim the code has to keep: `CWF::Common::md_section` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm:490-606`), the pre-flight/splice pair in `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/template-copier-v2.1:441-538`, the comparison in `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/plan-mechanical-check:411-500`, the `SubtaskGate` carve-out, and `next_wf_file` in `cwf-checkpoint-commit`.

The error handling is, on the whole, unusually deliberate for this kind of change. `md_section` decodes `$?` fully rather than `>> 8` (so a signal-killed reader is not a truncated success), separates `nomatch`/`empty`/`multiple`/`readfail` instead of collapsing them, puts `$errkind` first so `my ($text) = md_section(...)` cannot bind cleanly and discard the disposition, and adds the `-n 2` probe because `-n 1` structurally cannot see a duplicate. `plan-mechanical-check` refuses to treat a read failure as clean, and refuses to echo the deviating body — with TC-R10 asserting the non-echo by word, not just by exact string. `splice_standing_requirements` asserts the anchor is byte-identical after substitution rather than trusting the argument that it contains no `{{}}`. `SubtaskGate`'s carve-out is narrow in the right direction (a partially written `b-` still blocks). The correctness > maintainable > performant ordering holds: the probe doubles the reader forks per extraction and buys duplicate detection with it.

Two places fail in a way the surrounding design says they must not.

## Findings

**1. The template-side `'empty'` carve-out gives the splice an undefined range, and aborts after the directory has been written.** `template-copier-v2.1:493-497` deliberately admits `'empty'` on the b-template ("the anchor's body is placeholder prose that is about to be discarded"). But `md_section` returns `('empty', undef, undef, undef)` (`Common.pm:566-567`) — no text, no `first`, no `last`. The pre-flight then returns `{ text => $ctext, anchor_text => undef, first => undef, last => undef }` and `splice_standing_requirements:519` computes `undef - 1`, taking the `$i < 0` branch at :522.

That abort fires from *inside* `copy_templates`, after `make_path($dest)` (:548-554) and after `a-task-plan.md` has been written — precisely the partial-task-directory outcome the pre-flight ordering comment at :443-449 says it exists to prevent ("Failing before any write is what makes 'creates no task' true rather than aspirational"). It also emits four `Use of uninitialized value` warnings and a message that names neither the template nor the cause:

```
[CWF] ERROR: .../b-requirements-plan.md: standing-requirements anchor range - is outside the substituted file
```

Two triggers, and the second is the worse one. A heading-only anchor is a natural edit, since the body is discarded anyway. And `'empty'` is also returned when `!defined $first` — a reader that exits 0 emitting nothing at all. So the bucket the copier chose to accept conflates a benign authoring choice with a read anomaly. Nothing in `t/template-copier-standing-requirements.t` covers it: TC-B/C/D/E/F/G are all convention-side or heading-shape; the one input class the pre-flight explicitly permits is the untested one. Cheapest fix is either to abort on template `'empty'` too (keeping the pre-flight invariant absolute), or to guard `unless defined $tfirst && defined $tlast` there; returning the range alongside `'empty'` from `md_section` also works but widens the shared contract.

**2. `find_git_root()` is unguarded in the copier, where its sibling consumer guards it.** `template-copier-v2.1:465` does `standing_requirements_path(find_git_root() . '/.cwf')`. `find_git_root` returns `undef` outside a repo (`Common.pm:83-93`), and `plan-mechanical-check:92-97` — the other consumer of the same resolution point — checks exactly that and exits with a message. The copier concatenates, yielding `/.cwf/docs/conventions/standing-requirements.md`, an uninit warning, `'readfail'`, and an abort of all task creation naming a filesystem-root path the user cannot act on.

It is reachable: `compute_variables:405-413` only requires a repo when `--baseline-commit` is absent, and this same script's `find_templates_directory:168-180` deliberately supports a non-git tree with three relative fallbacks. So the script is written to tolerate no-git in one half and now hard-aborts on it in the other. Deriving the `.cwf` root from the already-resolved `$templates_dir` would fail-safe *and* keep both halves reading from one tree, without disturbing `standing_requirements_path` as the single named point.

**3. Advisory — the duplicate probe mutates process-global STDERR, and its own failure path can destroy the diagnostic channel.** `Common.pm:585-600` dups STDERR, points it at `/dev/null`, runs the probe, restores. If the restore at :598 fails it returns `'readfail'` with STDERR still on `/dev/null` for the rest of the process — and in the copier that means `die_msg`'s `print STDERR` (`template-copier-v2.1:50-53`) goes to the void, so the subsequent abort exits 1 with no message at all. It is very unlikely to fire, and the intermediate failure path at :588 does restore correctly. Noting it only because it is a failure path that removes the ability to report failure: capturing the probe's stderr to a temp file, rather than redirecting the global handle, avoids the class entirely.

**4. Advisory, not a finding — the two retroactive consumers were treated asymmetrically, and only one says so.** `SubtaskGate` got an explicit legacy carve-out with tests (TC-26/TC-27); `cwf-checkpoint-commit` got the behaviour change acknowledged in a comment (`:230-235`) and no mitigation, so checkpointing `a-` in a legacy `bugfix`/`chore`/`hotfix` directory now warns `expected 1 wf file for phase 'b', found 0` and records no anchor. That degrades *loudly* and the changeset falls back to `no-recorded-anchor`, so it is on the robust side of the spectrum and I am not treating it as a finding — but the reason one consumer earned a carve-out and the other did not is currently only inferable, and it is the kind of asymmetry a later reader will read as an oversight.

```cwf-review
state: findings
summary: accepting an empty template anchor leaves the section splice with an undefined line range, so task creation aborts mid-copy and leaves the partial task directory the pre-flight ordering exists to prevent; and the convention path is built by concatenating an unguarded git-root lookup that returns undef outside a repo
```