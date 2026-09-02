#!/usr/bin/env perl
# NFR1 timing harness: five runs each of `cwf-manage validate` and
# `workflow-manager status`, median and spread reported.
use strict;
use warnings;
use utf8;
use Time::HiRes qw(time);
use POSIX ();

my $label = shift @ARGV or die "usage: nfr1-measure.pl <before|after>\n";

my @cases = (
    { name => 'cwf-manage validate',
      cmd  => ['.cwf/scripts/cwf-manage', 'validate'] },
    { name => 'workflow-manager status',
      cmd  => ['.cwf/scripts/command-helpers/workflow-manager', 'status', '266', '--workflow'] },
);

printf "# NFR1 %s (five runs each, seconds)\n\n", $label;
printf "| command | runs | median | min | max | spread |\n|---|---|---|---|---|---|\n";

for my $c (@cases) {
    my @t;
    for (1 .. 5) {
        my $t0 = time;
        my $pid = fork();
        die "fork: $!\n" unless defined $pid;
        unless ($pid) {
            open STDOUT, '>', '/dev/null' or POSIX::_exit(127);
            open STDERR, '>', '/dev/null' or POSIX::_exit(127);
            # _exit, not exit: an exec failure here must not run inherited END
            # blocks in the child.
            exec { $c->{cmd}[0] } @{ $c->{cmd} } or POSIX::_exit(127);
        }
        # Check the reap itself. A waitpid of -1 leaves $? at -1, which the
        # decode below would render as a nonsense exit code plus a spurious
        # signal 127 -- a misleading message from the check added to make
        # failures legible.
        my $reaped = waitpid $pid, 0;
        my $status = $?;
        push @t, time() - $t0;

        die "MEASUREMENT ABORTED: could not reap child $pid for `$c->{name}`: $!\n"
            if $reaped != $pid;

        # CHECK THE CHILD. Without this a command that fails instantly -- a
        # missing helper, a `validate` that exits non-zero, the child's own
        # POSIX::_exit(127) after a failed exec -- is timed exactly like a
        # successful one and rendered in the same table, as a very fast run.
        # The whole NFR1 argument rests on these numbers, and "it got quicker"
        # is precisely what a broken invocation looks like here.
        if ($status != 0) {
            my ($code, $sig) = ($status >> 8, $status & 127);
            die sprintf
                "MEASUREMENT ABORTED: `%s` exited %d%s on run %d.\n"
              . "  A failed command produces a fast timing, not a missing one,\n"
              . "  so the table it would appear in cannot be trusted.\n",
                $c->{name}, $code, ($sig ? " (signal $sig)" : ''), $_;
        }
    }
    my @s = sort { $a <=> $b } @t;
    printf "| `%s` | %s | %.3f | %.3f | %.3f | %.3f |\n",
        $c->{name},
        join(', ', map { sprintf '%.3f', $_ } @t),
        $s[2], $s[0], $s[-1], $s[-1] - $s[0];
}
