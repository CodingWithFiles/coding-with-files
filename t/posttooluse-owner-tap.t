#!/usr/bin/env perl
#
# posttooluse-owner-tap.t - a Yes runs the command the question showed, once, and
# nothing else runs anything (Task 339). The hook and cwf-seal run as copies in a
# scratch repository with a range to waive, so HEAD moving shows that one ran.
#
use strict;
use warnings;
use utf8;
use Test::More;
use Cwd ();
use File::Temp qw(tempdir);
use FindBin;
use JSON::PP ();
use Time::HiRes qw(time);
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use CWFTest::Fixtures qw(run_cmd write_file read_file isolate_git tap_utf8 create_git_repo
                         commit_all baseline_line);
use CWF::Seal ();
tap_utf8();

my $REPO = Cwd::abs_path("$FindBin::Bin/..");
my $home = tempdir(CLEANUP => 1);
local %ENV = %ENV;
isolate_git($home);
$CWF::Seal::HOME = $home;

my $repo = Cwd::abs_path(create_git_repo(tempdir(CLEANUP => 1)) // die 'git init failed');
my $else = tempdir(CLEANUP => 1);
my $orig = Cwd::getcwd();
chdir $repo or die;
sub git { my ($rc, $out) = run_cmd({}, 'git', @_); die "git @_: $rc" if $rc; chomp $out; return $out }
my $baseline = baseline_line($repo);
my $tdir = "$repo/implementation-guide/7-feature-x";
write_file("$tdir/a-task-plan.md", "# P\n\n## Task Reference\n- **Template Version**: 2.2\n"
                                 . "$baseline\n\n## Status\n**Status**: Finished\n");
write_file("$tdir/f-implementation-exec.md", "# F\n\n## Status\n**Status**: In Progress\n");
commit_all($repo, 'task');
write_file("$repo/.git/info/exclude", "/.cwf/\n");

my $HOOK = "$repo/.cwf/scripts/hooks/posttooluse-owner-tap";
my $SEAL = "$repo/.cwf/scripts/command-helpers/cwf-seal";
write_file($HOOK, read_file("$REPO/.cwf/scripts/hooks/posttooluse-owner-tap"), 0700);
write_file($SEAL, read_file("$REPO/.cwf/scripts/command-helpers/cwf-seal"), 0700);
symlink "$REPO/.cwf/lib", "$repo/.cwf/lib" or die "symlink: $!";
my $task = { full_path => $tdir, num => '7' };

sub question {
    my ($end) = @_;
    my $line = CWF::Seal::waive_line('7', 'f', $end // git('rev-parse', 'HEAD')) =~ s/\A! //r;
    return { question => "Why: a test.\n\nCommand: $line", header => 'Waiver', multiSelect => JSON::PP::false,
             options => [{ label => 'Yes' }, { label => 'No' }] };
}

# Runs the hook on $q answered $answer (a string, or the whole answers hash), with
# %with over tool_response. Returns the text for the agent, or '' for silence.
sub tap {
    my ($q, $answer, %with) = @_;
    my $tool = delete $with{tool} // 'AskUserQuestion';
    my $env  = delete $with{env};
    my $resp = { questions => [$q], annotations => {},
                 answers => ref $answer ? $answer : { $q->{question} => $answer }, %with };
    return raw(JSON::PP->new->ascii->encode({ hook_event_name => 'PostToolUse', tool_name => $tool,
        tool_input => { questions => [$q], answers => $resp->{answers} }, tool_response => $resp }), $env);
}
sub raw {
    my ($payload, $lib) = @_;
    local $ENV{PERL5LIB} = $lib if defined $lib;
    my ($rc, $out, $err) = run_cmd({ chdir => $else, stdin => $payload }, $HOOK);
    is($rc, 0, 'exit 0') or diag $err;
    return '' unless length($out // '');
    return JSON::PP->new->decode($out)->{hookSpecificOutput}{additionalContext};
}
sub runs_nothing {
    my ($want, $name, @args) = @_;
    my $head = git('rev-parse', 'HEAD');
    my $said = tap(@args);
    ref $want ? like($said, $want, "$name: says why") : is($said, $want, "$name: says nothing");
    is(git('rev-parse', 'HEAD'), $head, "$name: no waiver");
    return $said;
}

subtest 'TC-8: answers that run nothing, in silence' => sub {
    my $q = question();
    runs_nothing('', "'$_'", $q, $_) for 'No', 'yes', ' Yes', 'Yes, but split it first', 'why?';
    runs_nothing('', 'no answers', $q, {});
    runs_nothing('', 'a timeout with a choice made', $q, 'Yes', afkTimeoutMs => 60000);
    runs_nothing('', 'another tool', $q, 'Yes', tool => 'Bash');
    runs_nothing('', 'an ordinary question',
                 { question => 'Go on?', options => [{ label => 'Yes' }, { label => 'No' }] }, 'Yes');
};

subtest 'TC-9: a Yes that runs nothing says so' => sub {
    my $q = question();
    my $t = $q->{question};
    my $no = qr/answered Yes, but nothing ran/;
    runs_nothing(qr/$no.*added a note/, 'a note', $q, 'Yes', annotations => { $t => { notes => 'only f' } });
    runs_nothing(qr/$no.*note/, 'annotations of another shape', $q, 'Yes', annotations => ['x']);
    runs_nothing(qr/$no.*not recognise/, 'an unknown field', $q, 'Yes', followUp => 1);
    runs_nothing(qr/$no.*one answer/, 'a second answer', $q, { $t => 'Yes', Other => 'No' });
    runs_nothing(qr/$no.*one answer/, 'an answer to something else', $q, { Other => 'Yes' });
    runs_nothing(qr/$no.*may hold only/, 'a question the check refuses', { %$q, note => 'x' }, 'Yes');
};

subtest 'TC-7: a Yes runs the command shown' => sub {
    my $end = git('rev-parse', 'HEAD');
    my $q   = question($end);
    my $said = tap($q, 'Yes');
    like($said, qr/\AThe owner answered Yes, and CwF ran: \S+cwf-seal waive 7 f --end=$end\nExit code 0/, 'the agent is told');
    like($said, qr/^commits \d+\nchanged paths:\n/m, 'with the range, one line each');
    my $new = git('rev-parse', 'HEAD');
    is(git('rev-parse', 'HEAD^'), $end, 'one commit was written, on the end shown');
    like($said, qr/waiver seal $new/, 'and it is named');
    like(git('log', '-1', '--format=%B'), qr/^Given by the owner's tap on a question\.$/m, 'it says it was a tap');
    is_deeply([CWF::Seal::closure($task, 'f')], [], 'the phase closes on it');

    $said = tap($q, 'Yes');
    is(git('rev-parse', 'HEAD'), $new, 'the same answer again writes nothing');
    like($said, qr/It failed, with exit code 1\./, 'and reports the refusal');
    like($said, qr/workflow-manager control.*\n! \.cwf\/scripts\/command-helpers\/cwf-seal waive 7 f --end=$end\z/s,
         'with the typed line as the fallback');
    is(tap($q, 'Yes', annotations => undef) =~ /It failed/ ? 1 : 0, 1, 'absent notes are not a note');
};

subtest 'TC-10: a signer that never returns' => sub {
    write_file("$home/sign", "#!/bin/sh\nsleep 30\n", 0700);
    git('config', '--global', $_->[0], $_->[1])
        for ['cwf.reviewSigning', 'required'], ['user.signingKey', 'k'], ['gpg.program', "$home/sign"];
    # The start of an unsigned chain cannot be derived at this level, so the stub
    # goes straight to the signed commit the waiver would make.
    write_file($SEAL, "#!/bin/sh\necho signing\nexec git commit-tree -S -m x -p HEAD 'HEAD^{tree}'\n", 0700);
    my $head = git('rev-parse', 'HEAD');
    my $t0   = time;
    my $said = tap(question(), 'Yes');
    cmp_ok(time - $t0, '<', 5, 'returns inside the hook limit');
    like($said, qr/stopped after 4 seconds\. Its output:\nsigning\n.*\n! /s, 'says so, with the typed line');
    is(git('rev-parse', 'HEAD'), $head, 'no waiver');
    git('config', '--global', '--unset', $_) for qw(cwf.reviewSigning user.signingKey gpg.program);
};

subtest 'TC-10: output' => sub {
    write_file($SEAL, "#!/usr/bin/env perl\nprint qq(line\$_\\n) for 1 .. 2000; print STDERR qq(the end\\n);\n", 0700);
    my $said = tap(question(), 'Yes');
    like($said, qr/\[cut: only the end is shown\]\n/, 'long output is cut, and says so');
    like($said, qr/the end\n/, 'the end is kept, errors included');
    cmp_ok(length $said, '<', 4300, 'and bounded');
    write_file($SEAL, "#!/usr/bin/env perl\nbinmode STDOUT; print qq(a\\xFFb\\e[31mc\\n);\n", 0700);
    $said = tap(question(), 'Yes');
    like($said, qr/a\x{FFFD}b\\x\{1b\}\[31mc\n/, 'bad bytes and escapes are shown, not passed on');
};

subtest 'TC-10: the hook itself failing claims nothing' => sub {
    my $claims = qr/may or may not have run: claim neither.*workflow-manager control/;
    my $broken = tempdir(CLEANUP => 1);
    write_file("$broken/JSON/PP.pm", "package JSON::PP; die qq(fixture\\n);\n1;\n");
    like(tap(question(), 'Yes', env => $broken), $claims, 'a module that does not load');
    like(raw('not json'), $claims, 'a payload that is not JSON');

    # The command runs, then the report cannot be encoded.
    my $late = tempdir(CLEANUP => 1);
    write_file("$late/JSON/PP.pm", "package JSON::PP; \@INC = grep { \$_ ne '$late' } \@INC;\n"
        . "delete \$INC{'JSON/PP.pm'}; require JSON::PP; no warnings 'redefine';\n"
        . "*JSON::PP::encode = sub { die qq(fixture\\n) };\n1;\n");
    write_file($SEAL, "#!/bin/sh\ntouch '$home/ran'\n", 0700);
    like(tap(question(), 'Yes', env => $late), $claims, 'a failure after the run');
    ok(-e "$home/ran", '...and the command had run');
};

subtest 'under 100 ms for an ordinary question' => sub {
    my $best;
    for (1 .. 5) {
        my $t0 = time;
        tap({ question => 'Go on?', options => [{ label => 'Yes' }, { label => 'No' }] }, 'Yes');
        my $ms = (time - $t0) * 1000;
        $best = $ms if !defined $best || $ms < $best;
    }
    cmp_ok($best, '<', 100, sprintf('fastest of 5: %.1f ms', $best));
};

chdir $orig;
done_testing();
