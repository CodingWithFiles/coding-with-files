package CWF::Validate::TemplateRefs;
#
# CWF::Validate::TemplateRefs - flag orphaned workflow-template references.
#
# Scans tracked *.md/*.pl/*.pm source for tokens shaped like a workflow
# template filename (a letter a-j, a hyphen, a lowercase phase phrase, then
# the .md suffix) and flags any token that matches no known template name in
# any supported workflow version (v1.0/v2.0/v2.1). This catches references
# orphaned by a template rename, and typos, while NOT false-positiving on
# legitimate backward-compat mentions (those use names that ARE known to some
# version, so they pass).
#
# Why "known to ANY version" rather than "current version only": current
# skills and lib modules deliberately reference older names for backward
# compatibility (e.g. a skill that opens the v2.1 file "or" the v2.0 file).
# A current-only rule would drown in false positives; the same token is both
# a valid back-compat mention and a potential stale reference, separable only
# by intent a linter cannot read. So we only assert the weaker, reliable
# invariant: every template-shaped reference names a real template somewhere.
#
# Scope excludes implementation-guide/ (task instances, not references; also
# holds historical v2.0 task files) and BACKLOG.md/CHANGELOG.md (append-only
# history exempt from reference rules per docs/conventions/cross-doc-references.md;
# they quote deprecated names verbatim as historical record).
#
# Returns a list of violation hashrefs, each with keys:
#   category, file, field, actual, expected, fix
#
# Usage:
#   use CWF::Validate::TemplateRefs qw(validate);
#   my @violations = validate($git_root);
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Spec;
use CWF::WorkflowFiles ();
use CWF::TaskLayout ();

our @EXPORT_OK = qw(validate);

# Template-shaped token, boundary-anchored. The left look-behind rejects the
# tail of a longer hyphenated filename (e.g. "retrospective-extras.md" or a
# "cwf-"-prefixed agent/skill doc), so we never match an embedded substring;
# the right look-ahead rejects trailing filename characters (e.g. ".md5").
my $TOKEN = qr/(?<![A-Za-z0-9-])([a-j]-[a-z][a-z-]*\.md)(?![A-Za-z0-9])/;

sub validate {
    my ($git_root) = @_;
    my %known = _known_names($git_root);
    my @violations;

    my ($files, $why) = _scoped_files($git_root);
    if (!$files) {
        # Fail closed. An empty file list from a FAILED git is indistinguishable
        # from a clean tree, so reporting no violations here would report
        # "validate: OK" over a scan that never ran. Returned rather than died,
        # so cmd_validate's other nine reports survive.
        return {
            category => 'TEMPLATE_REFS',
            file     => '(scan)',
            field    => 'file enumeration',
            actual   => $why,
            expected => 'a working git, so template references can be checked',
            fix      => 'Repair the repository or the git installation, then re-run validate. Template references are UNCHECKED until then.',
        };
    }

    for my $rel (@$files) {
        my $src = _slurp("$git_root/$rel");
        next unless defined $src;
        my $lineno = 0;
        # Scan-only: $TOKEN cannot reach a retained terminator, so this is
        # converted for one line model rather than to fix anything. It is one of
        # the two validators whose output genuinely is "line N", and the counter
        # is unaffected — `split /^/` produces the same lines minus the trailing
        # empty field that `-1` invented, and nothing here counted that.
        for my $line (split /^/, $src) {
            $lineno++;
            while ($line =~ /$TOKEN/g) {
                my $tok = $1;
                next if $known{$tok};
                push @violations, _violation(
                    $rel, "line $lineno", $tok,
                    'a template name known to some workflow version',
                    "Reference a current template name (see .cwf/templates/pool/) or remove the stale reference in $rel.",
                );
            }
        }
    }

    return @violations;
}

# KNOWN = pool basenames + every name reported by the v2.1 and v2.0 file maps
# (over all supported task types) + both sides of the v1.0->v2.0 migration map.
# All sources are derived at runtime; nothing is hard-coded.
sub _known_names {
    my ($git_root) = @_;
    my %known;

    my $pool = "$git_root/.cwf/templates/pool";
    if (opendir my $dh, $pool) {
        while (my $e = readdir $dh) {
            $known{$1}++ if $e =~ /\A(.+)\.template\z/;   # "a-task-plan.md.template" -> "a-task-plan.md"
        }
        closedir $dh;
    }

    # One owner call, not two direct backend calls (Task 265, D5b). This
    # validator asks the UNION question — is this name a workflow file at all —
    # rather than the per-directory question the rest of CWF::TaskLayout
    # answers, so the union is what it gets. The fail-closed assertion below is
    # what makes deriving this safe rather than listing it.
    $known{$_}++ for @{ CWF::TaskLayout::phase_names_union() };

    # workflow_file_mappings() returns an arrayref of {old,new} hashrefs; one
    # entry has an empty 'old' (no v1.0 predecessor), so guard on length.
    for my $m (@{ CWF::WorkflowFiles::workflow_file_mappings() }) {
        $known{$m->{old}}++ if length $m->{old};
        $known{$m->{new}}++ if length $m->{new};
    }

    # Fail-closed: this is an enforcement gate, so a derivation bug that
    # under-populates KNOWN must fail loudly rather than silently pass every
    # reference. Assert a minimum from each era we depend on.
    for my $must (qw(a-task-plan.md f-implementation-exec.md e-testing.md)) {
        die "[CWF] Validate::TemplateRefs: KNOWN set missing '$must'; name derivation is broken — refusing to run (would pass everything).\n"
            unless $known{$must};
    }

    return %known;
}

# Tracked *.md/*.pl/*.pm, excluding task instances and append-only history.
# List-form invocation (no shell); -z because ls-files emits paths.
#
# Returns (\@files, undef) on success, or (undef, $why) when the enumeration
# could not be trusted. The exit status is the whole contract: a list-form
# open '-|' returns a pid as soon as the FORK succeeds, so an execvp failure -
# a missing git, a non-repo root, a rejected pathspec - happens afterwards in
# the child and leaves this looking like a clean, empty tree.
sub _scoped_files {
    my ($git_root) = @_;
    my $pid = open my $fh, '-|', 'git', '-C', $git_root, 'ls-files', '-z', '--',
        '*.md', '*.pl', '*.pm',
        ':!implementation-guide', ':!BACKLOG.md', ':!CHANGELOG.md';
    return (undef, "cannot run 'git ls-files': $!") unless $pid;

    local $/ = "\0";
    my @files;
    while (my $path = <$fh>) {
        chomp $path;                 # drop the trailing NUL ($/)
        push @files, $path if length $path;
    }
    close $fh;
    my $status = $?;
    return (undef, sprintf("'git ls-files' died on signal %d", $status & 127))
        if $status & 127;
    return (undef, sprintf("'git ls-files' exited %d", $status >> 8))
        if $status >> 8;
    return (\@files, undef);
}

sub _slurp {
    my ($path) = @_;
    open my $fh, '<:raw', $path or return;
    local $/;
    my $c = <$fh>;
    close $fh;
    return $c;
}

sub _violation {
    my ($file, $field, $actual, $expected, $fix) = @_;
    return {
        category => 'TEMPLATE_REFS',
        file     => $file,
        field    => $field,
        actual   => $actual,
        expected => $expected,
        fix      => $fix,
    };
}

1;
