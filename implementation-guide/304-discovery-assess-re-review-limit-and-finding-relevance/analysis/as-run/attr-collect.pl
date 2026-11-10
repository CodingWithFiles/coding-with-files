#!/usr/bin/env perl
# attr-collect.pl <judge-dir> <analysis-dir> <transcript-dir>: collect the D10
# attribution judges' replies into judged/escapes.tsv's attributed_* and
# rule_note cells for the `yes` rows. Judges may read the repo; any tool that
# can write (Edit, Write, NotebookEdit) is refused, and Bash commands are
# listed for review. A bad line, unknown, repeated or missing id, a task other
# than the candidate, or a finding not in that phase rejects the batch.
use strict;
use warnings;
use utf8;
use JSON::PP;
my ($jd, $an, $tdir) = @ARGV;
binmode STDOUT, ':encoding(UTF-8)';
sub lines { open my $f, '<:encoding(UTF-8)', $_[0] or die "open $_[0]: $!"; my @l = <$f>; chomp @l; @l }
sub tsv { my @l = lines($_[0]); my @h = split /\t/, shift @l; map { my %r; @r{@h} = split /\t/, $_, -1; \%r } @l }

my $pfx = $ARGV[3] // 'attr';
my %key = map { my ($id, $e, $t) = split /\t/; ($id => [ $e, $t ]) } lines("$jd/$pfx-keys.tsv");
my %phase_finding = map { ("$_->{task}\t$_->{phase}\t$_->{lens}-$_->{finding}" => 1) } tsv("$an/data/findings.tsv");
my $json = JSON::PP->new;
my (%val, $fail, @bash, @unindexed, @longnote);
for (lines("$jd/$pfx-batches.tsv")) {
    my ($b, $agent) = split /\t/;
    my $path = "$tdir/agent-$agent.jsonl";
    unless (-e $path) { print "$b: no transcript\n"; $fail = 1; next }
    my %ids = map { ($_ => 1) } lines("$jd/$b.ids");
    my (@writes, @hb);
    for my $l (lines($path)) {
        my $e = eval { $json->decode($l) } or next;
        next unless ($e->{type} // '') eq 'assistant';
        for my $p (grep { ref $_ eq 'HASH' && ($_->{type} // '') eq 'tool_use' } @{ $e->{message}{content} || [] }) {
            if ($p->{name} eq 'SubagentHandback') { push @hb, $p->{input}{message} }
            elsif ($p->{name} =~ /\A(?:Edit|Write|NotebookEdit)\z/) { push @writes, $p->{name} }
            elsif ($p->{name} eq 'Bash') { push @bash, "$b\t" . ($p->{input}{command} // '') }
        }
    }
    if (@writes) { print "$b: SECURITY: write tools: @writes\n"; $fail = 1; next }
    unless (@hb == 1) { print "$b: expected one hand-back, found ", scalar @hb, "\n"; $fail = 1; next }
    my (%got, $bad);
    for my $l (split /\n/, $hb[0]) {
        $l =~ s/\s+\z//;
        next if $l eq '' || $l =~ /\A```\z/ || $l !~ /\|/;    # a judge's trailing prose notes
        my @c = map { s/\A\s+|\s+\z//gr } split /\|/, $l, -1;
        my ($id, $t, $p, $f, $shc, $note) = @c;
        if (@c != 6 || !$ids{$id}) { $bad = 'bad line'; last }
        if ($got{$id}) { $bad = "repeated id $id"; last }
        my $cand = $key{$id}[1];
        if ($p eq 'unattributable') {
            unless ($t eq '-' && $f eq '-') { $bad = "$id: unattributable with task or finding"; last }
        } elsif ($p =~ /\A[bcdfg]\z/) {
            unless ($t eq $cand) { $bad = "$id: task $t is not the candidate"; last }
            my $named = $f =~ s/\Aoverruled://r;
            unless ($f eq 'phase-only' || $phase_finding{"$t\t$p\t$named"}) {
                unless ($named =~ /\A[a-z-]+-\d+\z/) { $bad = "$id: finding $f"; last }
                push @unindexed, "$id\t$t\t$p\t$f";
                # The report exists but the index missed it: kept, and marked so.
                $f = ($f =~ /\Aoverruled:/ ? 'overruled:' : '') . "unindexed:$named";
            }
        } else { $bad = "$id: phase"; last }
        my $lens_ok = $shc =~ /\A(?:best-practice|improvements|misalignment|robustness|security)\z/;
        unless ($f eq 'phase-only' ? $lens_ok : $shc eq '-') { $bad = "$id: should-have-caught"; last }
        if ($note eq '' || length $note > 200 || $note =~ /[`\t]/) { $bad = "$id: note"; last }
        push @longnote, "$id\t" . length $note if length $note > 120;
        $got{$id} = [ $t, $p, $f, $note, $shc ];
    }
    my @missing = grep { !$got{$_} } sort keys %ids;
    if ($bad || @missing) { print "$b: rejected (", $bad // "missing @missing", ")\n"; $fail = 1; next }
    print "$b: ", scalar(keys %got), " attributions\n";
    %val = (%val, %got);
}
print "bash\t$_\n" for @bash;
print "unindexed\t$_\n" for @unindexed;
print "longnote\t$_\n" for @longnote;
exit 1 if $fail;
exit 3 if ($ENV{DRY} // '') eq '1';

my %by = map { ("$key{$_}[0]\t$key{$_}[1]" => $val{$_}) } keys %val;
my @h = qw(backlog_uid_or_task candidate_task triage attributed_task attributed_phase attributed_finding rule_note
           should_have_caught);
my @rows;
for my $r (tsv("$an/judged/escapes.tsv")) {
    my $v = $by{"$r->{backlog_uid_or_task}\t$r->{candidate_task}"};
    @$r{qw(attributed_task attributed_phase attributed_finding rule_note should_have_caught)} = @$v if $v;
    $r->{should_have_caught} //= '-';
    push @rows, join "\t", @$r{@h};
}
open my $o, '>:encoding(UTF-8)', "$an/judged/escapes.tsv" or die $!;
print $o join("\t", @h), "\n", map { "$_\n" } @rows;
close $o;
printf "wrote %d attributions into %d escape rows\n", scalar keys %by, scalar @rows;
