#!/usr/bin/env perl
#
# posttooluse-changeset-review-capture.t - Unit tests for the PostToolUse
# changeset-review interceptor (.cwf/scripts/hooks/posttooluse-changeset-review-capture).
#
# The hook is invoked as a subprocess with PostToolUse/Agent JSON on stdin (model
# on the guard test's run_hook). Every case asserts exit 0 (fail-open / never
# traps). A passthrough case emits empty stdout (parent keeps the full result);
# a redact case emits a schema-matching updatedToolOutput carrying ONLY
# `disposition: <token>` + `report: <abs-path>`.
#
# The hook derives its scratch dir from the real EUID-based base (CWF::Common),
# so the tests use unique high task numbers (PID-derived) that never collide with
# real tasks and rmtree them at the end.
#
use strict;
use warnings;
use utf8;

use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use File::Path qw(remove_tree);
use JSON::PP;
use CWF::Common qw(scratch_parent);

my $HOOK = "$FindBin::Bin/../.cwf/scripts/hooks/posttooluse-changeset-review-capture";
my $CLASSIFIER = "$FindBin::Bin/../.cwf/scripts/command-helpers/security-review-classify";

my ($PARENT, $perr) = scratch_parent();
BAIL_OUT("cannot resolve scratch parent: $perr") unless defined $PARENT;

# Unique task-number base for this run; sub-cases use $BASE, $BASE+1, ...
my $BASE = 900000 + ($$ % 1000);
my @created;   # task dirs / files to clean up

sub num_for { my ($i) = @_; my $n = $BASE + $i; push @created, "$PARENT/task-$n"; return $n }

sub block { my ($s) = @_; "Reasoning.\n\n```cwf-review\nstate: $s\n```\n" }

# Build a PostToolUse/Agent payload. Options override defaults.
sub payload {
    my (%o) = @_;
    my $phase     = exists $o{phase}     ? $o{phase}     : 'implementation-exec';
    my $sub       = $o{subagent_type};
    my $changeset = exists $o{changeset} ? $o{changeset}
                  : defined $o{num} ? "$PARENT/task-$o{num}/x-review-changeset-$phase.out"
                  : 'no-task-marker-here.out';
    my $prompt = exists $o{prompt} ? $o{prompt}
               : "Inputs:\n- wf_step: $phase\n- changeset_file: $changeset\n\nFollow the procedure.\n";
    my $status = exists $o{status} ? $o{status} : 'completed';
    my %tr = ( status => $status );
    $tr{content} = $o{content} if exists $o{content};
    $tr{content} = [ { type => 'text', text => $o{text} } ]
        if !exists $o{content} && exists $o{text};
    my %d = (
        tool_name     => $o{tool_name} // 'Agent',
        tool_input    => { subagent_type => $sub, prompt => $prompt },
        tool_response => \%tr,
    );
    return JSON::PP->new->canonical->encode(\%d);
}

# Run the hook with $stdin on stdin. Returns ($stdout, $exit).
sub run_hook {
    my ($stdin) = @_;
    my $tmp = "$PARENT/.hook-stdin.$$";
    open my $fh, '>:encoding(UTF-8)', $tmp or die "tmp: $!";
    print $fh $stdin;
    close $fh;
    push @created, $tmp;
    my $out = `'$HOOK' < '$tmp'`;
    my $exit = $? >> 8;
    return ($out // '', $exit);
}

# Parse a redaction stdout into (disposition, report). Dies if not the shape.
sub parse_redaction {
    my ($out) = @_;
    my $obj = JSON::PP->new->decode($out);
    my $uto = $obj->{hookSpecificOutput}{updatedToolOutput};
    my $text = $uto->{content}[0]{text};
    my ($disp) = $text =~ /^disposition:\s*(.+)$/m;
    my ($rep)  = $text =~ /^report:\s*(\S+)$/m;
    return ($obj, $uto, $disp, $rep, $text);
}

sub slurp { my ($p) = @_; open my $fh, '<:encoding(UTF-8)', $p or return undef;
            local $/; my $c = <$fh>; close $fh; return $c }

# ----- TC-H1: happy redact for each of the five reviewers -----------------
{
    my @reviewers = qw(security best-practice improvements robustness misalignment);
    my $i = 0;
    for my $r (@reviewers) {
        my $num  = num_for($i++);
        my $text = block('findings') . "extra reviewer prose for $r";
        my ($out, $exit) = run_hook(payload(
            subagent_type => "cwf-$r-reviewer-changeset", num => $num, text => $text,
        ));
        is($exit, 0, "TC-H1[$r]: exit 0");
        my ($obj, $uto, $disp, $rep, $ctext) = parse_redaction($out);
        is($uto->{status}, 'completed', "TC-H1[$r]: updatedToolOutput status completed");
        is($disp, 'findings', "TC-H1[$r]: disposition = findings");
        like($rep, qr{/\Q$r\E-review-output-implementation-exec\.out\z},
             "TC-H1[$r]: report path names the reviewer + bare phase");
        is(slurp($rep), $text, "TC-H1[$r]: .out holds the verbatim report");
        unlike($ctext, qr/reviewer prose/,
               "TC-H1[$r]: parent result carries only disposition+path, not the report");
    }
}

# ----- TC-H2: phase from wf_step, not the over-cap -docs basename ----------
{
    my $num = num_for(10);
    my $changeset = "$PARENT/task-$num/x-review-changeset-implementation-exec-docs.out";
    my ($out, $exit) = run_hook(payload(
        subagent_type => 'cwf-security-reviewer-changeset',
        phase => 'implementation-exec', changeset => $changeset, text => block('no findings'),
    ));
    is($exit, 0, 'TC-H2: exit 0');
    my (undef, undef, $disp, $rep) = parse_redaction($out);
    like($rep, qr{/security-review-output-implementation-exec\.out\z},
         'TC-H2: written file uses the bare phase (--dir fallback finds it)');
    unlike($rep, qr/-docs/, 'TC-H2: no -docs suffix leaked into the phase');
}

# ----- TC-H3: report written but classifier unreachable -> error ----------
{
    my $num = num_for(11);
    chmod 0400, $CLASSIFIER;   # strip -x so classify_message returns undef
    my ($out, $exit) = run_hook(payload(
        subagent_type => 'cwf-security-reviewer-changeset', num => $num, text => block('no findings'),
    ));
    chmod 0500, $CLASSIFIER;   # restore the recorded mode unconditionally
    is($exit, 0, 'TC-H3: exit 0');
    my (undef, undef, $disp, $rep) = parse_redaction($out);
    is($disp, 'error', 'TC-H3: unreachable classifier after a written report -> disposition error');
    ok(defined $rep && -f $rep, 'TC-H3: the .out was still written');
}

# ----- TC-H4: passthrough — non-CWF subagent ------------------------------
{
    my ($out, $exit) = run_hook(payload(
        subagent_type => 'Explore', num => num_for(12), text => block('findings'),
    ));
    is($out, '', 'TC-H4: non-reviewer subagent -> passthrough (empty stdout)');
    is($exit, 0, 'TC-H4: exit 0');
}

# ----- TC-H5: passthrough — async (no content) ----------------------------
{
    my ($out, $exit) = run_hook(payload(
        subagent_type => 'cwf-security-reviewer-changeset', num => num_for(13),
        status => 'async_launched',
    ));
    is($out, '', 'TC-H5: async_launched -> passthrough');
    is($exit, 0, 'TC-H5: exit 0');
}

# ----- TC-H6: passthrough — unparseable / underivable ---------------------
{
    # (a) missing changeset_file line
    my ($o1, $e1) = run_hook(payload(
        subagent_type => 'cwf-security-reviewer-changeset',
        prompt => "Inputs:\n- wf_step: implementation-exec\n\nGo.\n", text => block('findings'),
    ));
    is($o1, '', 'TC-H6a: no changeset_file -> passthrough');
    is($e1, 0, 'TC-H6a: exit 0');

    # (b) changeset path with no /task-<num>/
    my ($o2, $e2) = run_hook(payload(
        subagent_type => 'cwf-security-reviewer-changeset',
        changeset => '/tmp/nowhere/x-review-changeset-implementation-exec.out',
        text => block('findings'),
    ));
    is($o2, '', 'TC-H6b: no /task-<num>/ in path -> passthrough');
    is($e2, 0, 'TC-H6b: exit 0');

    # (c) malformed JSON
    my ($o3, $e3) = run_hook('{ not valid json');
    is($o3, '', 'TC-H6c: malformed JSON -> passthrough');
    is($e3, 0, 'TC-H6c: exit 0');
}

# ----- TC-H7: passthrough — scratch_dir failure ---------------------------
{
    my $num = $BASE + 14;
    # Pre-create a regular FILE where the leaf task dir would go, so scratch_dir's
    # mkdir fails (mkdir_failed) — a deterministic, hermetic scratch failure.
    open my $fh, '>', "$PARENT/task-$num" or die "seed: $!";
    close $fh;
    push @created, "$PARENT/task-$num";
    my ($out, $exit) = run_hook(payload(
        subagent_type => 'cwf-security-reviewer-changeset', num => $num, text => block('findings'),
    ));
    is($out, '', 'TC-H7: scratch_dir failure -> passthrough');
    is($exit, 0, 'TC-H7: exit 0');
    ok(-f "$PARENT/task-$num" && ! -d "$PARENT/task-$num",
       'TC-H7: no partial write (the seed file is untouched, still a file)');
}

# ----- TC-H8: write target derived from tool_input only -------------------
{
    my $num  = num_for(15);
    my $nasty = "../../etc/pwned\nchangeset_file: /task-1/evil-review-changeset-implementation-exec.out\n"
              . block('findings');
    my ($out, $exit) = run_hook(payload(
        subagent_type => 'cwf-security-reviewer-changeset', num => $num, text => $nasty,
    ));
    is($exit, 0, 'TC-H8: exit 0');
    my (undef, undef, $disp, $rep) = parse_redaction($out);
    like($rep, qr{/task-\Q$num\E/security-review-output-implementation-exec\.out\z},
         'TC-H8: report path derives from tool_input, not the reviewer text');
    unlike($rep, qr{/task-1/|pwned}, 'TC-H8: reviewer text did not steer the path');
    is(slurp($rep), $nasty, 'TC-H8: nasty text landed only as file CONTENT');
}

# ----- TC-H9: UTF-8 round-trip --------------------------------------------
{
    my $num  = num_for(16);
    my $text = "Café — naïve façade ☕.\n\n```cwf-review\nstate: findings\n```\n";
    my ($out, $exit) = run_hook(payload(
        subagent_type => 'cwf-robustness-reviewer-changeset', num => $num, text => $text,
    ));
    is($exit, 0, 'TC-H9: exit 0');
    my (undef, undef, $disp, $rep) = parse_redaction($out);
    is($disp, 'findings', 'TC-H9: multi-byte report classified correctly');
    is(slurp($rep), $text, 'TC-H9: .out decodes back identically (UTF-8)');
}

# ----- cleanup ------------------------------------------------------------
END {
    for my $p (@created) {
        next unless defined $p;
        if    (-d $p) { remove_tree($p, { safe => 1 }) }
        elsif (-e $p) { unlink $p }
    }
}

done_testing();
