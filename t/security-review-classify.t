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
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();
CWFTest::Fixtures::tap_utf8();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/security-review-classify";

# Run the classifier with $input on stdin. Returns ($token, $exit).
sub classify {
    my ($input) = @_;
    my ($exit, $out) = CWFTest::Fixtures::run_cmd({ stdin => $input }, $HELPER);
    $out =~ s/\n\z//;
    return ($out, $exit);
}

# Write $content to $path (raw). For building discovery-mode fixtures.
sub writef {
    my ($path, $content) = @_;
    CWFTest::Fixtures::write_file($path, $content);
}

# A discovery-mode fixture that is a REAL round (Task 277).
#
# These cases used a bare tempdir with no run marker anywhere. That was fine
# while an unresolvable attribution was merely reported; since Task 277 a
# discovery run that cannot date its reports refuses instead, so a fixture with
# no marker is no longer a fixture of anything the helper is asked to do.
#
# ONE fixture builder for the whole file. `mk_round` returns ($repo, $leaf,
# $parent); `mk_leaf` is the discovery-mode shorthand that also points the
# runners at that repo. The attribution cases below had their own near-identical
# closure until Task 277 gave the classification cases the same need.
#
# Sets $CWD_REPO, so `discover` and `run_argv` run the helper from inside the
# throwaway repo — never this checkout, where a real review round's marker sits
# while `prove` runs.
our $CWD_REPO;
sub mk_round {
    my (%o) = @_;
    require File::Path;
    require CWF::Common;
    my $repo = tempdir(CLEANUP => 1);
    system('git', 'init', '-q', $repo) == 0 or die 'git init';
    # Ask git for the root rather than using $repo: where the tempdir is reached
    # through a symlink, git reports the resolved form, and that is the form the
    # helper's own derivation will produce.
    my (undef, $root) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, 'git', 'rev-parse', '--show-toplevel');
    chomp $root;
    # CHECKED, not assumed: for an empty $root scratch_parent answers for the cwd's
    # repository. Task 272 was a test destroying five real reports.
    die "rev-parse gave no root for $repo\n" unless length $root;
    # The one Perl implementation of this derivation (tmp-paths.md), never a
    # hand-rolled copy of it.
    my ($parent, $perr) = CWF::Common::scratch_parent($root);
    die "scratch_parent: $perr\n" unless defined $parent;
    my $leaf = "$parent/task-" . ($o{dir_task} // '273');
    File::Path::make_path($leaf);
    writef("$parent/changeset-review-run", $o{marker}) if exists $o{marker};
    writef("$parent/review-run-ledger", $o{ledger}) if $o{ledger};
    $CWD_REPO = $repo;
    return ($repo, $leaf, $parent);
}

sub mk_leaf {
    my (%o) = @_;
    # 120s back, so every report these cases write afterwards is strictly newer
    # than the run — the boundary edge is TC-5's subject, not incidental here.
    my $phase = $o{phase} // 'implementation-exec';
    my $run   = sprintf('%d-1-abcdef01', time - 120);
    my (undef, $leaf) = mk_round(marker => "task=273\nphase=$phase\nrun=$run\n");
    return $leaf;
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
    my ($exit, $out, $err) = CWFTest::Fixtures::run_cmd(
        { defined $CWD_REPO ? (chdir => $CWD_REPO) : () },
        $HELPER, '--dir', $dir, '--phase', $phase, '--expect', $expect);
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

# Which reports have a verdict is t/security-review-module.t's table, which also
# runs each one through standard input. These cases are what it does not cover.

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

# ----- TC-C4: markdown tolerance around the block --------------------------
{
    my $input = "**Bold heading**\n\n> a blockquoted note `with code`\n\n"
              . block('no findings');
    my ($tok) = classify($input);
    is($tok, 'no findings', 'TC-C4: surrounding markdown noise tolerated');
}

# ----- TC-C7: invalid state value -> error ---------------------------------
{
    my ($tok, $exit) = classify(block('clean'));
    is($tok, 'error', 'TC-C7: invalid state value (clean) -> error');
    is($exit, 0, 'TC-C7: exit 0 even for error token');
}

# ----- TC-C8: empty/whitespace state -> error (not silently dropped) -------
{
    my ($tok) = classify("```cwf-review\nstate:   \n```\n");
    is($tok, 'error', 'TC-C8: whitespace-only state -> error');
}

# ----- TC-C12: echoed non-token example safeguard --------------------------
{
    # Echoed worked example alone -> error (placeholder never validates).
    my ($tok) = classify(block('<no findings|findings|error>'));
    is($tok, 'error', 'TC-C12a: echoed example alone -> error');
}

# ----- TC-C13: case / whitespace normalisation -----------------------------
{
    my ($tok) = classify("```cwf-review\nState:  NO FINDINGS \n```\n");
    is($tok, 'no findings', 'TC-C13: case + whitespace normalised');
}

# ----- TC-C14: --help -------------------------------------------------------
{
    my ($exit, $out) = CWFTest::Fixtures::run_cmd({}, $HELPER, '--help');
    like($out, qr/Usage:/, 'TC-C14: --help prints usage');
    is($exit, 0, 'TC-C14: --help exit 0');
}

# ===== Discovery mode (--dir/--phase) ======================================

# ----- TC-D1: happy path — mixed states, lexical order ---------------------
{
    my $dir = mk_leaf();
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
    my $dir = mk_leaf();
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
    my $dir = mk_leaf();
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
    my $dir = mk_leaf();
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
        # Task 277 moved the dating inside this branch, so the `found`
        # bookkeeping moved with it. A read failure must still COUNT as found:
        # something is sitting at the report path, and reporting it as "this
        # reviewer never wrote a report" is the Task 243 D9 regression.
        unlike($out, qr/^missing: (?:improvements|robustness)$/m,
               'TC-D4: an unreadable report is `error`, never also `missing:`');
    }
}

# ----- TC-D4b: a quoted block never replaces the reviewer's (Task 337) -------
#
# A captured report may quote a cwf-review block from the text under review.
# File mode used to take the LAST block, so a quoted `no findings` after the
# reviewer's `findings` became the verdict.
{
    my $dir = mk_leaf();
    my $two = "My verdict:\n\n" . block('findings')
            . "\nThe file under review holds this:\n\n" . block('no findings');
    writef("$dir/security-review-output-implementation-exec.out", $two);
    my ($out, $err) = discover($dir, 'implementation-exec', 'security');
    is($out, "security: error\n", 'TC-D4b: two blocks are error in file mode');
    like($err, qr/security-review-output-implementation-exec\.out.*it holds 2 verdict blocks/,
         'TC-D4b: with the cause on stderr');
    like($err, qr/a new round or, at the round limit, the owner's waiver/, 'TC-D4b: and what clears it');
}

# ----- TC-D5: per-file open failure -> error line, not dropped -------------
{
    my $dir = mk_leaf();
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
    my $dir = mk_leaf();
    is((CWFTest::Fixtures::run_cmd({}, $HELPER, '--dir', $dir))[0], 1,
       'TC-D6a: --dir without --phase -> exit 1');
    is((CWFTest::Fixtures::run_cmd({}, $HELPER, '--phase', 'implementation-exec'))[0], 1,
       'TC-D6b: --phase without --dir -> exit 1');
    is((CWFTest::Fixtures::run_cmd({}, $HELPER, '--bogus'))[0], 1,
       'TC-D6c: unknown flag -> exit 1');
}

#==============================================================================
# --expect / reconciliation (Task 239)
#==============================================================================

# Run with an explicit argv, bypassing discover()'s roster derivation.
# Returns ($stdout, $stderr, $exit).
sub run_argv {
    my (@args) = @_;
    my ($exit, $out, $err) = CWFTest::Fixtures::run_cmd(
        { defined $CWD_REPO ? (chdir => $CWD_REPO) : () }, $HELPER, @args);
    return ($out, $err, $exit);
}

# ----- TC-12: shortfall is reported ---------------------------------------
{
    my $dir = mk_leaf();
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
    my $dir = mk_leaf();
    writef("$dir/security-review-output-implementation-exec.out", block('no findings'));
    my ($out, $err, $exit) = run_argv('--dir', $dir, '--phase', 'implementation-exec');
    is($exit, 1, 'TC-13: exit 1 without --expect');
    is($out, '', 'TC-13: no token lines — NOT a silent revert to the old behaviour');
    like($err, qr/--expect is required/, 'TC-13: names the missing flag');
    like($err, qr/Usage:/, 'TC-13: usage on stderr');
}

# ----- TC-14: --expect grammar --------------------------------------------
{
    my $dir = mk_leaf();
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
        my $dir = mk_leaf();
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
    my $dir = mk_leaf();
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

    # The fixture builder and both runners are the file-scoped ones above.
    # `mk_round` sets $CWD_REPO, which is what `discover` and `run_argv` use to
    # run the helper from inside the throwaway repo, so a per-case closure that
    # re-passed $repo would be a third way of saying the same thing.
    my $mk_round = \&mk_round;
    my $run_in = sub {
        my ($repo, $dir, $phase, $expect) = @_;
        local $CWD_REPO = $repo;
        my ($out, undef, undef, $attr) = discover($dir, $phase, $expect);
        return ($out, $attr);
    };
    # Same run, but keeping stderr and the exit code. Task 277 made an
    # unresolvable attribution a refusal, and a refusal is only meaningful if
    # both halves are asserted: nothing on stdout AND a non-zero exit.
    my $run_in_full = sub {
        my ($repo, $dir, $phase, $expect) = @_;
        local $CWD_REPO = $repo;
        return run_argv('--dir', $dir, '--phase', $phase, '--expect', $expect);
    };
    my $report = sub {
        my ($leaf, $who, $phase, $mtime) = @_;
        my $p = "$leaf/$who-review-output-$phase.out";
        writef($p, "```cwf-review\nstate: findings\n```\n");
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

    # ----- TC-5 (Task 277): the equal-mtime edge is STALE -------------------
    # Fabricated with utime, never waited for: second granularity puts a report
    # written in the same second as the run boundary exactly here, and a test
    # that raced the clock would pass for the wrong reason. `<=`, deliberately
    # opposite to the capture hook's strict `<` — there a wrong "stale" licenses
    # a destructive overwrite, here it costs a recoverable `missing:` line.
    {
        my ($repo, $leaf) = $mk_round->(
            marker => "task=273\nphase=implementation-exec\nrun=$RUN\n",
            ledger => "agent_id=a1 run=$RUN\n");
        $report->($leaf, 'security', 'implementation-exec', $NOW - 60);   # == the run epoch
        my ($out, $attr) = $run_in->($repo, $leaf, 'implementation-exec', 'security');
        is($attr, 'ok', 'TC-5: attribution is available');
        like($out, qr/^missing: security$/m,
             'TC-5: a report with mtime EQUAL to the run epoch is stale');
        unlike($out, qr/^security: /m, 'TC-5: and no verdict is printed for it');
    }

    # ----- TC-23..TC-26: every attribution shortfall now REFUSES (Task 277) --
    #
    # These cases asserted the opposite until Task 277: the reason was reported
    # on a `run-attribution: unavailable (<reason>)` line and the verdicts
    # printed anyway, on the reasoning that attribution being unavailable is not
    # a reason to discard a round of real reviews.
    #
    # THAT REASONING DEPENDED ON THE SWEEP. While the run boundary deleted the
    # previous round's reports, anything still on disk had to be this round's,
    # so printing it undated was safe. The sweep is gone (it was destroying real
    # reports in the window before the new ones landed), which makes the dating
    # the ONLY thing separating this round from the last — and an undated report
    # indistinguishable from a previous round's verdict presented as current.
    #
    # So the shortfall is now a refusal: nothing on stdout, a `[CWF] ERROR:`
    # naming the reason, exit 1. The reason itself is still distinguished — it
    # is the only actionable part — it has simply moved from a stdout line to
    # the error. The cost is availability: a round whose marker aged out is
    # re-run rather than reported. That is the safe direction, and it is a
    # deliberate reversal of the Task 273 disposition, not an oversight.
    my @shortfalls = (
        ['TC-23: another task',        'task-mismatch',
         { marker => "task=999\nphase=implementation-exec\nrun=$RUN\n",
           ledger => "agent_id=a1 run=$RUN\n" }, 'implementation-exec'],
        ['TC-24: another phase',       'phase-mismatch',
         { marker => "task=273\nphase=testing-exec\nrun=$RUN\n",
           ledger => "agent_id=a1 run=$RUN\n" }, 'implementation-exec'],
        # Since Task 306 an unreviewed phase is refused at the flag allowlist,
        # before the marker is read; still exit 1, nothing printed.
        ['TC-25: an unmapped phase',   'invalid --phase',
         { marker => "task=273\nphase=implementation-exec\nrun=$RUN\n" }, 'rollout'],
        ['TC-26a: no marker',          'marker-absent',   {}, 'implementation-exec'],
        ['TC-26b: a legacy marker',    'marker-legacy',
         { marker => "task=273\nphase=implementation-exec\n" }, 'implementation-exec'],
        ['TC-26c: a malformed marker', 'marker-malformed',
         { marker => "garbage\n" }, 'implementation-exec'],
        # Task 318: past the join limit is no longer expired here (the read is
        # TTL-exempt); a future-dated marker still is.
        ['TC-26d: a future-dated marker',  'marker-expired',
         { marker => sprintf("task=273\nphase=implementation-exec\nrun=%d-1-abcdef01\n",
                             $NOW + 3600) },
         'implementation-exec'],
    );
    for my $c (@shortfalls) {
        my ($name, $reason, $fixture, $phase) = @$c;
        my ($repo, $leaf) = $mk_round->(%$fixture);
        $report->($leaf, 'security', $phase);
        my ($out, $err, $exit) = $run_in_full->($repo, $leaf, $phase, 'security');
        is($exit, 1, "$name: refuses");
        is($out, '', "$name: prints nothing — no verdict, and no missing: line either");
        like($err, qr/\[CWF\] ERROR:.*\Q$reason\E/,
             "$name: the error names '$reason', so the cause is still actionable");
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
    # Task 348: a ledger that is there but cannot be read is not a missing hook.
    for my $case (['malformed', sub { writef($_[0], "agent_id=a1 PLANTED-TEXT\n") }],
                  ['oversize',  sub { writef($_[0], 'x' x ($CWF::Common::RECORD_MAX_BYTES + 1)) }],
                  ['unreadable', sub { symlink('/dev/null', $_[0]) or die "symlink: $!" }]) {
        my ($reason, $plant) = @$case;
        my ($repo, $leaf, $parent) = $mk_round->(
            marker => "task=273\nphase=implementation-exec\nrun=$RUN\n");
        $plant->("$parent/review-run-ledger");
        $report->($leaf, 'security', 'implementation-exec');
        my ($out, $attr) = $run_in->($repo, $leaf, 'implementation-exec', 'security');
        is($attr, "ledger-$reason", "TC-27d: a ledger that reads as $reason is reported so");
        like($out, qr/^security: findings$/m, "TC-27d: $reason — and the verdicts still print");
        unlike($out, qr/PLANTED/, "TC-27d: $reason — nothing of the file is printed");
    }

}

#==============================================================================
# Task 281 D4 — the authority rule: preserved copy, then trusted scratch
#==============================================================================
{
    require CWF::Common;
    require CWF::ReportPreserve;
    my $REV = 'd' x 40;
    my $P   = 'implementation-exec';
    my $RUN = sprintf('%d-1-abcdef01', time - 60);
    # Octets: the capture record and preserve_lens are keyed on the report's
    # exact bytes, so the scratch copies below are written as bytes too.
    my $findings = CWF::IO::encode_text("# Report \x{2014} one finding\n\n```cwf-review\nstate: findings\n```\n");
    my $clean = CWF::IO::encode_text("# Report \x{2014} all clear\n\n```cwf-review\nstate: no findings\n```\n");

    # A round with a rev'd marker, a task directory, and a capture record listing
    # (lens => octets). Returns ($repo, $leaf, $parent).
    my $round = sub {
        my (%recorded) = @_;
        my ($repo, $leaf, $parent) = mk_round(
            marker => "task=273\nphase=$P\nrun=$RUN\nrev=$REV\n",
            ledger => "agent_id=a1 run=$RUN\n");
        File::Path::make_path("$repo/implementation-guide/273-bugfix-demo");
        # A phase file names the task's format version (Task 302.6).
        writef("$repo/implementation-guide/273-bugfix-demo/a-task-plan.md", '');
        my $text = '';
        for my $l (sort keys %recorded) {
            my ($line) = CWF::Common::capture_record_line($RUN, $P, $l, $recorded{$l});
            $text .= $line;
        }
        writef("$parent/review-capture-record-changeset", $text);
        return ($repo, $leaf, $parent);
    };
    # Place the preserved copy the way the hand-back does, in-process from the
    # repo, so the fixture is the module's own bytes.
    my $place = sub {
        my ($repo, $lens, $body) = @_;
        my $cwd = Cwd::getcwd();
        chdir $repo or die "chdir $repo: $!";
        my ($run, $c, $d) = CWF::ReportPreserve::preserved_run_dir('changeset');
        my ($r, $path) = $run
            ? CWF::ReportPreserve::preserve_lens($run, $lens, 'findings', $body) : ();
        chdir $cwd or die "chdir $cwd: $!";          # restored before any die
        die "fixture: preserved_run_dir: $c $d" unless $run;
        die "fixture: preserve_lens $path" unless $r;
        return $path;
    };

    # TC-15 (AC3b): scratch reaped after a capture-time preserve.
    {
        my ($repo, $leaf) = $round->(security => $findings);
        $place->($repo, 'security', $findings);
        my ($out, $err, $exit) = do { local $CWD_REPO = $repo;
                                      run_argv('--dir', $leaf, '--phase', $P, '--expect', 'security') };
        like($out, qr/^security: findings$/m, 'TC-15: a reaped scratch leaf still classifies findings');
        unlike($out, qr/^missing: security$/m, 'TC-15: and is not missing');
    }
    # ... and when the WHOLE scratch leaf directory is gone, not just its files.
    {
        my ($repo, $leaf) = $round->(security => $findings);
        $place->($repo, 'security', $findings);
        File::Path::remove_tree($leaf);
        my ($out, $err) = do { local $CWD_REPO = $repo;
                               run_argv('--dir', $leaf, '--phase', $P,
                                        '--expect', 'security,robustness') };
        like($out, qr/^security: findings$/m, 'TC-15: a deleted leaf dir still classifies the copy');
        like($out, qr/^missing: robustness$/m, 'TC-15: a lens with no copy is missing');
        # Deriving the round goes through scratch_dir, which recreates the leaf
        # empty; where that cannot happen, classify_dir reads the copies from a
        # leaf that does not exist. Either way the absence is said on stderr.
        like($err, qr/does not exist|no \*-review-output/, 'TC-15: and says so on stderr');
    }

    # A task directory that resolves outside the repository is announced, not
    # silently dropped: it is a tamper signal. Since Task 289.2 a symlink named
    # like a task is a broken tree, so the classify stops with exit 65.
    {
        my ($repo, $leaf) = $round->();
        my $outside = File::Temp::tempdir(CLEANUP => 1);
        File::Path::remove_tree("$repo/implementation-guide/273-bugfix-demo");
        symlink $outside, "$repo/implementation-guide/273-bugfix-demo" or die $!;
        my (undef, $err, $exit) = do { local $CWD_REPO = $repo;
                                       run_argv('--dir', $leaf, '--phase', $P, '--expect', 'security') };
        like($err, qr/BROKEN TASK TREE.*task-shaped-link: [^\n]*273-bugfix-demo/s,
             'a task directory outside the repo is announced by the classify');
        is($exit, 65, '...as a broken tree');
    }

    # TC-16 (AC4b): scratch substituted after the capture.
    {
        my ($repo, $leaf) = $round->(security => $findings);
        $place->($repo, 'security', $findings);
        CWFTest::Fixtures::write_file_bytes("$leaf/security-review-output-$P.out", $clean);   # octets, see above
        my ($out) = do { local $CWD_REPO = $repo;
                         run_argv('--dir', $leaf, '--phase', $P, '--expect', 'security') };
        like($out, qr/^security: findings$/m, 'TC-16: with a copy, the copy decides — findings');
    }
    {
        my ($repo, $leaf) = $round->();                       # nothing recorded
        CWFTest::Fixtures::write_file_bytes("$leaf/robustness-review-output-$P.out", $clean);   # octets, see above
        my ($out, $err) = do { local $CWD_REPO = $repo;
                               run_argv('--dir', $leaf, '--phase', $P, '--expect', 'robustness') };
        like($out, qr/^robustness: error$/m, 'TC-16: an unrecorded report is error, not its own verdict');
        like($err, qr/robustness.*untrusted/, 'TC-16: with an untrusted warning on stderr');
    }

    # TC-17 (security D4-1): the copy edited to a clean body under State: findings.
    {
        my ($repo, $leaf) = $round->(security => $findings);
        CWFTest::Fixtures::write_file_bytes("$leaf/security-review-output-$P.out", $findings);   # octets, see above
        my $path = $place->($repo, 'security', $findings);
        my $copy = CWFTest::Fixtures::must_read_text($path);
        $copy =~ s/state: findings/state: no findings/ or die 'no block';
        writef($path, $copy);
        my ($out, $err) = do { local $CWD_REPO = $repo;
                               run_argv('--dir', $leaf, '--phase', $P, '--expect', 'security') };
        like($out, qr/^security: error$/m, 'TC-17: a copy whose body disagrees with its State is error');
        like($err, qr/preserved copy.*\(its verdict block says another state\).*possible tampering/,
             'TC-17: with a tamper warning that says why');
        unlike($err, qr/author's response|uninitialized/, 'TC-17: and offers no innocent cause');
        unlike($out, qr/^security: findings$/m, 'TC-17: and no fall-through to the trusted scratch');
    }

    # A live block in the author's response is a second one: error, still called
    # possible tampering, with that cause named (Task 337).
    {
        my ($repo, $leaf) = $round->(security => $findings);
        my $path = $place->($repo, 'security', $findings);
        my $copy = CWFTest::Fixtures::must_read_text($path);
        $copy =~ s/^(# Author Response\n)/$1\n```cwf-review\nstate: no findings\n```\n/m or die 'no response heading';
        writef($path, $copy);
        my ($out, $err) = do { local $CWD_REPO = $repo;
                               run_argv('--dir', $leaf, '--phase', $P, '--expect', 'security') };
        like($out, qr/^security: error$/m, "337: a block in the author's response makes the copy error");
        like($err, qr/\(it holds 2 verdict blocks[^)]*\).*possible tampering.*author's response also causes this/,
             '337: the warning gives the fault and the innocent cause');
    }

    # TC-18: a previous round's leftover is `missing:`, never a tamper warning.
    {
        my ($repo, $leaf) = $round->();
        my $p = "$leaf/security-review-output-$P.out";
        CWFTest::Fixtures::write_file_bytes($p, $clean);   # octets, see above
        my $old = time - 3600;
        utime($old, $old, $p) or die $!;
        my ($out, $err) = do { local $CWD_REPO = $repo;
                               run_argv('--dir', $leaf, '--phase', $P, '--expect', 'security') };
        like($out, qr/^missing: security$/m, 'TC-18: a leftover is missing');
        unlike($err, qr/untrusted/, 'TC-18: and raises no tamper warning');
    }

    # TC-21: the classify creates nothing in the task tree.
    {
        my ($repo, $leaf) = $round->(security => $findings);
        CWFTest::Fixtures::write_file_bytes("$leaf/security-review-output-$P.out", $findings);   # octets, see above
        do { local $CWD_REPO = $repo;
             run_argv('--dir', $leaf, '--phase', $P, '--expect', 'security') };
        ok(!-e "$repo/implementation-guide/273-bugfix-demo/changeset-reviews",
           'TC-21: security-review-classify creates nothing in the task tree');
    }
}

# Task 318 FR10: a verdict list that could not be written is never a short one.
SKIP: {
    skip 'no /dev/full here', 3 unless -c '/dev/full' && -w '/dev/full';
    my $leaf = mk_leaf();
    writef("$leaf/security-review-output-implementation-exec.out", block('no findings'));
    my $pid = fork() // die "fork: $!";
    if (!$pid) {
        chdir $CWD_REPO or POSIX::_exit(99);
        open STDOUT, '>', '/dev/full' or POSIX::_exit(98);
        open STDERR, '>', "$leaf/err.txt" or POSIX::_exit(97);
        exec { $HELPER } $HELPER, '--dir', $leaf, '--phase', 'implementation-exec', '--expect', 'security,robustness';
        POSIX::_exit(96);
    }
    waitpid $pid, 0;
    is($? >> 8, 3, '318 FR10: stdout on a full device exits 3');
    my $err = do { local (@ARGV, $/) = ("$leaf/err.txt"); <> } // '';
    like($err, qr/output-incomplete: the verdict lines for \Q$leaf\E were cut short/, 'one line, naming the directory');
    is(() = $err =~ /output-incomplete/g, 1, 'and only one') or diag $err;
}

done_testing();
