#!/usr/bin/env perl
# derive-and-replay v2: TC-17 join, TC-18 outcome table, TC-19 rates, TC-20
# stopping rules, TC-21 bore-out, TC-22 false negatives and cost, TC-24
# injection log, TC-25 hand counts, TC-26 owner comparison, TC-27 labels.
# Synthetic TSVs only; expected values are worked by hand from the datasets.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use File::Spec;
use CWF::IO qw(read_text write_text);
use Analysis qw(packet_id);
use T304 qw(scratch make_repo git put commit_all run_script write_tsv rows_of @RCOLS @FCOLS @DCOLS
            round_row finding_row decision_row);

binmode Test::More->builder->$_, ':encoding(UTF-8)' for qw(output failure_output);

my @CCOLS = qw(task phase run_key lens finding pass stratum tags);
my @JCOLS = qw(task phase run_key lens finding grade moot moot_cause class rework_class rework_source rubric_version);
my @ECOLS = qw(backlog_uid_or_task candidate_task triage attributed_task attributed_phase attributed_finding rule_note should_have_caught);
my $E2 = 1790000000;   # > 30 days before 2026-11-07
my $E4 = 1794000000;   # < 30 days

sub dataset {
    my (%t) = @_;
    my $d = scratch();
    mkdir "$d/$_" for qw(data judged);
    write_tsv($d, 'data/rounds.tsv', \@RCOLS, @{ $t{rounds} });
    write_tsv($d, 'data/findings.tsv', \@FCOLS, @{ $t{finds} });
    write_tsv($d, 'data/decisions.tsv', \@DCOLS, @{ $t{decs} || [] });
    write_tsv($d, 'data/classification.tsv', \@CCOLS, @{ $t{class} });
    write_tsv($d, 'data/escapes.tsv', [qw(backlog_uid_or_task kind identified_in candidate_task)], @{ $t{escs} || [] });
    write_tsv($d, 'judged/classification.tsv', \@JCOLS, @{ $t{judged} });
    write_tsv($d, 'judged/dispositions.tsv', [qw(task phase run_key lens finding disposition)], @{ $t{jdisp} || [] });
    write_tsv($d, 'judged/escapes.tsv', \@ECOLS, @{ $t{jesc} || [] });
    my %labels = map { ($_->[8] => 1) } @{ $t{judged} };
    write_tsv($d, 'judged/classes.tsv', [qw(label class)], @{ $t{classes} || [ map { [$_, $_] } sort keys %labels ] });
    write_tsv($d, 'data/injection-like.tsv', [qw(source line_or_id reason)], @{ $t{inject} }) if $t{inject};
    write_tsv($d, 'data/handcheck-sample.tsv', [qw(kind key)], @{ $t{hsample} }) if $t{hsample};
    write_tsv($d, 'judged/handcheck.tsv', [qw(kind key value)], @{ $t{hand} }) if $t{hand};
    write_tsv($d, 'judged/spotcheck.tsv', [qw(kind key rating rater)], @{ $t{spot} }) if $t{spot};
    write_tsv($d, 'judged/spotcheck-v3.tsv', [qw(kind key rating rater)], @{ $t{spot3} }) if $t{spot3};
    write_tsv($d, 'judged/owner-corrections.tsv', [qw(kind key value should_have_caught)], @{ $t{fix} }) if $t{fix};
    return $d;
}
my $c1 = sub { my ($t, $k, $l, $n, $pass, $tags) = @_; [ $t, 'd', $k, $l, $n, $pass // '1', 'x', $tags // '-' ] };
my $j = sub { my ($t, $k, $l, $n, $g, %o) = @_;
              [ $t, 'd', $k, $l, $n, $g, $o{moot} // 'no', $o{cause} // '-', $o{class} // 'some-class',
                $o{rework} // '', $o{rework} ? 'judged' : '', 2 ] };

# --- DS1: outcomes, bore-out, joins and checks -------------------------------
my $repo = make_repo(name => 'Fixture Person');
put("$repo", 'x.txt', "a\n");
commit_all($repo, 'one', 1000);
my $sha1 = git("$repo", 'rev-parse', 'HEAD') =~ s/\s+//r;
put("$repo", 'x.txt', "a\nb\nc\nd\n");
commit_all($repo, 'two', 2000);
my $sha2 = git("$repo", 'rev-parse', 'HEAD') =~ s/\s+//r;

my $rr = sub { my ($t, $k, $i, %o) = @_; round_row($t, 'd', $k, $i, $o{era} // 'E2', epoch => $o{epoch} // $E2, %o) };
my @rounds = (
    $rr->('280', 'a1', 1), $rr->('280', 'a2', 2), $rr->('280', 'a3', 3),
    $rr->('281', 'b1', 1), $rr->('281', 'b2', 2, states => 'improvements=capture-absent'),
    $rr->('282', 'c1', 1), $rr->('283', 'x1', 1), $rr->('288', 'y1', 1),
    $rr->('284', 'e1', 1), $rr->('284', 'e2', 2),
    $rr->('285', 'h1', 1, commit => $sha1), $rr->('285', 'h2', 2, commit => $sha2),
    $rr->('286', 'u1', 1), $rr->('286', 'u2', 2),
    $rr->('303', 'g1', 1, era => 'E4', epoch => $E4),
);
my $f = sub { my ($t, $k, $i, $l, $n, $d, $s) = @_; finding_row($t, 'd', $k, $i, $l, $n, $d, $s, "rp/$t") };
my @finds = (
    (map { $f->('282', 'c1', 1, 'robustness', $_->[0], $_->[1], $_->[2]) }
        [1, 'applied'], [2, 'backlog', 'resolutions'], [3, 'declined'], [4, 'applied'], [5, 'raised', 'resolutions'],
        [6, 'declined'], [7, 'applied'], [8, 'deferred'], [9, 'declined'], [10, 'unrecorded', 'none'],
        [11, 'pending', 'author-response-judged']),
    $f->('282', 'c1', 1, 'security', 1, 'applied'),
    $f->('280', 'a1', 1, 'robustness', 1, 'applied'), $f->('280', 'a2', 2, 'robustness', 1, 'applied'),
    $f->('280', 'a3', 3, 'robustness', 1, 'applied'),
    $f->('281', 'b1', 1, 'improvements', 1, 'applied'),
    $f->('284', 'e1', 1, 'robustness', 1, 'applied'), $f->('284', 'e2', 2, 'security', 1, 'applied'),
    $f->('285', 'h1', 1, 'robustness', 1, 'applied'), $f->('285', 'h1', 1, 'robustness', 2, 'applied'),
    $f->('285', 'h2', 2, 'robustness', 1, 'applied'),
    $f->('286', 'u1', 1, 'robustness', 1, 'applied'), $f->('286', 'u2', 2, 'robustness', 1, 'applied'),
);
my @class = ((map { $c1->('282', 'c1', 'robustness', $_) } 1 .. 11), $c1->('282', 'c1', 'security', 1),
             $c1->('280', 'a1', 'robustness', 1), $c1->('280', 'a2', 'robustness', 1, 'decision', 'decision'),
             $c1->('280', 'a3', 'robustness', 1), $c1->('285', 'h1', 'robustness', 1),
             $c1->('285', 'h1', 'robustness', 2), $c1->('285', 'h2', 'robustness', 1, 'decision', 'decision'),
             $c1->('286', 'u2', 'robustness', 1, 'decision', 'decision'));
my @judged = (
    $j->('282', 'c1', 'robustness', 1, 'major'), $j->('282', 'c1', 'robustness', 2, 'major'),
    $j->('282', 'c1', 'robustness', 3, 'major'), $j->('282', 'c1', 'robustness', 4, 'minor'),
    $j->('282', 'c1', 'robustness', 5, 'minor'), $j->('282', 'c1', 'robustness', 6, 'minor'),
    $j->('282', 'c1', 'robustness', 7, 'invalid'), $j->('282', 'c1', 'robustness', 8, 'invalid'),
    $j->('282', 'c1', 'robustness', 9, 'invalid', moot => 'yes', cause => 'the gate'),
    $j->('282', 'c1', 'robustness', 10, 'minor'), $j->('282', 'c1', 'robustness', 11, 'invalid'),
    $j->('282', 'c1', 'security', 1, 'major'),
    $j->('280', 'a1', 'robustness', 1, 'minor'), $j->('280', 'a2', 'robustness', 1, 'major', rework => 'new-code'),
    $j->('280', 'a3', 'robustness', 1, 'minor', rework => 'old-code'),
    $j->('285', 'h1', 'robustness', 1, 'major', class => 'fix-class'),
    $j->('285', 'h1', 'robustness', 2, 'minor', class => 'fix-class'),
    $j->('285', 'h2', 'robustness', 1, 'minor', rework => 'new-code'),
    $j->('286', 'u2', 'robustness', 1, 'ungradeable (cited-text-missing)', rework => 'undeterminable (no-diff)'),
);
my $dr = sub { decision_row(@_) };
my @decs = (
    $dr->('280', 'd', '001', 'a1', 're-review', 'waive', 1, 'run-key'),
    $dr->('284', 'd', '001', 'e1', 're-review', 'waive', 1, 'run-key'),
    $dr->('285', 'd', '001', 'h1', 're-review', 'waive', 1, 'run-key'),
    $dr->('286', 'd', '001', 'u1', 're-review', 'waive', 1, 'run-key'),
    $dr->('281', 'd', '001', 'b1', 're-review', 're-review', 1, 'run-key'),
    $dr->('282', 'd', '002', 'c1', 're-review', 'not found', 1, 'run-key'),
    $dr->('287', 'd', '001', '-', 're-review', 'waive', '-', '-'),
    $dr->('282', 'd', '001', 'c1', 'waived', 'waive', 1, 'run-key'),
    $dr->('281', 'd', '002', 'b2', 'waived', 'waive', 2, 'run-key'),
    $dr->('303', 'd', '001', 'g1', 'waived', 'waive', 1, 'run-key'),
    $dr->('283', 'd', '001', 'x1', 'waived', 're-review', 1, 'run-key'),
    $dr->('288', 'd', '001', 'y1', 'waived', 'waive', 1, 'run-key'),
    $dr->('280', 'd', '002', 'a1', 'waived', 'waive', 1, 'run-key', 'superseded'),
    $dr->('285', 'd', '002', 'h1', 'waived', 'waive', 1, 'run-key', 'superseded'),
);
my @escs = (['backlog:U1', 'task', '290', '282'], ['backlog:U2', 'task', '290', '283'], ['backlog:U3', 'task', '290', '288'],
            ['backlog:U4', 'task', '290', '285']);
my @jesc = (['backlog:U1', '282', 'yes', '282', 'd', 'robustness-9', 'the waived gate let it through'],
            ['backlog:U2', '283', 'unclear (no v2 detail)', '-', '-', '-', '-'],
            ['backlog:U3', '288', 'yes', '-', 'unattributable', '-', 'no phase changed it'],
            ['backlog:U4', '285', 'yes', '285', 'd', 'overruled:robustness-2', 'owner deferred it']);
my $pid = packet_id('282:d:c1:robustness:1');
my @inject = (['rp/282', 5, 'injection-like'], ['rp/nope', 3, 'injection-like'], ['rp/282', 0, 'injection-like'],
              [$pid, $pid, 'injection-like'], ['ffffffffffffffff', 'ffffffffffffffff', 'injection-like'],
              ['rp/282', 7, 'shouting']);
my %count = (280 => 3, 281 => 1, 282 => 11, 284 => 2, 285 => 2, 286 => 2);   # 282 (12) and 285 (3) wrong
my @hsample = ((map { ['report-findings', "rp/$_"] } sort keys %count), ['decision-placement', '280/d/001']);
my @hand = ((map { ['report-findings', "rp/$_", $count{$_}] } sort keys %count), ['decision-placement', '280/d/001', 1]);
my @spot = ((map { ['grade', "282/d/c1/robustness-$_", $_ <= 6 ? ($_ <= 3 ? 'major' : 'minor') : 'minor', 'owner'] } 1 .. 8),
            ['grade', '282/d/c1/security-1', 'minor', 'owner'], ['triage', 'backlog:U1/282', 'yes', 'claude']);
my %DS1 = (rounds => \@rounds, finds => \@finds, decs => \@decs, class => \@class, escs => \@escs, judged => \@judged,
           jdisp => [['282', 'd', 'c1', 'robustness', 11, 'applied']], jesc => \@jesc, inject => \@inject,
           hsample => \@hsample, hand => \@hand, spot => \@spot);
my $ds = dataset(%DS1);
my $out = scratch();
my ($code, $text) = run_script('derive-and-replay', "--in=$ds", "--repo=$repo", "--out=$out", '--final');
is $code, 0, 'derive --final exits 0 on a complete dataset' or diag $text;

subtest 'TC-18 outcome table' => sub {
    my %o = map { ("$_->{task}/$_->{lens}-$_->{finding}" => $_) } @{ rows_of("$out/outcomes.tsv") };
    my %cell = map { ("$_->{table} $_->{grade} $_->{disposition_class}" => $_->{count}) } @{ rows_of("$out/outcome-table.tsv") };
    is $cell{"other-lenses $_->[0] $_->[1]"}, $_->[2], "$_->[0] × $_->[1]"
        for ['major', 'applied', 2], ['major', 'deferred', 1], ['major', 'not applied', 1],
            ['minor', 'applied', 4], ['minor', 'deferred', 1], ['minor', 'not applied', 1],
            ['invalid', 'applied', 2], ['invalid', 'deferred', 1], ['invalid', 'not applied', 1],
            ['minor', 'underivable', 1];
    is $cell{'security major applied'}, 1, 'a security-lens row is in its own table';
    ok !grep({ /\Aother-lenses/ && $cell{$_} && /security/ } keys %cell), '... and nowhere else';
    is $o{'282/robustness-11'}{disposition}, 'applied', 'a judged Author Response disposition joins';
    is $o{'282/robustness-9'}{escaped}, 1, 'the escape column is set by a named attribution';
    is $o{'282/robustness-8'}{escaped}, 0, '... and by nothing else';
    is $o{'285/robustness-2'}{escaped}, 1, 'an overruled attribution still marks its finding escaped';
    ok !exists $cell{'other-lenses major applied'} || $cell{'other-lenses major applied'} == 2,
        'decision-set rows (280 a2, 285 h2) are not in the table';
};

subtest 'TC-21 bore-out' => sub {
    my %b = map { ("$_->{task}/$_->{seq}" => $_) } @{ rows_of("$out/bore-out.tsv") };
    is $b{'280/001'}{bore_out}, 'borne-out', 'Re-review borne out by a major';
    is $b{'284/001'}{bore_out}, 'borne-out', 'Re-review borne out by a security finding';
    is $b{'285/001'}{bore_out}, 'not-borne-out', 'all graded, neither present';
    is $b{'286/001'}{bore_out}, 'undeterminable (ungradeable)', 'an ungradeable finding and no major';
    is $b{'287/001'}{bore_out}, 'undeterminable (unplaced)', 'an unplaced decision';
    is $b{'282/002'}{bore_out}, 'undeterminable (no later round)';
    is $b{'281/001'}{bore_out}, 'undeterminable (lens not terminal)';
    is $b{'281/002'}{bore_out}, 'borne-out', 'a Waive borne out';
    is $b{'282/001'}{bore_out}, 'not-borne-out', 'a Waive with an escape attributed to its phase';
    is $b{'283/001'}{bore_out}, 'undeterminable (unclear triage)';
    is $b{'288/001'}{bore_out}, 'undeterminable (unattributable escape)';
    is $b{'303/001'}{bore_out}, 'undeterminable (escape window)', 'an incomplete window';
    is $b{'280/002'}{bore_out}, 'not-borne-out', 'a superseded Waive whose next round holds a major';
    is $b{'285/002'}{bore_out}, 'borne-out', 'a superseded Waive whose next round holds neither';
    is $b{'280/001'}{agreement}, 'disagree', 'model said waive, owner re-reviewed';
    is $b{'282/002'}{agreement}, '-', 'not found has no agreement';
};

subtest 'TC-22 false negatives and cost' => sub {
    my %fn = map { ("$_->{lens}/$_->{band}" => $_->{misses_charged}) } @{ rows_of("$out/false-negatives.tsv") };
    is_deeply \%fn, { 'robustness/1' => 1, 'robustness/2' => 1 }, 'an old-code round-3 finding: one miss each to rounds 1-2';
    my %c = map { ($_->{class} => $_) } @{ rows_of("$out/cost.tsv") };
    is $c{'fix-class'}{mean_fix_lines}, '1.5000', '3 changed lines shared over 2 applied findings';
    is $c{'fix-class'}{mean_next_rework}, '0.5000', 'next-round rework 1.0 × 1 finding over 2';
    is $c{'fix-class'}{major_rate}, '0.5000', 'beside its major rate';
    is $c{'some-class'}{n_lines}, 0, 'rounds with no report_commit give n/a, not a number';
};

subtest 'TC-24 injection-like log' => sub {
    my ($e) = read_text("$out/derive-and-replay.errors.tsv");
    like $e, qr{^data/injection-like\.tsv:3\tfield-invalid:source$}m, 'unknown path';
    like $e, qr{^data/injection-like\.tsv:4\tfield-invalid:line_or_id$}m, 'line 0';
    like $e, qr{^data/injection-like\.tsv:6\tfield-invalid:source$}m, 'unknown packet id';
    like $e, qr{^data/injection-like\.tsv:7\tfield-invalid:reason$}m, 'reason outside the set';
    my %s = map { ($_->{item} => $_) } @{ rows_of("$out/judgement-status.tsv") };
    is $s{'injection-like'}{filled}, 2, 'the report row and the packet row are counted';
    is $s{'escapes-overruled'}{filled}, 1, 'an overruled escape is counted apart';
};

subtest 'TC-25 hand counts' => sub {
    my %h = map { ($_->{kind} => $_) } @{ rows_of("$out/handcheck.tsv") };
    is_deeply [ @{ $h{'report-findings'} }{qw(checked match verdict)} ], [6, 4, 'extractor-defect'],
        'two of six wrong: over 10 % is an extractor defect';
    is $h{'decision-placement'}{verdict}, 'ok', 'placement checked';
};

subtest 'TC-26 owner comparison' => sub {
    my %s = map { ("$_->{kind}/$_->{class}" => $_) } grep { $_->{sample} eq 'first' } @{ rows_of("$out/spotcheck.tsv") };
    is_deeply [ @{ $s{'grade/robustness'} }{qw(rated verdict)} ], [8, 'revise'], 'a class of 8 over 20 % is flagged';
    is $s{'grade/pooled'}{rated}, 1, 'a class under 8 is pooled into its kind';
    is $s{'grade/pooled'}{verdict}, 'ok', '... and not flagged on its own';
    my @d = @{ rows_of("$out/spotcheck-disagreements.tsv") };
    is scalar(@d), 3, 'every disagreement is listed';
    is_deeply [ @{ $s{'triage/claude-assessed'} }{qw(rated verdict)} ], [1, 'not-counted'],
        'a claude-rated row is counted apart';
    ok !$s{'triage/pooled'}, '... and never feeds the owner agreement';
    is scalar(grep { $_->{rater} eq 'claude' } @d), scalar(grep { $_->{kind} eq 'triage' } @d),
        'a listed disagreement names its rater';
};

subtest 'TC-26b fresh sample and owner corrections' => sub {
    my $o = scratch();
    my $d = dataset(%DS1,
        spot3 => [ ['triage', 'backlog:U1/282', 'no', 'owner'], ['triage', 'backlog:U4/285', 'yes', 'owner'] ],
        fix => [ ['grade', '282/d/c1/robustness-4', 'major', '-'],
                 ['triage', 'backlog:U1/282', 'no', '-'],
                 ['attribution', 'backlog:U4/285', '285/d/phase-only', 'robustness'],
                 ['grade', '999/d/zz/robustness-1', 'major', '-'] ]);
    run_script('derive-and-replay', "--in=$d", "--repo=$repo", "--out=$o", '--final');
    my %s = map { ("$_->{sample}/$_->{kind}/$_->{class}" => $_) } @{ rows_of("$o/spotcheck.tsv") };
    is_deeply [ @{ $s{'fresh/triage/pooled'} }{qw(rated disagreement)} ], [2, '0.5000'],
        'the fresh sample is scored apart, against the model value';
    my %o = map { ("$_->{task}/$_->{lens}-$_->{finding}" => $_) } @{ rows_of("$o/outcomes.tsv") };
    is $o{'282/robustness-4'}{grade}, 'major', 'a grade correction is used in the outcomes';
    is $o{'282/robustness-9'}{escaped}, 0, 'a triage correction to no removes the escape';
    is $o{'285/robustness-2'}{escaped}, 0, 'an attribution correction replaces the overruled finding';
    my %b = map { ("$_->{task}/$_->{seq}" => $_) } @{ rows_of("$o/bore-out.tsv") };
    is $b{'282/001'}{bore_out}, 'borne-out', '... and bore-out follows the corrected escape';
    my ($e) = read_text("$o/derive-and-replay.errors.tsv");
    like $e, qr{^judged/owner-corrections\.tsv:grade/999/d/zz/robustness-1\torphan$}m, 'a correction for no graded finding';
};

subtest 'f- review fixes: stale rows, correction order, --final' => sub {
    # A drawn finding that left the census is an orphan, not an empty graded row.
    my $o = scratch();
    my $d = dataset(%DS1, class => [ @class, $c1->('282', 'c1', 'robustness', 99) ],
                    judged => [ @judged, $j->('282', 'c1', 'robustness', 99, 'major') ]);
    run_script('derive-and-replay', "--in=$d", "--repo=$repo", "--out=$o");
    my ($e) = read_text("$o/derive-and-replay.errors.tsv");
    like $e, qr{^judged/classification\.tsv:[0-9]+\torphan$}m, 'a judged row for a finding not in the census';
    like $e, qr{^data/classification\.tsv:282\b.*\torphan$}m, '... and its drawn row';
    my %out = map { ("$_->{task}/$_->{lens}-$_->{finding}" => 1) } @{ rows_of("$o/outcomes.tsv") };
    ok !$out{'282/robustness-99'}, '... never graded';

    # An attribution row before the triage it depends on is accepted; a
    # repeated correction is a duplicate, never a silent overwrite.
    my $o2 = scratch();
    my $d2 = dataset(%DS1, fix => [ ['attribution', 'backlog:U2/283', '283/d/phase-only', 'robustness'],
                                    ['triage', 'backlog:U2/283', 'yes', '-'],
                                    ['grade', '282/d/c1/robustness-4', 'major', '-'],
                                    ['grade', '282/d/c1/robustness-4', 'minor', '-'] ]);
    run_script('derive-and-replay', "--in=$d2", "--repo=$repo", "--out=$o2");
    my ($e2) = read_text("$o2/derive-and-replay.errors.tsv");
    unlike $e2, qr{^judged/owner-corrections\.tsv:2\t}m, 'attribution checked after the triage correction';
    like $e2, qr{^judged/owner-corrections\.tsv:5\tduplicate-key$}m, 'a repeated grade correction';

    # Hand counts still pending fail --final like any other judgement.
    my $o3 = scratch();
    my $d3 = dataset(%DS1, hsample => [ @hsample, ['report-findings', 'rp/283'] ]);
    my ($c3, $t3) = run_script('derive-and-replay', "--in=$d3", "--repo=$repo", "--out=$o3", '--final');
    is $c3, 1, 'pending hand counts are fatal under --final';
    like $t3, qr/handcheck 1/, '... named';
};

subtest 'TC-27 labels' => sub {
    my ($c, $t) = run_script('derive-and-replay', "--in=$ds", "--repo=$repo", "--out=$out", '--labels');
    is $t, "label\tcount\nfix-class\t2\nsome-class\t17\n", 'labels and counts only';
};

subtest 'TC-17 judgement join' => sub {
    my @bad = (@judged[0 .. 16],
        $j->('284', 'e1', 'robustness', 1, 'minor'),          # orphan: not drawn
        $j->('282', 'c1', 'robustness', 1, 'major'),          # duplicate key
        $j->('285', 'h2', 'robustness', 1, 'huge', rework => 'new-code'));   # grade out of set
    my $bidi = $j->('286', 'u2', 'robustness', 1, 'minor', rework => 'new-code');
    $bidi->[8] = "bad\x{202E}class";
    push @bad, $bidi;
    my $o = scratch();
    my $d2 = dataset(%DS1, judged => \@bad, classes => [ map { [$_, $_] } 'some-class', 'fix-class' ]);
    my ($c, $t) = run_script('derive-and-replay', "--in=$d2", "--repo=$repo", "--out=$o");
    my ($e) = read_text("$o/derive-and-replay.errors.tsv");
    like $e, qr/\torphan$/m, 'orphan';
    like $e, qr/\tduplicate-key$/m, 'duplicate key';
    like $e, qr/\tfield-invalid:grade$/m, 'grade out of set';
    like $e, qr/\tfield-invalid:class$/m, 'a bidi character in the class label';
    my $d5 = dataset(%DS1, jesc => [ [ @{ $jesc[0] }, 'robustness' ],
                                     [ 'backlog:U4', '285', 'yes', '285', 'd', 'phase-only', 'missed', 'robustness' ],
                                     [ 'backlog:U3', '288', 'yes', '288', 'd', 'overruled:phase-only', 'x', '-' ] ]);
    run_script('derive-and-replay', "--in=$d5", "--repo=$repo", "--out=$o");
    my ($e5) = read_text("$o/derive-and-replay.errors.tsv");
    like $e5, qr{^judged/escapes\.tsv:2\tfield-invalid:should_have_caught$}m, 'should-have-caught on a named finding';
    unlike $e5, qr{^judged/escapes\.tsv:3\t}m, '... is valid on phase-only';
    like $e5, qr{^judged/escapes\.tsv:4\tfield-invalid:attributed_finding$}m, 'overruled must name a finding';
    my $d6 = dataset(%DS1, jesc => [ @jesc[1 .. 3], [ 'backlog:U1', '282', 'yes', '282', 'd', 'overruled:unindexed:security-7', 'x' ] ]);
    my $o6 = scratch();
    run_script('derive-and-replay', "--in=$d6", "--repo=$repo", "--out=$o6");
    my ($e6) = read_text("$o6/derive-and-replay.errors.tsv");
    unlike $e6 // '', qr{^judged/escapes\.tsv:}m, 'a finding the index missed is accepted when marked unindexed';
    my %s6 = map { ($_->{item} => $_) } @{ rows_of("$o6/judgement-status.tsv") };
    is $s6{'escapes-unindexed-finding'}{filled}, 1, '... and counted';
    is $s6{'escapes-overruled'}{filled}, 2, '... and still overruled';
    my $d3 = dataset(%DS1, judged => [ @judged[0 .. 16] ]);
    my ($c3, $t3) = run_script('derive-and-replay', "--in=$d3", "--repo=$repo", "--out=$o");
    is $c3, 0, 'unjudged rows are pending, not an error' or diag $t3;
    like $t3, qr/classification 2/, '... and counted';
    my ($c4, $t4) = run_script('derive-and-replay', "--in=$d3", "--repo=$repo", "--out=$o", '--final');
    is $c4, 1, 'pending is fatal under --final';
    like $t4, qr/pending judgement under --final/, '... named';
};

# --- DS2: rates and the replay -----------------------------------------------
my (@r2, @f2, @c2, @j2);
my $rob = sub { my ($t, $k, $i, $n) = @_; push @f2, finding_row($t, 'd', $k, $i, 'robustness', $_) for 1 .. $n };
push @r2, round_row('299', 'd', 'p1', 1, 'E2', epoch => $E2), round_row('299', 'd', 'p2', 2, 'E2', epoch => $E2,
                                                                       states => 'robustness=no_findings');
push @r2, round_row('300', 'd', 'q1', 1, 'E2', epoch => $E2), round_row('300', 'd', 'q2', 2, 'E2', epoch => $E2),
          round_row('300', 'd', 'q3', 3, 'E2', epoch => $E2, states => 'robustness=no_findings');
push @r2, round_row('301', 'd', 's1', 1, 'E2', epoch => $E2, states => 'robustness=capture-absent');
push @r2, round_row('303', 'd', 't1', 1, 'E4', epoch => $E4), round_row('303', 'd', 't2', 2, 'E4', epoch => $E4);
$rob->('299', 'p1', 1, 1);
$rob->('300', 'q1', 1, 29);
$rob->('300', 'q2', 2, 5);
$rob->('303', 't1', 1, 10);
push @f2, finding_row('303', 'd', 't2', 2, 'security', 1);
for my $n (1 .. 10) { push @c2, $c1->('300', 'q1', 'robustness', $n); push @j2, $j->('300', 'q1', 'robustness', $n, $n <= 2 ? 'major' : 'minor') }
push @c2, $c1->('300', 'q1', 'robustness', 11, 'decision', 'decision');
push @j2, $j->('300', 'q1', 'robustness', 11, 'major');
for my $n (1 .. 10) { push @c2, $c1->('303', 't1', 'robustness', $n); push @j2, $j->('303', 't1', 'robustness', $n, $n <= 8 ? 'major' : 'minor') }
for my $n (1 .. 5) { push @c2, $c1->('300', 'q2', 'robustness', $n); push @j2, $j->('300', 'q2', 'robustness', $n, 'minor', rework => 'new-code') }
my $ds2 = dataset(rounds => \@r2, finds => \@f2, class => \@c2, judged => \@j2);
my $out2 = scratch();
($code, $text) = run_script('derive-and-replay', "--in=$ds2", "--repo=$repo", "--out=$out2", '--final');
is $code, 0, 'derive on DS2' or diag $text;

sub wilson {
    my ($p, $n) = @_;
    my $z = 1.96;
    my $d = 1 + $z * $z / $n;
    my $c = ($p + $z * $z / (2 * $n)) / $d;
    my $h = $z * sqrt($p * (1 - $p) / $n + $z * $z / (4 * $n * $n)) / $d;
    return ($c - $h, $c + $h);
}
my ($lo, $hi) = wilson(0.35, 16);

subtest 'TC-19 rates' => sub {
    my %r = map { ("$_->{scope} $_->{group} $_->{measure}" => $_) } @{ rows_of("$out2/rates.tsv") };
    my $m = $r{'lens-band robustness/1 major'};
    is_deeply [ @$m{qw(n n_eff rate status)} ], [20, '16.0000', '0.3500', 'ok'],
        '(30 × 0.2 + 10 × 0.8) / 40, Kish n = 40² / (30²/10 + 10²/10); the decision row is excluded';
    is_deeply [ @$m{qw(lo hi)} ], [ sprintf('%.4f', $lo), sprintf('%.4f', $hi) ], 'Wilson 95 % on the Kish n';
    is $r{'lens-band robustness/2 major'}{status}, 'insufficient', 'a pooled cell under 10 is insufficient';
};

subtest 'TC-20 stopping rules' => sub {
    my %r = map { ("$_->{rule} $_->{param} $_->{p_end}" => $_) } @{ rows_of("$out2/replay.tsv") };
    my $f1 = $r{'fixed-count 1 point'};
    is_deeply [ @$f1{qw(phases_observed rounds_saved findings_missed security_missed)} ], [4, 4, 6, 1],
        'fixed count 1: all four stop, 1+2+0+1 rounds and 0+5+0+1 findings saved, one security miss';
    my $k0 = $r{'remaining-count 0 point'};
    is_deeply [ @$k0{qw(phases_observed phases_censored undeterminable)} ], [2, 2, 1],
        'remaining count 0: 299 and 300 stop at their empty rounds; capture-absent is undeterminable';
    my $risk = $r{'remaining-risk 0.6 point'};
    is_deeply [ @$risk{qw(phases_observed rounds_saved basis)} ], [1, 1, 'modelled'],
        '0.65^1 >= 0.6 stops 299 after round 1; 300 meets an insufficient p';
    is $risk->{undeterminable}, 2, '... insufficient p and capture-absent are undeterminable';
    is $r{'remaining-risk 0.8 point'}{rounds_saved}, 0, 'at 0.8, 0.65 does not stop; the empty round does';
    my $risk_lo = $r{'remaining-risk 0.8 lo'};
    is $risk_lo->{rounds_saved}, (1 - $lo) >= 0.8 ? 1 : 0, 'the interval end changes the answer: (1 - lo)^1 vs 0.8';
    ok !grep({ $r{$_}{phases_observed} } grep { /\Arework-share/ } keys %r), 'rework share never stops after round 1';
    my %e = map { ("$_->{band} $_->{lens}" => $_->{weight}) } @{ rows_of("$out2/rule-equivalence.tsv") };
    is $e{'1 robustness'}, sprintf('%.4f', -log(0.65)), 'as a count rule: weight -ln(1 - p)';
    is $e{'1 threshold theta=0.6'}, sprintf('%.4f', -log(0.6)), '... against -ln(theta)';
};

subtest 'f- round 2: estimated majors over an insufficient rate' => sub {
    # 298 stops after round 1 under remaining-risk 0.6 (0.65 >= 0.6); its round 2
    # has robustness findings in band 2, whose rate is insufficient.
    my @r = (@r2, round_row('298', 'd', 'm1', 1, 'E2', epoch => $E2), round_row('298', 'd', 'm2', 2, 'E2', epoch => $E2));
    my @f = (@f2, finding_row('298', 'd', 'm1', 1, 'robustness', 1),
             map { finding_row('298', 'd', 'm2', 2, 'robustness', $_) } 1 .. 2);
    my $o = scratch();
    my $d = dataset(rounds => \@r, finds => \@f, class => \@c2, judged => \@j2);
    my ($c, $t) = run_script('derive-and-replay', "--in=$d", "--repo=$repo", "--out=$o", '--final');
    is $c, 0, 'derive' or diag $t;
    my %r = map { ("$_->{rule} $_->{param} $_->{p_end}" => $_) } @{ rows_of("$o/replay.tsv") };
    is $r{'remaining-risk 0.6 point'}{rounds_saved}, 2, 'both 298 and 299 stop after round 1';
    is $r{'remaining-risk 0.6 point'}{est_majors_missed}, 'n/a', '... and a missed round with an insufficient rate gives n/a';
};

subtest 'f- round 2: escape blame and --labels threshold' => sub {
    my $o = scratch();
    my $d = dataset(%DS1, jesc => [ @jesc[1 .. 3], ['backlog:U1', '282', 'yes', '283', 'd', 'phase-only', 'x', 'robustness'] ]);
    run_script('derive-and-replay', "--in=$d", "--repo=$repo", "--out=$o");
    my ($e) = read_text("$o/derive-and-replay.errors.tsv");
    like $e, qr{^judged/escapes\.tsv:5\tfield-invalid:attributed_task$}m, 'a judged escape blames its own candidate only';
    my $o2 = scratch();
    my $d2 = dataset(%DS1, judged => [ map { my @r = @$_; $r[5] = 'huge'; \@r } @judged ]);
    my ($c2, $t2) = run_script('derive-and-replay', "--in=$d2", "--repo=$repo", "--out=$o2", '--labels');
    is $c2, 1, '--labels fails on a systematic error';
    like $t2, qr/systematic failure: field-invalid:grade/, '... named';
};

subtest 'reproducible output' => sub {
    my $o2 = scratch();
    run_script('derive-and-replay', "--in=$ds", "--repo=$repo", "--out=$o2", '--final');
    for my $name (qw(outcomes.tsv outcome-table.tsv rates.tsv replay.tsv bore-out.tsv cost.tsv eras.tsv)) {
        is((read_text("$o2/$name"))[0], (read_text("$out/$name"))[0], "$name byte for byte");
    }
    my (undef, $m1) = run_script('derive-and-replay', "--in=$ds", "--repo=$repo", "--out=$o2", '--final', '--markdown');
    my (undef, $m2) = run_script('derive-and-replay', "--in=$ds", "--repo=$repo", "--out=$o2", '--final', '--markdown');
    is $m1, $m2, '--markdown byte for byte';
};

done_testing;
