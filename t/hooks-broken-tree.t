#!/usr/bin/env perl
#
# t/hooks-broken-tree.t - Task 289.2 TC-4.2 (and TC-5.6): every hook, Claude
# Code's and the git post-checkout part, keeps its own exit code on a task tree,
# never 65 (broken_tree's untrapped exit) or 255 (an uncaught die), and never
# warns that the trap variable is "used only once".
#
# Each hook runs as a COPY inside a fixture repository, so anything a hook logs
# beside itself lands in the fixture, with the real .cwf/lib on PERL5LIB.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Basename qw(basename);
use FindBin;
use JSON::PP;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo create_task_chain isolate_git write_file
                         read_file run_cmd tap_utf8);
tap_utf8();

local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

my $ROOT  = "$FindBin::Bin/..";
my @HOOKS = (
    (map { "$ROOT/.cwf/scripts/hooks/$_" }
     grep { !/\A\./ } do { opendir my $dh, "$ROOT/.cwf/scripts/hooks" or die; readdir $dh }),
    "$ROOT/.cwf/templates/install/githooks/post-checkout.d/10-cwf-task-stack",
);

# A fixture repo whose task tree is $kind, every hook copied in, the write guard
# set to enforce, and 5-feature-p on top of the task stack.
sub fixture {
    my ($kind) = @_;
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or return;
    my $ig = "$repo/implementation-guide";
    write_file("$ig/cwf-project.json", JSON::PP->new->canonical->encode({
        'supported-task-types' => [qw(feature bugfix hotfix chore discovery)],
        sandbox => { enabled => JSON::PP::true, 'planning-write-guard' => 'enforce' },
    }));
    create_task_chain($ig, '5-feature-p', '5.1-bugfix-a');
    create_task_chain($ig, '5-feature-p', '5.2-chore-b')       if $kind eq 'valid';
    create_task_chain($ig, '5-feature-p', '5.1-feature-b')     if $kind eq 'dup-siblings';
    write_file("$repo/.cwf/task-stack", "5-feature-p\n");
    for my $h (@HOOKS) {
        my $copy = "$repo/.cwf/scripts/hooks/" . basename($h);
        write_file($copy, read_file($h), 0700);
    }
    return $repo;
}

sub payload {
    my ($hook, $repo) = @_;
    my %p = (
        'pretooluse-planning-write-guard' =>
            { hook_event_name => 'PreToolUse', tool_name => 'Write',
              tool_input => { file_path => "$repo/.cwf/x", content => 'x' } },
        'pretooluse-changeset-review-capture' =>
            { hook_event_name => 'PreToolUse', tool_name => 'Agent',
              tool_input => { subagent_type => 'cwf-security-reviewer-changeset', prompt => 'x' } },
        'subagentstart-changeset-review-ledger' =>
            { hook_event_name => 'SubagentStart', agent_type => 'cwf-security-reviewer-changeset', agent_id => 'a1' },
        'subagentstop-changeset-review-capture' =>
            { hook_event_name => 'SubagentStop', agent_type => 'cwf-security-reviewer-changeset',
              agent_id => 'a1', last_assistant_message => 'x' },
        'sessionstart-hooks-check'        => { hook_event_name => 'SessionStart' },
        'userpromptsubmit-context-inject' => { hook_event_name => 'UserPromptSubmit', prompt => 'hi' },
        'stop-stale-status-detector'      => { hook_event_name => 'Stop' },
        'stop-uncommitted-changes-warning'=> { hook_event_name => 'Stop' },
    );
    my $q = { questions => [{ question => "Why.\n\nCommand: ls", options => [{ label => 'Yes' }, { label => 'No' }] }] };
    $p{"posttooluse-owner-$_"} = { hook_event_name => 'PostToolUse', tool_name => 'AskUserQuestion', tool_input => $q,
        tool_response => { %$q, answers => { "Why.\n\nCommand: ls" => 'Yes' } } } for qw(tap question-stop);
    my $body = $p{$hook}
            // { hook_event_name => 'PreToolUse', tool_name => 'Bash', tool_input => { command => 'ls' } };
    return JSON::PP->new->canonical->encode($body);
}

# Run every hook against a fresh $kind fixture: { hook => [exit, stdout, stderr] }.
sub run_hooks {
    my ($kind) = @_;
    my $repo = fixture($kind) or return;
    local $ENV{PERL5LIB} = join ':', grep { defined && length } "$ROOT/.cwf/lib", $ENV{PERL5LIB};
    local $ENV{CLAUDE_PROJECT_DIR} = $repo;
    my %r;
    for my $h (@HOOKS) {
        my $name = basename($h);
        my @argv = $name eq '10-cwf-task-stack' ? ('HEAD', 'HEAD', 1) : ();
        $r{$name} = [ run_cmd({ chdir => $repo, stdin => payload($name, $repo) },
                              "$repo/.cwf/scripts/hooks/$name", @argv) ];
    }
    return \%r;
}

my $valid = run_hooks('valid') or plan skip_all => 'git unavailable';

subtest 'TC-4.2: on a valid tree no hook exits 65 or 255, or warns about the trap' => sub {
    for my $name (sort keys %$valid) {
        my ($rc, undef, $err) = @{ $valid->{$name} };
        ok($rc != 65 && $rc != 255 && $rc >= 0, "$name: exit $rc") or diag $err;
        unlike($err, qr/used only once/, "$name: no 'used only once'");
    }
};

my $broken = run_hooks('dup-siblings');

# Each hook's own error path: the post-checkout part reports its failure and
# exits 1 (git keeps the checkout whatever it exits); every Claude Code hook
# exits as it would on a valid tree.
subtest 'TC-5.6: on a broken tree every hook keeps its own exit code' => sub {
    my %own = ('10-cwf-task-stack' => 1);
    for my $name (sort keys %$broken) {
        my ($rc, undef, $err) = @{ $broken->{$name} };
        is($rc, $own{$name} // $valid->{$name}[0], "$name: exit $rc") or diag $err;
        unlike($err, qr/used only once/, "$name: no 'used only once'");
    }
    like($broken->{'posttooluse-owner-tap'}[1], qr/nothing ran: The command is not one a Yes can run/,
         'the owner-tap hook reads the answer, and does not report its own failure');
    like($broken->{'10-cwf-task-stack'}[2],
         qr/task stack was not updated for this checkout \(\[CWF\] BROKEN TASK TREE\)/,
         'the post-checkout part names the cause');
};

sub deny_reason {
    my ($out) = @_;
    my $d = eval { JSON::PP->new->decode($out) } or return undef;
    return $d->{hookSpecificOutput}{permissionDecisionReason};
}

subtest 'TC-5.6: the write guard denies a broken tree with its own token' => sub {
    my $guard = 'pretooluse-planning-write-guard';
    like(deny_reason($valid->{$guard}[1]) // '', qr/\Acrown-jewel:/,
         'on a valid tree the payload is denied (no exec phase)');
    is(deny_reason($broken->{$guard}[1]), 'tree:broken', 'on a broken tree: deny, tree:broken');
    unlike($broken->{$guard}[1], qr/5\.1|feature-b|bugfix-a/, 'the reason names no entry');

    # observe: permitted, and the token logged.
    my $repo = fixture('dup-siblings');
    write_file("$repo/implementation-guide/cwf-project.json", JSON::PP->new->canonical->encode({
        'supported-task-types' => [qw(feature bugfix hotfix chore discovery)],
        sandbox => { enabled => JSON::PP::true, 'planning-write-guard' => 'observe' },
    }));
    local $ENV{PERL5LIB} = join ':', grep { defined && length } "$ROOT/.cwf/lib", $ENV{PERL5LIB};
    my ($rc, $out) = run_cmd({ chdir => $repo, stdin => payload($guard, $repo) },
                             "$repo/.cwf/scripts/hooks/$guard");
    is($rc, 0, 'observe: exit 0');
    is($out, '', 'observe: permitted');
    like(read_file("$repo/.cwf/sandbox-violations.log") // '', qr/"reason":"tree:broken"/, 'observe: the token is logged');
};

done_testing();
