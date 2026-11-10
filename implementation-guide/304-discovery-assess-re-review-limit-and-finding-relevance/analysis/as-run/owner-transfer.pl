#!/usr/bin/env perl
# owner-transfer.pl: copy the owner's `Rating:` lines from the workbook into
# analysis/judged/spotcheck.tsv, in the form derive-and-replay compares.
# Checks every value against its kind's set; writes nothing if any is invalid.
use strict;
use warnings;
use utf8;
binmode STDOUT, ':encoding(UTF-8)';
my $W  = '<scratch>/task-304/owner';
my $TSV = '<repo>/implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/analysis/judged/spotcheck.tsv';
sub lines { open my $f, '<:encoding(UTF-8)', $_[0] or die "open $_[0]: $!"; my @l = <$f>; chomp @l; @l }

my %SET = (
    grade       => qr/\A(?:invalid|minor|major|ungradeable)\z/,
    rework      => qr/\A(?:new-code|old-code|oscillation|undeterminable)\z/,
    disposition => qr/\A(?:applied|declined|deferred|backlog|raised|unrecorded)\z/,
    triage      => qr/\A(?:yes|no|unclear)\z/,
    'bore-out'  => qr/\A(?:borne-out|not-borne-out|undeterminable)\z/,
);
my (%rating, %rater, @bad, $blank);
for my $kind (qw(grade rework disposition triage attribution bore-out)) {
    my ($key, $last);
    for (lines("$W/$kind.md")) {
        if (/\A## (\S+)\s*\z/) { $key = $1; undef $last; next }
        # A `Rater: claude` line under a rating marks it as the model's call.
        if (defined $last && /\ARater:\s*(\S+)\s*\z/) {
            $1 eq 'claude' ? ($rater{$last} = 'claude') : push @bad, "$last: rater '$1'";
            undef $last;
            next;
        }
        next unless defined $key && /\ARating:\s*(.*?)\s*\z/;
        my $v = lc $1;
        undef $key, $blank++, next if $v eq '';
        $v =~ s/\s*\(.*\)\z//;    # a reason in brackets is not compared
        my $k = $key;
        undef $key;
        if ($kind eq 'attribution') {
            my ($cand) = $k =~ m{/([^/]+)\z};
            if ($v eq 'unattributable') { $v = '-/unattributable/-' }
            elsif ($v =~ m{\A([bcdfg])/(phase-only|(?:overruled:)?[a-z-]+-\d+)\z}) { $v = "$cand/$1/$2" }
            else { push @bad, "$kind $k: '$v'"; next }
        } elsif ($v !~ $SET{$kind}) { push @bad, "$kind $k: '$v'"; next }
        $rating{"$kind\t$k"} = $v;
        $last = "$kind\t$k";
    }
}
if (@bad) { print "not written; fix these values:\n", map { "  $_\n" } @bad; exit 1 }
my @l = lines($TSV);
shift @l;
my ($n, $nc, @out) = (0, 0);
for (@l) {
    my ($kind, $key) = split /\t/;
    my $v = $rating{"$kind\t$key"} // '';
    my $who = !length $v ? '' : $rater{"$kind\t$key"} // 'owner';
    $n++ if length $v;
    $nc++ if $who eq 'claude';
    push @out, "$kind\t$key\t$v\t$who";
}
open my $o, '>:encoding(UTF-8)', $TSV or die "write $TSV: $!";
print $o "kind\tkey\trating\trater\n", map { "$_\n" } @out;
close $o;
printf "spotcheck.tsv: %d of %d rated (%d by the owner, %d by claude), %d still blank\n",
    $n, scalar @out, $n - $nc, $nc, scalar(@out) - $n;
