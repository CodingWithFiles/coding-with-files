#!/usr/bin/env perl
# cwf-record-finding-resolution (Task 302.4, parent c- D-J; parent e- TC-4.22;
# this subtask's TC-L6): one judgement, recorded as a digest-bound, staged flag.
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo create_config create_task_dir run_cmd write_file
                         write_file_bytes must_read_text must_read_bytes tap_utf8 baseline_line);
use CWF::TaskState ();
use CWF::IO ();
tap_utf8();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-record-finding-resolution";
plan skip_all => "helper not executable: $HELPER" unless -x $HELPER;

my ($A, $B) = ('A' x 22, 'B' x 22);
my $BACKLOG = "# Backlog\n\n## Task: One\n\n### UID: $A\n\nbody one\n";

# A repo with task 1 and a g- round under it: ($repo, $task_dir, $key, $run_dir).
sub fixture {
    my (%o) = @_;
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or plan skip_all => 'no git';
    create_config($repo);
    my $task_dir = create_task_dir("$repo/implementation-guide", 'chore');
    my $baseline = baseline_line($repo);
    write_file("$task_dir/a-task-plan.md",
               must_read_text("$task_dir/a-task-plan.md")
                   =~ s/(- \*\*Branch\*\*: [^\n]*\n)/$1- **Template Version**: 2.2\n$baseline/r);
    write_file("$repo/BACKLOG.md", $BACKLOG);
    my @keys;
    for my $epoch (@{ $o{epochs} // [100] }) {
        my $key = ('c' x 12) . "-$epoch";
        my $run = "$task_dir/changeset-reviews/testing-exec/$key";
        make_path($run);
        my ($octets) = CWF::TaskState::compose_round(
            family => 'changeset', task => '1', letter => 'g', version => '2.2', limit => 3,
            lenses => [[security => 'findings', $o{count} ? { count => $o{count}, security => [] } : ()],
                       [robustness => 'no findings']]);
        # Bytes: compose_round returns the record's octets, which its digest binds.
        write_file_bytes("$run/round", $octets);
        push @keys, $key;
    }
    run_cmd({ chdir => $repo }, 'git', 'add', '-A');
    run_cmd({ chdir => $repo }, 'git', 'commit', '-q', '-m', 'fixture');
    my $key = $keys[-1];
    return ($repo, $task_dir, $key, "$task_dir/changeset-reviews/testing-exec/$key", @keys);
}

sub record {
    my ($repo, $key, %o) = @_;
    return run_cmd({ chdir => $repo }, $HELPER, '--task-num=1', '--phase=g', "--run-key=$key",
                   '--lens=' . ($o{lens} // 'security'), '--finding=' . ($o{finding} // 'security-1'),
                   '--resolution=' . ($o{res} // 'applied'),
                   (defined $o{uid} ? ("--backlog-uid=$o{uid}") : ()));
}

sub flags {
    my ($task_dir, $key) = @_;
    my ($r, $why) = CWF::TaskState::resolutions_read($task_dir, family => 'changeset',
                                                     letter => 'g', key => $key);
    return $r ? [map { "$_->{lens} $_->{resolution}" . (defined $_->{uid} ? " $_->{uid}" : '') }
                 @{ $r->{flags} }] : $why;
}

sub staged {
    my ($repo, $path) = @_;
    my (undef, $out) = run_cmd({ chdir => $repo }, 'git', 'diff', '--cached', '--name-only');
    return $out =~ /^\Q$path\E$/m ? 1 : 0;
}

subtest 'arguments are checked before any path is formed' => sub {
    my ($repo, $task_dir, $key) = fixture();
    my ($rc) = record($repo, '../etc');
    is($rc, 1, 'a malformed run key');
    ($rc) = record($repo, $key, res => 'backlog');
    is($rc, 1, 'backlog without a UID');
    ($rc) = record($repo, $key, res => 'backlog', uid => 'not a uid');
    is($rc, 1, 'a UID of the wrong shape');
    ($rc) = record($repo, $key, res => 'applied', uid => $A);
    is($rc, 1, 'a UID on another resolution');
    ($rc) = record($repo, $key, lens => 'improvements');
    is($rc, 1, 'a lens the round did not launch');
};

subtest 'only the latest round takes flags' => sub {
    my ($repo, $task_dir, $key, undef, $k1) = fixture(epochs => [100, 200]);
    my ($rc, $out, $err) = record($repo, $k1);
    is($rc, 1, 'an older round is refused');
    like($err, qr/not this phase's latest review round/, '...saying so');
};

subtest 'a flag is recorded, staged and replaced' => sub {
    my ($repo, $task_dir, $key, $run) = fixture(count => 2);
    my ($rc, $out, $err) = record($repo, $key);
    is($rc, 0, 'applied') or diag $err;
    like($out, qr/recorded applied for security finding [0-9a-f]{12} in round \Q$key\E/, 'plain success');
    # A v2.1 fixture under a v2.2 pool draws the deprecation notice, once (D13).
    # The fixture's report has no Author Response line, so the weight warning (Task 320 D6).
    like($err =~ s/\A\[CWF\] notice: v2\.1 task files are deprecated[^\n]*\n//r,
         qr/\Acwf-record-finding-resolution: warning: security-1's Author Response line is incomplete [^\n]*\n\z/,
         'and nothing else on stderr but the weight warning (compile warnings included)');
    is_deeply(flags($task_dir, $key), ['security applied'], 'the record reads back');
    my $rel = "implementation-guide/1-chore-test-task/changeset-reviews/testing-exec/$key/resolutions";
    ok(staged($repo, $rel), 'and is staged');

    write_file("$repo/BACKLOG.md",
        must_read_text("$repo/BACKLOG.md") . "\n## Task: Two\n\n### UID: $B\n\nbody two\n");
    ($rc, $out, $err) = record($repo, $key, res => 'backlog', uid => $B);
    is($rc, 1, 'a security finding, an entry with no security impact: refused (Task 340)');
    like($err, qr/backlog-manager modify --uid=\Q$B\E --security-impact=LEVEL/, '...with the command to run');
    write_file("$repo/BACKLOG.md",
        must_read_text("$repo/BACKLOG.md") =~ s/(### UID: $B\n)/### Security-Impact: Low\n$1/r);
    ($rc, $out, $err) = record($repo, $key, res => 'backlog', uid => $B);
    is($rc, 0, 'backlog, once it has one') or diag $err;
    is_deeply(flags($task_dir, $key), ["security backlog $B"], 're-recording replaces the line');
    ok(staged($repo, 'BACKLOG.md'), 'and BACKLOG.md is staged with it');

    ($rc) = record($repo, $key, finding => 'security-2', res => 'backlog', uid => 'C' x 22);
    is($rc, 1, 'a UID no entry has is refused');
};

subtest 'raised asks the owner and is sticky' => sub {
    my ($repo, $task_dir, $key) = fixture();
    my ($rc, $out) = record($repo, $key, res => 'raised');
    is($rc, 0, 'recorded');
    like($out, qr/\Aask-user\nowner-choice: .*; the owner waives the range\n\z/, 'ask-user / owner-choice');
    my $err;
    ($rc, undef, $err) = record($repo, $key, res => 'applied');
    is($rc, 1, 'a raised flag is not replaced');
    like($err, qr/only the owner's waiver/, '...saying who answers it');

    # Deleting the staged record from disk does not reopen it (round-1 security finding).
    my $run = "$task_dir/changeset-reviews/testing-exec/$key";
    unlink "$run/resolutions" or die;
    ($rc, undef, $err) = record($repo, $key, res => 'applied');
    is($rc, 1, 'a staged record deleted from disk is not rewritten');
    like($err, qr/in git but not on disk/, '...naming why');
};

subtest 'the label is the author\'s own, never reviewer text' => sub {
    my ($repo, $task_dir, $key) = fixture();
    my ($rc) = record($repo, $key, finding => '$(touch /tmp/x)');
    is($rc, 1, 'a label outside <lens>-<n> is refused');
    ($rc) = record($repo, $key, finding => 'security-01');
    is($rc, 1, 'a zero-padded number is refused: one spelling per finding');
    ($rc) = record($repo, $key, finding => 'robustness-1');
    is($rc, 1, 'another lens\'s label is refused under --lens=security');
    ($rc) = record($repo, $key, finding => 'security-12');
    is($rc, 0, '<lens>-<n> is accepted');
};

subtest 'a record that cannot be trusted is not rewritten; a symlinked run dir is refused' => sub {
    my ($repo, $task_dir, $key, $run) = fixture();
    record($repo, $key);
    my ($ok, $why) = CWF::IO::append_text("$run/resolutions", "tampered\n", create => 1);
    $ok or die "append $run/resolutions: $why";
    # Bytes: the record must be left byte-identical.
    my $before = must_read_bytes("$run/resolutions");
    my ($rc, undef, $err) = record($repo, $key, finding => 'security-2');
    is($rc, 1, 'a non-verifying record is refused');
    like($err, qr/cannot be trusted/, '...naming why');
    is(must_read_bytes("$run/resolutions"), $before, 'and left as it was');

    my ($repo2, $task2, $key2, $run2) = fixture();
    my $real = tempdir(CLEANUP => 1);
    system('cp', '-p', "$run2/round", "$real/round") == 0 or die;
    system('rm', '-rf', $run2) == 0 or die;
    symlink $real, $run2 or die "symlink: $!";
    ($rc) = record($repo2, $key2);
    is($rc, 1, 'a symlinked run directory is refused');
};

done_testing();
