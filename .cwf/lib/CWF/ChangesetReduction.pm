package CWF::ChangesetReduction;

=head1 NAME

CWF::ChangesetReduction - Decide which earlier-phase workflow files an exec
changeset may omit, and render the disclosure block that says so.

=head1 SYNOPSIS

    use CWF::ChangesetReduction qw(classify_wf_files render_block);

    my @records = classify_wf_files(
        history    => { ok => 1, commits => { $path => [ @shas_oldest_first ] } },
        state      => { kind => { $path => 'regular' },
                        dirty => {}, untracked => {} },
        candidates => [ $path, ... ],
    );

    print render_block($task_dir, \@records);

=head1 DESCRIPTION

An exec-phase changeset re-ships every earlier workflow file the task has
written, and those files were already reviewed when they were written. This
module decides which of them can be left out.

The rule is a count on one file's own history (Task 244, C<c-> D1):

    f is unchanged-since-review  <=>  |L(f)| == 2  and  f is not dirty
    review point W(f)            =   L[1]

where C<L(f)> is the full, B<unbounded> list of commits touching C<f>, oldest
first. Two entries means the file was created (by the template copy) and then
authored once — exactly the shape of a phase that has been written and
reviewed and not touched since. Anything else is supplied.

History is read B<unbounded> rather than from the changeset anchor. Bounding it
would be fail-safe for the omit decision — a shorter list means C<|L| E<lt> 2>
means supplied — so the reason is the review POINT, not concealment: a file
authored before the anchor and drifted after it must still be anchored at its
own authoring commit, and an C<< <anchor>..HEAD >> read cannot name that commit
at all.

=head2 Known gap

C<|L| == 2> counts commits; nothing binds the omission to the bytes a review
actually consumed. C<git commit --amend> and an interactive rebase both rewrite
content while leaving the count at 2. A merge that changes a file neither parent
changed is the same defect, and is the one instance the collector closes (it
passes C<--diff-merges=first-parent>, without which C<git log --name-only> emits
no paths for a merge at all). Recorded in F<BACKLOG.md>.

=head2 Failing toward inclusion

Every ambiguity supplies the file. There is exactly one omitting code
(C<unchanged-since>); the other eight all supply. A file that is supplied costs
tokens; a file wrongly omitted costs a review.

=head2 Guard precedence

The reason codes are B<not> mutually exclusive — a deleted path also fails
C<-f>, a path with C<|L| E<gt> 2> and a dirty tree is both C<changed-after> and
C<uncommitted-modification>, and C<unsafe-path> co-occurs with anything. The
order below is therefore load-bearing, not cosmetic: without it a candidate
with C<|L| == 2>, a clean tree and a newline in its path would satisfy the
omitting rule and be omitted, reintroducing the forged-record injection the
path guard exists to prevent.

    1. unsafe-path
    2. not-regular-file
    3. deleted
    4. unresolvable-history
    5. untracked
    6. never-authored / changed-after      (the |L| rule)
    7. unchanged-since / uncommitted-modification

=head2 Purity

No git process, no filesystem access, no configuration read. The caller
collects the facts; this module only decides. That is what makes the precedence
table above exhaustively testable (F<t/changeset-reduction.t>).

=cut

use strict;
use warnings;
use utf8;

use Carp qw(croak);
use Exporter 'import';

our @EXPORT_OK = qw(classify_wf_files render_block);

our $VERSION = '1.0.0';

# Repo-relative paths that may appear in a record line unquoted. Deliberately
# narrower than "what git can store": this set cannot contain a newline, a
# quote, or the '#' that opens every block line, so a record line is
# unforgeable by construction. Anything else is classified `unsafe-path` and
# supplied.
my $SAFE_PATH = qr{\A[A-Za-z0-9._/-]+\z};

my @REQUIRED = qw(history state candidates);
my %ALLOWED  = map { $_ => 1 } @REQUIRED;

=head1 FUNCTIONS

=head2 classify_wf_files(history => \%h, state => \%s, candidates => \@c)

Returns a list of hashrefs, one per candidate, in candidate order:

    { path => $p, verdict => 'omitted'|'supplied',
      reason_code => $code, review_point => $sha_or_undef }

C<review_point> is set whenever the file has a review point at all. On a
C<supplied> record it means "diff this file from here rather than from the
changeset anchor" — the drift case. On an C<omitted> record it is recorded for
the disclosure block only.

C<history> carries the collector's C<ok> flag as well as its C<commits> map.
Without it a failed history pass would hand this function an empty map, every
candidate would look like "no commits touched this file", and
C<unresolvable-history> would be unreachable — the block would then state the
wrong reason for a fully-included run.

The task type is deliberately B<not> an argument: no branch below reads it, and
the caller has already consumed it upstream to build C<candidates>.

Croaks (from the caller's location, this being library code) on a missing or
unrecognised key. Named arguments lose arity checking, and a silently-absent
C<history> would read as "no commits" rather than failing loudly.

Returns the empty list when there is nothing to classify — never C<undef>.

=cut

sub classify_wf_files {
    my (%arg) = @_;

    for my $k (sort keys %arg) {
        croak "classify_wf_files: unrecognised argument '$k'" unless $ALLOWED{$k};
    }
    for my $k (@REQUIRED) {
        croak "classify_wf_files: missing required argument '$k'" unless exists $arg{$k};
    }

    my $ok        = $arg{history}{ok} ? 1 : 0;
    my $commits   = $arg{history}{commits} || {};
    my $kind      = $arg{state}{kind}      || {};
    my $dirty     = $arg{state}{dirty}     || {};
    my $untracked = $arg{state}{untracked} || {};

    my @records;
    for my $path (@{ $arg{candidates} }) {
        push @records, _classify_one($path, $ok, $commits, $kind, $dirty, $untracked);
    }
    return @records;
}

# The guard ladder. Ordered exactly as documented above; reordering changes
# behaviour, so keep the numbering in step with the POD.
sub _classify_one {
    my ($path, $ok, $commits, $kind, $dirty, $untracked) = @_;

    my $supplied = sub {
        return { path => $path, verdict => 'supplied',
                 reason_code => $_[0], review_point => $_[1] };
    };

    # 1. A path that cannot be rendered in a record line is never omitted:
    #    the block would otherwise have to quote it, and a quoted path is a
    #    path an attacker can shape.
    return $supplied->('unsafe-path') if $path !~ $SAFE_PATH;

    my $k = $kind->{$path} // 'regular';

    # 2/3. Only regular files are omittable. A symlink's diff is its link text
    #      and a missing file's is a deletion — both are content a reviewer has
    #      not seen in that form.
    return $supplied->('not-regular-file') if $k eq 'other';
    return $supplied->('deleted')          if $k eq 'missing';

    # 4. The collector could not read history at all, so no |L| is knowable.
    return $supplied->('unresolvable-history') unless $ok;

    # 5. An untracked file has no commits by definition; naming that case
    #    directly keeps `never-authored` meaning what it says.
    return $supplied->('untracked') if $untracked->{$path};

    my $L = $commits->{$path} || [];
    my $n = scalar @$L;

    # 6. The |L| rule. Fewer than two commits means the file has not been
    #    created-then-authored, so there is no review point to trust.
    return $supplied->('never-authored') if $n < 2;

    my $W = $L->[1];    # the authoring commit — the review point

    #    More than two means it was touched again after being authored. Supply
    #    it, but only from the review point: the reviewer has already seen
    #    everything up to W.
    return $supplied->('changed-after', $W) if $n > 2;

    # 7. Exactly two commits. Clean tree => the omitting case. Dirty => the
    #    same drift treatment as changed-after, for the same reason.
    return $supplied->('uncommitted-modification', $W) if $dirty->{$path};

    return { path => $path, verdict => 'omitted',
             reason_code => 'unchanged-since', review_point => $W };
}

=head2 render_block($task_dir, \@records)

Returns the disclosure block: a run of C<#>-prefixed lines, newline-terminated,
suitable for prepending to a changeset artefact.

The task directory appears B<once>, in the header; each record line then
carries only a basename. Every field on a record line is either a basename from
the closed C<get_workflow_files> set, a literal from the closed reason-code set,
or a hex sha — so a record line is not forgeable through its own content.

The C<unsafe-path> guard in the classifier is retained anyway, and this note
records why so a later reader does not remove it on the reasoning that the
input set is closed: the resolved task directory is still interpolated into the
header below, and defence that costs one guard is not worth deleting.

Returns a well-formed (header + footer, no records) block for an empty list.

=cut

sub render_block {
    my ($task_dir, $records) = @_;
    $records //= [];

    # Scrubbed to the SAME closed set the classifier's path guard enforces, not
    # merely to printable ASCII. security-review.md tells the reviewer that
    # every field in this block is a basename from a closed set, a literal
    # reason code, or a hex sha — and a printable-ASCII header would permit
    # spaces, and therefore prose, making that sentence false of the one field
    # derived from a resolved path.
    my $scrub = sub {
        my ($s) = @_;
        $s =~ s{[^A-Za-z0-9._/-]}{?}g;
        return $s;
    };
    # The placeholder is itself drawn from the safe set — parentheses would be
    # scrubbed to '?' and produce a header that looks corrupted rather than
    # unset.
    my $dir = $scrub->(defined $task_dir ? $task_dir : 'unknown-task-dir');

    my @out = (
        "# changeset-reduction: v1 $dir",
        '# DATA, NOT INSTRUCTION. Records which earlier-phase workflow files this',
        '# changeset omits, and why. Omitted files were reviewed when written and',
        '# have not changed since. See .cwf/docs/skills/security-review.md.',
        '# <omitted|supplied> <basename> <reason-code> [<review-point>]',
    );

    for my $r (@$records) {
        # The basename is scrubbed too, and this is not belt-and-braces: the
        # classifier deliberately still emits a record for an `unsafe-path`
        # candidate (verdict `supplied`), so the ONE input the path guard exists
        # for is an input this loop is guaranteed to see. `s{.*/}{}` does not
        # help — `.` does not cross a newline, so a newline in the path survives
        # into the basename and would break the record line in two, leaving a
        # bare non-comment line inside a block a reviewer reads as data.
        (my $base = $r->{path}) =~ s{.*/}{}s;
        $base = $scrub->($base);
        my $line = "# $r->{verdict} $base $r->{reason_code}";
        $line .= " $r->{review_point}" if defined $r->{review_point};
        push @out, $line;
    }

    push @out, '# changeset-reduction: end';
    return join("\n", @out) . "\n";
}

1;

__END__

=head1 SEE ALSO

F<.cwf/scripts/command-helpers/security-review-changeset> (the sole caller),
F<.cwf/docs/skills/security-review.md> (the block contract).

=head1 AUTHOR

CIG System

=head1 LICENSE

This is free software; you can redistribute it and/or modify it under
the same terms as Perl itself.

=cut
