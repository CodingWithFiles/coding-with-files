#!/usr/bin/env perl
#
# exec-size.t - Task 312.4: `security-review-changeset --measure` and
# `cwf-exec-size`, on fixture repositories.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file must_read_bytes run_cmd commit_all);
use CWF::Common ();

CWFTest::Fixtures::tap_utf8();
CWFTest::Fixtures::isolate_git(tempdir(CLEANUP => 1));

my $HELPERS = "$FindBin::Bin/../.cwf/scripts/command-helpers";
my $SRC     = "$HELPERS/security-review-changeset";
my $SIZE    = "$HELPERS/cwf-exec-size";
my $TASK    = 'implementation-guide/1-feature-size';
my @FILES   = qw(a-task-plan.md b-requirements-plan.md c-design-plan.md d-implementation-plan.md
                 e-testing-plan.md f-implementation-exec.md g-testing-exec.md h-rollout.md
                 i-maintenance.md j-retrospective.md);

sub phase {
    my (%o) = @_;
    return "# T\n**Task**: 1 (feature)\n\n## Task Reference\n- **Template Version**: 2.2\n"
         . (defined $o{anchor} ? "- **Review Anchor**: $o{anchor}\n" : '')
         . "\n## Goal\nx\n" . ($o{body} // '')
         . "\n## Status\n**Status**: " . ($o{status} // 'In Progress') . "\n";
}

sub d_file { phase(status => 'Finished', body => "\n## Trade-offs\n$_[0]\n") }

sub lines { join '', map { "line $_\n" } 1 .. $_[0] }

# A v2.2 feature task whose f- spans two review rounds. Production in the window:
# src/a.pl (10) and src/b.pl (5) = 15; vendor/ (a declared .review rule) and the
# task's markdown are left out. %o: f_untracked, finished (default 1),
# finished_on_disk_only, anchor (none|dash|later), expected (d- line).
sub mk {
    my (%o) = @_;
    my $root = tempdir(CLEANUP => 1) . '/repo';
    my $dir  = "$root/$TASK";
    write_file("$root/implementation-guide/cwf-project.json",
        qq({"supported-task-types":["feature"],"versioning":{"major_minor":"v1.0"},)
      . qq("directory-structure":{"base-path":"implementation-guide"},)
      . qq("security":{"review":{"exclude-paths":{"review":["vendor/**"]}}}}\n));
    for my $f (@FILES) {
        next if $f =~ /\Af-/ && $o{f_untracked};
        write_file("$dir/$f", phase());
    }
    system('git', 'init', '-q', '--initial-branch=main', $root) == 0 or die 'git init';
    system('git', '-C', $root, 'config', 'user.email', 't@example.com') == 0 or die;
    system('git', '-C', $root, 'config', 'user.name', 'T') == 0 or die;
    system('git', '-C', $root, 'checkout', '-q', '-b', 'feature/1-size') == 0 or die;
    commit_all($root, 'baseline');
    write_file("$dir/d-implementation-plan.md",
               d_file($o{expected} // '- **Expected size**: 12'));
    my $d = commit_all($root, 'Task 1: Complete implementation plan phase');

    my $anchor = ($o{anchor} // '') eq 'none' ? undef
               : ($o{anchor} // '') eq 'dash' ? "-$d" : $d;
    write_file("$dir/f-implementation-exec.md", phase(anchor => $anchor, body => "r1\n"));
    write_file("$root/src/a.pl", lines(10));
    write_file("$root/vendor/v.pl", lines(7));
    if ($o{f_untracked}) {
        system('git', '-C', $root, 'add', 'src', 'vendor') == 0 or die;
        system('git', '-C', $root, 'commit', '-q', '-m', 'code') == 0 or die;
        return ($root, $dir, $d);
    }
    my $r1 = commit_all($root, 'round 1');
    my $done = ($o{finished} // 1) && !$o{finished_on_disk_only};
    write_file("$dir/f-implementation-exec.md",
               phase(anchor => $anchor, body => "r1\nr2\n", status => $done ? 'Finished' : 'In Progress'));
    write_file("$root/src/b.pl", lines(5));
    write_file("$dir/notes.md", lines(4));
    my $r2 = commit_all($root, 'Task 1: Complete implementation exec phase');
    if ($o{finished_on_disk_only}) {
        write_file("$dir/f-implementation-exec.md",
                   phase(anchor => $anchor, body => "r1\nr2\n", status => 'Finished'));
    }
    if (($o{anchor} // '') eq 'later') {
        write_file("$dir/f-implementation-exec.md",
                   phase(anchor => $r1, body => "r1\nr2\n", status => 'Finished'));
        $r2 = commit_all($root, 'later anchor');
    }
    return ($root, $dir, $d, $r2);
}

sub in_repo { my ($root, @cmd) = @_; return run_cmd({ chdir => $root }, @cmd) }

sub measure { my ($root) = @_; return in_repo($root, $SRC, '--measure', '--task-num=1') }

sub size {
    my ($root, $bin) = @_;
    return in_repo($root, $bin // $SIZE, '--task-num=1');
}

sub outcome { $_[0] =~ /^- \*\*Outcome\*\*: (.*)$/m ? $1 : undef }

# ---------------------------------------------------------------------------
# Task 327 c- D2: a sealed task's window is its f- seals', from the oldest's
# start to the newest's end; the Review Anchor is not read.
subtest 'D2: the window comes from the f- seals' => sub {
    my $root = tempdir(CLEANUP => 1) . '/repo';
    write_file("$root/implementation-guide/cwf-project.json",
        qq({"supported-task-types":["feature"],"versioning":{"major_minor":"v1.0"},)
      . qq("directory-structure":{"base-path":"implementation-guide"}}\n));
    system('git', 'init', '-q', '--initial-branch=main', $root) == 0 or die 'git init';
    system('git', '-C', $root, 'config', 'user.email', 't@example.com') == 0 or die;
    system('git', '-C', $root, 'config', 'user.name', 'T') == 0 or die;
    commit_all($root, 'base');
    CWFTest::Fixtures::baseline_line($root);
    my (undef, $start) = run_cmd({ chdir => $root }, 'git', 'rev-parse', 'HEAD');
    chomp $start;
    write_file("$root/$TASK/$_", phase(anchor => ('0' x 40))) for @FILES;
    commit_all($root, 'task');
    write_file("$root/src/a.pl", lines(10));
    commit_all($root, 'code 1');
    CWFTest::Fixtures::waive_seed($root, "$root/$TASK", 'f');
    write_file("$root/src/b.pl", lines(5));
    my $end = commit_all($root, 'code 2');
    CWFTest::Fixtures::waive_seed($root, "$root/$TASK", 'f');
    write_file("$root/src/c.pl", lines(3));
    commit_all($root, 'after the last seal');
    my ($rc, $out, $err) = measure($root);
    is($rc, 0, 'exit 0') or diag $err;
    is($out, "measured 15 $start $end\n", 'oldest start to newest end; later work left out');
    # The seals cannot be judged (signing required where seals refuse to read it): exit 1.
    my $xdg = tempdir(CLEANUP => 1);
    write_file("$xdg/git/config", "[cwf]\n\treviewSigning = required\n");
    local $ENV{XDG_CONFIG_HOME} = $xdg;
    ($rc, $out, $err) = measure($root);
    is($rc, 1, 'seal walk failure: exit 1');
    like($err, qr/the seal chain cannot be read: .*XDG_CONFIG_HOME/, '...naming the cause');
};

subtest 'TC-1: the count spans the whole window, on the cap basis' => sub {
    my ($root, undef, $d, $end) = mk();
    my ($rc, $out) = measure($root);
    is($rc, 0, 'exit 0');
    is($out, "measured 15 $d $end\n", 'both rounds counted; vendor/ and task markdown left out');
};

subtest 'TC-2: read-only, and a number past the cap' => sub {
    my ($root) = mk();
    write_file("$root/untracked.pl", lines(3));
    my $index = must_read_bytes("$root/.git/index");
    my (undef, $status) = in_repo($root, 'git', 'status', '--porcelain');
    my ($parent) = CWF::Common::scratch_parent($root);
    my ($rc1, $o1) = in_repo($root, $SRC, '--measure', '--task-num=1', '--max-lines=1');
    my ($rc2, $o2) = measure($root);
    is($rc1, 0, 'over the cap: exit 0');
    like($o1, qr/\Ameasured 15 /, 'over the cap: still measured');
    is($o2, $o1, 'a second run gives the same line');
    is(must_read_bytes("$root/.git/index"), $index, 'live index unchanged');
    my (undef, $status2) = in_repo($root, 'git', 'status', '--porcelain');
    is($status2, $status, 'git status unchanged');
    ok(!-e "$root/.git/refs/cwf", 'no refs/cwf/ written');
    ok(!-e "$parent/task-1", 'no scratch leaf written');
};

subtest 'TC-3: the anchor checks' => sub {
    my %want = (none => 'anchor missing', dash => 'anchor missing', later => 'anchor rejected');
    for my $case (sort keys %want) {
        my ($root) = mk(anchor => $case);
        my ($rc, $out) = measure($root);
        is($rc, 0, "$case: exit 0");
        is($out, "measurement failed: $want{$case}\n", "$case: $want{$case}");
    }
    my ($root) = mk(f_untracked => 1);
    my ($rc, $out) = measure($root);
    is($out, "measurement failed: anchor missing\n", 'f- never committed: anchor missing');
};

subtest 'TC-4: --measure usage' => sub {
    my ($root) = mk();
    for my $args (['--measure'], ['--measure', '--task-num=1', '--phase-stem=testing-exec']) {
        my ($rc, $out, $err) = in_repo($root, $SRC, @$args);
        is($rc, 1, "@$args: exit 1");
        like($err, qr/--measure needs --task-num/, "@$args: usage message");
    }
};

subtest 'TC-5: outcomes either side of 1.5x' => sub {
    my %want = (10 => 'within', 9 => 'over', 0 => 'over');
    for my $exp (sort keys %want) {
        my ($root) = mk(expected => "- **Expected size**: $exp");
        my ($rc, $out) = size($root);
        is($rc, 0, "expected $exp: exit 0");
        is(outcome($out), $want{$exp}, "expected $exp, measured 15: $want{$exp}");
        like($out, qr/^- \*\*Measured size\*\*: 15 production edit-lines \(f-, [0-9a-f]{7}\.\.[0-9a-f]{7}\)$/m,
             "expected $exp: measured line");
        if ($want{$exp} eq 'over') {
            like($out, qr/^- \*\*Reason\*\*: <bought: … \| estimate: …>$/m, "expected $exp: reason slot");
        }
        else {
            unlike($out, qr/Reason/, "expected $exp: no reason slot");
        }
        cmp_ok(scalar(() = $out =~ /\n/g), '<=', 4, "expected $exp: at most four lines");
    }
};

subtest 'TC-6: d- tokens' => sub {
    my ($root, $dir) = mk();
    my %cases = (
        "- **Expected size**: unknown: SECRETREASON" => 'd- unknown',
        'x'                                           => 'd- missing',
        "- **Expected size**: 3\n- **Expected size**: 4" => 'd- duplicate',
        '- **Expected size**: <n | unknown: reason>' => 'd- not an integer',
        '- **Expected size**: -3'  => 'd- not an integer',
        '- **Expected size**: 07'  => 'd- not an integer',
        '- **Expected size**: 1.5' => 'd- not an integer',
        "```\n- **Expected size**: 9\n```" => 'd- missing',
    );
    for my $body (sort keys %cases) {
        write_file("$dir/d-implementation-plan.md", d_file($body));
        my ($rc, $out) = size($root);
        is($rc, 0, "$cases{$body}: exit 0");
        is(outcome($out), "no comparison: $cases{$body}", $cases{$body});
        unlike($out, qr/SECRETREASON/, "$cases{$body}: d- reason text not copied");
    }
    write_file("$dir/d-implementation-plan.md", phase());
    my (undef, $out) = size($root);
    is(outcome($out), 'no comparison: d- missing', 'no ## Trade-offs: d- missing');
};

subtest 'TC-7: f- must be closed in a commit' => sub {
    for my $case ([finished => 0], [finished_on_disk_only => 1], [f_untracked => 1]) {
        my ($root) = mk(@$case);
        my ($rc, $out) = size($root);
        is($rc, 0, "$case->[0]: exit 0");
        is(outcome($out), 'no comparison: f- not closed', "$case->[0]: f- not closed");
    }
};

subtest 'TC-7b: an inherited GIT_DIR does not redirect the closed check' => sub {
    my ($root)  = mk(finished => 0);
    my ($decoy) = mk();
    my ($rc, $out);
    {
        local $ENV{GIT_DIR} = "$decoy/.git";
        ($rc, $out) = size($root);
    }
    is($rc, 0, 'exit 0');
    is(outcome($out), 'no comparison: f- not closed', 'reads the cwd repository, not GIT_DIR');
};

subtest 'TC-8: helper error, via a stub measure' => sub {
    my ($root) = mk();
    CWFTest::Fixtures::install_cwf($root);
    my $stub = "$root/.cwf/scripts/command-helpers/security-review-changeset";
    my $bin  = "$root/.cwf/scripts/command-helpers/cwf-exec-size";
    my $good = 'measured 15 ' . ('a' x 40) . ' ' . ('b' x 40);
    my @cases = (
        ['exits 1',            "print STDERR qq{STUBNOISE\\n}; exit 1;", 'no comparison: measurement failed: helper error'],
        ['prints junk',        "print qq{junk\\n}; exit 0;",            'no comparison: measurement failed: helper error'],
        ['extra line',         "print qq{$good\\nmore\\n}; exit 0;",    'no comparison: measurement failed: helper error'],
        ['stderr, valid line', "print STDERR qq{STUBNOISE\\n}; print qq{$good\\n}; exit 0;", 'within'],
    );
    for my $c (@cases) {
        write_file($stub, "#!/usr/bin/env perl\n$c->[1]\n", 0700);
        my ($rc, $out, $err) = size($root, $bin);
        is($rc, 0, "$c->[0]: exit 0");
        is(outcome($out), $c->[2], "$c->[0]: $c->[2]");
        unlike($out . $err, qr/STUBNOISE/, "$c->[0]: stub stderr not shown");
    }
};

subtest 'TC-10: bad input is refused without echo' => sub {
    my ($root) = mk();
    for my $args (['--task-num=../EVIL'], ['--EVILOPT=1'], []) {
        my ($rc, $out, $err) = in_repo($root, $SIZE, @$args);
        is($rc, 1, "@$args: exit 1");
        unlike($out . $err, qr/EVIL/, "@$args: value not echoed");
    }
    my ($rc, $out) = in_repo($root, $SIZE, '--help');
    is($rc, 0, '--help: exit 0');
    like($out, qr/\AUsage: cwf-exec-size --task-num=<num>/, '--help: usage on stdout');
};

done_testing();
