package CWF::MarkdownParser;
#
# CWF::MarkdownParser - Section-scoped, code-block-aware markdown field extraction
#
# General-purpose parser for extracting **Key**: Value fields from specific
# ## sections in markdown files. Ignores code blocks and respects section
# boundaries.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';

our @EXPORT_OK = qw(extract_field find_field_line find_field_line_lines
                    has_section fence_map fence_unclosed
                    extract_path_tokens);

# --- Path tokens -------------------------------------------------------------
#
# extract_path_tokens($text) -> @tokens
#
# Pull backtick-quoted tokens that look like repo-relative filesystem paths, in
# document order, duplicates included. Rejects command fragments, URLs, globs,
# pathspecs, regexes and <placeholder> tokens.
#
# WHY IT LIVES HERE (Task 270). It arrived as a private sub in
# plan-mechanical-check and now has a second caller in plan-round-resolve, which
# derives a plan's cited source paths so their committed history can be shown to
# reviewers. The two use it for OPPOSITE ends of the same classification — the
# gate keeps the tokens that do NOT resolve, the history mode keeps the ones that
# do and are tracked — so a second, independently written notion of "what counts
# as a cited path" would decide which repo bytes reach five reviewers' prompts
# while agreeing with the gate only by coincidence. This module already owns
# markdown scanning (Task 266 consolidated fence and section walking here for the
# same reason), so it is where the one definition belongs.
#
# THE REFUSALS ARE LOAD-BEARING FOR THE SECOND CALLER, not merely tidy. Each of
# `^[:*/]` (git pathspec magic, globs, absolute paths), `[*?\[\]]`, `[\^\$]`,
# `[<>]`, `\s` and `://` removes a class that plan-round-resolve would otherwise
# have to refuse itself one stage later, where a miss is a path shaped by content
# under review reaching a `git log` argument list. The helper re-checks
# containment and the leading `-` regardless — this is the first of two gates,
# never the only one.
#
# IT DELIBERATELY DOES NOT CONSULT fence_map, which is worth saying out loud in
# the module that calls itself the single home of the fence rule. A backtick span
# inside a fenced example is still a citation for both callers' purposes, and
# excluding fenced regions would drop exactly the copyable canonical forms the
# corpus is written to contain. The consequence the second caller inherits is
# noise, not incorrectness: a path written inside a fenced example in a plan file
# reads as a citation and may have its history captured, bounded by that caller's
# own path cap.
#
# `\A` rather than `^`, and `m{…}` rather than an escaped `/`: this is now a
# shared gate deciding which repository bytes reach five reviewers' prompts, and
# anchor discipline is a validation property at that boundary rather than a style
# preference. `/m` is not in force, so the two forms are equivalent today — which
# is the whole reason to fix it while they still are.
sub extract_path_tokens {
    my ($text) = @_;
    my @tokens;
    return @tokens unless defined $text;
    while ($text =~ /`([^`]+)`/g) {
        my $t = $1;
        next unless $t =~ m{/};        # must look like a path (has a separator)
        next if $t =~ /\s/;            # command fragments / prose
        next if $t =~ m{://};          # URLs
        next if $t =~ m{\A[:*/]};      # pathspecs (:!...), globs (*...), absolute
        next if $t =~ /[*?\[\]]/;      # glob metacharacters
        next if $t =~ /[\^\$]/;        # regex anchors
        next if $t =~ /[<>]/;          # <placeholder> tokens
        push @tokens, $t;
    }
    return @tokens;
}

# --- The fence rule ----------------------------------------------------------
#
# This module is the single home of the fence rule. See the roster at
# `.cwf/docs/reference/cwf-markdown-reader.md#the-fence-rule-roster` for every
# in-tree claimant and its disposition.
#
# The published contract lives in this module's POD (after __END__). What stays
# here is the *why*: a `/^```/` toggle conflates three distinct states — no
# fence, an open fence, and a fence closed by something that is not its own
# closer — and the third is how an example block's `**Status**: Decoy` gets read
# as a file's real status.
#
# ASCII-only is the load-bearing invariant, and `/a` is its guard: every
# construct in these patterns (backtick, tilde, space, tab) is ASCII, so the
# rule gives the same answer applied to bytes as to decoded characters. `/a`
# does NOT exclude U+00A0 from `[ \t]` (that class is two literal characters and
# never included it) and it does NOT restrict `\R`.

# fence_map(\@lines) -> (\@state, $unclosed) | \@state
#
# One pass, one answer: $state->[$i] is 1 when line $i is inside a fenced block
# and 0 otherwise. Both the opening and the closing delimiter count as INSIDE.
#
# READ-ONLY over @$lines, and that is a contract rather than a preference:
# `for my $line (@$lines)` aliases the caller's elements, and find_field_line
# hands the very same array back to CWF::TaskState, which writes it to the file.
# A `chomp` or an `s///` here would collapse every workflow file the tooling
# writes into one physical line. The closers carry `\R?` so the pattern absorbs
# the terminator instead of the loop stripping it.
sub fence_map {
    my ($lines) = @_;

    my (@state, $fence_re, $fence_len);
    for my $line (@$lines) {
        if (defined $fence_re) {
            push @state, 1;
            if ($line =~ $fence_re && length($1) >= $fence_len) {
                ($fence_re, $fence_len) = (undef, undef);
            }
            next;
        }
        # A backtick fence's info string may not itself contain a backtick; a
        # tilde fence's may. Four spaces is an indented code block, not a fence.
        if ($line =~ /\A[ ]{0,3}(`{3,})[^`]*\z/a) {
            ($fence_re, $fence_len) = (qr/\A[ ]{0,3}(`+)[ \t]*\R?\z/a, length $1);
            push @state, 1;
        }
        elsif ($line =~ /\A[ ]{0,3}(~{3,})/a) {
            ($fence_re, $fence_len) = (qr/\A[ ]{0,3}(~+)[ \t]*\R?\z/a, length $1);
            push @state, 1;
        }
        else {
            push @state, 0;
        }
    }

    my $unclosed = defined $fence_re ? 1 : 0;
    # Void context is the third case, not an accident of the ternary:
    # wantarray returns true, false, OR undef, and undef takes the scalar arm.
    return wantarray ? (\@state, $unclosed) : \@state;
}

# fence_unclosed($file_path) -> 1 | 0 | undef   (scalar)
#                            -> (undef, $reason) on unopenable/unreadable (list)
#
# Answers "does this file end inside a fence?" WITHOUT conflating that with
# "this file could not be read". A caller in scalar context gets undef for the
# read failure, which is false but distinguishable from 0 by `defined`.
#
# NOT `return (undef, $!)` unconditionally: in scalar context that yields $! —
# a truthy string — so "cannot read" would report as "the fence is open", which
# is the exact conflation this function removes. NOT `return undef` either:
# that is the one-element list (undef), which is TRUE in list context.
#
# Two reuse caveats, both also in the POD because they are interface properties
# now that this is exported:
#   TOCTOU  - a caller that has already probed the file reads it a second time
#             here. Safe on a path that degrades either way; a decision path
#             inherits a time-of-check/time-of-use gap.
#   Slurp   - reads the whole file, so it is unsuitable for input of unbounded
#             size.
sub fence_unclosed {
    my ($file_path) = @_;

    # `:raw` states the intent: this function round-trips nothing and returns a
    # scalar, and the rule above is ASCII-only so bytes answer it. A plain open
    # would inherit the ambient lax `:utf8` from PERL5OPT=-CDSLA *including its
    # malformed-sequence warning*, which is noise on a diagnostic path.
    open my $fh, '<:raw', $file_path
        or return wantarray ? (undef, "$!") : undef;

    my $content = do { local $/; <$fh> };

    # Check the READ, not just the open: `open '<', $dir` succeeds on Linux and
    # the read then fails, as does an EIO. An unchecked slurp yields undef,
    # fence_map splits nothing, and this would return 0 — "no unclosed fence" —
    # for a path it could not read.
    unless (defined $content) {
        my $reason = "$!";
        close $fh;
        return wantarray ? (undef, $reason) : undef;
    }
    close $fh or return wantarray ? (undef, "$!") : undef;

    # Ask the fence question about the same bytes the write path will produce.
    # `\x0D\x0A?`, NOT `\R`: this handle is `:raw`, so the transform runs over
    # bytes, and \R matches the byte 0x85 — a UTF-8 continuation byte. Measured:
    # 78 E2 81 85 79 0A -> 78 E2 81 0A 79 0A, splitting U+2045 mid-sequence.
    $content =~ s/\x0D\x0A?/\n/g;

    return (fence_map([split /^/, $content]))[1];
}

# --- Section scoping ---------------------------------------------------------

# section_bounds(\@lines, $section_re, $fence) -> ($start, $end) | ()
#
# The ONE section-scoping rule. has_section and find_field_line_lines used to
# implement it independently — the same defect as the fence rule, one subject up.
#
# $start is the first index where $section_re matches outside a fence; $end is
# the index of the last line belonging to that section (the line before the next
# `## ` outside a fence, or the last line of the file).
#
# LIST return only, and an EMPTY list on no match — never (undef), which is one
# element and therefore true. Callers use list assignment: in scalar context
# `return ($start, $end)` yields $end through the comma operator, so `defined
# section_bounds(...)` would take its answer from the wrong element.
#
# Not exported: both callers are in this module.
sub section_bounds {
    my ($lines, $section_re, $fence) = @_;

    my $start;
    for my $i (0 .. $#$lines) {
        next if $fence->[$i];
        my $line = $lines->[$i];
        chomp $line;                      # a copy; @$lines is never touched

        if (!defined $start) {
            $start = $i if $line =~ $section_re;
            next;
        }
        return ($start, $i - 1) if $line =~ /^## /;
    }

    return () unless defined $start;
    return ($start, $#$lines);
}

# Does $file_path contain a section matching $section_re?
#
# find_field_line's empty return conflates three states — no such section, no
# such key, and unopenable file — so a caller that must distinguish "this file
# is not an index entry at all" from "this index entry is missing a field"
# cannot do it with find_field_line alone. Same code-block-aware scan, so a
# `## Heading` inside a fenced example does not count as a section.
#
# Returns: 1 if the section header is present, 0 otherwise (including
# unopenable — the caller is expected to have probed readability separately).
#
# This now reads the whole file where it used to stream and return at the first
# match. That is fence_map's lines-in/state-out shape wanting the whole list,
# not a property of the rule — fence state at line i depends only on lines 0..i,
# so the rule is a forward scan and could stream. Accepted as a trade. See the
# POD's reuse caveat: audit any reuse where the file set is not size-bounded.
sub has_section {
    my ($file_path, $section_re) = @_;

    open my $fh, '<', $file_path or return 0;
    my @lines = <$fh>;
    close $fh;

    my $fence = scalar fence_map(\@lines);
    my @bounds = section_bounds(\@lines, $section_re, $fence);

    # Literal 1/0, per the contract above: alignment-resolve requires an
    # unreadable file to score 0, and `defined(...)` would yield ''.
    return @bounds ? 1 : 0;
}

# Find a **Key**: Value line within a specific ## section.
# Code-block-aware, section-scoped, returns position info for read+write.
#
# Args:
#   $file_path  - path to markdown file
#   $section_re - compiled regex matching the ## section header (e.g. qr/^## Status\s*$/i)
#   $key_re     - compiled regex with one capture group for the value (e.g. qr/^\*\*Status\*\*:\s*(.+?)\s*$/)
#
# Returns: ($line_index, $captured_value, @all_lines) or () if not found
#
sub find_field_line {
    my ($file_path, $section_re, $key_re) = @_;

    my @lines;
    { open(my $fh, '<', $file_path) or return (); @lines = <$fh>; close $fh; }

    return find_field_line_lines(\@lines, $section_re, $key_re);
}

# The lines-taking sibling. Same three-argument shape as find_field_line, with
# the path replaced by an already-read line list.
#
# It exists because a caller that must normalise before parsing has nowhere to
# hand the normalised text: find_field_line opens the file itself. The tempting
# shortcut — normalise into $text but keep parsing the file — passes every CRLF
# fixture (CRLF preserves line counts, so the indices agree) and DESTROYS a
# lone-CR document, because the parser sees one line where the normalised blob
# has n and the writer then overwrites line 0.
#
# Three arguments, and the two regexes are the caller's: every caller in the
# tree supplies pre-compiled regexes it owns. A ($lines, $field) form would put
# a field-name-to-regex table inside this module.
#
# @all_lines is returned UNMODIFIED — a signature, not an implementation detail.
#
# Returns: ($line_index, $captured_value, @all_lines) or () if not found
sub find_field_line_lines {
    my ($lines, $section_re, $key_re) = @_;

    my $fence = scalar fence_map($lines);
    my ($start, $end) = section_bounds($lines, $section_re, $fence);
    return () unless defined $start;

    for my $i ($start + 1 .. $end) {
        next if $fence->[$i];
        my $line = $lines->[$i];
        chomp $line;
        return ($i, $1, @$lines) if $line =~ $key_re;
    }

    return ();
}

# Extract a field value from a specific section — read-only convenience wrapper.
#
# Args: same as find_field_line
# Returns: value string or "Unknown"
#
sub extract_field {
    my ($file_path, $section_re, $key_re) = @_;

    my ($line_idx, $value) = find_field_line($file_path, $section_re, $key_re);
    return defined $line_idx ? $value : "Unknown";
}

1;

__END__

=head1 NAME

CWF::MarkdownParser - the fence rule and the section rule, each written once

=head1 SYNOPSIS

    use CWF::MarkdownParser qw(fence_map fence_unclosed
                               find_field_line find_field_line_lines
                               has_section extract_field);

    my ($fence, $unclosed) = fence_map(\@lines);   # list context
    my $state              = scalar fence_map(\@lines);

    my $unclosed = fence_unclosed($path);          # 1 | 0 | undef
    my ($answer, $reason) = fence_unclosed($path); # (undef, $!) if unreadable

    my ($idx, $value, @all) = find_field_line($path, $section_re, $key_re);
    my ($idx, $value, @all) = find_field_line_lines(\@lines, $section_re, $key_re);

=head1 DESCRIPTION

=head2 The fence rule

A fenced block opens on a run of three or more backticks or tildes indented by
at most three spaces, and closes on a run of the same character at least as long
as the opener with nothing but whitespace after it. Four spaces is an indented
code block, not a fence. A backtick fence's info string may not itself contain a
backtick; a tilde fence's may.

B<Both delimiters count as INSIDE the fence.> A delimiter line is not editable
content, and callers that blank fenced lines rely on the opener being blanked
too.

The rule is deliberately identical to C<cwf-markdown-reader>'s, which is this
repository's own markdown parser. See
C<.cwf/docs/reference/cwf-markdown-reader.md#the-fence-rule-roster> for every
in-tree claimant and its disposition.

=head2 The input contract: two line producers, and no third

Callers pass lines from C<readline> or from C<< split /^/ >>. Both preserve each
line's terminator and both produce the same list. Nothing else is supported --
in particular not C<< split /\n/ >>, which drops the terminator and forces the
reassembly to invent one.

CRLF and a lone CR are handled by the closing patterns, which end
C<< [ \t]*\R?\z >>. A lone CR does B<not> start a new line under either
producer, so a CR-delimited file is one line to this module. That disagrees with
C<cwf-markdown-reader>, which splits on C</\r\n|\n|\r/a>: the two answer
different questions about where lines are, before any fence question is asked.
The divergence is pinned, not converged.

=head2 Index preservation and input immutability

C<fence_map> returns one element per input line, so an index into C<@lines> and
into the returned state array mean the same thing. C<fence_map> B<never writes
to its argument> -- no C<chomp>, no C<s///>, no per-line copy. This matters
because C<< for my $line (@$lines) >> aliases the caller's elements, and
C<find_field_line> hands the same array to C<CWF::TaskState>, which writes it
back to the file: an in-place strip here would collapse every workflow file the
tooling writes into one physical line.

=head2 Byte/decoded invariance

Every construct in the fence patterns is ASCII, so the rule gives the same
answer applied to bytes as to decoded characters. C</a> is the guard on that
invariant. It does B<not> exclude U+00A0 from C<[ \t]> (that class is two
literal characters and never included it) and it does B<not> restrict C<\R>.

The invariance is a property of the B<patterns>. It does not extend to any
transform applied before them.

=head2 Size-bounded reuse -- audit this before reusing

C<has_section>, C<find_field_line> and C<fence_unclosed> each read the whole
file. C<has_section> in particular used to stream and return at the first match,
so a pathological file cost one line of memory; it now reads the file first.

That is safe for the current callers because their input sets are small,
project-authored markdown. But C<has_section>'s highest-volume caller,
C<alignment-resolve>, builds its roster from a B<host-configurable> docs root.
B<Audit any new use of these subs on a path where the file set is not
size-bounded.>

=head1 SUBROUTINES

=head2 fence_map(\@lines)

List context returns C<(\@state, $unclosed)>; scalar context returns
C<\@state>. B<Void context is the third case> -- C<wantarray> returns true,
false, I<or> undef -- and takes the scalar arm, which is harmless.

Empty input returns C<([], 0)>: a two-element list whose first element is an
empty arrayref, B<not> an empty list. A C<wantarray> slip returning a genuinely
empty list would bind both C<$state> and C<$unclosed> to C<undef>, and
C<< next if $fence->[$i] >> would then autovivify rather than die.

=head2 fence_unclosed($file_path)

C<1> when the file ends inside a fence, C<0> when it does not, and C<undef> when
it could not be read. In list context the unreadable case is
C<(undef, $reason)>.

The shape is not incidental. C<return (undef, $!)> unconditionally would, in
scalar context, yield C<$!> -- a truthy string -- so "cannot read" would report
as "the fence is open", which is the conflation this function exists to remove.
C<return undef> is the one-element list C<(undef)> and is B<true> in list
context.

The read is checked, not just the open: C<< open '<', $dir >> succeeds on Linux
and the read then fails, as does an EIO.

=head3 Reuse caveats

B<TOCTOU.> A caller that has already probed the file reads it a second time
here. That is safe on a path that degrades either way -- the sole in-tree
caller, C<alignment-resolve>, probes openability before consulting it -- but a
caller consulting it on a B<decision> path inherits a
time-of-check/time-of-use gap.

B<Unbounded slurp.> The function reads the whole file, so it is unsuitable for
input of unbounded size.

=head2 section_bounds(\@lines, $section_re, $fence)

Not exported; documented because it decides B<which line the writers
overwrite>. Returns C<($start, $end)>, or an B<empty list> on no match -- never
C<(undef)>, which is one element and therefore true.

B<List return only.> In scalar context C<return ($start, $end)> yields C<$end>
through the comma operator, so C<< defined section_bounds(...) >> would take its
answer from the wrong element, and would evaluate to C<''> rather than C<0>.
Callers use list assignment.

=head2 has_section($file_path, $section_re)

Returns literal C<1> or C<0>. C<0> covers an unopenable file as well as an
absent section: the caller is expected to have probed readability separately.
C<alignment-resolve> sweeps whole rosters, where one unreadable file must score
C<0> rather than abort the sweep.

=head2 find_field_line($file_path, $section_re, $key_re)

=head2 find_field_line_lines(\@lines, $section_re, $key_re)

Return C<($line_index, $captured_value, @all_lines)>, or C<()> if not found.
C<@all_lines> comes back B<unmodified>.

Three arguments, and B<the two regexes are the caller's>: "caller owns the
regexes, parser owns the scan" is this module's contract. A C<($lines, $field)>
form would require a field-name-to-regex table inside this module.

The lines-taking form exists so a caller that must normalise text before parsing
it has somewhere to hand the result. C<find_field_line> opens the file itself,
so without the sibling the tempting shortcut is to normalise into a scalar and
keep parsing the file -- which passes every CRLF fixture, because CRLF preserves
line counts, and destroys a lone-CR document, because the parser then sees one
line where the normalised text has I<n>.

=head1 DIAGNOSTICS

This module does not die. Its failure signalling is entirely in return values.

=over

=item C<fence_unclosed> -- C<undef> (scalar) or C<(undef, $reason)> (list)

The file could not be opened, could not be read, or could not be closed cleanly.
C<$reason> is the C<$!> string.

The consumer of this branch is C<alignment-resolve>, which routes such a
document to its C<dropped:> list. Note that C<alignment-resolve> probes
openability before it reaches the call, so the errno form is reachable only
through a TOCTOU race; the contract keeps it because the branch is real, not
because a caller currently exercises it.

=item C<has_section> -- C<0>

Section absent, or file unopenable. Deliberately not distinguished; see above.

=item C<find_field_line> / C<find_field_line_lines> -- C<()>

No such section, no such key, or (for the file-taking form) unopenable. A caller
needing to tell those apart uses C<has_section> and C<fence_unclosed>.

=back

=head1 CONFIGURATION AND ENVIRONMENT

The file-taking subs use a plain C<open>, inheriting the ambient encoding layer.
This project sets C<PERL5OPT=-CDSLA>, so those handles are decoded and the lines
are characters -- which is why C<CWF::TaskState> encodes before handing them to
C<atomic_write_text>'s C<:raw> handle.

C<fence_unclosed> is the exception: it opens C<< <:raw >> deliberately. It
round-trips nothing and returns a scalar, and the rule is ASCII-only so bytes
answer it. A plain C<open> would inherit the lax C<:utf8> layer I<including its
malformed-sequence warning>, which is noise on a diagnostic path. C<:raw> is not
a line-ending layer.

=cut
