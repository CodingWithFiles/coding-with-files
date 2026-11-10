#!/usr/bin/env perl
# owner3-workbook.pl <analysis-dir> <out-dir>: the fresh-sample (D11, rubric
# v3.1) owner workbook. For each judged/spotcheck-v3.tsv item it shows what the
# v3 judge saw, never the judge's value.
use strict;
use warnings;
use utf8;
my ($an, $out) = @ARGV;
my $J = '<scratch>/task-304/judge3';
sub lines { open my $f, '<:encoding(UTF-8)', $_[0] or die "open $_[0]: $!"; my @l = <$f>; chomp @l; @l }
sub spew  { open my $f, '>:encoding(UTF-8)', $_[0] or die "open $_[0]: $!"; print $f $_[1]; close $f }
sub tsv { my @l = lines($_[0]); my @h = split /\t/, shift @l; map { my %r; @r{@h} = split /\t/, $_, -1; \%r } @l }

my %by_kind;
push @{ $by_kind{ $_->{kind} } }, $_->{key} for tsv("$an/judged/spotcheck-v3.tsv");

# Entry text, once per entry, from the triage packets.
my (%entry, $ce);
for my $p (sort glob "$J/esc-*.txt") {
    for (lines($p)) {
        if (/\A========== entry (\S+)\z/) { $ce = $1; next }
        next unless defined $ce;
        next if /\A-- id e\d{3}:/;
        $entry{$ce} .= "$_\n" if /\S/;
    }
    undef $ce;
}
# Attribution packet blocks; a rule-7 (attr7) block supersedes the first one.
my %block;
for my $p ((sort glob "$J/attr-*.txt"), (sort glob "$J/attr7-*.txt")) {
    my $cur;
    for (lines($p)) {
        if (/\A========== id ([ab]\d{3}): entry (\S+), candidate task (\S+)\z/) { $cur = "$2/$3"; $block{$cur} = ''; next }
        $block{$cur} .= "$_\n" if defined $cur && /\S/;
    }
}
my %rules = (
    triage      => "Give each item: yes, no, or unclear (<reason>). Rules: analysis/rubric.md, Escape triage (v3).",
    attribution => "Give each item: <phase>/<lens-n>, <phase>/overruled:<lens-n>, <phase>/phase-only (should have been caught by: <lens>), or unattributable. Rules: analysis/rubric.md, Escape attribution (v3, rule 7 v3.1).",
);
for my $kind (qw(triage attribution)) {
    my $t = "# Owner rating (fresh sample): $kind\n\n$rules{$kind}\n";
    for my $key (@{ $by_kind{$kind} || [] }) {
        my ($e, $c) = $key =~ m{\A(.+)/([^/]+)\z};
        my $body = $kind eq 'triage' ? ($entry{$e} // "(entry text unavailable)\n") . "-- candidate task $c\n"
                                     : $block{$key} // "(packet not found)\n";
        $t .= "\n---\n\n## $key\n\nRating: \n\n```text\n$body```\n";
    }
    spew("$out/$kind.md", $t);
}
print "workbook: $out\n";
