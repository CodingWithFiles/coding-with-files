#!/usr/bin/env perl
# TC-13 Pass 1 and decision-set draw (c- D4). Synthetic TSVs only.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use CWF::IO qw(read_text);
use T304 qw(scratch run_script write_tsv rows_of @RCOLS @FCOLS @DCOLS round_row finding_row decision_row);

my $in = scratch();
mkdir "$in/data";
my (@r, @f, @d);
# 300/d: rounds 1-4, E2. Round 1 has 7 security findings (a cell over 5) and an
# uncounted row; round 3 holds the disagreement's next round.
for my $i (1 .. 4) { push @r, round_row('300', 'd', "k$i", $i, 'E2') }
push @f, finding_row('300', 'd', 'k1', 1, 'security', $_) for 1 .. 7;
push @f, finding_row('300', 'd', 'k1', 1, 'robustness', 'uncounted', 'uncounted:no-verdict');
push @f, finding_row('300', 'd', 'k2', 2, 'robustness', $_) for 1 .. 3;
push @f, finding_row('300', 'd', 'k3', 3, 'robustness', $_) for 1 .. 8;
push @f, finding_row('300', 'd', 'k3', 3, 'security', 1);
push @f, finding_row('300', 'd', 'k4', 4, 'security', 1);
# 301/d: an inferred placement, and decisions that draw nothing.
for my $i (1 .. 3) { push @r, round_row('301', 'd', "m$i", $i, 'E2', limit => 2) }
push @f, finding_row('301', 'd', "m$_", $_, 'improvements', 1) for 1 .. 3;
push @d, decision_row('300', 'd', '001', 'k2', 're-review', 'waive', 2, 'run-key');
push @d, decision_row('301', 'd', '001', '-', 're-review', 'waive', 2, 'inferred');
push @d, decision_row('301', 'd', '002', 'm1', 're-review', 're-review', 1, 'run-key');   # agreement
push @d, decision_row('300', 'd', '002', 'k1', 're-review', 'not found', 1, 'run-key');
push @d, decision_row('300', 'd', '003', 'k1', 're-review', 'no-recommendation', 1, 'run-key');
push @d, decision_row('300', 'd', '004', 'k4', 're-review', 'waive', 4, 'run-key');         # no next round
write_tsv($in, 'data/rounds.tsv', \@RCOLS, @r);
write_tsv($in, 'data/findings.tsv', \@FCOLS, @f);
write_tsv($in, 'data/decisions.tsv', \@DCOLS, @d);

my ($o1, $o2) = (scratch(), scratch());
my ($c1, $t1) = run_script('draw-sample', "--in=$in/data", "--out=$o1");
my ($c2) = run_script('draw-sample', "--in=$in/data", "--out=$o2");
is_deeply [$c1, $c2], [0, 0], 'exits 0' or diag $t1;
is((read_text("$o1/classification.tsv"))[0], (read_text("$o2/classification.tsv"))[0], 'same draw twice');

my @c = @{ rows_of("$o1/classification.tsv") };
my %by = map { ("$_->{task}/$_->{run_key}/$_->{lens}-$_->{finding}" => $_) } @c;
is scalar(grep { $_->{stratum} eq 'E2:1:security' && $_->{pass} eq '1' } @c), 5, 'a cell over 5 gives 5';
is scalar(grep { $_->{stratum} eq 'E2:2:robustness' && $_->{pass} eq '1' } @c), 3, 'a cell under 5 gives all';
ok !grep({ $_->{finding} eq 'uncounted' } @c), 'uncounted rows are never drawn';
is scalar(grep { $_->{run_key} eq 'k3' } @c), 9, "the disagreement's next round in full";
is scalar(grep { $_->{run_key} eq 'k3' && $_->{tags} =~ /\bdecision\b/ } @c), 9, '... each tagged';
my @both = grep { $_->{run_key} eq 'k3' && $_->{pass} eq '1' } @c;
ok @both >= 5, 'findings in both sets appear once with pass 1';
is_deeply [ map { $_->{tags} } @both ], [ ('decision') x @both ], '... and the decision tag';
is $by{'301/m3/improvements-1'}{tags}, 'decision,inferred', 'an inferred placement is drawn and tagged';
is $by{'301/m2/improvements-1'}{tags}, '-', 'an agreement draws nothing (m2 is in Pass 1 only)';
my %keys;
$keys{"$_->{task}/$_->{run_key}/$_->{lens}-$_->{finding}"}++ for @c;
ok !grep({ $_ > 1 } values %keys), 'no finding twice';
like $t1, qr/decision set: 2 disagreements drawn, 1 with no next round/, 'unplaceable counted';

done_testing;
