#!/usr/bin/env perl
#
# owner-dialog.t - CWF::OwnerDialog (Task 319, c- D3 and D4).
#
# Transcripts are built here from the record shapes the harness writes (field
# names and types only; the text is synthetic), in a throwaway home reached
# through the HOME_OF seam. No case reads the real ~/.claude.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use JSON::PP ();
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file tap_utf8);
use CWF::OwnerDialog ();
use CWF::ReportPreserve ();

tap_utf8();

my $SID = '0f0e0d0c-0b0a-4908-8706-050403020100';
my %D   = (kind => 'round', task => '1-feature-x', file => 'd-implementation-plan.md',
           round => 'abcdef012345-1796737728');
my $Q    = CWF::OwnerDialog::question(\%D);
my $TEXT = $Q->{questions}[0]{question};
my $J    = JSON::PP->new->canonical;

# --- record builders -----------------------------------------------------------
my $F = JSON::PP::false;
my $T = JSON::PP::true;
sub rec { my (%r) = @_; return { isSidechain => $F, sessionId => $SID, %r } }
sub ask {
    my ($u, $p, $id, %o) = @_;
    return rec(type => 'assistant', uuid => $u, parentUuid => $p,
               ($o{side} ? (isSidechain => $T) : ()),
               message => { role => 'assistant', content => [
                   { type => 'tool_use', id => $id, name => 'AskUserQuestion',
                     input => $o{input} // $Q } ] });
}
sub result {
    my ($u, $p, $id, $tur) = @_;
    return rec(type => 'user', uuid => $u, parentUuid => $p,
               message => { role => 'user', content => [
                   { type => 'tool_result', tool_use_id => $id, content => 'x' } ] },
               (defined $tur ? (toolUseResult => $tur) : ()));
}
sub answered { return { questions => $Q->{questions}, answers => { $TEXT => $_[0] } } }
sub bash {
    my ($u, $p, $id) = @_;
    return rec(type => 'assistant', uuid => $u, parentUuid => $p,
               message => { role => 'assistant', content => [
                   { type => 'tool_use', id => $id // 'toolu_bash', name => 'Bash',
                     input => { command => 'x' } } ] });
}
sub att {
    my ($u, $p, $call) = @_;
    return { type => 'attachment', uuid => $u, parentUuid => $p,
             attachment => { type => 'hook_additional_context', toolUseID => $call } };
}

# A fresh fixture home holding one transcript; returns the env for verify().
sub home_with {
    my (@records) = @_;
    my $home = tempdir(CLEANUP => 1);
    make_path("$home/.claude/projects/-k");
    write_file("$home/.claude/projects/-k/$SID.jsonl",
               join '', map { ref $_ ? $J->encode($_) . "\n" : $_ } @records);
    return $home;
}
sub verify_in {
    my ($home, %env) = @_;
    local $CWF::ReportPreserve::HOME_OF = sub { $home };
    return CWF::OwnerDialog::verify(\%D, home_env => $home, session => $SID, %env);
}
sub kind_of { my @r = verify_in(@_); return defined $r[0] ? "route:$r[0]" : $r[1] }

my @lead = ({ type => 'summary', summary => 'no uuid' },
            rec(type => 'user', uuid => 'u0', parentUuid => undef,
                message => { role => 'user', content => 'go' }));
my @answered = (@lead, ask('a1', 'u0', 'toolu_ask1'),
                result('r1', 'a1', 'toolu_ask1', answered('Waive round')),
                bash('b1', 'r1'));

# --- question ------------------------------------------------------------------
is($Q->{questions}[0]{header}, 'Owner choice', 'question: fixed header');
is_deeply([map { $_->{label} } @{ $Q->{questions}[0]{options} }], ['Waive round', 'Re-review'],
          'question: round labels');
like($TEXT, qr/1-feature-x.*d-implementation-plan\.md.*abcdef012345-1796737728/, 'names task, file, run key');
my $wq = CWF::OwnerDialog::question({ %D, kind => 'window', round => undef,
                                      window => 'window ' . ('a' x 40) . ' phase f production 1200 cap 1000 files 9',
                                      end => 'b' x 40, reason => 'too big' });
is_deeply([map { $_->{label} } @{ $wq->{questions}[0]{options} }], ['Waive', 'Defer'], 'window labels');
like($wq->{questions}[0]{question},
     qr/from aaaaaaaaaaaa to bbbbbbbbbbbb \(1200 production lines, cap 1000, 9 files\).*Reason: "too big"/,
     'window start, end, size and quoted reason');
is(CWF::OwnerDialog::decision_key({ kind => 'window', window => 'window ' . ('a' x 40)
                                    . ' phase f production 1 cap 1 files 1' }),
   'aaaaaaaaaaaa', 'decision key: the window start');
is(CWF::OwnerDialog::decision_key(\%D), $D{round}, 'decision key: the run key');
ok(!eval { CWF::OwnerDialog::decision_key({ kind => 'window', window => 'x window ' . ('a' x 40)
                                            . ' phase f production 1 cap 1 files 1' }); 1 },
   'a window record with text around it: refused');

# --- decide ---------------------------------------------------------------------
is(kind_of(home_with(@answered)), 'route:waive', 'answered: the label is the route');
my @r = verify_in(home_with(@answered));
is_deeply($r[1], { session => $SID, call => 'toolu_ask1' }, 'evidence: session and the ask\'s call');
is(kind_of(home_with(@lead, ask('a1', 'u0', 'toolu_ask1'),
                     result('r1', 'a1', 'toolu_ask1', answered('Re-review')), bash('b1', 'r1'))),
   'route:re-review', 'the other option');

my %case = (
    'timed out' => [result('r1', 'a1', 'toolu_ask1',
                           { questions => [], answers => {}, afkTimeoutMs => 60000 }), 'not-answered'],
    'declined: no result' => [undef, 'not-answered'],
    'free text' => [result('r1', 'a1', 'toolu_ask1', answered('do something else')), 'not-answered'],
    'error result, no toolUseResult' => [result('r1', 'a1', 'toolu_ask1', undef), 'not-answered'],
    'two answers' => [result('r1', 'a1', 'toolu_ask1',
                             { answers => { $TEXT => 'Waive round', other => 'Re-review' } }), 'not-answered'],
    'answer to another question text' => [result('r1', 'a1', 'toolu_ask1',
                                                 { answers => { 'Q?' => 'Waive round' } }), 'not-answered'],
);
for my $name (sort keys %case) {
    my ($res, $want) = @{ $case{$name} };
    my @recs = (@lead, ask('a1', 'u0', 'toolu_ask1'), ($res ? $res : ()),
                bash('b1', $res ? 'r1' : 'a1'));
    is(kind_of(home_with(@recs)), $want, $name);
}

# Not a bound ask: each of these is "no question".
my $two  = { questions => [ @{ $Q->{questions} }, @{ $Q->{questions} } ] };
my $desc = $J->decode($J->encode($Q)); $desc->{questions}[0]{options}[0]{description} = 'changed';
my $pre  = { %$Q, answers => { $TEXT => 'Waive round' } };
my $ms   = $J->decode($J->encode($Q)); $ms->{questions}[0]{multiSelect} = $T;
for my $c (['two questions', $two], ['changed description', $desc], ['pre-filled answers', $pre],
           ['multi-select', $ms]) {
    my @recs = (@lead, ask('a1', 'u0', 'toolu_ask1', input => $c->[1]),
                result('r1', 'a1', 'toolu_ask1', answered('Waive round')), bash('b1', 'r1'));
    is(kind_of(home_with(@recs)), 'no-question', "not bound: $c->[0]");
}
is(kind_of(home_with(@lead, ask('a1', 'u0', 'toolu_ask1', side => 1),
                     result('r1', 'a1', 'toolu_ask1', answered('Waive round')), bash('b1', 'r1'))),
   'no-question', 'a sidechain ask is not bound');
is(kind_of(home_with(@lead, bash('b0', 'u0', 'toolu_b0'),
                     result('r0', 'b0', 'toolu_b0', { stdout => "Waive round $TEXT AskUserQuestion" }),
                     bash('b1', 'r0'))),
   'no-question', 'the answer in Bash output only');

# Re-asked: the latest bound ask on the chain decides.
is(kind_of(home_with(@answered[0 .. $#answered - 1], ask('a2', 'r1', 'toolu_ask2'),
                     result('r2', 'a2', 'toolu_ask2', answered('Re-review')), bash('b1', 'r2'))),
   'route:re-review', 're-asked: the latest decides');
is(kind_of(home_with(@answered[0 .. $#answered - 1], ask('a2', 'r1', 'toolu_ask2'),
                     result('r2', 'a2', 'toolu_ask2',
                            { answers => {}, afkTimeoutMs => 1 }), bash('b1', 'r2'))),
   'not-answered', 'answered, then a re-ask timed out: not answered');
# Rewound: the answered branch is not on the active chain.
is(kind_of(home_with(@answered[0 .. $#answered - 1], ask('a2', 'u0', 'toolu_ask2'), bash('b1', 'a2'))),
   'not-answered', 'rewound branch: the earlier answer is off the chain');
is(kind_of(home_with(@lead, ask('a1', 'u0', 'toolu_ask1'),
                     result('r1', 'a1', 'toolu_ask1', answered('Waive round')),
                     rec(type => 'system', subtype => 'compact_boundary', uuid => 'c1', parentUuid => undef),
                     rec(type => 'user', uuid => 'u2', parentUuid => 'c1',
                         message => { role => 'user', content => 'resumed' }),
                     bash('b1', 'u2'))),
   'no-question', 'an ask before a compaction boundary does not count');

# Adjacency: nothing calls a tool between the answer and the --dialog call.
is(kind_of(home_with(@answered[0 .. $#answered - 1], bash('c1', 'r1', 'toolu_c'),
                     result('c2', 'c1', 'toolu_c', { stdout => 'y' }), bash('b1', 'c2'))),
   'not-adjacent', 'a call between the answer and --dialog');
is(kind_of(home_with(@answered[0 .. $#answered - 1],
                     rec(type => 'assistant', uuid => 't1', parentUuid => 'r1',
                         message => { role => 'assistant', content => [{ type => 'text', text => 'ok' }] }),
                     bash('b1', 't1'))),
   'route:waive', 'assistant text between them is not a call');

# A run past the tail cap stops decoding and is refused; a later ask restarts it.
{
    local $CWF::OwnerDialog::MAX_TAIL = 3;
    my @long = (@lead, ask('a1', 'u0', 'toolu_ask1'),
                result('r1', 'a1', 'toolu_ask1', answered('Waive round')),
                map({ rec(type => 'assistant', uuid => "t$_", parentUuid => ($_ == 1 ? 'r1' : 't' . ($_ - 1)),
                          message => { role => 'assistant', content => [{ type => 'text', text => 'ok' }] }) } 1 .. 4),
                bash('b1', 't4'));
    is(kind_of(home_with(@long)), 'not-adjacent', 'past the tail cap: not adjacent');
    # Exactly at the cap (result, one text record, the Bash call: 3 after the ask).
    is(kind_of(home_with(@long[0 .. 4], bash('b1', 't1'))), 'route:waive', 'at the cap: verified');
    is(kind_of(home_with(@long[0 .. 5], bash('b1', 't2'))), 'not-adjacent', 'one past the cap: not adjacent');
    is(kind_of(home_with(@long[0 .. $#long - 1], ask('a2', 't4', 'toolu_ask2'),
                         result('r2', 'a2', 'toolu_ask2', answered('Re-review')), bash('b1', 'r2'))),
       'route:re-review', 'a later ask restarts the tail');
}
# The core decoder gives the same answers as an installed XS one.
{
    local $CWF::OwnerDialog::DECODER = JSON::PP->new;
    is(kind_of(home_with(@answered)), 'route:waive', 'JSON::PP decoder: answered');
    my $noside = bash('b1', 'r1'); delete $noside->{isSidechain};
    is(kind_of(home_with(@answered[0 .. $#answered - 1], $noside)), 'shape', 'JSON::PP decoder: shape');
}

# A chain that is not one: a repeated uuid, or a parent link back into it.
is(kind_of(home_with(@answered, bash('b1', 'r1'))), 'shape', 'a repeated uuid: shape');
is(kind_of(home_with(@lead, ask('a1', 'b1', 'toolu_ask1'),
                     result('r1', 'a1', 'toolu_ask1', answered('Waive round')), bash('b1', 'r1'))),
   'shape', 'a parent cycle: shape');

# --- leaf (step 5) ---------------------------------------------------------------
is(kind_of(home_with(@answered, att('t1', 'b1', 'toolu_bash'))), 'route:waive',
   'a trailing PreToolUse attachment of the call is skipped');
is(kind_of(home_with(@answered, att('t1', 'b1', 'toolu_other'))), 'unrecognised',
   'an attachment for another call: unrecognised');
is(kind_of(home_with(@answered, rec(type => 'user', uuid => 'x1', parentUuid => 'b1',
                                     message => { role => 'user', content => 'hi' }))),
   'unrecognised', 'an unexpected trailing record: unrecognised');
is(kind_of(home_with(@answered[0 .. $#answered - 1])), 'unrecognised', 'no Bash call as leaf');

# --- shape (step 8) ----------------------------------------------------------------
my $renamed = result('r1', 'a1', 'toolu_ask1', answered('Waive round'));
$renamed->{parentUUID} = delete $renamed->{parentUuid}; $renamed->{parentUuid} = 7;
is(kind_of(home_with(@lead, ask('a1', 'u0', 'toolu_ask1'), $renamed, bash('b1', 'r1'))), 'shape',
   'a mistyped relied-on field: shape');
my $nouuid_type = bash('b1', 'r1'); $nouuid_type->{type} = 12;
is(kind_of(home_with(@answered[0 .. $#answered - 1], $nouuid_type)), 'shape', 'a numeric type: shape');
my $noside = bash('b1', 'r1'); delete $noside->{isSidechain};
is(kind_of(home_with(@answered[0 .. $#answered - 1], $noside)), 'shape', 'isSidechain missing: shape');
is(kind_of(home_with(@answered, "{\"type\":\"assist")), 'route:waive', 'a truncated last line is skipped');
is(kind_of(home_with(@answered[0 .. 3], "{not json\n", $answered[4])), 'shape',
   'an undecodable line before the end: shape');
is(kind_of(home_with(@answered[0 .. 3], { type => 'progress', data => {} }, $answered[4])), 'route:waive',
   'an unrelated record with no uuid is skipped');
for my $bad ("toolu_1\nx", 'toolu_```') {
    my @recs = (@lead, ask('a1', 'u0', $bad), result('r1', 'a1', $bad, answered('Waive round')),
                bash('b1', 'r1'));
    is(kind_of(home_with(@recs)), 'shape', 'an ask id outside the pattern: refused');
}

# --- locate (FR8) ---------------------------------------------------------------
my $h = home_with(@answered);
is(kind_of($h, home_env => undef), 'home-unset', 'HOME unset');
is(kind_of($h, home_env => tempdir(CLEANUP => 1)), 'home-mismatch', 'HOME elsewhere');
is(kind_of($h, config_dir => tempdir(CLEANUP => 1)), 'config-dir', 'CLAUDE_CONFIG_DIR elsewhere');
is(kind_of($h, config_dir => "$h/.claude"), 'route:waive', 'CLAUDE_CONFIG_DIR at ~/.claude');
is(kind_of($h, session => undef), 'session-unset', 'session id unset');
is(kind_of($h, session => ''), 'session-unset', 'session id empty');
is(kind_of($h, session => '../x'), 'session-malformed', 'session id traversal');
is(kind_of($h, session => uc $SID), 'session-malformed', 'session id upper case');
{
    my $h2 = home_with(@answered);
    is(kind_of($h2, session => '1f0e0d0c-0b0a-4908-8706-050403020100'), 'not-found', 'no match');
    make_path("$h2/.claude/projects/-j");
    write_file("$h2/.claude/projects/-j/$SID.jsonl", '');
    is(kind_of($h2), 'ambiguous', 'two matches');
}
{
    my $h3 = home_with(@answered);
    my $real = tempdir(CLEANUP => 1);
    rename "$h3/.claude/projects/-k", "$real/-k" or die;
    symlink "$real/-k", "$h3/.claude/projects/-k" or die;
    is(kind_of($h3), 'symlink', 'symlinked project directory');
    my $h4 = home_with(@answered);
    rename "$h4/.claude/projects", "$real/projects" or die;
    symlink "$real/projects", "$h4/.claude/projects" or die;
    is(kind_of($h4), 'symlink', 'symlinked projects');
    my $h5 = home_with(@answered);
    rename "$h5/.claude", "$real/.claude" or die;
    symlink "$real/.claude", "$h5/.claude" or die;
    is(kind_of($h5), 'symlink', 'symlinked ~/.claude');
    my $h6 = home_with(@answered);
    my $f = "$h6/.claude/projects/-k/$SID.jsonl";
    rename $f, "$real/t.jsonl" or die;
    symlink "$real/t.jsonl", $f or die;
    is(kind_of($h6), 'symlink', 'symlinked transcript');
    my $h7 = home_with(@answered);
    unlink "$h7/.claude/projects/-k/$SID.jsonl";
    require POSIX;
    POSIX::mkfifo("$h7/.claude/projects/-k/$SID.jsonl", 0600) or die;
    is(kind_of($h7), 'not-regular', 'a FIFO');
}

# Every kind has a message, so the recorder never prints an empty line.
ok($CWF::OwnerDialog::REFUSAL{$_}, "message for $_")
    for qw(home-unset home-mismatch config-dir session-unset session-malformed not-found
           ambiguous symlink not-regular not-owned unreadable unrecognised not-adjacent shape
           no-question not-answered);

done_testing();
