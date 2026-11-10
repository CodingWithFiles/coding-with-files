#!/usr/bin/env perl
# TC-23 Pass 2 selection (D13), TC-25 hand-check and owner samples (D11).
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use CWF::IO qw(read_text);
use T304 qw(scratch git put commit_all run_script write_tsv rows_of @RCOLS @FCOLS @DCOLS
            round_row finding_row decision_row);

my $in = scratch();
mkdir "$in/$_" for qw(data judged);
put('/', "$in/pass2-rule.md", join '', map { "| $_->[0] | x | $_->[1] |\n" }
    ['C1', '0.20'], ['C2', '0.25'], ['C3', '0.10'], ['V1', '0.20'], ['F1', '0.50']);
# Census: robustness band 1 in E2 (30) and E4 (10); security band 1 in E2 (12).
my (@r, @f);
push @r, round_row('300', 'd', 'q1', 1, 'E2'), round_row('303', 'd', 't1', 1, 'E4');
push @f, finding_row('300', 'd', 'q1', 1, 'robustness', $_) for 1 .. 30;
push @f, finding_row('303', 'd', 't1', 1, 'robustness', $_) for 1 .. 10;
push @f, finding_row('300', 'd', 'q1', 1, 'security', $_) for 1 .. 12;
write_tsv($in, 'data/rounds.tsv', \@RCOLS, @r);
write_tsv($in, 'data/findings.tsv', \@FCOLS, @f);
write_tsv($in, 'data/decisions.tsv', \@DCOLS, decision_row('300', 'd', '001', 'q1', 're-review', 'waive', 1, 'run-key'));
my $class = sub { write_tsv($in, 'data/classification.tsv', [qw(task phase run_key lens finding pass stratum tags)],
    (map { ['300', 'd', 'q1', 'robustness', $_, '1', 'E2:1:robustness', '-'] } 1 .. 5),
    (map { ['303', 'd', 't1', 'robustness', $_, '1', 'E4:1:robustness', '-'] } 1 .. 5)) };
$class->();
my @RC = qw(scope group measure n n_eff rate lo hi status);
write_tsv($in, 'data/rates.tsv', \@RC,
    ['lens-band', 'robustness/1', 'major', 10, '8.0', '0.3', '0.1500', '0.5000', 'ok'],      # straddles C1
    ['lens-band', 'robustness/1', 'invalid', 10, '8.0', '0.1', '0.0100', '0.2000', 'ok'],    # below C2
    ['lens-band', 'security/1', 'major', 10, '8.0', '0.9', '0.6000', '0.9900', 'ok'],        # above C1
    ['lens-band', 'security/1', 'invalid+minor', 10, '8.0', '0.1', '0.0100', '0.3000', 'ok'],
    ['band', '3+', 'major+security', 10, '8.0', '0.5', '0.3000', '0.7000', 'ok']);           # no 3+ findings

subtest 'TC-23 Pass 2 selection' => sub {
    git("$in/data", 'init', '-q');
    my ($c, $t) = run_script('select-pass2', "--in=$in");
    is $c, 0, 'exits 0' or diag $t;
    my @p = @{ rows_of("$in/data/pass2.tsv") };
    is_deeply [ sort keys %{ { map { ("$_->{stratum} $_->{clause}" => 1) } @p } } ], ['lens-band:robustness/1 C1'],
        'only the straddling stratum, with its clause';
    is scalar(@p), 10, '10 drawn';
    is scalar(grep { $_->{task} eq '300' } @p), 8, '... spread by census: 10 × 30/40 rounds to 8';
    my %graded = map { ("$_->[0]/$_->[1]" => 1) } (map { ['300', $_] } 1 .. 5), (map { ['303', $_] } 1 .. 5);
    ok !grep({ $graded{"$_->{task}/$_->{finding}"} } @p), 'none already graded';
    my ($before) = read_text("$in/data/pass2.tsv");
    run_script('draw-sample', "--in=$in/data", "--out=$in/data");
    is((read_text("$in/data/pass2.tsv"))[0], $before, 'a draw-sample re-run leaves pass2.tsv intact');
    git("$in/data", 'add', 'pass2.tsv');
    commit_all("$in/data", 'pass2', 3000);
    ($c, $t) = run_script('select-pass2', "--in=$in");
    is $c, 1, 'refuses once pass2.tsv is committed';
    like $t, qr/frozen/, '... and says why';
};

subtest 'TC-25 hand and owner samples' => sub {
    $class->();    # TC-23's draw-sample re-run replaced it
    my ($c, $t) = run_script('draw-spotcheck', "--in=$in", '--hand');
    is $c, 0, '--hand exits 0' or diag $t;
    my ($h1) = read_text("$in/data/handcheck-sample.tsv");
    run_script('draw-spotcheck', "--in=$in", '--hand');
    is((read_text("$in/data/handcheck-sample.tsv"))[0], $h1, 'identical on a second run');
    my %k;
    $k{ $_->{kind} }++ for @{ rows_of("$in/data/handcheck-sample.tsv") };
    is_deeply \%k, { 'report-findings' => 3, 'round-lenses' => 2, 'finding-disposition' => 10,
                     'decision-pairing' => 1, 'decision-placement' => 1 }, '10 per kind, or all there are';
    unlike $h1, qr/applied|waive|E2/, 'keys only';

    write_tsv($in, 'judged/classification.tsv',
        [qw(task phase run_key lens finding grade moot moot_cause class rework_class rework_source rubric_version)],
        map { ['300', 'd', 'q1', 'robustness', $_, 'major', 'no', '-', 'x', '', '', 2] } 1 .. 5);
    write_tsv($in, 'judged/dispositions.tsv', [qw(task phase run_key lens finding disposition)]);
    write_tsv($in, 'judged/escapes.tsv', [qw(backlog_uid_or_task candidate_task triage attributed_task attributed_phase attributed_finding rule_note)],
        ['backlog:U1', '300', 'yes', '300', 'd', 'phase-only', 'x']);
    write_tsv($in, 'data/bore-out.tsv', [qw(task phase seq run_key owner_choice record recommended agreement decision_round placed bore_out)],
        ['300', 'd', '001', 'q1', 're-review', 'current', 'waive', 'disagree', 1, 'run-key', 'borne-out'],
        ['300', 'd', '002', 'q1', 're-review', 'current', 're-review', 'agree', 1, 'run-key', 'borne-out']);
    ($c, $t) = run_script('draw-spotcheck', "--in=$in", '--owner');
    is $c, 0, '--owner exits 0' or diag $t;
    my @o = @{ rows_of("$in/judged/spotcheck.tsv") };
    my %ok;
    $ok{ $_->{kind} }++ for @o;
    is_deeply \%ok, { grade => 2, triage => 1, attribution => 1, 'bore-out' => 1 },
        'per-kind sizes, capped by what exists; every disagreement\'s bore-out';
    ok !grep({ length $_->{rating} } @o), 'the rating cells are empty';
    my ($text) = read_text("$in/judged/spotcheck.tsv");
    unlike $text, qr/major|borne|yes/, 'the owner file holds no model value';
    ($c, $t) = run_script('draw-spotcheck', "--in=$in", '--owner');
    is $c, 1, 'refuses to overwrite the owner file';

    write_tsv($in, 'judged/escapes.tsv', [qw(backlog_uid_or_task candidate_task triage attributed_task attributed_phase attributed_finding rule_note)],
        ['backlog:U1', '300', 'yes', '300', 'd', 'phase-only', 'x'], ['backlog:U2', '300', 'yes', '-', '-', '-', '-'],
        ['backlog:U3', '300', 'no', '-', '-', '-', '-']);
    ($c, $t) = run_script('draw-spotcheck', "--in=$in", '--fresh');
    is $c, 0, '--fresh exits 0' or diag $t;
    my @f = @{ rows_of("$in/judged/spotcheck-v3.tsv") };
    is_deeply [ sort map { "$_->{kind} $_->{key}" } @f ],
        [ 'attribution backlog:U2/300', 'triage backlog:U2/300', 'triage backlog:U3/300' ],
        'triage and attribution only, excluding what the owner already rated';
    ok !grep({ length $_->{rating} } @f), '... with empty rating cells';
    ($c, $t) = run_script('draw-spotcheck', "--in=$in", '--fresh');
    is $c, 1, 'refuses to overwrite the fresh owner file';
};

done_testing;
