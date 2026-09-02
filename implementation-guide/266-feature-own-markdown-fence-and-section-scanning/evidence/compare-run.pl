#!/usr/bin/env perl
#
# compare-run.pl — the Task 266 comparison driver.
#
# Extracts the v1.1.265 baseline of .cwf/lib and .cwf/scripts, runs
# compare-capture.pl once against it and once against the working tree over the
# SAME corpus, and diffs the two captures.
#
# Run from the repository root:
#   implementation-guide/266-.../evidence/compare-run.pl [--baseline SHA]
use strict;
use warnings;
use utf8;
use Digest::SHA qw(sha256_hex);
use File::Basename qw(dirname);
use File::Spec;
use Getopt::Long;
use POSIX ();

my %o = (baseline => '6a981088');
GetOptions(\%o, 'baseline=s', 'keep') or die "bad options\n";

my $HERE = File::Spec->rel2abs(dirname(__FILE__));
my $ROOT = do {
    my ($rc, $out) = run('git', 'rev-parse', '--show-toplevel');
    die "not in a git repository\n" if $rc;
    chomp $out;
    $out;
};

# --- Scratch, and the guard triad --------------------------------------------
#
# The extracted tree becomes a CODE SOURCE (`use lib`), which
# .cwf/docs/conventions/tmp-paths.md rules out under the scratch root in terms.
# This is a stated deviation with a local mitigation, not a derivation that
# happens to land somewhere safe: the leaf-guard asymmetry is documented intent
# (`the leaf is intentionally left to the fail-closed write`) and already
# carries a BACKLOG entry from Task 239. Nothing is filed by this task.
my ($scratch, $kind) = do {
    unshift @INC, "$ROOT/.cwf/lib";
    require CWF::Common;
    CWF::Common::scratch_dir(266);
};
unless (defined $scratch && length $scratch) {
    my $hint = eval { CWF::Common::scratch_fail_hint($kind) } // '';
    die "cannot resolve scratch dir (kind=" . ($kind // '?') . ")$hint\n";
}

my $extract = "$scratch/compare-$$-" . time;

# 1. mkdir must SUCCEED, not find the directory already present. Creating it
#    fresh is what makes the mode assertion mean anything: on a directory that
#    already existed, a passing check says nothing about who wrote what into it
#    beforehand. scratch_dir does NOT supply this — its symlink rejection
#    applies to the base and the parent, and the leaf's mkdir sits behind an
#    `unless (-d)`, so a pre-existing leaf never reaches it.
mkdir $extract, 0700 or die "guard: mkdir $extract: $!\n";
# 2. not a symlink, and 3. no group/other bits.
my @st = lstat $extract or die "guard: lstat $extract: $!\n";
die "guard: $extract is a symlink\n" if -l _;
die sprintf("guard: %s is group/other accessible (%04o)\n", $extract, $st[2] & 07777)
    if $st[2] & 0077;

# --- Extract the baseline ----------------------------------------------------
#
# `git archive` extraction is NOT a checkout, so worktree-process.md does not
# bind: an archive has no .git and no working tree. (The guarded
# EnterWorktree/ExitWorktree path cannot be used here at all — it has one
# creation call with no per-call ref parameter, `worktree.baseRef: head` is
# pinned in committed project settings, and the raw `git worktree add <commit>`
# workaround is prohibited.)
my $before = porcelain();

my $tar = "$extract/baseline.tar";
{
    # `.cwf` wholesale, not just lib+scripts: the apply-artefacts axis runs each
    # pass's helper against that pass's OWN install-manifest and templates, so
    # the baseline is not handed a manifest its allowlist rejects.
    my ($rc, $out) = run('git', 'archive', $o{baseline},
                         '--output', $tar, '--', '.cwf');
    die "git archive failed: $out\n" if $rc;
}
{
    # `-C $extract` is LOAD-BEARING, not tidiness. The archive's members are
    # relative `.cwf/lib/...` paths and the cwd here is the repo root, so a bare
    # `tar -xf` would extract over the LIVE tree — silently replacing the
    # implementation with its baseline, after which this comparison would run
    # baseline against baseline, report zero deltas on every axis, and pass
    # vacuously while the work was gone from the working tree.
    my ($rc, $out) = run('tar', '-xf', $tar, '-C', $extract);
    die "tar failed: $out\n" if $rc;
}

# Assert the extraction landed where it was aimed, and nowhere else.
die "extraction missing $extract/.cwf/lib/CWF/MarkdownParser.pm\n"
    unless -f "$extract/.cwf/lib/CWF/MarkdownParser.pm";
my $after = porcelain();
die "extraction modified the working tree:\nbefore:\n$before\nafter:\n$after\n"
    unless $before eq $after;

# --- Two passes, separate processes ------------------------------------------

my %cap;
for my $pass (['before', $extract, "$extract/.cwf/scripts/command-helpers"],
              ['after',  $ROOT,    "$ROOT/.cwf/scripts/command-helpers"]) {
    my ($name, $source, $scripts) = @$pass;
    my $out = "$extract/capture-$name.tsv";
    my ($rc, $log) = run("$HERE/compare-capture.pl",
        '--lib', "$source/.cwf/lib", '--scripts', $scripts,
        '--root', $ROOT, '--source', $source, '--out', $out);
    die "$name pass failed (rc=$rc):\n$log\n" if $rc;
    $cap{$name} = $out;
    print "$name pass: $out\n";
}

# --- The negative control ----------------------------------------------------
#
# The failure mode of this run is a CLEAN BILL OF HEALTH. Every plausible
# operator error — tar not extracted, @INC ordered wrong, both passes in one
# process where %INC caches the first CWF::MarkdownParser — produces zero
# deltas, which the blocking gate reads as a pass. A gate that cannot tell "no
# difference" from "same library twice" is not a gate.
my %control;
for my $name (sort keys %cap) {
    open my $fh, '<:raw', $cap{$name} or die "$cap{$name}: $!\n";
    while (my $l = <$fh>) {
        chomp $l;
        my ($axis, $key, $val) = split /\t/, $l, 3;
        $control{$name}{$key} = $val if ($axis // '') eq 'control';
    }
    close $fh;
}
die "NEGATIVE CONTROL FAILED: both passes loaded the same MarkdownParser\n"
    . "  before: $control{before}{markdownparser_path}\n"
    . "  after:  $control{after}{markdownparser_path}\n"
    if ($control{before}{markdownparser_sha256} // 'x')
    eq ($control{after}{markdownparser_sha256}  // 'y');

print "negative control OK:\n";
printf "  before %s\n         %s\n", $control{before}{markdownparser_path},
    $control{before}{markdownparser_sha256};
printf "  after  %s\n         %s\n", $control{after}{markdownparser_path},
    $control{after}{markdownparser_sha256};

# --- Diff --------------------------------------------------------------------

my (%b, %a, %axis);
load($cap{before}, \%b, \%axis);
load($cap{after},  \%a, \%axis);

# --- The corpus floor --------------------------------------------------------
#
# The negative control above defeats one vacuous pass (same library twice); this
# defeats the other. `corpus/count` entered the diff as an ordinary compared
# value, so a corpus of ZERO is 0 in both passes -- no delta, no blocking rule,
# "no blocking-class deltas", exit 0. Every axis could be empty and the gate
# would still report a pass, because agreement between two empty captures is
# indistinguishable from agreement between two full ones.
#
# The count is therefore asserted, not merely compared. The floor is deliberately
# a floor and not an exact number: the corpus is every tracked *.md file, which
# legitimately grows and shrinks with each later commit, so an equality check
# would go stale and be relaxed away. t/markdown-fences.t makes the same
# assertion over the same corpus for the same reason.
my $CORPUS_FLOOR = 100;
for my $pass (qw(before after)) {
    my $h = $pass eq 'before' ? \%b : \%a;
    my $n = $h->{"corpus\tcount"};
    die "CORPUS CHECK FAILED: the $pass pass recorded no corpus/count at all;\n"
      . "  the capture did not reach the enumeration, so every axis below it is\n"
      . "  empty and any 'no delta' result is vacuous\n"
        unless defined $n;
    die "CORPUS CHECK FAILED: the $pass pass enumerated $n markdown files,\n"
      . "  below the floor of $CORPUS_FLOOR. A short or empty corpus produces\n"
      . "  zero deltas for the worst possible reason.\n"
        unless $n =~ /\A[0-9]+\z/ && $n >= $CORPUS_FLOOR;
}
printf "corpus OK: %s files before, %s after\n",
    $b{"corpus\tcount"}, $a{"corpus\tcount"};

# --- The sentinels are ASSERTED, not merely recorded -------------------------
#
# compare-capture.pl records 'DIED' where a validator threw and `<key>|skipped`
# where a fixture could not be built. Both were introduced to keep "never ran"
# apart from "ran clean" -- but recording a sentinel only makes it visible to a
# human reading the TSV. The GATE compares values, and an environmental cause
# produces the SAME sentinel in both passes, so it yields no delta and the run
# exits 0 with axis 5 and three fixture families never having executed.
#
# That is the identical vacuous-pass shape the corpus floor above closes, one
# level up, and it is the shape this whole exercise keeps rediscovering: a
# check that records the right thing and asserts nothing.
my @never_ran;
for my $pass (qw(before after)) {
    my $h = $pass eq 'before' ? \%b : \%a;
    for my $k (sort keys %$h) {
        push @never_ran, "$pass: $k = DIED"
            if defined $h->{$k} && $h->{$k} eq 'DIED';
        push @never_ran, "$pass: $k = $h->{$k}"
            if $k =~ /\|skipped\z/;
    }
}
if (@never_ran) {
    print "\n=== DID NOT RUN (" . scalar(@never_ran) . ") ===\n";
    print "  $_\n" for @never_ran;
    die "ABORTING: a validator died or a fixture was skipped, so part of the\n"
      . "  comparison never executed. Both passes record the same sentinel, so\n"
      . "  this produces NO delta and would otherwise read as a clean gate.\n";
}
print "no DIED or skipped sentinels: every axis and fixture actually ran\n";

my @delta;
for my $k (sort keys %{{ %b, %a }}) {
    my ($bv, $av) = ($b{$k}, $a{$k});
    next if defined $bv && defined $av && $bv eq $av;
    push @delta, [$axis{$k} // '?', $k, $bv // '(absent)', $av // '(absent)'];
}

my %by_axis;
$by_axis{ $_->[0] }++ for @delta;

print "\n=== deltas: " . scalar(@delta) . " ===\n";
printf "  %-22s %d\n", $_, $by_axis{$_} for sort keys %by_axis;

# Two delta classes are regressions BY DEFINITION and block until dispositioned.
my @blocking;
for my $d (@delta) {
    my ($axis, $key, $bv, $av) = @$d;
    # A review_complete 0 -> 1 delta: the anchor would advance past unreviewed
    # code. An explanation does not discharge one.
    push @blocking, "review_complete 0->1: $key"
        if $axis eq '3-review-complete' && ($bv // '') eq '0' && ($av // '') eq '1';
    # A field-extraction delta whose AFTER value is Unknown. Correct per the
    # rule, and still blocking: the observable effect is a task's status
    # vanishing into StatusAggregator's warning-suppressed 0%.
    push @blocking, "field -> Unknown: $key"
        if $axis eq '1-field' && ($av // '') eq 'Unknown' && ($bv // '') ne 'Unknown';
}

open my $rep, '>:raw', "$extract/deltas.tsv" or die "$!\n";
print $rep join("\t", @$_), "\n" for @delta;
close $rep;
print "\nfull delta list: $extract/deltas.tsv\n";

if (@blocking) {
    print "\n=== BLOCKING (" . scalar(@blocking) . ") ===\n";
    print "  $_\n" for @blocking;
    exit 1;
}
print "\nno blocking-class deltas\n";
exit 0;

# --- helpers -----------------------------------------------------------------

sub load {
    my ($path, $h, $ax) = @_;
    open my $fh, '<:raw', $path or die "$path: $!\n";
    while (my $l = <$fh>) {
        chomp $l;
        my ($axis, $key, $val) = split /\t/, $l, 3;
        next if ($axis // '') eq 'control' || ($axis // '') eq 'timing';
        $h->{"$axis\t$key"} = $val;
        $ax->{"$axis\t$key"} = $axis;
    }
    close $fh;
}

sub porcelain {
    my ($rc, $out) = run('git', 'status', '--porcelain', '--', '.cwf/lib', '.cwf/scripts');
    die "git status failed\n" if $rc;
    return $out;
}

sub run {
    my @cmd = @_;
    pipe(my $r, my $w) or die "pipe: $!\n";
    my $pid = fork();
    die "fork: $!\n" unless defined $pid;
    unless ($pid) {
        close $r;
        open STDOUT, '>&', $w or POSIX::_exit(127);
        open STDERR, '>&', $w or POSIX::_exit(127);
        exec { $cmd[0] } @cmd or POSIX::_exit(127);
    }
    close $w;
    my $out = do { local $/; <$r> };
    close $r;
    waitpid $pid, 0;
    return ($? >> 8, defined $out ? $out : '');
}
