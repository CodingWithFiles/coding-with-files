#!/usr/bin/env perl
#
# security-review-classify.t - Unit tests for
# .cwf/scripts/command-helpers/security-review-classify
#
# Feeds synthetic subagent-output fixtures to the classifier on stdin and
# asserts the canonical token printed on stdout. These are the deterministic
# acceptance evidence for the Task 162 misclassification fix.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempfile tempdir);
use FindBin;

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/security-review-classify";

# Run the classifier with $input on stdin. Returns ($token, $exit).
sub classify {
    my ($input) = @_;
    my ($fh, $path) = tempfile(UNLINK => 1);
    binmode $fh, ':raw';
    print $fh $input;
    close $fh;
    my $out = `'$HELPER' < '$path'`;
    my $exit = $? >> 8;
    $out =~ s/\n\z// if defined $out;
    return ($out // '', $exit);
}

# Write $content to $path (raw). For building discovery-mode fixtures.
sub writef {
    my ($path, $content) = @_;
    open my $fh, '>', $path or die "writef $path: $!";
    binmode $fh, ':raw';
    print $fh $content;
    close $fh;
}

# Run the classifier in discovery mode. Returns ($stdout, $stderr, $exit).
#
# $expect (Task 239) is the --expect roster. It is REQUIRED by the helper, so
# when a caller does not supply one this derives it from the reports actually
# present — which yields no `missing:` lines and therefore preserves the exact
# stdout the pre-239 classification cases assert. Cases that are ABOUT the
# reconciliation pass an explicit roster; cases about classification do not.
sub discover {
    my ($dir, $phase, $expect) = @_;
    unless (defined $expect) {
        opendir(my $dh, $dir) or die "opendir $dir: $!";
        # Mirror the helper's own filter (regular, non-symlink), so a fixture
        # that deliberately plants a symlink or subdir does not land in the
        # derived roster and produce a spurious `missing:` line.
        my @who = sort
                  grep { defined }
                  map  { /^(.+)-review-output-\Q$phase\E\.out$/
                             && -f "$dir/$_" && ! -l "$dir/$_" ? $1 : undef }
                  readdir $dh;
        closedir $dh;
        $expect = join ',', @who;
        # No reports at all: pass a roster naming nobody who could be missing is
        # impossible (the flag requires a name), so use a placeholder and let the
        # caller assert on the classification lines rather than raw emptiness.
        $expect = 'nobody' unless length $expect;
    }
    my ($efh, $epath) = tempfile(UNLINK => 1);
    close $efh;
    my $out = `'$HELPER' --dir '$dir' --phase '$phase' --expect '$expect' 2>'$epath'`;
    my $exit = $? >> 8;
    open my $e, '<', $epath or die "read stderr: $!";
    my $err = do { local $/; <$e> };
    close $e;
    $out //= '';
    # `run-attribution:` (Task 273) is emitted on EVERY discovery run — unlike
    # `changeset-context:`, which prints only when there is a changeset artefact
    # to describe. It is split out here and returned as a fourth value so the
    # classification cases below keep asserting the exact reviewer lines they
    # are about; the attribution line has cases of its own further down.
    my $attr;
    $attr = $1 if $out =~ s/^run-attribution: (.*)\n//m;
    return ($out, $err // '', $exit, $attr);
}

# Convenience: a clean cwf-review block with the given state.
sub block {
    my ($state) = @_;
    return "```cwf-review\nstate: $state\n```\n";
}

# ----- TC-C1: the core bug fix — clean verdict after heavy prose -----------
{
    my $input = join("\n",
        ("Reviewing the changeset for FR4(a-e) concerns.") x 1,
        "",
        "Category (a) bash injection: no single-string system() calls; all spawns",
        "use list form. Category (b): git output consumed with -z. Category (c):",
        "{arguments} is parsed by helper scripts, free-text is advisory. Category",
        "(d): no new env vars. Category (e): no copy-risky patterns introduced.",
        "",
        "Conclusion: the diff is clean.",
        "",
    ) . block('no findings');
    my ($tok, $exit) = classify($input);
    is($tok, 'no findings', 'TC-C1: clean verdict after heavy reasoning prose');
    is($exit, 0, 'TC-C1: exit 0');
}

# ----- TC-C2 / TC-C3: findings / error states -----------------------------
{
    my ($tok) = classify("Some prose.\n" . block('findings'));
    is($tok, 'findings', 'TC-C2: state: findings -> findings');
}
{
    my ($tok) = classify("Some prose.\n" . block('error'));
    is($tok, 'error', 'TC-C3: state: error -> error');
}

# ----- TC-C4: markdown tolerance around the block --------------------------
{
    my $input = "**Bold heading**\n\n> a blockquoted note `with code`\n\n"
              . block('no findings')
              . "\n_trailing italic prose_\n";
    my ($tok) = classify($input);
    is($tok, 'no findings', 'TC-C4: surrounding markdown noise tolerated');
}

# ----- TC-C5 / TC-C6: empty / prose-only -> error --------------------------
{
    my ($tok, $exit) = classify('');
    is($tok, 'error', 'TC-C5: empty stdin -> error');
    is($exit, 0, 'TC-C5: exit 0 even for error token');
}
{
    my ($tok) = classify("Lots of analysis but no verdict block at all.\n");
    is($tok, 'error', 'TC-C6: prose only, zero blocks -> error');
}

# ----- TC-C7: invalid state value -> error ---------------------------------
{
    my ($tok) = classify(block('clean'));
    is($tok, 'error', 'TC-C7: invalid state value (clean) -> error');
}

# ----- TC-C8: empty/whitespace state -> error (not silently dropped) -------
{
    my ($tok) = classify("```cwf-review\nstate:   \n```\n");
    is($tok, 'error', 'TC-C8: whitespace-only state -> error');
}

# ----- TC-C9: unterminated fence -> error ----------------------------------
{
    my ($tok) = classify("```cwf-review\nstate: no findings\n");
    is($tok, 'error', 'TC-C9: unterminated fence -> error');
}

# ----- TC-C10 / TC-C11: two valid blocks -> error --------------------------
{
    my ($tok) = classify(block('no findings') . "between\n" . block('no findings'));
    is($tok, 'error', 'TC-C10: two valid blocks (same state) -> error');
}
{
    my ($tok) = classify(block('no findings') . "between\n" . block('findings'));
    is($tok, 'error', 'TC-C11: two valid blocks (conflicting) -> error');
}

# ----- TC-C12: echoed non-token example safeguard --------------------------
{
    # Echoed worked example alone -> error (placeholder never validates).
    my ($tok) = classify(block('<no findings|findings|error>'));
    is($tok, 'error', 'TC-C12a: echoed example alone -> error');
}
{
    # Echoed example alongside exactly one real valid block -> the real state.
    my $input = "Here is the format I will use:\n"
              . block('<no findings|findings|error>')
              . "\nAnd my actual verdict:\n"
              . block('no findings');
    my ($tok) = classify($input);
    is($tok, 'no findings', 'TC-C12b: echoed example + one real block -> real state');
}

# ----- TC-C13: case / whitespace normalisation -----------------------------
{
    my ($tok) = classify("```cwf-review\nState:  NO FINDINGS \n```\n");
    is($tok, 'no findings', 'TC-C13: case + whitespace normalised');
}

# ----- TC-C14: --help -------------------------------------------------------
{
    my $out = `'$HELPER' --help`;
    my $exit = $? >> 8;
    like($out, qr/Usage:/, 'TC-C14: --help prints usage');
    is($exit, 0, 'TC-C14: --help exit 0');
}

# ===== Discovery mode (--dir/--phase) ======================================

# ----- TC-D1: happy path — mixed states, lexical order ---------------------
{
    my $dir = tempdir(CLEANUP => 1);
    writef("$dir/best-practice-review-output-implementation-exec.out", block('findings'));
    writef("$dir/security-review-output-implementation-exec.out",      block('no findings'));
    writef("$dir/improvements-review-output-implementation-exec.out",  "prose only, no block\n");
    my ($out, $err, $exit) = discover($dir, 'implementation-exec');
    is($out,
       "best-practice: findings\nimprovements: error\nsecurity: no findings\n",
       'TC-D1: three reviewers classified in lexical filename order');
    is($exit, 0, 'TC-D1: exit 0');
}

# ----- TC-D2: phase scoping — testing-exec and -changeset- excluded --------
{
    my $dir = tempdir(CLEANUP => 1);
    writef("$dir/best-practice-review-output-implementation-exec.out", block('findings'));
    writef("$dir/security-review-output-implementation-exec.out",      block('no findings'));
    writef("$dir/improvements-review-output-implementation-exec.out",  "prose only\n");
    writef("$dir/security-review-output-testing-exec.out",             block('findings'));
    writef("$dir/security-review-changeset-implementation-exec.out",   block('findings'));
    my ($out) = discover($dir, 'implementation-exec');
    # A `changeset-context:` line is appended. This fixture's changeset artefact
    # carries no context block, so `absent` is the correct report — the
    # -changeset- file still contributes no CLASSIFICATION line, which is what
    # this case is about.
    is($out,
       "best-practice: findings\nimprovements: error\nsecurity: no findings\n"
       . "changeset-context: absent\n",
       'TC-D2: other-phase and -changeset- files contribute no classification line');
}

# ----- TC-D3: zero matches — no classification lines, stderr warning, exit 0 -
# Task 239 changed what "nothing matched" looks like on stdout: with --expect now
# mandatory, a zero-match run reports each expected reviewer as `missing:` rather
# than printing nothing. Silence is exactly what this task removed, so the
# assertion is on the absence of CLASSIFICATION lines, not on empty output.
{
    my $dir = tempdir(CLEANUP => 1);
    writef("$dir/unrelated.txt", "noise\n");
    my ($out, $err, $exit) = discover($dir, 'implementation-exec');
    is(scalar(grep { !/^missing: / && /\S/ } split /\n/, $out), 0,
       'TC-D3: no classification lines when nothing matches');
    is($out, "missing: nobody\n", 'TC-D3: the expected reviewer is reported missing');
    like($err,
         qr/\[CWF\] WARNING:.*no \*-review-output-implementation-exec\.out files/,
         'TC-D3: stderr warning names dir and phase');
    is($exit, 0, 'TC-D3: exit 0');
}

# ----- TC-D4: symlink / non-regular -> `error`, never followed (Task 243) ---
#
# These used to be SKIPPED by an `-f && ! -l` filter, which then produced a
# `missing:` line — reporting a planted symlink as "this reviewer never wrote a
# report". It is the opposite: something IS at the report path, and swapping a
# report for a symlink is the substitution this helper is the last reader
# before. The symlink here points at a `findings` report; the assertion is that
# the token is `error` and NOT `findings`, i.e. the link was never followed.
{
    my $dir = tempdir(CLEANUP => 1);
    writef("$dir/security-review-output-implementation-exec.out", block('no findings'));
    writef("$dir/target.txt", block('findings'));
    my $sym = "$dir/improvements-review-output-implementation-exec.out";
    my $symok = eval { symlink("$dir/target.txt", $sym); 1 };
    mkdir "$dir/robustness-review-output-implementation-exec.out";   # matching subdir
    my ($out) = discover($dir, 'implementation-exec',
                         'security,improvements,robustness');
  SKIP: {
        skip "symlink unsupported on this platform", 3 unless $symok && -l $sym;
        like($out, qr/^improvements: error$/m,
             'TC-D4: symlinked report classifies error, never followed');
        unlike($out, qr/^improvements: findings$/m,
               'TC-D4: the symlink referent was NOT read');
        like($out, qr/^robustness: error$/m,
             'TC-D4: matching subdir classifies error, not silently skipped');
    }
}

# ----- TC-D4b: last valid block wins in FILE mode, stdin stays strict -------
#
# A captured report may legitimately quote a cwf-review block in its prose (a
# reviewer reviewing this very changeset does exactly that). Under the strict
# rule the quoted block turned a real verdict into `error`. File mode takes the
# LAST block — the contract puts the verdict last. stdin mode is unchanged.
{
    my $dir = tempdir(CLEANUP => 1);
    my $two = "Prose that quotes an example:\n\n"
            . block('error') . "\n...and then the real verdict:\n\n"
            . block('findings');
    writef("$dir/security-review-output-implementation-exec.out", $two);
    my ($out) = discover($dir, 'implementation-exec', 'security');
    is($out, "security: findings\n",
       'TC-D4b: file mode takes the last valid block');

    my ($sout) = classify($two);
    is($sout, 'error',
       'TC-D4b: stdin mode stays strict — two blocks are still error');
}

# ----- TC-D5: per-file open failure -> error line, not dropped -------------
{
    my $dir = tempdir(CLEANUP => 1);
    my $f = "$dir/security-review-output-implementation-exec.out";
    writef($f, block('no findings'));
    chmod 0, $f;
    my ($out, $err, $exit) = discover($dir, 'implementation-exec');
  SKIP: {
        skip "running as root bypasses mode bits", 2 if $> == 0;
        is($out, "security: error\n",
           'TC-D5: unreadable matched file yields error line, not a silent drop');
        like($err, qr/\[CWF\] WARNING:.*cannot read/,
             'TC-D5: stderr warning on read failure');
    }
    chmod 0700, $f;   # restore so CLEANUP can remove it
}

# ----- TC-D6: argument errors ----------------------------------------------
{
    my $dir = tempdir(CLEANUP => 1);
    `'$HELPER' --dir '$dir' 2>/dev/null`;
    is($? >> 8, 1, 'TC-D6a: --dir without --phase -> exit 1');
    `'$HELPER' --phase implementation-exec 2>/dev/null`;
    is($? >> 8, 1, 'TC-D6b: --phase without --dir -> exit 1');
    `'$HELPER' --bogus 2>/dev/null`;
    is($? >> 8, 1, 'TC-D6c: unknown flag -> exit 1');
}

#==============================================================================
# --expect / reconciliation (Task 239)
#==============================================================================

# Run with an explicit argv, bypassing discover()'s roster derivation.
# Returns ($stdout, $stderr, $exit).
sub run_argv {
    my (@args) = @_;
    my ($efh, $epath) = tempfile(UNLINK => 1);
    close $efh;
    my $cmd = join ' ', map { "'$_'" } ($HELPER, @args);
    my $out = `$cmd 2>'$epath'`;
    my $exit = $? >> 8;
    open my $e, '<', $epath or die $!;
    my $err = do { local $/; <$e> };
    close $e;
    return ($out // '', $err // '', $exit);
}

# ----- TC-12: shortfall is reported ---------------------------------------
{
    my $dir = tempdir(CLEANUP => 1);
    writef("$dir/security-review-output-implementation-exec.out",     block('no findings'));
    writef("$dir/improvements-review-output-implementation-exec.out", block('findings'));
    writef("$dir/robustness-review-output-implementation-exec.out",   block('no findings'));

    my ($out, $err, $exit) = discover($dir, 'implementation-exec',
        'best-practice,improvements,misalignment,robustness,security');
    is($exit, 0, 'TC-12: exit 0 — the lines are the signal, not the exit code');
    my @lines = split /\n/, $out;
    is_deeply([grep { /^missing: / } @lines],
              ['missing: best-practice', 'missing: misalignment'],
              'TC-12: one missing: line per expected reviewer with no report');
    is(scalar(grep { /^(security|improvements|robustness): / } @lines), 3,
       'TC-12: the three present reviewers still classify normally');
}

# ----- TC-13: --expect is mandatory in discovery mode ---------------------
{
    my $dir = tempdir(CLEANUP => 1);
    writef("$dir/security-review-output-implementation-exec.out", block('no findings'));
    my ($out, $err, $exit) = run_argv('--dir', $dir, '--phase', 'implementation-exec');
    is($exit, 1, 'TC-13: exit 1 without --expect');
    is($out, '', 'TC-13: no token lines — NOT a silent revert to the old behaviour');
    like($err, qr/--expect is required/, 'TC-13: names the missing flag');
    like($err, qr/Usage:/, 'TC-13: usage on stderr');
}

# ----- TC-14: --expect grammar --------------------------------------------
{
    my $dir = tempdir(CLEANUP => 1);
    writef("$dir/security-review-output-implementation-exec.out", block('no findings'));

    my ($o1, $e1, $x1) = run_argv('--dir', $dir, '--phase', 'implementation-exec',
                                  '--expect=security,improvements');
    is($x1, 0, 'TC-14: --expect=a,b accepted');
    like($o1, qr/^missing: improvements$/m, 'TC-14: =form reconciles');

    my ($o2, $e2, $x2) = run_argv('--dir', $dir, '--phase', 'implementation-exec',
                                  '--expect', 'security,improvements');
    is($x2, 0, 'TC-14: --expect a,b (separate argv) accepted');
    like($o2, qr/^missing: improvements$/m, 'TC-14: separate-argv form reconciles');

    for my $bad ('a,,b', 'a,', 'sec urity', 'sec/urity', '../etc', 'Security') {
        my ($o, $e, $x) = run_argv('--dir', $dir, '--phase', 'implementation-exec',
                                   "--expect=$bad");
        is($x, 1, "TC-14: '$bad' rejected");
        is($o, '', "TC-14: '$bad' forms no output");
    }

    my ($o3, $e3, $x3) = run_argv('--dir', $dir, '--phase', 'implementation-exec', '--expect');
    is($x3, 1, 'TC-14: --expect with no value is a usage error');
}

# ----- TC-15: usage() names --expect --------------------------------------
{
    my ($out, $err, $exit) = run_argv('--help');
    is($exit, 0, 'TC-15: --help exits 0');
    like($out, qr/--expect/, 'TC-15: help names --expect (interface and help cannot drift)');
}

# ----- TC-16: stdin mode is unchanged, and rejects --expect ---------------
{
    my ($tok, $exit) = classify(block('findings'));
    is($tok, 'findings', 'TC-16: stdin mode unchanged (regression)');
    is($exit, 0, 'TC-16: stdin mode exit 0');

    my ($o, $e, $x) = run_argv('--expect=security');
    is($x, 1, 'TC-16: --expect without --dir is a usage error');
}

# ----- TC-17: an unreadable --dir still reconciles -------------------------
# The opendir-failure branch is the one input where NOTHING can be read, so it
# is where silence is most dangerous: the caller keys on printed lines and on a
# non-zero exit, and a bare `exit 0` with empty stdout gives it neither. Every
# expected reviewer must still be reported missing.
{
    my $gone = tempdir(CLEANUP => 1) . '/no-such-dir';
    ok(! -e $gone, 'TC-17: precondition — dir does not exist');

    my ($o, $e, $x) = run_argv('--dir', $gone, '--phase', 'implementation-exec',
                               '--expect', 'security,improvements,robustness');

    is($x, 0, 'TC-17: exit stays 0 (shortfall is a reportable state, not a usage error)');
    like($e, qr/cannot open dir/, 'TC-17: the failure itself is still warned about');

    my @missing = sort ($o =~ /^missing: (\S+)$/mg);
    is_deeply(\@missing, [qw(improvements robustness security)],
              'TC-17: every expected reviewer is reported missing, not silently dropped');
    unlike($o, qr/^\S+: (?:no findings|findings|error)$/m,
           'TC-17: no classification lines invented for reports that could not be read');
}

# ----- TC28: the context block is detected, or its absence reported ---------
# The changeset handed to the reviewers declares its own anchor, the prior
# review verdicts it carries and every exclusion it applied, in a block at its
# head. That block is also the only evidence the disclosure ran. An absent block
# means the reviewers saw a changeset with no record of what it left out —
# coverage is fine, the disclosure is not. This detector lives here, in the one
# helper that runs exactly once per REDUCE, rather than in session-cached SKILL
# prose.
{
    my $mk = sub {
        my ($body) = @_;
        my $dir = tempdir(CLEANUP => 1);
        writef("$dir/security-review-output-implementation-exec.out", block('no findings'));
        writef("$dir/security-review-changeset-implementation-exec.out", $body) if defined $body;
        return $dir;
    };

    my $diff = "diff --git a/x b/x\n--- a/x\n+++ b/x\n@@ -0,0 +1 @@\n+x\n";
    my $ctx  = "# changeset-context: v1 d\n# changeset-context: end\n";

    my ($o) = discover($mk->("$ctx$diff"), 'implementation-exec', 'security');
    like($o, qr/^changeset-context: present$/m, 'TC28: a block present is reported present');

    ($o) = discover($mk->($diff), 'implementation-exec', 'security');
    like($o, qr/^changeset-context: absent$/m,
         'TC28: a changeset with no block is reported absent');

    # A BLOCK-ONLY artefact is the empty changeset now: the block is
    # unconditional, so `present` is the correct report and the emptiness lives
    # on the confirmation line's count instead.
    ($o) = discover($mk->($ctx), 'implementation-exec', 'security');
    like($o, qr/^changeset-context: present$/m,
         'TC28: a block-only artefact — the empty changeset — still reports present');

    # An EMPTY artefact used to mean "nothing to annotate". It cannot mean that
    # any more: the block is written before anything else, so zero bytes means
    # the block did not run. Reading it as silence would retire the detector in
    # exactly the case it exists for.
    ($o) = discover($mk->(''), 'implementation-exec', 'security');
    like($o, qr/^changeset-context: absent$/m,
         'TC28: a zero-byte artefact is absent, not silence');

    # No artefact at all: nothing to describe, so no line. Printing one
    # unconditionally would change stdout for every caller that never had a
    # changeset — six existing cases assert exactly that.
    ($o) = discover($mk->(undef), 'implementation-exec', 'security');
    unlike($o, qr/^changeset-context:/m, 'TC28: an absent artefact says nothing');

    # A marker anywhere but the head is not a block. Position is part of the
    # contract; matching anywhere would rest on the incidental fact that a
    # unified diff cannot put a '#' at column 0.
    ($o) = discover($mk->("$diff# changeset-context: v1 d\n"),
                    'implementation-exec', 'security');
    like($o, qr/^changeset-context: absent$/m, 'TC28: the marker must be at the head');

    # An unreadable artefact must NOT degrade to the one state that prints
    # nothing — that would make a planted symlink remove the disclosure.
    SKIP: {
        skip 'running as root: chmod 0 does not deny read', 1 if $> == 0;
        my $d = $mk->($diff);
        chmod 0, "$d/security-review-changeset-implementation-exec.out";
        my ($u) = discover($d, 'implementation-exec', 'security');
        chmod 0600, "$d/security-review-changeset-implementation-exec.out";
        like($u, qr/^changeset-context: unreadable$/m,
             'TC28: an unreadable artefact escalates rather than vanishing');
    }

    # A DANGLING symlink is the case `-e` alone misses: -e follows symlinks, so
    # a missing target fails it, the loop falls through, and the state becomes
    # the one that prints nothing. The chmod-0 row above never reaches this
    # branch, because that file exists.
    {
        my $d = $mk->(undef);
        symlink "$d/nonexistent-target",
                "$d/security-review-changeset-implementation-exec.out"
            or skip_dangling();
        my ($s) = discover($d, 'implementation-exec', 'security');
        like($s, qr/^changeset-context: unreadable$/m,
             'TC28: a dangling symlink is reported, not silently skipped');
    }
    sub skip_dangling { }

    # Re-cased by Task 275.2. This used to assert the doc-scoped artefact was
    # preferred, on the premise that over-cap reviewers read it; since Task 275
    # no reviewer runs over the cap and no -docs.out is written. A stale one from
    # a pre-275 run, carrying a block, must not mask a primary that has none.
    my $dir = tempdir(CLEANUP => 1);
    writef("$dir/security-review-output-implementation-exec.out", block('no findings'));
    writef("$dir/security-review-changeset-implementation-exec.out", $diff);
    writef("$dir/security-review-changeset-implementation-exec-docs.out", "$ctx$diff");
    ($o) = discover($dir, 'implementation-exec', 'security');
    like($o, qr/^changeset-context: absent$/m,
         'TC28: a stale -docs.out never decides the state; the primary does');
}

#==============================================================================
# Run attribution (Task 273) — TC-21..TC-27
#==============================================================================
#
# Every case here runs the helper with cwd inside a THROWAWAY git repo, so the
# marker and ledger it reads are that repo's, never this one's. Without the
# chdir the helper would read the live scratch parent — where a real review
# round's marker sits while `prove` runs.
{
    require File::Path;
    require Cwd;
    use lib "$FindBin::Bin/../.cwf/lib";
    require CWF::Common;
    # Named once below; the explicit reference silences the "used only once"
    # warning without importing anything.
    our $SCRATCH_BASE_REF = \$CWF::Common::SCRATCH_BASE;

    my @SCRATCH_LITTER;
    my $mk_round = sub {
        my (%o) = @_;
        my $repo = tempdir(CLEANUP => 1);
        system("cd '$repo' && git init -q 2>/dev/null") == 0 or die 'git init';
        my $root = `cd '$repo' && git rev-parse --show-toplevel 2>/dev/null`;
        chomp $root;
        (my $dashed = $root) =~ s{/}{-}g;
        my $parent = "$CWF::Common::SCRATCH_BASE/cwf$dashed";
        my $leaf   = "$parent/task-" . ($o{dir_task} // '273');
        File::Path::make_path($leaf);
        push @SCRATCH_LITTER, $parent;
        if ($o{marker}) {
            open my $fh, '>', "$parent/changeset-review-run" or die $!;
            print {$fh} $o{marker};
            close $fh;
        }
        if ($o{ledger}) {
            open my $fh, '>', "$parent/review-run-ledger" or die $!;
            print {$fh} $o{ledger};
            close $fh;
        }
        return ($repo, $leaf, $parent);
    };
    my $run_in = sub {
        my ($repo, $dir, $phase, $expect) = @_;
        my $out = `cd '$repo' && '$HELPER' --dir '$dir' --phase '$phase' --expect '$expect' 2>/dev/null`;
        $out //= '';
        my $attr;
        $attr = $1 if $out =~ s/^run-attribution: (.*)\n//m;
        return ($out, $attr);
    };
    my $report = sub {
        my ($leaf, $who, $phase, $mtime) = @_;
        my $p = "$leaf/$who-review-output-$phase.out";
        open my $fh, '>', $p or die $!;
        print {$fh} "```cwf-review\nstate: findings\n```\n";
        close $fh;
        utime($mtime, $mtime, $p) or die $! if defined $mtime;
    };
    my $NOW  = time;
    my $RUN  = sprintf('%d-1-abcdef01', $NOW - 60);

    # ----- TC-21/22: both sides of the report-age edge ---------------------
    {
        my ($repo, $leaf) = $mk_round->(
            marker => "task=273\nphase=implementation-exec\nrun=$RUN\n",
            ledger => "agent_id=a1 run=$RUN\n");
        $report->($leaf, 'security',     'implementation-exec', $NOW - 3600);  # before the run
        $report->($leaf, 'improvements', 'implementation-exec', $NOW - 10);    # during it
        my ($out, $attr) = $run_in->($repo, $leaf, 'implementation-exec',
                                     'security,improvements');
        is($attr, 'ok', 'TC-21/22: attribution is available');
        like($out, qr/^improvements: findings$/m,
             'TC-22: a report written DURING the run is classified');
        like($out, qr/^missing: security$/m,
             'TC-21: a report PREDATING the run is not counted — it gets a missing: line');
        unlike($out, qr/^security: /m,
               'TC-21: and no verdict is printed for it');
    }

    # ----- TC-23/24: the marker names another task, or another phase -------
    {
        my ($repo, $leaf) = $mk_round->(
            marker => "task=999\nphase=implementation-exec\nrun=$RUN\n",
            ledger => "agent_id=a1 run=$RUN\n");
        $report->($leaf, 'security', 'implementation-exec', $NOW - 3600);
        my ($out, $attr) = $run_in->($repo, $leaf, 'implementation-exec', 'security');
        is($attr, 'unavailable (task-mismatch)', 'TC-23: another task is its own reason');
        # The verdicts still print. Attribution being unavailable is not a
        # reason to discard a round of real reviews.
        like($out, qr/^security: findings$/m,
             'TC-23: today\'s verdicts are printed regardless');
    }
    {
        my ($repo, $leaf) = $mk_round->(
            marker => "task=273\nphase=testing-exec\nrun=$RUN\n",
            ledger => "agent_id=a1 run=$RUN\n");
        $report->($leaf, 'security', 'implementation-exec');
        my (undef, $attr) = $run_in->($repo, $leaf, 'implementation-exec', 'security');
        is($attr, 'unavailable (phase-mismatch)', 'TC-24: another phase is a DIFFERENT reason');
    }

    # ----- TC-25: an unmapped --phase --------------------------------------
    {
        my ($repo, $leaf) = $mk_round->(
            marker => "task=273\nphase=implementation-exec\nrun=$RUN\n");
        $report->($leaf, 'security', 'rollout');
        my (undef, $attr) = $run_in->($repo, $leaf, 'rollout', 'security');
        is($attr, 'unavailable (unmapped-phase)',
           'TC-25: a phase no reviewer MAP runs under is diagnosed as such');
    }

    # ----- TC-26: the marker cannot be read, in four distinguishable ways ---
    {
        my ($repo, $leaf) = $mk_round->();                       # no marker
        my (undef, $a) = $run_in->($repo, $leaf, 'implementation-exec', 'security');
        is($a, 'unavailable (marker-absent)', 'TC-26a: absent');
    }
    {
        my ($repo, $leaf) = $mk_round->(marker => "task=273\nphase=implementation-exec\n");
        my (undef, $a) = $run_in->($repo, $leaf, 'implementation-exec', 'security');
        is($a, 'unavailable (marker-legacy)', 'TC-26b: a pre-Task-273 marker is legacy');
    }
    {
        my ($repo, $leaf) = $mk_round->(marker => "garbage\n");
        my (undef, $a) = $run_in->($repo, $leaf, 'implementation-exec', 'security');
        is($a, 'unavailable (marker-malformed)', 'TC-26c: malformed');
    }
    {
        my ($repo, $leaf) = $mk_round->(
            marker => sprintf("task=273\nphase=implementation-exec\nrun=%d-1-abcdef01\n",
                              $NOW - CWF::Common::RUN_MARKER_TTL() - 60));
        my (undef, $a) = $run_in->($repo, $leaf, 'implementation-exec', 'security');
        is($a, 'unavailable (marker-expired)', 'TC-26d: expired');
    }

    # ----- TC-27: the two "no launch record" causes are NOT one token ------
    # The standing guard for the Task 273 correlation gate lapsing in a later
    # Claude Code build. Without it, a harness change that stops SubagentStart
    # firing is indistinguishable from an ordinary quiet round, and nothing at
    # runtime reads the evidence recorded in f-implementation-exec.md.
    #
    # Two tokens, because three causes would otherwise arrive as one word and
    # they call for completely different responses: "the hook is not registered"
    # is a deployment step, "the hook ran and correlated nothing" is a harness
    # regression. A reader of a green run must be able to tell "the control ran
    # and found nothing" from "the control was never installed".
    {
        my ($repo, $leaf) = $mk_round->(
            marker => "task=273\nphase=implementation-exec\nrun=$RUN\n");  # no ledger file
        $report->($leaf, 'security', 'implementation-exec');
        my ($out, $attr) = $run_in->($repo, $leaf, 'implementation-exec', 'security');
        is($attr, 'ledger-absent',
           'TC-27a: NO ledger file means the hook never ran — a deployment state');
        like($out, qr/^security: findings$/m, 'TC-27a: and the verdicts still print');
    }
    {
        # A ledger holding only a PREVIOUS run's entries: the hook DID run, and
        # recorded nothing usable for this run. A correlation state, and a
        # different token from the one above.
        my ($repo, $leaf) = $mk_round->(
            marker => "task=273\nphase=implementation-exec\nrun=$RUN\n",
            ledger => "agent_id=a1 run=" . sprintf('%d-1-aaaaaaa1', $NOW - 300) . "\n");
        $report->($leaf, 'security', 'implementation-exec');
        my ($out, $attr) = $run_in->($repo, $leaf, 'implementation-exec', 'security');
        is($attr, 'ledger-unavailable',
           'TC-27b: a ledger with no entry for THIS run is a correlation state');
        like($out, qr/^security: findings$/m, 'TC-27b: and the verdicts still print');
    }
    {
        # Both sides of the edge: an entry for this run reads `ok`.
        my ($repo, $leaf) = $mk_round->(
            marker => "task=273\nphase=implementation-exec\nrun=$RUN\n",
            ledger => "agent_id=a1 run=$RUN\n");
        $report->($leaf, 'security', 'implementation-exec');
        my (undef, $attr) = $run_in->($repo, $leaf, 'implementation-exec', 'security');
        is($attr, 'ok', 'TC-27c: an entry for this run is the ok case');
    }

    # The scratch mirror sits outside the CLEANUP-managed tempdirs (it is
    # derived from the repo path, not created inside it), so remove it here
    # rather than leaving per-run litter in the shared scratch base.
    File::Path::remove_tree($_, { safe => 1 }) for @SCRATCH_LITTER;
}

done_testing();
