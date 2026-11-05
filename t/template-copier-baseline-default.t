#!/usr/bin/env perl
#
# template-copier-baseline-default.t - Integration tests for the
# --baseline-commit default behaviour of template-copier-v2.1.
#
# Runs the helper as a subprocess from within the live repo (so that
# templates and config are findable), writing into a tempdir destination
# that is cleaned up after each subtest.
#
# Covers:
#   - Flag omitted -> rendered a-task-plan.md contains a 40-char hex SHA
#     matching git rev-parse HEAD of the live repo.
#   - Flag passed explicitly -> rendered a-task-plan.md contains that
#     exact value verbatim (rare expert path preserved).
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Spec;
use FindBin;
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();
use File::Path ();
use Cwd qw(cwd);
use POSIX ();

CWFTest::Fixtures::tap_utf8();

my $HELPER = File::Spec->catfile(
    $FindBin::Bin, '..', '.cwf', 'scripts', 'command-helpers', 'template-copier-v2.1'
);

# Run helper with cwd inside $repo (where it can find templates/config).
# Return (stdout, stderr, exit_code).
sub run_helper {
    my ($repo, @args) = @_;
    my ($rc, $stdout, $stderr) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, $HELPER, @args);
    return ($stdout, $stderr, $rc);
}

# A throwaway repo, not this checkout: creation now checks the task stack of the
# repo it runs in (Task 283.2), and this checkout's is whatever work is in hand.
my $live_repo = do {
    require CWFTest::Fixtures;
    my $r = CWFTest::Fixtures::create_git_repo(tempdir(CLEANUP => 1));
    plan skip_all => 'git unavailable' unless $r;
    system('cp', '-a', "$FindBin::Bin/../.cwf", "$r/.cwf") == 0 or die "cp .cwf: $?";
    unlink "$r/.cwf/task-stack", "$r/.cwf/task-stack.lock";
    File::Path::make_path("$r/implementation-guide");
    system('cp', "$FindBin::Bin/../implementation-guide/cwf-project.json",
           "$r/implementation-guide/cwf-project.json") == 0 or die "cp config: $?";
    $r;
};

my (undef, $head_sha) = CWFTest::Fixtures::run_cmd({ chdir => $live_repo }, 'git', 'rev-parse', 'HEAD');
chomp $head_sha;
plan skip_all => 'cannot resolve HEAD' unless $head_sha =~ /^[0-9a-f]{40}$/;

plan tests => 2;

subtest 'TC-4: flag omitted -> baseline resolved to live HEAD' => sub {
    plan tests => 3;

    my $tmp = tempdir(CLEANUP => 1);
    my $dest = "$tmp/999-chore-resolver-default-test";

    my ($out, $err, $rc) = run_helper(
        $live_repo,
        "--task-type=chore",
        "--task-num=999",
        "--description=resolver default test",
        "--destination=$dest",
    );

    is($rc, 0, 'helper exits 0');
    my $plan_file = "$dest/a-task-plan.md";
    ok(-f $plan_file, 'a-task-plan.md was rendered');

    my $content = CWFTest::Fixtures::must_read_text($plan_file);
    like(
        $content,
        qr/\Q**Baseline Commit**:\E\s+\Q$head_sha\E\b/,
        "baseline line contains current HEAD ($head_sha)",
    );
};

subtest 'TC-5: flag passed explicitly -> verbatim pass-through' => sub {
    plan tests => 3;

    my $synthetic = 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef';
    my $tmp = tempdir(CLEANUP => 1);
    my $dest = "$tmp/998-chore-resolver-explicit-test";

    my ($out, $err, $rc) = run_helper(
        $live_repo,
        "--task-type=chore",
        "--task-num=998",
        "--description=resolver explicit test",
        "--destination=$dest",
        "--baseline-commit=$synthetic",
    );

    is($rc, 0, 'helper exits 0');
    my $plan_file = "$dest/a-task-plan.md";
    ok(-f $plan_file, 'a-task-plan.md was rendered');

    my $content = CWFTest::Fixtures::must_read_text($plan_file);
    like(
        $content,
        qr/\Q**Baseline Commit**:\E\s+\Q$synthetic\E\b/,
        'baseline line contains explicit value verbatim',
    );
};
