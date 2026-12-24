package CWF::Backlog;
#
# CWF::Backlog - Parser, serialiser, validator, and mutator for BACKLOG.md and
# CHANGELOG.md (heading-tree format).
#
# Heading-tree parser: split by `## (Task|Bug):` (BACKLOG) or `## Task <num>:`
# (CHANGELOG) headings, recognised with CWF::MarkdownParser's heading rule. Each
# entry's H3 children are metadata (`### Key: Value`, leading block only) or
# subsections (`### Name`). Body content is captured as raw lines. No `---`
# separator semantics. See _parse_tree for the structure errors.
#
# Round-trip property: `parse_*_tree → serialize_tree` is byte-identical for
# canonical inputs, and write_tree refuses to write anything for which it is not.
#
# Mutators (set_metadata_field, add_entry, delete_entry, append_retired_block_tree)
# operate in-place on the parsed tree; the writer reads the mutated tree.
#
# See: implementation-guide/132-feature-refactor-backlog-changelog-to-heading-tree-model/
#      c-design-plan.md for architecture decisions.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use Digest::SHA qw(sha256);
use MIME::Base64 qw(encode_base64url);
use FindBin;
use lib "$FindBin::Bin/../lib";
use CWF::Common qw(generate_slug find_git_root printable);
use CWF::IO qw(decode_text encode_text read_bytes write_bytes);
use CWF::MarkdownParser qw(fence_map heading_of heading_text);
use File::Basename ();
use CWF::WorkflowFiles ();
use CWF::TaskPath ();
use CWF::TaskLayout ();

our @EXPORT_OK = qw(
    parse_backlog_tree
    parse_changelog_tree
    parse_tree_string
    canonical_task_num
    serialize_tree
    write_tree
    write_backlog_tree
    write_changelog_tree
    metadata_get
    metadata_node
    uid_nodes
    valid_uid
    serialize_entry_body
    ensure_subsection
    set_metadata_field
    add_entry
    delete_entry
    find_all_entries_by_slug
    find_all_entries_by_title
    find_changelog_entry_by_task_num
    duplicate_task_message
    append_retired_block_tree
    bootstrap_changelog_entry
    mint_uid
    uid_index
    retired_blocks
    entry_impact
    security_issues
    retired_issues
    retired_impact_line
    validate_uid_uniqueness
    resolve_task_title_from_dir
    validate_backlog_tree
    validate_changelog_tree
    backlog_structure_errors
    trim_blank_lines
    canonical_diff
    canonical_error
    entry_diff
    $VALID_PRIORITIES
    $METADATA_KEY_RE
    $UID_RE
    $UID_COMMENT_RE
    $IMPACT_COMMENT_RE
    %IMPACT_RANK
    @CANONICAL_SUBSECTIONS
);

# Priority value is the first word(s); an optional parenthetical annotation may
# follow (e.g. "Low (downgraded post-Task-119)"). Single source of truth — the
# helper imports this rather than re-stating the alternation.
our $VALID_PRIORITIES = qr/^(?:Very High|High|Medium|Very Low|Low)(?:\s*\(.*\))?$/;

# Retired project name (pre-Task-59 brand). Its presence in the CHANGELOG intro
# means a rebrand was incomplete; CHANGELOG-005 surfaces it. Single source of
# truth for the stale substring.
our $STALE_CHANGELOG_BRAND = 'Code Implementation Guide (CIG)';

# Metadata-key character class — `### Foo: value` and the legacy `**Foo**: value`
# both share this contract. Single source so parser and canonicaliser stay in
# lockstep.
our $METADATA_KEY_RE = qr/[A-Z][\w\- ]*/;

# CHANGELOG canonical subsection order. Validators (CHANGELOG-003) and the
# retired-subsection insertion logic both consult this list.
our @CANONICAL_SUBSECTIONS = ('Changes', 'Notable', 'Retired Backlog Items');

# Backlog UID grammar (Task 301): a 22-character base64url digest, then an
# optional ordinal suffix from 2. The base length is fixed, so a suffix cannot be
# confused with a `-` inside the base.
our $UID_RE = qr/\A[A-Za-z0-9_-]{22}(?:-(?:[2-9]|[1-9][0-9]+))?\z/;

# The one UID-comment recogniser, lenient on purpose (any case, any spacing): the
# retired-block reader, CHANGELOG-009 and the body-line refusal all use it, so a
# variant form cannot slip past one and be adopted by another. Only the exact
# `<!-- UID: <uid> -->` is ever written.
our $UID_COMMENT_RE = qr/<!--\s*UID\s*:/i;

# Security impact (Task 340). `### Security-Impact: Low|Medium|High` on a BACKLOG
# entry makes it a security issue; a retired one keeps the impact and its outcome
# in a comment directly under the block's UID.
#
# $IMPACT_LINE and $IMPACT_COMMENT_RE are lenient on purpose: they say "this file
# records an impact", on raw bytes, before anything is parsed. $IMPACT_LINE must
# match every line the parser reads as the field, so both are built on one name.
our %IMPACT_RANK = (Low => 1, Medium => 2, High => 3);
my $IMPACT_KEY   = 'Security-Impact';
my $IMPACT_NAME  = qr/security[-_ \t]+impact/aai;
my $IMPACT_LINE  = qr/^[ \t]*(?:#+|\*\*)[ \t]*$IMPACT_NAME/m;
our $IMPACT_COMMENT_RE = qr/<!--\s*$IMPACT_NAME/;

#==============================================================================
# File IO
#==============================================================================

# The GLOBAL-001 checks and the line split, over bytes from anywhere: a file, or
# a writer's own serialisation re-parsed before it is written. One route, so a
# re-parse keeps the BOM, CRLF and control-character checks.
# The one line producer (docs/conventions/perl.md): each line keeps its
# terminator. The parser's line numbers and the canonical-form check's must come
# from the same split, or GLOBAL-003 would point at the wrong line.
sub _lines_of { return [split /^/, $_[0]] }

sub _check_and_split {
    my ($bytes, $path) = @_;

    my @global_errors;

    # GLOBAL-001a: BOM check
    if ($bytes =~ /^\x{ef}\x{bb}\x{bf}/) {
        push @global_errors, {
            file    => $path,
            line    => 1,
            rule    => 'GLOBAL-001',
            message => "UTF-8 BOM not allowed at start of file",
        };
        $bytes =~ s/^\x{ef}\x{bb}\x{bf}//;
    }

    # GLOBAL-001b: CRLF check
    if ($bytes =~ /\r\n/) {
        push @global_errors, {
            file    => $path,
            line    => 1,
            rule    => 'GLOBAL-001',
            message => "CRLF line endings not allowed; file must use LF",
        };
    }

    # Decode UTF-8 (after stripping BOM)
    my $text = decode_text($bytes, $path // 'input');

    return (_lines_of($text), \@global_errors);
}

#==============================================================================
# Fence-state map (shared across parsers, serialiser, validators)
#==============================================================================
#
# The map comes from `CWF::MarkdownParser::fence_map` — this module's private
# `_build_fence_map` was deleted, not wrapped. Its delimiter treatment (opener
# and closer both inside the fence) matched; its rule WIDTH did not: it saw only
# /^```/ at column 0, so no tilde fence, no 0-3 space indent, no closer-length
# match and no info-string rule. That map feeds the serialiser as well as the
# parsers, so the widening is a round-trip question over BACKLOG.md.
#
# See `.cwf/docs/reference/cwf-markdown-reader.md#the-fence-rule-roster`.

#==============================================================================
# Tree parser: heading-based tree, no `---` separators
#==============================================================================
#
# Tree shape:
#   {
#     intro   => [@raw_lines],
#     entries => [
#       {
#         type          => "Task" | "Bug",        # BACKLOG type marker
#         task_num      => "275.3" | undef,       # CHANGELOG only, a string; undef for BACKLOG
#         title         => "...",
#         header_lineno => N,
#         metadata      => [{key, value, lineno}, ...],
#         subsections   => [{name, lineno, body_raw}, ...],
#         body_raw      => [@lines],              # entry-level body (between metadata
#                                                 # and first subsection)
#       },
#     ],
#   }
#
# Canonical serialised form per entry:
#   ## <Type>: <Title>\n          (or "## Task <N>: <Title>\n")
#   \n
#   ### <Key1>: <Value1>\n        (zero or more, no blank lines between)
#   ### <Key2>: <Value2>\n
#   \n                            (only if body or subsections follow)
#   <body_raw lines, no leading/trailing blanks>\n
#   \n                            (between body and first subsection)
#   ### <SubName>\n
#   <sub.body_raw lines>\n
#   \n                            (between subsections / before next entry)
#
# Round-trip is byte-identical for entries already in canonical form. Blank-line
# placement is canonicalised on write; content never moves, because a
# metadata-shaped heading below body is a subsection rather than metadata.

sub parse_backlog_tree   { return _parse_path($_[0], 'backlog');   }
sub parse_changelog_tree { return _parse_path($_[0], 'changelog'); }

sub _parse_path {
    my ($path, $kind) = @_;
    # Any reason is fatal, a symlink included: write_tree refuses one too, so
    # the read and the write agree.
    my ($bytes, $why, undef, $detail) = read_bytes($path);
    die "[CWF] ERROR: cannot read " . printable($path) . ": $why ($detail)\n"
        unless defined $bytes;
    return parse_tree_string($bytes, $kind, $path);
}

# parse_tree_string($bytes, 'backlog'|'changelog' [, $path]) -> ($tree, \@errors)
#
# The same parse as parse_*_tree, over bytes already in hand. $path only labels
# the errors.
sub parse_tree_string {
    my ($bytes, $kind, $path) = @_;
    my ($lines, $global_errors) = _check_and_split($bytes, $path);
    my ($tree, $parse_errors) = _parse_tree($lines, $kind);
    $_->{file} //= $path for @$parse_errors;
    push @$global_errors, @$parse_errors;
    # Cache the source line stream and fence map on the tree so the file-wide
    # validator can reuse them (avoids a second serialise + tokenise + fence
    # rebuild per validate call).
    $tree->{_source_lines} = $lines;
    $tree->{_source_fence} = scalar fence_map($lines);
    return ($tree, $global_errors);
}

# Trim leading and trailing blank lines in place. Public: the helper script's
# canonicaliser uses it to keep blank-handling consistent with the parser.
sub trim_blank_lines {
    my ($arr) = @_;
    return unless ref $arr eq 'ARRAY';
    shift @$arr while @$arr && $arr->[0]  =~ /^[ \t]*\n?\z/;
    pop   @$arr while @$arr && $arr->[-1] =~ /^[ \t]*\n?\z/;
}

sub _check_heading_control {
    my ($text, $lineno, $errs) = @_;
    if ($text =~ /([\x00-\x08\x0a-\x1f])/) {
        push @$errs, {
            line    => $lineno,
            rule    => 'GLOBAL-002',
            message => sprintf("heading text contains control character U+%04X", ord($1)),
        };
    }
}

# canonical_task_num($n) -> 1 | 0
#
# The repository's task-number grammar, CWF::TaskPath::validate, which refuses a
# leading zero in any component. Numbers are compared as strings, so `0275` or
# `275.03` would miss `## Task 275` and a bootstrap would write a duplicate.
sub canonical_task_num {
    my ($n) = @_;
    return CWF::TaskPath::validate($n);
}

# ($type_or_num, $title) when a level-2 heading's raw text is an entry heading,
# else the empty list.
sub _entry_of {
    my ($text, $kind) = @_;
    if ($kind eq 'backlog') {
        return $text =~ /\A(Task|Bug):[ \t]*(.+?)\z/ ? ($1, $2) : ();
    }
    return () unless $text =~ /\ATask[ \t]+(\S+?):[ \t]*(.+?)\z/;
    my ($num, $title) = ($1, $2);
    return canonical_task_num($num) ? ($num, $title) : ();
}

# The entry parser, on CWF::MarkdownParser's heading rule (Task 275.3, c- D12).
#
# heading_of decides whether an unfenced line is a heading and its level; the
# entry and metadata grammars then classify it:
#   - level 2 matching the entry grammar opens an entry, and its leading block;
#   - level 1 or 2 otherwise, after the first entry, is a structure error
#     (BACKLOG-008 / CHANGELOG-006): the entry ends, and the lines up to the next
#     entry heading go nowhere. Before, such a heading was absorbed into the
#     entry above it, which no other reader agrees with;
#   - level 3 in an entry is metadata ONLY while the leading block is open (the
#     blank and metadata-shaped lines directly under the entry heading), and a
#     subsection otherwise, so a `### Key: value` after body is never hoisted;
#   - anything else is body, and closes the leading block unless it is blank.
# An unclosed fence, or an entry heading inside a fence, is BACKLOG-009 /
# CHANGELOG-007. Both kinds mark the tree `_structure_invalid`, which write_tree
# refuses. Messages name the kind and the line, never the text.
sub _parse_tree {
    my ($lines, $kind) = @_;
    my ($fence, $unclosed, $open_idx) = fence_map($lines);
    my $tree  = { intro => [], entries => [], _kind => $kind };
    my @errs;

    my ($stray_rule, $fence_rule) = $kind eq 'backlog'
        ? ('BACKLOG-008', 'BACKLOG-009')
        : ('CHANGELOG-006', 'CHANGELOG-007');
    my $h3_meta_re = qr/^(${METADATA_KEY_RE}):[ \t]*(.*?)\s*\z/;

    my $structure_error = sub {
        my ($rule, $i, $what) = @_;
        push @errs, {
            line     => $i + 1,
            rule     => $rule,
            severity => 'error',
            message  => "$what at line " . ($i + 1),
        };
        $tree->{_structure_invalid} = 1;
    };

    $structure_error->($fence_rule, $open_idx, 'fence opened here is never closed')
        if $unclosed;

    my ($cur_entry, $leading_open);
    my $body_target = $tree->{intro};    # undef: a discarded stray region

    for my $i (0 .. $#$lines) {
        my $line = $lines->[$i];
        (my $raw = $line) =~ s/\n\z//;
        my ($level) = heading_of($raw);

        if ($fence->[$i]) {
            $structure_error->($fence_rule, $i, 'entry heading inside a fence')
                if defined $level && $level == 2 && _entry_of(heading_text($raw), $kind);
            push @$body_target, $line if $body_target;
            $leading_open = 0;
            next;
        }

        unless (defined $level) {
            push @$body_target, $line if $body_target;
            $leading_open = 0 if $raw !~ /\A[ \t]*\z/;
            next;
        }

        _check_heading_control($raw, $i + 1, \@errs);
        # heading_text, not heading_of's title: names are written back, and a
        # trimmed closing `#` run would be rewritten on the next write.
        my $text = heading_text($raw);

        if ($level == 2 and my ($cap1, $title) = _entry_of($text, $kind)) {
            $cur_entry = {
                type          => $kind eq 'backlog' ? $cap1 : 'Task',
                task_num      => $kind eq 'backlog' ? undef : $cap1,
                title         => $title,
                header_lineno => $i + 1,
                metadata      => [],
                subsections   => [],
                body_raw      => [],
            };
            push @{$tree->{entries}}, $cur_entry;
            $body_target  = $cur_entry->{body_raw};
            $leading_open = 1;
            next;
        }

        if ($level <= 2 && @{$tree->{entries}}) {
            $structure_error->($stray_rule, $i, "level-$level heading that is not an entry");
            ($cur_entry, $body_target, $leading_open) = (undef, undef, 0);
            next;
        }

        if ($level == 3 && $cur_entry) {
            if ($leading_open && $text =~ $h3_meta_re) {
                push @{$cur_entry->{metadata}}, { key => $1, value => $2, lineno => $i + 1 };
            }
            else {
                my $sub = { name => $text, lineno => $i + 1, body_raw => [] };
                push @{$cur_entry->{subsections}}, $sub;
                $body_target  = $sub->{body_raw};
                $leading_open = 0;
            }
            next;
        }

        push @$body_target, $line if $body_target;
        $leading_open = 0;
    }

    trim_blank_lines($tree->{intro});
    for my $e (@{$tree->{entries}}) {
        trim_blank_lines($e->{body_raw});
        trim_blank_lines($_->{body_raw}) for @{$e->{subsections}};
    }

    return ($tree, \@errs);
}

# Accessors: by key, return value or full node. Single linear scan.
sub metadata_node {
    my ($entry, $key) = @_;
    for my $m (@{$entry->{metadata}}) {
        return $m if $m->{key} eq $key;
    }
    return undef;
}
sub metadata_get {
    my $m = metadata_node(@_);
    return $m ? $m->{value} : undef;
}

# Every metadata node naming a UID, in any spelling: what validate, the UID
# index and the backfill must see. A selector reads only the canonical
# `metadata_get($e, 'UID')`, and a writer refuses any other shape (BACKLOG-011).
sub uid_nodes {
    my ($entry) = @_;
    return grep { $_->{key} =~ /\AUID\z/i } @{$entry->{metadata}};
}

# The entry's UID when it is well formed — one `UID` key holding a value that
# matches $UID_RE — else undef; `uid_nodes` says whether it has a malformed one.
sub valid_uid {
    my ($entry) = @_;
    my @n = uid_nodes($entry);
    return @n == 1 && $n[0]{key} eq 'UID' && $n[0]{value} =~ $UID_RE ? $n[0]{value} : undef;
}

#==============================================================================
# Tree serialiser
#==============================================================================

sub serialize_tree {
    my ($tree) = @_;
    my $out = '';

    # Intro: emit verbatim, then ensure a blank line separates it from the
    # first entry (only if both intro and entries are non-empty).
    if (@{$tree->{intro}}) {
        $out .= join('', @{$tree->{intro}});
        $out .= "\n" unless $out =~ /\n\z/;
        $out .= "\n" if @{$tree->{entries}};
    }

    for (my $i = 0; $i < @{$tree->{entries}}; $i++) {
        my $e = $tree->{entries}[$i];
        $out .= _serialize_entry($e);
        # Blank-line separator between entries. The last entry gets no trailing
        # blank — the file ends after its content's final newline.
        $out .= "\n" if $i < $#{$tree->{entries}};
    }

    return $out;
}

sub _serialize_entry {
    my ($e) = @_;
    my $out = defined $e->{task_num}
        ? "## Task $e->{task_num}: $e->{title}\n"
        : "## $e->{type}: $e->{title}\n";

    my $has_meta = @{$e->{metadata}} > 0;
    my $body     = serialize_entry_body($e);

    $out .= "\n" if $has_meta || length $body;

    for my $m (@{$e->{metadata}}) {
        $out .= "### $m->{key}: $m->{value}\n";
    }

    $out .= "\n" if $has_meta && length $body;
    return $out . $body;
}

# The body and subsections of an entry, as the serialiser writes them: what
# follows the metadata block. Public so `modify` carries a body with exactly the
# serialiser's layout, and a no-op edit stays a no-op.
sub serialize_entry_body {
    my ($e) = @_;
    my $out = '';
    if (@{$e->{body_raw}}) {
        $out .= join('', @{$e->{body_raw}});
        $out .= "\n" unless $out =~ /\n\z/;
    }
    for my $s (@{$e->{subsections}}) {
        $out .= "\n" if length $out;
        $out .= "### $s->{name}\n";
        if (@{$s->{body_raw}}) {
            $out .= join('', @{$s->{body_raw}});
            $out .= "\n" unless $out =~ /\n\z/;
        }
    }
    return $out;
}

#==============================================================================
# Canonical form (Task 299)
#==============================================================================
#
# A file is canonical when its bytes are serialize_tree(parse(file)). The live
# round-trip test asserts exactly that; validate and the mutators now say so
# first, at the line, instead of the next write silently re-spacing the file.

# The one "first differing line" locator, over two line lists that keep their
# terminators. Returns {line, got, want} (1-based) for display — escaped with
# printable, quoted, a missing terminator made visible so the two sides never
# print alike, and a side that has run out shown as end of file — or undef.
sub _first_line_diff {
    my ($got, $want) = @_;
    my $show = sub {
        my ($l) = @_;
        return 'end of file' unless defined $l;
        (my $t = $l) =~ s/\n\z//;
        # ASCII quotes: printable escapes every ' inside, so the pair is unambiguous.
        return "'" . printable($t) . "'" . ($l =~ /\n\z/ ? '' : ' (no final newline)');
    };
    my $n = @$got > @$want ? scalar @$got : scalar @$want;
    for my $i (0 .. $n - 1) {
        my ($g, $w) = ($got->[$i], $want->[$i]);
        next if defined $g && defined $w && $g eq $w;
        return { line => $i + 1, got => $show->($g), want => $show->($w) };
    }
    return;
}


# canonical_diff($tree) -> {line, got, want} | undef, for a parsed tree.
sub canonical_diff {
    my ($tree) = @_;
    return _first_line_diff($tree->{_source_lines} // [], _lines_of(serialize_tree($tree)));
}

# The per-entry form of the same comparison, for normalise's count and listing:
# the entry's source lines (header up to the next header) against its
# serialisation plus the separator. Line numbers are the file's.
sub entry_diff {
    my ($tree, $i) = @_;
    my $entries = $tree->{entries};
    my $src  = $tree->{_source_lines} // [];
    my $from = $entries->[$i]{header_lineno} - 1;
    my $to   = $i < $#$entries ? $entries->[$i + 1]{header_lineno} - 2 : $#$src;
    my $want = _serialize_entry($entries->[$i]) . ($i < $#$entries ? "\n" : '');
    my $d = _first_line_diff([@$src[$from .. $to]], _lines_of($want));
    $d->{line} += $from if $d;
    return $d;
}

# canonical_error($tree, $path, normalisable => bool) -> GLOBAL-003 record | undef
#
# The single builder, as every rule record is built in this module. Only
# meaningful on a clean parse: a tree with errors has dropped or reshaped text.
# The repair depends on whether normalise could run: when another error would
# stop it, the message gives the edit instead.
sub canonical_error {
    my ($tree, $path, %opt) = @_;
    my $d = canonical_diff($tree) or return;
    my $fix = $opt{normalisable}
        ? 'run `backlog-manager normalise`, which rewrites the layout only'
        : "edit line $d->{line} to match the expected text, then fix the other errors reported";
    return {
        file => $path, line => $d->{line}, rule => 'GLOBAL-003', severity => 'error',
        message => "not in canonical form at line $d->{line}: expected $d->{want}, "
                 . "found $d->{got}; $fix",
    };
}

sub write_tree {
    my ($path, $tree) = @_;
    die "[CWF] ERROR: refusing symlink at $path\n" if -l $path;
    # By construction, for every caller: a tree parsed from a file with a stray
    # heading or a broken fence has dropped the stray region, and writing it
    # would delete that text.
    die "[CWF] ERROR: refusing to write $path: the tree was parsed from a file"
      . " with a structure error; run `backlog-manager validate --all`\n"
        if $tree->{_structure_invalid};

    # The round trip, before any I/O. A tree built or changed in memory can
    # serialise to bytes that parse differently: a metadata-shaped first
    # subsection lands in the leading block and is read back as metadata, a
    # body line becomes a heading, a name is rewritten. Every such case shows up
    # as an error on the re-parse or as a different second serialisation.
    my $bytes = encode_text(serialize_tree($tree), $path);
    my $kind  = $tree->{_kind}
             // ((grep { defined $_->{task_num} } @{$tree->{entries}}) ? 'changelog' : 'backlog');
    my ($again, $errs) = parse_tree_string($bytes, $kind, $path);
    die "[CWF] ERROR: refusing to write $path: the result would not parse cleanly"
      . " ([$errs->[0]{rule}] line $errs->[0]{line})\n" if @$errs;
    die "[CWF] ERROR: refusing to write $path: the result would read back as a"
      . " different tree\n" unless encode_text(serialize_tree($again), $path) eq $bytes;

    # 'preserve': BACKLOG.md/CHANGELOG.md are the project's own files and a
    # rewrite must not change their mode. The symlink refusal above is
    # belt-and-braces — 'preserve' refuses one too.
    write_bytes($path, $bytes, mode => 'preserve');
}
*write_backlog_tree   = \&write_tree;
*write_changelog_tree = \&write_tree;

#==============================================================================
# Tree validators
#==============================================================================
#
# All validators receive the parsed tree and the source path. They return a
# list-ref of errors, each `{file, line, rule, severity, message}`. Severity
# defaults to 'error' (caller treats absence as error). Warnings do not fail
# the validate exit code.
#
# A single fence map per file (built from the reconstructed line stream) backs
# the file-wide rule (BACKLOG-004); every other rule is a tree walk and never
# rebuilds the fence map.

# Reconstruct the original line stream from a tree by re-serialising and
# splitting. This gives the file-wide validator the same byte view the parser
# saw, with line numbers preserved relative to the canonical form. For most
# files the canonical and on-disk forms match; for non-canonical inputs the
# fence-aware HTML-comment check still fires correctly because BACKLOG content
# does not introduce new fence boundaries during canonicalisation.
sub validate_backlog_tree {
    my ($tree, $path) = @_;
    $path //= 'BACKLOG.md';
    my @errors;

    # File-wide BACKLOG-004 (HTML comment scan). Reuses the source line stream
    # and fence map cached by the parser — no re-serialisation, no second
    # fence rebuild. For trees built by mutators (no source), fall back to a
    # serialise-and-tokenise pass.
    my ($lines, $fence) = _file_lines_and_fence($tree);
    for (my $i = 0; $i < @$lines; $i++) {
        next if $fence->[$i];
        if ($lines->[$i] =~ /<!--|-->/) {
            push @errors, {
                file => $path, line => $i + 1, rule => 'BACKLOG-004',
                severity => 'error',
                message  => "HTML comment not permitted in BACKLOG (move to CHANGELOG via retire)",
            };
        }
    }

    my $keys = _metadata_keys($tree, 'Task-Type', 'Priority');
    my @no_uid;
    for my $e (@{$tree->{entries}}) {
        push @errors, _check_required_keys($e, $path, 'BACKLOG-001',
            ['Task-Type', 'Priority']);
        push @errors, _check_priority_value($e, $path);
        push @errors, _check_struck_title($e, $path);
        push @errors, _check_metadata_shaped_subsection($e, $path, 'BACKLOG-007', $keys);
        my @uid = uid_nodes($e);
        push @no_uid, $e unless @uid;
        push @errors, _check_uid_metadata($e, $path, \@uid);
    }
    push @errors, map {
        { file => $path, line => $_->{line}, rule => 'BACKLOG-012', severity => 'error',
          message => $_->{message} }
    } _impact_faults($tree);
    push @errors, _missing_uid_warning($path, 'BACKLOG-010', 'entry', 'entries',
        [map { $_->{header_lineno} } @no_uid]) if @no_uid;

    # BACKLOG-000 (structural manageability): the preamble before the first
    # recognised entry — the whole file when there are no entries — must contain
    # only blank lines, prose, and at most one leading H1. Foreign-format files
    # (heading- or list-structured) trip this; an empty or intro-only backlog
    # does not. See backlog_structure_errors.
    push @errors, @{ backlog_structure_errors($tree, $path) };

    return \@errors;
}

# BACKLOG-000 — minimum structural contract (Task 190). Returns the list of
# structural errors that make a BACKLOG.md unmanageable by the backlog manager.
#
# Scans the *intro region* only: the source lines before the first recognised
# `## Task:`/`## Bug:` entry, or the whole file when there are no entries (the
# foreign-file case). This mirrors the CHANGELOG-005 intro-scan concept. A
# level-1/2 heading AFTER the first entry is the parser's own structure error
# (BACKLOG-008), not this rule's.
#
# Within that range, outside fenced code, the only permitted lines are blanks,
# prose, and at most one leading top-level `# ` H1. Any other heading
# (`##`–`######`, or a second `# `) or any list item is an error. The message
# names the construct kind and line number only — it never echoes the offending
# line text (prompt-injection-surface avoidance).
#
# Pure function over a parsed tree; no I/O, no fence rebuild beyond the cached
# map. Assumes a parse-sourced tree (line numbers are source-based).
sub backlog_structure_errors {
    my ($tree, $path) = @_;
    $path //= 'BACKLOG.md';

    my ($lines, $fence) = _file_lines_and_fence($tree);
    my $hi = @{$tree->{entries}}
        ? $tree->{entries}[0]{header_lineno} - 2   # 0-based, excl. entry heading
        : $#$lines;

    # First non-blank, non-fenced line in the intro range — only there is a
    # leading H1 exempt. Blank regex kept in lockstep with trim_blank_lines.
    my $first = -1;
    for my $i (0 .. $hi) {
        next if $fence->[$i] || $lines->[$i] =~ /^[ \t]*\n?\z/;
        $first = $i;
        last;
    }

    my @errors;
    for my $i (0 .. $hi) {
        next if $fence->[$i];
        my $l = $lines->[$i];
        next if $l =~ /^[ \t]*\n?\z/;            # blank
        next if $i == $first && $l =~ /^#[ \t]/; # one leading H1 allowed
        my $kind = $l =~ /^#{1,6}[ \t]/               ? 'heading'
                 : $l =~ /^[ \t]*([-*+]|\d+[.)])[ \t]/ ? 'list item'
                 :                                       undef;
        next unless defined $kind;
        push @errors, {
            file => $path, line => $i + 1, rule => 'BACKLOG-000',
            severity => 'error',
            message  => "BACKLOG.md preamble contains an unmanaged $kind at line "
                      . ($i + 1) . "; CWF tracks entries as '## Task: <title>' / "
                      . "'## Bug: <title>' blocks and does not manage other top-level "
                      . "structure. See .cwf/docs/skills/reference/cwf-backlog-manager.md.",
        };
    }
    return \@errors;
}

sub validate_changelog_tree {
    my ($tree, $path) = @_;
    $path //= 'CHANGELOG.md';
    my @errors;

    my $count = grep { /^# Changelog\s*$/ } @{$tree->{intro}};
    if ($count != 1) {
        push @errors, {
            file => $path, line => 1, rule => 'CHANGELOG-001', severity => 'error',
            message => $count == 0 ? "missing top-level '# Changelog' header"
                                   : "multiple '# Changelog' headers found",
        };
    }

    # CHANGELOG-005 (warning): stale project name in the intro. Scan the intro
    # array only — the body legitimately carries historical "(CIG)" fragments in
    # retired Task-59 entries, which must never trip this.
    if (grep { index($_, $STALE_CHANGELOG_BRAND) >= 0 } @{$tree->{intro}}) {
        push @errors, {
            file => $path, line => 1, rule => 'CHANGELOG-005', severity => 'warning',
            message => "stale project name in CHANGELOG intro; expected 'Coding with Files (CWF)'",
        };
    }

    my $keys = _metadata_keys($tree, 'Status', 'Impact');
    for my $e (@{$tree->{entries}}) {
        push @errors, _check_required_keys($e, $path, 'CHANGELOG-002',
            ['Status', 'Impact']);
        push @errors, _check_subsection_order($e, $path);
        push @errors, _check_metadata_shaped_subsection($e, $path, 'CHANGELOG-004', $keys);
    }

    my @no_uid;
    for my $b (@{ retired_blocks($tree) }) {
        push @no_uid, $b->{line} unless defined $b->{uid_idx} || @{$b->{extra_uid_idx}};
        if (defined $b->{uid_idx} && !$b->{uid_ok}) {
            push @errors, _changelog_009($path, _block_line($tree, $b, $b->{uid_idx}),
                'malformed UID comment; the form is `<!-- UID: <uid> -->`');
        }
        for my $i (@{$b->{extra_uid_idx}}) {
            push @errors, _changelog_009($path, _block_line($tree, $b, $i),
                defined $b->{uid_idx}
                    ? 'a second UID comment in one retired block'
                    : 'UID comment not directly under the block heading');
        }
        for my $bad ((defined $b->{impact_idx} && !$b->{impact_ok}
                        ? [$b->{impact_idx}, 'malformed Security-Impact comment, which counts as High'
                           . ' and not fixed; the form is `' . retired_impact_line('High', 'fixed')
                           . '`, or `not fixed`'] : ()),
                     map { [$_, 'Security-Impact comment not directly under the block\'s UID; it is'
                              . ' not read'] } @{$b->{extra_impact_idx}}) {
            push @errors, { file => $path, line => _block_line($tree, $b, $bad->[0]),
                            rule => 'CHANGELOG-011', severity => 'error', message => $bad->[1] };
        }
    }
    push @errors, _missing_uid_warning($path, 'CHANGELOG-008', 'retired block',
        'retired blocks', \@no_uid) if @no_uid;

    # CHANGELOG-010: no command can choose which Status, Impact and retired text
    # survive, so the repair is a human-mediated merge.
    my %by_num;
    push @{ $by_num{$_->{task_num}} }, $_ for grep { defined $_->{task_num} } @{$tree->{entries}};
    for my $num (sort keys %by_num) {
        my @dups = @{ $by_num{$num} };
        next unless @dups > 1;
        push @errors, {
            file => $path, line => $dups[0]{header_lineno} // 1, rule => 'CHANGELOG-010',
            severity => 'error',
            message  => duplicate_task_message($num, map { $_->{header_lineno} } @dups),
        };
    }
    return \@errors;
}

# The one message for a task number with more than one `## Task N:` entry,
# shared by CHANGELOG-010 and the task-entry lookup's refusal.
sub duplicate_task_message {
    my ($num, @lines) = @_;
    my $where = (grep { !defined } @lines) ? '' : ' (lines ' . join(', ', @lines) . ')';
    return "Task $num has " . scalar(@lines) . " CHANGELOG entries$where; merge them by"
         . " hand into one (a human-mediated edit: choose the Status, Impact and retired-block"
         . " text to keep). No command repairs this; merge before running"
         . " `backlog-manager normalise`";
}

sub _changelog_009 {
    my ($path, $line, $what) = @_;
    return { file => $path, line => $line, rule => 'CHANGELOG-009', severity => 'error',
             message => "$what at line $line" };
}

# One warning per file, not one per entry: an upgraded, un-backfilled project
# would otherwise get hundreds of lines, and a warning that floods is ignored.
sub _missing_uid_warning {
    my ($path, $rule, $one, $many, $lines) = @_;
    my $n = @$lines;
    my $first = $lines->[0] // 1;
    return {
        file => $path, line => $first, rule => $rule, severity => 'warning',
        message => sprintf("%d %s no UID (first at line %d); run `backlog-manager normalise`",
                           $n, $n == 1 ? "$one has" : "$many have", $first),
    };
}

sub _check_uid_metadata {
    my ($e, $path, $uid) = @_;
    my @errors;
    my $err = sub {
        my ($node, $what) = @_;
        push @errors, { file => $path, line => $node->{lineno} // $e->{header_lineno},
                        rule => 'BACKLOG-011', severity => 'error', message => $what };
    };
    $err->($uid->[1], 'more than one UID on one entry') if @$uid > 1;
    for my $m (@$uid) {
        if    ($m->{key} ne 'UID')        { $err->($m, 'UID key must be spelled `UID`') }
        elsif ($m->{value} !~ $UID_RE)    { $err->($m, 'malformed UID value') }
    }
    return @errors;
}

#==============================================================================
# Backlog UIDs (Task 301)
#==============================================================================
#
# Minted once from the title (by add, normalise's backfill, or retire for an
# entry that has none) and never recomputed: after a rename a UID that no longer
# matches its title's digest is correct. A UID is a public identifier, not an
# authenticator — anyone can compute one from a title.

# mint_uid($title, \%taken) -> $uid, recorded in %taken.
#
# The exact title bytes, UTF-8, no normalisation: two titles that differ in
# spacing or Unicode form are different titles. On a clash the lowest free
# ordinal suffix is taken, never a rehash, so the UID stays derivable.
sub mint_uid {
    my ($title, $taken) = @_;
    my $base = encode_base64url(substr(sha256(encode_text($title, 'a title')), 0, 16));
    my $uid  = $base;
    for (my $n = 2; exists $taken->{$uid}; $n++) { $uid = "$base-$n" }
    $taken->{$uid} = 1;
    return $uid;
}

#==============================================================================
# Security impact (Task 340)
#==============================================================================

# Every metadata node naming a security impact, in any spelling, as uid_nodes.
sub _impact_nodes {
    my ($entry) = @_;
    return grep { $_->{key} =~ /\A$IMPACT_NAME *\z/ } @{$entry->{metadata}};
}

# entry_impact($entry) -> 'Low' | 'Medium' | 'High' | undef when it has none.
# Anything but one field with one of the three exact values is High.
sub entry_impact {
    my ($entry) = @_;
    my @n = _impact_nodes($entry) or return undef;
    return @n == 1 && $IMPACT_RANK{ $n[0]{value} } ? $n[0]{value} : 'High';
}

# The faults BACKLOG-012 reports, as ({ line, message, unreadable }, ...). With an
# `unreadable` one the file's issues cannot be listed; the other kind, a wrong
# value, reads as High.
sub _impact_faults {
    my ($tree) = @_;
    my ($lines, $fence) = _file_lines_and_fence($tree);
    my (@faults, %read);
    my $nodes = 0;
    for my $e (@{$tree->{entries}}) {
        my @n = _impact_nodes($e) or next;
        $nodes += @n;
        my $fault = sub {
            my ($n, $unreadable, $what) = @_;
            push @faults, { line => $n->{lineno} // $e->{header_lineno}, message => $what,
                            unreadable => $unreadable };
        };
        $fault->($n[1], 1, "more than one $IMPACT_KEY on one entry; remove one by hand") if @n > 1;
        for my $n (@n) {
            $read{ $n->{lineno} } = 1 if defined $n->{lineno};
            $fault->($n, 1, "the $IMPACT_KEY key must be spelled `$IMPACT_KEY`")
                if $n->{key} ne $IMPACT_KEY;
            $fault->($n, 0, "$IMPACT_KEY must be Low, Medium or High; any other value counts as High")
                unless $IMPACT_RANK{ $n->{value} };
        }
        $fault->($n[0], 1, "an entry with a $IMPACT_KEY needs one valid UID; run"
                         . ' `backlog-manager normalise`') unless defined valid_uid($e);
    }
    # A misplaced field is skipped by the parser without a word.
    my @at = grep { !$fence->[$_] && $lines->[$_] =~ $IMPACT_LINE } 0 .. $#$lines;
    if (@at > $nodes) {
        push @faults, map {
            { line => $_ + 1, unreadable => 1,
              message => "a $IMPACT_KEY line that is not a field: write `### $IMPACT_KEY: <level>`"
                       . ' among the fields directly under the entry heading' }
        } grep { !$read{ $_ + 1 } } @at;
    }
    return @faults;
}

# Octets parsed for the two readers below: ($tree) or (undef, $why). Any parse
# error counts: text the parser dropped could hold an impact.
sub _parse_for_impact {
    my ($octets, $kind) = @_;
    my ($tree, $errs) = eval { parse_tree_string($octets, $kind) };
    unless ($tree) {
        (my $why = $@) =~ s/\n.*//s;
        return (undef, $why);
    }
    return (undef, "[$errs->[0]{rule}] line $errs->[0]{line}: $errs->[0]{message}") if @$errs;
    return ($tree);
}

# security_issues($octets) -> { uid => { impact, title } }, or (undef, $why) for a
# BACKLOG that records an impact and cannot be read. One that records none is not
# parsed, so its format does not matter. A UID stored twice has its higher impact.
sub security_issues {
    my ($octets) = @_;
    return {} unless $octets =~ $IMPACT_LINE;
    my ($tree, $why) = _parse_for_impact($octets, 'backlog');
    return (undef, $why) unless $tree;
    my ($bad) = grep { $_->{unreadable} } _impact_faults($tree);
    return (undef, "[BACKLOG-012] line $bad->{line}: $bad->{message}") if $bad;
    my %issues;
    for my $e (@{$tree->{entries}}) {
        my $impact = entry_impact($e) // next;
        my $seen   = $issues{ valid_uid($e) };
        $issues{ valid_uid($e) } = { impact => $impact, title => $e->{title} }
            if !$seen || $IMPACT_RANK{$impact} > $IMPACT_RANK{ $seen->{impact} };
    }
    return \%issues;
}

# retired_issues($octets) -> { uid => { impact, outcome, note, title, task_num } },
# or (undef, $why), as security_issues, for a CHANGELOG. A UID stored twice reads
# as not fixed when either block says so.
sub retired_issues {
    my ($octets) = @_;
    return {} unless $octets =~ $IMPACT_COMMENT_RE;
    my ($tree, $why) = _parse_for_impact($octets, 'changelog');
    return (undef, $why) unless $tree;
    my %issues;
    for my $b (grep { defined $_->{impact} } @{ retired_blocks($tree) }) {
        return (undef, "line $b->{line}: a retired security issue has a malformed UID")
            unless $b->{uid_ok};
        next if $issues{ $b->{uid} } && $b->{outcome} eq 'fixed';
        $issues{ $b->{uid} } = { (map { $_ => $b->{$_} } qw(impact outcome note title)),
                                 task_num => $b->{entry}{task_num} };
    }
    return \%issues;
}

# The one written form of a retired block's impact. $outcome: 'fixed' | 'not fixed'.
sub retired_impact_line {
    my ($impact, $outcome) = @_;
    return "<!-- $IMPACT_KEY: $impact; $outcome -->";
}

# retired_blocks($cl_tree) -> [ { entry, sub, line_idx, end_idx, title, line,
#                                 uid_idx, uid, uid_ok, extra_uid_idx,
#                                 impact_idx, impact, outcome, impact_ok,
#                                 extra_impact_idx, note }, ... ]
#
# The impact is read only on the line directly under the UID comment, so body
# text that quotes the form cannot pass for it; one there that is malformed is
# High and not fixed. `note` is the retire note, the block's last line.
#
# The one enumerator of retired blocks: each unfenced level-4 heading directly in
# a `### Retired Backlog Items` subsection. `uid_idx` is the block's UID comment
# when it is the first non-blank line under the heading; any other unfenced UID
# comment in the block is in `extra_uid_idx` (CHANGELOG-009), never read as the
# block's UID. `uid` is what the lenient recogniser reads, so the index sees a
# variant form; `uid_ok` says whether it is the canonical written form.
sub retired_blocks {
    my ($tree) = @_;
    my @blocks;
    return \@blocks unless $tree;
    for my $e (@{$tree->{entries}}) {
        for my $sub (grep { $_->{name} eq 'Retired Backlog Items' } @{$e->{subsections}}) {
            my $lines = $sub->{body_raw};
            my $fence = fence_map($lines);
            my @mine;
            for my $i (0 .. $#$lines) {
                next if $fence->[$i];
                my ($level) = heading_of($lines->[$i]);
                next unless defined $level && $level == 4;
                push @mine, { entry => $e, sub => $sub, line_idx => $i,
                              title => heading_text($lines->[$i]), extra_uid_idx => [],
                              extra_impact_idx => [] };
            }
            for my $k (0 .. $#mine) {
                my $b = $mine[$k];
                $b->{end_idx} = $k < $#mine ? $mine[$k + 1]{line_idx} - 1 : $#$lines;
                $b->{line} = _block_line($tree, $b, $b->{line_idx});
                my $first = $b->{line_idx} + 1;
                $first++ while $first <= $b->{end_idx} && $lines->[$first] =~ /^[ \t]*\n?\z/;
                for my $i ($b->{line_idx} + 1 .. $b->{end_idx}) {
                    next if $fence->[$i] || $lines->[$i] !~ $UID_COMMENT_RE;
                    if ($i == $first) {
                        $b->{uid_idx} = $i;
                        ($b->{uid}) = $lines->[$i] =~ /<!--\s*UID\s*:\s*(.*?)\s*(?:-->|\z)/i;
                        $b->{uid_ok} = $lines->[$i] =~ /\A<!-- UID: (\S+) -->\n?\z/
                                    && $1 =~ $UID_RE ? 1 : 0;
                    }
                    else { push @{$b->{extra_uid_idx}}, $i }
                }
                for my $i ($b->{line_idx} + 1 .. $b->{end_idx}) {
                    next if $fence->[$i] || $lines->[$i] !~ $IMPACT_COMMENT_RE;
                    unless (defined $b->{uid_idx} && $i == $b->{uid_idx} + 1) {
                        push @{$b->{extra_impact_idx}}, $i;
                        next;
                    }
                    my ($impact, $outcome) =
                        $lines->[$i] =~ /\A<!-- $IMPACT_KEY: (Low|Medium|High); (fixed|not fixed) -->\n?\z/;
                    @$b{qw(impact_idx impact_ok impact outcome)} =
                        ($i, defined $impact ? 1 : 0, $impact // 'High', $outcome // 'not fixed');
                }
                my $last = $b->{end_idx};
                $last-- while $last > $b->{line_idx} && $lines->[$last] =~ /^[ \t]*\n?\z/;
                ($b->{note}) = $lines->[$last] =~ /\A<!-- Note: (.*) -->\n?\z/ unless $fence->[$last];
            }
            push @blocks, @mine;
        }
    }
    return \@blocks;
}

# The file line of a retired-subsection body line. The parser trims the blank
# lines under the subsection heading, so they are counted back from the source.
sub _block_line {
    my ($tree, $b, $idx) = @_;
    my $head = $b->{sub}{lineno} // return $b->{entry}{header_lineno} // 1;
    my $src  = $tree->{_source_lines} // [];
    my $skip = 0;
    $skip++ while defined $src->[$head + $skip] && $src->[$head + $skip] =~ /^[ \t]*\n?\z/;
    return $head + $skip + $idx + 1;
}

# uid_index($bl_tree, $cl_tree) -> { uid => [ { file, line, title, task_num }, ... ] }
#
# Every stored UID in both files, as the readers see them: BACKLOG `UID`
# metadata in any spelling, and each retired block's first-position comment.
# Either tree may be undef.
sub uid_index {
    my ($bl, $cl) = @_;
    my %idx;
    for my $e ($bl ? @{$bl->{entries}} : ()) {
        for my $m (uid_nodes($e)) {
            push @{ $idx{$m->{value}} }, { file => 'backlog', line => $m->{lineno} // $e->{header_lineno},
                                            title => $e->{title} };
        }
    }
    for my $b (@{ retired_blocks($cl) }) {
        next unless defined $b->{uid};
        push @{ $idx{$b->{uid}} }, { file => 'changelog', line => $b->{line},
                                     title => $b->{title}, task_num => $b->{entry}{task_num} };
    }
    return \%idx;
}

# GLOBAL-004: a UID stored more than once across both files.
sub validate_uid_uniqueness {
    my ($bl, $cl, $bl_path, $cl_path) = @_;
    my $idx = uid_index($bl, $cl);
    my @errors;
    for my $uid (sort keys %$idx) {
        my @at = @{ $idx->{$uid} };
        next unless @at > 1;
        my $shown = $uid =~ $UID_RE ? "UID $uid" : 'a malformed UID';
        my $where = join ', ', map {
            ($_->{file} eq 'backlog' ? $bl_path : $cl_path) . ":$_->{line}"
        } @at;
        my @live    = grep { $_->{file} eq 'backlog' } @at;
        my @retired = grep { $_->{file} eq 'changelog' } @at;
        my $fix = @live == 1 && @retired == 1 && $uid =~ $UID_RE
            ? "; a retire that stopped after writing CHANGELOG: run `backlog-manager retire"
              . " --uid=$uid --task=$retired[0]{task_num}` to finish it"
            : '; each UID must be stored once: correct the entries by hand';
        push @errors, {
            file => $at[0]{file} eq 'backlog' ? $bl_path : $cl_path, line => $at[0]{line},
            rule => 'GLOBAL-004', severity => 'error',
            message => "$shown is stored " . scalar(@at) . " times ($where)$fix",
        };
    }
    return \@errors;
}

# Source line stream + fence map. Prefers parser-cached values; falls back to
# re-serialising the tree (used when callers construct trees via mutators).
sub _file_lines_and_fence {
    my ($tree) = @_;
    return ($tree->{_source_lines}, $tree->{_source_fence})
        if $tree->{_source_lines} && $tree->{_source_fence};
    my $lines = _lines_of(serialize_tree($tree));
    return ($lines, scalar fence_map($lines));
}

sub _check_required_keys {
    my ($e, $path, $rule, $keys) = @_;
    my $title = $e->{title} // '<unknown>';
    my @errors;
    for my $key (@$keys) {
        next if defined metadata_get($e, $key);
        push @errors, {
            file => $path, line => $e->{header_lineno}, rule => $rule,
            severity => 'error',
            message  => "missing required $key field on entry: '$title'",
        };
    }
    return @errors;
}

sub _check_priority_value {
    my ($e, $path) = @_;
    my $node = metadata_node($e, 'Priority');
    return () unless $node && $node->{value} !~ $VALID_PRIORITIES;
    return {
        file => $path, line => $node->{lineno} // $e->{header_lineno},
        rule => 'BACKLOG-002', severity => 'error',
        message => "priority value '$node->{value}' is not one of {Very High, High, Medium, Low, Very Low}",
    };
}

sub _check_struck_title {
    my ($e, $path) = @_;
    return () unless $e->{title} =~ /~~|✓/;
    return {
        file => $path, line => $e->{header_lineno},
        rule => 'BACKLOG-005', severity => 'error',
        message => "struck-through entry title not permitted; use retire to move to CHANGELOG",
    };
}

# A `### Key: value` below body text is a subsection, not metadata (the leading
# block has closed), so it could sit beside a contradictory leading-block value
# and validate clean. Warn when the name starts with a KEY THE FILE USES as
# metadata (or a required one), not on the bare `Word: text` shape: prose
# headings such as `### The proposal: …` have that shape too, and a warning that
# always fires on them is learned as noise.
sub _check_metadata_shaped_subsection {
    my ($e, $path, $rule, $keys) = @_;
    return map {
        {
            file => $path, line => $_->{lineno} // $e->{header_lineno}, rule => $rule,
            severity => 'warning',
            message  => "subsection heading names a metadata key but is not in the entry's"
                      . " leading block, so it is not metadata",
        }
    } grep { $_->{name} =~ /\A([A-Z][\w\- ]*):/a && $keys->{$1} } @{$e->{subsections}};
}

# Every metadata key used anywhere in the tree, plus the kind's required keys.
sub _metadata_keys {
    my ($tree, @required) = @_;
    my %k = map { $_ => 1 } @required;
    $k{ $_->{key} } = 1 for map { @{ $_->{metadata} } } @{ $tree->{entries} };
    return \%k;
}

sub _check_subsection_order {
    my ($e, $path) = @_;
    my %rank;
    $rank{$CANONICAL_SUBSECTIONS[$_]} = $_ for 0..$#CANONICAL_SUBSECTIONS;
    my $last_rank = -1;
    for my $s (@{$e->{subsections}}) {
        my $r = $rank{$s->{name}};
        next unless defined $r;       # a non-canonical name does not end the check
        if ($r < $last_rank) {
            return {
                file => $path, line => $s->{lineno},
                rule => 'CHANGELOG-003', severity => 'error',
                message => "subsections out of order; expected " . join(' -> ', @CANONICAL_SUBSECTIONS),
            };
        }
        $last_rank = $r;
    }
    return ();
}

#==============================================================================
# Tree mutators
#==============================================================================

# Add or update a metadata field on an entry. Returns 1 on update, 0 on add.
sub set_metadata_field {
    my ($entry, $key, $value) = @_;
    die "[CWF] ERROR: set_metadata_field: undefined entry\n" unless $entry;
    if (my $node = metadata_node($entry, $key)) {
        $node->{value} = $value;
        return 1;
    }
    push @{$entry->{metadata}}, { key => $key, value => $value, lineno => undef };
    return 0;
}

sub add_entry {
    my ($tree, $entry) = @_;
    push @{$tree->{entries}}, $entry;
    return $entry;
}

sub delete_entry {
    my ($tree, $idx) = @_;
    die "[CWF] ERROR: delete_entry: index $idx out of range (have "
        . scalar(@{$tree->{entries}}) . " entries)\n"
        if $idx < 0 || $idx >= @{$tree->{entries}};
    return splice(@{$tree->{entries}}, $idx, 1);
}

sub find_all_entries_by_slug {
    my ($tree, $slug) = @_;
    my @hits;
    for (my $i = 0; $i < @{$tree->{entries}}; $i++) {
        my $e = $tree->{entries}[$i];
        my $s = generate_slug($e->{title});
        push @hits, [$e, $i] if defined $s && $s eq $slug;
    }
    return @hits;
}

sub find_all_entries_by_title {
    my ($tree, $title) = @_;
    my @hits;
    for (my $i = 0; $i < @{$tree->{entries}}; $i++) {
        push @hits, [$tree->{entries}[$i], $i]
            if $tree->{entries}[$i]{title} eq $title;
    }
    return @hits;
}

# Every `## Task <num>:` entry as [entry, idx] pairs. More than one is the
# CHANGELOG-010 state; callers refuse it rather than pick one.
sub find_changelog_entry_by_task_num {
    my ($tree, $num) = @_;
    my @hits;
    for (my $i = 0; $i < @{$tree->{entries}}; $i++) {
        my $e = $tree->{entries}[$i];
        # `eq`: a task number is a string. Under `==`, 275.1 and 275.10 collide.
        push @hits, [$e, $i] if defined $e->{task_num} && $e->{task_num} eq $num;
    }
    return @hits;
}

# Find a subsection by name within an entry. Returns the subsection hashref or
# undef. Used by retired-subsection helpers; consumers that need different
# names (none yet) reuse the same lookup.
sub _find_subsection {
    my ($entry, $name) = @_;
    for my $s (@{$entry->{subsections}}) {
        return $s if $s->{name} eq $name;
    }
    return undef;
}

# ensure_subsection($entry, $name) -> the subsection, created if absent.
#
# The one place a canonical subsection is positioned: after the last subsection
# that @CANONICAL_SUBSECTIONS ranks before it, else before the first ranked
# after it, else at the end. Unknown subsections are never reordered.
sub ensure_subsection {
    my ($entry, $name) = @_;
    if (my $existing = _find_subsection($entry, $name)) {
        return $existing;
    }
    my %rank = map { $CANONICAL_SUBSECTIONS[$_] => $_ } 0 .. $#CANONICAL_SUBSECTIONS;
    my $want = $rank{$name} // die "[CWF] ERROR: ensure_subsection: '$name' is not canonical\n";
    my $subs = $entry->{subsections};
    my ($after)  = grep { ($rank{ $subs->[$_]{name} } // $want) < $want } reverse 0 .. $#$subs;
    my ($before) = grep { ($rank{ $subs->[$_]{name} } // -1) > $want } 0 .. $#$subs;
    my $at = defined $after ? $after + 1 : $before // scalar @$subs;
    my $sub = { name => $name, lineno => undef, body_raw => [] };
    splice(@$subs, $at, 0, $sub);
    return $sub;
}

# The body's own unfenced `####` lines are demoted to `#####`: under the
# retired subsection every unfenced `####` is a block heading, and a body line
# left at level 4 would read back as a block of its own. $impact_line, from
# retired_impact_line, needs a $uid: it is read only directly under one.
sub append_retired_block_tree {
    my ($entry, $title, $body_raw, $note, $uid, $impact_line) = @_;
    die "[CWF] ERROR: append_retired_block_tree: undefined entry\n" unless $entry;
    my $sub = ensure_subsection($entry, 'Retired Backlog Items');
    my @body = @{$body_raw // []};
    trim_blank_lines(\@body);
    my $fence = fence_map(\@body);
    for my $i (0 .. $#body) {
        next if $fence->[$i];
        my ($level) = heading_of($body[$i]);
        $body[$i] =~ s/\A([ ]{0,3})####/$1#####/ if defined $level && $level == 4;
    }

    my @block;
    push @block, "\n" if @{$sub->{body_raw}};
    push @block, "#### $title\n";
    push @block, "\n", "<!-- UID: $uid -->\n" if defined $uid;
    push @block, "$impact_line\n" if defined $impact_line;
    push @block, "\n", @body if @body;
    push @block, "\n", "<!-- Note: $note -->\n" if defined $note && length $note;
    push @{$sub->{body_raw}}, @block;
    return 1;
}

#==============================================================================
# CHANGELOG bootstrap (mid-task `retire` against a not-yet-written entry)
#==============================================================================
#
# `bootstrap_changelog_entry` constructs a minimal `## Task N: <title>` node
# in-tree so `cmd_retire` can append its retired block in the same write pass.
# `resolve_task_title_from_dir` derives the title deterministically from
# `implementation-guide/N-<type>-<slug>/`, found by the shared resolver
# (resolve_num: the strict name rule, the broken-tree check, no symlinks) and
# its type checked by the one membership test, is_supported_type (Task 289.4).
# Both helpers die_user-style on any precondition failure; `cmd_retire` writes
# nothing on a failure path.

sub resolve_task_title_from_dir {
    my ($task_num) = @_;
    die "[CWF] ERROR: backlog-manager: invalid task num '"
      . (defined $task_num ? $task_num : '<undef>') . "'\n"
        unless defined $task_num && $task_num =~ /^\d+$/;
    my $root = find_git_root()
        or die "[CWF] ERROR: backlog-manager: not in a git repository\n";
    my $base = "$root/implementation-guide";
    # Two top-level directories with this number are a broken tree, which
    # stops in resolve_num as it does at every entry point.
    my $hit = eval { CWF::TaskPath::resolve_num($task_num, $base) };
    if (my $err = $@) {
        CWF::TaskPath::trap_unreadable($err);
        die "[CWF] ERROR: backlog-manager: cannot bootstrap CHANGELOG entry for Task "
          . "$task_num: cannot read the task tree " . CWF::TaskPath::diag_path("$base/") . "\n";
    }
    CWF::TaskPath::refuse_if_unsupported($hit) if $hit;
    unless ($hit && CWF::WorkflowFiles::is_supported_type($hit->{type})) {
        die "[CWF] ERROR: backlog-manager: cannot bootstrap CHANGELOG entry "
          . "for Task $task_num: no directory matching "
          . "'implementation-guide/$task_num-*/' found\n";
    }
    (my $title = $hit->{slug}) =~ tr/-/ /;
    my $bad;
    if    (length($title) == 0)              { $bad = 'empty' }
    elsif ($title =~ /:/)                    { $bad = 'contains :' }
    elsif ($title =~ /[\x00-\x08\x0a-\x1f]/) { $bad = 'contains control character' }
    if ($bad) {
        # The directory, clamped, not the title: the title is the bytes that
        # just failed a check, and this message is printed.
        my $dir = CWF::TaskLayout::clamp_name(File::Basename::basename($hit->{full_path}))
               // '(withheld)';
        die "[CWF] ERROR: backlog-manager: the title derived from implementation-guide/$dir/ "
          . "violates CHANGELOG heading constraints ($bad)\n";
    }
    return $title;
}

sub bootstrap_changelog_entry {
    my ($tree, $task_num, $title) = @_;
    my $entry = {
        type          => 'Task',
        task_num      => "$task_num",
        title         => $title,
        header_lineno => undef,
        metadata      => [
            { key => 'Status', value => 'In Progress',       lineno => undef },
            { key => 'Impact', value => 'Task in progress.', lineno => undef },
        ],
        subsections   => [
            { name => 'Retired Backlog Items', lineno => undef, body_raw => [] },
        ],
        body_raw      => [],
    };
    unshift @{$tree->{entries}}, $entry;
    return $entry;
}

1;

=encoding utf8

=head1 NAME

CWF::Backlog - Parse, validate, and edit BACKLOG.md and CHANGELOG.md

=head1 SYNOPSIS

    use CWF::Backlog qw(
        parse_backlog_tree parse_changelog_tree
        serialize_tree write_tree
        validate_backlog_tree validate_changelog_tree
        metadata_get set_metadata_field
        find_all_entries_by_slug find_all_entries_by_title
    );

    my ($tree, $global_errors) = parse_backlog_tree('BACKLOG.md');
    my $errors = validate_backlog_tree($tree, 'BACKLOG.md');
    my @hits = find_all_entries_by_slug($tree, 'add-feature-x');
    my ($entry) = ($hits[0][0]);
    set_metadata_field($entry, 'Priority', 'High');
    write_tree('BACKLOG.md', $tree);

=head1 TREE SHAPE

A parsed file is `{ intro => [@raw_lines], entries => [...] }`. Each entry
holds:

  type          => 'Task' | 'Bug'                      (BACKLOG)
  task_num      => 'string' | undef                    (CHANGELOG only; e.g. '275.3')
  title         => 'string'
  header_lineno => N
  metadata      => [ { key, value, lineno }, ... ]     (H3 `Key: value` in the leading block)
  subsections   => [ { name, lineno, body_raw }, ... ] (every other H3)
  body_raw      => [ @raw_lines ]                      (entry body)

Headings are recognised with C<CWF::MarkdownParser::heading_of>. Each level-2
`## Task:` / `## Bug:` (BACKLOG) or `## Task <num>:` (CHANGELOG, C<num> a
canonical task number: see C<canonical_task_num>) opens a new entry. Any other
level-1 or level-2 heading after the first entry is a structure error
(BACKLOG-008 / CHANGELOG-006), as is an unclosed fence or an entry heading inside
a fence (BACKLOG-009 / CHANGELOG-007). Such a tree is marked
C<_structure_invalid>, and C<write_tree> refuses it.

A level-3 heading is metadata only while the entry's B<leading block> is open:
the blank and C<### Key: value> lines directly under the entry heading. After
the first other line it is a subsection, and BACKLOG-007 / CHANGELOG-004 warn
when that subsection's name has the metadata shape.

=head1 ROUND-TRIP

`parse_*_tree → serialize_tree` is byte-identical for canonical inputs.
C<write_tree> checks it before any I/O: it re-parses its own serialisation with
C<parse_tree_string> and refuses unless that parses cleanly and serialises to the
same bytes.

=head1 SEE ALSO

L<CWF::Common>, L<CWF::ArtefactHelpers>

=cut
