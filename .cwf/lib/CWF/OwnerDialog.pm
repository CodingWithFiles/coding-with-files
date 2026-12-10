package CWF::OwnerDialog;
#
# CWF::OwnerDialog - an owner's review decision, asked as a question and verified
# from the session transcript (Task 319, c- D3 and D4).
#
# question() renders the AskUserQuestion input for one decision; verify() finds
# the owner's answer to exactly that question on the session's active chain.
# The label the owner tapped is the route, so neither the model nor this module
# chooses it.
#
# FAIL-CLOSED. The transcript format is the harness's and undocumented, so every
# field this module relies on is checked on every record it uses, and anything
# it cannot prove refuses with a kind. Nothing read from the transcript is ever
# returned or printed: a refusal carries a fixed kind and, at most, the name of
# the field that moved.
#
# The rules are stated once, in Task 319's c-design-plan.md (D4); the step
# numbers below cite them.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use Cwd ();
use JSON::PP ();
use CWF::Common ();
use CWF::IO qw(each_line is_str is_answered decode_text);
use CWF::ReportPreserve ();

our @EXPORT_OK = qw(question decision_key verify route_of %REFUSAL);

my $HEADER = 'Owner choice';

# The fixed options of each decision kind: label => [route, description].
my %OPTIONS = (
    round => [
        ['Waive round', 'waive',
         'Accept this review round as reviewed; the next review starts after it.'],
        ['Re-review', 're-review',
         'Let one more review round open on this phase.'],
    ],
    window => [
        ['Waive', 'waive',
         'Accept the over-cap changeset unreviewed; the next review starts after its end.'],
        ['Defer', 'defer',
         'Record that the code review is deferred; the bar stays until it is reviewed.'],
    ],
);

# One line per refusal kind, for the recorder's stderr: what went wrong and the
# repair. Exit 6 is `no-question`; every other kind is exit 5.
our %REFUSAL = (
    'home-unset'        => 'HOME is not set, so the transcript cannot be located safely',
    'home-mismatch'     => 'HOME is not your home directory from the password database',
    'config-dir'        => 'CLAUDE_CONFIG_DIR names a directory other than ~/.claude',
    'session-unset'     => 'CLAUDE_CODE_SESSION_ID is not set: run this from a Claude Code session',
    'session-malformed' => 'CLAUDE_CODE_SESSION_ID is not a session id',
    'not-found'         => 'no transcript for this session under ~/.claude/projects',
    'ambiguous'         => 'more than one transcript for this session under ~/.claude/projects',
    'symlink'           => 'a symlink on the way to the transcript (~/.claude, projects, or the project directory)',
    'not-regular'       => 'the transcript is not a regular file',
    'not-owned'         => 'the transcript is not owned by you',
    'unreadable'        => 'the transcript could not be read',
    'unrecognised'      => 'an unexpected record follows this call in the transcript: run --dialog as a lone call',
    'not-adjacent'      => 'another tool call came between the owner\'s answer and this --dialog call',
    'shape'             => 'a transcript field CwF relies on is missing or of another type; the harness format may have changed',
    'no-question'       => 'no question for this decision on the session\'s active chain',
    'not-answered'      => 'the question was not answered with one of its options (free text, a timeout or a decline)',
);

# question(\%d) -> the AskUserQuestion input (a hash) for one decision.
#   kind    'round' or 'window'
#   task    the task directory's name; file the phase file's basename
#   round   the run key (kind round)
#   window  the window record, matching $WINDOW_PREFIX_RE, and end the end
#           commit from the artefact's `# window-record` (kind window)
#   reason  the reason the record will carry, when given
# The whole window is in the text, so an answer binds its size and both ends: a
# window that has grown since the owner answered is a different question.
sub question {
    my ($d) = @_;
    my $what;
    if ($d->{kind} eq 'round') {
        $what = "review round $d->{round}";
    }
    else {
        my $w = _window($d);
        $what = sprintf('the over-cap changeset window from %s to %s (%d production lines,'
                      . ' cap %d, %d files)', decision_key($d), substr($d->{end}, 0, 12),
                        @$w{qw(production cap files)});
    }
    my $text = "Task $d->{task}, $d->{file}: what do you choose for $what?";
    $text .= ' It also covers the rounds with no record: ' . join(', ', @{ $d->{covered} }) . '.'
        if $d->{covered} && @{ $d->{covered} };
    $text .= " Reason: \"$d->{reason}\"" if defined $d->{reason};
    return {
        questions => [{
            question    => $text,
            header      => $HEADER,
            multiSelect => JSON::PP::false,
            options     => [map { { label => $_->[0], description => $_->[2] } }
                            @{ $OPTIONS{ $d->{kind} } }],
        }],
    };
}

# decision_key(\%d) -> a short name for one decision: the run key, or the
# window's first 12 hex characters.
sub decision_key {
    my ($d) = @_;
    return $d->{round} if $d->{kind} eq 'round';
    return substr(_window($d)->{window}, 0, 12);
}

# The fields of a window record that is exactly the producer's grammar, or die.
sub _window {
    my ($d) = @_;
    $d->{window} =~ /\A$CWF::Common::WINDOW_PREFIX_RE\z/ or die "window record malformed\n";
    return { %+ };
}

# route_of($kind, $label) -> the route an option's label names, or undef.
sub route_of {
    my ($kind, $label) = @_;
    my ($o) = grep { $_->[0] eq $label } @{ $OPTIONS{$kind} || [] };
    return $o ? $o->[1] : undef;
}

my $JSON = JSON::PP->new->canonical;

# The transcript decoder: an XS module when one is installed, else core
# JSON::PP (pure Perl, about 0.5 ms per 2 KB record). Both yield booleans JSON::PP::is_bool
# accepts, which _summary relies on.
our $DECODER = (eval { require Cpanel::JSON::XS; Cpanel::JSON::XS->new }
             || eval { require JSON::XS; JSON::XS->new }
             || JSON::PP->new);

# The most records carrying a uuid that may follow the latest bound ask; one
# more and the run is not adjacent (see verify).
our $MAX_TAIL = 1000;

# --- Step 1: locate ----------------------------------------------------------

# _locate(%env) -> ($path) or (undef, $kind). %env: home_env, config_dir, session.
sub _locate {
    my (%e) = @_;
    my $home = $CWF::ReportPreserve::HOME_OF->();
    return (undef, 'home-unset') unless defined $e{home_env} && length $e{home_env};
    return (undef, 'home-mismatch') unless defined $home && length $home;
    my $real = Cwd::abs_path($home);
    my $env  = Cwd::abs_path($e{home_env});
    return (undef, 'home-mismatch') unless defined $real && defined $env && $real eq $env;
    if (defined $e{config_dir}) {
        my $cfg = Cwd::abs_path($e{config_dir});
        return (undef, 'config-dir') unless defined $cfg && $cfg eq "$real/.claude";
    }
    return (undef, 'session-unset') unless defined $e{session} && length $e{session};
    return (undef, 'session-malformed') unless $e{session} =~ $CWF::Common::SESSION_ID_RE;

    my $projects = "$real/.claude/projects";
    for my $dir ("$real/.claude", $projects) {
        return (undef, 'symlink') if -l $dir;
        return (undef, 'not-found') unless -d _;
    }
    opendir(my $dh, $projects) or return (undef, 'unreadable');
    my @hits;
    for my $name (sort grep { !/\A\.\.?\z/ } readdir $dh) {
        my $f = "$projects/$name/$e{session}.jsonl";
        next unless lstat $f;
        return (undef, 'symlink') if -l "$projects/$name" || !-d "$projects/$name";
        push @hits, $f;
    }
    closedir $dh;
    return (undef, 'not-found') unless @hits;
    return (undef, 'ambiguous') if @hits > 1;
    return ($hits[0]);
}

# --- Steps 3-8 -----------------------------------------------------------------

# The fields of one decoded record that steps 4-7 use, shape-checked (step 8).
# Returns (\%r) or (undef, 'shape'); (undef) for a record with no uuid, which
# none of the steps uses.
sub _summary {
    my ($rec) = @_;
    return (undef, 'shape') unless ref $rec eq 'HASH';
    return (undef) unless exists $rec->{uuid};
    my %r;
    for my $k (qw(uuid type)) {
        return (undef, 'shape') unless is_str($rec->{$k});
        $r{$k} = $rec->{$k};
    }
    return (undef, 'shape') unless !defined $rec->{parentUuid} || is_str($rec->{parentUuid});
    $r{parent} = $rec->{parentUuid};
    $r{side} = $rec->{isSidechain} ? 1 : 0;
    if ($r{type} eq 'system') {
        $r{compact} = (is_str($rec->{subtype}) && $rec->{subtype} eq 'compact_boundary') ? 1 : 0;
    }
    elsif ($r{type} eq 'attachment') {
        my $a = $rec->{attachment};
        $r{att_call} = ref $a eq 'HASH' && is_str($a->{toolUseID}) ? $a->{toolUseID} : undef;
    }
    elsif ($r{type} eq 'assistant' || $r{type} eq 'user') {
        return (undef, 'shape') unless exists $rec->{isSidechain} && JSON::PP::is_bool($rec->{isSidechain});
        my $m = $rec->{message};
        return (undef, 'shape') unless ref $m eq 'HASH';
        my $c = $m->{content};
        # A user turn's text is a plain string; only block lists carry calls.
        return (\%r) if $r{type} eq 'user' && is_str($c);
        return (undef, 'shape') unless ref $c eq 'ARRAY';
        for my $b (@$c) {
            return (undef, 'shape') unless ref $b eq 'HASH' && is_str($b->{type});
            if ($r{type} eq 'assistant' && $b->{type} eq 'tool_use') {
                return (undef, 'shape') unless is_str($b->{name}) && is_str($b->{id})
                                            && ref $b->{input} eq 'HASH';
                push @{ $r{calls} }, { name => $b->{name}, id => $b->{id}, input => $b->{input} };
            }
            elsif ($r{type} eq 'user' && $b->{type} eq 'tool_result') {
                return (undef, 'shape') unless is_str($b->{tool_use_id});
                push @{ $r{results} }, $b->{tool_use_id};
            }
        }
        $r{answer} = $rec->{toolUseResult} if $r{results};
    }
    return (\%r);
}

# Step 3: a bound ask is a main-chain assistant record whose one tool_use is an
# AskUserQuestion with exactly the rendered input. Returns its tool_use id.
sub _bound_ask {
    my ($r, $want) = @_;
    return unless $r->{type} eq 'assistant' && !$r->{side};
    my @calls = @{ $r->{calls} || [] };
    return unless @calls == 1 && $calls[0]{name} eq 'AskUserQuestion';
    return unless $JSON->encode($calls[0]{input}) eq $want;
    return $calls[0]{id};
}

# verify(\%decision, %env) -> ($route, {session, call}) or (undef, $kind).
# %env: home_env (HOME), config_dir (CLAUDE_CONFIG_DIR), session
# (CLAUDE_CODE_SESSION_ID). The recorder passes the environment; tests pass
# fixtures and set $CWF::ReportPreserve::HOME_OF.
sub verify {
    my ($d, %env) = @_;
    my ($path, $why) = _locate(%env);
    return (undef, $why) unless defined $path;

    my $q    = question($d);
    my $want = $JSON->encode($q);
    my $text = $q->{questions}[0]{question};

    # Steps 2-4: one pass. A line gets a byte test unless it follows the
    # latest bound ask; from that ask on every line is decoded and summarised.
    # Each later bound ask restarts the tail. A tail past $MAX_TAIL records is
    # dropped and decoding stops until the next bound ask: --dialog must be the
    # next call after the answer, so such a run is refused (not-adjacent)
    # without decoding the rest of a long session.
    my (@tail, $fault, $bad_line, $stale);
    my ($ok, $rwhy, $st) = each_line($path, sub {
        my ($line) = @_;
        return 1 unless @tail || index($line, '"AskUserQuestion"') >= 0;
        # An undecodable line is tolerated only as the last (a write in progress).
        if (defined $bad_line) { $fault = 'shape'; return 0 }
        my $rec = eval { $DECODER->decode(decode_text($line, 'transcript')) };
        unless (defined $rec) { $bad_line = 1; return 1 }
        my ($r, $f) = _summary($rec);
        if ($f) { $fault = $f; return 0 }
        return 1 unless $r;
        if (defined _bound_ask($r, $want)) { @tail = ($r); $stale = 0; return 1 }
        return 1 unless @tail;
        push @tail, $r;
        if (@tail - 1 > $MAX_TAIL) { @tail = (); $stale = 1 }   # the ask is not counted
        return 1;
    });
    return (undef, $rwhy eq 'absent' ? 'not-found' : $rwhy) unless $ok;
    return (undef, 'not-owned') unless $st->[4] == $>;
    return (undef, $fault) if $fault;
    return (undef, 'not-adjacent') if $stale;
    return (undef, 'no-question') unless @tail;

    # Step 5: the leaf is the verifier's own Bash call, after any PreToolUse
    # attachment records of that call.
    my @att;
    unshift @att, pop @tail while @tail && $tail[-1]{type} eq 'attachment';
    my $leaf = $tail[-1];
    my ($bash) = grep { $_->{name} eq 'Bash' } @{ $leaf->{calls} || [] };
    return (undef, 'unrecognised') unless $leaf->{type} eq 'assistant' && !$leaf->{side} && $bash;
    for my $a (@att) {
        return (undef, 'unrecognised')
            unless defined $a->{att_call} && $a->{att_call} eq $bash->{id}
                && defined $a->{parent} && $a->{parent} eq $leaf->{uuid};
    }

    # Step 6: the active chain, leaf first, ended by a compaction boundary or by
    # a parent older than the tail.
    # A repeated uuid, or a parent link back into the chain, is not a chain.
    my %by;
    for (@tail) {
        return (undef, 'shape') if exists $by{ $_->{uuid} };
        $by{ $_->{uuid} } = $_;
    }
    my (@chain, %seen);
    for (my $r = $leaf; $r; $r = defined $r->{parent} ? $by{ $r->{parent} } : undef) {
        return (undef, 'shape') if $seen{ $r->{uuid} }++;
        last if $r->{compact};
        push @chain, $r;
    }

    # Step 7: the latest bound ask on the chain decides, by its result on the chain.
    my ($ask_id) = map { _bound_ask($_, $want) } @chain;
    return (undef, 'no-question') unless defined $ask_id;
    my $at;
    for my $i (0 .. $#chain) {
        next unless grep { $_ eq $ask_id } @{ $chain[$i]{results} || [] };
        $at = $i;
        last;
    }
    return (undef, 'not-answered') unless defined $at && is_answered($chain[$at]{answer});
    my $result = $chain[$at];
    # The --dialog call is the next call after the answer: nothing between them
    # calls a tool, so nothing can change what the owner answered about.
    return (undef, 'not-adjacent')
        if grep { $_->{calls} || $_->{results} } @chain[1 .. $at - 1];
    my $answers = $result->{answer}{answers};
    my @keys = keys %$answers;
    return (undef, 'not-answered') unless @keys == 1 && $keys[0] eq $text && is_str($answers->{$text});
    my $route = route_of($d->{kind}, $answers->{$text});
    return (undef, 'not-answered') unless defined $route;
    return (undef, 'shape') unless $ask_id =~ $CWF::Common::TOOL_USE_ID_RE;
    return ($route, { session => $env{session}, call => $ask_id });
}

1;
