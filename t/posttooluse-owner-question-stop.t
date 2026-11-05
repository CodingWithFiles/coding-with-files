#!/usr/bin/env perl
#
# posttooluse-owner-question-stop.t — the hook stops the session on any question
# result that is not an owner's answer, and only then (Task 303.2, FR5).
#
# The timeout payload's shape is the one Claude Code 2.1.302 sent in the FR5 probe:
# `afkTimeoutMs` plus an empty `answers`, in both tool_input and tool_response.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Spec;
use FindBin;
use JSON::PP;
use Time::HiRes qw(time);
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(run_cmd write_file tap_utf8);
tap_utf8();

my $HOOK = File::Spec->rel2abs("$FindBin::Bin/../.cwf/scripts/hooks/posttooluse-owner-question-stop");

sub run_hook {
    my ($stdin, $perl5lib) = @_;
    local $ENV{PERL5LIB} = $perl5lib if defined $perl5lib;
    return run_cmd({ stdin => $stdin }, $HOOK);
}

sub payload {
    my (%resp) = @_;
    my $q = { questions => [{ question => 'Q?', header => 'Q', multiSelect => JSON::PP::false,
                              options => [{ label => 'Yes' }, { label => 'No' }] }],
              annotations => {}, %resp };
    return JSON::PP->new->canonical->encode({
        hook_event_name => 'PostToolUse', tool_name => 'AskUserQuestion',
        tool_input => $q, tool_response => $q, tool_use_id => 'toolu_x', duration_ms => 0,
    });
}

# Asserts a stop with the reason that names $cause; returns nothing.
sub is_stop {
    my ($out, $cause, $name) = @_;
    my $j = eval { JSON::PP->new->decode($out // '') };
    ok(ref $j eq 'HASH' && JSON::PP::is_bool($j->{continue}) && !$j->{continue}
       && ($j->{stopReason} // '') =~ $cause, $name)
        or diag("stdout: " . ($out // '<undef>'));
}

subtest 'an answered question passes' => sub {
    my ($rc, $out, $err) = run_hook(payload(answers => { 'Q?' => 'Yes' }));
    is($rc, 0, 'exit 0');
    is($out, '', 'prints nothing');
    is($err, '', 'no stderr');
};

subtest 'a free-text (Other) answer passes' => sub {
    my ($rc, $out) = run_hook(payload(answers => { 'Q?' => 'ok, it never timed out' }));
    is($rc, 0, 'exit 0');
    is($out, '', 'prints nothing');
};

subtest 'a timed-out question stops' => sub {
    my ($rc, $out) = run_hook(payload(answers => {}, afkTimeoutMs => 60000));
    is($rc, 0, 'exit 0');
    is_stop($out, qr/not answered/, 'stops, naming the missing answer');
};

subtest 'afkTimeoutMs stops even with answers selected so far' => sub {
    my ($rc, $out) = run_hook(payload(answers => { 'Q?' => 'Yes' }, afkTimeoutMs => 60000));
    is_stop($out, qr/not answered/, 'a partial selection is not the owner submitting it');
};

subtest 'empty answers with no timeout field stop' => sub {
    my ($rc, $out) = run_hook(payload(answers => {}));
    is_stop($out, qr/not answered/, 'stops');
};

subtest 'an unrecognised payload stops, by its own reason' => sub {
    for my $case (['not json at all', 'garbage'],
                  ['', 'empty stdin'],
                  ['[]', 'a JSON array'],
                  [JSON::PP->new->encode({ tool_name => 'AskUserQuestion' }), 'no tool_response'],
                  [JSON::PP->new->encode({ tool_name => 'AskUserQuestion',
                                           tool_response => { answers => [] } }), 'answers not an object']) {
        my ($stdin, $name) = @$case;
        my ($rc, $out) = run_hook($stdin);
        is($rc, 0, "$name: exit 0");
        is_stop($out, qr/could not read/, "$name: stops as unrecognised");
    }
};

subtest 'another tool passes (a registration that lost its matcher)' => sub {
    my ($rc, $out) = run_hook(JSON::PP->new->encode({ tool_name => 'Bash', tool_response => {} }));
    is($rc, 0, 'exit 0');
    is($out, '', 'prints nothing');
};

subtest 'the hook failing stops the session' => sub {
    my $lib = tempdir(CLEANUP => 1);
    make_path("$lib/JSON");
    write_file("$lib/JSON/PP.pm", "package JSON::PP; die qq(fixture: unloadable\\n);\n1;\n");
    my ($rc, $out) = run_hook(payload(answers => { 'Q?' => 'Yes' }), $lib);
    is($rc, 0, 'exit 0');
    is_stop($out, qr/check failed/, 'an unloadable JSON::PP stops, by its own reason');
};

# The fastest of several runs, so one slow scheduling slice under a parallel
# prove cannot fail the suite; the hook's own cost is what NFR1 bounds.
subtest 'runs in under 100 ms (b- NFR1)' => sub {
    my $best;
    for (1 .. 5) {
        my $t0 = time;
        run_hook(payload(answers => {}, afkTimeoutMs => 60000));
        my $ms = (time - $t0) * 1000;
        $best = $ms if !defined $best || $ms < $best;
    }
    cmp_ok($best, '<', 100, sprintf('fastest of 5: %.1f ms', $best));
};

done_testing();
