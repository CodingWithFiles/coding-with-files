#!/usr/bin/env perl
#
# checkpoint-anchor.t - The review-anchor write side.
#
# Two layers, deliberately:
#   - CWF::TaskState::anchor_get/anchor_set/review_complete as units, against
#     temp files. The completeness rule is a pure decision over text, so it is
#     table-testable and every branch is reachable without a repo.
#   - cwf-checkpoint-commit end-to-end in a synthetic repo, for the parts that
#     are genuinely about git and about which file is next.
#
# The failure direction is the subject under test. Every branch here can fail
# two ways and they are NOT symmetric: refusing to advance the anchor costs
# tokens, advancing it wrongly means content reaches no reviewer. So each
# assertion is "it behaves AND the degraded path widens".
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use Cwd qw(cwd);
use POSIX ();
use lib "$FindBin::Bin/../.cwf/lib";

use CWF::TaskState qw(anchor_get anchor_set review_complete);

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-checkpoint-commit";

my $SHA_A = 'a' x 40;
my $SHA_B = 'b' x 40;

# ---------------------------------------------------------------------------
# Fixtures
# ---------------------------------------------------------------------------

sub write_file {
    my ($path, $text) = @_;
    open my $fh, '>:encoding(UTF-8)', $path or die "write $path: $!";
    print $fh $text;
    close $fh;
    return $path;
}

sub slurp {
    my ($path) = @_;
    open my $fh, '<:encoding(UTF-8)', $path or die "read $path: $!";
    local $/;
    my $t = <$fh>;
    close $fh;
    return $t // '';
}

# A wf file with a Task Reference block and whatever review record the caller
# supplies.
#
# `status` defaults to Finished for the ~10 unit-layer callers below, which only
# care about the Task Reference block. `make_repo` overrides it with `Backlog`,
# because every .cwf/templates/pool/*.md.template ships Backlog and the anchor
# guard reads the successor's own status: a fixture that hardcodes a terminal
# status makes every successor refuse.
#
# `status => undef` writes NO `## Status` section at all — the unreadable-status
# case, which `status_get` reports as the string "Unknown".
sub wf_file {
    my ($dir, $name, %opt) = @_;
    my $status = exists $opt{status} ? $opt{status} : 'Finished';
    my $text = "# Thing - Phase\n\n## Task Reference\n"
             . "- **Task ID**: internal-1\n"
             . ($opt{anchor} ? "- **Review Anchor**: $opt{anchor}\n" : '')
             . ($opt{anchor_raw} // '')
             . "- **Template Version**: 2.1\n\n"
             . ($opt{body} // '')
             . (defined $status ? "\n## Status\n**Status**: $status\n" : "\n");
    return write_file("$dir/$name", $text);
}

# The five-lens plan-shape block. %state maps lens => token; a lens omitted
# from %state gets no section at all, which is the "died before writing"
# case the fixed denominator exists to catch.
sub plan_block {
    my ($type, %opt) = @_;
    my $state  = $opt{state}  || {};
    my $report = $opt{report} || {};
    my $out = "## Plan Review — $type\n\nRun key: `deadbeefcafe`\n\n";
    for my $lens ('Security', 'Best-Practice', 'Improvements', 'Robustness', 'Misalignment') {
        next unless exists $state->{$lens};
        $out .= "### $lens Review\n\n**State**: $state->{$lens}\n\n";
        $out .= "Report: `$report->{$lens}`\n\n" if $report->{$lens};
    }
    return $out;
}

# The exec-shape record: top-level `## <Lens> Review` sections.
sub exec_block {
    my (%opt) = @_;
    my $state = $opt{state} || {};
    my $out = '';
    for my $lens ('Security', 'Best-Practice', 'Improvements', 'Robustness', 'Misalignment') {
        next unless exists $state->{$lens};
        $out .= "## $lens Review\n\n**State**: $state->{$lens}\n\n";
        $out .= "Report: `$opt{report}{$lens}`\n\n" if $opt{report} && $opt{report}{$lens};
    }
    return $out;
}

my %ALL_CLEAN = map { $_ => 'no findings' }
    ('Security', 'Best-Practice', 'Improvements', 'Robustness', 'Misalignment');

# ---------------------------------------------------------------------------
# TC4 — single-key replacement
# ---------------------------------------------------------------------------
subtest 'TC4: the anchor is a single key, replaced in place' => sub {
    plan tests => 6;
    my $d = tempdir(CLEANUP => 1);

    my $f = wf_file($d, 'c-design-plan.md');
    is(anchor_get($f), undef, 'absent to begin with');

    is(anchor_set($f, $SHA_A), 1, 'first write reports a change');
    is(anchor_get($f), $SHA_A, 'and reads back');

    anchor_set($f, $SHA_B);
    is(anchor_get($f), $SHA_B, 'a second write replaces');

    # Asserted by COUNT, not by reading the first match: two lines would let a
    # first-wins reader and a last-wins reader pick different anchors, and only
    # one of those narrows further.
    my @hits = (slurp($f) =~ /^- \*\*Review Anchor\*\*:/mg);
    is(scalar @hits, 1, 'exactly one **Review Anchor** line survives');

    is(anchor_set($f, $SHA_B), 0, 'rewriting the same value is a no-op');
};

subtest 'TC4b: a MALFORMED existing anchor is replaced, not duplicated' => sub {
    plan tests => 2;
    my $d = tempdir(CLEANUP => 1);
    # A malformed value does not match the strict key regex, so the naive
    # implementation appends and leaves two lines.
    my $f = wf_file($d, 'c-design-plan.md', anchor_raw => "- **Review Anchor**: not-a-sha\n");

    anchor_set($f, $SHA_A);
    my @hits = (slurp($f) =~ /^- \*\*Review Anchor\*\*:/mg);
    is(scalar @hits, 1, 'still exactly one line');
    is(anchor_get($f), $SHA_A, 'and it carries the new value');
};

subtest 'TC4c: an invalid sha is refused rather than recorded' => sub {
    plan tests => 2;
    my $d = tempdir(CLEANUP => 1);
    my $f = wf_file($d, 'c-design-plan.md');
    ok(!eval { anchor_set($f, 'nope'); 1 }, 'dies on a non-sha');
    is(anchor_get($f), undef, 'and records nothing');
};

# ---------------------------------------------------------------------------
# TC5–TC10 — completeness, per record shape
# ---------------------------------------------------------------------------
subtest 'TC5/TC6: both record shapes are read, and all-terminal is complete' => sub {
    plan tests => 4;
    my $d = tempdir(CLEANUP => 1);

    my $plan = wf_file($d, 'c-design-plan.md',
                       body => plan_block('design', state => {%ALL_CLEAN}));
    ok(review_complete($plan, $d), 'plan shape: five clean lenses is complete');

    my $exec = wf_file($d, 'f-implementation-exec.md',
                       body => exec_block(state => {%ALL_CLEAN}));
    ok(review_complete($exec, $d), 'exec shape: five clean lenses is complete');

    my $one_error = wf_file($d, 'g-testing-exec.md',
        body => exec_block(state => {%ALL_CLEAN, Robustness => 'error'}));
    ok(!review_complete($one_error, $d), 'one errored lens is NOT complete');

    my $no_review = wf_file($d, 'e-testing-plan.md');
    ok(!review_complete($no_review, $d),
       'a phase with no review concept is never complete — intent, not a defect');
};

subtest 'TC7: `deferred` is not terminal' => sub {
    plan tests => 2;
    my $d = tempdir(CLEANUP => 1);

    # The five lenses are all clean — the docs WERE reviewed. What was not
    # reviewed is the code, and that is what the deferred section says.
    my $f = wf_file($d, 'f-implementation-exec.md',
        body => exec_block(state => {%ALL_CLEAN})
              . "## Changeset Review — Code (Deferred)\n\n**State**: deferred\n\n"
              . "cap exceeded: 1731 production lines > 1000\n");

    ok(!review_complete($f, $d),
       'a deferred code review makes the phase incomplete despite five clean lenses');

    # Without this the anchor advances past unreviewed code and it drops out of
    # every later window — the one forbidden direction.
    my $without = wf_file($d, 'f2.md', body => exec_block(state => {%ALL_CLEAN}));
    ok(review_complete($without, $d), 'and the same file without the section IS complete');
};

subtest 'TC8: the denominator is the fixed five-lens set' => sub {
    plan tests => 2;
    my $d = tempdir(CLEANUP => 1);

    my %four = %ALL_CLEAN;
    delete $four{Misalignment};
    my $f = wf_file($d, 'f-implementation-exec.md', body => exec_block(state => \%four));
    ok(!review_complete($f, $d),
       'a lens with no section counts as a MISSING STATE, not as an absent lens');

    my $none = wf_file($d, 'f2.md', body => "## Notes\n\nnothing here\n");
    ok(!review_complete($none, $d), 'and no review record at all is not complete');
};

subtest 'TC31: an out-of-set state is non-terminal' => sub {
    plan tests => 4;
    my $d = tempdir(CLEANUP => 1);
    # Permissive parsing NARROWS, so each of these must fail closed. `approved`
    # is the plausible synonym; the qualified form is what the SKILLs actually
    # write for a degraded run; capture-absent is the capture failure itself.
    for my $bad ('approved', 'no findings (see below)', 'capture-absent',
                 'error: capture unavailable (no run marker)') {
        my $f = wf_file($d, 'f-implementation-exec.md',
            body => exec_block(state => {%ALL_CLEAN, Security => $bad}));
        ok(!review_complete($f, $d), "state '$bad' reads as unreviewed");
    }
};

subtest 'TC9/TC10: disk corroboration is PLAN-SHAPE ONLY' => sub {
    plan tests => 3;
    my $d = tempdir(CLEANUP => 1);
    make_path("$d/preserved");
    write_file("$d/preserved/security.md", "a preserved report\n");

    my %found = (%ALL_CLEAN, Security => 'findings');

    # TC9 — plan shape: a `findings` state whose preserved report is absent
    # means the record outran what was kept.
    my $missing = wf_file($d, 'c-design-plan.md',
        body => plan_block('design', state => \%found,
                           report => { Security => 'preserved/nope.md' }));
    ok(!review_complete($missing, $d), 'plan shape: findings with no report on disk is incomplete');

    my $present = wf_file($d, 'c2.md',
        body => plan_block('design', state => \%found,
                           report => { Security => 'preserved/security.md' }));
    ok(review_complete($present, $d), 'plan shape: findings with the report present is complete');

    # TC10 — exec shape: NO corroboration. Exec reports are swept scratch files,
    # never preserved. Applied uniformly the rule would make `f` permanently
    # incomplete, the anchor would never advance past it, and `g`'s window would
    # re-ship the whole implementation phase — the largest diff in the task and
    # the one the saving is measured on. It fails SAFE, so every other test here
    # would still pass. This subtest is the regression guard for that, and its
    # absence is the failure it guards against.
    my $exec = wf_file($d, 'f-implementation-exec.md', body => exec_block(state => \%found));
    ok(review_complete($exec, $d),
       'exec shape: findings with no preserved report is still terminal');
};

subtest 'TC10b: exec shape — a RECORDED report pointer that does not resolve is not terminal' => sub {
    plan tests => 3;
    my $d = tempdir(CLEANUP => 1);
    write_file("$d/kept.out", "a report\n");

    # This is the only NARROWING path the design had. Everything else fails
    # wide; a `**State**: no findings` typed into an exec file with no review
    # behind it advanced the anchor and dropped that phase's content out of
    # every later window.
    my $dangling = wf_file($d, 'f-implementation-exec.md',
        body => exec_block(state => {%ALL_CLEAN},
                           report => { Security => "$d/gone.out" }));
    ok(!review_complete($dangling, $d),
       'a recorded pointer that does not resolve makes the lens non-terminal');

    my $present = wf_file($d, 'f2.md',
        body => exec_block(state => {%ALL_CLEAN},
                           report => { Security => "$d/kept.out" }));
    ok(review_complete($present, $d), 'and a resolving pointer is terminal');

    # The residual, asserted so it is a stated boundary rather than an
    # accident: NO pointer at all still counts, because that is the legitimate
    # shape once the scratch dir has been swept. Requiring one would make every
    # exec phase permanently incomplete, which is the failure TC10 exists for.
    my $none = wf_file($d, 'f3.md', body => exec_block(state => {%ALL_CLEAN}));
    ok(review_complete($none, $d), 'a state with no pointer at all is still terminal');
};

subtest 'TC-plan-supersede: only the LAST plan block is read' => sub {
    plan tests => 1;
    my $d = tempdir(CLEANUP => 1);
    my %broken = (%ALL_CLEAN, Security => 'error');
    my $f = wf_file($d, 'c-design-plan.md',
        body => plan_block('design', state => \%broken) . plan_block('design', state => {%ALL_CLEAN}));
    ok(review_complete($f, $d),
       'a superseded block is evidence, not a record — the current block decides');
};

# ---------------------------------------------------------------------------
# cwf-checkpoint-commit, end to end
# ---------------------------------------------------------------------------

sub git_in {
    my ($dir, @args) = @_;
    return system('git', '-C', $dir, @args);
}

sub git_capture {
    my ($dir, @args) = @_;
    my $pid = open(my $fh, '-|', 'git', '-C', $dir, @args) or die "fork: $!";
    my $out = do { local $/; <$fh> };
    close $fh;
    $out //= '';
    $out =~ s/\s+\z//;
    return $out;
}

# A synthetic CWF repo with a full task directory of the given type. Every wf
# file the type expects is created as a stub, so `next_wf_file` has something
# real to resolve against.
sub make_repo {
    my (%opt) = @_;
    my $type = $opt{type} // 'feature';
    my $num  = $opt{num}  // '1';
    # Overridable so a subtest can put whitespace in the task path: File::Glob
    # word-splits, and every repo here otherwise lives under a space-free
    # tempdir with a hardcoded slug, so the bug could not be reached.
    my $slug = $opt{slug} // 'do-a-thing';

    my $repo = tempdir(CLEANUP => 1) . '/repo';
    make_path($repo);
    die 'git init' if git_in($repo, 'init', '-q', '--initial-branch=main') != 0;
    git_in($repo, 'config', 'user.email', 'test@example.com');
    git_in($repo, 'config', 'user.name', 'CWFTest');
    git_in($repo, 'config', 'commit.gpgsign', 'false');

    make_path("$repo/implementation-guide");
    write_file("$repo/implementation-guide/cwf-project.json", "{}\n");
    write_file("$repo/README.md", "seed\n");
    git_in($repo, 'add', '-A');
    git_in($repo, 'commit', '-q', '-m', 'seed');

    my $task_dir = "$repo/implementation-guide/$num-$type-$slug";
    make_path($task_dir);

    require CWF::WorkflowFiles::V21;
    my $files = CWF::WorkflowFiles::V21::get_workflow_files($type);
    for my $name (@$files) {
        wf_file($task_dir, $name,
                status => 'Backlog',
                body   => $opt{body_for} ? $opt{body_for}->($name) : '');
    }

    # Refnames cannot contain spaces, so the branch uses a sanitised slug. The
    # TASK PATH is what this file cares about, and that keeps the whitespace.
    (my $ref_slug = $slug) =~ s/\s+/-/g;
    git_in($repo, 'checkout', '-q', '-b', "$type/$num-$ref_slug");
    return ($repo, $task_dir, $files);
}

sub run_checkpoint {
    my ($repo, $task_path, $letter) = @_;
    my $orig = cwd();
    chdir $repo or die "chdir: $!";
    my ($out_f, $err_f) = ("$repo/.cp.out", "$repo/.cp.err");
    my $pid = fork;
    die 'fork' unless defined $pid;
    if ($pid == 0) {
        open(STDOUT, '>', $out_f) or POSIX::_exit(127);
        open(STDERR, '>', $err_f) or POSIX::_exit(127);
        exec($HELPER, $task_path, $letter, 'because') or POSIX::_exit(127);
    }
    waitpid($pid, 0);
    my $rc = $? >> 8;
    chdir $orig;
    my $err = -f $err_f ? slurp($err_f) : '';
    unlink $out_f, $err_f;
    return ($rc, $err);
}

subtest 'TC1: the next file comes from expected_files, not the alphabet' => sub {
    plan tests => 4;

    # `bugfix` has no b-. Checkpointing a- must write into the type's actual
    # next entry, and must not conjure a b- file.
    my ($repo, $task_dir, $files) = make_repo(
        type => 'bugfix',
        body_for => sub { $_[0] =~ /\Aa-/ ? plan_block('requirements', state => {%ALL_CLEAN}) : '' },
    );
    my ($rc) = run_checkpoint($repo, $task_dir, 'a');
    is($rc, 0, 'checkpoint succeeds');

    ok(!-e "$task_dir/b-requirements-plan.md", 'no b- file is created for a bugfix');

    my $next = $files->[1];
    like($next, qr/\A[a-j]-/, "the type's second entry is $next");
    like(anchor_get("$task_dir/$next") // '', qr/\A[0-9a-f]{40}\z/,
         "the anchor lands in $next");
};

subtest 'TC2: no successor is a silent no-op' => sub {
    plan tests => 2;
    my ($repo, $task_dir, $files) = make_repo(type => 'feature');
    my $last = $files->[-1];
    my ($letter) = $last =~ /\A([a-j])-/;

    my ($rc, $err) = run_checkpoint($repo, $task_dir, $letter);
    is($rc, 0, 'exit 0 on the final phase');
    unlike($err, qr/review anchor/i, 'and no anchor warning — there is simply nowhere to write');
};

subtest 'TC3: an already-anchored, committed target is not overwritten' => sub {
    plan tests => 3;
    my ($repo, $task_dir, $files) = make_repo(
        type => 'feature',
        body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
    );

    # Commit phase a, which writes the anchor into b.
    run_checkpoint($repo, $task_dir, 'a');
    my $b = "$task_dir/" . $files->[1];
    my $first = anchor_get($b);
    ok(defined $first, 'phase a recorded an anchor into b');

    # Commit phase b — b is now tracked. Re-checkpointing a must not overwrite
    # it with a LATER sha, which would anchor b's re-review after its own content.
    run_checkpoint($repo, $task_dir, 'b');
    # Re-checkpointing needs something to commit, or the run stops at `git
    # commit` before it ever reaches the anchor decision — which would make this
    # subtest pass for the wrong reason.
    my $a = "$task_dir/" . $files->[0];
    write_file($a, slurp($a) . "\nrevisited\n");
    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'a');

    is(anchor_get($b), $first, 'the older, wider value survives');
    like($err, qr/already records a review anchor/,
         'and the refusal is stated rather than silent');
};

subtest 'TC5e: an incomplete phase carries its inherited anchor forward' => sub {
    plan tests => 3;
    my ($repo, $task_dir, $files) = make_repo(
        type => 'feature',
        body_for => sub {
            # a- is complete; b- has an errored lens.
            return plan_block('requirements', state => {%ALL_CLEAN}) if $_[0] =~ /\Aa-/;
            return plan_block('requirements', state => {%ALL_CLEAN, Security => 'error'});
        },
    );

    run_checkpoint($repo, $task_dir, 'a');
    my $b = "$task_dir/" . $files->[1];
    my $inherited = anchor_get($b);
    ok(defined $inherited, 'a recorded an anchor into b');

    my (undef, $err) = run_checkpoint($repo, $task_dir, 'b');
    my $c = "$task_dir/" . $files->[2];
    is(anchor_get($c), $inherited,
       'b was not complete, so c inherits b\'s value unchanged — the window stays wide');
    like($err, qr/recorded review anchor [0-9a-f]{7} .*\(inherited from b-/,
         'and the outcome line says the window did NOT advance');
};

subtest 'TC11: a bulk-committed task dir still gets an anchor' => sub {
    plan tests => 3;

    # The defect this task exists for. Task 253's a-phase committed all ten
    # templates in one go, so every successor was TRACKED before it had an
    # anchor and the old guard refused on every phase of every task.
    #
    # The ALL_CLEAN body is load-bearing: with make_repo's default empty body
    # `review_complete` is false, there is nothing to inherit, and the run exits
    # before the anchor is written — so the subtest would fail both before AND
    # after the fix, for a reason that has nothing to do with the guard.
    my ($repo, $task_dir, $files) = make_repo(
        type => 'bugfix',
        body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
    );
    git_in($repo, 'add', '-A');
    git_in($repo, 'commit', '-q', '-m', 'commit the whole template set at once');

    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'a');
    is($rc, 0, 'checkpoint succeeds');
    like(anchor_get("$task_dir/" . $files->[1]) // '', qr/\A[0-9a-f]{40}\z/,
         'the anchor lands in the successor even though it was already tracked');
    # The suffix is the whole point of the outcome line: without it a healthy
    # run and a stalled one read identically, which is how the mechanism this
    # task revives stayed dead for a whole task.
    like($err, qr/recorded review anchor [0-9a-f]{7} .*\(this phase's checkpoint\)/,
         "the outcome line names the sha's source as this phase's own checkpoint");
};

subtest 'TC13: a successor that already records an anchor is not clobbered' => sub {
    plan tests => 2;

    my ($repo, $task_dir, $files) = make_repo(
        type => 'feature',
        body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
    );
    # 40 zeros: a well-formed sha that cannot equal any real HEAD, so the
    # assertion below can actually fail.
    my $b = "$task_dir/" . $files->[1];
    my $planted = '0' x 40;
    anchor_set($b, $planted);

    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'a');
    is(anchor_get($b), $planted, 'the recorded value survives');
    like($err, qr/already records a review anchor/,
         'and the refusal is stated rather than silent');
};

subtest 'TC12: a committed, terminal, anchorless successor is never anchored forward' => sub {
    plan tests => 3;

    # Row 3b of the guard truth table, and the reason trackedness could not
    # simply be swapped for anchor-presence: re-checkpointing an earlier phase
    # after a later one has been committed would write a sha that POST-DATES the
    # later phase's own checkpoint, starting its re-review after its own content.
    my ($repo, $task_dir, $files) = make_repo(type => 'feature');
    my $a = "$task_dir/" . $files->[0];
    my $b = "$task_dir/" . $files->[1];

    run_checkpoint($repo, $task_dir, 'a');    # a is incomplete: nothing reaches b
    run_checkpoint($repo, $task_dir, 'b');    # b is now committed and Finished
    is(anchor_get($b), undef, 'b is committed, terminal and carries no anchor');

    # The body rewrite is load-bearing: `status_set` is idempotent once a is
    # Finished, so with no real content change the re-run stops at `git commit`
    # before it ever reaches the anchor decision — the same trap TC3 documents.
    write_file($a, slurp($a) . "\n" . plan_block('requirements', state => {%ALL_CLEAN}));
    my (undef, $err) = run_checkpoint($repo, $task_dir, 'a');

    is(anchor_get($b), undef, 'and re-checkpointing a does not anchor it forward');
    like($err, qr/already a terminal phase/, 'and the terminal term is named');
};

subtest 'TC14: a status that is not canonical fails WIDE' => sub {
    plan tests => 4;

    # `status_get` returns whatever follows `**Status**:`, and the string
    # "Unknown" when the heading is absent. Neither "Unknown" nor a
    # non-canonical value is terminal, so a bare `unless terminal` would WRITE
    # in both cases. That is the one direction this helper forbids: everything
    # else degrades to a wider window.
    for my $status (undef, 'Finished (blocked on X)') {
        my $label = defined $status ? "'$status'" : 'no ## Status section at all';
        my ($repo, $task_dir, $files) = make_repo(
            type => 'feature',
            body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
        );
        my $b = "$task_dir/" . $files->[1];
        wf_file($task_dir, $files->[1], status => $status);

        my (undef, $err) = run_checkpoint($repo, $task_dir, 'a');
        is(anchor_get($b), undef, "no anchor is written when the status is $label");
        like($err, qr/has no status an anchor can be written into/,
             "and the reason is stated for $label");
    }
};

subtest 'TC15: every terminal successor is refused, not just Finished' => sub {
    plan tests => 4;

    # The guard's argument ("a later sha would post-date its own checkpoint")
    # only literally covers Finished. Skipped never had a checkpoint, and
    # Cancelled is the status TaskState goes out of its way to distinguish
    # (terminal at 0%) — so both are asserted rather than left to inherit a
    # one-status rationale.
    for my $status ('Skipped', 'Cancelled') {
        my ($repo, $task_dir, $files) = make_repo(
            type => 'feature',
            body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
        );
        my $b = "$task_dir/" . $files->[1];
        wf_file($task_dir, $files->[1], status => $status);

        my (undef, $err) = run_checkpoint($repo, $task_dir, 'a');
        is(anchor_get($b), undef, "a $status phase is not anchored");
        # "terminal", not "completed": the message must not teach the
        # conflation TaskState warns against.
        like($err, qr/already a terminal phase/,
             "and the terminal term is named accurately for $status");
    }
};

subtest 'TC19: an unrecognised status is refused, however it got there' => sub {
    plan tests => 2;

    # A consumer's cwf-project.json can rename its terminal states ("Done",
    # "Closed"). Testing "valid AND not terminal" would draw on two sources —
    # the configured map and a hardcoded triple — that disagree exactly there,
    # letting an anchor land in a phase that has in fact ended. The guard names
    # the states it will write into instead, so anything else refuses.
    my ($repo, $task_dir, $files) = make_repo(
        type => 'feature',
        body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
    );
    my $b = "$task_dir/" . $files->[1];
    wf_file($task_dir, $files->[1], status => 'Done');

    my (undef, $err) = run_checkpoint($repo, $task_dir, 'a');
    is(anchor_get($b), undef, 'a status this helper does not recognise is not anchored');
    like($err, qr/has no status an anchor can be written into \('Done'\)/,
         'and the offending value is quoted back rather than swallowed');
};

# NOT COVERED, and stated here rather than left as a silence: the `opendir`
# replacement for `glob` in `phase_files` has no end-to-end subtest, because the
# whitespace path it hardens against cannot reach it.
#
# Measured, not assumed (both runs under an identical fixture, differing only in
# the repo's parent directory):
#   - task dir `1-feature-do a thing`      -> `cwf-checkpoint-commit: invalid identifier`
#   - repo under `.../my dir/repo`         -> `cannot enumerate tasks (not in a CWF repo?)`
#   - the same fixture with neither        -> anchor recorded normally
#
# So CWF's own task resolution refuses a whitespace path before `next_wf_file`
# is ever called. That is a much larger defect than this helper's glob and is on
# the BACKLOG; the `opendir` change stays as correct hardening at the site where
# the class lives, not as a fix with a demonstrated red state. `make_repo`'s
# `slug` option is kept — it is what made the measurement possible.

subtest 'TC16: an unresolvable successor is reported, not silent' => sub {
    plan tests => 3;

    # Today both branches collapse into the same silent `return` as a genuine
    # end-of-set — this task's own failure mode in miniature. One message shape
    # for both, because they are one condition; the COUNT is what tells "create
    # the file" apart from "remove one".
    my ($repo, $task_dir, $files) = make_repo(
        type => 'feature',
        body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
    );
    unlink "$task_dir/" . $files->[1] or die "unlink: $!";
    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'a');
    is($rc, 0, 'the checkpoint itself still succeeds');
    like($err, qr/expected 1 wf file for phase 'b', found 0.*no anchor recorded/,
         'a missing successor is named on stderr, with its count');

    # And the ambiguous half of the same guard: two files matching one phase.
    my ($repo2, $task_dir2, $files2) = make_repo(
        type => 'feature',
        body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
    );
    wf_file($task_dir2, 'b-duplicate.md', status => 'Backlog');
    my (undef, $err2) = run_checkpoint($repo2, $task_dir2, 'a');
    like($err2, qr/expected 1 wf file for phase 'b', found 2.*no anchor recorded/,
         'and an ambiguous successor is refused rather than picked between');
};

subtest 'TC16b: the SAME message shape guards the checkpointed phase itself' => sub {
    plan tests => 2;

    # phase_files_problem has two call sites: this one, which exits 1, and the
    # successor-side one, which returns undef and appends "; no anchor
    # recorded". Merging them onto one shape was right, but it also makes both
    # look covered when only one is — so the exit-1 site gets its own case.
    my ($repo, $task_dir) = make_repo(type => 'feature');
    wf_file($task_dir, 'a-duplicate.md', status => 'Backlog');

    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'a');
    isnt($rc, 0, 'an ambiguous phase file is a hard failure, not a warning');
    like($err, qr/expected 1 wf file for phase 'a', found 2/,
         'and it is stated in the shared shape, without the anchor suffix');
};

subtest 'TC17: an incomplete phase with nothing to inherit says so' => sub {
    plan tests => 2;

    # The standing state of every task's a-phase: not review-complete, no
    # anchor of its own. The successor legitimately keeps the baseline window,
    # and the point of the line is that a reader can tell this from a failure.
    my ($repo, $task_dir, $files) = make_repo(type => 'feature');
    my (undef, $err) = run_checkpoint($repo, $task_dir, 'a');

    is(anchor_get("$task_dir/" . $files->[1]), undef, 'nothing is recorded');
    like($err, qr/is not review-complete and has no anchor to inherit/,
         'and the outcome line distinguishes this from an error');
};

subtest 'TC18: a phase outside the task type\'s set is named as such' => sub {
    plan tests => 2;

    # A leftover b- file in a bugfix task dir resolves as phase b and commits,
    # but b- is not in bugfix's expected set — so there is no "next" to compute.
    # Without the message this is indistinguishable from the last phase of the
    # set, which is the silent-by-design case.
    my ($repo, $task_dir) = make_repo(type => 'bugfix');
    wf_file($task_dir, 'b-requirements-plan.md', status => 'Backlog');

    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'b');
    is($rc, 0, 'the checkpoint itself still succeeds');
    like($err, qr/'b' is not a phase of this task type/,
         'and the unexpected phase is named rather than passed over in silence');
};

done_testing();
