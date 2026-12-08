#!/usr/bin/env perl
#
# checkpoint-commit-attribution.t - cwf-checkpoint-commit's --co-developed-by
# trailer and its 72-column why-text wrap (CWF Task 294, D1).
#
# The helper used to hard-code its own model into every checkpoint's trailer, so
# the attribution went stale the day the model changed. The caller now names
# itself, and the value is validated before any side effect: a refused run must
# leave the wf Status, the task stack and HEAD exactly as they were.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(run_cmd read_file write_file);
CWFTest::Fixtures::tap_utf8();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-checkpoint-commit";
my $TP     = 'implementation-guide/294-bugfix-demo';
my $ATTR   = 'Test Model test-model';

sub git_ok { my ($d, @a) = @_; (run_cmd({ chdir => $d }, 'git', @a))[0] == 0 or die "git @a failed" }
sub git_out { my ($d, @a) = @_; return (run_cmd({ chdir => $d }, 'git', @a))[1] }

# One task at phase f, with a terminal review state and a task stack naming it.
sub fixture {
    my $repo = tempdir(CLEANUP => 1) . '/repo';
    my $task = "$repo/$TP";
    make_path($task);
    git_ok($repo, 'init', '-q', '--initial-branch=main');
    git_ok($repo, 'config', 'user.email', 'test@example.com');
    git_ok($repo, 'config', 'user.name',  'Test');
    write_file("$repo/implementation-guide/cwf-project.json",
               qq({ "versioning": { "major_minor": "v1.0" } }\n));
    write_file("$task/a-task-plan.md",
               "# Plan\n\n## Task Reference\n- **Branch**: bugfix/294-demo\n"
             . "- **Template Version**: 2.1\n\n## Status\n**Status**: Finished\n");
    write_file("$task/f-implementation-exec.md",
               "# Exec\n\n## Task Reference\n- **Template Version**: 2.1\n"
             . "- **Reviewers launched**: security\n\n"
             . "## Security Review\n\n**State**: no findings\n\n"
             . "## Status\n**Status**: Testing\n");
    git_ok($repo, 'add', '-A');
    git_ok($repo, 'commit', '-q', '-m', 'seed');
    write_file("$repo/.cwf/task-stack", "294-bugfix-demo\n");
    return $repo;
}

# Arguments are encoded here: exec passes a string's internal bytes, and a
# non-ASCII why must reach the helper as UTF-8 for its -CA decode.
sub run_helper {
    my ($repo, @args) = @_;
    return run_cmd({ chdir => $repo }, $HELPER, map { CWF::IO::encode_text($_) } @args);
}

sub state_of {
    my ($repo) = @_;
    return join "\0", read_file("$repo/$TP/f-implementation-exec.md"),
                      read_file("$repo/.cwf/task-stack") // '', git_out($repo, 'rev-parse', 'HEAD');
}

sub head_msg { my ($repo) = @_; return git_out($repo, 'log', '-1', '--format=%B') }

# The message body: everything between the subject and the trailer paragraph.
sub body_of { my ($msg) = @_; $msg =~ s/\A[^\n]*\n\n//; $msg =~ s/\n\nCo-developed-by: [^\n]*\n*\z//; return $msg }

subtest 'TC-A1: a valid attribution is the sole final paragraph' => sub {
    my $repo = fixture();
    my ($rc, undef, $err) = run_helper($repo, $TP, 'f', 'why', "--co-developed-by=$ATTR");
    is($rc, 0, 'exit 0') or diag $err;
    my $msg = head_msg($repo);
    like($msg, qr/\n\nCo-developed-by: \Q$ATTR\E\n*\z/, 'the trailer closes the message');
    my @paras = split /\n\n/, $msg =~ s/\n+\z//r;
    is($paras[-1], "Co-developed-by: $ATTR", 'and is the only line of the final paragraph');
    unlike($msg, qr/Co-Authored-By|Signed-off-by/i, 'no other attribution');
};

subtest '318 FR11: an unread State line is warned of by file and line, never echoed' => sub {
    my $repo = fixture();
    my $f = "$repo/$TP/f-implementation-exec.md";
    my $t = read_file($f);
    write_file($f, $t =~ s/(## Status)/## Robustness Review\n\n**state** SECRET-TEXT\n\n$1/r);
    git_ok($repo, 'add', '-A');
    git_ok($repo, 'commit', '-q', '-m', 'unread line');
    my ($rc, undef, $err) = run_helper($repo, $TP, 'f', 'why', "--co-developed-by=$ATTR");
    like($err, qr/state line not read: \S*f-implementation-exec\.md:\d+ \(malformed\) — /, 'named by file, line and class');
    unlike($err, qr/SECRET-TEXT/, 'and the line\'s text is never echoed');
};

subtest 'TC-A1b: real model-id shapes are accepted' => sub {
    for my $id ('Claude Opus 4.8 claude-opus-4-8[1m]', 'Claude Sonnet 4.5 claude-sonnet-4-5@20250929') {
        my $repo = fixture();
        my ($rc, undef, $err) = run_helper($repo, $TP, 'f', 'why', "--co-developed-by=$id");
        is($rc, 0, "accepted: $id") or diag $err;
        like(head_msg($repo), qr/\n\nCo-developed-by: \Q$id\E\n*\z/, 'verbatim in the trailer');
    }
};

subtest 'TC-A2: the option may precede the positionals, spaced or with =' => sub {
    for my $argv (["--co-developed-by=$ATTR", $TP, 'f', 'why'],
                  ['--co-developed-by', $ATTR, $TP, 'f', 'why']) {
        my $repo = fixture();
        my ($rc, undef, $err) = run_helper($repo, @$argv);
        is($rc, 0, "exit 0: $argv->[0]") or diag $err;
        like(head_msg($repo), qr/\n\nCo-developed-by: \Q$ATTR\E\n*\z/, 'same trailer');
    }
};

subtest 'TC-A3: every refusal exits 1 and changes nothing' => sub {
    my @cases = (
        ['option missing',          [$TP, 'f', 'why'],                                   qr/co-developed-by/],
        ['trailing LF',             [$TP, 'f', 'why', "--co-developed-by=$ATTR\n"],      qr/co-developed-by/],
        ['CR',                      [$TP, 'f', 'why', "--co-developed-by=Test\rModel x"], qr/co-developed-by/],
        ['email shape',             [$TP, 'f', 'why', '--co-developed-by=Claude <noreply@anthropic.com>'], qr/co-developed-by/],
        ['dollar',                  [$TP, 'f', 'why', '--co-developed-by=Model $x y'],   qr/co-developed-by/],
        ['quote',                   [$TP, 'f', 'why', "--co-developed-by=Mo'del x"],     qr/co-developed-by/],
        ['no id token',             [$TP, 'f', 'why', '--co-developed-by=Model'],        qr/co-developed-by/],
        ['double space',            [$TP, 'f', 'why', '--co-developed-by=Model  x'],     qr/co-developed-by/],
        ['101 characters',          [$TP, 'f', 'why', '--co-developed-by=' . ('M' x 90) . ' ' . ('x' x 10)], qr/co-developed-by/],
        ['empty',                   [$TP, 'f', 'why', '--co-developed-by='],             qr/co-developed-by/],
        ['misspelt option',         [$TP, 'f', 'why', '--codeveloped-by=X y'],           qr/codeveloped-by/],
        ['no abbreviation',         [$TP, 'f', 'why', '--co-developed-by-x=X y'],        qr/co-developed-by-x/],
        ['two positionals',         [$TP, 'f', "--co-developed-by=$ATTR"],               qr/Usage: .*co-developed-by/],
    );
    for my $c (@cases) {
        my ($name, $argv, $names) = @$c;
        my $repo = fixture();
        my $before = state_of($repo);
        my ($rc, undef, $err) = run_helper($repo, @$argv);
        is($rc, 1, "$name: exit 1");
        like($err, $names, "$name: names the option") or diag $err;
        is(state_of($repo), $before, "$name: Status, task stack and HEAD unchanged");
    }
};

subtest 'TC-A4: a why-text that starts with a dash is still a positional' => sub {
    my $repo = fixture();
    my ($rc, undef, $err) = run_helper($repo, $TP, 'f', "- bullet one\n- bullet two", "--co-developed-by=$ATTR");
    is($rc, 0, 'exit 0') or diag $err;
    is(body_of(head_msg($repo)), "- bullet one\n- bullet two", 'both bullets kept');
};

subtest 'TC-A5: -- ends the options' => sub {
    my $repo = fixture();
    my ($rc, undef, $err) = run_helper($repo, "--co-developed-by=$ATTR", '--', $TP, 'f', '--odd why');
    is($rc, 0, 'exit 0') or diag $err;
    is(body_of(head_msg($repo)), '--odd why', 'the why is kept');
};

subtest 'TC-A6: the why-text is wrapped at 72 characters' => sub {
    my $url = 'https://example.com/' . ('p' x 60);
    my %cases = (
        'a prose'     => join(' ', ('word') x 40),
        'b paragraphs' => "first paragraph\n\nsecond paragraph",
        # `café —` ends at column 71 in characters but 74 in bytes.
        'c non-ASCII' => ('x' x 64) . ' café — ' . join(' ', ('é—') x 20),
        'd indented URL' => "    $url",
        'e double space' => ('a' x 71) . '  ' . ('b' x 10),
        'f trailing blanks' => "why\n\n\n",
        'g forged trailer' => "why\nSigned-off-by: X <x\@y>",
    );
    for my $name (sort keys %cases) {
        my $repo = fixture();
        my ($rc, undef, $err) = run_helper($repo, $TP, 'f', $cases{$name}, "--co-developed-by=$ATTR");
        is($rc, 0, "$name: exit 0") or diag $err;
        my $msg  = head_msg($repo);
        my $body = body_of($msg);
        for my $line (split /\n/, $body) {
            ok(length $line <= 72 || $line !~ /\S \S/, "$name: line within 72 or one token")
                or diag "[$line]";
            unlike($line, qr/\s\z/, "$name: no trailing whitespace");
        }
        if ($name =~ /\Aa/) { cmp_ok(scalar(split /\n/, $body), '>', 1, 'a: wrapped into several lines') }
        if ($name =~ /\Ab/) { like($body, qr/first paragraph\n\nsecond paragraph/, 'b: blank line kept') }
        if ($name =~ /\Ac/) { like($body, qr/café —/, 'c: characters, not bytes') }
        if ($name =~ /\Ad/) { is($body, "    $url", 'd: one line, no blank piece') }
        if ($name =~ /\Ae/) { is($body, ('a' x 71) . "\n" . ('b' x 10), 'e: the space run is consumed') }
        if ($name =~ /\Af/) { like($msg, qr/\Awhy\n\nCo-developed-by:|\n\nwhy\n\nCo-developed-by:/, 'f: one blank line before the trailer') }
        if ($name =~ /\Ag/) {
            my (undef, $tr) = run_cmd({ chdir => $repo, stdin => $msg },
                                      'git', 'interpret-trailers', '--parse');
            is($tr, "Co-developed-by: $ATTR\n", 'g: only the real trailer parses');
        }
    }
};

subtest 'TC-A8: a non-UTF-8 locale neither double-encodes nor counts bytes' => sub {
    my $repo = fixture();
    local $ENV{LC_ALL} = 'C';
    my ($rc, undef, $err) = run_helper($repo, $TP, 'f', ('x' x 64) . ' café — y', "--co-developed-by=$ATTR");
    is($rc, 0, 'exit 0') or diag $err;
    is(body_of(head_msg($repo)), ('x' x 64) . " café —\ny", 'é once, wrapped by characters');
};

subtest 'TC-A9: POSIXLY_CORRECT does not stop the option following the positionals' => sub {
    my $repo = fixture();
    local $ENV{POSIXLY_CORRECT} = 1;
    my ($rc, undef, $err) = run_helper($repo, $TP, 'f', 'why', "--co-developed-by=$ATTR");
    is($rc, 0, 'exit 0') or diag $err;
};

subtest 'TC-A7: no shipped commit text names a model or uses Co-Authored-By' => sub {
    my $root = "$FindBin::Bin/..";
    my $ls = (run_cmd({ chdir => $root }, 'git', 'ls-files', '-z', '--', '.cwf', '.claude/skills', '.claude/agents'))[1];
    my @hits;
    for my $f (split /\0/, $ls) {
        next unless -f "$root/$f";
        my $text = read_file("$root/$f") // next;
        my $n = 0;
        for my $line (split /\n/, $text) {
            $n++;
            push @hits, "$f:$n" if $line =~ /Co-Authored-By:/i
                                || $line =~ /Co-developed-by:\s*(?:Claude|GPT|Gemini)\b/;
        }
    }
    is_deeply(\@hits, [], 'clean') or diag join "\n", @hits;
};

done_testing();
