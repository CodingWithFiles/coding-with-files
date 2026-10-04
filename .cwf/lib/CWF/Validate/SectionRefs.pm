package CWF::Validate::SectionRefs;
#
# CWF::Validate::SectionRefs - flag section citations that no longer resolve.
#
# Scans tracked documentation for the two forms that name one heading of
# another Markdown file:
#
#   `path/to/file.md` § "Heading"     - a section citation (glossary.md)
#   `path/to/file.md#anchor`          - a GitHub-style heading anchor
#
# and flags any whose target file resolves but whose heading does not. The
# headings of a target are obtained from the reader that a converted call site
# would itself use - cwf-markdown-reader - so the check and the fetch agree by
# construction. That is the whole point: a citation feeds a partial read, and a
# citation that stops resolving degrades silently into a whole-file read (or an
# empty one) rather than failing.
#
# Matching semantics for the `§` form are defined once, authoritatively, in
# .cwf/docs/glossary.md § "section citation": case-insensitive SUBSTRING. Citing
# a heading's leading phrase is the house idiom - `§ "Report contract"` names
# the heading "Report contract (all reviewer agents)" - and tightening this to
# an exact match would break the live citations that rely on it. Zero matches
# is a violation; so is two or more, because the fetch would return all of them.
#
# Scope is CWF-owned documentation only (.cwf/, the cwf- entries of .claude/,
# and an adopter's .cwf-skills/ staging copies). `path.md#anchor` is ordinary Markdown, so scanning a
# using project's own prose would fail their validate on text this convention
# never bound.
#
# Known gaps, recorded deliberately rather than discovered later as a false
# clean:
#   - the numeric `§N` form (a section number, not a heading) is not checked;
#     it names no heading text to resolve.
#   - the intra-file markdown-link form `[text](#anchor)` is not checked; it
#     carries no path operand, so there is no target to open.
#
# Returns a list of violation hashrefs, each with keys:
#   category, file, field, actual, expected, fix
#
# Usage:
#   use CWF::Validate::SectionRefs qw(validate);
#   my @violations = validate($git_root);
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use Cwd ();
use Encode ();
use JSON::PP ();
use List::Util ();
use CWF::Common ();
use CWF::MarkdownParser qw(fence_map);

our @EXPORT_OK = qw(validate skipped_count unscanned_files);

# Two DISTINCT coverage gaps from the last validate() call, deliberately kept
# apart. Both are reported by the caller rather than returned as violations -
# neither is a broken citation - and modules here never print.
#
#   $SKIPPED   - citations whose TARGET did not resolve inside the repository.
#   @UNSCANNED - citing FILES that could not be fully scanned: unreadable,
#                resolving outside the repository or to a non-regular file,
#                carrying an unclosed fence that blanks to end-of-file, or a
#                skill link whose body was not scanned.
#
# One number for both would send an operator hunting for a citation in the
# cases where the gap is a whole file, and would name no path to look at.
my $SKIPPED = 0;
my @UNSCANNED;
sub skipped_count   { return $SKIPPED }
sub unscanned_files { return @UNSCANNED }

# `path.md` § "Heading" - the backticked path and the quoted heading. Negated
# classes throughout (never .*), so a line with many backticks cannot drive
# catastrophic backtracking.
my $SECTION_CITATION = qr{
    ` (?<path> [^`\s]+ \.md (?: \.template )? ) `   # backticked path operand
    \s* \x{00A7} \s*                                 # section sign
    " (?<heading> [^"]+ ) "                          # quoted heading text
}xms;

# `path.md#anchor` - both inside one pair of backticks.
my $ANCHOR_CITATION = qr{
    ` (?<path> [^`\s\#]+ \.md (?: \.template )? ) \# (?<anchor> [^`\s]+ ) `
}xms;

sub validate {
    my ($git_root) = @_;

    my %headings_for;      # realpath => arrayref of heading titles, or a message
    my @violations;
    $SKIPPED = 0;
    @UNSCANNED = ();

    my ($files, $links, $why) = _scoped_files($git_root);
    return _unavailable('(scan)', 'file enumeration', $why) if !$files;

    my (%seen, @scanned);
    for my $rel (@$files) {
        # An adopter's skills are tracked symlinks, so a citing file may resolve
        # anywhere: it must stay inside the repository. The resolved path is the
        # containment check, the dedupe key and the path opened; read_regular
        # opens it no-follow and non-blocking and tests the HANDLE, so a final
        # component swapped for a link or a FIFO after the check is refused, not
        # followed or waited on. A directory component swapped in that window is
        # the residual, and needs write access to the repository.
        my $real = Cwd::abs_path("$git_root/$rel");
        if (!defined $real || !CWF::Common::path_contained($real, $git_root)) {
            push @UNSCANNED, $rel;
            next;
        }
        next if $seen{$real}++;   # one file, two tracked paths: report it once

        my ($octets) = CWF::Common::read_regular($real);
        # An in-scope document that cannot be read is coverage collapse on the
        # CITING side. Named, not just counted, so the report says what to look at.
        if (!defined $octets) { push @UNSCANNED, $rel; next }
        # Decoded: the heading match folds case and the slugger is Unicode-aware.
        my $src = Encode::decode('UTF-8', $octets);
        push @scanned, $rel;

        my ($lines, $unclosed) = _blank_fenced_lines($src);
        # An unclosed fence blanks to end-of-file, so every citation after it
        # goes unchecked. Silent, and invisible to the target-side counter.
        push @UNSCANNED, $rel if $unclosed;

        my $lineno = 0;
        for my $line (@$lines) {
            $lineno++;
            next unless $line =~ /\x{00A7}|\#/;   # cheap reject

            while ($line =~ /$SECTION_CITATION/g) {
                my ($path, $heading) = ($+{path}, $+{heading});
                my $target = _resolve($git_root, $rel, $path);
                if (!defined $target) { $SKIPPED++; next }

                my $h = _headings($git_root, $target, \%headings_for);
                if (!ref $h) {   # scalar => hard-error message
                    push @violations, _unavailable($rel, "line $lineno", $h);
                    return @violations;
                }

                my $n = grep { index(lc $_, lc $heading) >= 0 } @$h;
                next if $n == 1;
                push @violations, _violation(
                    $rel, "line $lineno", "$path \x{00A7} \"$heading\"",
                    'a citation matching exactly one heading of the target',
                    $n == 0
                        ? "No heading of $path contains \"$heading\". Correct the citation, or rename the heading and update every citation of it."
                        : "\"$heading\" matches $n headings of $path; the fetch would return all of them. Cite more of the heading text.",
                );
            }

            while ($line =~ /$ANCHOR_CITATION/g) {
                my ($path, $anchor) = ($+{path}, $+{anchor});
                my $target = _resolve($git_root, $rel, $path);
                if (!defined $target) { $SKIPPED++; next }

                my $h = _headings($git_root, $target, \%headings_for);
                if (!ref $h) {
                    push @violations, _unavailable($rel, "line $lineno", $h);
                    return @violations;
                }

                my %slugs = map { $_ => 1 } _slugs(@$h);
                next if $slugs{ lc $anchor };
                push @violations, _violation(
                    $rel, "line $lineno", "$path#$anchor",
                    'an anchor matching a heading of the target',
                    "No heading of $path slugs to \"$anchor\". Use the full slug of the heading, or cite it as \x{00A7} \"Heading\" (see .cwf/docs/glossary.md).",
                );
            }
        }
    }

    # An adopter's skill link whose body was never scanned is a whole skill of
    # citations unchecked. Matched by name, not by resolving the link: under
    # core.symlinks=false the link is a plain file and resolves nowhere.
    for my $link (@$links) {
        my ($name) = $link =~ m{([^/]+)\z};
        push @UNSCANNED, $link
            unless List::Util::any { m{\A\.cwf-skills/\Q$name\E/SKILL\.md\z} } @scanned;
    }

    return @violations;
}

# Tracked Markdown under paths CwF actually OWNS in an installed project.
#
# Not `docs/**`: that tree is maintainer-tier here and is not installed, so
# downstream it is entirely the adopter's prose. Not all of `.claude/**` either
# - an adopter's own skills and agents live beside the cwf- ones. Scoping wider
# would fail an adopter's `cwf-manage validate` on text this convention never
# bound, and a chronically red integrity gate is how sha256 and permission
# signals get trained into noise.
#
# In an adopter's repository the skills are tracked under .cwf-skills/ and
# reached through tracked symlinks .claude/skills/cwf-<name>, which git lists as
# one entry and never descends; so the staging copies are scanned directly and
# each link entry is returned for a coverage check. A link is recognised by the
# shape of the tracked path (nothing after the name), never by -l, so a
# core.symlinks=false checkout is covered too.
#
# No :(glob) magic: without it `*` crosses `/`, which `.claude/skills/cwf-*`
# relies on to list both the link entries and the files of real skill dirs.
#
# List-form invocation (no shell); -z because ls-files emits paths.
#
# Returns (\@files, \@links, undef) on success, or (undef, undef, $why) when
# the enumeration could not be trusted. An empty list from a FAILED git is
# indistinguishable from a clean tree, so the exit status is the whole contract
# here exactly as it is in _headings - a short list would report `validate: OK`
# over a scan that never happened.
sub _scoped_files {
    my ($git_root) = @_;
    my $pid = open my $fh, '-|', 'git', '-C', $git_root, 'ls-files', '-z', '--',
        '.cwf/*.md', '.cwf/*.md.template',
        '.claude/agents/cwf-*.md', '.claude/rules/cwf-*.md',
        '.claude/skills/cwf-*/*.md', '.claude/skills/cwf-*.md',
        '.cwf-skills/cwf-*/*.md', '.cwf-skills/cwf-*.md',
        '.claude/skills/cwf-*';
    # A list-form open '-|' returns a pid as soon as the FORK succeeds; an
    # execvp failure happens afterwards, in the child. So this only catches
    # fork failure, and the close below catches everything else.
    return (undef, undef, "cannot run 'git ls-files': $!") unless $pid;

    local $/ = "\0";
    my (@files, @links);
    while (my $path = <$fh>) {
        chomp $path;                 # drop the trailing NUL ($/)
        if    ($path =~ /\.md(?:\.template)?\z/)          { push @files, $path }
        elsif ($path =~ m{\A\.claude/skills/cwf-[^/]+\z}) { push @links, $path }
        # else: a non-Markdown file of a real skill directory - not scanned.
    }
    close $fh;
    my $status = $?;
    return (undef, undef, sprintf("'git ls-files' died on signal %d", $status & 127))
        if $status & 127;
    return (undef, undef, sprintf("'git ls-files' exited %d", $status >> 8))
        if $status >> 8;
    return (\@files, \@links, undef);
}

# Split into lines with fenced-block lines BLANKED, never deleted: violations
# report "line N", and deleting would shift every subsequent line number so
# every violation after the first fence would point at the wrong line.
#
# Fence semantics are deliberately IDENTICAL to cwf-markdown-reader's
# (`CWF::MarkdownParser::headings`, the `[ ]{0,3}` / same-character / at-least-as-long /
# nothing-else-on-the-closing-line rules). This changeset made fence semantics
# load-bearing - schematic citations are placed inside fences so they do not
# count - so a scanner that disagreed with the repo's own Markdown parser about
# what a fence is would eventually mask or manufacture a violation.
#
# The rule itself now lives in `CWF::MarkdownParser::fence_map` — this sub
# donated its body and became a caller. See the roster at
# `.cwf/docs/reference/cwf-markdown-reader.md#the-fence-rule-roster`.
#
# `split /^/`, not `split /\n/, -1`: the closing patterns end `[ \t]*\R?\z`, so
# a CRLF source no longer leaves a stray \r that `[ \t]*\z` could not match —
# which used to report unclosed=1 and blank every line from the opening fence to
# EOF. Either half of the change fixes that instance; only the split removes the
# class. Nothing here depended on the trailing empty field `-1` invented.
#
# Returns (\@lines, $unclosed).
sub _blank_fenced_lines {
    my ($src) = @_;
    my @lines = split /^/, $src;
    my ($fence, $unclosed) = fence_map(\@lines);
    my @out = map { $fence->[$_] ? '' : $lines[$_] } 0 .. $#lines;
    return (\@out, $unclosed);
}

# Repo-relative first, then sibling of the citing file. Containment is the
# house predicate CWF::Common::path_contained - it resolves both sides with
# Cwd::abs_path, so it defeats `..` AND a symlinked directory component (which
# a lexical File::Spec->canonpath would not), and it treats an unresolvable
# path as NOT contained. Returns undef (caller counts a skip) rather than
# opening anything outside the root.
sub _resolve {
    my ($git_root, $citing_rel, $path) = @_;

    my ($dir) = $citing_rel =~ m{\A(.*)/[^/]+\z};
    for my $cand ("$git_root/$path", defined $dir ? "$git_root/$dir/$path" : ()) {
        next unless -f $cand;
        next unless CWF::Common::path_contained($cand, $git_root);
        my $real = Cwd::abs_path($cand);   # memoisation key: never the cited string
        return $real if defined $real;
    }
    return undef;
}

# Heading titles of one target, memoised on its REALPATH (never on the cited
# string - two citations can spell the same file differently). Returns an
# arrayref on success, or a plain string carrying the hard-error message.
sub _headings {
    my ($git_root, $target, $cache) = @_;
    return $cache->{$target} if exists $cache->{$target};

    my $reader = "$git_root/.cwf/scripts/command-helpers/cwf-markdown-reader";
    # Never a bare command name: in list-form open '-|' that is an execvp PATH
    # lookup, i.e. a PATH-hijack surface inside the integrity gate.
    if (!-x $reader) {
        return $cache->{$target} =
            "cwf-markdown-reader is not present or not executable at $reader";
    }

    my $pid = open my $fh, '-|', $reader, 'sections', '--json', '--', $target;
    if (!$pid) {
        return $cache->{$target} = "cannot run cwf-markdown-reader: $!";
    }
    binmode $fh, ':encoding(UTF-8)';
    my $out = do { local $/; <$fh> };
    # TemplateRefs discards close's status; here it is the exit code, so it is
    # the whole contract. stderr is inherited by design - the child's message
    # has already reached the terminal, so do not try to quote it.
    close $fh;
    my $status = $?;

    if ($status & 127) {
        return $cache->{$target} =
            sprintf('cwf-markdown-reader died on signal %d reading %s', $status & 127, $target);
    }
    my $code = $status >> 8;
    # 0 = headings found; 1 = the file has none, which is a legitimate EMPTY
    # set (citations into it are then genuine violations, not skips). >= 2 is a
    # read failure and must never read as "no headings".
    if ($code >= 2) {
        return $cache->{$target} =
            "cwf-markdown-reader exited $code reading $target";
    }

    my $data = eval { JSON::PP->new->utf8(0)->decode(defined $out ? $out : '[]') };
    # A decode failure is a hard error, not a skip. No regex scraping: the
    # reader escapes \\, \" and \uXXXX, so a scrape silently fabricates or
    # loses headings containing a quote or a backslash.
    #
    # Tested on the RESULT, not on $@: a false-but-defined error and $@ being
    # clobbered by a destructor during unwind are both real, and `eval` returns
    # undef on failure regardless, so the result test is the reliable half and
    # is sufficient on its own.
    if (ref $data eq 'ARRAY') {
        return $cache->{$target} = [ map { $_->{title} } grep { ref $_ eq 'HASH' && defined $_->{title} } @$data ];
    }
    return $cache->{$target} =
        "cwf-markdown-reader produced unparseable JSON for $target";
}

# GitHub heading slugs: lowercase, drop everything that is not a word
# character, a space or a hyphen, then spaces to hyphens. Duplicate headings
# take -1, -2, ... No /a: GitHub's slugger is Unicode-aware, which is only
# meaningful because the text was decoded.
#
# Deliberately NOT CWF::Common::generate_slug: that one is ASCII-only
# (s/[^a-z0-9 -]//g), collapses hyphen runs, has no duplicate-suffix rule, and
# carries a shared-ownership note binding it to template-copier-v2.1 and
# backlog-manager. Widening it to serve this would change those callers.
sub _slugs {
    my (@titles) = @_;
    my (%seen, @slugs);
    for my $t (@titles) {
        my $s = lc $t;
        $s =~ s/[^\w\s-]//g;
        $s =~ s/\s/-/g;
        my $n = $seen{$s}++;
        push @slugs, $n ? "$s-$n" : $s;
    }
    return @slugs;
}

sub _violation {
    my ($file, $field, $actual, $expected, $fix) = @_;
    return {
        category => 'SECTION_REFS',
        file     => $file,
        field    => $field,
        actual   => $actual,
        expected => $expected,
        fix      => $fix,
    };
}

# The checker itself being unusable is a different subject from a citation
# being wrong, and the message must say so. Returned rather than died: a die
# here would abort cwf-manage's whole aggregation and suppress the other nine
# reports - including the Security report that would explain WHY the reader is
# missing or altered.
sub _unavailable {
    my ($file, $field, $why) = @_;
    return {
        category => 'SECTION_REFS',
        file     => $file,
        field    => "$field (checker unavailable)",
        actual   => $why,
        expected => 'a working cwf-markdown-reader, so section citations can be checked',
        fix      => 'Repair or restore .cwf/scripts/command-helpers/cwf-markdown-reader, then re-run validate. Section citations are UNCHECKED until then.',
    };
}

1;
