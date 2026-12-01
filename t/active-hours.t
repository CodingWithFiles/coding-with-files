#!/usr/bin/env perl
#
# active-hours.t - CWF::ActiveHours as units, on fixture transcripts (Task 280).
#
# Every transcript here is built from Perl hashes in a tempdir. No test reads a
# live transcript or ~/.claude.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use JSON::PP ();
use POSIX ();
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::IO ();
use CWFTest::Fixtures ();

use CWF::Common qw(encode_project_dir);
use CWF::ActiveHours qw(GAP_CAP list_transcripts read_entries
                        cwd_confined active_intervals merge_intervals clip_intervals
                        total_length parse_boundaries attribute_phases measure);
use CWF::TaskLayout ();
CWFTest::Fixtures::tap_utf8();

# Every warning the module raises is collected and must be none (an undef
# marker once warned per transcript).
my @WARNINGS;
$SIG{__WARN__} = sub { push @WARNINGS, @_ };

# 2026-09-23T10:00:00Z, pinned by `date -u`, not derived with the module's own
# conversion.
my $T0   = 1790157600;
my $ROOT = '/r/repo';
my $BR   = 'feature/280-hours';
my $MARK = 'SECRET-MARKER-7f3a';

# ---------------------------------------------------------------------------
# Fixture builder
# ---------------------------------------------------------------------------

sub ts {
    my ($s) = @_;
    my @g = gmtime($T0 + $s);
    return POSIX::strftime('%Y-%m-%dT%H:%M:%S', @g) . '.000Z';
}

sub base {
    my ($type, $s, %o) = @_;
    return +{ type => $type, timestamp => ts($s), cwd => $o{cwd} // $ROOT,
             gitBranch => $o{branch} // $BR, isSidechain => JSON::PP::false };
}
sub prompt   { my ($s, %o) = @_; +{ %{ base('user', $s, %o) }, message => { content => $o{content} // 'hi' } } }
sub result   { my ($s, %o) = @_; +{ %{ base('user', $s, %o) }, message => { content => [ {} ] } } }
sub asst     { my ($s, %o) = @_; +{ %{ base('assistant', $s, %o) }, message => { stop_reason => $o{stop} } } }
sub att      { my ($s, %o) = @_; base('attachment', $s, %o) }
sub turn_end { my ($s, %o) = @_; +{ %{ base('system', $s, %o) }, subtype => 'turn_duration' } }

my $JSON = JSON::PP->new->canonical;

sub write_jsonl {
    my ($path, @lines) = @_;
    CWFTest::Fixtures::write_file($path, join '', map { (ref $_ ? $JSON->encode($_) : $_) . "\n" } @lines);
    return $path;
}

sub uuid { sprintf '%08x-0000-0000-0000-%012x', $_[0], $_[0] }

# A projects root holding one project directory for $ROOT. %files maps
# 'main:<n>' and 'sub:<n>:<hex>' to arrayrefs of entries; @order, when given,
# is the creation order (the readdir-order test writes in reverse).
sub tree {
    my (%files) = @_;
    my $order = delete $files{-order};
    my $projects = tempdir(CLEANUP => 1) . '/projects';
    my $dir = "$projects/" . encode_project_dir($ROOT);
    make_path($dir);
    for my $key (@{ $order // [ sort keys %files ] }) {
        my ($kind, $n, $hex) = split /:/, $key;
        if ($kind eq 'main') {
            write_jsonl("$dir/" . uuid($n) . '.jsonl', @{ $files{$key} });
        }
        else {
            my $sub = "$dir/" . uuid($n) . '/subagents';
            make_path($sub);
            write_jsonl("$sub/agent-$hex.jsonl", @{ $files{$key} });
        }
    }
    return ($projects, $dir);
}

sub ctx { +{ root => $ROOT, marker => undef, baseline => undef, counts => {} } }

sub one_file {
    my (@lines) = @_;
    my $d = tempdir(CLEANUP => 1);
    my $name = uuid(1) . '.jsonl';
    write_jsonl("$d/$name", @lines);
    return { path => "$d/$name", name => $name, subagent => 0 };
}

my @PHASES4 = map { +{ name => $_->[0], status => $_->[1] } }
              ['a-task-plan', 'Finished'], ['b-requirements-plan', 'Finished'],
              ['c-design-plan', 'In Progress'], ['d-implementation-plan', 'Backlog'];

sub run_measure {
    my ($projects, %o) = @_;
    return measure({ projects_root => $projects, repo_root => $ROOT, task_num => '280',
                     phases => $o{phases} // \@PHASES4,
                     boundaries => [ map { [ $T0 + $_->[0], $_->[1] ] } @{ $o{boundaries} // [] } ],
                     baseline => $o{baseline}, unknown_stems => 0 });
}

sub secs { my ($r) = @_; +{ map { ($_->{name} => [ $_->{state}, $_->{seconds} ]) } @{ $r->{phases} } } }

# ---------------------------------------------------------------------------
# Step 2 — interval algebra
# ---------------------------------------------------------------------------

subtest 'merge_intervals / clip_intervals / total_length' => sub {
    is_deeply(merge_intervals([]), [], 'merge: empty');
    is_deeply(merge_intervals([[1, 2]]), [[1, 2]], 'merge: single');
    is_deeply(merge_intervals([[3, 3]]), [[3, 3]], 'merge: zero-length kept');
    is_deeply(merge_intervals([[1, 2], [4, 5]]), [[1, 2], [4, 5]], 'merge: disjoint');
    is_deeply(merge_intervals([[1, 2], [2, 5]]), [[1, 5]], 'merge: touching joins');
    is_deeply(merge_intervals([[1, 4], [3, 5]]), [[1, 5]], 'merge: overlapping');
    is_deeply(merge_intervals([[1, 9], [3, 5]]), [[1, 9]], 'merge: contained');
    is_deeply(merge_intervals([[6, 7], [1, 2], [2, 3, 'x']]), [[1, 3], [6, 7]],
              'merge: unsorted input, tags dropped');

    is_deeply(clip_intervals([[2, 3]], 1, 5), [[2, 3]], 'clip: inside');
    is_deeply(clip_intervals([[0, 3], [4, 9]], 1, 5), [[1, 3], [4, 5]], 'clip: straddling');
    is_deeply(clip_intervals([[6, 9], [-3, 0]], 1, 5), [], 'clip: outside');

    is(total_length([]), 0, 'total: empty');
    is(total_length([[1, 4]]), 3, 'total: single');
    is(total_length([[1, 4], [6, 7]]), 4, 'total: several');
};

# ---------------------------------------------------------------------------
# Step 3 — reading and the shape check
# ---------------------------------------------------------------------------

subtest 'read_entries: each used kind parses; ignored kinds skipped' => sub {
    my $f = one_file(prompt(0), result(1), asst(2, stop => 'tool_use'), att(3),
                     turn_end(4), { type => 'mode', mode => 'x' },
                     { type => 'file-history-snapshot' });
    my $c = ctx();
    my $e = read_entries($f, $c);
    is(scalar @$e, 5, 'five used-kind entries');
    is($c->{counts}{entries}, 5, 'counted');
    is_deeply([map { $_->{prompt} } @$e], [1, 0, 0, 0, 0], 'only the string-content user entry is a prompt');
    is_deeply([map { $_->{turn_end} } @$e], [0, 0, 0, 0, 1], 'turn_duration ends a main turn');
    is($e->[0]{t}, $T0, 'timestamp converts to the pinned epoch');

    my $meta = one_file({ %{ prompt(0) }, isMeta => JSON::PP::true });
    is(read_entries($meta, ctx())->[0]{prompt}, 0, 'an isMeta user entry is not a prompt');

    my $frac = one_file({ %{ att(0) }, timestamp => '2026-09-23T10:00:00.250Z' });
    is(read_entries($frac, ctx())->[0]{t}, $T0 + 0.25, 'fractional seconds kept');
};

# Task 303.1.2: read_entries opens a transcript twice. Between the passes the
# live session's transcript is appended to (still read, counted once); a file
# renamed over the path is another file (dropped, and not counted as read).
subtest 'read_entries: appended between passes is read; replaced is dropped' => sub {
    my $real = \&CWF::ActiveHours::each_line;
    my $between = sub { 1 };
    no warnings 'redefine';
    local *CWF::ActiveHours::each_line = sub {
        my @r = $real->(@_);
        my $hook = $between;
        $between = sub { 1 };
        $hook->($_[0]);
        return @r;
    };
    use warnings 'redefine';

    my $f = one_file(prompt(0), result(1));
    # The append moves mtime past a whole second, as a live session's does.
    $between = sub {
        CWF::IO::append_text($_[0], $JSON->encode(asst(2, stop => 'end_turn')));
        my $later = time + 5;
        utime($later, $later, $_[0]) or die "utime: $!";
    };
    my $c = ctx();
    my $e = read_entries($f, $c);
    is(scalar @{ $e // [] }, 3, 'appended to: read, with the appended entry');
    is($c->{counts}{files}, 1, 'counted once as read');
    ok(!$c->{counts}{unreadable}, 'and not as unreadable');

    my $g = one_file(prompt(0), result(1));
    my $other = write_jsonl("$g->{path}.other", prompt(0));
    $between = sub { rename($other, $_[0]) or die "rename: $!" };
    $c = ctx();
    is(read_entries($g, $c), undef, 'replaced between passes: not read');
    is($c->{counts}{unreadable}, 1, 'counted as unreadable');
    ok(!$c->{counts}{files}, 'and not as read');
};

subtest 'read_entries: subagent end_turn, and no prompts in a subagent' => sub {
    my $f = one_file(prompt(0), asst(5, stop => 'end_turn'), turn_end(6));
    $f->{subagent} = 1;
    my $e = read_entries($f, ctx());
    is_deeply([map { $_->{prompt} } @$e], [0, 0, 0], 'no prompt in a subagent');
    is_deeply([map { $_->{turn_end} } @$e], [0, 1, 0], 'end_turn ends a subagent; turn_duration does not');
};

# Rename, move and retype of every used key on every used kind.
my %REQUIRED = (
    user       => [qw(timestamp cwd gitBranch message message.content)],
    assistant  => [qw(timestamp cwd gitBranch message)],
    attachment => [qw(timestamp cwd gitBranch)],
    system     => [qw(timestamp cwd gitBranch subtype)],
);
my %OPTIONAL = (user => ['isMeta'], assistant => ['message.stop_reason']);
my %MAKE = (user => sub { prompt(0) }, assistant => sub { asst(0, stop => 'end_turn') },
            attachment => sub { att(0) }, system => sub { turn_end(0) });

sub at_path {
    my ($h, $path, $op, $v) = @_;
    my @k = split /\./, $path;
    my $last = pop @k;
    $h = $h->{$_} for @k;
    return delete $h->{$last} if $op eq 'delete';
    $h->{$last} = $v;
}

subtest 'D-E: every used key renamed, moved or retyped stops the run' => sub {
    for my $kind (sort keys %REQUIRED) {
        for my $key (@{ $REQUIRED{$kind} }) {
            my %case;
            my $e = $MAKE{$kind}->();
            my $v = at_path($e, $key, 'delete');
            $e->{"${key}_v2"} = $v;
            $case{renamed} = $e;

            $e = $MAKE{$kind}->();
            $v = at_path($e, $key, 'delete');
            $e->{data} = { $key => $v };
            $case{moved} = $e;

            $e = $MAKE{$kind}->();
            at_path($e, $key, 'set', $key =~ /\Amessage\z/ ? 'text' : 42);
            $case{retyped} = $e;

            for my $how (sort keys %case) {
                my $f = one_file(att(0), $case{$how});
                my $ok = eval { read_entries($f, ctx()); 1 };
                like($ok ? '' : $@, qr/\Ashape change: \Q$key\E on $kind \(\Q$f->{name}\E line 2\)\n\z/,
                     "$kind.$key $how");
            }
        }
        for my $key (@{ $OPTIONAL{$kind} // [] }) {
            my $e = $MAKE{$kind}->();
            at_path($e, $key, 'set', $key eq 'isMeta' ? 'yes' : 42);
            my $f = one_file($e);
            like(eval { read_entries($f, ctx()); '' } // $@, qr/\Ashape change: \Q$key\E on $kind /,
                 "optional $kind.$key retyped");
            $e = $MAKE{$kind}->();
            at_path($e, $key, 'delete');
            ok(eval { read_entries(one_file($e), ctx()); 1 }, "optional $kind.$key absent is fine");
        }
    }
    my $null_stop = one_file(asst(0));
    ok(eval { read_entries($null_stop, ctx()); 1 }, 'stop_reason null is fine');
};

subtest 'D-E: malformed lines are counted, and timestamps are strict' => sub {
    my $c = ctx();
    my $f = one_file('{not json', '3', '[]', '"str"', att(0));
    is(scalar @{ read_entries($f, $c) }, 1, 'the good line survives');
    is($c->{counts}{malformed}, 4, 'non-JSON and non-object lines counted malformed');

    for my $bad ('2026-09-23T10:00:00', '2026-09-23 10:00:00Z', "2026-09-2\x{0663}T10:00:00Z",
                 '2026-13-01T10:00:00Z', '2026-09-40T10:00:00Z') {
        my $g = one_file({ %{ att(0) }, timestamp => $bad });
        like(eval { read_entries($g, ctx()); '' } // $@, qr/\Ashape change: timestamp on attachment /,
             "timestamp '$bad'");
    }
};

subtest 'NFR4: transcript content never reaches a message' => sub {
    my $f = one_file(prompt(0, content => $MARK), att(1, branch => "feature/280-$MARK"),
                     "{\"$MARK\": ", { %{ att(2) }, cwd => 7 });
    my $err = eval { read_entries($f, ctx()); '' } // $@;
    like($err, qr/\Ashape change: cwd on attachment/, 'stops on the bad entry');
    unlike($err, qr/\Q$MARK\E/, 'and the message carries no content');

    my $d = tempdir(CLEANUP => 1);
    my $odd = "$d/bad\nname.jsonl";
    write_jsonl($odd, { %{ att(0) }, cwd => 7 });
    $err = eval { read_entries({ path => $odd, name => "bad\nname.jsonl", subagent => 0 }, ctx()); '' } // $@;
    like($err, qr/\(\(unnamed\) line 1\)/, 'an unsafe listing name is not echoed');
};

subtest 'cwd_confined' => sub {
    ok(cwd_confined('/r/abc', '/r/abc'), 'equal to root');
    ok(cwd_confined('/r/abc/x/y', '/r/abc'), 'under root');
    ok(!cwd_confined('/r/abc-old', '/r/abc'), 'sibling sharing a prefix');
    ok(!cwd_confined('r/abc', '/r/abc'), 'relative');
    ok(!cwd_confined('/r/abc/../etc', '/r/abc'), '.. segment');
    ok(!cwd_confined('/r/abc/./x', '/r/abc'), '. segment');
    ok(!cwd_confined(undef, '/r/abc'), 'undef');

    my $c = ctx();
    read_entries(one_file(att(0), att(1, cwd => '/elsewhere')), $c);
    is($c->{counts}{cwd_excluded}, 1, 'an out-of-root entry is counted cwd_excluded');
};

# ---------------------------------------------------------------------------
# Step 4 — active intervals (D-A)
# ---------------------------------------------------------------------------

sub ents { my $i = 0; [ map { +{ i => ++$i, branch => $BR, turn_end => 0, prompt => 0, %$_ } } @_ ] }
sub spans { [ map { [ $_->[0], $_->[1] ] } @{ $_[0] } ] }

subtest 'active_intervals: the three wait rules, hand-computed' => sub {
    my $e = ents({ t => 0, prompt => 1 }, { t => 10 }, { t => 70 }, { t => 100 },
                 { t => 110, turn_end => 1 },
                 { t => 5000, prompt => 1 }, { t => 5000 + GAP_CAP },
                 { t => 5000 + GAP_CAP + GAP_CAP + 1 }, { t => 5000 + 2 * GAP_CAP + 6 });
    is_deeply(spans(active_intervals($e, 0)),
              [[0, 10], [10, 70], [70, 100], [100, 110], [5000, 5900], [6801, 6806]],
              'turn end closes; prompt opens; exactly GAP_CAP active; GAP_CAP+1 wait');
    is(total_length(merge_intervals(active_intervals($e, 0))), 1015, 'total 1015 s');

    is_deeply(spans(active_intervals(ents({ t => 0 }, { t => 10 }, { t => 20, prompt => 1 }), 0)),
              [[0, 10]], 'interrupted turn: the gap before the next prompt is wait');
    is_deeply(spans(active_intervals(ents({ t => 0 }, { t => 10, prompt => 1 }), 1)),
              [[0, 10]], 'a subagent has no prompt rule');
    is_deeply(spans(active_intervals(ents({ t => 0 }, { t => 5, turn_end => 1 }, { t => 9 }), 1)),
              [[0, 5]], 'subagent end_turn closes its span');

    is_deeply(spans(active_intervals(ents({ t => 10 }, { t => 0 }, { t => 5 }), 0)),
              [[0, 5], [5, 10]], 'out-of-order entries sorted first');
    is_deeply(spans(active_intervals(ents({ t => 0 }, { t => 10, turn_end => 1 }, { t => 10 }, { t => 20 }), 0)),
              [[0, 10], [10, 20]], 'equal timestamps: file order keeps the turn end before its successor');
    is_deeply(spans(active_intervals(ents({ t => 0 }, { t => 10 }, { t => 10, turn_end => 1 }, { t => 20 }), 0)),
              [[0, 10], [10, 10]], 'and swapping the file order changes the answer (the key is explicit)');

    is(active_intervals(ents({ t => 0, branch => 'main' }, { t => 10 }), 0)->[0][2], 'main',
       'a mixed-branch gap belongs to the earlier entry');
};

# ---------------------------------------------------------------------------
# Step 5 — attribution, boundaries and measure (D-B, D-C)
# ---------------------------------------------------------------------------

subtest 'parse_boundaries' => sub {
    my $layout = { determined => 1, files => [
        map { "$_.md" } qw(a-task-plan b-requirements-plan c-design-plan d-implementation-plan
                           e-testing-plan f-implementation-exec g-testing-exec j-retrospective) ] };
    my $log = join "\n",
        "100\tTask 280: Complete task plan phase",
        "300\tTask 280: Complete design plan phase",
        "200\tTask 280: Complete requirements plan phase",
        "200\tTask 280: Complete requirements plan phase",     # cherry-pick copy
        "900\tTask 280: Complete retrospective — Hours (v1.1.280)",
        "950\tTask 280: Complete frobnicate phase",
        "960\tTask 28: Complete testing plan phase",
        "970\tTask 2800: Complete testing plan phase",
        "980\tTask 280.1: Complete testing plan phase",
        "990\tunrelated subject";
    my ($b, $unknown) = parse_boundaries($log, '280', $layout);
    is_deeply($b, [[100, 0], [200, 1], [300, 2], [900, 7]],
              'phase and retrospective subjects map; duplicates once; sorted');
    is($unknown, 1, 'an unknown stem is counted');

    my ($amend) = parse_boundaries("100\tTask 280: Complete task plan phase\n"
                                 . "100\tTask 280: Complete task plan phase", '280', $layout);
    is_deeply($amend, [[100, 0]], 'an amended checkpoint (same author time) is the same boundary');

    my ($iso) = parse_boundaries("$T0\tTask 280: Complete task plan phase", '280', $layout);
    my $e = read_entries(one_file({ %{ att(0) }, timestamp => '2026-09-23T10:00:00Z' }), ctx());
    is($iso->[0][0], $e->[0]{t}, 'an epoch boundary and an ISO transcript time of the same instant agree');
};

subtest 'attribute_phases' => sub {
    my ($sec, $after) = attribute_phases([[0, 300]], [[100, 0], [250, 1]], 2);
    is_deeply([$sec, $after], [{ 0 => 100, 1 => 150, 2 => 50 }, 0], 'split at boundaries, rest open');
    ($sec, $after) = attribute_phases([[0, 300]], [[100, 0]], undef);
    is_deeply([$sec, $after], [{ 0 => 100 }, 200], 'no open phase: the rest is unattributed');
    ($sec, $after) = attribute_phases([[0, 300]], [], 0);
    is_deeply([$sec, $after], [{ 0 => 300 }, 0], 'zero boundaries: all to the open phase');
};

subtest 'TC-2/TC-3: hand-computed total; parallel subagents merge' => sub {
    my ($p) = tree('main:1' => [ prompt(0), asst(10), result(70), asst(100), turn_end(110) ],
                   'sub:1:a1' => [ asst(10), asst(50, stop => 'end_turn') ],
                   'sub:1:a2' => [ asst(20), asst(60, stop => 'end_turn') ],
                   'sub:1:a3' => [ asst(30), asst(200, stop => 'end_turn') ]);
    my $r = run_measure($p);
    is_deeply(secs($r)->{'c-design-plan'}, ['open', 200], 'merged span 0–200, not the sum');
    is($r->{counts}{files}, 4, 'four files read');
};

subtest 'TC-5: interleaved tasks; 280.1 and 2800 are not task 280' => sub {
    for my $other ('feature/279-other', 'feature/280.1-sub', 'feature/2800-big') {
        my ($p) = tree('main:1' => [ att(0), att(50), att(100, branch => $other),
                                     att(150, branch => $other), att(200), att(300) ]);
        my $r = run_measure($p);
        is_deeply(secs($r)->{'c-design-plan'}, ['open', 200], "$other: task time only");
        is($r->{unattributed}, 100, "$other: in-window other-branch time is unattributed");
    }
};

subtest 'TC-6/TC-7: boundary split; pre-first-boundary; pre-branch not counted' => sub {
    my ($p) = tree('main:1' => [ att(-100, branch => 'main'), att(-50, branch => 'main'),
                                 map { att($_) } 0, 100, 200, 250, 300 ]);
    my $r = run_measure($p, boundaries => [[200, 0], [250, 1]]);
    my $s = secs($r);
    is_deeply($s->{'a-task-plan'}, ['hours', 200], 'time before the first boundary goes to its phase');
    is_deeply($s->{'b-requirements-plan'}, ['hours', 50], 'split at the boundary');
    is_deeply($s->{'c-design-plan'}, ['open', 50], 'the rest to the open phase');
    is($r->{unattributed}, 0, 'conversation before the branch is outside the window');
    is($r->{total}, 300, 'and not counted');
};

subtest 'TC-8: renamed branch counts; detached HEAD unattributed; nothing dropped' => sub {
    my ($p) = tree('main:1' => [ att(0, branch => 'chore/280-first'), att(100, branch => 'chore/280-first'),
                                 att(200, branch => 'HEAD'), att(260), att(400) ],
                   'main:2' => [ att(0, branch => 'main'), att(30, branch => 'main') ]);
    my $r = run_measure($p);
    is_deeply(secs($r)->{'c-design-plan'}, ['open', 340], 'both branch names count as task time');
    is($r->{unattributed}, 60, 'detached HEAD inside the window is unattributed');
    is($r->{counts}{files}, 1, 'a file with no task marker is not read');
    my $sum = $r->{unattributed};
    $sum += $_->{seconds} for @{ $r->{phases} };
    is($sum, $r->{total}, 'phases plus unattributed equal the total');
    is($r->{total}, 400, 'which is all in-window activity');
};

subtest 'TC-9: open phase rules' => sub {
    my ($p) = tree('main:1' => [ map { att($_) } 0, 100, 300 ]);
    my $r = run_measure($p, boundaries => [[100, 0]],
        phases => [ map { { name => $_->[0], status => $_->[1] } }
                    ['a', 'Finished'], ['b', 'In Progress'], ['c', 'Backlog'] ]);
    is_deeply(secs($r)->{b}, ['open', 200], 'next non-terminal phase; ends at last activity');

    $r = run_measure($p, boundaries => [],
        phases => [ { name => 'a', status => 'Backlog' }, { name => 'b', status => 'Backlog' } ]);
    is_deeply(secs($r)->{a}, ['open', 300], 'zero boundaries: the first non-terminal phase, open');

    $r = run_measure($p, boundaries => [[100, 2]],
        phases => [ map { { name => $_->[0], status => $_->[1] } }
                    ['a', 'Finished'], ['b', 'In Progress'], ['c', 'Finished'], ['d', 'Backlog'] ]);
    is_deeply(secs($r)->{d}, ['open', 200], 'an earlier phase left In Progress is not picked');
    is(secs($r)->{b}[0], 'n/a', 'and reads n/a');

    $r = run_measure($p, boundaries => [[100, 1]],
        phases => [ { name => 'a', status => 'Finished' }, { name => 'b', status => 'Finished' } ]);
    is($r->{unattributed}, 200, 'all terminal: time after the last boundary is unattributed');
};

subtest 'TC-10: unmeasured and n/a' => sub {
    my ($p) = tree('main:1' => [ map { att($_) } 0, 100 ]);
    my $r = run_measure($p, boundaries => [[100, 1]],
        phases => [ map { { name => $_->[0], status => $_->[1] } }
                    ['a', 'Finished'], ['b', 'Finished'], ['c', 'Skipped'], ['d', 'Backlog'] ]);
    my $s = secs($r);
    is_deeply($s->{a}, ['unmeasured', 0], 'a finished phase with no activity is unmeasured');
    is_deeply($s->{b}, ['hours', 100], 'b measured');
    is($s->{c}[0], 'n/a', 'Skipped is n/a');
    is($s->{d}[0], 'open', 'd open');

    my $empty = tempdir(CLEANUP => 1);
    $r = run_measure($empty, boundaries => [[100, 0], [200, 1]]);
    $s = secs($r);
    is_deeply([map { $s->{$_}[0] } qw(a-task-plan b-requirements-plan)], [qw(unmeasured unmeasured)],
              'empty projects tree: checkpointed phases unmeasured, not 0 hours');
    is_deeply([$r->{total}, $r->{unattributed}], [undef, undef], 'and the totals are undef, not 0');
    ($p) = tree('main:1' => [ att(0, branch => 'main'), att(9, branch => 'main') ]);
    $r = run_measure($p, boundaries => [[100, 0]]);
    is(secs($r)->{'a-task-plan'}[0], 'unmeasured', 'no transcript of this task: unmeasured');
};

subtest 'TC-10: global "no recognised entry kinds"' => sub {
    my $only_ignored = [ { type => 'mode', gitBranch => $BR }, { type => 'ai-title', text => "/280-" } ];
    my ($p) = tree('main:1' => $only_ignored, 'main:2' => $only_ignored);
    like(eval { run_measure($p); '' } // $@, qr/\Ashape change: no recognised entry kinds\n\z/,
         'every file only ignored kinds: refusal');
    ($p) = tree('main:1' => $only_ignored, 'main:2' => [ att(0), att(10) ]);
    ok(eval { run_measure($p); 1 }, 'one such file among normal files: the run succeeds');
};

subtest 'pre-filters and baseline' => sub {
    my ($p, $dir) = tree('main:1' => [ att(0), att(10) ]);
    my $file = "$dir/" . uuid(1) . '.jsonl';
    utime $T0 - 1000, $T0 - 1000, $file;
    my $r = run_measure($p, baseline => $T0 - 10);
    is($r->{counts}{files}, 0, 'a file last written before the baseline is skipped');
    $r = run_measure($p, baseline => undef);
    is($r->{counts}{files}, 1, 'no baseline: the mtime pre-filter is off');
};

subtest 'NFR4: symlinks, FIFOs and vanished files are not read' => sub {
    my ($p, $dir) = tree('main:1' => [ att(0), att(10) ]);
    my $outside = tempdir(CLEANUP => 1);
    make_path("$outside/subagents");
    write_jsonl("$outside/subagents/agent-ff.jsonl", att(0), att(500));

    symlink($outside, "$dir/" . uuid(2)) or die "symlink: $!";
    make_path("$dir/" . uuid(3));
    symlink("$outside/subagents", "$dir/" . uuid(3) . '/subagents') or die "symlink: $!";
    make_path("$dir/" . uuid(4) . '/subagents');
    POSIX::mkfifo("$dir/" . uuid(4) . '/subagents/agent-ee.jsonl', 0600) or die "mkfifo: $!";
    symlink("$outside/subagents/agent-ff.jsonl", "$dir/" . uuid(5) . '.jsonl') or die "symlink: $!";

    my $r;
    local $SIG{ALRM} = sub { die "blocked\n" };
    alarm 10;
    my $ok = eval { $r = run_measure($p); 1 };
    alarm 0;
    ok($ok, 'the run completes (a FIFO does not block)') or diag $@;
    is_deeply(secs($r)->{'c-design-plan'}, ['open', 10], 'only the real file is measured');
    is($r->{counts}{unreadable}, 2, 'the FIFO and the symlinked file count unreadable');

    my $c = ctx();
    is(read_entries({ path => "$dir/gone.jsonl", name => 'gone.jsonl', subagent => 0 }, $c), undef,
       'a file removed after listing');
    is($c->{counts}{unreadable}, 1, 'counts unreadable');

    my ($files) = list_transcripts($dir);
    is_deeply([map { $_->{name} } @$files], [ uuid(1) . '.jsonl', 'agent-ee.jsonl', uuid(5) . '.jsonl' ],
              'listing: symlinked directories are not descended');
};

subtest 'TC-4: determinism' => sub {
    my %files = ('main:1' => [ att(0), att(10, branch => 'main'), att(10), att(20) ],
                 'main:2' => [ asst(5), asst(15, stop => 'end_turn') ],
                 'sub:1:a1' => [ asst(3), asst(12, stop => 'end_turn') ]);
    my ($p1) = tree(%files);
    my ($p2) = tree(%files, -order => [ reverse sort keys %files ]);
    is_deeply(run_measure($p2), run_measure($p1), 'reverse creation order: the same report');
    is_deeply(run_measure($p1), run_measure($p1), 'two runs: the same report');

    my %bad = ('main:1' => [ { %{ att(0) }, cwd => 1 } ], 'main:2' => [ { %{ att(0) }, cwd => 1 } ]);
    my ($q1) = tree(%bad);
    my ($q2) = tree(%bad, -order => [ reverse sort keys %bad ]);
    my ($e1, $e2) = map { eval { run_measure($_); '' } // $@ } $q1, $q2;
    like($e1, qr/\Q${\ uuid(1)}\E/, 'the first shape change names the first file by name');
    is($e2, $e1, 'whatever the readdir order');
};

subtest 'project directory selection' => sub {
    my ($p, $dir) = tree('main:1' => [ att(0), att(10) ]);
    my $wt = "$dir-claude-worktrees-x";
    make_path($wt);
    write_jsonl("$wt/" . uuid(7) . '.jsonl', att(100), att(130));
    my $sib = "$p/" . encode_project_dir('/r/repo-old');
    make_path($sib);
    write_jsonl("$sib/" . uuid(8) . '.jsonl', att(1000, cwd => '/r/repo-old'), att(1100, cwd => '/r/repo-old'),
                { %{ att(1200, cwd => '/r/repo-old') }, gitBranch => 42, timestamp => 'garbage' });
    my $other = "$p/" . encode_project_dir('/r/repository');
    make_path($other);
    write_jsonl("$other/" . uuid(9) . '.jsonl', att(2000), att(2100));
    my $r = run_measure($p);
    is_deeply(secs($r)->{'c-design-plan'}, ['open', 40], 'worktree directories under the root are read; others not');
    is($r->{counts}{cwd_excluded}, 3,
       'a prefix-sharing sibling is read, its entries excluded, and its shape never refuses the run');
    is($r->{counts}{files}, 3, 'a directory outside the prefix is not read');
    is(encode_project_dir('/r/rustc-1.85.0_src'), '-r-rustc-1-85-0-src', 'encoding');
};

is_deeply(\@WARNINGS, [], "no warnings raised");

done_testing;
