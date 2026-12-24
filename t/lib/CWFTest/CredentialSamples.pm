package CWFTest::CredentialSamples;
#
# Made-up credentials for the tests of CWF::Credentials (Task 341), put together
# at run time: a sample written whole in a file could be refused by a git host's
# push protection. The seed is fixed, so a failure repeats.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';

our @EXPORT_OK = qw(chars tokens key_lines key_markers holds_piece);

my @B64 = ('A' .. 'Z', 'a' .. 'z', 0 .. 9, '+', '/');
srand 341;

# chars($n, @set) -> $n characters of @set (base64 by default).
sub chars {
    my ($n, @set) = @_;
    @set = @B64 unless @set;
    return join '', map { $set[rand @set] } 1 .. $n;
}

# tokens() -> ([$name, $kind, $prefix, $secret], ...): one for each prefix the
# design's table lists, at its minimum length. Each secret holds a capital and a
# digit. $name is safe to print.
sub tokens {
    my @word = ('A' .. 'Z', 'a' .. 'z', 0 .. 9);
    my $secret = sub { my ($n, @set) = @_; return 'Q7' . chars($n - 2, @set ? @set : @word) };
    my @t = map { ["$_ id", 'AWS access key id', $_, $secret->(16, 'A' .. 'Z', 0 .. 9)] } qw(AKIA ASIA);
    push @t, map { [$_, 'GitHub token', "${_}_", $secret->(20)] } qw(ghp gho ghu ghs ghr github_pat);
    push @t, ['ghs, long form', 'GitHub token', 'ghs_',
              join '.', $secret->(24), chars(30, @word, '-', '_'), chars(43, @word)];
    push @t, map { [$_, 'GitLab token', "$_-", $secret->(20)] }
        qw(glpat gloas gldt glrt glrtr glcbt glptt glft glimt glagent glsoat glffct glwt gljsrt glhcat);
    push @t, ['glpat, dotted', 'GitLab token', 'glpat-', $secret->(27) . '.' . chars(2, 0 .. 9)
                                                        . '.' . chars(9, 'a' .. 'z', 0 .. 9)];
    push @t, map { [$_, 'Slack token', "$_-", $secret->(20)] } qw(xoxb xoxp xoxe.xoxp xapp xwfp);
    push @t, ['xoxd, early escape', 'Slack token', 'xoxd-', 'Q7a%2B' . $secret->(20) . '%2F' . $secret->(9) . '%3D'],
             ['xoxd, raw', 'Slack token', 'xoxd-', $secret->(24) . '+' . $secret->(9) . '/' . $secret->(9) . '=='];
    push @t, ['anthropic', 'Anthropic API key', 'sk-' . 'ant-', $secret->(20)];
    push @t, map { ["openai $_", 'OpenAI API key', "sk-$_-", $secret->(20)] } qw(proj svcacct admin);
    push @t, ['openai, older', 'OpenAI API key', 'sk-', $secret->(20) . 'T3Blbk' . 'FJ' . $secret->(20)];
    push @t, ['google', 'Google API key', 'AI' . 'za', $secret->(35)];
    push @t, map { [$_, 'Stripe live secret key', "${_}_live_", $secret->(10)] } qw(sk rk sk_org);
    return @t;
}

# key_lines() -> a private key's body: six full lines and a short last one.
sub key_lines { return ((map { chars(64) } 1 .. 6), chars(22) . '==') }

# key_markers() -> its BEGIN and END lines.
sub key_markers { return map { "-----$_ RSA PRIVATE" . ' KEY-----' } qw(BEGIN END) }

# holds_piece($text, @secrets) -> how many 8-character pieces of the secrets
# $text holds.
sub holds_piece {
    my ($text, @secrets) = @_;
    my $n = 0;
    for my $s (@secrets) {
        $n += grep { index($text, substr($s, $_, 8)) >= 0 } 0 .. length($s) - 8;
    }
    return $n;
}

1;
