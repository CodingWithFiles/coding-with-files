#!/usr/bin/env perl
#
# t/broken-tree-entry-points.t - Task 289.2, Step 5 (TC numbers: 289.2's
# e-testing-plan.md): on a broken task tree every entry point stops with exit 65,
# the banner on STDERR and nothing on STDOUT; validate still prints its integrity
# report first; an unreadable subtree is reported as unreadable, not as broken;
# and the documented manual fix (AC13) clears it.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo create_task_chain isolate_git write_file
                         read_file run_cmd mode_guard permissions_enforced
                         repo_with validate_repo);
CWFTest::Fixtures::tap_utf8();

local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

my $ROOT = "$FindBin::Bin/..";
my $H    = "$ROOT/.cwf/scripts/command-helpers";
my $BANNER = qr/\A\[CWF\] BROKEN TASK TREE\n=+\n/;

sub git { my ($repo, @a) = @_; my ($x, $o, $e) = run_cmd({ chdir => $repo }, 'git', @a); die "git @a: $e" if $x; return $o }

# validate, with STDERR merged into STDOUT in the order the two were written.
sub validate_merged {
    my ($repo) = @_;
    return run_cmd({ chdir => $repo }, 'sh', '-c', 'exec "$0" validate 2>&1',
                   "$repo/.cwf/scripts/cwf-manage");
}

my $dup = repo_with('5.1-bugfix-a', '5.1-feature-b', '5.2-chore-c') or plan skip_all => 'git unavailable';

subtest 'TC-5.1: every entry point exits 65 with the banner and no output' => sub {
    my @cmds = (
        [ 'context-manager hierarchy', "$H/context-manager", 'hierarchy', '5.1' ],
        [ 'workflow-manager gate',     "$H/workflow-manager", 'gate', '--task-num=5', '--phase=f' ],
        [ 'task-workflow delete',      "$H/task-workflow", 'delete', '5.2' ],
        [ 'task-workflow next-num',    "$H/task-workflow", 'next-num', '--parent=5' ],
        [ 'task-context-inference',    "$H/task-context-inference" ],
    );
    for my $c (@cmds) {
        my ($what, @argv) = @$c;
        my ($rc, $out, $err) = run_cmd({ chdir => $dup }, @argv);
        is($rc, 65, "$what: exit 65") or diag $err;
        like($err, $BANNER, "$what: the banner");
        like($err, qr/duplicate: [^\n]*5\.1-feature-b/, "$what: names the breach");
        is($out, '', "$what: nothing on STDOUT");
    }
    ok(-d "$dup/implementation-guide/5-feature-p/5.2-chore-c", 'delete removed nothing');
};

subtest 'TC-5.2: validate prints its integrity report, then the banner, and exits 65' => sub {
    my $repo = validate_repo('5.1-bugfix-a', '5.1-feature-b') or plan skip_all => 'git unavailable';
    my ($rc, $out) = validate_merged($repo);
    is($rc, 65, 'exit 65') or diag $out;
    like($out, qr/\[CWF\] BROKEN TASK TREE/, 'the banner');
    unlike($out, qr/\[(?:WORKFLOW|CONSISTENCY)\]/, 'no task-tree validator output');

    my $tampered = "$repo/.cwf/scripts/command-helpers/context-manager";
    chmod 0700, $tampered or die "chmod: $!";
    write_file($tampered, read_file($tampered) . "# tampered\n", 0500);
    ($rc, $out) = validate_merged($repo);
    is($rc, 65, 'tampered: exit 65');
    like($out, qr/\[SECURITY\][^\n]*context-manager.*\[CWF\] BROKEN TASK TREE/s,
         'tampered: the integrity violation comes first, then the banner');
};

subtest 'TC-5.3: a breach named with the unreadable prefix is still a broken tree' => sub {
    my $repo = validate_repo('5.1-bugfix-a') or plan skip_all => 'git unavailable';
    my $name = '5.1-feature-[CWF] TaskPath: unreadable directory: x';   # the prefix's text
    make_path("$repo/implementation-guide/5-feature-p/$name") or die "mkdir: $!";
    my ($rc, $out) = validate_merged($repo);
    is($rc, 65, 'exit 65, not 1 (downgraded) or 255 (uncaught)') or diag $out;
    like($out, qr/\[CWF\] BROKEN TASK TREE/, 'the banner');
};

subtest 'TC-5.5: a breach below an unreadable directory is reported as unreadable' => sub {
    my $repo = repo_with('5.1-bugfix-a') or plan skip_all => 'git unavailable';
    my $locked = "$repo/implementation-guide/5-feature-p/5.1-bugfix-a";
    make_path("$locked/9.9-feature-x");
    plan skip_all => 'chmod 0000 is not enforced here' unless permissions_enforced($locked);
    my $g = mode_guard($locked);
    chmod 0000, $locked or die "chmod: $!";
    my ($rc, $out, $err) = run_cmd({ chdir => $repo }, "$H/context-manager", 'hierarchy', '5');
    isnt($rc, 65, 'not a broken tree: the breach is not visible');
    like($err, qr/could not be read|unreadable/, 'the unreadable subtree is reported');
    unlike($err, qr/BROKEN TASK TREE/, 'no banner');
};

subtest 'TC-5.7 (AC13): a zero-padded number exits 65; the documented fix clears it' => sub {
    my $repo = validate_repo() or plan skip_all => 'git unavailable';
    my $ig = "$repo/implementation-guide";
    my ($bad) = create_task_chain($ig, '01-feature-x');
    git($repo, 'add', '-A');
    git($repo, 'commit', '-q', '-m', 'fixture');
    my ($rc, undef, $err) = run_cmd({ chdir => $repo }, "$H/context-manager", 'hierarchy', '1');
    is($rc, 65, 'zero-top: exit 65');
    like($err, qr/bad-name: [^\n]*01-feature-x/, 'naming the entry');

    git($repo, 'mv', 'implementation-guide/01-feature-x', 'implementation-guide/1-feature-x');
    for my $f (glob("$ig/1-feature-x/*.md")) {
        write_file($f, read_file($f) =~ s/^\*\*Task\*\*: 01 /**Task**: 1 /mr);
    }
    ($rc, undef, $err) = run_cmd({ chdir => $repo }, "$H/context-manager", 'hierarchy', '1');
    is($rc, 0, 'after the fix: hierarchy resolves') or diag $err;
    my ($vrc, $out) = validate_merged($repo);
    isnt($vrc, 65, 'after the fix: validate is not a broken tree') or diag $out;
    unlike($out, qr/BROKEN TASK TREE/, 'no banner');
};

done_testing();
