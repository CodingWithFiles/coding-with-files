package CWF::MarkdownParser;
#
# CWF::MarkdownParser - Section-scoped, code-block-aware markdown field extraction
#
# General-purpose parser for extracting **Key**: Value fields from specific
# sections in markdown files, and the one home of the fence rule, the heading
# grammar and the section-extent rule.
#

use strict;
use warnings;
use utf8;
use Carp qw(croak);
use Exporter 'import';

our @EXPORT_OK = qw(extract_field find_field_line find_field_line_lines
                    has_section section_bounds
                    heading_of heading_text headings heading_extent
                    fence_map fence_unclosed fence_opener
                    extract_path_tokens cited_path);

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

# cited_path($token) -> $path
#
# The path a citation names: the token cut at its first `#`, then with one
# trailing `:N` or `:N-M` line suffix removed. Purely textual, so both callers of
# extract_path_tokens agree on what a `path:line` citation points at (Task 298).
# `index`/`substr` for the cut so a newline cannot end it early; `[0-9]` and `\z`
# for the suffix so neither a Unicode digit nor a trailing newline counts.
# Literal-first probing of a filename that really ends in `:N` is the gate's
# concern (plan-mechanical-check); this rule is purely textual.
sub cited_path {
    my ($tok) = @_;
    return unless defined $tok;
    my $hash = index $tok, '#';
    my $p = $hash < 0 ? $tok : substr $tok, 0, $hash;
    $p =~ s/:[0-9]+(?:-[0-9]+)?\z//;
    return $p;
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

# The two OPENER patterns, named once so fence_map and fence_opener cannot
# disagree about what opens a fence.
#
# Every element is load-bearing and none of it is style. `{3,}` is the minimum
# run length — a two-backtick line is a code span, not a fence. `[^`]*` is the
# backtick form's info-string restriction. `/a` keeps the character classes
# ASCII, so the rule gives the same answer applied to bytes as to decoded
# characters, which is what lets a caller that has not decoded ask the same
# question. A transcription that drops any of them fails OPEN: it admits a
# string that fence_map will later read as a fence opener.
our $FENCE_OPEN_BACKTICK_RE = qr/\A[ ]{0,3}(`{3,})[^`]*\z/a;
our $FENCE_OPEN_TILDE_RE    = qr/\A[ ]{0,3}(~{3,})/a;

# fence_opener($line) -> 1 | 0
#
# "Would this line open a fenced block?", for callers that must REFUSE such a
# string rather than track state across a document — a writer validating a
# single-line value it is about to place at column 0 in a markdown file.
#
# It exists so those callers do not transcribe the grammar a second time. The
# alternative — building a one-element array and calling fence_map — answers a
# different question: fence_map reports "inside a fence", which is also true of
# a CLOSING delimiter, and a caller that cannot see the difference would refuse
# for the wrong reason. Both openers are matched here because a value only has
# to open one of them to desynchronise the document.
#
# The line is matched as given. A caller holding a value rather than a file line
# should not append a terminator first: `[^`]*` and `(~{3,})` both admit one.
sub fence_opener {
    my ($line) = @_;
    return 0 unless defined $line;
    return 1 if $line =~ $FENCE_OPEN_BACKTICK_RE;
    return 1 if $line =~ $FENCE_OPEN_TILDE_RE;
    return 0;
}

# fence_map(\@lines) -> (\@state, $unclosed, $open_idx) | \@state
#
# One pass, one answer: $state->[$i] is 1 when line $i is inside a fenced block
# and 0 otherwise. Both the opening and the closing delimiter count as INSIDE.
#
# $open_idx is the index of the dangling opener, recorded where the fence opens,
# or undef when the file is closed. It cannot be inferred afterwards from a run
# of 1s reaching EOF: a closer on the last line forms the same run, and a closed
# fence followed directly by a new opener joins two blocks into one run.
#
# READ-ONLY over @$lines, and that is a contract rather than a preference:
# `for my $line (@$lines)` aliases the caller's elements, and find_field_line
# hands the very same array back to CWF::TaskState, which writes it to the file.
# A `chomp` or an `s///` here would collapse every workflow file the tooling
# writes into one physical line. The closers carry `\R?` so the pattern absorbs
# the terminator instead of the loop stripping it.
sub fence_map {
    my ($lines) = @_;

    my (@state, $fence_re, $fence_len, $open_idx);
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
        if ($line =~ $FENCE_OPEN_BACKTICK_RE) {
            ($fence_re, $fence_len) = (qr/\A[ ]{0,3}(`+)[ \t]*\R?\z/a, length $1);
            $open_idx = scalar @state;
            push @state, 1;
        }
        elsif ($line =~ $FENCE_OPEN_TILDE_RE) {
            ($fence_re, $fence_len) = (qr/\A[ ]{0,3}(~+)[ \t]*\R?\z/a, length $1);
            $open_idx = scalar @state;
            push @state, 1;
        }
        else {
            push @state, 0;
        }
    }

    my $unclosed = defined $fence_re ? 1 : 0;
    # Void context is the third case, not an accident of the ternary:
    # wantarray returns true, false, OR undef, and undef takes the scalar arm.
    return wantarray ? (\@state, $unclosed, $unclosed ? $open_idx : undef)
                     : \@state;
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

# --- Headings and section extent ---------------------------------------------
#
# This module is also the single home of the heading grammar and of the extent
# rule: a section runs from its heading to the line before the next heading of
# the same or higher level, or to the last line. Before Task 275.3 the reader,
# the structural map, the Task Reference writers, the review-round readers and
# the backlog parser each carried their own terminator, most of them `^## `,
# which let a `# x` inserted inside a section leave the section unended. The
# roster at `.cwf/docs/reference/cwf-markdown-reader.md#the-fence-rule-roster`
# records every site and its disposition.
#
# Three subs rather than one "extent for this pattern" entry point: every
# consumer except section_bounds' own callers wants the whole heading list, and
# a per-pattern entry point would make each of them rescan from line 0 per
# heading.

# The reader's recorded grammar (FR1). `/a` for the same reason as the fence
# patterns; `[^\n]*` with the title trimmed in code rather than a lazy
# quantifier and trailing `\s*`, which backtracks quadratically on a long run of
# trailing blanks.
our $HEADING_RE = qr/\A[ ]{0,3}(\#{1,6})[ \t]+([^\n]*)\z/a;

# heading_of($line) -> ($level, $title) | ()
#
# "Is this line, in isolation, a heading?" No fence knowledge. Accepts a line
# with or without its terminator; the terminator never reaches the title.
sub heading_of {
    my ($line) = @_;
    return () unless defined $line;
    (my $copy = $line) =~ s/\r?\n\z//;
    return () unless $copy =~ $HEADING_RE;
    my ($hashes, $title) = ($1, $2);
    $title =~ s/[ \t]+\z//a;
    $title =~ s/[ \t]+\#+\z//a;    # closing sequence of #'s
    $title =~ s/[ \t]+\z//a;
    return () unless length $title;
    return (length $hashes, $title);
}

# heading_text($line) -> $text | undef
#
# The heading's text as written: after the `#` run and its separator, with only
# trailing blanks trimmed — a closing `#` run is kept. For a caller that writes
# the name back (CWF::Backlog), where heading_of's title would silently rewrite
# it. undef when the line is not a heading by heading_of's rule.
sub heading_text {
    my ($line) = @_;
    my ($level) = heading_of($line);
    return undef unless defined $level;
    (my $copy = $line) =~ s/\r?\n\z//;
    $copy =~ $HEADING_RE;
    (my $text = $2) =~ s/[ \t]+\z//a;
    return $text;
}

# headings(\@lines, $fence, from => $idx) -> [ { idx, level, title }, ... ]
#
# $fence is required: a caller that has not built a fence map is not
# fence-aware, and an optional argument would let one forget. `from` is how the
# reader keeps its frontmatter boundary.
sub headings {
    my ($lines, $fence, %opt) = @_;
    croak 'headings: $fence must be an arrayref from fence_map'
        unless ref $fence eq 'ARRAY';
    my $from = delete $opt{from} // 0;
    croak 'headings: unknown option(s): ' . join(', ', sort keys %opt) if %opt;

    my @list;
    for my $i ($from .. $#$lines) {
        next if $fence->[$i];
        my ($level, $title) = heading_of($lines->[$i]);
        next unless defined $level;
        push @list, { idx => $i, level => $level, title => $title };
    }
    return \@list;
}

# heading_extent(\@list, $n, $last_idx) -> $end_idx
#
# THE termination rule, written once: the index before the next heading of level
# <= $list->[$n]{level}, or $last_idx when there is none.
sub heading_extent {
    my ($list, $n, $last_idx) = @_;
    my $level = $list->[$n]{level};
    for my $j ($n + 1 .. $#$list) {
        return $list->[$j]{idx} - 1 if $list->[$j]{level} <= $level;
    }
    return $last_idx;
}

# section_bounds(\@lines, $section_re, $fence) -> ($start, $end) | ()
#
# The section-scoping entry point for callers that locate a section by pattern.
# $start is the first index where $section_re matches outside a fence; $end is
# heading_extent's answer for the heading at $start.
#
# A match on a line that is not a heading is REFUSED with a croak whose message
# carries no line content. It cannot be the empty list, which means "no such
# section", and the return shape is fixed. It is a programming error — a
# pattern that is not a heading pattern — so no caller catches it.
#
# LIST return only, and an EMPTY list on no match — never (undef), which is one
# element and therefore true. Callers use list assignment: in scalar context
# `return ($start, $end)` yields $end through the comma operator, so `defined
# section_bounds(...)` would take its answer from the wrong element.
sub section_bounds {
    my ($lines, $section_re, $fence) = @_;

    for my $i (0 .. $#$lines) {
        next if $fence->[$i];
        my $line = $lines->[$i];
        chomp $line;                      # a copy; @$lines is never touched
        next unless $line =~ $section_re;

        # List assignment: in scalar context heading_of yields the title, and a
        # heading titled "0" is false.
        my ($level) = heading_of($lines->[$i]);
        croak 'section_bounds: section pattern matched a line that is not a heading (not-a-heading)'
            unless defined $level;
        my $list = headings($lines, $fence, from => $i);
        return ($i, heading_extent($list, 0, $#$lines));
    }
    return ();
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

=encoding utf8

=head1 NAME

CWF::MarkdownParser - the fence rule, the heading grammar and the extent rule, each written once

=head1 SYNOPSIS

    use CWF::MarkdownParser qw(fence_map fence_unclosed fence_opener
                               heading_of headings heading_extent
                               section_bounds
                               find_field_line find_field_line_lines
                               has_section extract_field);

    my ($fence, $unclosed, $open_idx) = fence_map(\@lines);   # list context
    my $state                         = scalar fence_map(\@lines);

    my ($level, $title) = heading_of($line);       # () if not a heading
    my $list = headings(\@lines, $state, from => 0);
    my $end  = heading_extent($list, $n, $#lines);
    my ($start, $end) = section_bounds(\@lines, $section_re, $state);

    my $opens = fence_opener($value);              # 1 | 0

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

=head2 Asking the opener question alone

C<fence_opener($line)> answers "would this line open a fenced block?" for the
one caller shape C<fence_map> does not serve: a writer holding a B<single value>
that is about to be placed at column 0 in a markdown document, which must
B<refuse> it rather than track state across the document.

It is exported so those callers do not transcribe the grammar. The C<{3,}>
minimum, the backtick info-string restriction and the C</a> are each
load-bearing, and a copy that drops any of them fails B<open> — it admits a
value that C<fence_map> will later read as an opener, desynchronising every
fence-aware scan of the file from that line onward.

C<fence_map> is not the substitute: it reports "inside a fence", which is also
true of a I<closing> delimiter, so a caller using it cannot tell the two apart
and would refuse for the wrong reason.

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

=head2 The heading grammar and the extent rule

A heading is a line outside any fenced block with at most three spaces of
indent, one to six C<#>, at least one space or tab, and a title that is
non-empty once trailing blanks and a closing C<#> run are trimmed. This is
C<cwf-markdown-reader>'s recorded grammar; the fixtures in
C<t/fixtures/markdown-headings/> are its executable definition.

A section runs from its heading to the line before the next heading of the
B<same or higher level>, or to the last line. C<heading_extent> is the only
place that rule is written.

The line-model divergence above carries over: the reader splits on a lone CR
and this module does not, so the two can disagree about which lines are
headings in a CR-delimited file. Pinned, not converged.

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

=head2 cited_path($token)

Returns the path a backtick citation names: C<$token> cut at its first C<#>,
then with one trailing C<:N> or C<:N-M> (ASCII digits, end of string) removed.
Textual only -- no filesystem access. The result may be empty (C<#x/y>
gives C<''>). Call it in scalar context: C<undef> in returns C<undef>, which in
list context is an empty list.

=head2 fence_map(\@lines)

List context returns C<(\@state, $unclosed, $open_idx)>; scalar context returns
C<\@state>. C<$open_idx> is the index of the dangling opener when C<$unclosed>
is 1, and C<undef> otherwise. It is recorded where the fence opens: a run of
inside lines reaching EOF does not identify it, because a closer on the last
line forms the same run. B<Void context is the third case> -- C<wantarray> returns true,
false, I<or> undef -- and takes the scalar arm, which is harmless.

Empty input returns C<([], 0, undef)>: a list whose first element is an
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

=head2 heading_of($line)

Returns C<($level, $title)>, or C<()> when the line is not a heading. No fence
knowledge. One trailing C<\r?\n> is ignored, so a line from C<readline> and a
chomped line give the same answer. B<Use list assignment>: in scalar context the
comma operator yields the title, and a title of C<0> is false.

=head2 heading_text($line)

Returns the heading's text as written — after the C<#> run and its separator,
trailing blanks trimmed, a closing C<#> run kept — or C<undef> when the line is
not a heading by C<heading_of>. For callers that write a name back, where the
trimmed title would rewrite it.

=head2 headings(\@lines, $fence, from => $idx)

Returns an arrayref of C<{ idx, level, title }> in document order, C<idx>
0-based, skipping every line C<$fence> marks. C<$fence> is required and croaks
unless it is an arrayref; an unknown option croaks. C<from> defaults to 0.

=head2 heading_extent(\@list, $n, $last_idx)

The termination rule: the index before the next element of level less than or
equal to C<< $list->[$n]{level} >>, or C<$last_idx> when there is none.

=head2 section_bounds(\@lines, $section_re, $fence)

Exported; it decides B<which line the writers overwrite>. Finds the first
unfenced line matching C<$section_re>, and returns C<($start, $end)> with C<$end>
from C<heading_extent>, so a section ends at the next heading of the same or
higher level. Returns an B<empty list> on no match -- never C<(undef)>, which is
one element and therefore true.

If the matched line is not a heading, it croaks with a message ending
C<(not-a-heading)> that carries no line content. That is distinguishable from
the empty list, and callers do not catch it.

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

Failure signalling is in return values, with two exceptions that are
programming errors rather than document states, and so croak:

=over

=item C<section_bounds> -- C<(not-a-heading)>

The section pattern matched a line that is not a heading. Propagates through
C<has_section>, C<find_field_line>, C<find_field_line_lines> and
C<extract_field>.

=item C<headings> -- a C<$fence> that is not an arrayref, or an unknown option

=back

The return-value cases:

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
