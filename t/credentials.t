#!/usr/bin/env perl
#
# credentials.t - CWF::Credentials, the credentials taken out of a review report
# (Task 341, e- TC-1 to TC-4). A failure names its sample, never the value.
#
use strict;
use warnings;
use utf8;
use Test::More;
use Time::HiRes ();
use FindBin;
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use CWFTest::Fixtures ();
use CWFTest::CredentialSamples qw(chars tokens key_lines key_markers holds_piece);
use CWF::Credentials qw(redact_credentials removed_kinds);
use CWF::Privacy ();
use CWF::ReportPreserve ();
CWFTest::Fixtures::tap_utf8();

subtest 'TC-1: each token format, wherever it stands' => sub {
    for my $t (tokens()) {
        my ($name, $kind, $prefix, $secret) = @$t;
        my %at = (
            'in prose'          => ["The file holds `", "`, which is live.\n"],
            'in a code fence'   => ["```\nTOKEN=", "\n```\n"],
            'in a summary line' => ["```cwf-review\nstate: findings\nsummary: found ", " in a file\n```\n"],
            'after an escape'   => ['"a\n', '\n"'],
        );
        for my $where (sort keys %at) {
            my ($before, $after) = @{ $at{$where} };
            ok(redact_credentials("$before$prefix$secret$after") eq "$before\[credential removed: $kind]$after",
               "$name, $where");
        }
    }
};

# The private key layouts go through fix_report, which shortens the paths that
# some of them need shortened.
my $LONG_ROOT = '/home/' . 'someone/a/repository/with/quite/a/long/root/path';
my $LOCS = [{ literal => $LONG_ROOT, kind => 'repo' }, { literal => '/home/' . 'someone', kind => 'home' }];

sub cleaned {
    my ($text) = @_;
    my ($out, $why) = CWF::Privacy::fix_report('/', $text, locs => $LOCS, state => { state => 'not-configured' });
    die "fix_report: $why\n" unless defined $out;
    return $out;
}

subtest 'TC-2: each private key layout' => sub {
    my ($B, $E) = key_markers();
    my @k = key_lines();
    my $rest = "\n\n## Findings\n\n1. **Kept**\n\n```cwf-review\nstate: findings\nfindings: 1\n```\n";
    my $prefixed = sub { my ($p, @l) = @_; return join "\n", map { "$p$_" } @l };
    my $n = 9;
    my $numbered = sub { map { '> ' . $n++ . ": +$_" } @_ };
    my $long = "$LONG_ROOT/implementation-guide/" . ('some-long-directory-name/' x 9) . 'r.md:12:';
    my $part = "$LONG_ROOT/" . ('d-name/' x 19) . 'r.md:12:';
    my %layout = (
        'plain'                        => join("\n", $B, @k, $E),
        'no END line'                  => join("\n", $B, @k),
        'no BEGIN line'                => join("\n", @k, $E),
        'one line, escaped newlines'   => '"' . join('\n', $B, @k, $E) . '\n"',
        'escaped newlines, no END'     => '"' . join('\n', $B, @k) . '"',
        'escaped CRLF, no END'         => '"' . join('\r\n', $B, @k) . '\r\n"',
        'CRLF'                         => join("\r\n", $B, @k, $E),
        'spaces for newlines'          => join(' ', $B, @k, $E),
        'middle left out'              => join("\n", $B, @k[0, 1], '...', @k[4 .. 6], $E),
        'start left out'               => join("\n", $B, '[snip]', @k[2 .. 6], $E),
        'PEM headers'                  => join("\n", $B, 'Proc-Type: 4,ENCRYPTED',
                                               'DEK-Info: AES-128-CBC,' . ('0F' x 16), '', @k, $E),
        'PGP headers and checksum'     => join("\n", $B, 'Version: X v2', 'Comment: any text', '', @k, '=aB3d', $E),
        'quoted'                       => $prefixed->('> ', $B, @k, $E),
        'diff'                         => $prefixed->('+', $B, @k, $E),
        'indented'                     => $prefixed->('    ', $B, @k, $E),
        'search output'                => $prefixed->('conf/some/key.pem:12:', $B, @k, $E),
        'quoted, numbered, diff'       => join("\n", $numbered->($B, @k, $E)),
        'the same, no END'             => join("\n", $numbered->($B, @k)),
        'quoted, no END'               => $prefixed->('> ', $B, @k),
        'line numbers, no END'         => $prefixed->("    12\t", $B, @k),
        'two keys'                     => join("\n", $B, @k, $E, $B, @k, $E),
        'long absolute paths'          => $prefixed->($long, $B, @k, $E),
        'long paths, middle left out'  => $prefixed->($part, $B, @k[0 .. 2], '...', @k[3 .. 6]),
        'end quoted in the summary'    => join("\n", $B, @k[0 .. 2]) . "\n\n```cwf-review\nstate: findings\n"
                                        . 'summary: x ' . join(' ', @k[3 .. 5]) . " $E\n```\n",
        'both markers named first'     => "The lines `$B` and `$E` hold:\n" . join("\n", @k[0 .. 5]),
    );
    for my $name (sort keys %layout) {
        my $in = "Before it.\n\n$layout{$name}$rest";
        my $out = cleaned($in);
        is(holds_piece($out, @k), 0, "$name: no piece of the key is left");
        ok($out =~ /\ABefore it\.\n\n/ && $out =~ /\Q$rest\E\z/, "$name: the text around it is kept");
        ok(cleaned($out) eq $out, "$name: a second pass changes nothing");
    }
    my $two = () = cleaned($layout{'two keys'}) =~ /\[credential removed: private key\]/g;
    is($two, 2, 'two keys stay two');
    ok(cleaned("Before it.\n\n$layout{plain}$rest") eq "Before it.\n\n[credential removed: private key]$rest",
       'a whole key goes from BEGIN to END, no more');
    my $near = "\nKept\nand " . chars(44) . " too\n";
    ok(cleaned("$layout{plain}$near") eq "[credential removed: private key]$near",
       'nor a word or a long run just after END');
    for my $opener ('```cwf-review', '````  CWF-Review') {
        my $verdict = "\n$opener\nstate: findings\nsummary: at " . chars(44) . "\n```\n";
        ok(cleaned("$layout{'no END line'}$verdict") eq "[credential removed: private key]$verdict",
           "a key cut short stops at the verdict block ($opener)");
    }
};

subtest 'TC-3: near misses are unchanged' => sub {
    my ($B, $E) = key_markers();
    my %near = (
        'a BEGIN line before prose'  => "$B is named here, with prose after it.",
        'an END line after prose'    => "prose before a named $E",
        'a BEGIN line and a digest'  => "$B then\n\n" . ('0f' x 32),
        'a BEGIN line and a path'    => "$B is read by src/main/java/com/example/security/PemReader now",
        'a key run with no marker'   => join("\n", key_lines()),
        'prefixes alone'             => join(' ', map { $_->[2] } tokens()),
        'patterns that match tokens' => 'gh[pousr]_[A-Za-z0-9_]{36} sk-ant-[a-z]+ AKIA[A-Z0-9]{16}',
        'a hyphenated name'          => 'task-admin-some-long-hyphenated-name-here',
        'ordinary names'             => join(' ', qw(weighs_against_the_other_option disk_live_deployment
                                            network_live_environments nginxapp-deployment-production
                                            highs_and_lows_by_quarter_total task_live_validation)),
    );
    ok(redact_credentials($near{$_}) eq $near{$_}, $_) for sort keys %near;
};

subtest 'TC-4: the kinds are read back' => sub {
    my ($github) = grep { $_->[1] eq 'GitHub token' } tokens();
    my ($slack)  = grep { $_->[1] eq 'Slack token' } tokens();
    my $text = join ' and ', map { "$_->[2]$_->[3]" } $slack, $github, $slack;
    is_deeply([removed_kinds(redact_credentials($text))], ['GitHub token', 'Slack token'],
              'each kind once');
    is_deeply([removed_kinds('[credential removed: <private> live secret key] [credential removed: x]')],
              ['unknown kind'], 'a kind not in the table: unknown kind, never its text');
    is_deeply([removed_kinds('nothing was removed')], [], 'no placeholder: none');
};

subtest 'Time in proportion to length' => sub {
    my ($B) = key_markers();
    my %long = ('70,000 key lines' => join("\n", $B, map { '> ' . chars(64) } 1 .. 70_000),
                '100,000 repeated prefixes' => 'sk-ant-' x 100_000,
                '100,000 opened placeholders' => '[credential removed: ' x 100_000);
    for my $name (sort keys %long) {
        cmp_ok(length $long{$name}, '>=', 700_000, "$name: the input is long");
        my $t0 = Time::HiRes::time();
        redact_credentials($long{$name});
        cmp_ok(Time::HiRes::time() - $t0, '<', 10, $name);
    }
};

done_testing;
