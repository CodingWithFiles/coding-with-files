#!/usr/bin/env perl
#
# cwf-active-hours.t - the helper end to end, as a subprocess, against a fixture
# git repo and a fixture config root (Task 280, TC-12 and the NFR4 cases).
#
# CLAUDE_CONFIG_DIR and HOME are always set to tempdirs in the child, so no run
# can reach the real ~/.claude.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use Cwd qw(realpath);
use JSON::PP ();
use POSIX ();
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo create_task_dir mode_guard permissions_enforced);
use CWF::ActiveHours qw(encode_project_dir);

my $HELPER = realpath("$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-active-hours");
my $LIB    = realpath("$FindBin::Bin/../.cwf/lib");
my $T0     = 1790157600;    # 2026-09-23T10:00:00Z
my $MARK   = 'SECRET-MARKER-9c1d';
my $BR     = 'feature/1-test-task';

my $base = tempdir(CLEANUP => 1);
my $repo = create_git_repo($base) or plan skip_all => 'git unavailable';
$repo = realpath($repo);

sub git {
    my ($env, @args) = @_;
    local @ENV{ keys %$env } = values %$env;
    my ($code) = CWF::Common::run_quiet('git', '-C', $repo, @args);
    die "git @args failed\n" if $code;
}
sub git_out {
    my ($out) = CWF::Common::capture_git({ chdir => $repo }, @_);
    chomp $out;
    return $out;
}
sub dated { my ($s) = @_; +{ GIT_AUTHOR_DATE => '@' . ($T0 + $s) . ' +0000',
                             GIT_COMMITTER_DATE => '@' . ($T0 + $s) . ' +0000' } }

git(dated(-1000), 'commit', '-q', '--allow-empty', '-m', 'baseline');
my $BASELINE = git_out('rev-parse', 'HEAD');

my $task = create_task_dir("$repo/implementation-guide", 'feature',
                           'Finished', 'Finished', 'In Progress');
my $a_plan = "$task/a-task-plan.md";

sub set_baseline {
    my ($line) = @_;
    open my $in, '<', $a_plan or die $!;
    my $text = do { local $/; <$in> };
    close $in;
    $text =~ s/^- \*\*Baseline Commit\*\*:.*\n//m;
    $text =~ s/^(- \*\*Branch\*\*:.*\n)/$1$line/m if defined $line;
    open my $out, '>', $a_plan or die $!;
    print $out $text;
    close $out or die "close: $!";
}
set_baseline("- **Baseline Commit**: $BASELINE\n");

git(dated(3600), 'commit', '-q', '--allow-empty', '-m', 'Task 1: Complete task plan phase');
git(dated(7200), 'commit', '-q', '--allow-empty', '-m', 'Task 1: Complete requirements plan phase');

# A fixture config root: 3 h of task activity, an entry every 10 minutes.
my $JSON = JSON::PP->new->utf8->canonical;
sub entry {
    my ($s, %o) = @_;
    my @g = gmtime($T0 + $s);
    return $JSON->encode({ type => 'attachment', cwd => $repo, gitBranch => $o{branch} // $BR,
                           timestamp => POSIX::strftime('%Y-%m-%dT%H:%M:%SZ', @g), %{ $o{extra} // {} } });
}
sub config_root {
    my (@lines) = @_;
    my $config = tempdir(CLEANUP => 1);
    my $dir = "$config/projects/" . encode_project_dir($repo);
    make_path($dir);
    my $file = "$dir/00000001-0000-0000-0000-000000000001.jsonl";
    open my $fh, '>:raw', $file or die $!;
    print $fh "$_\n" for @lines;
    close $fh or die "close: $!";
    # Fixed, after the baseline commit, whatever the clock says.
    utime $T0 + 20_000, $T0 + 20_000, $file;
    return $config;
}
my @GOOD = map { entry($_ * 600) } 0 .. 18;
my $CONFIG = config_root(@GOOD);
my $HOME   = tempdir(CLEANUP => 1);

# Run the helper from the repo with a controlled environment. Returns
# (exit, stdout, stderr).
sub run {
    my ($env, @args) = @_;
    my $d = tempdir(CLEANUP => 1);
    my $pid = fork // die "fork: $!";
    if ($pid == 0) {
        chdir $repo or POSIX::_exit(127);
        %ENV = (PATH => $ENV{PATH}, PERL5OPT => $ENV{PERL5OPT} // '',
                HOME => $HOME, CLAUDE_CONFIG_DIR => $CONFIG, %$env);
        delete $ENV{$_} for grep { !defined $ENV{$_} } keys %ENV;
        open STDOUT, '>', "$d/out" or POSIX::_exit(127);
        open STDERR, '>', "$d/err" or POSIX::_exit(127);
        exec $HELPER, @args or POSIX::_exit(127);
    }
    waitpid $pid, 0;
    my $code = $? >> 8;
    my @r = ($code);
    for my $f ('out', 'err') {
        open my $fh, '<', "$d/$f" or die $!;
        push @r, do { local $/; <$fh> } // '';
    }
    return @r;
}

subtest 'exit 0: the report' => sub {
    my ($code, $out, $err) = run({}, '1');
    is($code, 0, 'exit 0') or diag $err;
    like($out, qr/^Active hours for task 1 \(advisory; see glossary "active hours"\)$/m, 'heading');
    like($out, qr/^a-task-plan\s+1\.0$/m, 'a: 1.0 h, one decimal place');
    like($out, qr/^b-requirements-plan\s+1\.0$/m, 'b: 1.0 h');
    like($out, qr/^c-design-plan\s+1\.0  open$/m, 'c: open');
    like($out, qr/^d-implementation-plan\s+-  n\/a$/m, 'd: n/a');
    like($out, qr/^unattributed\s+0\.0$/m, 'unattributed');
    like($out, qr/^total\s+3\.0  \(includes an open phase\)$/m, 'total, labelled');
    like($out, qr/^read: 1 files, 19 entries; skipped: 0 unreadable files, 0 malformed lines, 0 cwd-excluded entries, 0 unknown checkpoint stems; mtime pre-filter on$/m,
         'diagnostics line');
    is($err, '', 'nothing on stderr');
};

subtest '--help and usage' => sub {
    my ($code, $out) = run({}, '--help');
    is($code, 0, '--help exits 0');
    like($out, qr/Advisory only: never a gate, never run or reviewer attribution/, 'states advisory-only');
    is((run({}))[0], 2, 'no argument: exit 2');
    is((run({}, '1', '2'))[0], 2, 'two arguments: exit 2');
    is((run({}, '--bogus'))[0], 2, 'unknown option: exit 2');
};

subtest 'exit 1: refusals' => sub {
    my %case = (
        'invalid task number'         => [ {}, 'abc' ],
        'unknown task'                => [ {}, '99' ],
        'relative CLAUDE_CONFIG_DIR'  => [ { CLAUDE_CONFIG_DIR => 'rel/dir' }, '1' ],
        '.. in CLAUDE_CONFIG_DIR'     => [ { CLAUDE_CONFIG_DIR => "$CONFIG/../x" }, '1' ],
        'empty CLAUDE_CONFIG_DIR'     => [ { CLAUDE_CONFIG_DIR => '' }, '1' ],
        'relative HOME'               => [ { CLAUDE_CONFIG_DIR => undef, HOME => 'home' }, '1' ],
        'missing HOME'                => [ { CLAUDE_CONFIG_DIR => undef, HOME => undef }, '1' ],
        'missing projects directory'  => [ { CLAUDE_CONFIG_DIR => tempdir(CLEANUP => 1) }, '1' ],
    );
    my $check = sub {
        my ($name, @args) = @_;
        my ($code, $out, $err) = run(@args);
        is($code, 1, "$name: exit 1");
        like($err, qr/\Acwf-active-hours: \S/, "$name: one diagnostic line");
        is($out, '', "$name: no report");
    };
    $check->($_, @{ $case{$_} }) for sort keys %case;

    my $unreadable = tempdir(CLEANUP => 1);
    make_path("$unreadable/projects");
    SKIP: {
        skip 'chmod 0000 does not deny this process', 3
            unless permissions_enforced("$unreadable/projects");
        my $guard = mode_guard("$unreadable/projects");
        chmod 0000, "$unreadable/projects";
        $check->('unopenable projects directory', { CLAUDE_CONFIG_DIR => $unreadable }, '1');
    }
};

subtest 'no task activity found: dashes, not zeros' => sub {
    my $config = config_root(map { entry($_ * 600, branch => 'main') } 0 .. 3);
    my ($code, $out) = run({ CLAUDE_CONFIG_DIR => $config }, '1');
    is($code, 0, 'exit 0');
    like($out, qr/^a-task-plan\s+-  unmeasured$/m, 'a checkpointed phase is unmeasured');
    like($out, qr/^c-design-plan\s+-  open$/m, 'the open phase prints -');
    like($out, qr/^unattributed\s+-$/m, 'unattributed prints -');
    like($out, qr/^total\s+-  \(.*no task activity found\)$/m, 'total prints - and says why');
    unlike($out, qr/\b0\.0\b/, 'no 0.0 anywhere');
};

subtest 'exit 1: shape change, with no hours and no content' => sub {
    my $config = config_root(@GOOD, entry(99_999, extra => { cwd => 7 }));
    my ($code, $out, $err) = run({ CLAUDE_CONFIG_DIR => $config }, '1');
    is($code, 1, 'exit 1');
    like($err, qr/\Acwf-active-hours: shape change: cwd on attachment \(00000001-0000-0000-0000-000000000001\.jsonl line 20\)\n\z/,
         'the shape-change diagnostic');
    is($out, '', 'no hours printed');
};

subtest 'a non-shape error is re-thrown, not a refusal' => sub {
    my $inject = tempdir(CLEANUP => 1);
    open my $fh, '>', "$inject/DieInMeasure.pm" or die $!;
    print $fh "package DieInMeasure;\nrequire CWF::ActiveHours;\nno warnings 'redefine';\n"
            . "*CWF::ActiveHours::measure = sub { die \"boom\\n\" };\n1;\n";
    close $fh or die "close: $!";
    my ($code, $out, $err) = run({ PERL5OPT => ($ENV{PERL5OPT} // '') . " -I$LIB -I$inject -MDieInMeasure" }, '1');
    isnt($code, 0, 'fails');
    isnt($code, 1, 'but not with the refusal status');
    like($err, qr/boom/, 'and the original error surfaces');
};

subtest 'NFR4: no transcript content in any output' => sub {
    my $config = config_root(@GOOD, entry(11_000, branch => "$BR-$MARK"),
                             entry(11_100, extra => { note => $MARK }), "{\"$MARK\": ");
    my ($code, $out, $err) = run({ CLAUDE_CONFIG_DIR => $config }, '1');
    is($code, 0, 'exit 0');
    like($out, qr/1 malformed lines/, 'the bad line is counted');
    unlike("$out$err", qr/\Q$MARK\E/, 'the marker never appears');
};

subtest 'baseline absent, malformed or unreachable: pre-filter off, no refusal' => sub {
    my $wrap = tempdir(CLEANUP => 1);
    my ($real_git) = grep { -x } map { "$_/git" } split /:/, $ENV{PATH};
    open my $fh, '>', "$wrap/git" or die $!;
    print $fh "#!/bin/sh\nprintf '%s\\n' \"\$*\" >> '$wrap/log'\nexec '$real_git' \"\$@\"\n";
    close $fh or die "close: $!";
    chmod 0700, "$wrap/git";

    my %case = (
        absent      => undef,
        malformed   => "- **Baseline Commit**: -$BASELINE\n",
        unreachable => '- **Baseline Commit**: ' . ('de' x 20) . "\n",
    );
    for my $name (sort keys %case) {
        set_baseline($case{$name});
        unlink "$wrap/log";
        my ($code, $out) = run({ PATH => "$wrap:$ENV{PATH}" }, '1');
        is($code, 0, "$name: exit 0");
        like($out, qr/mtime pre-filter off \(baseline $name\)$/m, "$name: stated on the diagnostics line");
        like($out, qr/^a-task-plan\s+1\.0$/m, "$name: still measured");
        open my $log, '<', "$wrap/log" or die "no git log: $!";
        my $calls = do { local $/; <$log> };
        unlike($calls, qr/-\Q$BASELINE\E/, "$name: no git call carries the bad value");
    }
    set_baseline("- **Baseline Commit**: $BASELINE\n");
};

subtest 'read-only: the transcript tree is unchanged' => sub {
    my $snap = sub {
        my @out;
        my @todo = ("$CONFIG/projects");
        while (my $d = shift @todo) {
            opendir(my $dh, $d) or die $!;
            for my $n (sort grep { !/\A\.\.?\z/ } readdir $dh) {
                my @st = lstat "$d/$n";
                push @out, "$d/$n $st[2] $st[7] $st[9]";
                push @todo, "$d/$n" if -d _;
            }
        }
        return \@out;
    };
    my $before = $snap->();
    run({}, '1');
    is_deeply($snap->(), $before, 'names, modes, sizes and mtimes identical');
};

done_testing;
