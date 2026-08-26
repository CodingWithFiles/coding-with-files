package CWF::SecurityReview;
#
# CWF::SecurityReview - Shared verdict-classification for the exec-phase review
# subagents (CWF Task 234).
#
# Wraps the deterministic classifier `security-review-classify` behind a single
# in-process entry point, `classify_message($text) -> $token`, so both hook
# consumers — the SubagentStop security re-emit guard and the PostToolUse
# changeset-review interceptor — invoke one copy of the security-critical
# fork/pipe/exec plumbing instead of two hand-maintained duplicates. The message
# is fed on the classifier's stdin via a self-managed pipe (no shell, no
# message-derived path), exactly as the guard hook did inline before extraction.
#
# The classifier is resolved relative to THIS module's own location
# (`__FILE__`), NOT the caller's `$FindBin::Bin`, so the entry point returns the
# same verdict wherever it is called from.
#
# Return contract:
#   - a canonical token ('no findings' | 'findings' | 'error') on a clean run;
#   - `undef` as the FAIL-OPEN SENTINEL when the classifier is unreachable or the
#     pipe/fork machinery fails. `undef` is distinct from the 'error' token: a
#     caller decides whether an unreachable classifier means "allow the stop"
#     (the guard) or "record error" (the interceptor, which is itself the
#     classification authority on its happy path).
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Basename ();
use POSIX ();

our @EXPORT_OK = qw(classify_message);

# The classifier, resolved from this module's directory: .cwf/lib/CWF/ -> ../../
# is .cwf/, then scripts/command-helpers/security-review-classify. Caller-
# location independent (does not read $FindBin::Bin). Package-scoped and
# overridable so a test can `local`-point it at a missing path to exercise the
# fail-open sentinel (mirrors CWF::Common::$SCRATCH_BASE).
our $CLASSIFIER = File::Basename::dirname(__FILE__)
    . '/../../scripts/command-helpers/security-review-classify';

# Run the deterministic classifier as a subprocess, feeding $msg on its stdin
# via a self-managed pipe (no shell, no message-derived path). Returns the
# canonical token, or undef if the classifier is unreachable or the machinery
# fails (the fail-open sentinel).
sub classify_message {
    my ($msg) = @_;
    $msg = '' unless defined $msg;
    return undef unless -f $CLASSIFIER && -x $CLASSIFIER;

    pipe(my $child_in,  my $parent_out) or return undef;
    pipe(my $parent_in, my $child_out)  or return undef;

    my $pid = fork();
    return undef unless defined $pid;
    if ($pid == 0) {
        # Child: wire the pipes to std handles and exec the classifier with the
        # list/block form (no shell). POSIX::_exit on any failure so inherited
        # END blocks never run in the child (Task 159).
        open(STDIN,  '<&', $child_in)  or POSIX::_exit(127);
        open(STDOUT, '>&', $child_out) or POSIX::_exit(127);
        close $parent_out;
        close $parent_in;
        exec { $CLASSIFIER } $CLASSIFIER or POSIX::_exit(127);
        POSIX::_exit(127);
    }

    # Parent: write the message, signal EOF, then read the one-token verdict.
    # The write layer is validating :encoding(UTF-8) (not lax :utf8) so a
    # multi-byte report is encoded correctly onto the classifier's UTF-8 stdin.
    close $child_in;
    close $child_out;
    binmode $parent_out, ':encoding(UTF-8)';
    print { $parent_out } $msg;
    close $parent_out;
    binmode $parent_in, ':encoding(UTF-8)';
    my $token = do { local $/; <$parent_in> };
    close $parent_in;
    waitpid($pid, 0);

    return undef unless defined $token;
    $token =~ s/\s+\z//;
    return $token;
}

1;

=encoding utf8

=head1 NAME

CWF::SecurityReview - Shared verdict classification for exec-phase review hooks

=head1 SYNOPSIS

    use CWF::SecurityReview qw(classify_message);

    my $token = classify_message($subagent_output);
    if (!defined $token) {
        # classifier unreachable — fail-open sentinel
    } elsif ($token eq 'error') {
        # no valid verdict block, or more than one
    } else {
        # 'no findings' or 'findings'
    }

=head1 DESCRIPTION

Single in-process wrapper over the C<security-review-classify> helper, shared by
the SubagentStop security re-emit guard and the PostToolUse changeset-review
interceptor so the security-critical fork/pipe/exec plumbing lives in one place.

=head2 classify_message($text)

Feeds C<$text> to the classifier on its stdin (self-managed pipe, no shell) and
returns the single canonical verdict token, or C<undef> when the classifier is
unreachable or the fork/pipe machinery fails.

The C<undef> return is the B<fail-open sentinel> and is deliberately distinct
from the C<'error'> token: C<'error'> is an affirmative "no valid verdict block"
result from a cleanly-run classifier, whereas C<undef> means the classifier
could not be run at all. Callers treat the two differently.

=head1 AUTHOR

Coding with Files (CWF) System

=head1 SEE ALSO

L<CWF::Common>, the C<security-review-classify> helper.

=cut
