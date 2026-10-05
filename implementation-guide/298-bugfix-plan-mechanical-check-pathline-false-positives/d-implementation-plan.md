# plan-mechanical-check path:line false positives - Implementation Plan
**Task**: 298 (bugfix)

## Task Reference
- **Tracker ID**: internal-298
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/298-plan-mechanical-check-pathline-false-positives
- **Template Version**: 2.1
- **Review Anchor**: 91cbc8463bc02d1812ac6be40767f2cee099ea65
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement plan-mechanical-check path:line false positives following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Preconditions (owner decisions from `c-design-plan.md`)
This plan proceeds on the design's defaults:
1. **FR5 adopted**: `plan-round-resolve` uses `cited_path`.
2. **FR4 narrowed**: only `..` and empty interior segments are refused.
3. **Symlink escape accepted**: the risk stays as recorded.

If the owner declines (1):
- step 5 is dropped;
- in step 2, `cited_path` is written as a private sub in `plan-mechanical-check`, and the
  FR1 edge-case table is tested end to end through the helper;
- `CWF::MarkdownParser` and `plan-round-resolve` are not edited. If the owner agrees to
(2) or (3), step 1 amends `b-requirements-plan.md` to match.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/MarkdownParser.pm`: add `cited_path` and its `@EXPORT_OK` entry, plus a POD
  `=head2 cited_path($token)`.
- `.cwf/scripts/command-helpers/plan-mechanical-check`:
  - `path_check` runs the D4 main pass and the bare pass, with one shared dedup set;
  - `basename_index` returns basename → arrayref, or a bare `return;` on failure;
  - the import gains `cited_path`.
- `.cwf/scripts/command-helpers/plan-round-resolve`: `derive_source_history` uses
  `cited_path` (`plan-round-resolve:874-880`); the import gains it.

### Supporting Changes
- `t/plan-mechanical-check.t`: new TCs per `e-testing-plan.md`.
- `t/plan-round-resolve.t`: one TC for the FR5 dedup and cap.
- `.cwf/security/script-hashes.json`: sha256 refresh for the three hashed files above.
- `b-requirements-plan.md`: FR4 and NFR4 wording, per the owner decisions (amended through
  the requirements skill, not by hand).
- `BACKLOG.md` / `CHANGELOG.md`: retire the five entries through `backlog-manager retire`.
  This happens at closure, not in f-.

## Implementation Steps
### Step 1: Setup
- [ ] Owner decisions 1–3 recorded. Amend FR4/NFR4 in `b-requirements-plan.md` if
      decision 2 or 3 holds.
- [ ] Pre-refresh verification, per `.cwf/docs/conventions/hash-updates.md`: for each of
      the three hashed files, `git log --oneline` from its last hash-set commit to `HEAD`
      shows only intended changes.

### Step 2: Shared helper (test first)
- [ ] Add unit tests of `cited_path` to `t/plan-mechanical-check.t`: the edge-case table
      from FR1, `undef`, the empty result, Unicode digits not stripped, and an embedded
      newline. Watch them fail.
- [ ] Implement `cited_path` and its POD. Tests go green.

### Step 3: `basename_index` and the main pass (test first)
- [ ] Add the main-pass TCs: FR1, FR2, dedup, and the empty cited path.
- [ ] Add the FR4 TCs, using a fixture that can decide them. A real file sits **outside**
      the fixture repo (`$tmp/outside.md`, with the repo at `$tmp/repo`) and is cited as
      `../outside.md`. Before the fix it is silent, because the probe finds the file.
      After the fix it must give the out-of-tree advisory, which shows no probe was made.
- [ ] Add the Owner Decision 2 regressions: `./<existing file>` and `a/./b` (existing)
      stay silent.
- [ ] Run all of these against the **unmodified** helper and record that the FR1, FR2 and
      FR4 regressions fail (AC2). Keep the output in `f-implementation-exec.md`.
- [ ] Change `basename_index` and `path_check` (main pass). Tests go green.

### Step 4: Bare pass (test first)
- [ ] Add the FR3 TCs:
  - silent shorthand;
  - missing basename;
  - non-path literals;
  - `x.gitignore:3` with `.gitignore` as the only file with that suffix, yielding
    nothing;
  - an unavailable index, made by corrupting the **fixture repo's** `.git/index` (the
    throwaway repo from `new_repo`, never the working repository).

  In the unavailable-index TC, also cite a missing `wrong/dir/<unique tracked basename>`.
  Assert that it is weak, names no file, and that the run exits 0. Git's "index file
  corrupt" stderr is expected. Watch these fail.
- [ ] Implement the bare pass. Tests go green.

### Step 5: `plan-round-resolve` (test first)
- [ ] Add a TC to `t/plan-round-resolve.t`: a plan citing tracked `src/a.pl:3` and
      `src/a.pl:9` shows `src/a.pl` once among the source paths, using one slot.
- [ ] Swap in `cited_path`. Tests go green.

### Step 6: Integrity and regression
- [ ] `sha256sum` each of the three edited files and edit their entries in
      `.cwf/security/script-hashes.json`. Restore the working modes: the two helpers at
      `0500`; the `.pm` has no recorded mode and stays at `0600`.
- [ ] `prove -r t/` green, and `cwf-manage validate` clean.
- [ ] Smoke check (AC3): run `plan-mechanical-check --task-num=298` for `design` and
      `implementation`. No finding for a citation of an existing file.

## Code Changes
### `CWF::MarkdownParser` — new
```perl
sub cited_path {          # POD: call in scalar context; undef in -> undef out
    my ($tok) = @_;
    return unless defined $tok;
    my $hash = index $tok, '#';
    my $p = $hash < 0 ? $tok : substr $tok, 0, $hash;
    $p =~ s/:[0-9]+(?:-[0-9]+)?\z//a;
    return $p;
}
```

### `plan-mechanical-check` `basename_index` — before
```perl
    my %index;
    return \%index unless $exit == 0 && defined $blob;
    ...
        $index{$base} //= $path if defined $base && length $base;
```

### `plan-mechanical-check` `basename_index` — after
```perl
    return unless $exit == 0 && defined $blob;
    my %index;
    ...
        push @{ $index{$base} }, $path if defined $base && length $base;
    return \%index;
```

### `plan-mechanical-check` `path_check` — after (shape)
```perl
my $BARE_RE = qr{\A[A-Za-z0-9_][A-Za-z0-9_.+~-]*\.(?<ext>[A-Za-z][A-Za-z0-9]*):[0-9]+(?:-[0-9]+)?\z}a;

# Advisory text check, deliberately narrower than plan-round-resolve's
# source_path_refusal (a gate): `.` segments and a trailing `/` are admitted (FR4 as
# narrowed by Owner Decision 2).
sub out_of_tree {
    my ($p) = @_;
    my $dotdot   = grep { $_ eq '..' } split m{/}, $p;
    my $interior = $p =~ m{[^/]//};
    return $dotdot || $interior;
}

    my $index = basename_index();          # undef: listing unavailable
    my %reported;                          # one set, keyed on cited path, both passes
    for my $tok (@tokens) {
        my $c = cited_path($tok);
        next unless length $c;
        if (out_of_tree($c) || out_of_tree($tok)) {
            push @out, advisory_out_of_tree($tok) unless $reported{$c}++;
            next;
        }
        next if -e "$ROOT/$tok" || -e "$ROOT/$c";
        next if $reported{$c}++;
        my ($base) = ($c =~ s{/+\z}{}r) =~ m{([^/]+)\z};
        my $hits = $index && defined $base ? $index->{$base} : undef;
        push @out, ($hits && @$hits == 1) ? high($tok, $hits->[0]) : advisory($tok);
    }
    if ($index) {                          # bare pass: skipped when the index is unavailable
        # `.+` before the last dot: a dotfile (`.gitignore`) or `Makefile` has no extension.
        my %ext = map { /\A.+\.([A-Za-z][A-Za-z0-9]*)\z/sa ? ($1 => 1) : () } keys %$index;
        while ($text =~ /`([^`]+)`/g) {    # same span walk as MarkdownParser.pm:67
            my $t = $1;
            next if $t =~ m{/};
            next unless $t =~ $BARE_RE && $ext{ $+{ext} };
            my $c = cited_path($t);
            next if $index->{$c} || $reported{$c}++;
            push @out, advisory($t);
        }
    }
```

### `plan-round-resolve` `derive_source_history` — before / after
```perl
        (my $p = $tok) =~ s/#.*\z//;      # before
        my $p = cited_path($tok);         # after
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No.

0 signals triggered.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `6de28cfc628e7bce78b7cc0460ba062cb5a52e73`
Run key: `6de28cfc628e-1791193899`

### Security Review

**State**: findings

Summary: the plan is sound on input handling, exec, writes and permissions and the symlink risk is now an owner-accepted decision; one low item: the test that corrupts .git/index should say it targets the throwaway fixture repo, never the working repository

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/implementation/6de28cfc628e-1791193899/security.md`

### Best-Practice Review

**State**: findings

Summary: the new out-of-tree helper indexes $_[0] instead of unpacking its argument (PBP #115), and the bare-path pass reads an unnamed $1 from a match buried in a short-circuit chain; use a named capture or an explicit match binding (PBP #161/#162)

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/implementation/6de28cfc628e-1791193899/best-practice.md`

### Improvements Review

**State**: findings

Summary: the dotfile-extension exclusion is described as a separate leading-dot strip that the shown code lacks, when one regex character does it; and the declined-FR5 fallback wrongly drops the cited-path step, which is still needed as a private sub tested end-to-end

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/implementation/6de28cfc628e-1791193899/improvements.md`

### Robustness Review

**State**: findings

Summary: the extension-set sketch admits dotfiles like .gitignore against the design's own definition; the bare pass relies on a fragile carried-over regex capture; the "no probe" and "./ stays silent" edge cases lack a deciding fixture; and the unavailable-index test skips main-pass degradation

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/implementation/6de28cfc628e-1791193899/robustness.md`

### Misalignment Review

**State**: findings

Summary: new out-of-tree text guard re-implements the dot-dot segment check plan-round-resolve's source-path refusal already has, with subtly different rules, and the plan does not say the divergence is deliberate

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/implementation/6de28cfc628e-1791193899/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–6 were executed in order, test first. The deviations are recorded in
`f-implementation-exec.md`:
- the `advisory_missing` helper;
- the TC-298-21 fixture;
- the post-review fixes;
- the symlink walk.

## Lessons Learned
Deciding fixtures (a real outside file, a corrupted fixture index) are what make the "not
probed" and "fail-open" claims testable.
