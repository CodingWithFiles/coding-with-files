#!/usr/bin/env perl
#
# status-missing-phase.t - status-aggregator-v2.1 accounts for every phase of a
# task's phase set (Task 285), run as a process: both formats, stdout and
# stderr.
#
# A phase the set expects but the directory lacks is listed `Missing` and
# counted as 0%, and its path is never read. The warning names the task number
# and phase-set names only.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use JSON::PP ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(run_cmd create_git_repo write_file add_phase_set_record tap_utf8);
tap_utf8();
require CWF::WorkflowFiles::V21;

my $AGG = "$FindBin::Bin/../.cwf/scripts/command-helpers/status-aggregator-v2.1";

sub set_of { @{ CWF::WorkflowFiles::V21::get_workflow_files($_[0]) } }

# A repository with an implementation-guide; returns ($repo, $base).
sub new_repo {
    my $root = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($root) or plan skip_all => 'git unavailable';
    my $base = "$repo/implementation-guide";
    make_path($base);
    return ($repo, $base);
}

# Every phase of $type present and Finished, under $base.
sub mk_task {
    my ($base, $num, $type, $slug) = @_;
    my $dir = "$base/$num-$type-$slug";
    make_path($dir);
    for my $f (set_of($type)) {
        write_file("$dir/$f", "# $f\n\n## Task Reference\n- **Tracker ID**: internal-$num\n\n"
                            . "## Status\n**Status**: Finished\n");
    }
    return $dir;
}

sub agg {
    my ($repo, @args) = @_;
    local $ENV{GIT_CEILING_DIRECTORIES} = File::Basename::dirname($repo);
    return run_cmd({ chdir => $repo }, $AGG, @args);
}

sub json_entries {
    my ($out) = @_;
    my $doc = JSON::PP->new->decode($out);
    return $doc->{tasks}[0]{workflow_files};
}

require File::Basename;

subtest 'TC-4: the per-phase view lists the missing phase' => sub {
    my ($repo, $base) = new_repo();
    my $dir = mk_task($base, 1, 'bugfix', 'thing');
    unlink "$dir/j-retrospective.md" or die $!;

    my ($x, $out) = agg($repo, '1', '--workflow');
    is($x, 0, 'text: exit 0');
    like($out, qr/^\s+- j-retrospective\.md\s+Missing\t\(0%, absent\)$/m, 'text: listed Missing (0%, absent)');
    my @names = $out =~ /^\s+[-+*] ([a-j]-[a-z-]+\.md)/mg;
    is_deeply(\@names, [ set_of('bugfix') ], 'text: in phase-set order, j- last');

    ($x, $out) = agg($repo, '1', '--workflow', '--format=json');
    is($x, 0, 'json: exit 0');
    my $wf = json_entries($out);
    is_deeply($wf->[-1], { name => 'j-retrospective.md', status => 'Missing', percent => 0,
                           missing => 'absent', code_review => undef }, 'json: the missing entry');
    ok(!(grep { defined $_->{missing} } @{$wf}[0 .. $#$wf - 1]), 'json: present entries carry missing null');
    is_deeply([ map { $_->{name} } @$wf ], [ set_of('bugfix') ], 'json: in phase-set order');

    # TC-13: plan-review 0d reads this as unwritten and well-named.
    my $miss = $wf->[-1];
    ok(!(grep { $miss->{status} eq $_ } ('Finished', 'In Progress', 'Testing', 'Blocked')),
       'TC-13: Missing is outside the written allowlist');
    like($miss->{name}, qr/\A[a-j]-[a-z-]+\.md\z/, 'TC-13: the name passes the shape check');
};

subtest 'TC-5: a missing entry is never read' => sub {
    my ($repo, $base) = new_repo();
    my $dir = mk_task($base, 1, 'bugfix', 'thing');
    write_file("$repo/target.md", "MARKER-QX7\n## Status\n**Status**: Finished\n");
    unlink "$dir/j-retrospective.md" or die $!;
    symlink("$repo/target.md", "$dir/j-retrospective.md") or die $!;

    my ($x, $out, $err) = agg($repo, '1', '--workflow');
    like($out, qr/j-retrospective\.md\s+Missing\t\(0%, not-a-regular-file\)/, 'a: text lists not-a-regular-file');
    unlike($out . $err, qr/MARKER-QX7/, 'b: text: the target never appears');

    ($x, $out, $err) = agg($repo, '1', '--workflow', '--format=json');
    is(json_entries($out)->[-1]{missing}, 'not-a-regular-file', 'a: json lists not-a-regular-file');
    unlike($out . $err, qr/MARKER-QX7/, 'b: json: the target never appears');
};

subtest 'TC-6: one warning per affected task' => sub {
    my ($repo, $base) = new_repo();
    my $a = mk_task($base, 1, 'bugfix', 'a');
    my $b = mk_task($base, 2, 'feature', 'b');
    mk_task($base, 3, 'bugfix', 'c');
    unlink "$a/j-retrospective.md", "$b/b-requirements-plan.md", "$b/j-retrospective.md";

    my ($x, undef, $err) = agg($repo, '--depth=-1', '--workflow');
    is($x, 0, 'sweep: exit 0');
    my @t1 = $err =~ /^(Warning: task 1: .*)$/mg;
    is_deeply(\@t1, ['Warning: task 1: phase file(s) counted as 0%: j-retrospective.md (absent)'],
              'sweep: exactly one line for task 1');
    my @t2 = $err =~ /^(Warning: task 2: .*)$/mg;
    is_deeply(\@t2, ['Warning: task 2: phase file(s) counted as 0%: '
                   . 'b-requirements-plan.md (absent), j-retrospective.md (absent)'],
              'sweep: one line for task 2, in phase order');
    unlike($err, qr/^Warning: task 3:/m, 'sweep: none for the complete task');
    unlike($err, qr/^Warning: Unknown status/m, 'no line starts Warning: Unknown status');

    (undef, undef, $err) = agg($repo, '1');
    my @one = $err =~ /^(Warning: task \d+: .*)$/mg;
    is(scalar @one, 1, 'single task: exactly the task-1 line');
};

subtest 'TC-7: no warning when no zeros were counted' => sub {
    my ($repo, $base) = new_repo();
    make_path("$base/1-bugfix-fresh");
    my (undef, undef, $err) = agg($repo, '1');
    unlike($err, qr/Warning: task/, 'a: a fresh task prints no zeroed line');

    my ($r2, $b2) = new_repo();
    my $d = mk_task($b2, 1, 'bugfix', 'thing');
    write_file("$d/$_", "# x\n\n## Status\n") for set_of('bugfix');
    unlink "$d/j-retrospective.md";
    (undef, undef, $err) = agg($r2, '1');
    unlike($err, qr/Warning: task/, 'b: no zeroed line when there is no score');
    like($err, qr/no parseable status/, 'b: only the existing unparseable line');
};

subtest 'TC-10: the unparseable phase is named in the warning' => sub {
    my ($repo, $base) = new_repo();
    my $d = mk_task($base, 1, 'bugfix', 'thing');
    write_file("$d/c-design-plan.md", "# x\n\n## Status\n");
    my ($x, $out, $err) = agg($repo, '1');
    is($x, 0, 'exit 0');
    like($out, qr/25%/, 'score 25');
    like($err, qr/^Warning: task 1: phase file\(s\) counted as 0%: c-design-plan\.md \(no parseable status\)$/m,
         'named with its reason');
};

subtest 'TC-15: a hostile slug reaches neither JSON nor the warning' => sub {
    my ($repo, $base) = new_repo();
    my $d = mk_task($base, 1, 'bugfix', "q\"b\\s");
    unlink "$d/j-retrospective.md";
    my ($x, $out, $err) = agg($repo, '1', '--format=json');
    is($x, 0, 'exit 0');
    ok(eval { JSON::PP->new->decode($out); 1 }, 'JSON decodes');
    my @w = $err =~ /^(Warning: task 1:.*)$/mg;
    is(scalar @w, 1, 'one task line');
    unlike($w[0] // '', qr/q"b|\\s/, 'it carries no part of the slug');
};

subtest 'NFR5 / TC-13: a malformed record keeps exit 0 and well-formed JSON' => sub {
    my ($repo, $base) = new_repo();
    my $d = mk_task($base, 1, 'bugfix', 'thing');
    my $p = "$d/a-task-plan.md";
    write_file($p, "# x\n\n## Task Reference\n- **Template Version**: 2.1\n"
                 . "- **Phase Set**: MARKER\n\n## Status\n**Status**: Finished\n");
    my ($x, $out, $err) = agg($repo, '1', '--workflow', '--format=json');
    is($x, 0, 'exit 0');
    ok(eval { JSON::PP->new->decode($out); 1 }, 'JSON decodes');
    unlike($err, qr/^Warning: Unknown status/m, 'no Warning: Unknown status');
};

done_testing();
