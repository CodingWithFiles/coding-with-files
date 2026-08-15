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
sub run_hook {
    my ($stdin_text, $cwd) = @_;
    my ($fh, $path) = tempfile(UNLINK => 1);
    binmode $fh, ':utf8';
    print $fh $stdin_text;
    close $fh;
    my $prefix = defined $cwd ? "cd '$cwd' && " : '';
    my $out = `$prefix'$HOOK' < '$path'`;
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
my @CLEANUP_PARENTS;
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

# ----- TC-H2: no valid block, not looping → block --------------------------
{
    my ($out, $exit) = run_hook(payload(
        last_assistant_message => "Prose with no verdict block whatsoever.",
        stop_hook_active       => JSON::PP::false,
    ));
    is($exit, 0, 'TC-H2: exit 0');
    my $obj = eval { JSON::PP->new->decode($out) };
    ok($obj && ref $obj eq 'HASH', 'TC-H2: stdout is valid JSON');
    is($obj->{decision}, 'block', 'TC-H2: decision is block');
    like($obj->{reason}, qr/cwf-review/, 'TC-H2: reason instructs a cwf-review re-emit');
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
    my ($out, $exit) = run_hook(payload(
        last_assistant_message => $nasty,
        stop_hook_active       => JSON::PP::false,
    ));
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
    is($out, '', 'TC-1: stdout empty (advisory reviewer never blocks)');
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
       'TC-2: LAST stop wins — the corrected report is on disk');
}

# ----- TC-3: widened matcher does not widen the block ----------------------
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
        is($out, '', "TC-3/$r: NO block JSON — only the security reviewer is forced");
        ok(defined slurp("$leaf/$r-review-output-implementation-exec.out"),
           "TC-3/$r: report still captured");
    }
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
