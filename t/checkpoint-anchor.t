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
sub wf_file {
    my ($dir, $name, %opt) = @_;
    my $text = "# Thing - Phase\n\n## Task Reference\n"
             . "- **Task ID**: internal-1\n"
             . ($opt{anchor} ? "- **Review Anchor**: $opt{anchor}\n" : '')
             . ($opt{anchor_raw} // '')
             . "- **Template Version**: 2.1\n\n"
             . ($opt{body} // '')
             . "\n## Status\n**Status**: Finished\n";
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
    my $slug = 'do-a-thing';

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
        wf_file($task_dir, $name, body => $opt{body_for} ? $opt{body_for}->($name) : '');
    }

    git_in($repo, 'checkout', '-q', '-b', "$type/$num-$slug");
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

subtest 'TC3: an already-tracked target is not overwritten' => sub {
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
    like($err, qr/already tracked/, 'and the refusal is stated rather than silent');
};

subtest 'TC5e: an incomplete phase carries its inherited anchor forward' => sub {
    plan tests => 2;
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

    run_checkpoint($repo, $task_dir, 'b');
    my $c = "$task_dir/" . $files->[2];
    is(anchor_get($c), $inherited,
       'b was not complete, so c inherits b\'s value unchanged — the window stays wide');
};

done_testing();
