#!/usr/bin/env perl
#
# pretooluse-changeset-review-capture.t — tests for the SubagentHandback capture
# hook (.cwf/scripts/hooks/pretooluse-changeset-review-capture), Task 279.
#
# WHY THIS HOOK EXISTS. The SubagentStop sibling reads `last_assistant_message`,
# which since Task 243's capture-then-block re-emit is usually the reviewer's
# ACKNOWLEDGEMENT rather than its report. `SubagentHandback`'s `tool_input`
# carries one key, `message`, and it IS the report — so capturing there removes
# the selection problem rather than solving it.
#
# The hook is driven as a subprocess with PreToolUse JSON on stdin. Every case
# asserts exit 0 and EMPTY STDOUT: that channel carries
# `hookSpecificOutput.permissionDecision`, so anything JSON-shaped on it would
# turn an observe-only recorder into a tool gate (TC-HB-10 makes that a loop over
# every fixture rather than a per-case afterthought).
#
# Isolation follows the sibling test's rule: SCRATCH_BASE is an EUID-derived
# literal that reads no environment, so each case runs the hook with cwd inside a
# throwaway git repo, which makes find_git_root() — and the whole derived scratch
# path — unique to that case. Nothing here can reach this repo's real scratch dir.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Path qw(make_path remove_tree);
use File::Temp qw(tempfile tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use JSON::PP;
use POSIX ();
use CWF::Common ();
use CWFTest::Fixtures qw(mode_guard permissions_enforced);

my $HOOK = "$FindBin::Bin/../.cwf/scripts/hooks/pretooluse-changeset-review-capture";

plan skip_all => 'git not available' if system('git --version >/dev/null 2>&1') != 0;

my @CLEANUP_PARENTS;
END { remove_tree($_, { safe => 1 }) for @CLEANUP_PARENTS }

our $RUN_NOW = sprintf('%d-%d-abcdef01', time, $$);

sub marker_body {
    my ($task, $phase, $run) = @_;
    $run //= $RUN_NOW;
    return "task=$task\nphase=$phase\nrun=$run\n";
}

# A throwaway git repo plus the scratch tree the hook derives from it.
# Returns ($repo, $leaf, $parent).
#
# The repo gets a real `.cwf/` directory, unlike the sibling test's fixtures:
# that is what sends `diag` to the repo-local capture log instead of the shared
# one under SCRATCH_BASE, so the log assertions below are about this case only.
sub scratch_tree {
    my (%o) = @_;
    my $task  = $o{task}  // '279';
    my $phase = $o{phase} // 'implementation-exec';

    my $repo = tempdir(CLEANUP => 1);
    # LIST FORM. Single quotes are not an escaping mechanism, and the safe form
    # already existed in the sibling test — no reason for the unsafe one to be
    # introduced beside it. `git -C` avoids the `cd` that would force a shell.
    system('git', '-C', $repo, 'init', '-q') == 0 or die 'git init failed';
    # List-form open, so no shell parses any path. Ask git for the root rather
    # than using $repo: where the tempdir is reached through a symlink git
    # reports the resolved form, and that is the form the hook's dashified
    # scratch path is built from.
    open(my $rp, '-|', 'git', '-C', $repo, 'rev-parse', '--show-toplevel')
        or die "git rev-parse: $!";
    my $root = do { local $/; <$rp> };
    close $rp;
    chomp($root //= '');
    die "no git root for $repo" unless length $root;
    make_path("$root/.cwf");

    (my $dashed = $root) =~ s{/}{-}g;
    my $parent = "$CWF::Common::SCRATCH_BASE/cwf$dashed";
    my $leaf   = "$parent/task-$task";
    make_path($leaf);
    chmod 0700, $parent, $leaf;
    push @CLEANUP_PARENTS, $parent;

    unless ($o{no_marker}) {
        open my $mfh, '>', "$parent/changeset-review-run"
            or die "cannot write run marker '$parent/changeset-review-run': $!";
        print {$mfh} $o{marker_body} // marker_body($task, $phase);
        close $mfh;
    }
    return ($root, $leaf, $parent);
}

sub plant_ledger {
    my ($parent, $agent_id, $run) = @_;
    $run //= $RUN_NOW;
    open my $fh, '>>', "$parent/review-run-ledger"
        or die "cannot append to ledger '$parent/review-run-ledger': $!";
    print {$fh} "agent_id=$agent_id run=$run\n";
    close $fh;
}

# A PreToolUse/SubagentHandback payload. `message` is wrapped in tool_input;
# every other key overrides a default.
#
# An earlier revision documented a `tool_input => undef` escape hatch, built it
# out of the file's most intricate line, and then had no caller use it — while
# the cause cases below hand-built their JSON. The interface and the call sites
# disagreed; the unused branch is gone.
sub payload {
    my (%f) = @_;
    my %d = (
        hook_event_name => 'PreToolUse',
        tool_name       => 'SubagentHandback',
        agent_type      => 'cwf-security-reviewer-changeset',
        agent_id        => 'agent-1',
        session_id      => 's1',
    );
    $d{tool_input} = { message => delete $f{message} } if exists $f{message};
    @d{keys %f} = values %f;
    return JSON::PP->new->canonical->encode(\%d);
}

# The cause cases need to OMIT keys payload() always supplies, so they take a
# key list to drop rather than hand-building the object six times over.
sub payload_without {
    my ($drop, %f) = @_;
    my $d = JSON::PP->new->decode(payload(%f));
    delete $d->{$_} for @$drop;
    return JSON::PP->new->canonical->encode($d);
}

sub block_text {
    my ($state) = @_;
    return "Analysis prose.\n\n```cwf-review\nstate: $state\n```\n";
}

# Drive a hook as a subprocess with $stdin_text on stdin, from $cwd.
# Returns ($stdout, $exit, $stderr).
#
# NO SHELL. The `cd '$cwd' && '$HOOK' < '$in' 2>'$err'` form this replaces put
# four interpolated paths through sh; every one of them is a File::Temp path
# today, but single quotes are not an escaping mechanism and File::Temp honours
# $TMPDIR. A fork with chdir and redirected handles removes the shell.
#
# `exec {$hook} $hook`, NOT `exec($hook)`. The one-argument form is the whole
# point of this sub and getting it wrong silently undoes it: perl hands a single
# string to /bin/sh the moment it contains a shell metacharacter, so a checkout
# path with a `;` in it would execute whatever follows, and one with a space
# would word-split and fail obscurely. Verified by the reviewer that caught it,
# not assumed. The indirect-object form takes the program and the argument list
# separately, which can never reach a shell.
sub run_in {
    my ($hook, $stdin_text, $cwd) = @_;
    my ($fh, $in) = tempfile(UNLINK => 1);
    binmode $fh, ':utf8';
    print $fh $stdin_text;
    close $fh;
    my (undef, $opath) = tempfile(UNLINK => 1);
    my (undef, $epath) = tempfile(UNLINK => 1);

    my $pid = fork();
    die "fork: $!" unless defined $pid;
    unless ($pid) {
        # POSIX::_exit, never exit(): an exit() here runs inherited END blocks,
        # and File::Temp's CLEANUP would rmtree the parent's tempdirs.
        chdir($cwd)                      or POSIX::_exit(127);
        open(STDIN,  '<', $in)           or POSIX::_exit(127);
        open(STDOUT, '>', $opath)        or POSIX::_exit(127);
        open(STDERR, '>', $epath)        or POSIX::_exit(127);
        exec {$hook} $hook or POSIX::_exit(127);
    }
    waitpid($pid, 0);
    my $exit = $? >> 8;
    return (slurp($opath) // '', $exit, slurp($epath) // '');
}

sub run_hook { return run_in($HOOK, @_) }

sub slurp {
    my ($p) = @_;
    return undef unless -e $p;
    open my $fh, '<:encoding(UTF-8)', $p or return undef;
    my $c = do { local $/; <$fh> };
    close $fh;
    return $c;
}

sub log_lines {
    my ($root) = @_;
    my $t = slurp("$root/.cwf/changeset-review-capture.log");
    return () unless defined $t;
    return grep { length } split /\n/, $t;
}

# Count them through a list assignment. Calling log_lines in scalar context
# directly would put the SUB in scalar context, where its `return ()` yields
# undef rather than 0.
sub log_count {
    my @l = log_lines(@_);
    return scalar @l;
}

sub target_of {
    my ($leaf, $reviewer, $phase) = @_;
    $reviewer //= 'security';
    $phase    //= 'implementation-exec';
    return "$leaf/$reviewer-review-output-$phase.out";
}

my $REPORT = "# Findings\n\nOne real finding.\n\n```cwf-review\nstate: findings\n```\n";

#==============================================================================
# TC-HB-1 (AC2) — RED FIRST, then the happy path it becomes
#==============================================================================

# TC-HB-1 is an ABSENT-FILE red: before Step 3 there is no hook to run, so a
# well-formed hand-back writes nothing. Recorded as such in f- rather than
# dressed up as a behavioural red — see e-testing-plan.md § "AC2's red is an
# absent-file red".
{
    my ($root, $leaf, $parent) = scratch_tree();
    plant_ledger($parent, 'agent-1');
    my ($out, $exit) = run_hook(payload(message => $REPORT), $root);
    my $target = target_of($leaf);
    ok(-e $target, 'TC-HB-1: a well-formed hand-back produces an artefact')
        or diag("no artefact at $target (exit $exit, stdout '$out')");
}

#==============================================================================
# TC-HB-2 (FR2, FR3) — byte-exact capture of tool_input.message
#==============================================================================

# The provenance header and fence neutralisation named by AC10 are applied by
# review-report-preserve when the artefact is copied into the task tree, not by
# the writer — TC-R-6 owns them. What this case pins is that the writer hands
# that step the reviewer's bytes and nothing else.
{
    my ($root, $leaf, $parent) = scratch_tree();
    plant_ledger($parent, 'agent-1');
    my ($out, $exit, $err) = run_hook(payload(message => $REPORT), $root);
    is(slurp(target_of($leaf)), $REPORT, 'TC-HB-2: the artefact is the hand-back message, byte-exact');
    is($out,  '', 'TC-HB-2: stdout empty');
    is($exit, 0,  'TC-HB-2: exit 0');
    is($err,  '', 'TC-HB-2: a successful capture is silent on stderr too');
}

#==============================================================================
# TC-HB-3…TC-HB-8 — one named cause per failure, never a shared silent return
#==============================================================================

# Each fixture is ($name, $payload_json, $token). The list is reused by TC-HB-10
# so a path added here without a stdout assertion fails that loop.
my @CAUSE_CASES = (
    ['TC-HB-3 tool_input absent',
     payload_without(['tool_input']),                        'handback-no-tool-input'],

    ['TC-HB-4 tool_input is an arrayref',
     payload(tool_input => ['message']),                     'handback-no-tool-input'],

    ['TC-HB-4b tool_input is a plain scalar',
     payload(tool_input => 'message'),                       'handback-no-tool-input'],

    ['TC-HB-5 message key absent',
     payload(tool_input => { prompt => 'not the message' }), 'handback-no-message'],

    ['TC-HB-6 message is a hashref',
     payload(tool_input => { message => { text => 'nope' } }), 'handback-message-not-text'],

    ['TC-HB-7 message is the empty string',
     payload(message => ''),                                 'handback-message-empty'],

    ['TC-HB-8 agent_id absent',
     payload_without(['agent_id'], message => $REPORT),      'handback-no-agent-id'],
);

my @STDOUT_FIXTURES;          # ($name, $json) pairs for TC-HB-10

for my $c (@CAUSE_CASES) {
    my ($name, $json, $token) = @$c;
    my ($root, $leaf, $parent) = scratch_tree();
    plant_ledger($parent, 'agent-1');
    my ($out, $exit, $err) = run_hook($json, $root);
    ok(!-e target_of($leaf), "$name: nothing written");
    like($err, qr/\Q$token\E/, "$name: names the cause '$token' on stderr");
    my @l = log_lines($root);
    ok((grep { /\Q$token\E/ } @l), "$name: and in the capture log");
    push @STDOUT_FIXTURES, [$name, $json];
}

# TC-HB-6's second half: a ref must never be coerced into the artefact.
{
    my ($root, $leaf, $parent) = scratch_tree();
    plant_ledger($parent, 'agent-1');
    run_hook($CAUSE_CASES[4][1], $root);
    my $t = slurp(target_of($leaf));
    ok(!defined $t, 'TC-HB-6: a hashref message never reaches the artefact as HASH(0x…)');
}

# TC-HB-7's whole point: an empty string is its OWN cause, not "absent". Driven
# through the HOOK, because the earlier form of this case compared two string
# literals written in this file — it passed if the hook emitted the same token
# for both, or neither, or was deleted. An assertion that cannot fail is
# measuring its own source.
{
    my ($root, $leaf, $parent) = scratch_tree();
    plant_ledger($parent, 'agent-1');
    my (undef, undef, $empty_err) = run_hook($CAUSE_CASES[5][1], $root);
    my (undef, undef, $absent_err) = run_hook($CAUSE_CASES[3][1], $root);
    isnt($empty_err, $absent_err,
         'TC-HB-7: the hook emits a DIFFERENT cause for an empty message than for an absent one');
    like($empty_err,  qr/handback-message-empty/, 'TC-HB-7: empty names itself');
    unlike($empty_err, qr/handback-no-message/,
           'TC-HB-7: and an empty string never collapses into "absent"');
}

#==============================================================================
# TC-HB-9 (c- D12) — the roster gate refuses SILENTLY
#==============================================================================

# Under a TOOL-NAME matcher every subagent of every type reaches this hook as the
# NORMAL case, so a diagnostic per unrelated hand-back would make the log
# useless. Asserting the silence is what proves the matcher widening was thought
# about rather than inherited.
{
    my ($root, $leaf, $parent) = scratch_tree();
    plant_ledger($parent, 'agent-1');
    my $before = log_count($root);
    my ($out, $exit, $err) = run_hook(
        payload(message => $REPORT, agent_type => 'some-unrelated-agent'), $root);
    ok(!-e target_of($leaf), 'TC-HB-9: a non-reviewer hand-back writes nothing');
    is(log_count($root), $before, 'TC-HB-9: and logs nothing — the silence is the point');
    is($err, '', 'TC-HB-9: nothing on stderr either');
}

# TC-HB-9b: the case the original TC-HB-9 could not catch, and which two lenses
# found. Its fixture passed a well-formed `message`, so every field guard
# SUCCEEDED and only the happy path ever reached the roster gate. A non-reviewer
# whose payload ALSO trips a field guard is the real test of the ordering: with
# the guards ahead of the gate, any subagent in any project could append to an
# uncapped repo-local log without ever being a reviewer.
{
    my ($root, $leaf, $parent) = scratch_tree();
    plant_ledger($parent, 'agent-1');
    my $before = log_count($root);
    for my $json (
        JSON::PP->new->canonical->encode({
            hook_event_name => 'PreToolUse', tool_name => 'SubagentHandback',
            agent_type => 'some-unrelated-general-agent', agent_id => 'agent-1' }),
        JSON::PP->new->canonical->encode({
            hook_event_name => 'PreToolUse', tool_name => 'SubagentHandback',
            agent_type => 'some-unrelated-general-agent', agent_id => 'agent-1',
            tool_input => { message => '' } }),
        JSON::PP->new->canonical->encode({
            hook_event_name => 'PreToolUse', tool_name => 'SubagentHandback',
            tool_input => { message => 'text' } }),          # no agent_type at all
    ) {
        my ($out, $exit, $err) = run_hook($json, $root);
        is($err, '', 'TC-HB-9b: a non-reviewer tripping a field guard says nothing');
        is($out, '', 'TC-HB-9b: stdout empty');
        is($exit, 0, 'TC-HB-9b: exit 0');
    }
    is(log_count($root), $before,
       'TC-HB-9b: and the roster gate ran FIRST — not one line reached the log');
}

#==============================================================================
# TC-HB-16 — fail-open is not fail-silent, on the three paths that were
#==============================================================================

# The header promised "every failure names its own cause"; three exits inside
# the eval emitted nothing and `$@` was never inspected. The worst of them is
# the decode failure: a payload-shape change would have written nothing, said
# nothing, and then been misreported by the stop hook as registration drift.
{
    my @cases = (
        ['',                    'handback-empty-stdin'],
        ['not json at all',     'handback-internal-error'],
        ['[1,2,3]',             'handback-payload-not-object'],
    );
    for my $c (@cases) {
        my ($json, $token) = @$c;
        my ($root, $leaf, $parent) = scratch_tree();
        my ($out, $exit, $err) = run_hook($json, $root);
        like($err, qr/\Q$token\E/, "TC-HB-16: '$token' is named on stderr");
        ok((grep { /\Q$token\E/ } log_lines($root)), "TC-HB-16: '$token' reaches the log");
        is($out,  '', "TC-HB-16: '$token' -> stdout still empty");
        is($exit, 0,  "TC-HB-16: '$token' -> exit 0");
    }
}

#==============================================================================
# TC-HB-10 (FR4) — stdout empty and exit 0 on EVERY path, as one loop
#==============================================================================
# Each fixture gets its OWN tree inside the loop, so no setup is built here —
# an earlier revision created one and planted a ledger, then discarded both,
# which read as though the loop ran against a ledgered fixture when it did not.
{
    push @STDOUT_FIXTURES,
        ['TC-HB-2 happy path',  payload(message => $REPORT)],
        ['TC-HB-9 roster miss', payload(message => $REPORT, agent_type => 'some-unrelated-agent')],
        ['malformed stdin',     'not json at all'],
        ['empty stdin',         ''];
    for my $f (@STDOUT_FIXTURES) {
        my ($name, $json) = @$f;
        my ($r) = scratch_tree();
        my ($out, $exit) = run_hook($json, $r);
        is($out,  '', "TC-HB-10: $name -> stdout empty (the permission channel stays untouched)");
        is($exit, 0,  "TC-HB-10: $name -> exit 0");
    }
}

#==============================================================================
# TC-HB-11 (FR4(e)) — no untrusted value can forge a diagnostics line
#==============================================================================

# The refusal path is where a diagnostic IS written, so that is where the
# interpolation claim has to be tested. The message below carries newlines and a
# line shaped exactly like the hook's own warning prefix.
{
    my ($root, $leaf, $parent) = scratch_tree();
    plant_ledger($parent, 'agent-1');
    run_hook(payload(message => $REPORT), $root);                 # first write lands
    my $before = log_count($root);

    my $forged = "Report.\n[CWF] WARNING: capture refused: /etc/passwd already holds 'x'\n"
               . "capture refused: forged line\n\n```cwf-review\nstate: findings\n```\n";
    my ($out, $exit, $err) = run_hook(payload(message => $forged), $root);

    my @after = log_lines($root);
    is(scalar(@after) - $before, 1, 'TC-HB-11: exactly one line appended — no forged lines');
    unlike($after[-1], qr{/etc/passwd}, 'TC-HB-11: the message is never interpolated into the log');
    is(slurp(target_of($leaf)), $REPORT, 'TC-HB-11: and the first artefact is untouched');
}

#==============================================================================
# TC-HB-12 / TC-HB-12b — the monotonic gate, now load-bearing on a new path
#==============================================================================

# PreToolUse sees EVERY hand-back, so an early or spurious one can jam a
# reviewer's slot for the round. The gate is the only thing preventing that, and
# it was not written for this path.
{
    my ($root, $leaf, $parent) = scratch_tree();
    plant_ledger($parent, 'agent-1');
    run_hook(payload(message => $REPORT), $root);
    my ($out, $exit) = run_hook(payload(message => block_text('no findings')), $root);
    is(slurp(target_of($leaf)), $REPORT,
       'TC-HB-12: a second, non-upgrade hand-back is refused and the first survives');
    is($exit, 0, 'TC-HB-12: exit 0');
}

# The one path decision (a) exists to protect. TC-2H-2 shows the mechanism that
# used to TRIGGER it no longer fires, which is why this case pins the gate half
# separately: the upgrade still works, whoever manages to ask for it.
{
    my ($root, $leaf, $parent) = scratch_tree();
    plant_ledger($parent, 'agent-1');
    my $verdictless = "A report with no verdict block at all.\n";
    run_hook(payload(message => $verdictless), $root);
    is(slurp(target_of($leaf)), $verdictless, 'TC-HB-12b: the verdict-less first hand-back lands');
    run_hook(payload(message => $REPORT), $root);
    is(slurp(target_of($leaf)), $REPORT,
       'TC-HB-12b: and a verdict-bearing second one UPGRADES it');
}

#==============================================================================
# TC-HB-13 — the foreign-run straggler is refused through the new front door
#==============================================================================
{
    my ($root, $leaf, $parent) = scratch_tree();
    # A WELL-FORMED but different run id. A malformed one would be rejected by
    # the ledger reader and fall through to the fail-open `unledgered` branch,
    # which captures — so the case would pass for the wrong reason, or as here
    # fail while the mechanism works.
    plant_ledger($parent, 'agent-1', sprintf('%d-%d-beefcafe', time - 9999, $$));
    my ($out, $exit, $err) = run_hook(payload(message => $REPORT), $root);
    ok(!-e target_of($leaf), 'TC-HB-13: a straggler from another run is refused');
    ok((grep { /foreign-run/ } log_lines($root)), 'TC-HB-13: and the refusal names itself');
    is($exit, 0, 'TC-HB-13: exit 0');
}

#==============================================================================
# TC-HB-14 (FR7) — fail-open is not fail-silent
#==============================================================================

# The outer eval would otherwise swallow the write failure entirely. FR7 requires
# the tool call to proceed; NFR2 requires the failure to be announced. Both.
{
    my ($root, $leaf, $parent) = scratch_tree();
    plant_ledger($parent, 'agent-1');
    # mode_guard, not a bare chmod pair: an inline restore is skipped if anything
    # between the two dies, and File::Temp cannot clean a directory it cannot
    # enter — so the tempdir survives and poisons later runs. The guard restores
    # on scope exit however the block leaves.
    # permissions_enforced, because a chmod denial is a PRECONDITION, not a
    # given: under root, CAP_DAC_OVERRIDE, or a filesystem that does not enforce
    # permission bits, the hook writes happily and this case goes red for the
    # environment rather than for a defect. Three existing test files already
    # gate on it; this one imported mode_guard from the same module and not
    # this, which is how a flaky environment-dependent test gets written.
  SKIP: {
        skip 'permission bits not enforced here (root / CAP_DAC_OVERRIDE / fs)', 4
            unless permissions_enforced($leaf);
        my ($out, $exit, $err);
        {
            my $guard = mode_guard($leaf);
            chmod 0500, $leaf;
            ($out, $exit, $err) = run_hook(payload(message => $REPORT), $root);
        }
        ok(!-e target_of($leaf), 'TC-HB-14: an unwritable leaf writes nothing');
        like($err, qr/capture failed/, 'TC-HB-14: the failure is announced, not swallowed');
        is($out,  '', 'TC-HB-14: stdout still empty — the tool call is allowed');
        is($exit, 0,  'TC-HB-14: exit 0');
    }
}

#==============================================================================
# TC-HB-15 (AC9) — registration and manifest
#==============================================================================

# The rooted-command half lives in t/validate-hooks.t, which owns
# CWF::Validate::Hooks::command_is_rooted. What belongs here is that the hook
# declares the directives cwf-claude-settings-merge reads, and that the manifest
# records it with the 0500 ceiling every other hook carries.
{
    my $src = slurp($HOOK);
    ok(defined $src, 'TC-HB-15: the hook exists');
  SKIP: {
        skip 'hook absent', 3 unless defined $src;
        like($src, qr/^# cwf-hook-event: PreToolUse$/m,     'TC-HB-15: declares its event');
        like($src, qr/^# cwf-hook-matcher: SubagentHandback$/m, 'TC-HB-15: declares its matcher');
        my $m = slurp("$FindBin::Bin/../.cwf/security/script-hashes.json");
        my $j = JSON::PP->new->decode($m);
        my $e = $j->{scripts}{'pretooluse-changeset-review-capture'};
        is(($e && $e->{permissions}), '0500', 'TC-HB-15: manifest records the 0500 ceiling');
    }
}

# The .pm takes NO permissions key — the Task 164 mistake, recorded in this
# project's guidance and asserted here rather than remembered.
{
    my $m = slurp("$FindBin::Bin/../.cwf/security/script-hashes.json");
    my $j = JSON::PP->new->decode($m);
    my $e = $j->{lib}{'CWF::ReviewCapture'};
    ok($e, 'TC-HB-15: the module is in the manifest');
    ok(($e && !exists $e->{permissions}),
       'TC-HB-15: and takes no permissions key — a .pm is not a hook');
}

done_testing();
