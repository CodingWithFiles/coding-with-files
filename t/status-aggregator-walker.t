#!/usr/bin/env perl
#
# status-aggregator-walker.t - the status view on the task-tree walker (Task
# 289.3), the v2.1 aggregator run as a process against temp repositories: exit
# codes, stdout and stderr checked separately.
#
# The guards (AC6, AC3, AC4) pass on the pre-289.3 aggregators. AC6 compares
# against literals captured once from them (t/data/status-aggregator-walker/
# golden.json); they are never re-captured.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Basename qw(dirname);
use JSON::PP ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file read_file must_read_json tap_utf8);
use CWF::IO ();
tap_utf8();
use CWFTest::StatusTree qw(VERSIONS new_repo mk_task build_valid guard_matrix agg);

sub repo_or_skip {
    my ($repo, $base) = new_repo();
    plan skip_all => 'git unavailable' unless $repo;
    return ($repo, $base);
}

# The task numbers of a text view, in printed order.
sub nums_of { [ $_[0] =~ /^\s*[-+*?] (\d+(?:\.\d+)*) \(/mg ] }

my $golden = must_read_json("$FindBin::Bin/data/status-aggregator-walker/golden.json");

subtest 'TC-1 (AC6): valid trees print what the pre-289.3 view printed' => sub {
    for my $v (VERSIONS) {
        my ($repo, $base) = repo_or_skip();
        build_valid($v, $base);
        for my $args (guard_matrix()) {
            my $key = join(' ', $v, @$args);
            my $want = $golden->{$key} or do { fail("$key: no literal"); next };
            my ($x, $out, $err) = agg($repo, $v, @$args);
            s/\Q$base\E/<BASE>/g for $out, $err;
            is($x, $want->{exit}, "$key: exit");
            is($out, $want->{stdout}, "$key: stdout");
            # The D13 notice (Task 302.6), once, is the only stderr a v2.1 walk adds.
            $err =~ s/\A\[CWF\] notice: v2\.1 task files are deprecated[^\n]*\n//;
            is($err, $want->{stderr}, "$key: stderr");
        }
    }
};

subtest 'TC-2 (AC3): a broken tree stops the view' => sub {
    for my $v (VERSIONS) {
        my %shape = (
            'self-loop' => sub {
                my $p = mk_task($v, $_[0], '5-feature-p', 'In Progress');
                symlink('.', "$p/5.1-feature-x") or die $!;
            },
            'dup-siblings' => sub {
                mk_task($v, $_[0], '1-feature-a', 'In Progress');
                mk_task($v, $_[0], '1-chore-b', 'In Progress');
            },
        );
        for my $name (sort keys %shape) {
            my ($repo, $base) = repo_or_skip();
            $shape{$name}->($base);
            # The self-loop sits below the top level, which the pre-289.3 view
            # never read at --depth=0; that case is TC-2b's.
            my @depths = $name eq 'self-loop' ? ('-1') : ('0', '-1');
            for my $args (map { (["--depth=$_"], ["--depth=$_", '--format=json']) } @depths) {
                local $SIG{ALRM} = sub { die "timeout\n" };
                alarm 10;
                my ($x, $out, $err) = agg($repo, $v, @$args);
                alarm 0;
                my $what = "$v $name @$args";
                is($x, 65, "$what: exit 65");
                like($err, qr/BROKEN TASK TREE/, "$what: the banner");
                is($out, '', "$what: no stdout");
            }
        }
    }
};

# Tasks 1 and 2, task 1's files newer than task 2's; a linked phase file in each
# points at a target whose mtime would reverse both date orders if followed.
sub link_fixture {
    my ($v, $file) = @_;
    my ($repo, $base) = repo_or_skip();
    my $t1 = mk_task($v, $base, '1-chore-a', 'In Progress', 1_700_000_900);
    my $t2 = mk_task($v, $base, '2-chore-b', 'In Progress', 1_700_000_100);
    write_file("$repo/old.md", "MARKER-QX7\n## Status\n**Status**: Finished\n");
    write_file("$repo/new.md", "MARKER-QX7\n## Status\n**Status**: Finished\n");
    utime(1_000_000_000, 1_000_000_000, "$repo/old.md");
    utime(1_900_000_000, 1_900_000_000, "$repo/new.md");
    unlink "$t1/$file", "$t2/$file";
    symlink("$repo/old.md", "$t1/$file") or die $!;
    symlink("$repo/new.md", "$t2/$file") or die $!;
    return $repo;
}

subtest 'TC-3 (AC4, v2.1): a linked phase file is not read' => sub {
    my $repo = link_fixture('v2.1', 'a-task-plan.md');
    for my $sort (qw(date modified)) {
        my ($x, $out, $err) = agg($repo, 'v2.1', '--workflow', "--sort=$sort");
        unlike($out . $err, qr/MARKER-QX7/, "$sort: the target never appears");
        is_deeply(nums_of($out), $sort eq 'date' ? [2, 1] : [1, 2], "$sort: order by the regular files");
        (undef, $out, $err) = agg($repo, 'v2.1', '--workflow', "--sort=$sort", '--format=json');
        unlike($out . $err, qr/MARKER-QX7/, "$sort json: the target never appears");
    }
};

# ---------------------------------------------------------------------------
# Fail-first (289.3 Steps 4 and 5). The versions whose aggregator is on the
# walker; the cases are written once and run for each.
# ---------------------------------------------------------------------------
my @FIXED = VERSIONS;

my $SKIP_LINE = "skipping 2-feature-b/2.1-bugfix-c and its subtasks \x{2014} it could not be read";
my $PERL_WARNING = qr/Use of uninitialized|at \S+ line \d+/;


# `valid` with 2.1 at $mode, under a mode guard. Skips the subtest when the
# mode is not enforced here (root, or a filesystem without permission bits).
sub unreadable_fixture {
    my ($v, $mode, $rel) = @_;
    $rel //= '2-feature-b/2.1-bugfix-c';
    my ($repo, $base) = repo_or_skip();
    build_valid($v, $base);
    plan skip_all => 'chmod 0000 is not enforced here' unless CWFTest::Fixtures::permissions_enforced("$base/$rel");
    my $guard = CWFTest::Fixtures::mode_guard("$base/$rel");
    chmod $mode, "$base/$rel" or die "chmod: $!";
    return ($repo, $base, $guard);
}

subtest 'TC-2b (FR2): a breach below the displayed depth still stops the view' => sub {
    for my $v (@FIXED) {
        my ($repo, $base) = repo_or_skip();
        my $p = mk_task($v, $base, '5-feature-p', 'In Progress');
        symlink('.', "$p/5.1-feature-x") or die $!;
        for my $fmt ([], ['--format=json']) {
            local $SIG{ALRM} = sub { die "timeout\n" };
            alarm 10;
            my ($x, $out, $err) = agg($repo, $v, '--depth=0', @$fmt);
            alarm 0;
            is($x, 65, "$v @$fmt: exit 65");
            like($err, qr/BROKEN TASK TREE/, "$v @$fmt: the banner");
            is($out, '', "$v @$fmt: no stdout");
        }
    }
};

for my $mode (0000, 0400) {
    my $label = sprintf '%04o', $mode;
    subtest "TC-8 (AC1): 2.1 at $label is reported and the view carries on" => sub {
        for my $v (@FIXED) {
            my ($repo, $base, $guard) = unreadable_fixture($v, $mode);
            for my $case ([ [ '--depth=-1' ], [1, 2, 10] ],
                          [ [ '--depth=0' ],  [1, 2, 10] ],
                          [ [ '--limit=1' ],  [1] ],
                          [ [ '10' ],         [10] ]) {
                my ($args, $nums) = @$case;
                my ($x, $out, $err) = agg($repo, $v, @$args);
                $out = $out;
                is($x, 3, "$v @$args: exit 3");
                is_deeply(nums_of($out), $nums, "$v @$args: the readable tasks in scope");
                like($out, qr/\n\n\Q$SKIP_LINE\E\n\z/, "$v @$args: the report ends the text");
                unlike($err, $PERL_WARNING, "$v @$args: no Perl warning");

                ($x, $out, $err) = agg($repo, $v, @$args, '--format=json');
                is($x, 3, "$v @$args json: exit 3");
                my $doc = eval { JSON::PP->new->decode($out) } || {};
                is_deeply($doc->{unreadable}, ['2-feature-b/2.1-bugfix-c'], "$v @$args json: unreadable");
                is_deeply([ map { $_->{num} } @{ $doc->{tasks} || [] } ], [ map { "$_" } @$nums ],
                          "$v @$args json: tasks[] holds only readable tasks");
                unlike($err, $PERL_WARNING, "$v @$args json: no Perl warning");
            }
        }
    };
}

subtest 'TC-9 (AC1): an unprintable unreadable path is withheld, not dropped' => sub {
    for my $v (@FIXED) {
        my ($repo, $base) = repo_or_skip();
        my $p = mk_task($v, $base, '5-feature-p', 'In Progress');
        my $bad = "5.1-feature-a\e[2Jb";
        mk_task($v, $base, "5-feature-p/$bad", 'In Progress');
        plan skip_all => 'chmod 0000 is not enforced here' unless CWFTest::Fixtures::permissions_enforced("$p/$bad");
        my $guard = CWFTest::Fixtures::mode_guard("$p/$bad");
        chmod 0000, "$p/$bad" or die $!;

        my ($x, $out, $err) = agg($repo, $v, '--depth=-1');
        is($x, 3, "$v: exit 3");
        like($out, qr/\n\nskipping \(unprintable task path\) and its subtasks/, "$v: text marker");
        unlike($out . $err, qr/\e/, "$v text: no ESC in either stream");

        ($x, $out, $err) = agg($repo, $v, '--depth=-1', '--format=json');
        is($x, 3, "$v json: exit 3");
        is_deeply((eval { JSON::PP->new->decode($out) } || {})->{unreadable}, [undef], "$v json: null");
        unlike($out . $err, qr/\e|\\u00/, "$v json: no ESC, no \\u00 escape");
    }
};

for my $mode (0000, 0400) {
    my $label = sprintf '%04o', $mode;
    subtest "TC-10 (AC2): a task root at $label is an error" => sub {
        for my $v (@FIXED) {
            my ($repo, $base) = repo_or_skip();
            build_valid($v, $base);
            plan skip_all => 'chmod 0000 is not enforced here' unless CWFTest::Fixtures::permissions_enforced($base);
            my $guard = CWFTest::Fixtures::mode_guard($base);
            chmod $mode, $base or die $!;
            for my $args ([], ['2'], ['b'], ['--format=json']) {
                my ($x, $out, $err) = agg($repo, $v, @$args);
                is($x, 1, "$v @$args: exit 1");
                like($err, qr/\AError: cannot read the task root /, "$v @$args: the error");
                is($out, '', "$v @$args: no stdout");
            }
        }
    };
}

subtest 'TC-11 (S4): an unreadable level met while resolving' => sub {
    for my $v (@FIXED) {
        my ($repo, $base, $guard) = unreadable_fixture($v, 0000);
        my ($x, $out, $err) = agg($repo, $v, '2.1.1');
        is($x, 2, "$v: exit 2");
        is($err, "Error: cannot enumerate tasks: part of the task tree is unreadable\n", "$v: the error");
        is($out, '', "$v: no stdout");
    }
};

subtest 'TC-12 (S2): the named task itself is unreadable' => sub {
    for my $v (@FIXED) {
        my ($repo, $base, $guard) = unreadable_fixture($v, 0000);
        my ($x, $out, $err) = agg($repo, $v, '2.1');
        is($x, 3, "$v: exit 3");
        is($out, "Task Progress:\n\n\n$SKIP_LINE\n", "$v: header, no rows, the report");
        ($x, $out) = agg($repo, $v, '2.1', '--format=json');
        is($x, 3, "$v json: exit 3");
        is_deeply(eval { JSON::PP->new->decode($out) },
                  { tasks => [], unreadable => ['2-feature-b/2.1-bugfix-c'] }, "$v json: empty tasks, the report");
    }
};

subtest 'TC-13 (S2): a named task the walk did not see' => sub {
    for my $v (@FIXED) {
        my ($repo, $base) = repo_or_skip();
        build_valid($v, $base);
        local $ENV{CWF_TEST_HIDE_DIR} = "$base/10-feature-e";
        local $ENV{PERL5LIB} = join ':', grep { defined && length } "$FindBin::Bin/lib", $ENV{PERL5LIB};
        local $ENV{PERL5OPT} = join ' ', grep { defined && length } $ENV{PERL5OPT}, '-MCWFTestShim::HideDuringWalk';
        my ($x, $out, $err) = agg($repo, $v, '10');
        is($x, 2, "$v: exit 2");
        is($err, "Error: no task matches identifier\n", "$v: the error");
        is($out, '', "$v: no stdout");
    }
};

subtest 'TC-14 (AC5, FR4): unsafe names and Status values are clamped' => sub {
    for my $v (@FIXED) {
        my ($repo, $base) = repo_or_skip();
        my $name = "3-feature-a\e[2J\x9bb";
        my $d = mk_task($v, $base, $name, 'In Progress');
        my ($first) = CWFTest::StatusTree::phase_files($v, 'feature');
        write_file("$d/$first", "# x\n\n## Status\n**Status**: Weird\n");
        mk_task($v, $base, '4-feature-s', "In\e[2J\x{9b}Progress");   # U+009B: the file must decode (Task 303.1)

        for my $fmt ([], ['--format=json']) {
            my ($x, $out, $err) = agg($repo, $v, '--workflow', @$fmt);
            my $what = "$v @$fmt";
            unlike($out, qr/[\x1b\x9b]/, "$what: stdout has no ESC or CSI byte");
            unlike($err, qr/[\x1b\x9b]/, "$what: stderr has no ESC or CSI byte");
            like($err, qr/^Warning: Unknown status "Weird" in task 3, \Q$first\E$/m,
                 "$what: the warning names the task by number");
            unlike($err, qr/feature-a/, "$what: and never by slug");
            if (@$fmt) {
                unlike($out, qr/\\u00/, "$what: no \\u00 escape");
                my %t = map { $_->{num} => $_ } @{ (eval { JSON::PP->new->decode($out) } || {})->{tasks} || [] };
                is($t{3}{task}, undef, "$what: task null for the unsafe name");
                ok(!(grep { defined $_->{status} } @{ $t{4}{workflow_files} || [{ status => 'x' }] }),
                   "$what: status null for the unsafe value");
            } else {
                like($out, qr/^\S 3 \(feature\): \(withheld\) - /m, "$what: slug withheld");
                like($out, qr/^  \S [a-j]-\S+\s+\(withheld\)\t/m, "$what: status withheld");
            }
        }
    }
};

subtest 'TC-15 (S5): the Unknown-status warning names task and phase file' => sub {
    for my $v (@FIXED) {
        my ($repo, $base) = repo_or_skip();
        my $d = mk_task($v, $base, '7-chore-w', 'In Progress');
        my ($first) = CWFTest::StatusTree::phase_files($v, 'chore');
        write_file("$d/$first", "# x\n\n## Status\n**Status**: Weird\n");
        my ($x, undef, $err) = agg($repo, $v);
        is($x, 0, "$v: exit 0");
        like($err, qr/^Warning: Unknown status "Weird" in task 7, \Q$first\E$/m, "$v: the wording");
    }
};

# Task 294 TC-S6: the warning means "unrecognised", not "scores 0": a project
# status configured at 0% is recognised and draws none.
subtest 'TC-S6: a configured 0% status draws no Unknown-status warning' => sub {
    for my $v (@FIXED) {
        my ($repo, $base) = repo_or_skip();
        my $cfg = "$base/cwf-project.json";
        my $doc = -f $cfg ? must_read_json($cfg) : {};
        # No Cancelled key: a terminal status the map omits is still no warning.
        $doc->{workflow}{'status-values'} = { Backlog => 0, 'To-Do' => 0, 'In Progress' => 25,
            Blocked => 15, Testing => 75, Finished => 100, Skipped => 100, Deferred => 0 };
        CWF::IO::write_json($cfg, $doc, mode => 0600);
        my $d = mk_task($v, $base, '7-chore-w', 'In Progress');
        my @files = CWFTest::StatusTree::phase_files($v, 'chore');
        write_file("$d/$files[0]", "# x\n\n## Status\n**Status**: Deferred\n");
        write_file("$d/$files[1]", "# x\n\n## Status\n**Status**: Weird\n");
        write_file("$d/$files[2]", "# x\n\n## Status\n**Status**: Cancelled\n");
        my ($x, undef, $err) = agg($repo, $v);
        is($x, 0, "$v: exit 0");
        unlike($err, qr/Unknown status "Deferred"/, "$v: no warning for a configured 0%");
        unlike($err, qr/Unknown status "Cancelled"/, "$v: nor for a terminal status");
        like($err, qr/Unknown status "Weird"/, "$v: still warns for an unrecognised one");
    }
};

subtest 'an unrecognised exception exits 255, never a leftover errno' => sub {
    my ($repo, $base) = repo_or_skip();
    my $lib = CWFTest::Fixtures::repo_root() . '/.cwf/lib';
    my $child = write_file("$repo/child.pl", <<"PERL");
use strict;
use warnings;
use lib '$lib';
use CWF::StatusAggregator::Core ();
no warnings 'redefine';
*CWF::StatusAggregator::Core::enumerate_tasks = sub { \$! = 2; die "boom\\n" };
CWF::StatusAggregator::Core::view_scope('', 0);
PERL
    local $ENV{GIT_CEILING_DIRECTORIES} = dirname($repo);
    my ($x, undef, $err) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, $^X, $child);
    is($x, 255, 'exit 255, not ENOENT (2), which reads as "unresolved"');
    like($err, qr/\Aboom$/, 'the exception itself is on stderr');
};

# ===========================================================================
# Task 302.5 TC-S3: review rounds, owner records and keepalive refs (--workflow).
# ===========================================================================

use CWF::TaskState ();

my %STEP = (f => 'implementation-exec', g => 'testing-exec');

# A round record under $dir for phase $letter, run key $key; returns its digest.
sub put_round {
    my ($dir, $letter, $key, @lenses) = @_;
    my ($num) = File::Basename::basename($dir) =~ /\A([\d.]+)-/;
    my ($o, $why) = CWF::TaskState::compose_round(family => 'changeset', task => $num,
        letter => $letter, lenses => \@lenses, start => 'a' x 40, end => 'b' x 40);
    die "compose_round: $why" unless defined $o;
    write_file("$dir/changeset-reviews/$STEP{$letter}/$key/round", $o);
    return ($o =~ /^digest ([0-9a-f]{12})$/m)[0];
}

sub put_flags {
    my ($dir, $key, @flags) = @_;
    my ($num) = File::Basename::basename($dir) =~ /\A([\d.]+)-/;
    my ($o, $why) = CWF::TaskState::compose_resolutions(task => $num, letter => 'g', key => $key,
        flags => [map { [security => CWF::TaskState::finding_key($_->[0]), @$_[1 .. $#$_]] } @flags]);
    die "compose_resolutions: $why" unless defined $o;
    write_file("$dir/changeset-reviews/testing-exec/$key/resolutions", $o);
}

sub key { ('c' x 12) . "-$_[0]" }

sub git_ok { my ($repo, @a) = @_; system('git', '-C', $repo, @a) == 0 or die "git @a" }

subtest 'TC-S3: round lines, flags and owner records' => sub {
    my ($repo, $base) = repo_or_skip();
    my $d = mk_task('v2.1', $base, '7-feature-r', 'In Progress');
    put_round($d, 'f', key(100), [security => 'no findings'], [robustness => 'capture-absent']);
    put_round($d, 'g', key(100), [security => 'findings']);
    put_round($d, 'g', key(200), [security => 'findings']);
    my ($x, $out) = agg($repo, 'v2.1', '7', '--workflow');
    is($x, 0, 'exit 0');
    like($out, qr/^      review round ${\ key(100)}: partial$/m,
         'an f- round with no disposition record still prints its line');
    like($out, qr/^      review round ${\ key(100)}: terminal$/m, 'an older g- round: no flags clause');
    like($out, qr/^      review round ${\ key(200)}: terminal; flags: absent$/m,
         'the owed round with no record: flags: absent');
    like($out, qr/^  keepalive refs: none$/m, 'runs and no refs: none');

    put_flags($d, key(200), ['x', 'applied']);
    (undef, $out) = agg($repo, 'v2.1', '7', '--workflow');
    like($out, qr/: terminal; flags: applied 1, backlog 0, raised 0, declined 0$/m, 'flags counted on the owed round');
    write_file("$d/changeset-reviews/testing-exec/${\ key(100)}/resolutions", "junk\n");
    (undef, $out) = agg($repo, 'v2.1', '7', '--workflow');
    like($out, qr/^      review round ${\ key(100)}: terminal; flags: unverified \(record-field-invalid\)$/m,
         'an older round\'s unreadable record is reported, never dropped');

    my $digest = put_round($d, 'g', key(200), [security => 'findings']);
    CWF::TaskState::code_review_disposition_set("$d/g-testing-exec.md", kind => 'waived',
        round => key(200), round_digest => $digest, reason => 'accepted');
    (undef, $out) = agg($repo, 'v2.1', '7', '--workflow');
    like($out, qr/code review: WAIVED.* round ${\ key(200)}$/m, 'a binding waiver: round <key>');
    like($out, qr/: terminal$/m, '...and the owed round carries no clause');
    unlike($out, qr/flags: absent/, '...nothing owed under a binding waiver');

    put_round($d, 'g', key(200), [security => 'findings'], [robustness => 'findings']);
    (undef, $out) = agg($repo, 'v2.1', '7', '--workflow');
    like($out, qr/ round ${\ key(200)} \(does not bind\)$/m, 'a waiver over a rewritten round');
    like($out, qr/: terminal; flags: applied 1/m, '...and flags are owed again');

    write_file("$d/changeset-reviews/testing-exec/${\ key(200)}/round", "junk\n");
    (undef, $out) = agg($repo, 'v2.1', '7', '--workflow');
    like($out, qr/^      review round ${\ key(200)}: unverified \(record-field-invalid\)/m,
         'a tampered round: unverified, its reason');
};

# Task 302.6: a task whose format version cannot be read is listed with its
# class, and the walk carries on to the next task.
subtest 'TC-S3: a task with a refused format version is listed, and the walk goes on' => sub {
    my ($repo, $base) = repo_or_skip();
    my $bad = mk_task('v2.1', $base, '7-feature-mixed', 'In Progress');
    write_file("$bad/g-testing-exec.md",
               "# g\n\n## Task Reference\n- **Template Version**: 2.2\n\n## Status\n**Status**: Backlog\n");
    mk_task('v2.1', $base, '8-feature-fine', 'In Progress');
    my ($x, $out) = agg($repo, 'v2.1', '--workflow');
    is($x, 0, 'exit 0');
    like($out, qr/review rounds: unverified \(format-version-mixed\)/,
         'the refused task names its class');
    like($out, qr/^\s*[-+*?] 8 \(/m, 'and the next task is still listed');
};

subtest 'TC-S3: a Re-review superseded by its round, and owner records with no runs' => sub {
    my ($repo, $base) = repo_or_skip();
    my $d = mk_task('v2.1', $base, '8-feature-s', 'In Progress');
    put_round($d, 'g', key(100), [security => 'no findings']);
    CWF::TaskState::code_review_disposition_set("$d/g-testing-exec.md", kind => 're-review',
                                                round => key(100));
    put_round($d, 'g', key(200), [security => 'no findings']);
    my (undef, $out) = agg($repo, 'v2.1', '8', '--workflow');
    like($out, qr/code review: RE-REVIEW.* round ${\ key(100)}$/m,
         'a superseded Re-review: the round alone, no marker');

    File::Path::remove_tree("$d/changeset-reviews/testing-exec/${\ key(200)}",
                            "$d/changeset-reviews/testing-exec/${\ key(100)}");
    (undef, $out) = agg($repo, 'v2.1', '8', '--workflow');
    like($out, qr/ round ${\ key(100)} \(unverified: no-runs\)$/m, 'no runs: unverified: no-runs');

    put_round($d, 'g', key(100), [security => 'no findings']);
    my $runs = "$d/changeset-reviews/testing-exec";
    SKIP: {
        skip 'chmod 0000 is not enforced here', 3
            unless CWFTest::Fixtures::permissions_enforced($runs);
        my ($x, $got);
        {
            my $guard = CWFTest::Fixtures::mode_guard($runs);
            chmod 0000, $runs or die;
            ($x, $got) = agg($repo, 'v2.1', '8', '--workflow');
        }
        like($got, qr/^      review rounds: unverified \(enumeration-failed\)$/m, 'enumeration failure');
        like($got, qr/ round ${\ key(100)} \(unverified: enumeration-failed\)$/m, '...the owner keeps its round');
        is($x, 0, '...and the exit status is unchanged');
    }
};

subtest 'TC-S3: a symlinked phase file is not audited' => sub {
    my ($repo, $base) = repo_or_skip();
    my $d = mk_task('v2.1', $base, '9-feature-t', 'In Progress');
    put_round($d, 'f', key(100), [security => 'no findings']);
    rename "$d/f-implementation-exec.md", "$repo/elsewhere.md" or die;
    symlink "$repo/elsewhere.md", "$d/f-implementation-exec.md" or die;
    chmod 0000, "$repo/elsewhere.md" or die;     # read would fail loudly
    my (undef, $out) = agg($repo, 'v2.1', '9', '--workflow');
    chmod 0600, "$repo/elsewhere.md";
    unlike($out, qr/review round/, 'no round lines for a phase the walk does not trust');
    like($out, qr/f-implementation-exec\.md.*not-a-regular-file/, '...its missing line reports it');
};

subtest 'TC-S3: keepalive refs counted per task, listed once per walk' => sub {
    my ($repo, $base) = repo_or_skip();
    my $p = mk_task('v2.1', $base, '302-feature-p', 'Finished');
    mk_task('v2.1', $base, '302-feature-p/302.1-chore-q', 'Finished');
    mk_task('v2.1', $base, '3020-feature-z', 'Finished');
    mk_task('v2.1', $base, '4-feature-quiet', 'Finished');
    git_ok($repo, 'update-ref', 'refs/cwf/302.1/' . key(1), 'HEAD');
    git_ok($repo, 'update-ref', 'refs/cwf/302/' . key(2), 'HEAD');
    git_ok($repo, 'update-ref', 'refs/cwf/3020/' . key(3), 'HEAD');

    # A git wrapper first on PATH logs each for-each-ref, and fails it on demand.
    my $bin = "$repo/.bin";
    File::Path::make_path($bin);
    my $real = (grep { -x "$_/git" } split /:/, $ENV{PATH})[0] . '/git';
    write_file("$bin/git", "#!/bin/sh\nfor a in \"\$\@\"; do [ \"\$a\" = for-each-ref ] && "
        . "{ echo x >> '$repo/.fer'; [ -e '$repo/.fail' ] && exit 1; }; done\nexec '$real' \"\$\@\"\n");
    chmod 0700, "$bin/git" or die;
    local $ENV{PATH} = "$bin:$ENV{PATH}";

    my ($x, $out) = agg($repo, 'v2.1', '--workflow', '--depth=-1');
    like($out, qr/^\* 302 .*\n  keepalive refs: 2 kept$/m, '302 counts its own and its subtask\'s');
    like($out, qr/^  \* 302\.1 .*\n  keepalive refs: 1 kept$/m, '302.1 its own');
    like($out, qr/^\* 3020 .*\n  keepalive refs: 1 kept$/m, '3020 is not 302\'s');
    unlike($out, qr/^\* 4 .*\n  keepalive/m, 'no refs and no runs: no line');
    is(scalar(() = read_file("$repo/.fer") =~ /x/g), 1, 'one for-each-ref per walk');

    git_ok($repo, 'update-ref', '-d', 'refs/cwf/302/' . key(2));
    git_ok($repo, 'update-ref', '-d', 'refs/cwf/302.1/' . key(1));
    put_round($p, 'g', key(100), [security => 'no findings']);
    (undef, $out) = agg($repo, 'v2.1', '302', '--workflow');
    like($out, qr/^\* 302 .*\n  keepalive refs: none$/m, 'a Finished task with its refs gone: none');

    write_file("$base/6-spike-u/a-task-plan.md", "## Status\n**Status**: Finished\n");
    (undef, $out) = agg($repo, 'v2.1', '6', '--workflow');
    unlike($out, qr/keepalive refs/, 'an undetermined phase set with no refs: no line');
    git_ok($repo, 'update-ref', 'refs/cwf/6/' . key(4), 'HEAD');
    (undef, $out) = agg($repo, 'v2.1', '6', '--workflow');
    like($out, qr/^  keepalive refs: 1 kept$/m, '...with refs standing: still counted');

    write_file("$repo/.fail", '');
    ($x, $out) = agg($repo, 'v2.1', '--workflow', '--depth=-1');
    unlike($out, qr/keepalive refs: (?:none|\d)/, 'a failed listing: no per-task line');
    like($out, qr/^keepalive refs: not listed$/m, '...one walk-level line');
    is($x, 0, '...and the exit status is unchanged');
};

# Task 308: a v2.0 task in a sweep is listed, never read, and clamped.
subtest 'Task 308: v2.0 tasks in a mixed tree' => sub {
    my ($repo, $base) = repo_or_skip();
    build_valid('v2.1', $base);
    my $v20 = sub { CWFTest::Fixtures::create_v20_task("$base/$_[0]", 'Finished') };
    $v20->('3-feature-old');
    $v20->('2-feature-b/2.2-chore-oldsub');
    $v20->("4-feature-\x{e9}vil");
    my ($x, $out, $err) = agg($repo, 'v2.1', '--depth=-1', '--workflow');
    is($x, 0, 'exit 0') or diag $err;
    like($out, qr/^\? 3 \(feature\): old - not read \(the old v2\.0 phase-file names\)$/m, 'top-level line');
    like($out, qr/^  \? 2\.2 \(chore\): oldsub - not read/m, 'nested line');
    like($out, qr/^\? 4 \(feature\): \(withheld\) - not read/m, 'a hostile slug is withheld');
    unlike($out, qr/a-plan\.md|\x{e9}vil/, 'no phase file listed, nothing hostile printed');
    like($out, qr/^\+ 2 \(feature\): b - 25%$/m, 'the parent\'s progress is unchanged');

    ($x, $out) = agg($repo, 'v2.1', '--depth=-1', '--workflow', '--format=json');
    my $doc = eval { JSON::PP->new->decode($out) } || {};
    my %by = map { ($_->{num} => $_) } @{ $doc->{tasks} || [] };
    ok($by{3} && $by{3}{unsupported}, 'JSON marks it');
    ok(!exists $by{3}{workflow_files}, 'with no workflow_files');
    is($by{3} && $by{3}{progress}, undef, 'and no progress');
    is($by{4} && $by{4}{task}, undef, 'a hostile name is null');
    is($by{2} && $by{2}{progress}, 25, 'the parent is not changed');
};

done_testing();
