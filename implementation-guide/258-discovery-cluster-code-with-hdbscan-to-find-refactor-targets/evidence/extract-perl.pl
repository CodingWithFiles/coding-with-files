#!/usr/bin/env perl
# Task 258 — Perl unit extraction (d-implementation-plan Step 2).
#
# Emits one JSONL record per sub, carrying the sub's FULL original text including its
# contiguous leading comment block and every inline comment. FR1: no stage in this
# pipeline removes or rewrites comment text — agent-written commentary is precisely the
# signal the clustering is meant to surface, so stripping it would defeat the task.
#
# The scanner is hand-rolled (design D3). PPI would be the better parser, and it is in
# fact installed on this machine — but the maintainer's standing rule is core Perl
# modules only, including one-off helpers, for macOS system-perl portability. The cost
# is recorded in D3: a hand-rolled scanner's errors are silent and shaped, so the
# reconciliation below carries a trip point rather than a narrative.

use strict;
use warnings;
use utf8;
# /a as well as /xms: this is a tokeniser for ASCII source grammar, so \s and the
# negated identifier classes below must mean the ASCII sets. Without it a U+00A0 in a
# source line would count as Perl whitespace, which the Perl parser would not do.
use re '/xmsa';

use FindBin;
use lib "$FindBin::Bin/../../../.cwf/lib";
use lib $FindBin::Bin;

use Getopt::Long qw(GetOptions);
use CWF::Common ();
use Corpus qw(tracked_files slurp_lines write_jsonl_atomic write_json_atomic
              unit_id stage_stamp);

my $TASK_NUM = '258';

# Reconciliation trip point.
#
# The comparison must be like-for-like. The in-process baseline counts lines matching
# /\A\s*sub\s/ outside skipped regions, so it can only ever see NAMED subs declared at
# the start of a line. Comparing it against the total unit count is not a reconciliation
# at all: this repository's test files are full of `subtest '...' => sub {`, and those
# 1000-odd genuine anonymous units would read as a 100% over-extraction against a
# baseline structurally incapable of counting them. So the gate compares NAMED units to
# the baseline, and reports the anonymous count beside it as an ungated observation.
my $RESIDUAL_FRAC = 0.05;   # |named - baseline| may not exceed this fraction of baseline

sub usage {
    my ($fh) = @_;
    $fh = \*STDERR unless defined $fh;
    print {$fh} <<'USAGE';
usage: extract-perl.pl --out-dir=<dir> [--file=<path>]... [--dump-mask=<path>]

  --out-dir     directory for units.jsonl and reconcile-perl.json (must be inside
                the task scratch dir)
  --file        extract this path instead of the tracked corpus; repeatable.
                Operator-supplied, used for fixtures — it does not pass through
                Corpus::tracked_files, so the tracked-only rule does not apply to it
  --dump-mask   print the masking scanner's view of one file and exit
  --help        this message
USAGE
    return;
}

my ($out_dir, @explicit_files, $dump_mask, $help);
GetOptions(
    'out-dir=s'   => \$out_dir,
    'file=s'      => \@explicit_files,
    'dump-mask=s' => \$dump_mask,
    'help'        => \$help,
) or do { usage(); exit 2 };
if ($help) { usage(\*STDOUT); exit 0 }
unless (defined $out_dir || defined $dump_mask) { usage(); exit 2 }

# ---------------------------------------------------------------------------
# Masking scanner
# ---------------------------------------------------------------------------
# mask_line returns a copy of $line with every non-code region replaced by spaces, so
# brace depth can be counted without a `{` inside a comment or a string moving it.
# Positions are preserved (space-for-character) so a masked column still indexes the
# original line.
#
# %state carries across lines: POD, pending heredoc terminators, and an unterminated
# quote. Perl is not regular and this is not a Perl parser; it covers the constructs
# that actually occur in this repository, and the reconciliation is what detects the
# cases where it does not.

my $ID = qr/[A-Za-z_][A-Za-z0-9_]*/a;

my %CLOSE_FOR = ('(' => ')', '[' => ']', '{' => '}', '<' => '>');

sub _blank { return ' ' x length($_[0]) }

sub mask_line {
    my ($line, $state) = @_;

    # A heredoc body swallows whole lines until its terminator, comments and braces
    # included. Checked first: nothing else on the line can matter.
    if (@{$state->{heredocs}}) {
        my $hd = $state->{heredocs}[0];
        my $ends = $hd->{indent} ? ($line =~ /\A \s* \Q$hd->{term}\E \s* \z/)
                                 : ($line eq $hd->{term});
        shift @{$state->{heredocs}} if $ends;
        return _blank($line);
    }

    if ($state->{pod}) {
        $state->{pod} = 0 if $line =~ /\A=cut/;
        return _blank($line);
    }
    if (!$state->{quote} && $line =~ /\A= $ID/) {
        $state->{pod} = 1;
        return _blank($line);
    }

    my $len = length $line;
    my $out = '';
    my $i = 0;

    while ($i < $len) {
        # Continuing an unterminated quote from a previous line.
        if ($state->{quote}) {
            my $q = $state->{quote};
            my $consumed = '';
            while ($i < $len) {
                my $c = substr($line, $i, 1);
                if ($c eq '\\' && $i + 1 < $len) { $consumed .= '  '; $i += 2; next }
                if (exists $CLOSE_FOR{$q->{open}} && $c eq $q->{open}) { $q->{depth}++ }
                if ($c eq $q->{close}) {
                    $q->{depth}--;
                    if ($q->{depth} == 0) {
                        $consumed .= ' ';
                        $i++;
                        if ($q->{parts} > 1) {
                            # s{a}{b}: the second part opens immediately (or after the
                            # same delimiter for non-bracketing forms).
                            $q->{parts}--;
                            $q->{depth} = 1;
                            if (exists $CLOSE_FOR{$q->{open}}) {
                                # Skip whitespace, then expect a fresh opening bracket.
                                while ($i < $len && substr($line, $i, 1) =~ /\s/) { $consumed .= ' '; $i++ }
                                if ($i < $len) {
                                    my $o = substr($line, $i, 1);
                                    $q->{open}  = $o;
                                    $q->{close} = $CLOSE_FOR{$o} // $o;
                                    $consumed .= ' ';
                                    $i++;
                                }
                            }
                            next;
                        }
                        $state->{quote} = undef;
                        last;
                    }
                }
                $consumed .= ' ';
                $i++;
            }
            # Trailing modifiers belong to the construct just closed. Without this,
            # `qr{...}m,` reads as `}` followed by a fresh `m` operator delimited by
            # `,` — which then swallows everything up to the next comma, and in a test
            # file that is most of the remaining subs.
            if (!$state->{quote}) {
                while ($i < $len && substr($line, $i, 1) =~ /[msixpogcedualrn]/) {
                    $consumed .= ' ';
                    $i++;
                }
            }
            $out .= $consumed;
            next;
        }

        my $c = substr($line, $i, 1);

        # Comment to end of line. FR1 keeps the comment in the emitted TEXT; masking it
        # here only stops a `{` inside it from moving the brace depth.
        # `$#array` and `$#{...}` are not comments — the `#` is part of the sigil.
        my $pre = $i > 0 ? substr($line, $i - 1, 1) : '';
        if ($c eq '#' && $pre ne '$') {
            $out .= ' ' x ($len - $i);
            last;
        }

        # Heredoc introducer: <<"EOT" <<'EOT' <<EOT <<~EOT
        if ($c eq '<' && substr($line, $i, 2) eq '<<') {
            my $rest = substr($line, $i);
            # Named captures, not $1..$4: $ID is an interpolated qr//, so the day
            # anyone adds a group to it the positional numbering shifts silently — in
            # the one file whose documented failure mode is a file that simply ends
            # early. `(?<all>...)` also replaces $& , whose value reflects the last
            # successful match anywhere rather than this one.
            if ($rest =~ /\A (?<all> << (?<indent>~?)
                                 (?: "(?<dq>[^"]*)" | '(?<sq>[^']*)' | (?<bare>$ID) ) )/) {
                my $indent = length $+{indent} ? 1 : 0;
                my $term = defined $+{dq} ? $+{dq}
                         : defined $+{sq} ? $+{sq}
                         :                  $+{bare};
                push @{$state->{heredocs}}, { term => $term, indent => $indent };
                my $take = length $+{all};
                $out .= ' ' x $take;
                $i += $take;
                next;
            }
        }

        # Plain quotes.
        if ($c eq q{'} || $c eq q{"} || $c eq '`') {
            $state->{quote} = { open => $c, close => $c, depth => 1, parts => 1 };
            $out .= ' ';
            $i++;
            next;
        }

        # Quote-like operators. The preceding character must not be identifier-ish, a
        # `->`, a sigil, or a backslash. Each guard is here because its absence caused a
        # real mis-read of this repository:
        #   `$q = 1`        without the sigil guard → q with delimiter `=`
        #   `!/^\s*$/`      without the backslash guard → s with delimiter `*`
        # Both then run to end of file, blanking every subsequent sub. The failure is
        # silent and shaped exactly as D3 predicted: a contiguous tail of a file simply
        # stops existing, with no error anywhere.
        my $prev = $i > 0 ? substr($line, $i - 1, 1) : '';
        if ($prev !~ /[A-Za-z0-9_>\$\@\%\&\\]/
            && substr($line, $i) =~ /\A (?<all> (?<op> qq|qw|qr|tr|q|m|s|y)
                                                \s* (?<delim> [^\sA-Za-z0-9_]) )/) {
            my ($op, $delim) = ($+{op}, $+{delim});
            my $take = length $+{all};
            my $parts = ($op eq 's' || $op eq 'tr' || $op eq 'y') ? 2 : 1;
            $state->{quote} = {
                open  => $delim,
                close => $CLOSE_FOR{$delim} // $delim,
                depth => 1,
                parts => $parts,
            };
            $out .= ' ' x $take;
            $i += $take;
            next;
        }

        # Bare regex literal. Only in an operator position — otherwise `/` is division.
        if ($c eq '/') {
            my $before = substr($out, 0, $i);
            if ($before =~ / (?: =~ | !~ | ! | \( | , | \{ | ; | \| | & | and | or | not
                                | split | grep | map | return | if | unless | while | until )
                             \s* \z/x
                || $before =~ /\A \s* \z/) {
                $state->{quote} = { open => '/', close => '/', depth => 1, parts => 1 };
                $out .= ' ';
                $i++;
                next;
            }
        }

        $out .= $c;
        $i++;
    }

    return $out;
}

# ---------------------------------------------------------------------------
# Per-file extraction
# ---------------------------------------------------------------------------

sub extract_file {
    my ($path, $stats) = @_;

    my $lines = slurp_lines($path);
    my $n = scalar @{$lines};

    my %state = (pod => 0, heredocs => [], quote => undef);
    my @masked;
    my @code_visible;   # was this line ordinary code (not POD/heredoc/after __END__)?
    my $stopped_at;

    for my $idx (0 .. $n - 1) {
        my $line = $lines->[$idx];
        if (!$state{pod} && !@{$state{heredocs}} && !$state{quote}
            && $line =~ /\A __ (?: END | DATA ) __ \s* \z/x) {
            $stopped_at = $idx;
            last;
        }
        my $was_plain = (!$state{pod} && !@{$state{heredocs}}) ? 1 : 0;
        push @masked, mask_line($line, \%state);
        push @code_visible, $was_plain;
    }
    push @masked, ('') x ($n - scalar @masked);
    push @code_visible, (0) x ($n - scalar @code_visible);

    # Independent baseline, counted in-process: lines that look like a sub declaration
    # and sit in a region the scanner considers ordinary code. Stated blind spots:
    # it cannot see anonymous subs (`sub {` with no name is counted, `my $f = sub {`
    # mid-line is not), and it would count a `sub` inside a skipped region were it not
    # state-aware — which is exactly why it consumes @code_visible rather than raw lines.
    my $baseline = 0;
    for my $idx (0 .. $n - 1) {
        next unless $code_visible[$idx];
        # `\s+ [A-Za-z_]`, not `\s`: a line-start `sub {` is anonymous, and counting it
        # here while the unit side files it under __ANON__ makes the two sides disagree
        # by exactly the number of line-start anonymous subs — which is how the residual
        # first came out as two files diverging by +5 and -5 that cancelled.
        $baseline++ if $lines->[$idx] =~ /\A \s* sub \s+ [A-Za-z_]/;
    }

    # Find sub starts in the masked text, then walk brace depth to the end.
    my @units;
    my @open_stack;   # for contains[]
    my $idx = 0;
    while ($idx < $n) {
        my $m = $masked[$idx];
        # `sub` must be followed by whitespace or the body brace, and must not be
        # preceded by a sigil or `->`. Both guards are load-bearing:
        #   without the lookahead, `substr`/`subtract`/`subs` read as `sub` + name;
        #   without the sigil exclusion, `$sub eq 'seed'` reads as a sub named `eq`.
        if ($m =~ /(?: \A | [^A-Za-z0-9_\$\@\%\&>] ) sub (?= \s | \{ ) \s* ($ID)? /) {
            my $name = $1;
            # The body must open on this line or a following one before any statement
            # terminator; a forward declaration (`sub foo;`) has no body.
            my $end = _scan_body(\@masked, $idx, $n);
            if (defined $end) {
                my $start = _comment_block_start($lines, $idx);
                push @units, {
                    path       => $path,
                    line       => $start + 1,
                    body_line  => $idx + 1,
                    end_line   => $end + 1,
                    name       => (defined $name ? $name : '__ANON__'),
                };
                $idx = $idx + 1;
                next;
            }
        }
        $idx++;
    }

    # Nesting: a unit whose span lies inside another's. D7 excludes containment pairs
    # from the score, so the relation has to be recorded, not inferred later from spans.
    for my $a (@units) {
        $a->{contains} = [];
        for my $b (@units) {
            next if $a == $b;
            if ($b->{body_line} > $a->{body_line} && $b->{end_line} <= $a->{end_line}) {
                push @{$a->{contains}}, unit_id($b->{path}, $b->{line}, $b->{name});
            }
        }
    }

    # Materialise text. FR1: verbatim, comments included.
    for my $u (@units) {
        my @slice = @{$lines}[$u->{line} - 1 .. $u->{end_line} - 1];
        $u->{text} = join("\n", @slice);
        $u->{n_lines} = scalar @slice;
        $u->{comment_lines} = scalar grep { /\A \s* \#/ } @slice;
        $u->{id} = unit_id($u->{path}, $u->{line}, $u->{name});
        delete $u->{body_line};
    }

    my $named = scalar grep { $_->{name} ne '__ANON__' } @units;
    $stats->{extracted} += scalar @units;
    $stats->{named}     += $named;
    $stats->{anon}      += scalar(@units) - $named;
    $stats->{baseline}  += $baseline;
    $stats->{files}++;
    $stats->{lines} += $n;
    $stats->{truncated}++ if defined $stopped_at;
    # Per-file divergence, kept so a whole-corpus residual inside the band cannot hide
    # two large per-file errors of opposite sign cancelling each other out.
    push @{$stats->{per_file}}, { path => $path, named => $named, baseline => $baseline }
        if $named != $baseline;

    return \@units;
}

# From a sub's declaration line, find the line on which its body closes.
# Returns the end index, or a bare `return;` when no body opens (a forward declaration)
# or the braces never balance (an unterminated construct the masker mis-read).
sub _scan_body {
    my ($masked, $start, $n) = @_;

    my $depth = 0;
    my $opened = 0;
    for my $i ($start .. $n - 1) {
        my $line = $masked->[$i];
        # On the declaration line, only look after the `sub` keyword.
        my $scan = $line;
        if ($i == $start) {
            $scan =~ s/\A .*? sub \b//;
            return if !$opened && $scan =~ /\A \s* $ID? \s* ;/;
        }
        for my $c (split //, $scan) {
            if ($c eq '{') { $depth++; $opened = 1 }
            elsif ($c eq '}') {
                $depth--;
                return $i if $opened && $depth == 0;
                return if $depth < 0;
            }
        }
        # A declaration with no `{` by the end of the following line is not a sub body.
        return if !$opened && $i > $start + 1;
    }
    return;
}

# Walk back over the contiguous leading `#` block (and blank lines between comment and
# sub are NOT crossed — a blank line ends the block, which is how Perl programmers
# actually separate an unrelated comment from the sub below it).
sub _comment_block_start {
    my ($lines, $sub_idx) = @_;
    my $i = $sub_idx - 1;
    my $first = $sub_idx;
    while ($i >= 0 && $lines->[$i] =~ /\A \s* \#/) {
        $first = $i;
        $i--;
    }
    return $first;
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

# Debug affordance, deliberately kept: the masker's failure mode is silent — a
# mis-read construct blanks a contiguous tail of a file and the sub count simply
# drops. Being able to see the masked stream is the difference between diagnosing
# that in minutes and bisecting the corpus by hand.
if (defined $dump_mask) {
    my $lines = slurp_lines($dump_mask);
    my %st = (pod => 0, heredocs => [], quote => undef);
    for my $i (0 .. $#{$lines}) {
        my $m = mask_line($lines->[$i], \%st);
        printf "%5d %s | %s\n", $i + 1, ($m =~ /\S/ ? ' ' : 'B'), $m;
    }
    exit 0;
}

my ($scratch, $kind) = CWF::Common::scratch_dir($TASK_NUM);
unless (defined $scratch) {
    my $hint = CWF::Common::scratch_fail_hint($kind);
    print {*STDERR} "extract-perl: scratch unavailable ($kind)"
        . (length $hint ? " — $hint" : '') . "\n";
    exit 1;
}
CWF::Common::path_contained($out_dir, $scratch)
    or die "extract-perl: --out-dir $out_dir is outside the task scratch dir\n";

# Anchor at the repository root before enumerating. `git ls-files` reports paths
# relative to the CURRENT directory, so running this from evidence/ would return an
# empty corpus with no error — which is exactly what happened the first time.
my $git_root = CWF::Common::find_git_root();
defined $git_root or die "extract-perl: not inside a git repository\n";
chdir $git_root or die "extract-perl: chdir $git_root: $!\n";

my $files;
if (@explicit_files) {
    $files = \@explicit_files;
} else {
    # A perl file is one that reads as perl, not one whose name ends in .pl: the
    # command-helpers are extensionless with a perl shebang, and they are most of the
    # code this task exists to cluster.
    $files = tracked_files(sub {
        my ($p) = @_;
        # The regular-file / not-a-symlink test comes FIRST, so it guards both
        # branches. An earlier revision returned on the suffix match before testing,
        # which left the symlink rejection covering only the shebang-sniffed branch.
        # git stores a symlink's target verbatim, so a tracked `.pm` or `.t` symlink
        # would have been a supported route for out-of-repo content into the corpus
        # and thence into a committed excerpt.
        return 0 unless -f $p && !-l $p;
        return 1 if $p =~ /\. (?: pl | pm | t ) \z/;
        open my $fh, '<:raw', $p or return 0;
        my $first = <$fh>;
        close $fh;
        return defined $first && $first =~ /\A \#! .* perl/ ? 1 : 0;
    });
}

my %stats = (extracted => 0, named => 0, anon => 0, baseline => 0,
             files => 0, lines => 0, truncated => 0, per_file => []);
my @all;
for my $path (@{$files}) {
    my $units = extract_file($path, \%stats);
    push @all, @{$units};
}

my $out_path = "$out_dir/units.jsonl";
my $residual = $stats{named} - $stats{baseline};
my $tolerance = int($stats{baseline} * $RESIDUAL_FRAC);

# The trip point fires BEFORE units.jsonl is written, and the stale file is removed.
#
# An earlier revision wrote the corpus first and exited 3 afterwards, which made the
# error message false at the moment it printed: the corpus the scanner had demonstrably
# mis-read was already sitting at the exact path embed.py reads, embed.py checks only
# that the file exists, and `run --extract` did not unlink it. The operator's next
# documented action is a separate hand-run `./embed.py perl`, which would have consumed
# it and stamped it as current — the stamp chain certifying a corpus the extractor had
# just refused to certify. extract-markdown.pl already exits before its write; only
# this side had the order inverted.
#
# The unlink covers the second half: without it, a previous run's units.jsonl survives
# a failure here, and it is the HEAD of the stamp chain, so no downstream stamp can
# detect it.
if (abs($residual) > $tolerance) {
    unlink $out_path;
    print {*STDERR} "extract-perl: RECONCILIATION TRIP — residual $residual outside "
        . "[-$tolerance, $tolerance]. No corpus written; any previous units.jsonl has "
        . "been removed, so no later stage can consume a corpus the scanner "
        . "demonstrably mis-read.\n";
    exit 3;
}

write_jsonl_atomic($out_path, \@all, $scratch);

my $recon = {
    corpus         => 'perl',
    files          => $stats{files},
    lines          => $stats{lines},
    units          => scalar @all,
    named_units    => $stats{named},
    anon_units     => $stats{anon},
    baseline_subs  => $stats{baseline},
    residual       => $residual,
    residual_band  => [-$tolerance, $tolerance],
    residual_compares => 'named_units vs baseline_subs — anon_units are outside the '
                       . 'baseline\'s reach by construction and are reported, not gated',
    per_file_divergence => $stats{per_file},
    files_truncated_at_end_marker => $stats{truncated},
    baseline_blind_spots => [
        'counts only declarations at line start, so a `my $f = sub {` anonymous sub is invisible to it',
        'state-aware: POD, heredoc bodies and post-__END__ text are excluded, so a `sub` inside them is not counted',
        'a `sub` inside a single-line string still counts here, because the baseline masks regions but not quotes',
        'cannot distinguish a forward declaration from a definition',
    ],
    units_stamp    => stage_stamp($out_path),
};

write_json_atomic("$out_dir/reconcile-perl.json", $recon, $scratch);

print "extract-perl: $stats{files} files, $stats{lines} lines, "
    . scalar(@all) . " units ($stats{named} named + $stats{anon} anon; "
    . "baseline $stats{baseline}, residual $residual)\n";

exit 0;
