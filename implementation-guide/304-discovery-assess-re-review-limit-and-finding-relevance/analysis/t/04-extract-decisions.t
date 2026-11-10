#!/usr/bin/env perl
# TC-10 decisions (D7): owner records paired with question-tool calls.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use File::Spec;
use File::Temp ();
use JSON::PP ();
use POSIX qw(strftime);
use CWF::IO qw(read_text);
use CWF::TaskState qw(compose_round round_record_read code_review_disposition_set);
use T304 qw(scratch make_repo git run_script put commit_all exec_wf_text);

binmode Test::More->builder->$_, ':encoding(UTF-8)' for qw(output failure_output);

my $repo = make_repo(name => 'Fixture Person');
my $B = 'implementation-guide/303-feature-beta';
my $key = 'cccccccccccc-3000';
put("$repo", "$B/a-task-plan.md", "# B\n- **Template Version**: 2.2\n");
put("$repo", "$B/f-implementation-exec.md", exec_wf_text('2.2', undef));
my ($round) = compose_round(family => 'changeset', task => '303', letter => 'f', version => '2.2',
    lenses => [[security => 'findings']], start => 'a' x 40, end => 'b' x 40);
put("$repo", "$B/changeset-reviews/implementation-exec/$key/round", $round);
my ($rec) = round_record_read(File::Spec->catdir("$repo", $B), family => 'changeset', letter => 'f', key => $key);
code_review_disposition_set(File::Spec->catfile("$repo", "$B/f-implementation-exec.md"),
    kind => 'waived', round => $key, round_digest => $rec->{digest}, reason => 'fixture waiver');
commit_all($repo, 'Task 303: Complete implementation exec phase', 9000);

my $tdir = File::Temp->newdir('t304-tr-XXXXXX', TMPDIR => 1, CLEANUP => 1);
my $json = JSON::PP->new->canonical;
my $ts = sub { strftime('%Y-%m-%dT%H:%M:%S.000Z', gmtime $_[0]) };
my $ask = sub {
    my ($t, $id, $branch, @labels) = @_;
    $json->encode({ type => 'assistant', cwd => "$repo", gitBranch => $branch, timestamp => $ts->($t),
        message => { content => [{ type => 'tool_use', name => 'AskUserQuestion', id => $id,
            input => { questions => [{ question => "Q $id", options => [map { { label => $_ } } @labels] }] } }] } });
};
my $answer = sub {
    my ($t, $id, $ans) = @_;
    $json->encode({ type => 'user', cwd => "$repo", gitBranch => 'x', timestamp => $ts->($t),
        message => { content => [{ type => 'tool_result', tool_use_id => $id,
            content => qq{User has answered your questions: "Q $id"="$ans".} }] } });
};
my @lines = (
    $ask->(4000, 'q1', 'feature/303-feature-beta', 'Waive (Recommended)', 'Re-review'),
    $answer->(4010, 'q1', 'Waive'),
    $ask->(4100, 'q2', 'feature/303-feature-beta', 'Waive', 'Re-review'),
    $ask->(4200, 'q3', 'discovery/304-assess-x', 'Waive', 'Defer'),
    '["AskUserQuestion"]',
    $json->encode({ type => 'summary', note => 'AskUserQuestion' }),
    # Clean lines of a phase with no record, so the planted fault stays under 10 %.
    map { $ask->(4300 + $_, "f$_", 'feature/290-chore-gamma', 'Waive') } 1 .. 10,
);
my $session = File::Spec->catfile("$tdir", '00000000-0000-0000-0000-000000000001.jsonl');
put('/', $session, join("\n", @lines) . "\n");

my $out = scratch();
put('/', "$out/rounds.tsv", "task\tphase\trun_key\tround_idx\tround_limit\n303\tf\t$key\t2\t3\n");
my ($code, $text) = run_script('extract-decisions', "--repo=$repo", "--out=$out", "--transcripts=$tdir");
is $code, 0, 'exits 0' or diag $text;

my ($dt) = read_text("$out/decisions.tsv");
my (undef, @d) = split /\n/, $dt // '';
is scalar(@d), 1, 'one owner record';
my @f = split /\t/, $d[0] // '';
is_deeply [ @f[0 .. 4, 7 .. 10] ], ['303', 'f', '001', $key, 'waived', 'run-key', 'waive', 'waive', 'session-1'],
    'record paired with the answered question in its window';
is_deeply [ @f[12, 13] ], [2, 'run-key'], 'TC-12: placed by its run key, from rounds.tsv';
my ($qt) = read_text("$out/questions.tsv");
like $qt, qr/^303\t4100\tsession-1\tno-recommendation\tno-answer\t(?:un)?paired$/m,
    'unanswered, no recommendation';
unlike $qt, qr/^304\t/m, 'out-of-scope tasks are not read';
my ($et) = read_text("$out/extract-decisions.errors.tsv");
like $et, qr/^session-1:5\tunparsed$/m, 'non-hash line is unparsed';
unlike $et, qr/session-1:6/, 'unused entry type skipped';

# A used entry missing its message stops the run.
put('/', $session, $json->encode({ type => 'assistant', cwd => "$repo", AskUserQuestion => 1,
                                   gitBranch => 'b', timestamp => $ts->(1) }) . "\n");
($code, $text) = run_script('extract-decisions', "--repo=$repo", "--out=$out", "--transcripts=$tdir");
is $code, 1, 'shape change is fatal';
like $text, qr/shape change: message/, '... named';

done_testing;
