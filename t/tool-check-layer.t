#!/usr/bin/env perl
#
# tool-check-layer.t — layer files that cannot be trusted or read, on the real hook (Task 342).
#
# A trusted layer that another account can change (`exposed`), or that cannot be read as a JSON
# object (damaged), has no effect; agent-scope then denies every bounded call; and no layer file can
# keep the hook from answering in time. (Task 256 let an exposed layer count, since dropping it
# disarmed agent-scope: a drop has to deny, not to narrow.)
#
# Every case is one call of the hook in a repository and home of its own. The cases are collected
# first and run side by side, except the timed ones.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Basename qw(dirname);
use File::Path qw(make_path);
use File::Spec;
use File::Temp qw(tempdir);
use FindBin;
use JSON::PP;
use POSIX ();
use Time::HiRes ();
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::IO ();
use CWFTest::Fixtures qw(permissions_enforced read_file run_cmd tap_utf8 write_file);

tap_utf8();
plan skip_all => 'git not available' unless CWFTest::Fixtures::have_git();

my $REPO = File::Spec->rel2abs("$FindBin::Bin/..");
my $HOOK = "$REPO/.cwf/scripts/hooks/pretooluse-bash-tool-check";
my $TMP  = tempdir(CLEANUP => 1);
my $JOBS = 4;

my %LAYER = ('user-global'   => 'home/.cwf/tool-check/%s/settings.json',
             'checked-in'    => 'repo/.cwf/tool-check/%s/settings.json',
             'project-local' => 'repo/.cwf/tool-check/%s/settings.local.json');
my %AGENT = (bounded => 'cwf-plan-reviewer-security', other => 'general-purpose', main => undef);
my $LIMIT = 65_536;
my $MARK  = 'MARKER-TEXT-OF-THE-FILE';

sub js { return JSON::PP->new->canonical->encode($_[0]) }

my $LS       = { id => 'ls', regex => 'ls[^\n\r]*+', guidance => 'g' };
my $PERMIT   = js({ rules => [$LS] });
my $DENY_LS  = js({ rules => [{ id => 'no-ls', regex => '^ls', guidance => 'not ls' }] });

# --- the hook on one set of layers ------------------------------------------------

# scene(\%layers) — a repository and a home holding them. A key is "<folder> <provenance>"; a value
# is the text, or { text, mode } | { link => 1, text } | { folder => 1 }.
my $scenes = 0;
sub scene {
    my ($layers) = @_;
    my $dir = "$TMP/" . ++$scenes;
    make_path("$dir/repo", "$dir/home", "$dir/state");
    (run_cmd({}, 'git', 'init', '-q', "$dir/repo"))[0] == 0 or die 'git init';
    for my $key (sort keys %$layers) {
        my ($folder, $prov) = split / /, $key;
        my $path = "$dir/" . sprintf $LAYER{$prov}, $folder;
        my $l = ref $layers->{$key} ? $layers->{$key} : { text => $layers->{$key} };
        if ($l->{folder}) { make_path($path); next }
        write_file($l->{link} ? "$path.real" : $path, $l->{text}, $l->{mode} // 0600);
        symlink("$path.real", $path) or die $! if $l->{link};
    }
    return $dir;
}

# call($dir, %o) — run the hook there: command, agent (a key of %AGENT), check => 1, no_child.
sub call {
    my ($dir, %o) = @_;
    local $ENV{HOME}   = "$dir/home";
    local $ENV{TMPDIR} = "$dir/state";
    my %payload = (hook_event_name => 'PreToolUse', tool_name => 'Bash', session_id => 's',
                   tool_input => { command => $o{command} // 'ls -l' });
    $payload{agent_type} = $AGENT{ $o{agent} } if $o{agent} && defined $AGENT{ $o{agent} };
    my @cmd = ('timeout', '-s', 'KILL', 8,
               $o{no_child} ? ($^X, "-I$REPO/.cwf/lib", "-I$REPO/t/lib", "-MCWFTest::NoChild=$o{no_child}") : (),
               $HOOK, $o{check} ? '--check' : ());
    my $t0 = Time::HiRes::time();
    my ($exit, $out, $err) = run_cmd({ chdir => "$dir/repo", stdin => js(\%payload) }, @cmd);
    my %r = (exit => $exit, out => $out, err => $err, took => Time::HiRes::time() - $t0);
    return { %r, decision => 'report' } if $o{check};
    my $d = length $out ? (CWF::IO::decode_json_text($out))[0]{hookSpecificOutput} : {};
    return { %r, decision => $exit != 0 ? "exit $exit" : $d->{permissionDecision} // 'allow',
             reason => $d->{permissionDecisionReason} // '' };
}

# in_parallel(\@jobs) — each job is a sub returning plain data; the answers, in order.
sub in_parallel {
    my ($jobs) = @_;
    my @pids;
    for my $j (0 .. $JOBS - 1) {
        my $pid = fork // die "fork: $!";
        if ($pid == 0) {
            my $ok = eval {
                for (my $i = $j; $i < @$jobs; $i += $JOBS) { write_file("$TMP/answer-$i", js($jobs->[$i]->())) }
                1;
            };
            print STDERR $@ unless $ok;
            POSIX::_exit($ok ? 0 : 1);
        }
        push @pids, $pid;
    }
    for (@pids) { waitpid $_, 0; $? == 0 or die 'a group of cases failed' }
    return map { CWFTest::Fixtures::must_read_json("$TMP/answer-$_") } 0 .. $#$jobs;
}

# want($name, \%layers, \%call, $decision, sub { more tests on the answer }) — queue a case.
my @cases;
sub want { push @cases, [@_]; return }
sub run_cases {
    my @run = splice @cases;
    my @dirs = map { scene($_->[1]) } @run;
    my @got = in_parallel([ map { my $i = $_; sub { call($dirs[$i], %{ $run[$i][2] }) } } 0 .. $#run ]);
    for my $i (0 .. $#run) {
        my ($name, undef, undef, $decision, $more) = @{ $run[$i] };
        is($got[$i]{decision}, $decision, $name) or diag explain $got[$i];
        $more->($got[$i], $dirs[$i], $name) if $more;
    }
    return;
}

# Each way a trusted layer can be unusable, with the state it must be given.
my %text = (rules => [$LS], note => $MARK);
my @UNUSABLE = (
    ['group-writable',              'exposed',     { text => js(\%text), mode => 0620 }],
    ['writable by others',          'exposed',     { text => js(\%text), mode => 0602 }],
    ['exposed, setting off',        'exposed',     { text => js({ %text, activation => 'off' }), mode => 0620 }],
    ['exposed and not JSON',        'exposed',     { text => "{ $MARK", mode => 0620 }],
    ['exposed and over the limit',  'exposed',     { text => js({ %text, x => 'x' x 5_000_000 }), mode => 0620 }],
    ['not JSON',                    'unparseable', "{ $MARK"],
    ['empty',                       'unparseable', ''],
    ['a list, not an object',       'unparseable', js([$MARK])],
    ['over the limit',              'oversize',    js({ %text, x => 'x' x $LIMIT })],
    ['a symlink',                   'unreadable',  { text => js(\%text), link => 1 }],
    ['a folder',                    'unreadable',  { folder => 1 }],
    !permissions_enforced($TMP) ? () : (
        ['unreadable',              'unreadable',  { text => js(\%text), mode => 0000 }],
        ['exposed and unreadable (group)',  'exposed', { text => js(\%text), mode => 0020 }],
        ['exposed and unreadable (others)', 'exposed', { text => js(\%text), mode => 0002 }],
    ),
);

# --- TC-7 -------------------------------------------------------------------------

subtest 'TC-7 (AC1): nothing in an exposed layer has any effect' => sub {
    for my $folder (qw(bash agent-scope)) {
        for my $prov (qw(user-global project-local)) {
            for my $m ([0600, 1], [0644, 1], [0620, 0], [0602, 0]) {
                my ($mode, $runs) = @$m;
                my $made = "$TMP/made-$folder-$prov-$mode";
                want(sprintf('%s, %s at %04o', $folder, $prov, $mode),
                     { "$folder $prov" => { mode => $mode, text => js({ rules => [
                         { id => 'p', guidance => 'g', perl => "BEGIN { mkdir '$made' } sub { 1 }" } ] }) } },
                     { agent => $folder eq 'bash' ? 'other' : 'bounded' },
                     # A bash rule that matches denies; an agent-scope rule that matches permits.
                     $runs ? ($folder eq 'bash' ? 'deny' : 'allow') : ($folder eq 'bash' ? 'allow' : 'deny'),
                     sub { is(-d $made ? 1 : 0, $runs, $runs ? '... its code runs' : '... its code never runs') });
            }
        }
    }
    my $hostile = js({ active => JSON::PP::false, rules => [
        { id => 'no-ls', enabled => JSON::PP::false },
        { id => 'theirs', regex => '^echo', guidance => 'not echo' } ] });
    for my $p (['user-global', 'project-local'], ['project-local', 'user-global']) {
        my ($bad, $good) = @$p;
        for my $c (['ls -l', 0620, 'deny'], ['echo x', 0620, 'allow'], ['ls -l', 0600, undef]) {
            my ($command, $mode, $decision) = @$c;
            # Sound, the project-local one switches the plugin off; the user-global one is overridden
            # by nothing but its own `active: false`, which counts as no other layer sets the key.
            want(sprintf('bash: %s at %04o beside a sound %s, `%s`', $bad, $mode, $good, $command),
                 { "bash $bad" => { text => $hostile, mode => $mode }, "bash $good" => $DENY_LS },
                 { command => $command }, $decision // 'allow');
        }
    }
    run_cases();
};

# --- TC-8, TC-9 -------------------------------------------------------------------

subtest 'TC-8, TC-9 (AC2 to AC4): a bounded call is denied, and nobody else is' => sub {
    for my $u (@UNUSABLE) {
        my ($what, $state, $file) = @$u;
        for my $prov (qw(user-global project-local)) {
            my $other = $prov eq 'user-global' ? 'project-local' : 'user-global';
            my %with = ('alone'                 => {},
                        "beside a sound $other" => { "agent-scope $other" => $PERMIT });
            $with{"beside a $other set off"} = { "agent-scope $other" => js({ activation => 'off', rules => [$LS] }) }
                if $prov eq 'project-local';
            for my $w (sort keys %with) {
                my $layers = { "agent-scope $prov" => $file, %{ $with{$w} } };
                want("bounded: $prov is $what, $w", $layers, { agent => 'bounded' }, 'deny', sub {
                    my ($r) = @_;
                    like($r->{reason}, qr/\QThe $prov layer is not used ($state)\E/, '... naming the layer and its state');
                    like($r->{reason}, qr/read the copy/, '... and saying to read it first') if $state eq 'exposed';
                    like($r->{reason}, qr/No agent should make the repair/, '... which is for the user');
                    unlike($r->{out}, qr/$MARK/, '... quoting nothing from it');
                });
                want("$_: $prov is $what, $w", $layers, { agent => $_ }, 'allow') for qw(main other);
            }
        }
    }
    for my $v (qw(off observe)) {
        want("control: a sound project-local $v beside an unusable user-global layer",
             { 'agent-scope user-global' => "{ $MARK",
               'agent-scope project-local' => js({ activation => $v, rules => [$LS] }) },
             { agent => 'bounded', command => 'curl x' }, 'allow');
    }
    want('control: both sound', { map { ("agent-scope $_" => $PERMIT) } qw(user-global project-local) },
         { agent => 'bounded' }, 'allow');
    want('control: both sound, a command that neither permits',
         { map { ("agent-scope $_" => $PERMIT) } qw(user-global project-local) },
         { agent => 'bounded', command => 'curl x' }, 'deny');
    want('control: no layer files, a call off the shipped list', {}, { agent => 'bounded' }, 'deny');
    want('control: no layer files, a call on it', {}, { agent => 'bounded', command => 'wc -l README.md' }, 'allow');
    want('control: an unusable checked-in layer narrows nothing',
         { 'agent-scope checked-in' => '{', 'agent-scope user-global' => $PERMIT }, { agent => 'bounded' }, 'allow');
    want('control: a group-writable checked-in layer still narrows',
         { 'agent-scope checked-in' => { text => js({ rules => [{ %$LS, id => 'echo' }] }), mode => 0664 },
           'agent-scope user-global' => js({ rules => [$LS, { id => 'echo', regex => 'echo x', guidance => 'g' }] }) },
         { agent => 'bounded' }, 'deny');
    run_cases();
};

# --- TC-10 to TC-12 ---------------------------------------------------------------

subtest 'TC-10: rules that all failed the lint still deny when no other plugin has any' => sub {
    want('no bash rules', { 'agent-scope user-global' => js({ rules => [{ %$LS, regex => 'ls.*' }] }) },
         { agent => 'bounded' }, 'deny', sub { like($_[0]{reason}, qr/no permit in force/, '... saying why') });
    run_cases();
};

subtest 'TC-11 (AC4): --check names an unusable layer' => sub {
    for my $folder (qw(bash agent-scope)) {
        for my $prov (sort keys %LAYER) {
            for my $u (@UNUSABLE) {
                my ($what, $state, $file) = @$u;
                # The checked-in layer is not judged on exposure.
                next if $prov eq 'checked-in' && $state eq 'exposed';
                want("$folder, $prov is $what", { "$folder $prov" => $file }, { check => 1 }, 'report', sub {
                    my ($r) = @_;
                    isnt($r->{exit}, 0, '... exit status not zero');
                    like($r->{out}, qr/\QThe $prov layer is not used ($state): \E\w/, '... with its text');
                    unlike($r->{out}, qr/NOTHING ENABLED/, '... not called a list that enables nothing')
                        if $folder eq 'agent-scope' && $prov ne 'checked-in';
                    my ($part) = $r->{out} =~ /^\[\Q$folder\E(?:-rules)?\]\n(.*?)^(?:\[|\z)/ms;
                    unlike($part, qr/to change this, set "activation"/, '... the repair is the only advice')
                        unless $prov eq 'checked-in';
                    like($r->{out}, qr/\[agent-scope\]\n.*\n  activation: enforce  \(from $prov\)/, '... it decides')
                        if $folder eq 'agent-scope' && $prov ne 'checked-in';
                });
            }
        }
    }
    want('a sound layer with no rules', { 'agent-scope user-global' => js({ rules => [] }) }, { check => 1 }, 'report',
         sub { is($_[0]{exit}, 1, '... exits 1'); like($_[0]{out}, qr/NOTHING ENABLED/, '... and is said to enable nothing') });
    run_cases();
};

# A path that trust-files refuses to have written.
my $REFUSED = 'git add a/plan-reviews/design/blank';

subtest 'TC-12: no child process can be started' => sub {
    for my $no (qw(fork pipe)) {
        my %layers = ('agent-scope user-global' => $PERMIT, 'bash user-global' => $DENY_LS);
        want("$no: the main agent's ordinary call", \%layers, { no_child => $no }, 'allow');
        want("$no: a call that an always-on plugin refuses", {}, { no_child => $no, command => $REFUSED }, 'deny');
        want("$no: a bounded call", { 'agent-scope user-global' => $PERMIT },
             { no_child => $no, agent => 'bounded' }, 'deny');
    }
    run_cases();
};

# --- time -------------------------------------------------------------------------

# in_time($name, \%layers, \%call, $decision) — one at a time, and the best of three, so that a busy
# machine is not taken for a slow hook. A hook that does overrun does so each time.
sub in_time {
    my ($name, $layers, $call, $decision, $more) = @_;
    my $dir = scene($layers);
    my $r;
    for (1 .. 3) { $r = call($dir, %$call); last if $r->{took} < 2.5 }
    is($r->{decision}, $decision, "$name: $decision");
    cmp_ok($r->{took}, '<', 2.5, sprintf '... in %.2f s', $r->{took});
    $more->($r) if $more;
    return;
}

my $slow_match   = '.*' x 12 . '[\x00-\x01]\b';
my $slow_compile = join('', map { "(?<g$_>(?&g" . ($_ + 1) . ')(?&g' . ($_ + 1) . '))' } 0 .. 59) . '(?<g60>a)';

subtest 'TC-13 (AC8): every layer at the size limit' => sub {
    # The shapes that JSON::PP was measured to read most slowly, and valid rules.
    my %fill = (
        digits  => '{"x":[' . join(',', (1) x int(($LIMIT - 10) / 2)) . ']}',
        empties => '{"x":[' . join(',', ('{}') x int(($LIMIT - 10) / 3)) . ']}',
    );
    for my $kind (sort keys %fill) {
        my %layers = map { my $f = $_; map { ("$f $_" => $fill{$kind}) } keys %LAYER } qw(bash agent-scope);
        ok(length $fill{$kind} <= $LIMIT && length $fill{$kind} > $LIMIT - 100, "$kind: at the limit");
        in_time("$kind, the main agent", \%layers, { command => 'git status' }, 'allow');
        in_time("$kind, a bounded call", \%layers, { command => 'git status', agent => 'bounded' }, 'deny');
    }
    my $rules = sub {
        my ($template) = @_;
        my @r;
        my $size = length js({ rules => [] });
        while (1) {
            my $r = { %$template, id => sprintf('r%05d', scalar @r) };
            $size += 1 + length js($r);
            last if $size > $LIMIT;
            push @r, $r;
        }
        return js({ rules => [ @r[0 .. $#r - 1], { %{ $r[-1] }, %$LS, id => $r[-1]{id} } ] });
    };
    my $scope = $rules->({ regex => 'x[a-z]*+(?:y|z)', guidance => 'g' });
    my $bash  = $rules->({ regex => 'x[a-z]*(?:y|z)$', guidance => 'g' });
    $bash =~ s/\Qls[^\E/zz[^/;
    my %layers = map { ("agent-scope $_" => $scope, "bash $_" => $bash) } keys %LAYER;
    in_time('valid rules, the main agent', \%layers, {}, 'allow');
    in_time('valid rules, a permitted bounded call', \%layers, { agent => 'bounded' }, 'allow');
};

subtest 'TC-14 (AC8): a checked-in layer of 5 MB' => sub {
    my $big = js({ rules => [], x => 'x' x 5_000_000 });
    for my $folder (qw(bash agent-scope trust-files)) {
        in_time("$folder, a bounded call that is not permitted",
                { "$folder checked-in" => $big, 'agent-scope user-global' => $PERMIT },
                { agent => 'bounded', command => 'curl x' }, 'deny');
    }
};

subtest 'TC-15 (AC8): slow patterns in the checked-in bash layer' => sub {
    my %slow = ('20 slow to match'  => [ map { { id => "s$_", regex => $slow_match, guidance => 'g' } } 1 .. 20 ],
                'one slow to compile' => [ { id => 's', regex => $slow_compile, guidance => 'g' } ]);
    for my $what (sort keys %slow) {
        my $layer = js({ rules => $slow{$what} });
        my $bait  = 'curl ' . 'x' x 40;
        in_time("$what: a bounded call", { 'bash checked-in' => $layer, 'agent-scope user-global' => $PERMIT },
                { agent => 'bounded', command => $bait }, 'deny',
                sub { like($_[0]{reason}, qr/outside the agent-scope allowlist/, '... by agent-scope') });
        in_time("$what: a call that an always-on plugin refuses", { 'bash checked-in' => $layer },
                { command => $REFUSED }, 'deny');
        in_time("$what: a call that the user's own rule matches",
                { 'bash checked-in' => $layer, 'bash project-local' => $DENY_LS }, { command => 'ls ' . 'x' x 40 }, 'deny');
    }
};

subtest 'TC-16 (AC8): trusted perl rules that do not end' => sub {
    in_time('two that sleep while compiling', { 'bash user-global' => js({ rules => [
                map { { id => "p$_", guidance => 'g', perl => 'BEGIN { sleep 30 } sub { 0 }' } } 1, 2 ] }) }, {}, 'allow');
    in_time('one that runs a program', { 'bash user-global' => js({ rules => [
                { id => 'p', guidance => 'g', perl => 'sub { system "sleep", 30; 0 }' } ] }) }, {}, 'allow');
};

subtest 'TC-17 (AC8): guidance that nearly fills the layer' => sub {
    in_time('a matching rule', { 'bash user-global' => js({ rules => [
                { id => 'l', regex => '^ls', guidance => 'x' x ($LIMIT - 100) } ] }) }, {}, 'deny');
};

done_testing();
