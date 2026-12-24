#!/usr/bin/env perl
#
# owner-tap.t - the check on a question that asks the owner to approve a command
# (Task 339): each rule is broken alone, starting from a question that passes, and
# the refusal reaches the agent through the composed tool-check hook.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use JSON::PP ();
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use CWFTest::Fixtures qw(run_cmd write_file read_file create_git_repo isolate_git);
use CWF::Seal ();
use CWF::ToolCheck::Plugin::OwnerTap ();
use CWF::ToolCheck::Plugin::TrustFiles ();
CWFTest::Fixtures::tap_utf8();

my $P    = 'CWF::ToolCheck::Plugin::OwnerTap';
my $REPO = "$FindBin::Bin/..";
my $HOOK = "$REPO/.cwf/scripts/hooks/pretooluse-bash-tool-check";
my $SHA  = 'a1' x 20;
my $CMD  = ".cwf/scripts/command-helpers/cwf-seal waive 41.2 f --end=$SHA";
my $TEXT = "Why: the review limit is reached.\nCost: 40 lines go unreviewed.\n\nCommand: $CMD";

sub check { return CWF::ToolCheck::Plugin::OwnerTap::check(@_) }

# A good question, with the given fields replaced (undef removes one).
sub question {
    my (%with) = @_;
    my $q = { question => $TEXT, header => 'Waiver', multiSelect => JSON::PP::false,
              options => [{ label => 'Yes', description => 'Accept it' },
                          { label => 'No',  description => 'Review it' }], %with };
    delete $q->{$_} for grep { !defined $q->{$_} } keys %$q;
    return $q;
}
sub refused {
    my ($q, $why, $name) = @_;
    my $r = check(ref $q eq 'ARRAY' ? $q : [$q]);
    like(ref $r ? $r->{why} : undef, $why, "refused: $name");
}

subtest 'TC-1: a good question gives its command as a list' => sub {
    my $r = check([question()]);
    is_deeply($r, { argv => [split / /, $CMD] }, 'the words of the command');
    is_deeply(check([question(header => undef, multiSelect => undef)]), $r, 'header and multiSelect are optional');
    (my $line = CWF::Seal::waive_line('41.2', 'f', $SHA)) =~ s/\A! // or die 'waive_line has no "! "';
    is_deeply(check([question(question => "Why.\n\nCommand: $line")]), $r, 'the line a refusal prints');
    my ($example) = read_file("$REPO/.cwf/docs/skills/security-review.md") =~ /^```\n(Why:.*?)\n```$/ms;
    $example =~ s/<HEAD>/$SHA/;
    ok(check([question(question => $example)])->{argv}, 'the example agents are given');
};

subtest 'TC-2: an ordinary question is not checked' => sub {
    my $plain = question(question => 'Which one?', options => [{ label => 'A', preview => 'x' }, { label => 'B' }]);
    is(check([$plain]), undef, 'one question');
    is(check([$plain, $plain]), undef, 'two questions');
    is(check([{ %$plain, multiSelect => JSON::PP::true }]), undef, 'several answers');
    is(check([{ %$plain, question => 'x' x 2000 }]), undef, 'a long one');
    is(check([{ %$plain, question => 'Which Command: line, or cwf-seal work?' }]), undef, 'the words alone');
    is(check(undef), undef, 'no questions');
};

subtest 'TC-3: each rule of the form' => sub {
    my ($yes, $no) = @{ question()->{options} };
    refused([question(), question(question => 'And?')], qr/only question/, 'a second question');
    refused(question(multiSelect => JSON::PP::true), qr/one answer only/, 'several answers');
    refused(question(options => $_->[0]), qr/exactly the choices/, $_->[1])
        for [[$no, $yes], 'No first'], [[$yes, { label => 'Maybe' }], 'another choice'],
            [[$yes, $no, { label => 'Later' }], 'three choices'], [[{ label => 'yes' }, $no], 'lower case'],
            [[$yes], 'one choice'];
    refused(question(note => 'x'), qr/may hold only/, 'an unknown field on the question');
    refused(question(options => [{ %$yes, preview => 'x' }, $no]), qr/may hold only/, 'a preview');
    refused(question(header => ['x']), qr/may hold only/, 'a header that is a list');
    refused(question(options => 'Yes'), qr/may hold only/, 'choices that are a string');
    refused([$TEXT], qr/may hold only/, 'a question that is a string');
    refused(question(question => [$TEXT]), qr/may hold only/, 'a text that is a list');

    my $base = length join '', $TEXT, 'Waiver', 'Yes', 'Accept it', 'No', 'Review it';
    ok(check([question(question => 'x' x (700 - $base) . $TEXT)])->{argv}, '700 characters pass');
    refused(question(question => 'x' x (701 - $base) . $TEXT), qr/at most 700/, '701 characters');

    refused(question(question => "$TEXT\nThanks"), qr/must end with/, 'text after the command');
    refused(question(question => "$TEXT\n"), qr/must end with/, 'a line break after the command');
    refused(question(question => "Command: ls\n$TEXT"), qr/must end with/, 'two commands');
    refused(question(header => 'Command:'), qr/must end with/, 'a second command line in the header');
    refused(question(question => "Why.\n**Command:** $CMD"), qr/must end with/, 'a bold label');
    refused(question(question => "Run $CMD?"), qr/must end with/, 'no command line');
    refused(question(question => "Why.\nCommand:$CMD"), qr/must end with/, 'no space after the label');
    refused(question(question => "cwf-seal waive\n$TEXT"), qr/only in the/, 'the waiver named twice');
    refused(question(options => [{ %$yes, description => 'Runs cwf-seal waive' }, $no]), qr/only in the/,
            'the waiver named in a choice');
    refused(question(question => "cwf-seal\nwaive this?"), qr/must end with/, 'the words split by a line break');
};

subtest 'TC-4: hidden characters' => sub {
    my ($yes, $no) = @{ question()->{options} };
    for my $c ("\r", "\t", "\x{2028}", "\x{202E}", "\x{200B}", "\x{FEFF}") {
        my $n = sprintf 'U+%04X', ord $c;
        refused(question(question => "a${c}b\n$TEXT"), qr/no control, invisible/, "$n in the text");
        refused(question(options => [{ %$yes, description => "a${c}b" }, $no]), qr/no control, invisible/,
                "$n in a choice");
    }
    ok(check([question(question => "Café, £5 — née\n$TEXT")])->{argv}, 'accents, a pound sign and a dash pass');
};

subtest 'TC-5: a command that is not on the list' => sub {
    (my $start = CWF::Seal::waive_line('41', 'start', $SHA, $SHA)) =~ s/\A! //;
    my $h = '.cwf/scripts/command-helpers';
    for my $c ($start, "$CMD --start=$SHA", "$CMD ", "$CMD; ls", "$CMD && ls", "$CMD | sh", "$CMD \$(ls)",
               "$h/cwf-seal waive  41 f --end=$SHA", "$h/cwf-seal waive 41 f --end=" . substr($SHA, 1),
               "$h/cwf-seal waive 41 f --end=${SHA}a", "$h/cwf-seal waive 41 f --end=" . uc $SHA,
               "$h/cwf-seal waive 41 k --end=$SHA", "$h/cwf-seal waive \x{0664}1 f --end=$SHA",
               "$h/cwf-seal waive 007 f --end=$SHA", "$h/cwf-seal waive 5.0 f --end=$SHA",
               "/x/$CMD", "$h/cwf-seal work 41 f", "$h/task-workflow next-num", 'ls', '') {
        refused(question(question => "Why.\n\nCommand: $c"), qr/not one a Yes can run/, "'$c'");
    }
};

# A command a Yes can run is one the agent may not run itself. A new entry in the
# list needs a sample here.
subtest 'every command on the list is denied to the agent' => sub {
    my @samples = ($CMD);
    is(scalar @samples, scalar @CWF::ToolCheck::Plugin::OwnerTap::RUNS, 'one sample for each entry');
    for my $c (@samples) {
        ok(check([question(question => "Why.\n\nCommand: $c")])->{argv}, 'a Yes can run it');
        is(CWF::ToolCheck::Plugin::TrustFiles::verdict({}, { tool_input => { command => $c } })->{outcome},
           'deny', 'the agent cannot');
    }
};

# --- through the hook --------------------------------------------------------
isolate_git(tempdir(CLEANUP => 1));
my $TMP = create_git_repo(tempdir(CLEANUP => 1), unborn => 1) or die 'git init failed';
make_path("$TMP/home", "$TMP/state");

sub reason {
    my ($input, $lib) = @_;
    local $ENV{PERL5LIB} = join ':', grep { defined } $lib, "$REPO/.cwf/lib";
    local $ENV{HOME}     = "$TMP/home";
    local $ENV{TMPDIR}   = "$TMP/state";
    my $p = JSON::PP->new->ascii->encode({ hook_event_name => 'PreToolUse', tool_name => 'AskUserQuestion',
                                          session_id => 's1', tool_input => $input });
    my (undef, $out) = run_cmd({ chdir => $TMP, stdin => $p }, $HOOK);
    return '' unless length($out // '');
    my $d = JSON::PP->new->decode($out)->{hookSpecificOutput};
    return $d->{permissionDecision} eq 'deny' ? $d->{permissionDecisionReason} : 'not a deny';
}

subtest 'TC-6: the hook refuses a filled-in answer, and a bad question' => sub {
    my $plain = question(question => 'Which one?');
    for my $case ([$plain, 'an ordinary question'], [question(), 'a tap question']) {
        my ($q, $name) = @$case;
        is(reason({ questions => [$q] }), '', "$name: no answers field passes");
        is(reason({ questions => [$q], answers => {} }), '', "$name: empty answers pass");
        like(reason({ questions => [$q], answers => { $q->{question} => 'Yes' } }), qr/already filled in/,
             "$name: an answer is refused");
        like(reason({ questions => [$q], answers => ['Yes'] }), qr/already filled in/,
             "$name: a list of answers is refused");
    }
    my $long = { questions => [question(question => 'x' x 700 . $TEXT)] };
    like(reason($long), qr/at most 700/, 'a question over the length is refused, with the reason');
    like(reason($long), qr/at most 700/, 'and so is an immediate repeat');
    make_path("$TMP/.cwf/tool-check/owner-tap");
    write_file("$TMP/.cwf/tool-check/owner-tap/settings.local.json", '{"active":false,"activation":"off"}');
    like(reason($long), qr/at most 700/, 'no settings file switches it off');

};

subtest 'an error inside the check refuses' => sub {
    no warnings 'redefine';
    local *CWF::ToolCheck::Plugin::OwnerTap::check = sub { die "fixture\n" };
    ok(!eval { $P->can('verdict')->({}, { tool_input => { questions => [question()] } }); 1 },
       'verdict does not hide it');
    is($P->FAILURE_DISPOSITION, 'closed', 'and the hook turns a plugin that dies into a deny');
};

is($P->ALLOWS_REPEAT_BYPASS, 0, 'no repeat bypass');
ok($P->ALWAYS_ON, 'always on');

done_testing();
