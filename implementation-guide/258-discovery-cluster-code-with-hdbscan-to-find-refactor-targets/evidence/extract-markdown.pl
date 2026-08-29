#!/usr/bin/env perl
# Task 258 — markdown unit extraction (d-implementation-plan Step 3).
#
# A unit is a heading section: the heading line plus every line up to the next heading.
# The corpus excludes implementation-guide/** — those are this workflow's own per-task
# files, and clustering them would rediscover the CWF template structure rather than
# anything about the documentation under review.
#
# DEVIATION from c-design-plan D4, recorded here and in f-implementation-exec.md:
# D4 says a section ends at "the next same-or-higher-level heading", which nests a
# parent section around its children and so counts the child's lines twice. That is
# incompatible with D4's own reconciliation, which is an exact identity — sum of unit
# spans plus unassigned lines equals the file's line count — and it would also make
# every parent/child pair a containment cluster in D7. The identity is the testable
# half, so sections end at the next heading of ANY level: a flat partition.

use strict;
use warnings;
use utf8;
use re '/xmsa';

use FindBin;
use lib "$FindBin::Bin/../../../.cwf/lib";
use lib $FindBin::Bin;

use Getopt::Long qw(GetOptions);
use CWF::Common ();
use Corpus qw(tracked_files slurp_lines write_jsonl_atomic write_json_atomic
              unit_id stage_stamp run_capture);
use JSON::PP;

my $TASK_NUM = '258';
my $READER   = '.cwf/scripts/command-helpers/cwf-markdown-reader';

sub usage {
    my ($fh) = @_;
    $fh = \*STDERR unless defined $fh;
    print {$fh} <<'USAGE';
usage: extract-markdown.pl --out-dir=<dir> [--file=<path>]...

  --out-dir   directory for units.jsonl and reconcile-markdown.json (must be inside
              the task scratch dir)
  --file      extract this path instead of the tracked corpus; repeatable.
              Operator-supplied, used for fixtures — it does not pass through
              Corpus::tracked_files, so the tracked-only rule does not apply to it
  --help      this message
USAGE
    return;
}

my ($out_dir, @explicit_files, $help);
GetOptions(
    'out-dir=s' => \$out_dir,
    'file=s'    => \@explicit_files,
    'help'      => \$help,
) or do { usage(); exit 2 };
if ($help) { usage(\*STDOUT); exit 0 }
unless (defined $out_dir) { usage(); exit 2 }

my ($scratch, $kind) = CWF::Common::scratch_dir($TASK_NUM);
unless (defined $scratch) {
    my $hint = CWF::Common::scratch_fail_hint($kind);
    print {*STDERR} "extract-markdown: scratch unavailable ($kind)"
        . (length $hint ? " — $hint" : '') . "\n";
    exit 1;
}
CWF::Common::path_contained($out_dir, $scratch)
    or die "extract-markdown: --out-dir $out_dir is outside the task scratch dir\n";

# Anchor at the repository root: `git ls-files` reports paths relative to the current
# directory, and the reader is invoked by a repo-relative path too.
my $git_root = CWF::Common::find_git_root();
defined $git_root or die "extract-markdown: not inside a git repository\n";
chdir $git_root or die "extract-markdown: chdir $git_root: $!\n";

my $files;
if (@explicit_files) {
    $files = \@explicit_files;
} else {
    $files = tracked_files(sub {
        my ($p) = @_;
        # Symmetric with extract-perl.pl: a tracked symlink is a route for out-of-repo
        # content into the corpus and thence into a committed excerpt, since git stores
        # the target verbatim. This side previously had no symlink test at all.
        return 0 unless -f $p && !-l $p;
        return 0 unless $p =~ /\. md \z/;
        return 0 if $p =~ m{\A implementation-guide/};
        return 1;
    });
}
die "extract-markdown: empty corpus\n" unless @{$files};

# `--` before the paths: a tracked path beginning with `-` would otherwise parse as an
# option. Batched over the whole corpus — one spawn, not one per file.
my ($stdout, $exit) = run_capture($READER, 'sections', '--json', '--', @{$files});

# Exit 2 means an unreadable path and NO output at all — the whole batch is lost, not
# one file. Fail closed and name the recovery, rather than proceeding with a corpus
# silently reduced to nothing.
if ($exit == 2) {
    print {*STDERR} "extract-markdown: reader exited 2 (unreadable path). stdout is "
        . "empty by contract — the whole batch was discarded, not one file. Re-run "
        . "per file to identify the offender, then fix or exclude it.\n";
    exit 4;
}
# Exit 1 is batch-wide ("no file in the batch had a heading"), so it can only fire when
# every one of the ~100 files is headingless. A per-file headingless condition is an
# EMPTY headings array, checked below — never this exit code.
if ($exit == 1) {
    print {*STDERR} "extract-markdown: reader exited 1 — no file in the batch had a "
        . "heading. That is a corpus-selection failure, not a per-file condition.\n";
    exit 4;
}
die "extract-markdown: reader exited $exit\n" if $exit != 0;

my $data = JSON::PP->new->utf8(1)->decode($stdout);
# With a single path the reader returns the bare heading array; with more than one it
# returns [{file,headings},...]. Normalise so the rest of this script sees one shape.
if (ref $data eq 'ARRAY' && @{$data} && ref $data->[0] eq 'HASH'
    && !exists $data->[0]{file}) {
    $data = [{ file => $files->[0], headings => $data }];
}

my (@units, @recon);
my %stats = (files => 0, headingless => 0, sections => 0, preambles => 0, lines => 0);

for my $entry (@{$data}) {
    my $path = $entry->{file};
    my $headings = $entry->{headings} || [];
    my $lines = slurp_lines($path);
    my $n = scalar @{$lines};

    $stats{files}++;
    $stats{lines} += $n;
    $stats{headingless}++ unless @{$headings};

    my @spans;
    # Pre-first-heading content is a `preamble` unit. A headingless file is entirely
    # preamble, which is the same rule with no special case.
    my $first = @{$headings} ? $headings->[0]{line} : $n + 1;
    if ($first > 1) {
        push @spans, { start => 1, end => $first - 1, title => 'preamble',
                       level => 0, kind => 'preamble' };
    }
    for my $i (0 .. $#{$headings}) {
        my $start = $headings->[$i]{line};
        my $end = ($i < $#{$headings}) ? $headings->[$i + 1]{line} - 1 : $n;
        next if $end < $start;   # a heading on the last line spans itself; end==start
        push @spans, { start => $start, end => $end,
                       title => $headings->[$i]{title},
                       level => $headings->[$i]{level}, kind => 'section' };
    }

    my $assigned = 0;
    for my $s (@spans) {
        my @slice = @{$lines}[$s->{start} - 1 .. $s->{end} - 1];
        $assigned += scalar @slice;
        my $name = $s->{kind} eq 'preamble' ? 'preamble' : $s->{title};
        push @units, {
            id            => unit_id($path, $s->{start}, $name),
            path          => $path,
            line          => $s->{start},
            end_line      => $s->{end},
            name          => $name,
            level         => $s->{level},
            kind          => $s->{kind},
            text          => join("\n", @slice),
            n_lines       => scalar @slice,
            comment_lines => 0,
            contains      => [],
        };
        $s->{kind} eq 'preamble' ? $stats{preambles}++ : $stats{sections}++;
    }

    # Exact arithmetic identity under a flat partition: every line is in exactly one
    # unit. Any mismatch is a bug in the span derivation, not variance — so it is fatal
    # for that file rather than a logged discrepancy.
    if ($assigned != $n) {
        print {*STDERR} "extract-markdown: RECONCILIATION FAILURE in $path — "
            . "$assigned lines assigned to units, file has $n. The partition is not "
            . "exact; halting rather than embedding a corpus with lost or duplicated "
            . "text.\n";
        exit 3;
    }
    push @recon, { path => $path, lines => $n, units => scalar @spans,
                   headings => scalar @{$headings} };
}

my $out_path = "$out_dir/units.jsonl";
write_jsonl_atomic($out_path, \@units, $scratch);

my $summary = {
    corpus      => 'markdown',
    files       => $stats{files},
    lines       => $stats{lines},
    units       => scalar @units,
    sections    => $stats{sections},
    preambles   => $stats{preambles},
    headingless_files => $stats{headingless},
    partition   => 'flat: a section ends at the next heading of any level (see the '
                 . 'DEVIATION note in extract-markdown.pl)',
    reconciliation => 'exact identity, checked per file: sum of unit line-spans == '
                    . 'file line count. All files passed, else the run halted.',
    per_file    => \@recon,
    units_stamp => stage_stamp($out_path),
};

write_json_atomic("$out_dir/reconcile-markdown.json", $summary, $scratch);

print "extract-markdown: $stats{files} files, $stats{lines} lines, "
    . scalar(@units) . " units ($stats{sections} sections + $stats{preambles} "
    . "preambles; $stats{headingless} headingless files)\n";

exit 0;
