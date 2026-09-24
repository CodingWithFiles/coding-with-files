#!/usr/bin/env perl
#
# inheritance-task-id.t - Task 282: `context-manager inheritance` and
# `workflow-manager status` accept any task-id, route to the right versioned
# backend, keep the top-level exit, and never echo a refused input; and
# `context-manager hierarchy --format=json` carries parent_num.
#
#   TC-1..TC-3  inheritance forms, v2.1 and v2.0, top-level exit 3
#   TC-4, TC-5  failures distinct from top-level, input never echoed
#   TC-6        status accepts task-ids and still sweeps with none
#   TC-11       hierarchy parent_num
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use Cwd qw(abs_path);
use POSIX ();
use JSON::PP ();
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo);

my $H = abs_path("$FindBin::Bin/../.cwf/scripts/command-helpers");

my $repo = create_git_repo(tempdir(CLEANUP => 1));
plan skip_all => 'git unavailable' unless $repo;
my $IG = "$repo/implementation-guide";

sub stub {
    my ($path) = @_;
    open my $fh, '>:encoding(UTF-8)', $path or die "$path: $!";
    print $fh "# stub\n\n## Status\n\n**Status**: Backlog\n";
    close $fh;
}
my %tree = (
    '1-chore-parent'                     => [qw(a-task-plan.md f-implementation-exec.md)],
    '1-chore-parent/1.1-bugfix-child'    => [qw(a-task-plan.md f-implementation-exec.md)],
    '2-feature-old'                      => [qw(a-plan.md d-implementation.md)],
    '2-feature-old/2.1-bugfix-oldchild'  => [qw(a-plan.md d-implementation.md)],
    '3-feature-top'                      => [qw(a-task-plan.md f-implementation-exec.md)],
    '4-feature-alpha'                    => [qw(a-task-plan.md f-implementation-exec.md)],
    '4-bugfix-beta'                      => [qw(a-task-plan.md f-implementation-exec.md)],
    '5-chore-legacy'                     => [qw(plan.md)],
    '6-feature-dup'                      => [qw(a-task-plan.md f-implementation-exec.md)],
    '7-bugfix-dup'                       => [qw(a-task-plan.md f-implementation-exec.md)],
);
for my $d (sort keys %tree) {
    make_path("$IG/$d");
    stub("$IG/$d/$_") for @{ $tree{$d} };
}

sub slurp { my ($p) = @_; open my $fh, '<', $p or return ''; local $/; scalar <$fh> }

# Run a live helper with cwd = the fixture repo. Returns (stdout, stderr, rc).
sub run {
    my (@cmd) = @_;
    # The objects stay alive until return, so the child reopens files that still
    # exist and are ours rather than a freed name in a shared tmp.
    my $out = File::Temp->new(UNLINK => 1);
    my $err = File::Temp->new(UNLINK => 1);
    my $pid = fork // die "fork: $!";
    if (!$pid) {
        chdir $repo or POSIX::_exit(127);
        open STDOUT, '>', $out->filename or POSIX::_exit(127);
        open STDERR, '>', $err->filename or POSIX::_exit(127);
        exec(@cmd) or POSIX::_exit(127);
    }
    waitpid($pid, 0);
    my $rc = $? >> 8;
    return (slurp($out->filename), slurp($err->filename), $rc);
}
sub inh { run("$H/context-manager", 'inheritance', @_) }
sub st  { run("$H/workflow-manager", 'status', @_) }

subtest 'TC-1: inheritance accepts the task-ids of a v2.1 subtask' => sub {
    my @forms = ('1.1', "$IG/1-chore-parent/1.1-bugfix-child", '1-chore-parent/1.1-bugfix-child',
                 '--task-num=1.1', '--task-path=1-chore-parent/1.1-bugfix-child');
    plan tests => 2 * @forms + 1;
    my @outs;
    for my $f (@forms) {
        my ($o, $e, $rc) = inh($f);
        is($rc, 0, "exit 0: $f") or diag $e;
        like($o, qr/1-chore-parent/, "names the parent: $f");
        push @outs, $o;
    }
    is(scalar(grep { $_ eq $outs[0] } @outs), scalar @outs, 'every form gives the identical map');
};

subtest 'TC-2: a v2.0 subtask is routed to the v2.0 backend' => sub {
    plan tests => 4;
    my ($o1, $e1, $r1) = inh('2.1');
    my ($o2, $e2, $r2) = inh("$IG/2-feature-old/2.1-bugfix-oldchild");
    is($r1, 0, 'exit 0 by task-num') or diag $e1;
    is($r2, 0, 'exit 0 by absolute path') or diag $e2;
    is($o2, $o1, 'identical output');
    like($o1, qr/a-plan\.md/, 'v2.0 file names in the parent map');
};

subtest 'TC-3: a top-level task keeps exit 3, in text and JSON' => sub {
    my @forms = ('3', '3-feature-top', "$IG/3-feature-top");
    plan tests => 3 * 2 * @forms;
    for my $f (@forms) {
        for my $json (0, 1) {
            my ($o, $e, $rc) = inh($f, $json ? '--format=json' : ());
            my $l = "$f" . ($json ? ' (json)' : '');
            is($rc, 3, "exit 3: $l");
            like($e, qr/no parent tasks/i, "top-level reason: $l");
            is($o, '', "no map: $l");
        }
    }
};

my @BAD = (
    # [argv, exit]
    [ [],                                                   1 ],
    [ [''],                                                 1 ],
    [ ['99'],                                               2 ],
    [ ['4-feature-alpha/x'],                                2 ],   # leaf matches nothing
    [ ['dup'],                                              2 ],   # ambiguous slug
    [ ['../x'],                                             1 ],
    [ ['1;touch PWNED'],                                    1 ],
    [ ['9-chore-wrong/1.1-bugfix-child'],                   2 ],
    [ ['9-chore-wrong//1.1-bugfix-child'],                  2 ],
    [ ['1-chore-parent/1-chore-parent/1.1-bugfix-child'],   2 ],
);

subtest 'TC-4: failures are distinct from top-level and never echoed' => sub {
    plan tests => 4 * 2 * @BAD + 1;
    for my $c (@BAD) {
        my ($argv, $want) = @$c;
        for my $json (0, 1) {
            my ($o, $e, $rc) = inh(@$argv, $json ? '--format=json' : ());
            my $l = (@$argv ? "'$argv->[0]'" : '(none)') . ($json ? ' json' : '');
            is($rc, $want, "exit $want: $l");
            is($o, '', "no map: $l");
            like($e, qr/\AError:/, "stderr starts Error:: $l");
            if (@$argv && length $argv->[0] > 2) {
                unlike($e, qr/\Q$argv->[0]\E/, "input not echoed: $l");
            } else { pass("nothing long enough to echo: $l") }
        }
    }
    ok(!-e "$repo/PWNED", 'no PWNED file');
};

# A bare task-num resolves by number (resolve_num_first), as it did at baseline:
# a whole-tree enumeration to detect a shared number would cost every phase ~0.6 s
# on a real tree. So a number two top-level directories share is the first
# directory's, a top-level task: exit 3. Refusing the collision itself is the
# BACKLOG collision detector's job, at creation.
subtest 'TC-4b: a shared bare task-num keeps its baseline resolution' => sub {
    plan tests => 5;
    my (undef, undef, $rc) = inh('4');
    is($rc, 3, "'4' resolves by number to a top-level task, as at baseline");
    # Same rule however many sources are given, and an empty flag is not a source.
    is((inh('--task-num=4', '4'))[2], 3, "'--task-num=4 4' resolves the same way");
    is((inh('--task-num=', '4'))[2],  3, "an empty --task-num= beside '4' is ignored");
    is((inh('--task-num=1.1', '3'))[2], 1, 'sources that disagree are refused (conflicting)');
    my ($o) = inh('--task-path=1-chore-parent/1.1-bugfix-child', '1.1');
    like($o, qr/1-chore-parent/, 'agreeing path and num sources resolve');
};

subtest 'TC-5: the backends refuse unresolved input directly, without echoing it' => sub {
    my @b = qw(context-inheritance-v2.1 context-inheritance-v2.0);
    plan tests => 2 * 2 * @b;
    for my $b (@b) {
        for my $in ('9-x-y', '1;touch PWNED') {
            my ($o, $e, $rc) = run("$H/$b", $in);
            isnt($rc, 0, "$b refuses '$in'");
            unlike($e, qr/\Q$in\E/, "$b does not echo '$in'");
        }
    }
};

subtest 'a mistyped --format is refused, not answered in markdown' => sub {
    plan tests => 4;
    for my $cmd (['inheritance'], ['hierarchy']) {
        my ($o, $e, $rc) = run("$H/context-manager", @$cmd, '--format=jsno', '1.1');
        is($rc, 1, "$cmd->[0]: exit 1");
        is($o, '', "$cmd->[0]: no output");
    }
};

subtest 'TC-6: status accepts task-ids and still sweeps with none' => sub {
    plan tests => 12;
    my ($o, $e, $rc) = st();
    is($rc, 0, 'no argument: exit 0') or diag $e;
    like($o, qr/^[-*] 3 \(feature\)/m, 'sweep lists a top-level task');
    like($o, qr/^[-*] 5 \(chore\)/m,   'sweep lists another');
    my ($a1, $e1, $r1) = st('1.1');
    my ($a2, $e2, $r2) = st("$IG/1-chore-parent/1.1-bugfix-child");
    is($r1, 0, '1.1: exit 0') or diag $e1;
    is($a2, $a1, 'task-num and absolute path give identical output');
    my ($w, $we, $wr) = st('--workflow', "$IG/2-feature-old/2.1-bugfix-oldchild");
    is($wr, 0, 'option first, then a path: exit 0') or diag $we;
    like($w, qr/a-plan\.md/, 'v2.0 phase files shown');
    my ($n, $ne, $nr) = st('98-feature-nope');
    is($nr, 2, 'unknown task-id: exit 2');
    unlike($ne, qr/98-feature-nope/, 'not echoed');
    # A bare task-num shared by two directories still lists both, as before.
    my ($d, $de, $dr) = st('4');
    is($dr, 0, 'duplicate task-num: exit 0') or diag $de;
    ok($d =~ /4 \(feature\)/ && $d =~ /4 \(bugfix\)/, 'both same-num tasks listed');
    my ($s, $se, $sr) = st('dup');
    is($sr, 2, 'an ambiguous slug is still refused');
};

subtest 'TC-11: hierarchy JSON carries parent_num, not parent_path' => sub {
    plan tests => 10;
    my ($j) = run("$H/context-manager", 'hierarchy', '1.1', '--format=json');
    my $jd = eval { JSON::PP->new->decode($j) } || {};
    is($jd->{parent_num}, '1', 'subtask parent_num');
    is($jd->{branch}, 'bugfix/1.1-child', 'branch from format_branch');
    unlike($j, qr/parent_path/, 'no parent_path key');
    my ($t) = run("$H/context-manager", 'hierarchy', '3', '--format=json');
    my $td = eval { JSON::PP->new->decode($t) } || {};
    is($td->{parent_num}, '', 'top-level parent_num is empty');
    unlike($t, qr/parent_path/, 'no parent_path key (top-level)');
    my ($m) = run("$H/context-manager", 'hierarchy', '1.1');
    like($m, qr/^Parent: 1$/m, 'markdown Parent: line');

    # A directory name the copier would not make cannot forge a key or a branch.
    my $forged = '8-feature-x","branch":"main';
    make_path("$IG/$forged");
    stub("$IG/$forged/a-task-plan.md");
    my ($f, $fe, $frc) = run("$H/context-manager", 'hierarchy', '8', '--format=json');
    is($frc, 0, 'forged name: resolves') or diag $fe;
    my $doc = eval { JSON::PP->new->decode($f) };
    ok($doc, 'forged name: output is one valid JSON document');
    is($doc && $doc->{branch}, '', 'forged name: branch is empty, not main');
    is($doc && $doc->{task_slug}, 'x","branch":"main', 'forged name: slug is carried as data');
};

done_testing();
