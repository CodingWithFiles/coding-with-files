package CWF::ToolCheck::Plugin::OwnerTap;
#
# CWF::ToolCheck::Plugin::OwnerTap - checks a question that asks the owner to
# approve a command by answering Yes (Task 339). As a plugin it refuses a bad
# question before the owner sees it. posttooluse-owner-tap calls check() again on
# the answered question, and runs the command check() returns. A second kind asks
# about privacy findings (Task 347): the part of it that says what is accepted
# must be CwF's own words for a finding in the last ask's note.
#
# Only here can an answer the agent filled in be told from the owner's: after the
# answer, the harness reports both alike. So a filled-in answer is refused on
# every question.
#
# ALWAYS_ON and no repeat bypass, as TrustFiles, and with the same limit: a hook
# that is killed or not registered lets the call through.
#
# The forms are described for agents in .cwf/docs/skills/security-review.md,
# "Putting an owner choice" and "Putting a privacy finding to the owner".
#
use strict;
use warnings;
use utf8;
use FindBin;
use CWF::Common qw($LINE_BREAKING $INVISIBLE_OR_UNASSIGNED record_free_text_ok);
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

# A question is about a privacy finding if it holds this, or has one of these
# choices. The choices are CWF::Privacy's, copied to keep that module off every
# question (t/owner-tap.t checks them).
my $FINDING = qr{Privacy finding [0-9a-f]{16}(?![0-9A-Za-z])};
our @ACCEPTING = ('Always fine', 'Just this once');
use constant MAX_FINDINGS => 4;

my $P_FORM = ' The form is in .cwf/docs/skills/security-review.md, "Putting a privacy finding to the owner". '
           . 'Without a question tool, the owner runs .cwf/scripts/command-helpers/cwf-privacy-accept in their '
           . 'own terminal.';
my %P_WHY = (
    alone      => 'A call that asks about a privacy finding may hold only such questions, one for each finding, '
                . 'at most ' . MAX_FINDINGS . ', and no command.',
    fields     => 'A question about a privacy finding may hold only its text, header, multiSelect, and the '
                . 'label and description of each choice, all plain text.',
    several    => 'A question about a privacy finding must allow one answer only (multiSelect false).',
    header     => 'The header of a question about a privacy finding must be Privacy.',
    characters => 'A question about a privacy finding may hold no control, invisible or unassigned '
                . 'characters, other than an ordinary line break.',
    order      => 'A question about a privacy finding is your explanation, then one line "Reason: <why it is '
                . 'fine, as it will be recorded>", then the text that the stopped step printed for that '
                . 'finding, from "Privacy finding" to the end, and holds neither of those words elsewhere.',
    length     => 'What you write in a question about a privacy finding may hold at most ' . MAX_CHARS
                . ' characters.',
    reason     => "The reason may hold at most $CWF::Common::MASKED_FREE_TEXT_MAX bytes, and no ``` or <!--.",
    twice      => 'Each privacy finding may be asked about once in a call.',
    words      => 'The part of the question from "Privacy finding" on is not what CwF printed for that finding '
                . 'in the last ask. Copy it whole; if another step has asked since, run the stopped step again. '
                . 'If that was in a linked work tree, the owner answers in their terminal.',
    clear      => 'That finding is private, so it is to be fixed, not put to the owner.',
    choices    => 'The choices must be exactly "Always fine", "Just this once" and "No", in that order, without '
                . 'the second where the text says it is not offered. A description is empty or the words that '
                . 'follow the choice in the text, starting with a capital.',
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

# Whether $q holds its text, header, multiSelect and choices alone.
sub _plain {
    my ($q) = @_;
    return _only($q, qw(question header multiSelect options)) && ref $q->{options} eq 'ARRAY'
        && !grep { !_only($_, qw(label description)) } @{ $q->{options} };
}

sub _hidden { return scalar grep { /(?!\n)$LINE_BREAKING/ || $_ =~ $INVISIBLE_OR_UNASSIGNED } @_ }

# check() for questions about privacy findings: { findings => [{ question, id,
# reason, fixed }, ...] }, with a why and no findings when a rule is broken.
sub _check_findings {
    my ($qs, $root) = @_;
    my $bad = sub { return { findings => [], why => ($P_WHY{ $_[0] } // $_[0]) . $P_FORM } };
    return $bad->('alone') unless ref $qs eq 'ARRAY' && @$qs && @$qs <= MAX_FINDINGS
                               && !grep { /^Command:/m || $_ =~ $WAIVE } _strings($qs);
    require CWF::Privacy;
    my ($noted, $why) = CWF::Privacy::read_note($root);
    return $bad->(ucfirst "$why. If that step ran in a linked work tree, the owner answers in their terminal.")
        unless $noted;
    my %noted = map { $_->{id} => $_ } @$noted;
    my (@found, %seen);
    for my $q (@$qs) {
        return $bad->('alone') unless grep { $_ =~ $FINDING || is_accepting($_) } _strings($q);
        return $bad->('fields') unless _plain($q);
        my @options = @{ $q->{options} };
        my ($text, $header) = ($q->{question}, $q->{header} // '');
        return $bad->('fields') if grep { !defined || ref }
                                   $text, $header, map { ($_->{label}, $_->{description} // '') } @options;
        return $bad->('several')    if $q->{multiSelect};
        return $bad->('header')     if $header ne 'Privacy';
        return $bad->('characters') if _hidden($text, map { ($_->{label}, $_->{description} // '') } @options);
        my ($mine, $reason, $fixed, $id) =
            $text =~ /\A((?:.*\n)?Reason: ([^\n]*)\n)(Privacy finding ([0-9a-f]{16}): .*)\z/s;
        my $marks = () = $text =~ /^(?:Reason:|Privacy finding)|$FINDING/mg;
        return $bad->('order')   unless defined $id && $marks == 2 && $reason =~ /\S/;
        return $bad->('length')  if length $mine > MAX_CHARS;
        return $bad->('reason')  unless record_free_text_ok($reason);
        return $bad->('twice')   if $seen{$id}++;
        my $w = $noted{$id} && CWF::Privacy::note_wording($noted{$id});
        return $bad->('words')   unless $w && $fixed eq $w->{fixed};
        return $bad->('clear')   if $noted{$id}{kind} eq 'clear';
        my @want = @{ $w->{choices} };
        return $bad->('choices') if @options != @want || grep {
            my $d = $options[$_]{description} // '';
            $options[$_]{label} ne $want[$_][0] || $d ne '' && $d ne $want[$_][1];
        } 0 .. $#want;
        push @found, { question => $text, id => $id, reason => $reason, fixed => $fixed };
    }
    return { findings => \@found };
}

sub is_accepting { my ($s) = @_; return scalar grep { $s eq $_ } @ACCEPTING }

# check(\@questions, $root) - undef for an ordinary question; { argv => [...] } for
# one that asks for a command a Yes may run; { findings => [...] } for questions
# about privacy findings noted in the work tree at $root; { why => $text } for one
# that breaks a rule.
sub check {
    my ($qs, $root) = @_;
    return _check_findings($qs, $root) if grep { $_ =~ $FINDING || is_accepting($_) } _strings($qs);
    return undef unless grep { /^Command:/m || $_ =~ $WAIVE } _strings($qs);
    my $bad = sub { return { why => $WHY{ $_[0] } . $FORM } };

    return $bad->('alone') unless ref $qs eq 'ARRAY' && @$qs == 1;
    my $q = $qs->[0];
    return $bad->('fields') unless _plain($q);
    return $bad->('several') if $q->{multiSelect};
    my @options = @{ $q->{options} };
    my @text    = ($q->{question}, $q->{header} // '',
                   map { ($_->{label}, $_->{description} // '') } @options);
    return $bad->('fields') if grep { !defined || ref } @text;
    return $bad->('choices') unless join("\0", map { $_->{label} } @options) eq "Yes\0No";

    return $bad->('characters') if _hidden(@text);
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

sub load { return { inert => 0 } }

sub verdict {
    my ($state, $payload) = @_;
    my $ti = ref $payload eq 'HASH' ? $payload->{tool_input} : undef;
    return verdict_abstain(PLUGIN_ID) unless ref $ti eq 'HASH';
    my $answers = $ti->{answers};
    return verdict_deny(PLUGIN_ID, ANSWERED, 'plugin')
        if defined $answers && !(ref $answers eq 'HASH' && !%$answers);
    # The hook's own work tree, which is where posttooluse-owner-tap runs the command.
    my $r = check($ti->{questions}, "$FindBin::Bin/../../..");
    return verdict_deny(PLUGIN_ID, $r->{why}, 'plugin') if $r && $r->{why};
    return verdict_abstain(PLUGIN_ID);
}

1;
