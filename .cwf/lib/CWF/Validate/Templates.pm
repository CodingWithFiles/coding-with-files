package CWF::Validate::Templates;
#
# CWF::Validate::Templates - Validate task-type template symlink structure
#
# Checks that every entry under .cwf/templates/<type>/ (for each
# supported task type) is a symlink resolving exactly to the
# corresponding entry in .cwf/templates/pool/. Catches the
# symlink-resolution bug in cwf-manage update (regular file where
# symlink expected) and hand-edit errors (wrong pool target,
# dangling link, escaping target).
#
# Returns a list of violation hashrefs, each with keys:
#   category, file, field, actual, expected, fix
#
# Usage:
#   use CWF::Validate::Templates qw(validate);
#   my @violations = validate($git_root);
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::WorkflowFiles::V21 qw(supported_types);
use CWF::WorkflowFiles ();

our @EXPORT_OK = qw(validate);

sub validate {
    my ($git_root) = @_;
    my @violations;
    for my $type (supported_types()) {
        my $dir = "$git_root/.cwf/templates/$type";
        next unless -d $dir;
        opendir(my $dh, $dir)
            or die "[CWF] Validate::Templates: cannot opendir $dir: $!\n";
        my @names = sort grep { $_ ne '.' && $_ ne '..' } readdir($dh);
        closedir $dh;
        for my $name (@names) {
            my $path = "$dir/$name";
            # There are TWO untrusted inputs here — the entry name and, below,
            # the symlink target — and every field that carries either into a
            # report is built from its escaped form. cwf-manage prints 'file',
            # 'actual' and 'expected' one per line with no escaping of its own,
            # and both a readdir name and a readlink target may legally contain
            # a newline, which would forge a whole extra violation record in
            # output the conventions treat as agent-read and
            # security-signalling.
            my $safe = _escape($name);
            my $rel  = ".cwf/templates/$type/$safe";

            # The phase set is derived by filtering this directory through
            # phase_entry_name, so an entry whose name fails that filter is
            # dropped from the workflow without a word. Flagging it here is
            # what stops the drop being silent — and it calls the same
            # predicate the producer does, so the pattern is not restated.
            #
            # No 'ln -sfn' fix string for this category: _v interpolates the
            # entry name into an unquoted shell command, and this is the one
            # category whose trigger condition selects for odd names — a name
            # carrying a quote or a ';' would yield a copy-pasteable command.
            # The name appears only as escaped display text, never in a fix.
            unless (defined CWF::WorkflowFiles::phase_entry_name($name)) {
                push @violations, _v($rel, 'entry-name', $safe,
                    'a phase template named <a-j>-<slug>.md.template',
                    "Remove or rename the offending entry in .cwf/templates/$type/ — it is not a workflow phase template and is dropped when the phase set is derived.");
                next;
            }

            lstat($path);
            if (!-l _) {
                push @violations, _v($rel, 'type',
                    (-d _ ? 'directory' : 'regular file'),
                    "symlink to ../pool/$name",
                    "Re-run 'cwf-manage update' to restore symlinks, or 'ln -sfn ../pool/$name .cwf/templates/$type/$name'.");
                next;
            }
            my $link = readlink($path)
                // die "[CWF] Validate::Templates: readlink $path failed: $!\n";
            # Single pattern check: anything other than the exact form
            # "../pool/<name>" is a violation. This subsumes:
            #   - wrong basename within pool/  ("../pool/other.template")
            #   - subdirectory within pool/    ("../pool/sub/<name>")
            #   - escape outside pool/         ("../../etc/passwd")
            #   - absolute target              ("/etc/passwd")
            my $expected_link = "../pool/$name";
            if ($link ne $expected_link) {
                # The RAW link decides; only the ESCAPED link is reported. A
                # symlink target is the easier of the two injection carriers —
                # it needs no odd filename at all — and this category predates
                # the entry-name one, so its trigger is an ordinary wrong
                # target rather than a planted name.
                my $resolved = "$dir/$link";
                my $field    = (-e $resolved) ? 'pool-name' : 'target';
                # $name is bounded by the entry-name check above, which `next`s
                # on anything outside [a-j]-[a-z-]+\.md\.template — no quote,
                # ';', '$', backtick, space or newline can reach this command.
                # The safety is POSITIONAL: move that check, or report an
                # entry-name problem without `next`ing, and this re-opens.
                my $hint     = ($field eq 'target')
                    ? "Re-run 'cwf-manage update'."
                    : "Re-symlink: 'ln -sfn ../pool/$name .cwf/templates/$type/$name'.";
                push @violations, _v($rel, $field,
                    _escape($link), $expected_link, $hint);
            }
        }
    }
    return @violations;
}

# Render an untrusted string safe for a line-oriented report: control
# characters (newline above all) become a visible \xNN escape rather than real
# bytes. Applied to both untrusted inputs — the entry name and the symlink
# target. It changes nothing that is printed by a healthy tree; it exists for
# the categories whose trigger condition is precisely "this value is wrong".
sub _escape {
    my ($name) = @_;
    $name =~ s/([\x00-\x1f\x7f])/sprintf('\\x%02x', ord $1)/ge;
    return $name;
}

sub _v {
    my ($rel, $field, $actual, $expected, $fix) = @_;
    return { category => 'TEMPLATES', file => $rel,
             field => $field, actual => $actual,
             expected => $expected, fix => $fix };
}

1;
