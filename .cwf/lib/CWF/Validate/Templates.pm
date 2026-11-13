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
# Two levels of check, and the split is why validate does not simply loop
# classify_entry:
#   - PER ENTRY (classify_entry): categories 'entry-name', 'type', 'pool-name',
#     'target'. Each is a property of one entry on its own.
#   - PER DIRECTORY (validate): category 'phase-letter'. No single entry is
#     wrong when two of them claim the same workflow phase; the pair is, and a
#     per-entry classifier cannot see it.
#
# Returns a list of violation hashrefs, each with keys:
#   category, file, field, actual, expected, fix
#
# Usage:
#   use CWF::Validate::Templates qw(validate classify_entry);
#   my @violations = validate($git_root);
#   my $v = classify_entry($type_dir, $type, $entry_name);
#     Returns the violation hashref, or a bare `return;` when the entry is
#     valid — the EMPTY LIST in list context, undef in scalar context.
#     $type must be basename($type_dir); it is used only for display.
#     THROWS if readlink fails on an entry lstat has confirmed is a symlink.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::WorkflowFiles::V21 qw(supported_types);
use CWF::WorkflowFiles ();

our @EXPORT_OK = qw(validate classify_entry);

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
            my $v = classify_entry($dir, $type, $name);
            push @violations, $v if $v;
        }
        # Set-level, so it cannot live in classify_entry: no single entry is
        # wrong when two of them claim the same phase letter — the pair is.
        # Fully qualified to match the phase_entry_name call below; this
        # module's `use CWF::WorkflowFiles ()` imports nothing, deliberately.
        my $safe_type = _escape($type);
        for my $dup (CWF::WorkflowFiles::duplicate_phase_letters(@names)) {
            my ($letter, $colliding) = @$dup;
            # Escape per name, THEN join. Note what actually holds the
            # separator: _escape substitutes only [\x00-\x1f\x7f], so a
            # literal ", " survives it in either order — the defence is the
            # NAME BOUND, not the escape. Every name here matched
            # \A[a-j]-[a-z-]+\.md\.template\z, so it cannot contain a comma at
            # all. Widen that input and the separator needs a real defence.
            #
            # No 'ln -sfn' fix string. The trigger condition is two entries the
            # repo author chose, so their names are not bounded the way the
            # later categories' are; the fix names the route in prose, as the
            # entry-name category does.
            push @violations, _v(".cwf/templates/$safe_type/", 'phase-letter',
                join(', ', map { _escape($_) } @$colliding),
                'one entry per phase letter',
                "Phase letter '$letter' is claimed more than once in .cwf/templates/$safe_type/. Remove or rename all but one of the listed entries.");
        }
    }
    push @violations, _cross_type_letters($git_root);
    push @violations, _compat_links($git_root);
    return @violations;
}

# The doc paths renamed by Task 306, kept as relative same-directory symlinks so
# a link or a memory naming the old path still resolves. Permanent. cwf-manage
# validate checks only the files it records, so a retargeted or missing link
# would otherwise be invisible: each must be a symlink whose readlink is exactly
# its target, and the target must exist. Same lstat/readlink shape as
# classify_entry; a fixed table, so nothing here comes from the tree.
my %COMPAT_LINKS = (
    '.cwf/docs/workflow/workflow-steps'    => 'phases',
    '.cwf/docs/workflow/workflow-steps.md' => 'phases.md',
);

sub _compat_links {
    my ($git_root) = @_;
    return () unless -d "$git_root/.cwf/docs/workflow";
    my @violations;
    for my $rel (sort keys %COMPAT_LINKS) {
        my $want = $COMPAT_LINKS{$rel};
        my $path = "$git_root/$rel";
        my $fix  = "Restore the compatibility link: 'ln -sfn $want $rel' (from the repository root,"
                 . " after removing whatever is there), or re-run 'cwf-manage update'.";
        lstat($path);
        if (!-l _) {
            push @violations, _v($rel, 'compat-link',
                (-d _ ? 'directory' : -e _ ? 'regular file' : 'absent'), "symlink to $want", $fix);
            next;
        }
        my $link = readlink($path)
            // die "[CWF] Validate::Templates: readlink $path failed: $!\n";
        if ($link ne $want) {
            push @violations, _v($rel, 'compat-link', _escape($link), "symlink to $want", $fix);
            next;
        }
        push @violations, _v($rel, 'compat-link', "dangling link to $want",
                             "symlink to an existing $want", $fix)
            unless -e $path;
    }
    return @violations;
}

# ACROSS type directories (Task 286): two different pool-linked names sharing a
# letter. A recorded phase set is checked against the version's vocabulary — the
# union of every type's pool-linked names (CWF::TaskLayout::version_vocabulary) —
# so a letter meaning two phases in two types would let a record carry both. The
# per-directory check above cannot see it. Read through the vocabulary's own
# reader, so the two cannot disagree about which names count. A clash inside
# one directory is left to the per-directory check.
sub _cross_type_letters {
    my ($git_root) = @_;
    my %types_of;                                   # letter -> name -> [types]
    for my $type (supported_types()) {
        my $set = CWF::WorkflowFiles::pool_linked_names_from_dir("$git_root/.cwf/templates", $type);
        next unless $set->{determined};
        for my $name (@{ $set->{files} }) {
            push @{ $types_of{ CWF::WorkflowFiles::phase_letter_of($name) }{$name} }, $type;
        }
    }

    my @violations;
    for my $letter (sort keys %types_of) {
        my $names = $types_of{$letter};
        next unless keys %$names > 1;
        my %types = map { $_ => 1 } map { @$_ } values %$names;
        next unless keys %types > 1;
        # Names matched phase_entry_name and types come from supported_types(),
        # so neither can carry a separator or control byte into the report.
        my $actual = join '; ', map { "$_ (" . join(', ', @{ $names->{$_} }) . ')' }
                                sort keys %$names;
        push @violations, _v('.cwf/templates/', 'phase-letter', $actual,
            'one phase name per letter across all task types',
            "Phase letter '$letter' names different phases in different task types. Rename the templates so each letter means one phase.");
    }
    return @violations;
}

# Classify ONE entry of .cwf/templates/<type>/. Returns the violation hashref,
# or a bare `return;` — the empty list, never a one-element (undef) list — when
# the entry is a valid phase-template symlink.
#
# DIES if readlink fails on an entry lstat has already confirmed is a symlink.
# The caller must be prepared for that: the copier wraps this call in an eval
# and converts the throw to its own exit status, because a module die reaching
# the user as exit 255 is not a diagnostic.
#
# $type must be basename($dir). It is display-only — the classification reads
# $dir — but a caller passing a mismatched pair reports the wrong type
# directory, which is a wrong report rather than a crash.
#
# Extracted from validate so the template copier can apply the same rule at task
# creation instead of carrying a weaker `-l` test of its own. Two consequences
# of that second caller, both deliberate:
#   - the classification runs on every /cwf-new-task, not only when someone
#     runs `cwf-manage validate`;
#   - so does the `-e` below, on a target the repo author chose. The exposure is
#     existence-only — no open, no read — and it is what selects between the two
#     'fix' strings, so it cannot simply be dropped.
#
# A THIRD caller since Task 286: CWF::WorkflowFiles::pool_linked_names_from_dir,
# which derives the version vocabulary from the entries this accepts. It adds an
# existence test of its own on top, because this accepts a correctly spelled
# dangling link, and a dangling link links to nothing.
sub classify_entry {
    my ($dir, $type, $name) = @_;
    my $path = "$dir/$name";
    # There are THREE untrusted inputs here — the entry name, the symlink
    # target below, and $type — and every field that carries any of them
    # into a report is built from its escaped form. cwf-manage prints
    # 'file', 'actual' and 'expected' one per line with no escaping of its
    # own, and a readdir name, a readlink target or a configured type name
    # may all legally contain a newline, which would forge a whole extra
    # violation record in output the conventions treat as agent-read and
    # security-signalling.
    #
    # $type was trusted while validate was the only caller: it comes from
    # supported_types(), a hardcoded list. The copier sources it from
    # cwf-project.json's supported-task-types, an arbitrary JSON array, so
    # the escaping now has to cover it too.
    # $safe_type, not $type, in EVERY rendered field — including the three fix
    # strings below. cwf-manage prints 'fix' with no escaping of its own
    # (cwf-manage:690), so a raw $type there is the same forged-record carrier
    # the name and target escaping closes.
    my $safe      = _escape($name);
    my $safe_type = _escape($type);
    my $rel       = ".cwf/templates/$safe_type/$safe";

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
        return _v($rel, 'entry-name', $safe,
            'a phase template named <a-j>-<slug>.md.template',
            "Remove or rename the offending entry in .cwf/templates/$safe_type/ — it is not a workflow phase template and is dropped when the phase set is derived.");
    }

    lstat($path);
    if (!-l _) {
        return _v($rel, 'type',
            (-d _ ? 'directory' : 'regular file'),
            "symlink to ../pool/$name",
            "Re-run 'cwf-manage update' to restore symlinks, or 'ln -sfn ../pool/$name .cwf/templates/$safe_type/$name'.");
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
        # $name is bounded by the entry-name check above, which RETURNS
        # on anything outside [a-j]-[a-z-]+\.md\.template — no quote,
        # ';', '$', backtick, space or newline can reach this command.
        # The safety is POSITIONAL: move that check, or report an
        # entry-name problem without returning, and this re-opens.
        #
        # And that ordering is the ONLY thing holding the line — it always
        # was. Task 263 removed the v2.1 copier's /\.template$/ prefilter,
        # which sounds like a lost backstop and was not: every name the
        # gate above admits ends in '.template', so it passed that filter
        # too. The set reaching readlink and -e is byte-identical before
        # and after. What the widening admits is more names to the ESCAPED
        # REFUSAL path, which is the point of it. Do not "restore" the
        # prefilter to get a backstop back: there is none to get, and it
        # would reinstate the silent skip Task 262 removed.
        my $hint     = ($field eq 'target')
            ? "Re-run 'cwf-manage update'."
            : "Re-symlink: 'ln -sfn ../pool/$name .cwf/templates/$safe_type/$name'.";
        return _v($rel, $field, _escape($link), $expected_link, $hint);
    }

    return;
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
