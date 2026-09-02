#!/usr/bin/env perl
#
# repair-nested-fences.pl [--apply] <file>...
#
# Repair a markdown document whose fences are malformed in one specific way: an
# outer block quoting a document that itself contains a ```lang block, so under
# CommonMark the inner block's closer closes the OUTER fence and the rest of the
# file reads as fenced. Twelve historical CwF workflow documents carried this,
# and their `**Status**` lines had become unreachable.
#
# Committed rather than left in scratch, because the content-preservation
# assertion below is the reusable part and the reason a repair like this is
# trustworthy at all. (The other scratch tool from that task, a hash refresher,
# is deliberately NOT committed — a tool that makes an integrity mismatch go
# away must not exist. That reasoning does not transfer to this one.)
#
# READ THIS BEFORE TRUSTING IT. The pairing heuristic below RECOVERS INTENT, and
# intent is not always recoverable: it got eleven of twelve right and one wrong,
# on a file where the quoted document contained its own fenced block, so two
# bare delimiters were both openers and the wrong two were paired. ALWAYS review
# the diff, and always check the result with CWF::MarkdownParser::fence_map (or
# `cwf-markdown-reader`, the oracle) rather than assuming.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/../../../.cwf/lib";
use CWF::MarkdownParser qw(fence_map);

my $apply = 0;
@ARGV = grep { $_ eq '--apply' ? ($apply = 1, 0)[1] : 1 } @ARGV;
@ARGV or die "usage: repair-nested-fences.pl [--apply] <file>...\n";

for my $path (@ARGV) {
    open my $fh, '<:raw', $path or die "$path: $!\n";
    my @lines = <$fh>;
    close $fh;

    # Only files the RULE reports unclosed are candidates. This is the class
    # that is mechanically detectable; a mis-pairing with an even delimiter
    # count reads as well-formed to any parser.
    unless ((fence_map(\@lines))[1]) {
        print "$path: fence rule reports no unclosed fence; nothing to do\n";
        next;
    }

    # Pass 1: pair delimiters on a stack. A delimiter carrying an INFO STRING is
    # always an opener; a bare one closes the innermost open block. That is the
    # signal the authors used consistently — and it is a heuristic, see above.
    my (@stack, @blocks);
    for my $i (0 .. $#lines) {
        my $t = $lines[$i];
        chomp $t;
        next unless $t =~ /\A([ ]{0,3})(`{3,}|~{3,})(.*)\z/;
        my ($run, $info) = ($2, $3);

        if (length $info) {
            push @stack, { open => $i, len => length $run, char => substr($run, 0, 1) };
        }
        elsif (@stack) {
            my $b = pop @stack;
            $b->{close} = $i;
            push @blocks, $b;
        }
        else {
            push @stack, { open => $i, len => length $run, char => substr($run, 0, 1) };
        }
    }
    if (@stack) {
        warn "$path: " . scalar(@stack) . " opener(s) never closed under the "
           . "info-string reading; not repairing\n";
        next;
    }

    # Pass 2: a block needs lengthening when another block nests inside it and
    # that inner run is not shorter than its own.
    my @edit;
    for my $b (@blocks) {
        my $max = 0;
        for my $c (@blocks) {
            next if $c == $b;
            next unless $c->{open} > $b->{open} && $c->{close} < $b->{close};
            $max = $c->{len} if $c->{len} > $max;
        }
        next unless $max >= $b->{len};
        push @edit, { line => $_, len => $max + 1, char => $b->{char} }
            for ($b->{open}, $b->{close});
    }
    unless (@edit) { print "$path: nothing to repair\n"; next }

    my @out = @lines;
    for my $e (@edit) {
        $out[$e->{line}] =~ /\A([ ]{0,3})(`{3,}|~{3,})(.*)\z/s
            or die "$path line " . ($e->{line} + 1) . ": not a delimiter\n";
        $out[$e->{line}] = $1 . ($e->{char} x $e->{len}) . $3;
    }

    # CONTENT PRESERVATION, asserted rather than trusted: replace every
    # delimiter run with a single marker in both versions and require byte
    # equality. Nothing but run lengths may have moved.
    #
    # Its limit, stated because it matters: this is blind to a delimiter
    # changing ROLE, since collapsing the runs erases exactly what changed. It
    # proves no prose was touched. It does not prove the pairing was right.
    my ($a, $z) = (join('', @lines), join('', @out));
    for ($a, $z) {
        s/^([ ]{0,3})(?:`{3,}|~{3,})/$1\x00FENCE\x00/mg;
    }
    die "$path: repair changed more than delimiter lengths\n" unless $a eq $z;

    # And the rule's own verdict on the result, which the byte assertion cannot
    # give: the repaired file must no longer end inside a fence.
    if ((fence_map(\@out))[1]) {
        warn "$path: still unclosed after repair; not writing\n";
        next;
    }

    printf "%s: %d delimiter line(s) lengthened%s\n",
        $path, scalar @edit, $apply ? '' : ' (dry run)';
    next unless $apply;

    open my $out, '>:raw', $path or die "$path: $!\n";
    print $out @out or die "$path: $!\n";
    close $out      or die "$path: $!\n";
}
