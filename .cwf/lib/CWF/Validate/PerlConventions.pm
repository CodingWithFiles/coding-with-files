package CWF::Validate::PerlConventions;
#
# CWF::Validate::PerlConventions - Perl convention checker
#
# Walks .cwf/scripts/ and .cwf/lib/CWF/ and asserts the conventions in:
#
#   - Universal Perl rules:  docs/conventions/perl.md
#   - Git path-handling:     docs/conventions/git-path-output.md
#   - Phase-set contract:    .cwf/docs/abstractions/central-template-pool.md
#
# Rules:
#
#   - Source-pragma:  every Perl file (script or module) declares 'use utf8;'
#                     unconditionally. Enforced on all files, regardless of
#                     whether non-ASCII bytes are currently present, so that
#                     adding a literal later cannot silently produce double-
#                     encoded output under PERL5OPT=-CDSLA (the Task 115
#                     failure mode).
#   - Shebang:        every Perl script in scan roots uses '#!/usr/bin/env perl'.
#                     Hardcoded '-C' flags on the kernel shebang line are
#                     rejected. Runtime I/O flags belong in PERL5OPT
#                     (the canonical value is '-CDSLA').
#   - Git -z:         any script that *captures* output from a path-emitting
#                     git subcommand (status, diff, ls-files, diff-tree,
#                     diff-index) passes -z to that invocation.
#   - Phase set:      no file calls get_workflow_files; the phase set is read
#                     through phase_set, which reports whether it could be
#                     determined at all. Exemptions in %PHASE_SET_EXEMPT.
#
# Files in @GRANDFATHERED are exempted from the Git -z rule only (not from
# the source-pragma or shebang rules). The allowlist is hard-coded to
# prevent comment-marker bypass — adding entries requires editing this file
# and is therefore visible in code review.
#
# Usage:
#   use CWF::Validate::PerlConventions qw(validate);
#   my @violations = validate($git_root);
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Find ();
use File::Spec;

our @EXPORT_OK = qw(validate);

# Files that predate the convention. Each entry is a path relative to git_root.
# Adding to this list is intentionally a source edit — visible in code review.
our @GRANDFATHERED = (
    '.cwf/scripts/hooks/stop-stale-status-detector',
);

# Subtrees to scan, relative to git_root.
our @SCAN_ROOTS = ('.cwf/scripts', '.cwf/lib/CWF');

# Files permitted to call get_workflow_files directly. Same idiom and same
# reasoning as @GRANDFATHERED: hard-coded, so adding one is a source edit
# visible in review rather than a comment marker anybody can drop in.
#
# These are not legacy — each has a stated reason to sit below the contract:
#   V20.pm             its own phase_set is the wrapper; this is the callee.
#   TemplateRefs.pm    a validator that must fail CLOSED on an unreadable
#                      template tree, and already dies of its own accord. The
#                      contract's "never dies" is the wrong behaviour there.
#
# NOT listed, deliberately: WorkflowFiles/V21.pm, TaskState.pm, and this file.
# V21 names the function only in its SYNOPSIS and =head2, both of which the POD
# stripper removes before the match; TaskState no longer calls it at all; and
# this file's own mentions are comments (stripped) or message strings written
# without parentheses, so none is call-shaped. An exemption that protects
# nothing is a claim about the code that stops being true quietly — and the
# enforcing file exempting itself is the worst place to keep a blind spot.
our %PHASE_SET_EXEMPT = map { $_ => 1 } (
    '.cwf/lib/CWF/WorkflowFiles/V20.pm',
    '.cwf/lib/CWF/Validate/TemplateRefs.pm',
);

# Path-emitting git subcommands the convention applies to.
my $PATH_CMDS = qr/status|diff|ls-files|diff-tree|diff-index/;

sub validate {
    my ($git_root) = @_;
    my %allow = map { $_ => 1 } @GRANDFATHERED;
    my @violations;

    for my $root (@SCAN_ROOTS) {
        my $abs = "$git_root/$root";
        next unless -d $abs;
        File::Find::find({
            no_chdir => 1,
            wanted   => sub {
                return unless -f $File::Find::name;
                my $rel = File::Spec->abs2rel($File::Find::name, $git_root);
                _check_file($File::Find::name, $rel, \%allow, \@violations);
            },
        }, $abs);
    }

    return @violations;
}

sub _check_file {
    my ($abs, $rel, $allow, $violations) = @_;

    my $src = _slurp($abs);
    return unless defined $src;

    my ($first_line) = $src =~ /\A([^\n]*)/;
    $first_line //= '';
    my $is_script = $first_line =~ m{\A\#!\S*/(?:env\s+)?perl\b};
    my $is_module = $src =~ /^package\s+CWF::/m;
    return unless $is_script || $is_module;

    my $code = _strip_pod_and_comments($src);

    # Preamble: 'use strict' and 'use warnings'. Checked because the utf8
    # remediation below tells the author to add the pragma "after 'use strict;
    # use warnings;'" — a rule that presupposed a preamble nothing inspected.
    # It matters most for a file vendored from outside the repo, where house
    # preamble discipline is an assumption rather than an inheritance.
    for my $pragma (qw(strict warnings)) {
        next if $src =~ /^use\s+$pragma\s*;/m;
        push @$violations, _violation(
            $rel, "use_$pragma",
            '(missing)', "use $pragma;",
            "Add 'use $pragma;' to $rel — every CWF Perl file compiles under both.",
        );
    }

    # Source-pragma: every Perl file must declare 'use utf8;', regardless of
    # whether non-ASCII bytes are currently present. Default-on prevents the
    # latent failure where a future literal silently double-encodes.
    if ($src !~ /^use\s+utf8\s*;/m) {
        push @$violations, _violation(
            $rel, 'use_utf8',
            '(missing)', 'use utf8;',
            "Add 'use utf8;' after 'use strict; use warnings;' in $rel — every CWF Perl file declares the source pragma unconditionally so future non-ASCII literals cannot silently double-encode under PERL5OPT=-CDSLA.",
        );
    }

    # Phase-set contract: call phase_set, not get_workflow_files.
    #
    # get_workflow_files returns a bare arrayref, so an EMPTY set and one that
    # could NOT BE DETERMINED arrive as the same value. CWF::SubtaskGate read
    # the first as "this child is terminal" and opened the parent's closure gate
    # on the second (Task 264). phase_set carries `determined` and cannot be
    # read that way by accident.
    #
    # This is the only guard on the three consumers that reach a version backend
    # directly rather than through CWF::TaskState, where the compile-time export
    # list would have caught them.
    #
    # Call-shaped, not name presence: a `sub` definition, a qw() export entry
    # and a POD mention all lack the paren, and the match runs against
    # comment-and-POD-stripped source so a comment cannot satisfy it either.
    if ($code =~ /\bget_workflow_files\s*\(/ && !$PHASE_SET_EXEMPT{$rel}) {
        push @$violations, _violation(
            $rel, 'phase_set_contract',
            # No parentheses in either literal. With them, this very string is
            # the only text in the file matching the rule's own pattern, and the
            # file has to exempt itself from the rule it enforces — a blind spot
            # bought for two characters.
            'a get_workflow_files call', 'a phase_set call',
            "Call phase_set instead of get_workflow_files in $rel — a bare arrayref cannot distinguish an empty phase set from one that could not be determined, and consumers read the first as 'terminal' (see .cwf/docs/abstractions/central-template-pool.md).",
        );
    }

    return unless $is_script;

    # Shebang: every Perl script in scan roots uses '#!/usr/bin/env perl'.
    # Hardcoded -C flags on the kernel shebang line fail two ways: kernel
    # shebang-argv parsing variance across platforms, and "too late for
    # -CDSLA" when PERL5OPT already supplies some -C flags (Task 137).
    # Runtime I/O flags belong in PERL5OPT.
    if ($first_line !~ m{\A\#!/usr/bin/env perl\s*\z}) {
        push @$violations, _violation(
            $rel, 'shebang',
            $first_line, '#!/usr/bin/env perl',
            "Change shebang to '#!/usr/bin/env perl' in $rel — kernel-line -C flags are unportable across kernels and conflict with PERL5OPT. Set PERL5OPT=-CDSLA in your environment for UTF-8 I/O and \@ARGV decoding (see docs/conventions/perl.md).",
        );
    }

    return if $allow->{$rel};

    # Git output-capture: scripts only. Grandfathered files bypass this rule.
    my @captures = _find_git_captures($code);
    for my $cap (@captures) {
        next if _has_z($cap);
        push @$violations, _violation(
            $rel, 'git_z',
            _summarise($cap), 'invocation including -z',
            "Add '-z' to the git invocation in $rel; path-emitting git subcommands must be NUL-separated (see docs/conventions/git-path-output.md).",
        );
    }

    return;
}

sub _slurp {
    my ($path) = @_;
    open my $fh, '<:raw', $path or return;
    local $/;
    my $c = <$fh>;
    close $fh;
    return $c;
}

# Strip POD blocks (=head1 ... =cut) and #-comments, preserving the shebang
# and string literals well enough for the regex-based checks below. This is
# heuristic, not a full Perl parser — good enough for an audit-grade check.
sub _strip_pod_and_comments {
    my ($src) = @_;

    $src =~ s/^=\w+.*?^=cut\s*$//msg;

    my @out;
    my @lines = split /\n/, $src, -1;
    for my $i (0 .. $#lines) {
        my $ln = $lines[$i];
        if ($i == 0 && $ln =~ /\A\#!/) {
            push @out, $ln;
            next;
        }
        # Drop only obvious comments: line starts with optional whitespace
        # then '#'. Inline trailing comments after code are left in place to
        # avoid mangling regex literals like qr/#/, which are rare in our
        # scripts but possible.
        $ln = '' if $ln =~ /\A\s*\#/;
        push @out, $ln;
    }
    return join "\n", @out;
}

# Find captured git invocations of path-emitting subcommands. Returns the
# matched substrings so the caller can run -z presence checks on each.
sub _find_git_captures {
    my ($code) = @_;
    my @hits;

    # qx{...} / qx(...) / qx[...]
    while ($code =~ /(qx\s*\{[^}]*\bgit\s+(?:$PATH_CMDS)\b[^}]*\})/sg) {
        push @hits, $1;
    }
    while ($code =~ /(qx\s*\([^)]*\bgit\s+(?:$PATH_CMDS)\b[^)]*\))/sg) {
        push @hits, $1;
    }
    while ($code =~ /(qx\s*\[[^\]]*\bgit\s+(?:$PATH_CMDS)\b[^\]]*\])/sg) {
        push @hits, $1;
    }

    # Backticks
    while ($code =~ /(`[^`]*\bgit\s+(?:$PATH_CMDS)\b[^`]*`)/sg) {
        push @hits, $1;
    }

    # open ... '-|' ... 'git' ... 'status'|... up to the next ';'. Captures
    # both forms — open(my $fh, '-|', 'git', ...) and the bareword
    # open my $fh, '-|', 'git', ... — by terminating on the statement
    # boundary instead of the closing paren. Either form is valid Perl;
    # bounding on ';' keeps both in scope without a parens-counting parser.
    while ($code =~ /(open\s*\(?[^;]*?['"]-\|['"][^;]*?['"]git['"][^;]*?['"](?:$PATH_CMDS)['"][^;]*)(?=;|\z)/sg) {
        push @hits, $1;
    }

    return @hits;
}

# True if the captured statement contains -z as a token in any quote style.
sub _has_z {
    my ($cap) = @_;
    return 1 if $cap =~ /(?<![\w-])-z(?![\w-])/;
    return 0;
}

# Compress whitespace/newlines so the violation actual-value stays on one line.
sub _summarise {
    my ($s) = @_;
    $s =~ s/\s+/ /g;
    $s =~ s/\A\s+|\s+\z//g;
    return length($s) > 120 ? substr($s, 0, 117) . '...' : $s;
}

sub _violation {
    my ($file, $field, $actual, $expected, $fix) = @_;
    return {
        category => 'CONVENTIONS',
        file     => $file,
        field    => $field,
        actual   => $actual,
        expected => $expected,
        fix      => $fix,
    };
}

1;
