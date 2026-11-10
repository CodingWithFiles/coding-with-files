#!/usr/bin/env perl
# TC-5 scrub, TC-6 list-refs.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use Analysis qw(TASK_REL);
use T304 qw(make_repo git run_script put script_path);
use CWF::IO qw(read_bytes);

binmode Test::More->builder->$_, ':encoding(UTF-8)' for qw(output failure_output);

my $T = TASK_REL;
my $NAME = 'Fixture Person';

subtest 'TC-5 scrub' => sub {
    my $repo = make_repo(name => $NAME);
    # Built from fragments, as scrub's own patterns are, so this file is clean.
    my %bad = (
        'key-prefix' => 'tok: s' . 'k-' . ('A' x 20),
        'pem-header' => '-----BEGIN ' . 'RSA PRIVATE KEY-----',
        'email'      => 'mail: someone' . '@' . 'example.org',
        'abs-path'   => 'at /' . 'home/someone/x',
        'user-name'  => "by $NAME",
    );
    my $i = 0;
    for my $kind (sort keys %bad) {
        $i++;
        put("$repo", "$T/analysis/data/f$i.tsv", "clean\n$bad{$kind}\n");
    }
    put("$repo", "$T/plan-reviews/design/x/security.md", 'at /' . "home/someone\n");
    put("$repo", 'outside.txt', "x\n");
    my ($own) = read_bytes(script_path('scrub'));
    put("$repo", "$T/analysis/scripts/scrub", $own);
    git("$repo", 'add', '-A');

    my ($code, $out) = run_script('scrub', "--repo=$repo");
    is $code, 1, 'exits 1 on hits';
    $i = 0;
    for my $kind (sort keys %bad) {
        $i++;
        like $out, qr{^scrub: \Q$T\E/analysis/data/f$i\.tsv:2: \Q$kind\E$}m, "$kind hit by file and line";
    }
    like $out, qr{^scrub: outside\.txt: outside-task-dir$}m, 'outside path is a hit';
    unlike $out, qr{plan-reviews}, 'review record not checked';
    unlike $out, qr{analysis/scripts/scrub}, 'scrub does not match itself';
    unlike $out, qr{someone|BEGIN|\Q$NAME\E}, 'no content in the output';

    my $clean = make_repo(name => $NAME);
    put("$clean", "$T/analysis/data/ok.tsv", "refs/heads/x/265-task-directory-contract-checkpoints\n");
    git("$clean", 'add', '-A');
    ($code, $out) = run_script('scrub', "--repo=$clean");
    is $code, 0, 'clean index exits 0';

    for my $name (undef, '') {
        my $r = make_repo(defined $name ? (name => $name) : ());
        my ($c, $o) = run_script('scrub', "--repo=$r");
        is $c, 1, 'user.name ' . (defined $name ? 'empty' : 'unset') . ' is fatal';
        like $o, qr/user\.name is unset or empty/, '... with its reason';
    }
};

subtest 'TC-6 list-refs' => sub {
    my $repo = make_repo(name => $NAME);
    put("$repo", 'a', "1\n");
    git("$repo", 'add', 'a');
    git("$repo", 'commit', '-q', '-m', 'one');
    my $head = git("$repo", 'rev-parse', 'HEAD');
    chomp $head;
    my $task = 'discovery/304-assess-re-review-limit-and-finding-relevance';
    git("$repo", 'branch', $task);
    git("$repo", 'branch', "$task-checkpoints");
    git("$repo", 'update-ref', 'refs/remotes/origin/main', $head);
    git("$repo", 'update-ref', 'refs/stash', $head);

    my ($c1, $first) = run_script('list-refs', "--repo=$repo");
    put("$repo", 'b', "2\n");
    git("$repo", 'add', 'b');
    git("$repo", 'commit', '-q', '-m', 'two');
    my $two = git("$repo", 'rev-parse', 'HEAD');
    chomp $two;
    git("$repo", 'update-ref', "refs/heads/$task", $two);
    git("$repo", 'update-ref', "refs/heads/$task-checkpoints", $two);
    git("$repo", 'reset', '-q', '--soft', $head);
    my ($c2, $second) = run_script('list-refs', "--repo=$repo");

    is_deeply [$c1, $c2], [0, 0], 'both runs exit 0';
    is $second, $first, 'moving only the task refs changes nothing';
    unlike $first, qr/304-assess/, 'the task refs never appear';
    like $first, qr{ refs/remotes/origin/main$}m, 'remote ref listed';
    like $first, qr{ refs/stash$}m, 'stash listed';
};

done_testing;
