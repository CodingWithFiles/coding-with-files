#!/usr/bin/env perl
# The answers one validate run shares (Task 334): what may be kept, and that
# nothing outlives the run. Round-limit checks on throwaway repos.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib", "$FindBin::Bin/lib";
use Test::More;
use File::Temp qw(tempdir);
use Cwd ();
use CWFTest::Fixtures qw(write_file run_cmd isolate_git git_calls);
use CWF::Common ();
use CWF::Seal ();
use CWF::TaskState ();
use CWF::Validate::Workflow ();
CWFTest::Fixtures::tap_utf8();

my $home = tempdir(CLEANUP => 1);
local %ENV = %ENV;
isolate_git($home);
$CWF::Seal::HOME = $home;
my $orig = Cwd::getcwd();
sub git { my ($rc, $out) = run_cmd({}, 'git', @_); die "git @_: $rc" if $rc; chomp $out; $out }
git('config', '--global', 'user.email', 't@example.com');
git('config', '--global', 'user.name', 'T');
git('config', '--global', 'commit.gpgSign', 'false');
my $bin = tempdir(CLEANUP => 1);
write_file("$bin/cwf-privacy-check", "#!/bin/sh\nexit 0\n", 0755);

# A repository (and the cwd) with tasks 1 .. $n, each with a finished b- whose one
# round is at its limit of 1 with an unflagged finding.
sub repo {
    my ($n) = @_;
    my $repo = Cwd::abs_path(tempdir(CLEANUP => 1));
    chdir $repo or die "chdir: $!";
    git('init', '-q', '-b', 'main');
    write_file("$repo/lib/x.pm", "1\n");
    git('add', '-A');
    git('commit', '-qm', 'base');
    CWFTest::Fixtures::baseline_line($repo);
    my @tasks = map { { full_path => "$repo/implementation-guide/$_-feature-x", num => $_ } } 1 .. $n;
    for my $t (@tasks) {
        write_file("$t->{full_path}/a-task-plan.md", "# P\n**Task**: $t->{num} (feature)\n\n## Task Reference\n"
                   . "- **Template Version**: 2.2\n\n## Status\n**Status**: In Progress\n");
        write_file("$t->{full_path}/b-requirements-plan.md", "# B\n\n## Status\n**Status**: Finished\n");
    }
    git('add', '-A');
    git('commit', '-qm', 'tasks');
    for my $t (@tasks) {
        my @lenses = map { lc } @{ CWF::TaskState::expected_lenses('b', $t->{num}) };
        my $dir = "implementation-guide/$t->{num}-feature-x/plan-reviews/requirements/0123456789ab-1797000001";
        my ($octets, $why) = CWF::TaskState::compose_round(family => 'plan', task => $t->{num}, letter => 'b',
            version => '2.2', limit => 1, lenses => [map { [$_, $_ eq $lenses[0] ? 'findings' : 'no findings'] } @lenses]);
        die "compose_round: $why" unless defined $octets;
        write_file("$repo/$dir/round", $octets);
        write_file("$repo/$dir/$lenses[0].md", "# report\n");
        my ($sha, $swhy) = CWF::Seal::seal_review($t, 'b', $dir, git('rev-parse', 'HEAD'), $bin);
        die "seal_review: $swhy" unless $sha;
    }
    return ($repo, @tasks);
}

# The files validate reports at their round limit.
sub at_limit {
    my ($repo) = @_;
    return join ' ', map { $_->{file} } grep { $_->{field} eq 'review round limit' }
           CWF::Validate::Workflow::validate($repo);
}

my ($repo, $task) = repo(1);
my $B = '1-feature-x/b-requirements-plan.md';
my $before = git('rev-parse', 'HEAD');

subtest 'a run sees what changed since the last one' => sub {
    is(at_limit($repo), $B, 'an unflagged finding at the limit is reported');
    CWF::Seal::seal_waiver($task, 'b', $before);
    my $waived = git('rev-parse', 'HEAD');
    is(at_limit($repo), '', 'a waiver committed since is seen');
    git('update-ref', 'HEAD', $before);
    is(at_limit($repo), $B, 'and so is HEAD moved back');
    git('update-ref', 'refs/heads/other', $waived);
    is(at_limit($repo), $B, 'a ref that is not HEAD changes nothing');
    git('symbolic-ref', 'HEAD', 'refs/heads/other');
    is(at_limit($repo), '', 'until HEAD names it');

    git('config', '--global', 'cwf.reviewSigning', 'required');
    git('config', '--global', 'user.signingKey', 'k');
    is(at_limit($repo), $B, 'signing required since: the unsigned waiver no longer counts');
    git('config', '--global', '--unset', $_) for qw(cwf.reviewSigning user.signingKey);
    is(at_limit($repo), '', 'and counts again without it');

    my $fake = git('commit-tree', '-p', $before, '-m', 'fake', "$waived^{tree}");
    git('replace', $waived, $fake);
    is(git('log', '-1', '--format=%s'), 'fake', 'fixture: a plain read sees the replacement');
    is(at_limit($repo), '', 'the replaced commit is still the one judged');
    git('replace', '-d', $waived);

    git('symbolic-ref', 'HEAD', 'refs/heads/main');
};

subtest 'a run sees a header edited since the last one' => sub {
    my ($r, $t) = repo(1);
    my $plan = "$t->{full_path}/a-task-plan.md";
    my $text = CWFTest::Fixtures::must_read_text($plan);
    write_file($plan, $text =~ s/2\.2/2.1/r);
    is(at_limit($r), '', 'a version with no round limit');
    write_file($plan, $text);
    is(at_limit($r), $B, 'then one with it');
    chdir $repo or die "chdir: $!";
};

subtest 'what a kept context may answer' => sub {
    my %reads;
    my $c = CWF::Seal::task_context($task, start => 0, reads => \%reads);
    is(CWF::Seal::task_context($task, start => 0, reads => \%reads), $c, 'the same question');
    isnt(CWF::Seal::task_context($task, start => 0), $c, 'not a caller that shares nothing');
    my $full = CWF::Seal::task_context($task, reads => \%reads);
    ok(defined $full->{baseline}, 'a context with its start is built afresh');
    ok(!defined CWF::Seal::task_context($task, start => 0, reads => \%reads)->{baseline}, 'and is not kept');
    my ($r2, $t2) = repo(1);
    is(CWF::Seal::task_context($t2, start => 0, reads => \%reads)->{root}, $r2,
       'a task of the same number in another repository has its own');
    my @warned;
    local $SIG{__WARN__} = sub { push @warned, @_ };
    # As TaskState asks for a directory whose name holds no task number.
    CWF::Seal::task_context({ full_path => $t2->{full_path}, num => undef }, start => 0);
    is_deeply(\@warned, [], 'a task with no number asks without a warning');
};

subtest 'questions about the repository do not grow with its tasks' => sub {
    my %about = (common => qr/--git-common-dir/, history => qr/log --topo-order/, probe => qr/--is-shallow-repository/,
                 level => qr/--system .*cwf\.reviewSigning/);
    my %count;
    for my $n (2, 4) {
        my ($r) = repo($n);
        my @calls = git_calls(sub {
            is(scalar(split ' ', at_limit($r)), $n, "fixture: $n tasks at the limit");
        });
        for my $q (keys %about) { $count{$q}{$n} = grep { $_ =~ $about{$q} } @calls }
    }
    for my $q (sort keys %about) {
        is($count{$q}{4} // 0, $count{$q}{2} // 0, "$q: as many calls for 4 tasks as for 2");
        ok($count{$q}{4}, "$q: asked at all") unless $q eq 'common';
    }
};

chdir $orig;
done_testing;
