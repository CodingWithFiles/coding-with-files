#!/usr/bin/env perl
# audit-judge-tools (f- review rounds 2-3, security-1): the allow-list audit of
# judge transcripts, which fails closed. Synthetic transcripts only.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use JSON::PP;
use CWF::IO qw(read_text);
use T304 qw(scratch put run_script rows_of);

my $json = JSON::PP->new->canonical;
my $tdir = scratch();
my ($S1, $S2) = ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222');
my $line = sub { $json->encode({ type => 'assistant', message => { content => [@_] } }) };
my $tool = sub { { type => 'tool_use', name => $_[0], input => $_[1] // {} } };
my $bash = sub { $line->($tool->('Bash', { command => $_[0] })) };
my @writes = ("sed -Ei 's/a/b/' f", 'git -C /r commit -m x', "perl -pi -e 's/a/b/' f", "sh -c 'rm f'",
              "perl -e 'print 1'", 'cat f | sh', 'git -c core.pager=x log', "sed 's/a/b/w out' f");
my %agent = (
    aaa1 => [ $line->($tool->('Read', { file_path => 'x' })), $bash->('grep -n x f'),
              $line->({ type => 'text', text => 'ok' }, { type => 'thinking', thinking => 'hm' }) ],
    bbb1 => [ map { $bash->($_) } @writes ],
    ccc1 => [ $line->($tool->('Write', { file_path => 'x' })) ],
    ddd1 => [ $line->({ type => 'server_tool_use', name => 'web_search' }) ],
    eee1 => [ $bash->('ls'), '{"type":"assistant","message":{"content":[{"type":"tool_u' ],    # cut off
    fff1 => [ $json->encode({ type => 'user', message => { content => 'x' } }) ],              # no entry
);
put('/', "$tdir/$S1/subagents/agent-$_.jsonl", join("\n", @{ $agent{$_} }) . "\n") for keys %agent;
put('/', "$tdir/$S2/subagents/agent-ddd1.jsonl", $line->({ type => 'text', text => 'x' }) . "\n");   # a copy
put('/', "$tdir/maps/clean.tsv", "b1\taaa1\nb2\tbbb1\n");
put('/', "$tdir/maps/bad.tsv", "b3\tccc1\nb4\tddd1\nb5\tabc9\nb6\teee1\nb7\tfff1\nnot a row\n");

my $out = scratch();
my @base = ("--transcripts=$tdir", "--list=$out/list.tsv", "--out=$out");
my ($c, $t) = run_script('audit-judge-tools', @base, "$tdir/maps/clean.tsv");
is $c, 0, 'clean transcripts pass' or diag $t;
like $t, qr/2 agents, 0 missing, 0 duplicated, 0 with no entry; 0 unreadable lines, 0 bad map lines; /, 'totals';
like $t, qr/bash 9, flagged 8/, '... bash counts';
my ($list) = read_text("$out/list.tsv");
my %flag = map { my @c = split /\t/; ($c[3] => $c[2]) } split /\n/, $list;
is $flag{'grep -n x f'}, 'ok', 'a plain read is not flagged';
is $flag{$_}, 'FLAG', "flagged: $_" for @writes;

($c, $t) = run_script('audit-judge-tools', @base, "$tdir/maps/bad.tsv");
is $c, 3, 'anything outside the allow-list, or unreadable, exits 3';
my %r = map { ($_->{batch} => $_) } @{ rows_of("$out/judge-tool-audit.tsv") };
is $r{b3}{tools_other}, 'Write', 'a tool outside the list is named';
is $r{b4}{found}, 'duplicated', 'an agent id in two sessions is not audited from either';
is $r{b5}{found}, 'no', 'a missing transcript is recorded';
is $r{b6}{unreadable}, 1, 'a cut-off line is counted, not skipped';
is $r{b7}{entries}, 0, 'a transcript with no assistant entry is recorded';
is $r{'line-6'}{found}, 'malformed', 'a malformed map line is recorded';
like $t, qr/1 missing, 1 duplicated, 1 with no entry; 1 unreadable lines, 1 bad map lines; other parts 0, other tools 1/,
    'totals';

put('/', "$tdir/maps/odd.tsv", "b8\tabc2\n");
put('/', "$tdir/$S1/subagents/agent-abc2.jsonl", $line->({ type => 'server_tool_use', name => 'x' }) . "\n");
($c) = run_script('audit-judge-tools', @base, "$tdir/maps/odd.tsv");
%r = map { ($_->{batch} => $_) } @{ rows_of("$out/judge-tool-audit.tsv") };
is $c, 3, 'a part type outside the list exits 3';
is $r{b8}{parts_other}, 'server_tool_use', '... and is named';

# Each of these must count as unreadable on its own (best-practice-1, security-4).
my %odd = (
    abc3 => "\xff\xfe not utf-8\n",
    abc4 => $json->encode({ type => 'assistant', message => { content => 'x' } }) . "\n",
    abc5 => $line->($tool->('Bash', { command => ['ls'] })) . "\n",
);
for my $id (sort keys %odd) {
    my $f = "$tdir/$S1/subagents/agent-$id.jsonl";
    open my $fh, '>:raw', $f or die "$f: $!";
    print {$fh} $bash->('ls') . "\n" . $odd{$id};
    close $fh;
    put('/', "$tdir/maps/$id.tsv", "b-$id\t$id\n");
    ($c) = run_script('audit-judge-tools', @base, "$tdir/maps/$id.tsv");
    %r = map { ($_->{batch} => $_) } @{ rows_of("$out/judge-tool-audit.tsv") };
    is $c, 3, "$id: exits 3";
    is $r{"b-$id"}{unreadable}, 1, "$id: counted unreadable";
}

# A control character hides what a listed command does (security-2).
put('/', "$tdir/$S1/subagents/agent-abc6.jsonl", $bash->("rm x\rls") . "\n");
put('/', "$tdir/maps/abc6.tsv", "b9\tabc6\n");
put('/', "$tdir/$S1/subagents/agent-abc7.jsonl", $bash->("ls\e[2K") . "\n");
put('/', "$tdir/maps/abc7.tsv", "b10\tabc7\n");
run_script('audit-judge-tools', @base, "$tdir/maps/abc7.tsv");
($list) = read_text("$out/list.tsv");
like $list, qr/\tFLAG\tls\\x\{1b\}\[2K\n/, 'a control character is flagged and shown escaped';
run_script('audit-judge-tools', @base, "$tdir/maps/abc6.tsv");
($list) = read_text("$out/list.tsv");
like $list, qr/\tFLAG\trm x\\x\{d\}ls\n/, 'a CR cannot hide the start of the command';
for my $cp (0x202e, 0x061c, 0x2028, 0x200b, 0xe0041) {
    put('/', "$tdir/$S1/subagents/agent-abc8.jsonl", $bash->('ls ' . chr($cp) . 'x') . "\n");
    put('/', "$tdir/maps/abc8.tsv", "b11\tabc8\n");
    run_script('audit-judge-tools', @base, "$tdir/maps/abc8.tsv");
    ($list) = read_text("$out/list.tsv");
    my $hex = sprintf '%x', $cp;
    like $list, qr/\tFLAG\tls \\x\{$hex\}x\n/, "U+$hex is flagged and shown escaped";
}
done_testing;
