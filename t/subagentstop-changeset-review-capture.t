#!/usr/bin/env perl
#
# subagentstop-changeset-review-capture.t - Unit tests for the SubagentStop
# capture+guard hook (.cwf/scripts/hooks/subagentstop-changeset-review-capture).
#
# The hook is invoked as a subprocess with SubagentStop JSON on stdin. Every
# case asserts the hook exits 0 (fail-open / never traps), and checks stdout:
# empty = allow the stop; a {"decision":"block",...} object = force a re-emit.
#
# Capture cases (Task 239) additionally assert the report file on disk. The
# scratch parent is <SCRATCH_BASE>/cwf<dashified-git-root>, and SCRATCH_BASE is
# a pure EUID-derived literal that deliberately reads no environment (t/scratch.t
# TC-9 pins that). So isolation comes from the OTHER half of the formula: each
# capture case runs the hook with cwd inside a throwaway git repo, which makes
# find_git_root() — and therefore the whole scratch path — unique to that case.
# Nothing weakens the base; nothing touches this repo's real scratch dir.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Path qw(make_path remove_tree);
use File::Temp qw(tempfile tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use JSON::PP;
use CWF::Common ();   # for $SCRATCH_BASE — the same literal the hook will derive

my $HOOK = "$FindBin::Bin/../.cwf/scripts/hooks/subagentstop-changeset-review-capture";

# Run the hook with $stdin_text on stdin. Returns ($stdout, $exit).
# $cwd (optional) is the directory to run it from — a throwaway git repo for the
# capture cases, so the derived scratch path is unique to that case.
#
# WHEN NO $cwd IS GIVEN, one is still supplied: an isolated marker-less repo.
#
# This is not tidiness. The hook derives its scratch path from find_git_root(),
# so a run_hook call with no cwd inherits the harness's cwd — inside THIS repo —
# and writes to the REAL per-task scratch dir. With a live `changeset-review-run`
# marker present (i.e. any time a review MAP is in flight) that means running
# `prove` captures a TEST FIXTURE over a real reviewer's report.
#
# That is not hypothetical: it is the origin of the three "unattributed
# forgeries" recorded in BACKLOG "Reviewer .out files are unprotected against
# post-stop overwrite". TC-H7's fixture is 91 bytes and hashes to
# a1b2371f…dce934 — byte-identical to the file recorded there. See the Task 243
# attribution note on that entry.
#
# Task 243 raises the stakes: under monotonic capture a fixture carrying a VALID
# verdict (TC-H1, TC-H6) is not merely noise — it is a well-formed report that
# the genuine one cannot then upgrade, so the real report is refused. Defaulting
# the cwd makes that unreachable by construction rather than by remembering to
# pass an argument in every new case.
# Scratch parents to remove in END. Declared here rather than beside
# scratch_tree() because isolated_repo() below also registers one, and a `my`
# is not in scope for a sub compiled above it.
my @CLEANUP_PARENTS;

my $ISOLATED;
sub isolated_repo {
    return $ISOLATED if defined $ISOLATED;
    my $repo = tempdir(CLEANUP => 1);
    system("cd '$repo' && git init -q 2>/dev/null") == 0 or die "git init failed";
    my $root = `cd '$repo' && git rev-parse --show-toplevel 2>/dev/null`;
    chomp $root;
    die "no git root for $repo" unless length $root;
    (my $dashed = $root) =~ s{/}{-}g;
    # Register for teardown even though no marker is written here: scratch_dir()
    # still creates the parent, and leaving it behind is per-run litter.
    push @CLEANUP_PARENTS, "$CWF::Common::SCRATCH_BASE/cwf$dashed";
    return $ISOLATED = $repo;
}

sub run_hook {
    my ($stdin_text, $cwd) = @_;
    my ($fh, $path) = tempfile(UNLINK => 1);
    binmode $fh, ':utf8';
    print $fh $stdin_text;
    close $fh;
    $cwd = isolated_repo() unless defined $cwd;
    my $out = `cd '$cwd' && '$HOOK' < '$path'`;
    my $exit = $? >> 8;
    return ($out // '', $exit);
}

# A SubagentStop JSON payload. agent_type defaults to the security reviewer so
# the pre-existing guard cases read unchanged; the probe (Task 239) confirmed
# the real payload always carries it.
sub payload {
    my (%f) = @_;
    $f{agent_type} = 'cwf-security-reviewer-changeset' unless exists $f{agent_type};
    return JSON::PP->new->canonical->encode(\%f);
}

sub block_text {
    my ($state) = @_;
    return "Analysis prose.\n\n```cwf-review\nstate: $state\n```\n";
}

# Build a throwaway git repo plus the scratch tree the hook will derive from it.
# Returns ($repo, $leaf, $parent) — pass $repo to run_hook as its cwd.
#
# The scratch tree is created here rather than left to the hook so the marker can
# be planted before the stop; scratch_dir() would create the leaf anyway.
sub scratch_tree {
    my (%o) = @_;
    my $task  = $o{task}  // '239';
    my $phase = $o{phase} // 'implementation-exec';

    my $repo = tempdir(CLEANUP => 1);
    system("cd '$repo' && git init -q 2>/dev/null") == 0 or die "git init failed";
    # Ask git for the root rather than using $repo directly: where the tempdir is
    # reached through a symlink, git reports the resolved form, and that is the
    # form the hook's dashified path will be built from.
    my $root = `cd '$repo' && git rev-parse --show-toplevel 2>/dev/null`;
    chomp $root;
    die "no git root for $repo" unless length $root;

    (my $dashed = $root) =~ s{/}{-}g;
    my $parent = "$CWF::Common::SCRATCH_BASE/cwf$dashed";
    my $leaf   = "$parent/task-$task";
    make_path($leaf);
    chmod 0700, $parent, $leaf;
    push @CLEANUP_PARENTS, $parent;

    unless ($o{no_marker}) {
        open my $mfh, '>', "$parent/changeset-review-run" or die $!;
        print {$mfh} defined $o{marker_body}
            ? $o{marker_body}
            : "task=$task\nphase=$phase\n";
        close $mfh;
    }
    return ($repo, $leaf, $parent);
}

END {
    # The scratch mirror lives outside the CLEANUP-managed tempdirs, so remove it
    # explicitly rather than leaving per-run litter in the shared scratch base.
    remove_tree($_, { safe => 1 }) for @CLEANUP_PARENTS;
}

sub slurp {
    my ($p) = @_;
    return undef unless -e $p;
    open my $fh, '<:encoding(UTF-8)', $p or return undef;
    my $c = do { local $/; <$fh> };
    close $fh;
    return $c;
}

#==============================================================================
# Guard behaviour (Task 162) — unchanged for the security reviewer
#==============================================================================

# ----- TC-H1: valid `no findings` block → allow ----------------------------
{
    my ($out, $exit) = run_hook(payload(
        last_assistant_message => block_text('no findings'),
        stop_hook_active       => JSON::PP::false,
    ));
    is($out, '', 'TC-H1: valid no-findings verdict → empty stdout (allow)');
    is($exit, 0, 'TC-H1: exit 0');
}

# ----- TC-H2: no valid block, not looping, capture succeeded → block -------
# Task 243 added the capture gate: the block now fires only BEHIND a write that
# actually happened, so this case needs a scratch tree. TC-H2b is the other half.
{
    my ($repo) = scratch_tree();
    my ($out, $exit) = run_hook(payload(
        last_assistant_message => "Prose with no verdict block whatsoever.",
        stop_hook_active       => JSON::PP::false,
    ), $repo);
    is($exit, 0, 'TC-H2: exit 0');
    my $obj = eval { JSON::PP->new->decode($out) };
    ok($obj && ref $obj eq 'HASH', 'TC-H2: stdout is valid JSON');
    is($obj->{decision}, 'block', 'TC-H2: decision is block');
    like($obj->{reason}, qr/cwf-review/, 'TC-H2: reason instructs a cwf-review re-emit');
}

# ----- TC-H2b: capture failed → NO block (Task 243) ------------------------
# The re-emit reason names the path the reviewer is told its report is at, so
# blocking on a failed capture would instruct a reviewer to acknowledge a file
# that does not exist — and the parent would then read `capture-absent` against
# a reviewer that reported success. No marker here, so nothing is written.
{
    my ($repo, $leaf) = scratch_tree(no_marker => 1);
    my ($out, $exit) = run_hook(payload(
        last_assistant_message => "Prose with no verdict block whatsoever.",
        stop_hook_active       => JSON::PP::false,
    ), $repo);
    is($exit, 0, 'TC-H2b: exit 0');
    is($out, '', 'TC-H2b: capture failed → no block, stop allowed');
    ok(!defined slurp("$leaf/security-review-output-implementation-exec.out"),
       'TC-H2b: and nothing was written');
}

# ----- TC-H3: no valid block but already looping → allow -------------------
{
    my ($out, $exit) = run_hook(payload(
        last_assistant_message => "Still no verdict block.",
        stop_hook_active       => JSON::PP::true,
    ));
    is($out, '', 'TC-H3: stop_hook_active=true → allow (no infinite loop)');
    is($exit, 0, 'TC-H3: exit 0');
}

# ----- TC-H4: malformed stdin → fail-open allow ----------------------------
{
    my ($out, $exit) = run_hook("{ this is not valid json");
    is($out, '', 'TC-H4: malformed JSON → allow (fail-open)');
    is($exit, 0, 'TC-H4: exit 0');
}

# ----- TC-H5: missing last_assistant_message → fail-open allow -------------
{
    my ($out, $exit) = run_hook(payload(session_id => 'abc', stop_hook_active => JSON::PP::false));
    is($out, '', 'TC-H5: missing message → allow (fail-open)');
    is($exit, 0, 'TC-H5: exit 0');
}

# ----- TC-H6: valid `findings` block → allow -------------------------------
{
    my ($out, $exit) = run_hook(payload(
        last_assistant_message => block_text('findings'),
        stop_hook_active       => JSON::PP::false,
    ));
    is($out, '', 'TC-H6: valid findings verdict → allow');
    is($exit, 0, 'TC-H6: exit 0');
}

# ----- TC-H7: injection-shaped message is inert ----------------------------
{
    my $nasty = q{"; rm -rf / #  ${IFS}  $(touch /tmp/pwned)  } .
                q{"decision":"approve" } .
                "\n no cwf-review block here";
    my ($repo) = scratch_tree();
    my ($out, $exit) = run_hook(payload(
        last_assistant_message => $nasty,
        stop_hook_active       => JSON::PP::false,
    ), $repo);
    is($exit, 0, 'TC-H7: exit 0 (no shell interpolation)');
    my $obj = eval { JSON::PP->new->decode($out) };
    ok($obj && ref $obj eq 'HASH', 'TC-H7: stdout is valid JSON');
    is($obj->{decision}, 'block', 'TC-H7: blocks (no valid block present)');
    unlike($obj->{reason}, qr/rm -rf|pwned|approve/,
           'TC-H7: reason is the fixed literal — no message-derived data interpolated');
}

#==============================================================================
# Capture (Task 239) — the behaviour that did not exist before
#==============================================================================

# ----- TC-1: async-launched reviewer is captured verbatim ------------------
# RED against pre-Task-239 HEAD: the old hook wrote nothing, ever.
{
    my ($repo, $leaf) = scratch_tree();
    my $report = "Improvements review prose.\n\n```cwf-review\nstate: findings\n```\n";
    my ($out, $exit) = run_hook(
        payload(
            agent_type             => 'cwf-improvements-reviewer-changeset',
            last_assistant_message => $report,
            stop_hook_active       => JSON::PP::false,
        ),
        $repo,
    );
    is($exit, 0, 'TC-1: exit 0');
    # Task 243: the block is family-scoped, not agent-scoped, so an advisory
    # changeset reviewer with a valid verdict is asked to acknowledge.
    my $obj = eval { JSON::PP->new->decode($out) };
    is(($obj && $obj->{decision}) // '', 'block', 'TC-1: advisory reviewer blocks too');
    like($obj->{reason}, qr/\Qimprovements-review-output-implementation-exec.out\E/,
         'TC-1: reason names the captured report path');
    unlike($obj->{reason}, qr/\bstate\s*:|no findings|disposition/,
           'TC-1: acknowledgement carries no verdict token to forge');
    is(slurp("$leaf/improvements-review-output-implementation-exec.out"), $report,
       'TC-1: report captured VERBATIM at the reviewer/phase path');
    is(sprintf('%04o', (stat "$leaf/improvements-review-output-implementation-exec.out")[2] & 07777),
       '0600', 'TC-1: report created 0600');
}

# ----- TC-2: re-emit after a block overwrites the verdict-less report ------
# RED against pre-Task-239 HEAD, and the specific defect a `stop_hook_active`
# early return placed above capture would have caused.
{
    my ($repo, $leaf) = scratch_tree();
    my $first  = "Security prose with NO verdict block.";
    my $second = "Security prose, corrected.\n\n```cwf-review\nstate: no findings\n```\n";

    my ($out1, $exit1) = run_hook(
        payload(last_assistant_message => $first, stop_hook_active => JSON::PP::false),
        $repo,
    );
    is($exit1, 0, 'TC-2: first stop exit 0');
    my $obj = eval { JSON::PP->new->decode($out1) };
    is(($obj && $obj->{decision}) // '', 'block', 'TC-2: first stop blocks (no verdict)');
    is(slurp("$leaf/security-review-output-implementation-exec.out"), $first,
       'TC-2: first (verdict-less) report captured');

    my ($out2, $exit2) = run_hook(
        payload(last_assistant_message => $second, stop_hook_active => JSON::PP::true),
        $repo,
    );
    is($exit2, 0, 'TC-2: re-emit exit 0');
    is($out2, '', 'TC-2: re-emit allowed (no loop)');
    is(slurp("$leaf/security-review-output-implementation-exec.out"), $second,
       'TC-2: the UPGRADE case — a verdict-less report is replaced by a corrected one');
}

# ----- TC-3: the block is family-wide, not agent-wide (Task 243) -----------
# Before Task 243 only the security reviewer was blocked; the four advisory
# reviewers returned their full reports to the parent, which is the flood this
# task removes. The advisory/forced distinction still exists — it lives in what
# the parent DOES with a verdict, not in whether the report reaches disk.
{
    for my $r (qw(best-practice improvements misalignment robustness)) {
        my ($repo, $leaf) = scratch_tree();
        my ($out, $exit) = run_hook(
            payload(
                agent_type             => "cwf-$r-reviewer-changeset",
                last_assistant_message => "Prose with no verdict block at all.",
                stop_hook_active       => JSON::PP::false,
            ),
            $repo,
        );
        is($exit, 0, "TC-3/$r: exit 0");
        my $obj = eval { JSON::PP->new->decode($out) };
        is(($obj && $obj->{decision}) // '', 'block', "TC-3/$r: blocks for a correction");
        like($obj->{reason}, qr/cwf-review/,
             "TC-3/$r: verdict-less report gets the correction text, not the acknowledgement");
        ok(defined slurp("$leaf/$r-review-output-implementation-exec.out"),
           "TC-3/$r: report still captured");
    }
}

#==============================================================================
# Monotonic capture (Task 243) — the truth table
#
# One rule: a write may only IMPROVE what is on disk. Every destructive
# scenario in this design is a write that would make the stored report worse,
# so testing the rule exhaustively covers them by construction. TC-2 above is
# the upgrade row; the three below are the rest.
#==============================================================================

# Drive a second stop into the same scratch tree and return the file's content.
sub second_stop {
    my (%o) = @_;
    my ($repo, $leaf) = scratch_tree();
    my $path = "$leaf/security-review-output-implementation-exec.out";
    run_hook(payload(last_assistant_message => $o{first},
                     stop_hook_active       => JSON::PP::false), $repo);
    my ($out, $exit) = run_hook(payload(last_assistant_message => $o{second},
                                        stop_hook_active       => JSON::PP::true), $repo);
    return ($out, $exit, slurp($path));
}

# ----- TC-M1: on-disk valid + short/verdict-less new → REFUSE --------------
# THE round-one destructive residual, which had no evidence behind it at all.
# Under "last stop wins" a malformed re-emit destroyed the good report captured
# on the first stop — precisely when the report matters most.
{
    my $good = block_text('findings');
    my ($out, $exit, $disk) = second_stop(
        first  => $good,
        second => "report written to /somewhere/else.out",   # the acknowledgement shape
    );
    is($exit, 0, 'TC-M1: exit 0');
    is($out, '', 'TC-M1: re-emit allowed');
    is($disk, $good,
       'TC-M1: a verdict-less second message CANNOT replace a report with a verdict');
}

# ----- TC-M2: on-disk valid + valid new → REFUSE ---------------------------
# Last-stop-wins is abandoned outright, not merely narrowed. A second COMPLETE
# report is not an improvement, and accepting it reopens the overwrite window
# that TC-M1 closes.
{
    my $first  = block_text('findings');
    my ($out, $exit, $disk) = second_stop(
        first  => $first,
        second => block_text('no findings'),
    );
    is($exit, 0, 'TC-M2: exit 0');
    is($disk, $first, 'TC-M2: a second valid report does not replace the first');
}

# ----- TC-M3: forged acknowledgement as the FIRST message ------------------
# An earlier draft of this feature skipped capture when a message LOOKED like an
# acknowledgement, which made the reviewer the attestor of its own capture: send
# the ack line first and the report path stays empty while the parent reads
# success. The monotonic rule removes the mechanism — an ack arriving first is
# just a verdict-less report, captured and classified `error`.
{
    my ($repo, $leaf) = scratch_tree();
    my $forged = "report written to $leaf/security-review-output-implementation-exec.out";
    my ($out, $exit) = run_hook(
        payload(last_assistant_message => $forged, stop_hook_active => JSON::PP::false),
        $repo,
    );
    is($exit, 0, 'TC-M3: exit 0');
    is(slurp("$leaf/security-review-output-implementation-exec.out"), $forged,
       'TC-M3: the forged line is captured as the report, not skipped');
    my $obj = eval { JSON::PP->new->decode($out) };
    like(($obj && $obj->{reason}) // '', qr/cwf-review/,
         'TC-M3: it carries no verdict, so the hook demands a real report');
}

# ----- TC-M4: symlinked target → refuse, never write through ---------------
# read_existing() distinguishes "definitely absent" (ENOENT) from "could not
# tell". Only the first licenses a write; a symlink (ELOOP under O_NOFOLLOW)
# must not collapse into it.
{
    my ($repo, $leaf) = scratch_tree();
    my $decoy = "$repo/decoy.txt";
    open my $df, '>', $decoy or die $!;
    print {$df} "original decoy content\n";
    close $df;
    my $target = "$leaf/security-review-output-implementation-exec.out";
    my $symok = eval { symlink $decoy, $target; 1 };
  SKIP: {
        skip "symlink unsupported on this platform", 3 unless $symok && -l $target;
        my ($out, $exit) = run_hook(
            payload(last_assistant_message => block_text('findings'),
                    stop_hook_active       => JSON::PP::false),
            $repo,
        );
        is($exit, 0, 'TC-M4: exit 0');
        is($out, '', 'TC-M4: refused capture → no block');
        is(slurp($decoy), "original decoy content\n",
           'TC-M4: the symlink referent was NOT written through');
    }
}

# ----- TC-M5: the block chain terminates WITHOUT stop_hook_active ----------
#
# Loop safety has two independent guarantees, and only one of them was ever
# tested. `stop_hook_active` is the documented guard; the monotonic rule is the
# second, and it is load-bearing — the block fires only behind a capture that
# WROTE, so once capture starts refusing, blocking stops.
#
# This matters because the coupling is easy to break by accident. Restore
# last-stop-wins (always write) while keeping "block on capture success" and the
# chain becomes UNBOUNDED: ack captured -> classifies error -> block for a
# correction -> report captured -> classifies findings -> block for an ack ->
# forever, bounded only by the harness's own cap. Nothing else in this file
# would catch that.
#
# Every stop below omits stop_hook_active entirely, so the field cannot be doing
# the work.
{
    my ($repo, $leaf) = scratch_tree();
    my $target = "$leaf/security-review-output-implementation-exec.out";
    my $report = block_text('findings');
    my $ack    = "report written to $target";

    my $decide = sub {
        my ($msg) = @_;
        my ($out) = run_hook(payload(last_assistant_message => $msg), $repo);
        my $obj = eval { JSON::PP->new->decode($out) };
        return ($obj && $obj->{decision}) ? $obj->{decision} : 'allow';
    };

    is($decide->("Prose with no verdict block."), 'block', 'TC-M5: stop 1 blocks (no verdict)');
    is($decide->($report), 'block', 'TC-M5: stop 2 blocks (verdict now present)');
    is($decide->($ack),    'allow', 'TC-M5: stop 3 ALLOWS — refused capture ends the chain');
    is($decide->($ack),    'allow', 'TC-M5: stop 4 still allows (no oscillation)');
    is(slurp($target), $report,     'TC-M5: and the real report survived the chain');

    # A reviewer that never produces a verdict must also terminate.
    unlink $target;
    is($decide->("No verdict."),       'block', 'TC-M5: verdict-less stop 1 blocks');
    is($decide->("Still no verdict."), 'allow', 'TC-M5: verdict-less stop 2 allows (not an upgrade)');
}

#==============================================================================
# Plan family (Task 243) — captured, reconciled, but never blocked
#==============================================================================

# ----- TC-P1: plan reviewer captured at the plan-phase path ----------------
{
    my ($repo, $leaf, $parent) = scratch_tree(no_marker => 1);
    open my $mfh, '>', "$parent/plan-review-run" or die $!;
    print {$mfh} "task=239\nphase=implementation\n";
    close $mfh;

    my $report = block_text('findings');
    my ($out, $exit) = run_hook(
        payload(agent_type             => 'cwf-plan-reviewer-robustness',
                last_assistant_message => $report,
                stop_hook_active       => JSON::PP::false),
        $repo,
    );
    is($exit, 0, 'TC-P1: exit 0');
    is($out, '', 'TC-P1: plan family is captured but never blocked');
    is(slurp("$leaf/robustness-review-output-implementation.out"), $report,
       'TC-P1: written under the plan phase, distinct from implementation-exec');
}

# ----- TC-P2: per-family marker isolation ----------------------------------
# A shared marker file would let whichever MAP ran last retarget the other's
# reports. The two markers name DIFFERENT phases here, so a changeset reviewer
# reading the plan marker would write to the plan path — this pins that it does
# not, and vice versa.
{
    my ($repo, $leaf, $parent) = scratch_tree();   # changeset marker: implementation-exec
    open my $mfh, '>', "$parent/plan-review-run" or die $!;
    print {$mfh} "task=239\nphase=design\n";
    close $mfh;

    run_hook(payload(agent_type             => 'cwf-security-reviewer-changeset',
                     last_assistant_message => block_text('findings'),
                     stop_hook_active       => JSON::PP::false), $repo);
    ok(defined slurp("$leaf/security-review-output-implementation-exec.out"),
       'TC-P2: changeset reviewer used the changeset marker');
    ok(!defined slurp("$leaf/security-review-output-design.out"),
       'TC-P2: and was NOT retargeted by the plan marker');

    run_hook(payload(agent_type             => 'cwf-plan-reviewer-security',
                     last_assistant_message => block_text('no findings'),
                     stop_hook_active       => JSON::PP::false), $repo);
    ok(defined slurp("$leaf/security-review-output-design.out"),
       'TC-P2: plan reviewer used the plan marker');
}

# ----- TC-P3: plan-family phase enum is its own ----------------------------
# `implementation` and `implementation-exec` are different phases. A single
# widened enum would make them interchangeable across families.
{
    my ($repo, $leaf, $parent) = scratch_tree(no_marker => 1);
    open my $mfh, '>', "$parent/plan-review-run" or die $!;
    print {$mfh} "task=239\nphase=implementation-exec\n";   # not a plan phase
    close $mfh;
    my ($out, $exit) = run_hook(
        payload(agent_type             => 'cwf-plan-reviewer-security',
                last_assistant_message => block_text('findings')),
        $repo,
    );
    is($exit, 0, 'TC-P3: exit 0');
    ok(!defined slurp("$leaf/security-review-output-implementation-exec.out"),
       'TC-P3: an exec phase in the plan marker is rejected, not accepted');
}

# ----- TC-6: missing / malformed / symlinked run marker -------------------
{
    # (a) no marker at all
    {
        my ($repo, $leaf) = scratch_tree(no_marker => 1);
        my ($out, $exit) = run_hook(
            payload(agent_type => 'cwf-robustness-reviewer-changeset',
                    last_assistant_message => block_text('no findings')),
            $repo,
        );
        is($exit, 0, 'TC-6a: exit 0 (fail-open)');
        is($out, '', 'TC-6a: stdout empty');
        ok(!defined slurp("$leaf/robustness-review-output-implementation-exec.out"),
           'TC-6a: no marker → no file written (never a guessed phase)');
    }
    # (b) non-enum phase
    {
        my ($repo, $leaf, $parent) = scratch_tree(marker_body => "task=239\nphase=../../etc\n");
        my ($out, $exit) = run_hook(
            payload(agent_type => 'cwf-robustness-reviewer-changeset',
                    last_assistant_message => block_text('no findings')),
            $repo,
        );
        is($exit, 0, 'TC-6b: exit 0');
        ok(!defined slurp("$leaf/robustness-review-output-implementation-exec.out"),
           'TC-6b: traversal phase rejected, no file written');
    }
    # (c) non-decimal task
    {
        my ($repo, $leaf) = scratch_tree(marker_body => "task=../evil\nphase=implementation-exec\n");
        my ($out, $exit) = run_hook(
            payload(agent_type => 'cwf-robustness-reviewer-changeset',
                    last_assistant_message => block_text('no findings')),
            $repo,
        );
        is($exit, 0, 'TC-6c: exit 0');
        ok(!defined slurp("$leaf/robustness-review-output-implementation-exec.out"),
           'TC-6c: traversal task rejected, no file written');
    }
    # (d) symlink where the marker should be
    {
        my ($repo, $leaf, $parent) = scratch_tree(no_marker => 1);
        my $planted = "$repo/planted-marker";
        open my $pf, '>', $planted or die $!;
        print {$pf} "task=239\nphase=implementation-exec\n";
        close $pf;
        symlink $planted, "$parent/changeset-review-run" or die $!;
        my ($out, $exit) = run_hook(
            payload(agent_type => 'cwf-robustness-reviewer-changeset',
                    last_assistant_message => block_text('no findings')),
            $repo,
        );
        is($exit, 0, 'TC-6d: exit 0');
        ok(!defined slurp("$leaf/robustness-review-output-implementation-exec.out"),
           'TC-6d: symlinked marker NOT followed');
    }
}

# ----- TC-7: agent_type re-validation (matcher is routing, not validation) -
{
    for my $bad ('cwf-a-reviewer-changeset-reviewer-changeset',
                 'cwf-../etc-reviewer-changeset',
                 'general-purpose') {
        my ($repo, $leaf) = scratch_tree();
        my ($out, $exit) = run_hook(
            payload(agent_type => $bad, last_assistant_message => block_text('no findings')),
            $repo,
        );
        is($exit, 0, "TC-7[$bad]: exit 0");
        opendir(my $dh, $leaf) or die $!;
        my @files = grep { !/\A\.\.?\z/ } readdir $dh;
        closedir $dh;
        is(scalar @files, 0, "TC-7[$bad]: no path formed from an unvalidated agent_type");
    }
}

done_testing();
