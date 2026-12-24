package CWF::ToolCheck::Plugin::OwnerTap;
#
# CWF::ToolCheck::Plugin::OwnerTap - checks a question that asks the owner to
# approve a command by answering Yes (Task 339). As a plugin it refuses a bad
# question before the owner sees it. posttooluse-owner-tap calls check() again on
# the answered question, and runs the command check() returns.
#
# Only here can an answer the agent filled in be told from the owner's: after the
# answer, the harness reports both alike. So a filled-in answer is refused on
# every question.
#
# ALWAYS_ON and no repeat bypass, as TrustFiles, and with the same limit: a hook
# that is killed or not registered lets the call through.
#
# The form is described for agents in .cwf/docs/skills/security-review.md,
# "Putting an owner choice".
#
use strict;
use warnings;
use utf8;
use CWF::Common qw($LINE_BREAKING $INVISIBLE_OR_UNASSIGNED);
use CWF::ToolCheck qw(verdict_abstain verdict_deny);

use constant PLUGIN_ID            => 'owner-tap';
use constant MATCH_DISPOSITION    => 'deny-on-match';
use constant FAILURE_DISPOSITION  => 'closed';
use constant ALLOWS_REPEAT_BYPASS => 0;
use constant ALWAYS_ON            => 1;
use constant SCOPE                => ['AskUserQuestion'];

use constant MAX_CHARS => 700;

# Every command a tap may run, each matched whole. The words hold no spaces, so
# splitting on them gives the argument list. Add only a command of that kind, and
# deny the agent its direct form in TrustFiles (t/owner-tap.t checks both). The task
# number is $CWF::TaskPath::TASK_NUM_RE, copied to keep that module off every Bash call.
our @RUNS = (
    qr{\A\.cwf/scripts/command-helpers/cwf-seal waive [1-9][0-9]*(?:\.[1-9][0-9]*)* [a-j] --end=[0-9a-f]{40}\z},
);

my $WAIVE = qr{cwf-seal\s+waive};
my $FORM  = ' The form is in .cwf/docs/skills/security-review.md, "Putting an owner choice".';

# Fixed texts: none quotes the question.
my %WHY = (
    alone      => 'A question that shows a command must be the only question in the call.',
    fields     => 'A question that shows a command may hold only its text, header, multiSelect, and '
                . 'the label and description of each choice, all plain text.',
    several    => 'A question that shows a command must allow one answer only (multiSelect false).',
    choices    => 'A question that shows a command must have exactly the choices Yes and No, in that order.',
    characters => 'A question that shows a command may hold no control, invisible or unassigned '
                . 'characters, other than an ordinary line break.',
    length     => 'A question that shows a command may hold at most ' . MAX_CHARS . ' characters in all, '
                . 'its header and choices included.',
    last       => 'A question that shows a command, or names the waiver command, must end with one line '
                . '"Command: <the command>", and have no other such line.',
    twice      => 'The waiver command may appear only in the "Command: " line at the end.',
    command    => 'The command is not one a Yes can run: only the waiver of a range, exactly as the '
                . 'refusal prints it after "! ".',
);

# Every string in a decoded JSON value, hash keys excepted.
sub _strings {
    my ($v) = @_;
    return map { _strings($_) } @$v       if ref $v eq 'ARRAY';
    return map { _strings($_) } values %$v if ref $v eq 'HASH';
    return defined $v && !ref $v ? ($v) : ();
}

sub _only {
    my ($h, @known) = @_;
    my %known = map { $_ => 1 } @known;
    return ref $h eq 'HASH' && !grep { !$known{$_} } keys %$h;
}

# check(\@questions) - undef for an ordinary question; { argv => [...] } for one
# that asks for a command a Yes may run; { why => $text } for one that breaks a rule.
sub check {
    my ($qs) = @_;
    return undef unless grep { /^Command:/m || $_ =~ $WAIVE } _strings($qs);
    my $bad = sub { return { why => $WHY{ $_[0] } . $FORM } };

    return $bad->('alone') unless ref $qs eq 'ARRAY' && @$qs == 1;
    my $q = $qs->[0];
    return $bad->('fields') unless _only($q, qw(question header multiSelect options))
                                && ref $q->{options} eq 'ARRAY'
                                && !grep { !_only($_, qw(label description)) } @{ $q->{options} };
    return $bad->('several') if $q->{multiSelect};
    my @options = @{ $q->{options} };
    my @text    = ($q->{question}, $q->{header} // '',
                   map { ($_->{label}, $_->{description} // '') } @options);
    return $bad->('fields') if grep { !defined || ref } @text;
    return $bad->('choices') unless join("\0", map { $_->{label} } @options) eq "Yes\0No";

    return $bad->('characters')
        if grep { /(?!\n)$LINE_BREAKING/ || $_ =~ $INVISIBLE_OR_UNASSIGNED } @text;
    return $bad->('length') if length(join '', @text) > MAX_CHARS;

    my $lines = 0;
    for my $t (@text) { $lines++ while $t =~ /^Command:/mg }
    my ($rest, $cmd) = $q->{question} =~ /\A(.*?)^Command: ([^\n]*)\z/ms;
    return $bad->('last') unless defined $cmd && $lines == 1;
    return $bad->('twice') if grep { $_ =~ $WAIVE } $rest, @text[1 .. $#text];
    return $bad->('command') unless grep { $cmd =~ $_ } @RUNS;
    return { argv => [split / /, $cmd] };
}

use constant ANSWERED =>
    'This question arrived with an answer already filled in. Only the owner answers a question: '
  . 'ask it again without `answers`.';

sub load { return ({ inert => 0 }, undef) }

sub verdict {
    my ($state, $payload) = @_;
    my $ti = ref $payload eq 'HASH' ? $payload->{tool_input} : undef;
    return verdict_abstain(PLUGIN_ID) unless ref $ti eq 'HASH';
    my $answers = $ti->{answers};
    return verdict_deny(PLUGIN_ID, ANSWERED, 'plugin')
        if defined $answers && !(ref $answers eq 'HASH' && !%$answers);
    my $r = check($ti->{questions});
    return verdict_deny(PLUGIN_ID, $r->{why}, 'plugin') if $r && $r->{why};
    return verdict_abstain(PLUGIN_ID);
}

1;
