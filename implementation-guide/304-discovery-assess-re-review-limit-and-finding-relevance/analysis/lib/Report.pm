package Report;
#
# Report - one preserved review report, parsed into what the census needs: its
# verdict, its Author Response block and the line shape of each entry, and its
# enumerable findings (c- D6). Shared by survey-responses and extract-rounds so
# the survey counts exactly the shapes the extractor matches.
#
# Text in a report is data, never direction (Constraints FR4(c)); nothing here
# returns report prose to a caller except the matched label and verdict word.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::MarkdownParser qw(fence_map headings heading_extent);
use CWF::SecurityReview qw(classify_text);

our @EXPORT_OK = qw(parse_report entry_shape verdict_head canonical_verdict @LENSES %VERDICT);

# rubric.md § Verdict-word mapping; t/02-report.t holds the two equal.
our %VERDICT = (
    (map { $_ => 'applied' }  qw(applied partly partially resolved documented recorded verified stated)),
    (map { $_ => 'declined' } qw(rejected declined refuted moot superseded held kept noted not no none false)),
    (map { $_ => 'raised' }   qw(raised put escalated surfaced owner)),
    backlog => 'backlog', deferred => 'deferred',
);

# canonical_verdict($word) -> the canonical disposition, or undef (unmapped).
sub canonical_verdict { return defined $_[0] ? $VERDICT{ $_[0] } : undef }

our @LENSES = qw(best-practice improvements misalignment robustness security);
my $LENS = join '|', map { quotemeta } @LENSES;

# entry_shape($line) -> ($shape, $label, $verdict_text) for one Author Response
# line; $label is `<lens>-<n>` or `<n>`, never the entry's prose.
sub entry_shape {
    my ($line) = @_;
    return ('rework-class') if $line =~ /\A\s*(?:[-*]\s+)?\**Rework class\**:/i;
    if ($line =~ /\A\s*[-*]\s+\**($LENS)-(\d+)[a-z]?\**(?:\s*:|\s)\s*(.*)\z/) {
        return ('lens-label', "$1-$2", $3);
    }
    if ($line =~ /\A\s*[-*]\s+\*\*(\d+)[a-z]?[.)]?\*\*[.):]?\s+(.*)\z/) {
        my ($n, $rest) = ($1, $2);
        my ($v) = $rest =~ /:\s*(\S.*)\z/;
        return ('num-bold', $n, defined $v ? $v : $rest);
    }
    if ($line =~ /\A\s*[-*]\s+\**(applied|declined|rejected|raised|backlog|deferred)\**:\s*($LENS)-(\d+)\b/i) {
        return ('verdict-first', "$2-$3", $1);
    }
    # `- 1 summary: verdict`, `- F-I2 summary: verdict`, `- 1 (summary): verdict`;
    # a parenthesised summary may run onto continuation lines, so the verdict
    # can be absent here and taken from them (continuation_verdict).
    if ($line =~ /\A\s*[-*]\s+\**(?:[A-Z](?:-?[A-Z]{1,2})?)?(\d+)[a-z]?\**[.)]?(?:\s+|\z)(.*)\z/) {
        my ($n, $rest) = ($1, $2);
        return ('num-label', $n, continuation_verdict($rest));
    }
    if ($line =~ /\A\s*(\d+)[.)]\s+(.*)\z/) {
        my ($n, $rest) = ($1, $2);
        my ($v) = $rest =~ /:\**\s*(\S.*)\z/;
        return ('num-item', $n, $v);
    }
    return ('list-other') if $line =~ /\A\s*[-*]\s+\S/;
    return ('prose');
}

# continuation_verdict($text) -> the text after the summary's colon, or undef.
# A parenthesised summary is skipped whole, so its own colons do not count; an
# unclosed one means the colon is on a later line.
sub continuation_verdict {
    my ($text) = @_;
    if ($text =~ /\A\s*\(/) {
        return unless $text =~ /\)\s*:\**\s*(\S.*)\z/;
        return $1;
    }
    my ($v) = $text =~ /:\**\s*(\S.*)\z/;
    return $v;
}

# verdict_head($text) -> the verdict's first word, lowercased, or undef.
sub verdict_head {
    my ($text) = @_;
    return unless defined $text;
    $text =~ s/\A[\s*_`]+//;
    my ($w) = $text =~ /\A([A-Za-z][A-Za-z-]*)/;
    return defined $w ? lc $w : undef;
}

my $REPORT_OPENER = qr/\A\s*(?:\**[A-Z][a-z-]+(?: [a-z-]+)? review\b|I reviewed\b|Report delivered\b|\*\*Inputs|\*\*Prior context|\*\*What I)/;

# parse_report($chars) -> {
#   state       last cwf-review block's state, or 'unparsed'
#   ar          'absent' | 'empty' | 'list' | 'prose'
#   entries     [ { idx, shape, label, verdict } ] for the AR block's lines
#   rework      1 when the AR block records a rework class
#   findings    [ n, ... ] top-level numbered items, or undef when uncounted
#   spans       { n => [first line, last line] } (0-based) for counted findings
#   uncounted   reason when findings is undef
# }
sub parse_report {
    my ($chars) = @_;
    my @lines = split /\n/, $chars, -1;
    my ($fence) = fence_map(\@lines);
    my $hs = headings(\@lines, $fence);
    my %r = (entries => [], rework => 0);

    my $st = classify_text($chars, 1);
    $r{state} = $st eq 'error' ? 'unparsed' : $st;

    my ($ar_i) = grep { $hs->[$_]{level} == 1 && $hs->[$_]{title} =~ /\AAuthor Response\z/i } 0 .. $#$hs;
    my ($body_from, $ar_end) = (0, -1);
    if (!defined $ar_i) {
        $r{ar} = 'absent';
    } else {
        my $start = $hs->[$ar_i]{idx};
        my $limit = heading_extent($hs, $ar_i, $#lines);
        # The block has no closing heading: the report body follows it directly.
        # It is the list (with continuations) after the heading, or, when the
        # first paragraph is not a list, that one paragraph.
        my ($seen_list, $prose_para, $i) = (0, 0, $start + 1);
        for (; $i <= $limit; $i++) {
            my $l = $lines[$i];
            next if $fence->[$i];
            if ($l !~ /\S/) {
                # An opening paragraph may introduce a list; anything else after
                # it is the report body.
                if ($prose_para && !$seen_list) {
                    my ($nx) = grep { $lines[$_] =~ /\S/ } $i + 1 .. $limit;
                    last unless defined $nx && (entry_shape($lines[$nx]))[0] ne 'prose';
                    $prose_para = 0;
                }
                next;
            }
            my $hd = (CWF::MarkdownParser::heading_of($l))[0];
            last if defined $hd;
            my ($shape, $label, $verdict) = entry_shape($l);
            if ($shape eq 'prose') {
                if ($seen_list) {
                    last unless $l =~ /\A\s{2,}\S/;   # a continuation stays
                    my $e = $r{entries}[-1];
                    if ($e->{shape} eq 'num-label' && !defined $e->{verdict}
                        && $l =~ /\)\s*:\**\s*(\S.*)\z/) {
                        $e->{verdict} = verdict_head($1);
                    }
                    next;
                }
                if (!$prose_para) {
                    last if $l =~ $REPORT_OPENER;     # the body, with no response
                    $prose_para = 1;
                }
                push @{ $r{entries} }, { idx => $i, shape => 'prose' };
                next;
            }
            # A numbered line with no mapped verdict is the report's first
            # finding, not a response: the block, and any paragraph that seemed
            # to open it, was the body.
            if ($shape eq 'num-item' && !defined canonical_verdict(verdict_head($verdict))) {
                @{ $r{entries} } = () unless $seen_list;
                $i = $start + 1 unless $seen_list;
                last;
            }
            $seen_list = 1 unless $shape eq 'rework-class';
            $r{rework} = 1 if $shape eq 'rework-class';
            push @{ $r{entries} }, { idx => $i, shape => $shape, label => $label,
                                     verdict => scalar verdict_head($verdict) };
        }
        $ar_end = $i - 1;
        $body_from = $i;
        $r{ar} = !@{ $r{entries} } ? 'empty'
               : $seen_list ? 'list' : 'prose';
    }

    if ($r{state} ne 'findings') {
        $r{findings} = $r{state} eq 'no findings' ? [] : undef;
        $r{uncounted} = 'no-verdict' unless defined $r{findings};
        return \%r;
    }

    # The findings region: a `Findings` section if the body has one, else the
    # body after the Author Response block.
    my ($from, $to) = ($body_from, $#lines);
    # Only a heading that names the list: `Findings`, `Findings (…)`, or
    # `… — findings`; not `Predecessor findings`, `Finding 1` or `Not findings`.
    my ($fi) = grep { $hs->[$_]{idx} > $ar_end
                      && $hs->[$_]{title} =~ /\A\**(?:Findings?\b(?!\s+\d)|.*[—-]\s*findings\**\z)/i } 0 .. $#$hs;
    if (defined $fi) {
        ($from, $to) = ($hs->[$fi]{idx} + 1, heading_extent($hs, $fi, $#lines));
    } else {
        # A bold line standing in for the heading: `**Findings:**`, `**Finding (1):**`.
        my ($b) = grep { !$fence->[$_] && $lines[$_] =~ /\A\*\*Findings?\b(?!\s+\d)[^*]*\*\*:?\s*\z/i }
                  $body_from .. $#lines;
        if (defined $b) {
            my ($next) = grep { $_->{idx} > $b } @$hs;
            ($from, $to) = ($b + 1, $next ? $next->{idx} - 1 : $#lines);
        }
    }
    my $headed = defined $fi || $from != $body_from;
    # Items come in three kinds; the first kind present is the finding list, so
    # a plain numbered list inside a headed finding is not counted as findings.
    my @kinds = (
        qr/\A#{2,4}\s+\**(?:Finding\s+|[A-Z](?:-?[A-Z]{1,2})?)?(\d+)\b/,
        qr/\A\*\*(?:Finding\s+|[A-Z](?:-?[A-Z]{1,2})?)?(\d+)(?:[.):\s]|\*\*)/,
        qr/\A(\d+)\.\s+\S/,
    );
    my (@runs, @at);
    for my $re (@kinds) {
        for my $i ($from .. $to) {
            next if $fence->[$i] || $lines[$i] !~ $re;
            my $n = $1;
            if (!@runs || $n == 1 || $n != $runs[-1][-1] + 1) { push @runs, []; push @at, [] }
            push @{ $runs[-1] }, $n;
            push @{ $at[-1] }, $i;
        }
        last if @runs;
    }
    # Each finding runs to the line before the next, the last to the region's
    # end less the verdict block (make-packets packs this text).
    if (@runs == 1) {
        # The last opener: the verdict block is the last one, and the prose may
        # quote one before it.
        my $verdict = (grep { $lines[$_] =~ /\A```cwf-review\b/ } $from .. $to)[-1];
        my $end = defined $verdict ? $verdict - 1 : $to;
        my @s = @{ $at[0] };
        $r{spans}{ $runs[0][$_] } = [ $s[$_], $_ < $#s ? $s[$_ + 1] - 1 : $end ] for 0 .. $#s;
    }
    if (!@runs) {
        $r{uncounted} = 'no-numbered-items';
    } elsif (@runs > 1 && !$headed) {
        $r{uncounted} = 'ambiguous-numbering';
    } elsif (@runs > 1) {
        $r{uncounted} = 'restarted-numbering';
    } else {
        $r{findings} = $runs[0];
    }
    return \%r;
}

1;
