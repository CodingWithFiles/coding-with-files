#!/usr/bin/env perl
#
# checkpoint-commit-message-file.t - cwf-checkpoint-commit --message-file
# (CWF Task 299): the why-text reaches the commit verbatim, is read before any
# side effect, and the file is removed once the commit lands.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use Cwd qw(abs_path);
use FindBin;
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use CWFTest::Fixtures qw(run_cmd read_file write_file scratch_leaf $FREE_TEXT_PROBE
                         baseline_line waive_seed);
CWFTest::Fixtures::tap_utf8();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-checkpoint-commit";
my $TP     = 'implementation-guide/294-bugfix-demo';
my $ATTR   = 'Test Model test-model';
my $PROBE  = $FREE_TEXT_PROBE;

sub git_ok { my ($d, @a) = @_; (run_cmd({ chdir => $d }, 'git', @a))[0] == 0 or die "git @a failed" }
sub git_out { my ($d, @a) = @_; return (run_cmd({ chdir => $d }, 'git', @a))[1] }

# One task at phase f, with a terminal review state, a task stack naming it, and
# its scratch leaf.
sub fixture {
    my $repo = abs_path(tempdir(CLEANUP => 1)) . '/repo';
    my $task = "$repo/$TP";
    make_path($task);
    git_ok($repo, 'init', '-q', '--initial-branch=main');
    git_ok($repo, 'config', 'user.email', 'test@example.com');
    git_ok($repo, 'config', 'user.name',  'Test');
    write_file("$repo/implementation-guide/cwf-project.json",
               qq({ "versioning": { "major_minor": "v1.0" } }\n));
    my $baseline = baseline_line($repo);
    write_file("$repo/.gitignore", ".cwf/task-stack\n");    # as an install writes it
    write_file("$task/a-task-plan.md",
               "# Plan\n\n## Task Reference\n- **Branch**: bugfix/294-demo\n"
             . "- **Template Version**: 2.2\n$baseline\n## Status\n**Status**: Finished\n");
    write_file("$task/f-implementation-exec.md",
               "# Exec\n\n## Task Reference\n- **Template Version**: 2.2\n"
             . "- **Reviewers launched**: security\n\n"
             . "## Security Review\n\n**State**: no findings\n\n"
             . "## Status\n**Status**: Testing\n");
    git_ok($repo, 'add', '-A');
    git_ok($repo, 'commit', '-q', '-m', 'seed');
    waive_seed($repo, $TP);
    write_file("$repo/.cwf/task-stack", "294-bugfix-demo\n");
    return ($repo, scratch_leaf($repo, 294) . '/why.txt');
}

sub run_helper {
    my ($repo, @args) = @_;
    return run_cmd({ chdir => $repo }, $HELPER, map { CWF::IO::encode_text($_) } @args);
}

sub status_of { my ($repo) = @_; return read_file("$repo/$TP/f-implementation-exec.md") =~ /\*\*Status\*\*: (.*)/ ? $1 : '' }

subtest 'TC-K1 the probe reaches the commit body literally' => sub {
    my ($repo, $why) = fixture();
    write_file($why, $PROBE);
    my ($rc, $out, $err) = run_helper($repo, $TP, 'f', "--message-file=$why", "--co-developed-by=$ATTR");
    is($rc, 0, 'exit 0') or diag $err;
    my $msg = git_out($repo, 'log', '-1', '--format=%B');
    (my $body = $msg) =~ s/\A[^\n]*\n\n//;
    $body =~ s/\n\nCo-developed-by: [^\n]*\n*\z//;
    is($body, substr($PROBE, 0, -1), 'body equals the probe (no line needs wrapping)');
    unlike($out . $err, qr/^(A|B)$/m, 'nothing was executed');
    ok(!-e $why, 'the file was removed');
};

subtest 'TC-K2 a bad file changes nothing' => sub {
    for my $case (['missing', undef, qr/no such file/], ['empty', '', qr/empty/]) {
        my ($label, $content, $re) = @$case;
        my ($repo, $why) = fixture();
        write_file($why, $content) if defined $content;
        my $head = git_out($repo, 'rev-parse', 'HEAD');
        my ($rc, undef, $err) = run_helper($repo, $TP, 'f', "--message-file=$why", "--co-developed-by=$ATTR");
        is($rc, 1, "$label: exit 1");
        like($err, $re, "$label: says why");
        is(status_of($repo), 'Testing', "$label: status unchanged");
        is(git_out($repo, 'diff', '--cached', '--name-only'), '', "$label: nothing staged");
        is(git_out($repo, 'rev-parse', 'HEAD'), $head, "$label: no commit");
    }
};

subtest 'TC-K3 positional and --message-file together is a usage error' => sub {
    my ($repo, $why) = fixture();
    write_file($why, "x\n");
    my ($rc, undef, $err) = run_helper($repo, $TP, 'f', 'why', "--message-file=$why", "--co-developed-by=$ATTR");
    is($rc, 1, 'exit 1');
    like($err, qr/^Usage:/m, 'usage');
    ok(-e $why, 'the file is kept');
};

subtest 'TC-K4 removal does not wait on validate' => sub {
    # The fixture has no CwF install, so cwf-manage validate reports issues.
    my ($repo, $why) = fixture();
    write_file($why, "why\n");
    my ($rc, undef, $err) = run_helper($repo, $TP, 'f', "--message-file=$why", "--co-developed-by=$ATTR");
    is($rc, 0, 'exit 0') or diag $err;
    like($err, qr/validate reported issues/, 'validate reported');
    ok(!-e $why, 'the file was removed anyway');
};

subtest 'TC-K5 usage names both forms' => sub {
    my ($repo) = fixture();
    my (undef, undef, $err) = run_helper($repo, $TP);
    like($err, qr/--message-file=<path>/, 'file form');
    like($err, qr/<why-message>/, 'positional form');
};

subtest 'TC-G1 the documented `git commit -F <path> && rm -f <path>` form' => sub {
    my ($repo, $why) = fixture();
    (my $msgf = $why) =~ s/why\.txt\z/commit-msg.txt/;
    my ($first) = split /\n/, $PROBE;
    my $text = "Task 1: $first\n\n${PROBE}\nCo-developed-by: X y\n";
    write_file($msgf, $text);
    write_file("$repo/new.txt", "x\n");
    git_ok($repo, 'add', 'new.txt');
    my ($rc) = run_cmd({ chdir => $repo }, 'sh', '-c', 'git commit -q -F "$1" && rm -f "$1"', 'sh', $msgf);
    is($rc, 0, 'exit 0');
    is(git_out($repo, 'log', '-1', '--format=%B'), "$text\n", 'message literal');
    ok(!-e $msgf, 'the file was removed');
};

done_testing();
