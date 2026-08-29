#!/usr/bin/env perl
# Fixture for the five constructs a line-oriented Perl scanner gets wrong (D3).
# Each is labelled with what the extractor must do. The assertions live in
# e-testing-plan.md (TC-1..TC-7); this file is only the input they run against.
#
# Expected extraction: exactly five named subs — before_pod, after_pod, with_heredoc,
# with_regex_hash, outer — plus one __ANON__ (the inner anonymous sub in `outer`).
# `after_end` must NOT be extracted: it sits past __END__.

use strict;
use warnings;

# CONSTRUCT 1 — POD. A `sub` inside POD is prose, not code.
sub before_pod {
    return 'before';
}

=head1 NAME

This POD block contains the text: sub not_a_real_sub { } — and a stray brace {
that would unbalance any counter reading POD as code.

=cut

sub after_pod {
    return 'after';
}

# CONSTRUCT 2 — heredoc whose body contains a `#` and an unbalanced brace.
sub with_heredoc {
    my $text = <<'END_BODY';
# this hash is not a comment, and the next brace never closes: {
sub also_not_a_real_sub {
END_BODY
    return $text;
}

# CONSTRUCT 3 — a `#` inside a regex character class, and a `}` inside a pattern.
sub with_regex_hash {
    my ($s) = @_;
    return 1 if $s =~ /\A [#] \s* \}/x;
    return 0 if $s !~ /^\s*$/;
    my $t = $s;
    $t =~ s{a}{b}gx;
    return $t =~ qr{^\?\? x$}m ? 2 : 3;
}

# CONSTRUCT 4 — a nested anonymous sub inside a named one. `outer` must record the
# inner unit in contains[], so D7 can exclude the containment pair from the score.
sub outer {
    my $inner = sub {
        my ($x) = @_;
        return $x * 2;
    };
    return $inner->(21);
}

__END__

CONSTRUCT 5 — everything below __END__ is data, not code.

sub after_end {
    return 'must not be extracted';
}
