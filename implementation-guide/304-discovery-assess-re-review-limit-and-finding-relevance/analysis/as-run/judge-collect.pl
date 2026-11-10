#!/usr/bin/env perl
# judge-collect.pl <judge-dir> <analysis-dir> <transcript-dir>: collect the
# escape-triage and disposition judges' replies and write judged/escapes.tsv
# and judged/dispositions.tsv. A judge that called any tool but a Read of its
# own packet, or a reply with a bad line, unknown id, repeated id or missing id,
# leaves its batch uncollected (reported, exit 1). Nothing is retyped.
use strict;
use warnings;
use utf8;
use JSON::PP;
my ($jd, $an, $tdir) = @ARGV;
binmode STDOUT, ':encoding(UTF-8)';
sub lines { open my $f, '<:encoding(UTF-8)', $_[0] or die "open $_[0]: $!"; my @l = <$f>; chomp @l; @l }

my %key;    # id -> [kind, key cells]
for (lines("$jd/keys.tsv")) { my ($id, $kind, @k) = split /\t/; $key{$id} = [ $kind, @k ] }
my %VALID = (
    escape      => qr/\A(?:yes|no|unclear \([a-z][a-z0-9 -]{0,39}\))\z/,
    disposition => qr/\A(?:applied|declined|deferred|backlog|raised|unrecorded)\z/,
);
my $json = JSON::PP->new;
my (%val, @inject, $fail);
for (lines("$jd/batches.tsv")) {
    my ($b, $agent) = split /\t/;
    my $path = "$tdir/agent-$agent.jsonl";
    unless (-e $path) { print "$b: no transcript\n"; $fail = 1; next }
    my $packet = "$jd/$b.txt";
    my %ids = map { ($_ => 1) } lines("$jd/$b.ids");
    my (@tools, @hb, %models);
    for my $l (lines($path)) {
        my $e = eval { $json->decode($l) } or next;
        next unless ($e->{type} // '') eq 'assistant';
        $models{ $e->{message}{model} }++ if defined $e->{message}{model};
        for my $p (grep { ref $_ eq 'HASH' && ($_->{type} // '') eq 'tool_use' } @{ $e->{message}{content} || [] }) {
            if ($p->{name} eq 'SubagentHandback') { push @hb, $p->{input}{message} }
            elsif ($p->{name} eq 'Read' && ($p->{input}{file_path} // '') eq $packet) { }
            else { push @tools, $p->{name} }
        }
    }
    if (@tools) { print "$b: SECURITY: used tools: ", join(', ', sort keys %{{ map { $_ => 1 } @tools }}), "\n"; $fail = 1; next }
    unless (@hb == 1) { print "$b: expected one hand-back, found ", scalar @hb, "\n"; $fail = 1; next }
    my $kind = $b =~ /\Aesc/ ? 'escape' : 'disposition';
    my (%got, @inj, $bad);
    for my $l (split /\n/, $hb[0]) {
        $l =~ s/\s+\z//;
        next if $l eq '' || $l =~ /\A```\z/;
        my @c = map { s/\A\s+|\s+\z//gr } split /\|/, $l, -1;
        if (@c != 2 || !$ids{ $c[0] }) { $bad = "bad line: id " . ($c[0] =~ /\A[a-z][0-9]{3}\z/ ? $c[0] : '?'); last }
        if ($got{ $c[0] } || grep { $_ eq $c[0] } @inj) { $bad = "repeated id $c[0]"; last }
        if ($c[1] eq 'injection-like') { push @inj, $c[0]; next }
        unless ($c[1] =~ $VALID{$kind}) { $bad = "bad value for $c[0]"; last }
        $got{ $c[0] } = $c[1];
    }
    my %inj = map { ($_ => 1) } @inj;
    my @missing = grep { !exists $got{$_} && !$inj{$_} } sort keys %ids;
    if ($bad || @missing) { print "$b: rejected (", $bad // "missing @missing", ")\n"; $fail = 1; next }
    print "$b: ", scalar(keys %got), " answers, ", scalar(@inj), " injection-like, model ", join(',', sort keys %models), "\n";
    %val = (%val, %got);
    push @inject, @inj;
}
print "injection-like: @inject\n" if @inject;
exit 1 if $fail;

my (@esc, @disp);
for my $id (sort keys %val) {
    my ($kind, @k) = @{ $key{$id} };
    if ($kind eq 'escape') { push @esc, join "\t", @k, $val{$id}, '-', '-', '-', '-', '-' }
    else                   { push @disp, join "\t", @k, $val{$id} }
}
# A later wave adds to the judged files; it never rewrites an earlier wave's rows.
if (@esc) {
    open my $e, '>:encoding(UTF-8)', "$an/judged/escapes.tsv" or die $!;
    print $e join("\t", qw(backlog_uid_or_task candidate_task triage attributed_task attributed_phase attributed_finding rule_note should_have_caught)), "\n", map { "$_\n" } sort @esc;
    close $e;
}
if (-s "$an/judged/dispositions.tsv") {
    my @old = lines("$an/judged/dispositions.tsv");
    shift @old;
    my %new = map { (join("\t", (split /\t/)[0 .. 4]) => 1) } @disp;
    for (@old) { die "re-judged: $_\n" if $new{ join "\t", (split /\t/)[0 .. 4] } }
    push @disp, @old;
}
open my $d, '>:encoding(UTF-8)', "$an/judged/dispositions.tsv" or die $!;
print $d join("\t", qw(task phase run_key lens finding disposition)), "\n", map { "$_\n" } sort @disp;
close $d;
printf "wrote %d escape rows, %d disposition rows\n", scalar @esc, scalar @disp;
