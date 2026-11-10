#!/usr/bin/env perl
# owner-workbook.pl <analysis-dir> <out-dir>: the D11 owner blind-rating
# workbook. For each judged/spotcheck.tsv item it shows what the model saw
# (D14), never the model's value. Ratings go in judged/spotcheck.tsv.
use strict;
use warnings;
use utf8;
use File::Spec;
my ($an, $out) = @ARGV;
my $repo = File::Spec->rel2abs("$an/../../..");
unshift @INC, "$an/lib", "$repo/.cwf/lib";
require Analysis; Analysis->import(qw(read_tsv packet_id));
require Report;   Report->import(qw(parse_report));
my $S = '<scratch>/task-304';
sub lines { open my $f, '<:encoding(UTF-8)', $_[0] or die "open $_[0]: $!"; my @l = <$f>; chomp @l; @l }
sub slurp { open my $f, '<:encoding(UTF-8)', $_[0] or die "open $_[0]: $!"; local $/; <$f> }
sub spew  { open my $f, '>:encoding(UTF-8)', $_[0] or die "open $_[0]: $!"; print $f $_[1]; close $f }

my @items = @{ read_tsv("$an/judged/spotcheck.tsv") };
my %by_kind;
push @{ $by_kind{ $_->{kind} } }, $_->{key} for @items;

# --- Grade and rework: the packet block, from the latest packet holding the id.
my (%block, %exhibit_of);
for my $p (sort glob "$S/packets/[gr]*.txt") {
    my ($b) = $p =~ m{/([gr]\d+-\d+)\.txt\z};
    my $kind = $b =~ /\Ag/ ? 'grade' : 'rework';
    my ($cur, %ex, @here);
    for (lines($p)) {
        if (/\A========== packet ([0-9a-f]{16}) ==========\z/) { $cur = $1; push @here, $cur; $block{$kind}{$cur} = ''; next }
        if (/\A========== exhibit (E\d+): (\S+) ==========\z/) { $ex{$1} = $2; undef $cur; next }
        $block{$kind}{$cur} .= "$_\n" if defined $cur;
    }
    # Exhibit numbers are per packet file: map only this file's ids.
    for my $id (@here) { $exhibit_of{$kind}{$id} = { %ex } if $block{$kind}{$id} =~ /exhibit E\d+/ }
}
my %rcommit = map { ("$_->{task}\t$_->{phase}\t$_->{run_key}" => $_->{report_commit}) } @{ read_tsv("$an/data/rounds.tsv") };
for my $kind (qw(grade rework)) {
    my $t = "# Owner rating: $kind\n\n";
    $t .= $kind eq 'grade'
        ? "Give each item one of: invalid, minor, major, ungradeable (<reason>). Codebook: analysis/rubric.md (Grade).\n"
        : "Give each item one of: new-code, old-code, oscillation, undeterminable (<reason>). Codebook: analysis/rubric.md (Rework class).\n";
    $t .= "An exhibit is the cited file at the round's report commit: `git show <commit>:<path>`.\n";
    for my $key (@{ $by_kind{$kind} || [] }) {
        my ($task, $phase, $run, $lf) = split m{/}, $key;
        my ($lens, $n) = $lf =~ /\A(.+)-(\d+)\z/;
        my $id = packet_id(join ':', $task, $phase, $run, $lens, $n);
        my $b = $block{$kind}{$id} // "(packet not found)\n";
        $t .= "\n---\n\n## $key\n\nRating: \n\n```text\n$b```\n";
        if (my $ex = $exhibit_of{$kind}{$id}) {
            my $c = $rcommit{"$task\t$phase\t$run"} // '?';
            $t .= "- $_: `git show $c:$ex->{$_}`\n" for grep { $b =~ /exhibit \Q$_\E\b/ } sort keys %$ex;
        }
    }
    spew("$out/$kind.md", $t);
}

# --- Dispositions, triage, attribution: the judge packets, by key.
my (%jtext);
for my $dir ("$S/judge", "$S/judge2") {
    for my $p (glob "$dir/*.txt") {
        my $cur;
        for (lines($p)) {
            if (/\A========== id ([a-z]\d{3})\b/) { $cur = $1; $jtext{$cur} = "$_\n"; next }
            if (/\A========== entry /) { undef $cur; next }
            $jtext{$cur} .= "$_\n" if defined $cur;
        }
    }
}
my (%disp_id, %esc_ids, %attr_id);
for my $dir ("$S/judge", "$S/judge2") {
    next unless -e "$dir/keys.tsv";
    for (lines("$dir/keys.tsv")) {
        my ($id, $kind, @k) = split /\t/;
        if ($kind eq 'disposition') { $disp_id{ join '/', @k[0 .. 2], "$k[3]-$k[4]" } = $id }
        else { $esc_ids{"$k[0]/$k[1]"} = $id }
    }
}
for (lines("$S/judge/attr-keys.tsv")) { my ($id, $e, $c) = split /\t/; $attr_id{"$e/$c"} = $id }
# Escape entry text lives once per entry in the triage packets.
my (%entry, $ce);
for my $p (sort glob "$S/judge/esc-*.txt") {
    for (lines($p)) {
        if (/\A========== entry (\S+)\z/) { $ce = $1; next }
        next unless defined $ce;
        next if /\A-- id e\d{3}:/;
        $entry{$ce} .= "$_\n";
    }
    undef $ce;
}
my %rules = (
    disposition => "Give each item one of: applied, declined, deferred, backlog, raised, unrecorded (what the Author Response records for THIS finding).",
    triage      => "Give each item one of: yes, no, unclear (<reason>) to: is this entry a defect in the candidate task's delivered work that a review of that task could have caught?",
    attribution => "Give each item: <phase>/<lens-n> or <phase>/phase-only, or unattributable. The phase both changed the defective content and had review rounds that saw it.",
);
for my $kind (qw(disposition triage attribution)) {
    my $t = "# Owner rating: $kind\n\n$rules{$kind}\n";
    for my $key (@{ $by_kind{$kind} || [] }) {
        my $body;
        if ($kind eq 'disposition') { $body = $jtext{ $disp_id{$key} // '' } }
        elsif ($kind eq 'triage') {
            my ($e, $c) = $key =~ m{\A(.+)/([^/]+)\z};
            $body = ($entry{$e} // '') . "-- candidate task $c\n";
        } else {
            my $id = $attr_id{$key} // '';
            $body = $jtext{$id};
        }
        $body //= "(packet not found)\n";
        $t .= "\n---\n\n## $key\n\nRating: \n\n```text\n$body```\n";
    }
    spew("$out/$kind.md", $t);
}

# --- Bore-out: the decision and its next round's findings, with no grade.
my %dec = map { ("$_->{task}/$_->{phase}/$_->{seq}" => $_) } @{ read_tsv("$an/data/decisions.tsv") };
my (%round_findings);
push @{ $round_findings{"$_->{task}\t$_->{phase}\t$_->{round_idx}"} }, $_ for @{ read_tsv("$an/data/findings.tsv") };
my %report_cache;
my $t = "# Owner rating: bore-out\n\n"
      . "Give each item one of: borne-out, not-borne-out, undeterminable (<cause>). Rule: analysis/rubric.md (bore-out).\n"
      . "A Re-review is borne out when its next round holds a major or any security-lens finding; a Waive is borne out\n"
      . "when no true escape is attributed to its phase (escape entries naming the task are listed).\n";
for my $key (@{ $by_kind{'bore-out'} || [] }) {
    my $d = $dec{$key};
    $t .= "\n---\n\n## $key\n\nRating: \n\n";
    unless ($d) { $t .= "(decision not found)\n"; next }
    $t .= "- owner choice: $d->{owner_choice}; decided after round $d->{decision_round} (placed: $d->{placed})\n";
    if ($d->{owner_choice} eq 're-review' && $d->{decision_round} =~ /\A\d+\z/) {
        my $next = $d->{decision_round} + 1;
        my @f = @{ $round_findings{"$d->{task}\t$d->{phase}\t$next"} || [] };
        $t .= "- round $next: " . (@f ? scalar(@f) . " findings\n" : "no findings recorded\n");
        for my $f (@f) {
            my $chars = $report_cache{ $f->{report_path} } //= slurp("$repo/$f->{report_path}");
            my $p = parse_report($chars);
            my @l = split /\n/, $chars, -1;
            my $sp = $p->{spans}{ $f->{finding} };
            my $txt = $sp ? join("\n", @l[ $sp->[0] .. $sp->[1] ]) : '(finding text unavailable)';
            $t .= "\n### $f->{lens}-$f->{finding} ($f->{report_path})\n\n```text\n$txt\n```\n";
        }
    } else {
        $t .= "- escape entries naming task $d->{task}:\n";
        for my $e (sort grep { m{/\Q$d->{task}\E\z} } keys %esc_ids) {
            my ($en) = $e =~ m{\A(.+)/[^/]+\z};
            $t .= "\n```text\n" . ($entry{$en} // '') . "```\n";
        }
    }
}
spew("$out/bore-out.md", $t);
spew("$out/README.md", "# Task 304 owner blind rating\n\n"
    . "Rate each item in its kind's file, then put the value in the `rating` column of\n"
    . "`analysis/judged/spotcheck.tsv` (same kind and key). No file here shows a model value.\n\n"
    . join('', map { "- $_.md: " . scalar(@{ $by_kind{$_} || [] }) . " items\n" } qw(grade rework disposition triage attribution bore-out)));
print "workbook: $out\n";
