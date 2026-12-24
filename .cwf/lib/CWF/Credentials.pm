package CWF::Credentials;
#
# CWF::Credentials - take credentials out of text by their shape alone: private
# keys, and tokens with an issuer's fixed prefix (Task 341). Octets in, octets
# out. All it knows of reports is how a verdict block opens, where a key must stop.
#
# What is not caught is listed once, in the glossary's "preserved report" entry.
#
# The formats were checked against the issuers' own pages (AWS, GitHub, GitLab,
# Slack, Stripe) and the default rules of gitleaks v8.30.1 (all of them).
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use List::Util qw(max);

our @EXPORT_OK = qw(redact_credentials removed_kinds);

my $KEY_KIND = 'private key';

# [kind, prefix, the rest, both]. Lengths are minimums, as issuers change them. A
# prefix may stand anywhere, inside `disk_live_deployment` too, so the rest must
# hold a capital or a digit; `both` asks for one of each, where the characters
# allowed would match hyphenated words.
my @TOKENS = (
    ['AWS access key id'      => qr/AKIA|ASIA/, qr/[A-Z0-9]{16,}/],
    ['GitHub token'           => qr/ghs_/, qr/[A-Za-z0-9_-]{20,}(?:\.[A-Za-z0-9_-]+)*/],
    ['GitHub token'           => qr/gh[opru]_|github_pat_/, qr/[A-Za-z0-9_]{20,}/],
    ['GitLab token'           => qr/gl(?:pat|oas|dt|rtr?|cbt|ptt|ft|imt|agent|soat|ffct|wt|jsrt|hcat)-/,
                                 qr/[A-Za-z0-9_-]{20,}(?:\.[a-z0-9]{2,9}){0,2}/],
    ['Slack token'            => qr/(?:xoxe\.)?xox[a-ce-z]-|xapp-|xwfp-/, qr/[A-Za-z0-9-]{20,}/],
    # The browser's session cookie: base64, raw or URL-encoded.
    ['Slack token'            => qr/xoxd-/, qr/[A-Za-z0-9%+\/=_-]{20,}/],
    ['Anthropic API key'      => qr/sk-ant-/, qr/[A-Za-z0-9_-]{20,}/, 'both'],
    ['OpenAI API key'         => qr/sk-(?:proj|svcacct|admin)-/, qr/[A-Za-z0-9_-]{20,}/, 'both'],
    ['OpenAI API key'         => qr/sk-/, qr/[A-Za-z0-9]{20}T3BlbkFJ[A-Za-z0-9]{20,}/],
    ['Google API key'         => qr/AIza/, qr/[A-Za-z0-9_-]{35,}/],
    ['Stripe live secret key' => qr/(?:[sr]k|sk_org)_live_/, qr/[A-Za-z0-9]{10,}/],
);
my %KNOWN = map { $_ => 1 } $KEY_KIND, map { $_->[0] } @TOKENS;

my $OPENING = '[credential removed: ';
sub _placeholder { return "$OPENING$_[0]]" }
# Bounded, so that opening brackets with no end cost no rescan.
my $PLACEHOLDER = qr/\Q$OPENING\E[^\]\n]{0,200}\]/;

# redact_credentials($octets) -> $octets with each credential replaced by its
# placeholder. Keys first: a token's placeholder inside a key would split it.
sub redact_credentials {
    my ($s) = @_;
    $s = _redact_keys($s);
    for my $t (@TOKENS) {
        my ($kind, $prefix, $rest, $both) = @$t;
        # The whole run is matched and then judged, never by a lookahead: a run
        # that fails is passed over once, however often it repeats the prefix.
        $s =~ s{($prefix)($rest)}{
            my ($p, $r) = ($1, $2);
            my $secret = $both ? $r =~ /[A-Z]/ && $r =~ /[0-9]/ : $r =~ /[A-Z0-9]/;
            $secret ? _placeholder($kind) : $p . $r;
        }ge;
    }
    return $s;
}

# removed_kinds($octets) -> the kinds whose placeholder it holds, each once,
# sorted. A kind altered since (an issuer's name can also be a private term) is
# `unknown kind`, so no text of the report is returned.
sub removed_kinds {
    my ($s) = @_;
    my %seen;
    while ($s =~ /($PLACEHOLDER)/g) {
        my $kind = substr($1, length $OPENING, -1);
        $seen{ $KNOWN{$kind} ? $kind : 'unknown kind' } = 1;
    }
    return sort keys %seen;
}

# ---- Private keys ----------------------------------------------------------------
#
# Found by distance, not layout, so quote marks, line numbers, paths, headers and
# escaped newlines between a key's lines need no list. Markers and key runs at
# most $GAP apart form a group; one with a marker and a run is a key.

# Longer than a path in front of each line, as a search prints it.
my $GAP = 300;

my $LABEL = qr/(?:[A-Z0-9]+ ){0,5}PRIVATE KEY(?: BLOCK)?-----/;
my $BEGIN = qr/-----BEGIN $LABEL/;
my $END   = qr/-----END $LABEL/;
my $RUN   = qr/[A-Za-z0-9+\/]{40,}={0,2}/;
# Every opener CWF::SecurityReview's $FENCE_RE takes for a verdict block.
my $VERDICT = qr/`{3}[^\S\n]*cwf-review/i;

sub _redact_keys {
    my ($s) = @_;
    my (@groups, $g);
    # The third alternative ends a group: a placeholder, or a verdict block,
    # which a key cut short must not take with it.
    while ($s =~ /($BEGIN)|($END)|($PLACEHOLDER|$VERDICT)|($RUN)/g) {
        my ($from, $to) = ($-[0], $+[0]);
        my ($begin, $end, $stop, $run) = ($1, $2, $3, $4);
        # Both cases and a digit: not a hex digest, rarely a file path.
        next if defined $run && !($run =~ /[A-Z]/ && $run =~ /[a-z]/ && $run =~ /[0-9]/);
        undef $g if defined $begin || defined $stop || ($g && $from - $g->{to} > $GAP);
        next if defined $stop;
        push @groups, $g = { from => $from } unless $g;
        $g->{to} = $to;
        if (defined $run) { $g->{last_run} = $from }
        else              { $g->{marker} = 1 }
        # An END before any run is a sentence naming it, and closes nothing.
        if (defined $end && defined $g->{last_run}) {
            $g->{ended} = 1;
            undef $g;
        }
    }
    my ($out, $at) = ('', 0);
    for my $k (grep { $_->{marker} && defined $_->{last_run} } @groups) {
        my $to = $k->{ended} ? $k->{to} : _last_line_end($s, $k);
        $out .= substr($s, $at, $k->{from} - $at) . _placeholder($KEY_KIND);
        $at = $to;
    }
    return $out . substr($s, $at);
}

# _last_line_end($s, $group) -> where a key with no END stops: after its short
# last line, when the next line opens as the last run's line did, digits aside
# (a line number moves on), and holds nothing else.
sub _last_line_end {
    my ($s, $k) = @_;
    my $from = max(0, $k->{last_run} - $GAP);
    my $lead = substr($s, $from, $k->{last_run} - $from);
    $lead =~ s/\A.*\n//s;
    $lead = '' if $lead =~ /$BEGIN/;
    (my $opens = quotemeta $lead) =~ s/[0-9]+/[0-9]+/g;
    pos($s) = $k->{to};
    return $+[0] if $s =~ m{
        \G ["',]*                               # what closes the last run's line
        (?: (?:\\r)? \\n | \r? \n $opens )      # an escaped newline, or a real one and the lead
        [A-Za-z0-9+/]{1,39} ={0,2}              # the short last line
        (?= ["',]* (?: \r? \n | \\r | \\n | \z ) )   # and nothing else on it
    }gx;
    return $k->{to};
}

1;
