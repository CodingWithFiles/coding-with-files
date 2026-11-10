#!/usr/bin/env perl
# v4-compare.pl <judge-dir> <analysis-dir> <transcript-dir>: parse the v4 test
# judges' hand-backs and compare them with the owner's ratings in
# judged/owner-corrections.tsv. Writes nothing in the repo. A judge that used a
# write tool, or a reply with a bad, repeated or missing id, is reported and
# its batch not scored.
use strict;
use warnings;
use utf8;
use JSON::PP;
my ($jd, $an, $tdir) = @ARGV;
binmode STDOUT, ':encoding(UTF-8)';
sub lines { open my $f, '<:encoding(UTF-8)', $_[0] or die "open $_[0]: $!"; my @l = <$f>; chomp @l; @l }
sub tsv { my @l = lines($_[0]); my @h = split /\t/, shift @l; map { my %r; @r{@h} = split /\t/, $_, -1; \%r } @l }

my %owner = map { ("$_->{kind}\t$_->{key}" => $_->{value}) } grep { $_->{kind} ne 'grade' } tsv("$an/judged/owner-corrections.tsv");
my %key;
for my $p (qw(v4t v4a)) { for (lines("$jd/$p-keys.tsv")) { my ($id, $e, $c) = split /\t/; $key{$id} = "$e/$c" } }
my $json = JSON::PP->new;
my (%got, @bad);
for (lines("$jd/batches.tsv")) {
    my ($b, $agent) = split /\t/;
    my $path = "$tdir/agent-$agent.jsonl";
    unless (-e $path) { push @bad, "$b: no transcript"; next }
    my %ids = map { ($_ => 1) } lines("$jd/$b.ids");
    my (@writes, @hb);
    for my $l (lines($path)) {
        my $e = eval { $json->decode($l) } or next;
        next unless ($e->{type} // '') eq 'assistant';
        for my $p (grep { ref $_ eq 'HASH' && ($_->{type} // '') eq 'tool_use' } @{ $e->{message}{content} || [] }) {
            if ($p->{name} eq 'SubagentHandback') { push @hb, $p->{input}{message} }
            elsif ($p->{name} =~ /\A(?:Edit|Write|NotebookEdit)\z/) { push @writes, $p->{name} }
            elsif (($p->{input}{file_path} // $p->{input}{path} // '') =~ m{/analysis/(?:judged|data)/|/task-304/(?!judge4/v4)}) {
                push @writes, "read-outside:" . ($p->{input}{file_path} // $p->{input}{path}) }
            elsif ($p->{name} eq 'Bash' && ($p->{input}{command} // '') =~ m{analysis/(?:judged|data)|task-304/(?!judge4/v4)}) {
                push @writes, "bash-outside:$p->{input}{command}" }
        }
    }
    if (@writes) { push @bad, "$b: SECURITY/BLINDNESS: @writes"; next }
    unless (@hb == 1) { push @bad, "$b: expected one hand-back, found " . scalar @hb; next }
    my (%here, $err);
    for my $l (split /\n/, $hb[0]) {
        next if $l !~ /\|/;
        my @c = map { s/\A\s+|\s+\z//gr } split /\|/, $l, -1;
        my $id = $c[0];
        unless ($ids{$id}) { $err = "unknown id $id"; last }
        if ($here{$id}) { $err = "repeated id $id"; last }
        $here{$id} = $b =~ /\Av4t/ ? $c[1] : "$c[1]/$c[2]/$c[3]";
    }
    my @missing = grep { !$here{$_} } sort keys %ids;
    if ($err || @missing) { push @bad, "$b: rejected (" . ($err // "missing @missing") . ")"; next }
    %got = (%got, %here);
}
print "$_\n" for @bad;

my $norm = sub { my $v = lc shift; $v =~ s/unindexed://g; $v =~ s{\A-/unattributable/-\z}{unattributable}; $v };
my (%n, %agree, %phase_agree, @diff);
for my $id (sort keys %got) {
    my $kind = $id =~ /\At/ ? 'triage' : 'attribution';
    my $o = $owner{"$kind\t$key{$id}"} // next;
    my ($m, $ov) = ($norm->($got{$id}), $norm->($o));
    if ($kind eq 'triage') { s/ .*// for $m, $ov }
    $n{$kind}++;
    if ($m eq $ov) { $agree{$kind}++ } else { push @diff, "$kind\t$key{$id}\tjudge=$m\towner=$ov" }
    if ($kind eq 'attribution') {
        my ($mp) = $m eq 'unattributable' ? ('-') : (split m{/}, $m)[1];
        my ($op) = $ov eq 'unattributable' ? ('-') : (split m{/}, $ov)[1];
        $phase_agree{attribution}++ if $mp eq $op;
    }
}
printf "%s: %d of %d agree (%.0f%%)%s\n", $_, $agree{$_} // 0, $n{$_}, 100 * ($agree{$_} // 0) / $n{$_},
    $_ eq 'attribution' ? sprintf('; phase only: %d of %d', $phase_agree{attribution} // 0, $n{$_}) : ''
    for grep { $n{$_} } qw(triage attribution);
print "$_\n" for @diff;
